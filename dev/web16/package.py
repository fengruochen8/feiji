"""Validate game deliverables and archive only explicit release inputs."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED
import hashlib, json, re, subprocess

root=Path(__file__).resolve().parents[2]
rel=root/'release'
evidence=root/'artifacts/v16'
name='SkyAssault-v1.6.0'
def pack(z,files,base,compression):
    with ZipFile(z,'w',compression) as out:
        for p in sorted(set(files)):
            if p.is_file() and not p.is_symlink():
                out.write(p,p.relative_to(base).as_posix())
    with ZipFile(z) as archive:
        assert archive.testzip() is None
        assert not any(any(x in fn for x in ['private/','.godot/','keystore','export_credentials','node_modules/']) for fn in archive.namelist())
        print(z.name,len(archive.namelist()),z.stat().st_size)
shorts=rel/'Shorts'
films=sorted(shorts.glob('*.mp4'))
assert len(films)==5
for f in films:
    probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries',
        'stream=codec_name,width,height,r_frame_rate:format=duration','-of','json',str(f)]))
    video,sound=probe['streams']
    assert (video['codec_name'],video['width'],video['height'],video['r_frame_rate'],sound['codec_name'])==('h264',1080,1920,'60/1','aac')
    assert f.name in (shorts/'README.md').read_text(encoding='utf8')
    print(f.name,probe['format']['duration'])
for label in ['Web','Playables-Preview']:
    with ZipFile(rel/(name+'-'+label+'.zip')) as archive:
        assert archive.testzip() is None
        html=archive.read('index.html').decode()
        assert ('youtube.com/game_api/v1' in html)==(label!='Web')
        assert 'Local SDK test only' not in html and 'file:' in html
        for f in archive.namelist():
            if label=='Web' or f!='index.html':
                assert (rel/'web'/f).read_bytes()==archive.read(f)
        assert 'index.wasm' in archive.namelist() and 'index.pck' in archive.namelist()
text='\n'.join(p.read_text(encoding='utf8') for p in evidence.glob('*.txt'))
assert not re.search('^FAIL |^ERROR:|SCRIPT ERROR|Parse Error',text,re.M)
assert len(re.findall('^PASS ',text,re.M))==351
assert len(re.findall('^TRIAL .*result=won',text,re.M))==24
pack(rel/(name+'-Shorts.zip'),films+[shorts/'Preview.jpg',shorts/'README.md'],shorts,ZIP_STORED)
portable=[rel/'launch_web.py',rel/'启动网页版.cmd',rel/'SkyAssault-EN.md']+list((rel/'web').glob('*'))
# Ship the helper next to the web/ directory. Keep the standard Web.zip site-only.
pack(rel/(name+'-Windows-Web.zip'),portable,rel,ZIP_DEFLATED)
source=[root/'README.md',root/'build.ps1',root/'.gitignore',root/'artifacts/game-progress.md',evidence/'验收记录.md',
        rel/'试玩说明.md',rel/'SkyAssault-EN.md',shorts/'README.md',rel/'launch_web.py',rel/'启动网页版.cmd']
for folder in ['game','art','dev']:
    for file in (root/folder).rglob('*'):
        if file.is_file() and not any(d in file.parts for d in ['.godot','node_modules','__pycache__','private','.git']):
            if file.name!='export_credentials.cfg' and file.suffix not in ['.key','.exe','.p12','.pem','.jks','.log','.tmp','.env','.bat']:
                source.append(file)
source.extend(evidence.glob('*.txt'))
source.extend(rel.glob(name+'-*.png'))
pack(evidence/(name+'-source.zip'),source,root,ZIP_DEFLATED)
items=films+list(rel.glob(name+'*.zip'))+[rel/(name+'.apk'),rel/(name+'-Flight.mp4')]
(evidence/'SHA256.txt').write_text(''.join(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.relative_to(root).as_posix()+'\n' for p in sorted(items)),encoding='utf8')
