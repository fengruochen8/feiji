"""Record normal touch gameplay on the isolated Qingzhou instance.
Reads only the running game's event messages, never its private files.
Arguments: first stage, last stage, entry (home, replay, next or map).
"""
from pathlib import Path
import sys,subprocess as sp,time,queue,threading,re
root=Path(__file__).resolve().parents[1]
device='emulator-5576'
adb=str(Path.home()/'AppData/Local/CodexAndroidBuild/sdk/platform-tools/adb.exe')
cmd=[adb,'-s',device]
qa=root/'artifacts/v1/qa'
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
assert 'versionName=1.0.0' in shell('dumpsys package '+pkg)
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
 remote='/data/local/tmp/skyassault-v1-'+label+'.mp4'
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
def go(stage,entry):
 label='mission'+str(stage)
 out=(qa/(label+'.log')).open('w',encoding='utf8')
 def log(line):
  print(line,file=out,flush=True)
  if any(p in line for p in ['kill #','Debrief |','Scramble','ERROR','lost','sample']):print(line,flush=True)
 if entry=='map':
  tap(879,60);time.sleep(.4)
  tap(315,207+(stage-1)*65);time.sleep(.4)
  shot('route'+str(stage))
 record=begin(label)
 while not q.empty():q.get()
 def press(x,y,ms=0):
  log('input %d,%d  hold %d'%(x,y,ms))
  if ms:shell('input','swipe',x,y,x,y,ms)
  else:tap(x,y)
 started=time.monotonic()
 if entry=='home':press(1094,616)
 elif entry=='map':press(930,530)
 else:press(777,517)
 # Track the current contact. Queue of log messages reflects visible HUD events.
 time.sleep(.86)
 press(355,616)
 time.sleep(.24)
 shot(label+'-start')
 if stage==1:press(1153,570,1350)
 result='timeout'
 last_rocket=-100;last_gun=-100;last_warn=-100;last_follow=started
 t=0.;last_kill=0;seen=False;shots=0;ace=False
 while time.monotonic()-started<88:
  try:line=q.get(timeout=.16)
  except queue.Empty:
   if time.monotonic()-last_follow>3.4 and seen:
    last_follow=time.monotonic()
    if time.monotonic()-last_kill>4.5:press(1153,570,880)
   continue
  log(line)
  if 'ERROR:' in line:continue
  if 'Scramble |' in line:
   seen=True
   if f'stage {stage} ' not in line:raise ValueError(line)
  if not seen:continue
  if 'Debrief |' in line:
   result='won' if '| won |' in line else 'lost'
   break
  if 'pursuit off' in line:press(355,616)
  m=re.search(r'\| (\d+\.\d+)s \|',line)
  if m:t=float(m.group(1))
  if 'threat launched' in line:
   last_warn=t
   press(1065,422)
  elif 'missile away' in line:last_rocket=t
  elif 'kill #' in line:
   last_kill=time.monotonic()
   if stage==6 and ' 3/0' in line:
    time.sleep(3.4);result='survival';break
  elif 'wave 2/' in line:
   if stage==5:ace=True
   last_rocket=-100
   shot(label+'-wave')
  elif 'lock #' in line and not (stage==1 and 'lock #1 ' in line):
   if t-last_rocket>2.63:
    press(990,596)
    shots+=1
    if shots==1:
     time.sleep(.20);shot(label+'-launch')
   elif t-last_gun>1.3:
    press(1153,570,1280)
    last_gun=t
   if ace:
    time.sleep(.24);press(1153,570,1630)
  elif 'in range #' in line and t-last_gun>1.1 and t>1.5 and (t-last_rocket>1.6 or ace):
   press(1153,570,1240 if not ace else 1960)
   last_gun=t
 time.sleep(.65)
 shot(label+'-result')
 time.sleep(.67)
 finish(label,record)
 out.close()
 return result
try:
 first,last=map(int,sys.argv[1:3])
 entry=sys.argv[3] if len(sys.argv)>3 else 'home'
 for stage in range(first,last+1):
  print('launch',stage,entry,flush=True)
  result=go(stage,entry)
  print('result',stage,result,flush=True)
  if result!='won':break
  entry='next'
finally:
 reader.terminate()
