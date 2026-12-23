"""Build public HTML5 and a private Playables SDK preview from the same game."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import argparse, json, re, subprocess

here = Path(__file__).resolve().parent
root = here.parents[1]
stage = root/'artifacts/v16/qa/web'
release = root/'release'
options = argparse.ArgumentParser()
options.add_argument('--reuse', action='store_true', help='Reuse fresh Godot Web export in artifacts')
args = options.parse_args()
stage.mkdir(parents=True,exist_ok=True)
if not args.reuse:
    log = root/'artifacts/v16/web.log'
    log.touch()
    engine = root/'tools/godot/Godot_v4.5.1-stable_win64_console.exe'
    subprocess.run([str(engine),'--headless','--path','game','--log-file',str(log),
                    '--export-release','Web',str(stage/'index.html')], cwd=root,check=True)
    if 'ERROR:' in log.read_text(encoding='utf8'):
        raise RuntimeError('See '+str(log))
template = (here/'shell.html').read_text(encoding='utf8')
raw = (stage/'index.html').read_text(encoding='utf8')
config = json.loads(re.search(r'const GODOT_CONFIG = (\{.*?\});', raw)[1])
assert config['canvasResizePolicy']==0
for file,expected in config['fileSizes'].items():
    assert (stage/file).stat().st_size == expected
assets = ['index.js','index.wasm','index.pck','index.icon.png','index.audio.position.worklet.js','index.audio.worklet.js']
files = {name:(stage/name).read_bytes() for name in assets}
files['host.js'] = (here/'host.js').read_bytes()
for tag, sdk in [('Web',''),('Playables-Preview','<script src="https://www.youtube.com/game_api/v1"></script>')]:
    html = template.replace('<!--HOST_SDK-->',sdk).replace('/*CONFIG*/',json.dumps(config))
    files['index.html'] = html.encode()
    if tag=='Web':
        dest = release/'web'
        dest.mkdir(exist_ok=True)
        for name, data in files.items(): (dest/name).write_bytes(data)
    z = release/('SkyAssault-v1.6.0-'+tag+'.zip')
    with ZipFile(z,'w',ZIP_DEFLATED,compresslevel=7) as out:
        for name,data in files.items(): out.writestr(name,data)
    with ZipFile(z) as check:
        assert not check.testzip()
    print(z.name,z.stat().st_size)
