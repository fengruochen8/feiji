"""Godot 4.5.1, single-threaded. Package only the hosted game, never the QA adapter."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED, ZipInfo
from terrain import planes
import argparse, gzip, hashlib, json, re, subprocess

here = Path(__file__).resolve().parent
root = here.parents[1]
VERSION = '1.7.1'
REPORTS_NAME = 'v171'
RELEASE_NAME = 'Playables-v1.7.1'
BASE_NAME = 'SkyAssault-v1.7.1'
reports = root/'artifacts'/REPORTS_NAME
qa = reports/'qa'
stage = qa/'web'
release = root/'release'/RELEASE_NAME
target = release/(BASE_NAME+'-Playables.zip')
engine = root/'tools/godot/Godot_v4.5.1-stable_win64_console.exe'
MiB = 1024*1024

def export():
    stage.mkdir(parents=True,exist_ok=True)
    log = reports/'web.log'
    log.touch()
    result = subprocess.run([engine,'--headless','--path','game','--log-file',log,
                 '--export-release','Playables',stage/'index.html'], cwd=root,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    if result.returncode or 'ERROR:' in log.read_text(encoding='utf8'):
        raise RuntimeError(result.stdout.decode('utf8','replace')[-1600:])

def specialize(script):
    # Only the pinned web template. Fail on any upstream change to these hooks.
    hooks = [
        ('return fetch(file).then(', 'return skyAsset(file).then('),
        ('response.clone().body', 'response.body'), # single consumer, no unused tee queue
        ('navigator.languages ? navigator.languages[0] : navigator.language', 'SkyHost.english ? "en" : "zh-CN"'),
        ('typeof navigator=="object"&&navigator.language||"C"', 'SkyHost.english?"en":"zh-CN"'),
        ('evt.repeat,modifiers);evt.preventDefault()', 'evt.repeat,modifiers);if(evt.key!=="Escape")evt.preventDefault()'),
        ('{requestAnimationFrame(func);return}', '{SkyHost.frame(func);return}'),
        ('requestAnimationFrame(animateProgress);','SkyHost.frame(animateProgress);'),
        ('requestAnimationFrame(preloader.animateProgress);','SkyHost.frame(preloader.animateProgress);'),
        ('GodotAudio.ctx=ctx;ctx.onstatechange=', 'GodotAudio.ctx=ctx;SkyHost.bindAudio(ctx);ctx.onstatechange='),
        ('WebAssembly.instantiateStreaming(Promise.resolve(r), imports).then(done);',
         'WebAssembly.instantiateStreaming(Promise.resolve(r), imports).then(done).catch(showFailure);'),
        ('onloadprogress(reader, controller).then(function () {\n\t\t\t\t\tcontroller.close();\n\t\t\t\t});',
         'onloadprogress(reader, controller).then(() => controller.close(), err => controller.error(err));')
    ]
    for src,dst in hooks:
        expected = 2 if src.startswith('evt.repeat') else 1
        assert script.count(src)==expected, (src,script.count(src))
        script = script.replace(src,dst)
    assert 'navigator.language' not in script
    return script

def digest(data):
    return hashlib.sha256(data).hexdigest()

def build(reuse=False):
    if not reuse: export()
    release.mkdir(parents=True,exist_ok=True)
    config = json.loads(re.search(r'const GODOT_CONFIG = (\{.*?\});',(stage/'index.html').read_text(encoding='utf8'))[1])
    assert config['canvasResizePolicy']==0
    for file,expected in config['fileSizes'].items():
        assert (stage/file).stat().st_size == expected
    config.update(persistentPaths=[],unloadAfterInit=True)
    wasm = (stage/'index.wasm').read_bytes()
    original = (stage/'index.pck').read_bytes()
    pck,config['islands'] = planes(original,(root/'game/world/islands.bin').read_bytes())
    bundle = {name:(stage/name).read_bytes() for name in [
        'index.icon.png','index.audio.position.worklet.js','index.audio.worklet.js']}
    bundle['index.js'] = specialize((stage/'index.js').read_text(encoding='utf8')).encode()
    bundle['index.wasm.gz'] = gzip.compress(wasm,compresslevel=9,mtime=0)
    bundle['index.pck.gz'] = gzip.compress(pck,compresslevel=9,mtime=0)
    for name in ['host.js','deck.js','assets.js','style.css']:
        bundle[name] = (here/name).read_bytes()
    html = (here/'shell.html').read_text(encoding='utf8').replace('/*CONFIG*/',json.dumps(config))
    sdk = 'https://www.youtube.com/game_api/v1'
    assert html.index('<script')==html.index('<script src="'+sdk+'">') and html.count(sdk)==1
    assert 'fixture' not in html and 'localStorage' not in html
    bundle['index.html']=html.encode()
    assert all(re.fullmatch('[a-zA-Z0-9_.-]+',n) and len(content)<30*MiB for n,content in bundle.items())
    size=sum(map(len,bundle.values()))
    assert len(bundle)<=8000 and size<250*MiB and size<15*MiB
    # Test the browser unpacker in Node against both .gz and HTTP-decoded streams.
    unpack=qa/'unpack'
    unpack.mkdir(exist_ok=True)
    for name,data in bundle.items():
        (unpack/name).write_bytes(data)
    subprocess.run(['node',here/'test_assets.cjs'],cwd=root,check=True)
    subprocess.run(['node',here/'test_host.cjs'],cwd=root,check=True)
    with ZipFile(target,'w') as z:
        for name,content in sorted(bundle.items()):
            meta=ZipInfo(name,date_time=(2026,12,23,0,0,0))
            z.writestr(meta,content,compress_type=ZIP_STORED if name.endswith('.gz') else ZIP_DEFLATED)
    with ZipFile(target) as z:
        assert z.testzip() is None and all(z.read(k)==v for k,v in bundle.items())
    report=dict(version=VERSION,downloadWithoutSDKOrHeaders=size,zipBytes=target.stat().st_size,
                sha256=digest(target.read_bytes()),files={k:len(v) for k,v in sorted(bundle.items())},
                runtimeWasmBytes=len(wasm),runtimePckBytes=len(original),wasmSha256=digest(wasm),
                pckSha256=digest(original),storage='SDK only',certification='pending platform review')
    (reports/'bundle.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
    print(target.name,report['zipBytes'],size,report['sha256'])

if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('--reuse',action='store_true')
    args.add_argument('--export-only',action='store_true')
    opts=args.parse_args()
    if opts.export_only: export()
    else: build(opts.reuse)
