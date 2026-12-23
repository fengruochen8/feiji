"""Capture one playthrough on the temporary Qingzhou test instance."""
import pathlib as pl, subprocess as sp,time,re,sys
base=pl.Path(__file__).resolve().parents[1]
device="emulator-5576"
adb=str(pl.Path.home()/"AppData/Local/CodexAndroidBuild/sdk/platform-tools/adb.exe")
cmd=[adb,"-s",device]
def run(*args):return sp.check_output(cmd+list(map(str,args)))
def shell(*args):return run("shell",*args).decode('utf8','replace')
for _ in range(12):
 if b'emulator-5576\tdevice' in sp.check_output([adb,"devices"]):break
 time.sleep(1)
assert b'Qingzhou_17' in run("emu","avd","name")
assert any('com.chen.skyassault' in l and ('ResumedActivity' in l or 'topResumedActivity' in l or 'mCurrentFocus=' in l) for l in shell('dumpsys activity activities; dumpsys window | grep mCurrentFocus').splitlines())
qa=base/'artifacts/v1/free'
qa.mkdir(parents=True,exist_ok=True)
def shot(name):
 (qa/(name+'.png')).write_bytes(run('exec-out','screencap','-p'))
def tap(x,y):shell("input","tap",x,y)
def swipe(x,y,ex,ey,ms,snap=None):
 p=sp.Popen(cmd+['shell',f'input swipe {x} {y} {ex} {ey} {ms}'])
 if snap:
  time.sleep(ms*.0008)
  shot(snap)
 p.wait()
def fps():
 layers=shell("dumpsys SurfaceFlinger --list").splitlines()
 layer=next((l for l in layers if 'SurfaceView[' in l and 'skyassault' in l and '(BLAST)' in l and 'BBQ' not in l),None)
 if layer:layer=layer.split('{')[-1].split(' parentId=')[0].strip('}')
 print('layer',layer)
 if layer:
  rows=shell('dumpsys SurfaceFlinger --latency "'+layer+'"').splitlines()
  stamps=[int(r.split()[1])/1e9 for r in rows if len(r.split())==3 and 0<int(r.split()[1])<2**62]
  if len(stamps)>8 and stamps[-1]>stamps[0]:
   print('display samples',len(stamps),'elapsed',stamps[-1]-stamps[0],'fps',(len(stamps)-1)/(stamps[-1]-stamps[0]))
   (qa/'latency.txt').write_text('\n'.join(rows))
if sys.argv[-1]=='fps':fps();sys.exit()
capture=sys.argv[-1]=='clip'
if capture:
 remote='/data/local/tmp/skyassault-flight.mp4'
 recording=sp.Popen(cmd+['shell','screenrecord','--size','1280x720','--bit-rate','12000000','--time-limit','17',remote])
 time.sleep(.9)
tap(780,616)
time.sleep(.8)
shot("level")
swipe(1153,571,1153,571,1800,"boost")
swipe(164,567,108,554,1060,"bankL")
time.sleep(.65)
tap(1014,502)
time.sleep(.255)
shot('roll')
time.sleep(.7)
swipe(164,567,224,579,1390,"bankR")
time.sleep(.66)
tap(1130,60)
time.sleep(.45)
shot('clean')
swipe(164,567,201,558,1080)
time.sleep(.44)
swipe(1153,563,1153,563,1850,"clean_boost")
time.sleep(.38)
tap(1130,61)
swipe(1010,622,1010,622,1250,"brake")
fps()
if capture:
 recording.wait()
 if recording.returncode==0:run('pull',remote,str(qa/'flight.mp4'))
pid=shell("pidof com.chen.skyassault").strip()
game_log=shell("logcat -d --pid="+pid+" -t 1200")
lines=[l for l in game_log.splitlines() if "godot " in l.lower() and any(t in l for t in ("ERROR","SCRIPT","SkyAssault","Flight sample","WARNING","OpenGL API","shader"))]
(qa/'run-android.txt').write_text("\n".join(lines),encoding="utf8")
print('\n'.join(lines)[-1400:])
tap(1210,60)
time.sleep(.45)
shot('menu')
