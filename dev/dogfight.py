"""Qingzhou test flight, actual touch inputs, no simulation hooks or video overlays."""
from pathlib import Path
import sys,subprocess as sp,time,queue,threading
root=Path(__file__).resolve().parents[1]
device='emulator-5576'
adb=str(Path.home()/'AppData/Local/CodexAndroidBuild/sdk/platform-tools/adb.exe')
cmd=[adb,'-s',device]
qa=root/'artifacts/v02/qa'
qa.mkdir(parents=True,exist_ok=True)
pkg='com.chen.skyassault'
def run(*args):return sp.check_output(cmd+list(map(str,args)))
def shell(*args):return run("shell",*args).decode('utf8','replace')
def shot(label): (qa/(label+'.png')).write_bytes(run('exec-out','screencap','-p'))
def tap(x,y):shell('input','tap',x,y)
for _ in range(16):
 if b'emulator-5576\tdevice' in sp.check_output([adb,'devices']):break
 time.sleep(1)
assert run("emu","avd","name").splitlines()[0].strip()==b'Qingzhou_17'
assert 'versionName=0.2.0' in shell('dumpsys package '+pkg)
if 'restart' in sys.argv:
 shell("am","start","-S","-W","-n",pkg+"/com.godot.game.GodotApp")
 time.sleep(6)
assert pkg in shell('dumpsys window | grep mCurrentFocus')
shot("title")
remote='/data/local/tmp/skyassault-v02.mp4'
# Time the real button presses from the running game's acquisition sounds/events.
# Logging is read-only. The only commands controlling the game are tap and swipe.
events_seen=queue.Queue()
pid=shell('pidof '+pkg).strip()
reader=sp.Popen(cmd+['logcat','--pid='+pid,'-T','1','-v','brief','godot:I','*:S'],stdout=sp.PIPE)
def listen():
 for line in reader.stdout:
  if b'Sortie |' in line:events_seen.put(line.decode('utf8','replace'))
threading.Thread(target=listen,daemon=True).start()
def wait_for(event,limit):
 stop=time.monotonic()+limit
 while time.monotonic()<stop:
  try:line=events_seen.get(timeout=max(.01,stop-time.monotonic()))
  except queue.Empty:return False
  if event in line:return True
 return False
duration=25
recording=sp.Popen(cmd+['shell','screenrecord','--size','1280x720','--bit-rate','20000000','--time-limit',str(duration),remote])
time.sleep(1.05)
start=time.perf_counter()
events=[]
def at(t):
 time.sleep(max(0,start+t-time.perf_counter()))
def press(t,name,x,y,ms=0):
 at(t)
 events.append(f'{time.perf_counter()-start:.3f} {name} {x} {y} {ms}')
 if ms:shell('input','swipe',x,y,x,y,ms)
 else:tap(x,y)
press(0,'intercept',1090,616)
wait_for('lock #1',3.6)
time.sleep(.22)
press(0,'cannon',1153,570,1430)
wait_for('lock #2',1.9)
time.sleep(.28)
press(0,'follow',355,616)
time.sleep(.72)
press(0,'missile',990,596)
time.sleep(2.4)
press(0,'roll',1065,422)
if wait_for('lock #3',10.2):
 time.sleep(.1)
 press(0,'missile',990,596)
if not wait_for('3/3',1.65) and time.perf_counter()-start<20:
 if wait_for('lock #3',2.4):
  press(0,'cannon',1153,570,1310)
at(22.10)
reader.terminate()
shot('result')
recording.wait(timeout=15)
if recording.returncode:sys.exit('Recording error')
run('pull',remote,str(qa/'dogfight.mp4'))
pid=shell('pidof '+pkg).strip()
logs=shell('logcat -d --pid='+pid+' -t 3000')
keep=[line for line in logs.splitlines() if ('godot' in line.lower() and any(s in line for s in ['ERROR','SCRIPT','SHADER','WARNING','SkyAssault','Sortie','Flight sample','OpenGL API','shader'])) or 'Fatal signal' in line]
(qa/'flight-log.txt').write_text('\n'.join(keep)+'\n',encoding='utf8')
(qa/'input.txt').write_text('\n'.join(events)+'\n',encoding='utf8')
print('\n'.join(keep)[-1800:])
