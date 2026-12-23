"""Compare first contact with a single cannon hold on the same Qingzhou AVD."""
from pathlib import Path
import subprocess as sp
import sys,time
qa=Path(__file__).resolve().parents[1]/'artifacts/v11/qa'
adb=[str(Path.home()/'AppData/Local/CodexAndroidBuild/sdk/platform-tools/adb.exe'),'-s','emulator-5576']
def run(*args):return sp.check_output(adb+list(args))
def shell(command):return run('shell',command).decode('utf-8','replace').strip()
pkg='com.chen.skyassault'
assert run("emu","avd","name").splitlines()[0].strip()==b'Qingzhou_17'
assert pkg in shell('dumpsys window | grep mCurrentFocus')
label=sys.argv[1]
assert label in ('v10','v11')
assert ('versionName='+('1.0.0' if label=='v10' else '1.1.0')) in shell('dumpsys package '+pkg)
pid=shell('pidof '+pkg)
def snap(name):(qa/(label+name+'.png')).write_bytes(run('exec-out','screencap','-p'))
snap('-before')
remote='/data/local/tmp/skyassault-gun-'+label+'.mp4'
recorder=sp.Popen(adb+['shell','screenrecord --size 1280x720 --bit-rate 11000000 --time-limit 14 '+remote])
time.sleep(1.0)
shell('input tap 1094 616')
time.sleep(.90)
shell('input swipe 1153 570 1153 570 10000')
snap('-after')
recorder.wait(timeout=15)
run('pull',remote,str(qa/(label+'.mp4')))
log=run("logcat","-d","--pid="+pid,"-v","brief","godot:I","*:S").decode('utf8','replace')
log='\n'.join(l for l in log.splitlines() if any(t in l for t in ['Sortie |','Debrief |','ERROR:','Flight sample']))
(qa/(label+'.log')).write_text(log,encoding='utf8')
print(log[-1300:])
