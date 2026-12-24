"""Collect the offline simulator and evidence beside the tested game. Never repack the game ZIP."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED
import hashlib,json,re,shutil,statistics

root=Path(__file__).resolve().parents[2]
version='1.9.1'
folder=root/'release/Playables-v1.9.1'
dev=root/'dev/web17'
evidence=root/'artifacts/v191'
proof=evidence/'regression'
base='SkyAssault-v1.9.1'
game=folder/(base+'-Playables.zip')
report=json.loads((evidence/'bundle.json').read_text(encoding='utf8'))
hashfile=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert hashfile(game)==report['sha256']
assert max(report['files'].values()) < 512*1024
assert sum(report['files'].values()) < 15*1024*1024
runs=evidence/'output/playwright'
audits=[]
for mode in ['mouse','touch','portrait','mouseprobe','touchprobe','portraitprobe','mousekeys','mouseboss','touchboss','portraitboss']:
    log=runs/(mode+'-audit.json')
    data=json.loads(log.read_text(encoding='utf8'))
    audit=data['stats']
    assert audit['hash']==report['sha256'] and audit['mode']==mode, mode
    assert not any('failure' in entry or 'ERROR' in entry for entry in data['logdata']),mode
    inputs=audit['audit']
    assert inputs['untrusted']==0 and audit['startup']['transfer']<15*1024*1024
    assert inputs['keys']>0 if mode=='mousekeys' else inputs['keys']==0
    if mode.startswith('mouse'):
        assert inputs['mouseDown'] and not inputs['touchDown']
    else:
        assert inputs['touchDown'] and not inputs['mouseDown']
    if mode in ['mouse','touch','portrait']:
        assert audit['next'] and 'won | stage 1 | kills 14' in audit['done'], mode
    if mode in ['touchprobe','portraitprobe']:
        assert inputs['peakFingers']==2, mode
    if mode.endswith('boss'):
        assert 'won | stage 6 | kills 8' in audit['done'],mode
        assert {'boss1','boss2'}.issubset(audit['shots']),mode
    audits.append(log)
print('Verified',len(audits),'Chrome input tests against the exact candidate ZIP')
with ZipFile(game) as z:
    assert not z.testzip()
    assert {e.filename:e.file_size for e in z.infolist()}==report['files']
    assert not {'fixture.js','preview.py','csp.txt'} & set(z.namelist())
    for entry in z.namelist():
        assert z.read(entry)==(evidence/'qa/unpack'/entry).read_bytes()
standalone=root/'release/Web-v1.9.1'/(base+'-Web.zip')
web_report=json.loads((evidence/'standalone-web.json').read_text(encoding='utf8'))
assert hashfile(standalone)==web_report['sha256']
with ZipFile(standalone) as z:
    assert z.testzip() is None
    assert 'youtube.com/game_api' not in z.read('web/index.html').decode('utf8')
    for name in z.namelist():
        assert z.read(name)==(standalone.parent/name).read_bytes()
    for name in ['deck.js','assets.js','style.css']:
        assert z.read('web/'+name)==(evidence/'qa/unpack'/name).read_bytes()
framing=evidence/'framing'
scores=json.loads((framing/'routes.json').read_text(encoding='utf8'))
assert len(scores)==24 and all(s['same'] and s['result']=='won' for s in scores)
views=json.loads((framing/'measurements.json').read_text(encoding='utf8'))
assert len(views)==8 and all((framing/v['file']).is_file() for v in views)
assert all(views[n]['body_w']>views[n+1]['body_w'] and views[n]['sky_gap']<views[n+1]['sky_gap']
           for n in range(0,8,2))
assert (framing/'compare.png').is_file()
summary=(proof/'summary.txt').read_text()
assert all(s in summary for s in ['legacy_passes=351','playables_passes=16','failed_suites=none'])
logs=[p for p in proof.glob('*.log') if p.name not in {'current.log','runner.log'}]
assert len(logs)==24 and "suites=24" in summary
assert int(re.search(r'^control_passes=(\d+)$',summary,re.M)[1]) >= 81
assert int(re.search(r'^experience_passes=(\d+)$',summary,re.M)[1]) >= 66
assert int(re.search(r'^career_passes=(\d+)$',summary,re.M)[1]) >= 58
assert int(re.search(r'^pilot_passes=(\d+)$',summary,re.M)[1]) >= 37
rows=[]
for suite in ['pace_smoke','pace_advanced']:
    data=(proof/(suite+'.log')).read_text(encoding='utf8')
    rows+=re.findall(r'^PACE mode=(\S+) stage=(\d+) result=(\w+) time=([\d.]+)',data,re.M)
assert len(rows)==24 and all(r[2]=='won' for r in rows)
assert len(set((r[0],r[1]) for r in rows))==24
timings=[float(r[3]) for r in rows]
print('Campaign: 24/24, average %.2fs, %.2f to %.2fs'%(statistics.mean(timings),min(timings),max(timings)))
if not all(p['sha256'] in (folder/'验收记录.md').read_text(encoding='utf8') for p in [report,web_report]):
    raise SystemExit('Review and update QA notes for this candidate before archiving.')
preview=folder/'LocalTest'
preview.mkdir(exist_ok=True)
for f in ['preview.py','fixture.js','csp.txt']:
    shutil.copyfile(dev/f,preview/f)
release_files=[game,folder/'本机试玩.cmd',folder/'试玩与提审.md',folder/'验收记录.md',*preview.glob('*'),
               folder/'Listing/metadata-draft.md',*sorted((folder/'Listing').glob('thumbnail-*.png'))]
assert len(release_files)==11 and all(p.is_file() for p in release_files)

def archive(path,base_dir,files):
    with ZipFile(path,'w') as z:
        for p in sorted(set(files)):
            if not p.is_file() or p.is_symlink():continue
            name=p.relative_to(base_dir)
            if any(part in {'.godot','.git','private','__pycache__','node_modules'} for part in name.parts):continue
            if p.name=='export_credentials.cfg' or p.suffix in {'.key','.pem','.jks','.p12','.exe','.env','.apk','.keystore'}:continue
            z.write(p,name.as_posix(),ZIP_STORED if p==game else ZIP_DEFLATED)
    with ZipFile(path) as z:
        assert not z.testzip()
        print(path.name,len(z.namelist()),path.stat().st_size)

kit=evidence/(base+'-Windows-Test.zip')
source=evidence/(base+'-Source.zip')
archive(kit,folder,release_files)
src=[root/'README.md',root/'.gitignore',root/'build.ps1',*root.glob('docs/*.png'),*root.glob('dev/ply/*.*'),
     root/'dev/fonts.py',root/'dev/device.ps1',root/'dev/detail_compare.py',root/'art/jet/stormwing.obj',root/'art/jet/stormwing.mtl',
     *logs,proof/'summary.txt',evidence/'bundle.json',*audits,*root.glob('dev/*.gd'),
     *[runs/name for name in ('mouseprobe-hit-roll.png','portraitprobe-flight.png','touchprobe-dual.png',
           'mouseprobe-remap.png','portraitprobe-dual.png','mouse-result.png','touch-result.png','portrait-result.png',
           'mouseboss-result.png','touchboss-result.png','portraitboss-result.png','sdk-checks.png','saved.txt')],
     *(p for p in release_files if p!=game and preview not in p.parents)]
src.extend([evidence/'standalone-web.json',root/'release/launch_web.py',root/'release/启动网页版.cmd',
            root/'release/启动网页版-v1.6.0.cmd',*framing.glob('*.png'),*framing.glob('*.json'),
            framing/'advanced.log',framing/'paced.log'])
for d in ['game','dev/web17','dev/store17','dev/framing17']:src.extend((root/d).rglob('*'))
archive(source,root,src)
(evidence/'SHA256.txt').write_text(''.join(hashfile(p)+'  '+p.relative_to(root).as_posix()+'\n'
                                   for p in [*release_files,standalone,framing/'compare.png',source,kit]),encoding='utf8')
