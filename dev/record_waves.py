"""Time a normal assisted campaign run from the selected mission on Qingzhou.
Usage: python dev/record_waves.py <stage> [map|next|retry].
Only the game's telemetry and regular touch buttons are used.
"""
from pathlib import Path
import sys,subprocess as sp,time,queue,threading,re
root=Path(__file__).resolve().parents[1]
device='emulator-5576'
adb=str(Path.home()/'AppData/Local/CodexAndroidBuild/sdk/platform-tools/adb.exe')
cmd=[adb,'-s',device]
qa=root/'artifacts/v16/qa'
qa.mkdir(parents=True,exist_ok=True)
pkg='com.chen.skyassault'
def run(*args):return sp.check_output(cmd+list(map(str,args)))
def shell(*args):return run("shell",*args).decode('utf8','replace').strip()
def shot(label): (qa/(label+'.png')).write_bytes(run('exec-out','screencap','-p'))
def tap(x,y):shell('input','tap',x,y)
for _ in range(16):
 if b'emulator-5576\tdevice' in sp.check_output([adb,'devices']):break
 time.sleep(1)
assert run("emu","avd","name").splitlines()[0].strip()==b'Qingzhou_17'
assert 'versionName=1.6.0' in shell('dumpsys package '+pkg)
assert pkg in shell('dumpsys window | grep mCurrentFocus')
pid=shell('pidof '+pkg).strip()
q=queue.Queue()
reader=sp.Popen(cmd+['logcat','--pid='+pid,'-T','1','-v','brief','godot:I','*:S'],stdout=sp.PIPE)
def listen():
 for line in reader.stdout:
  if any(p in line for p in (b'Sortie |',b'Debrief |',b'Flight sample',b'ERROR:')):
   q.put(line.decode('utf8','replace').strip())
threading.Thread(target=listen,daemon=True).start()
def begin(label):
 remote='/data/local/tmp/skyassault-v16-'+label+'.mp4'
 p=sp.Popen(cmd+['shell','echo $$; exec screenrecord --size 1280x720 --bit-rate 12500000 --time-limit 100 '+remote],stdout=sp.PIPE)
 recorder=p.stdout.readline().decode().strip()
 assert recorder.isdecimal()
 time.sleep(.65)
 return remote,p,recorder
def finish(label,record):
 remote,p,recorder=record
 if p.poll() is None:
  info=shell('cat /proc/'+recorder+'/cmdline')
  if 'screenrecord' in info and remote in info:shell('kill','-2',recorder)
 p.wait(timeout=12)
 run('pull',remote,str(qa/(label+'.mp4')))

stage=int(sys.argv[1])
entry=sys.argv[2] if len(sys.argv)>2 else 'map'
assert stage in range(1,7) and entry in ['map','next','retry']
label='sortie'+str(stage)
out=(qa/(label+'.log')).open('w',encoding='utf8')
def press(x,y,ms=0):
 print('TOUCH',x,y,ms,file=out,flush=True)
 if ms:shell('input','swipe',x,y,x,y,ms)
 else:tap(x,y)
record=begin(label)
start=time.monotonic()
seen=False
last_missile=-10.
last_cannon=0.
wave=0
first_frame=True
t=0.
queue_missile=False
try:
 while not q.empty():q.get()
 if entry=='map':press(930,535)
 else:press(780,518)
 while time.monotonic()-start < 88:
  try:
   line=q.get(timeout=.12)
  except queue.Empty:
   if not seen:continue
   if queue_missile:
    press(989,595)
    queue_missile=False
    last_missile=t
   elif time.monotonic()-last_cannon>1.5:
    press(1153,570,1350)
    last_cannon=time.monotonic()
   continue
  print(line,file=out,flush=True)
  if 'Scramble' in line:
   assert f'stage {stage} ' in line
   seen=True
  if not seen:continue
  if 'Debrief' in line:
   print(line,flush=True)
   break
  m=re.search(r'\| (\d+\.\d+)s \|',line)
  if m:t=float(m.group(1))
  if 'wave ' in line:
   wave=int(line.split('wave ')[1].split('/')[0])
   if wave==2 or wave==4:shot(label+'-next'+str(wave))
   last_missile=-10.
   queue_missile=False
  if 'threat launched' in line:
   press(1065,422)
  elif 'kill #' in line:
   queue_missile=False
   print(line,flush=True)
  elif 'lock #' in line:
   if t-last_missile>2.6:
    queue_missile=True
   if first_frame:
    shot(label+'-begin')
    first_frame=False
  elif 'in range #' in line and time.monotonic()-last_cannon>.25:
   press(1153,570,1360)
   last_cannon=time.monotonic()
  elif 'missile away' in line:last_missile=t
 time.sleep(1.)
 shot(label+'-end')
 time.sleep(.8)
finally:
 finish(label,record)
 out.close()
 reader.terminate()
