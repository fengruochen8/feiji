"""Replay the established mission probes using the desktop web camera."""
from pathlib import Path
import subprocess, re, statistics, json
root = Path(__file__).resolve().parents[2]
out = root/'artifacts/v191/framing'
out.mkdir(exist_ok=True,parents=True)
all_rows=[]
for probe,baseline in [('advanced','pace_advanced'),('paced','pace_smoke')]:
    log=out/(probe+'.log')
    log.touch()
    r=subprocess.run([root/'tools/godot/Godot_v4.5.1-stable_win64_console.exe','--headless','--audio-driver','Dummy','--path','game',
        '--log-file',log,'--script','../dev/framing17/'+probe+'.gd'],cwd=root,capture_output=True,timeout=200)
    data=(r.stdout+r.stderr).decode('utf8','replace').replace('\r\n','\n')
    log.write_text(data,encoding='utf8')
    if r.returncode or 'ERROR:' in data:raise RuntimeError(data[-960:])
    pattern=r'^PACE mode=(\S+) stage=(\d+) result=(\w+) time=([\d.]+) kills=(\d+) total=(\d+).*hull=(\d+) escort=(\d+)'
    rows=re.findall(pattern,data,re.M)
    assert len(rows)==12 and all(r[2]=='won' for r in rows)
    original=re.findall(pattern,(out.parent/'regression'/(baseline+'.log')).read_text(encoding='utf8'),re.M)
    assert len(original)==len(rows)
    print(probe,'missions',len(rows),'matching previous',sum(r==o for r,o in zip(rows,original)))
    all_rows.extend([dict(mode=r[0],stage=int(r[1]),result=r[2],seconds=float(r[3]),kills=int(r[4]),hull=int(r[6]),originalTime=float(o[3]),same=r==o) for r,o in zip(rows,original)])
(out/'routes.json').write_text(json.dumps(all_rows,indent=2,ensure_ascii=False),encoding='utf8')
t=[row['seconds'] for row in all_rows]
print('missions',len(t),'time',round(statistics.mean(t),2),min(t),max(t))
