"""Collect the offline simulator and evidence beside the tested game. Never repack the game ZIP."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED
import hashlib,json,re,shutil,statistics

root=Path(__file__).resolve().parents[2]
version='1.9.0'
folder=root/'release/Playables-v1.9.0'
dev=root/'dev/web17'
evidence=root/'artifacts/v190'
proof=evidence/'regression'
base='SkyAssault-v1.9.0'
game=folder/(base+'-Playables.zip')
report=json.loads((evidence/'bundle.json').read_text(encoding='utf8'))
hashfile=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert hashfile(game)==report['sha256']
with ZipFile(game) as z:
    assert not z.testzip()
    assert {e.filename:e.file_size for e in z.infolist()}==report['files']
    assert not {'fixture.js','preview.py','csp.txt'} & set(z.namelist())
    for entry in z.namelist():
        assert z.read(entry)==(evidence/'qa/unpack'/entry).read_bytes()
standalone=root/'release/Web-v1.9.0'/(base+'-Web.zip')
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
assert int(re.search(r'^control_passes=(\d+)$',summary,re.M)[1]) >= 57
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
     root/'dev/fonts.py',root/'dev/device.ps1',root/'dev/detail_compare.py',root/'art/jet/stormwing.obj',root/'art/jet/stormwing.mtl',evidence/'roster.png',evidence/'debrief.png',evidence/'daily.png',evidence/'skills.png',evidence/'profile.png',evidence/'medals.png',*logs,proof/'summary.txt',evidence/'bundle.json',evidence/'store/listing-qa.txt',
     *root.glob('dev/*.gd'),*[evidence/'qa'/name for name in ('mouse-turn.png','mouse-launch.png','key-flight.png','key-combat.png','touch-gun.png','playable-saved-v.png')],
     *(p for p in release_files if p!=game and preview not in p.parents)]
src.extend([evidence/'standalone-web.json',root/'release/launch_web.py',root/'release/启动网页版.cmd',
            root/'release/启动网页版-v1.6.0.cmd',*framing.glob('*.png'),*framing.glob('*.json'),
            framing/'advanced.log',framing/'paced.log'])
for d in ['game','dev/web17','dev/store17','dev/framing17']:src.extend((root/d).rglob('*'))
archive(source,root,src)
(evidence/'SHA256.txt').write_text(''.join(hashfile(p)+'  '+p.relative_to(root).as_posix()+'\n'
                                   for p in [*release_files,standalone,framing/'compare.png',source,kit]),encoding='utf8')
