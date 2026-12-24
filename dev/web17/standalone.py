"""Build the self-hosted Web edition without the YouTube Playables SDK."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import gzip, hashlib, json, re, shutil, subprocess, sys

from terrain import planes
import build

here = Path(__file__).resolve().parent
root = here.parents[1]
version = '1.9.1'
reports = root/'artifacts'/'v191'
qa = reports/'qa'/'standalone'
stage = qa/'web'
release = root/'release'/'Web-v1.9.1'
web = release/'web'
target = release/f'SkyAssault-v{version}-Web.zip'
engine = root/'tools/godot/Godot_v4.5.1-stable_win64_console.exe'

def digest(data):
    return hashlib.sha256(data).hexdigest()

def export():
    stage.mkdir(parents=True,exist_ok=True)
    log = reports/'standalone-web.log'
    log.touch()
    result = subprocess.run([engine,'--headless','--path','game','--log-file',log,
        '--export-release','Web',stage/'index.html'],cwd=root,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    if result.returncode or 'ERROR:' in log.read_text(encoding='utf8'):
        raise RuntimeError(result.stdout.decode('utf8','replace')[-1600:])

def standalone_shell(config):
    html = (here/'shell.html').read_text(encoding='utf8')
    sdk = '<script src="https://www.youtube.com/game_api/v1"></script>\n'
    assert html.count(sdk) == 1
    html = html.replace(sdk,'')
    marker = 'createSkyHost(window.ytgame, () =>'
    assert html.count(marker) == 1
    html = html.replace(marker,'createSkyHost(() =>')
    assert 'ytgame' not in html and 'game_api' not in html
    return html.replace('/*CONFIG*/',json.dumps(config))

def verify(bundle):
    """Use Node without a server: syntax, host mode, gzip assets, and ZIP files."""
    verify_path = qa/'verify.cjs'
    verify_path.write_text(r'''const fs=require('fs'),vm=require('vm'),zlib=require('zlib'),assert=require('assert')
const root=process.argv[2], stage=process.argv[3], files=fs.readdirSync(root)
for(const name of ['host.js','assets.js','index.js']) new vm.Script(fs.readFileSync(root+'/'+name,'utf8'),{filename:name})
const hostContext={navigator:{language:'en-US'},setTimeout,clearTimeout,performance:{now:()=>0},requestAnimationFrame:()=>1,cancelAnimationFrame:()=>{},document:{},window:{}}
vm.createContext(hostContext);vm.runInContext(fs.readFileSync(root+'/host.js','utf8'),hostContext)
const host=hostContext.createSkyHost(()=>{})
assert.strictEqual(host.playable,false)
assert.strictEqual(host.readLocal(),'')
assert.strictEqual(host.writeLocal('unavailable'),false)
const storage=new Map()
hostContext.localStorage={setItem:(k,v)=>storage.set(k,v),getItem:k=>storage.get(k)}
assert(host.writeLocal('pilotA') && host.writeLocal('pilotB'))
assert.strictEqual(hostContext.createSkyHost(()=>{}).readLocal(),'pilotB')
const html=fs.readFileSync(root+'/index.html','utf8')
assert(!html.includes('youtube.com/game_api')&&!html.includes('ytgame'))
const config=JSON.parse(html.match(/const config = (\{.*?\})\n/)[1])
assert.deepStrictEqual(config.persistentPaths,['/userfs'])
const source=fs.readFileSync(root+'/assets.js','utf8')+'\nthis.skyAsset=skyAsset'
const assetContext={SkyHost:{whenRunning:async()=>{}},config,Response,ReadableStream,DecompressionStream,
 fetch:async name=>new Response(zlib.gunzipSync(fs.readFileSync(root+'/'+name)))}
vm.createContext(assetContext);vm.runInContext(source,assetContext)
;(async()=>{for(const name of ['index.wasm','index.pck']){const got=new Uint8Array(await (await assetContext.skyAsset(name)).arrayBuffer());const original=fs.readFileSync(stage+'/'+name);assert.strictEqual(got.length,config.fileSizes[name]);assert(Buffer.from(got).equals(original),name+' differs from the Godot export')}console.log('standalone node checks passed')})().catch(err=>{console.error(err);process.exitCode=1})
''',encoding='utf8')
    subprocess.run(['node',verify_path,web,stage],cwd=root,check=True)
    with ZipFile(target) as archive:
        assert archive.testzip() is None
        assert sorted(name for name in archive.namelist() if name.startswith('web/')) == sorted('web/'+name for name in bundle)
        for name,data in bundle.items(): assert archive.read('web/'+name) == data

def build_web(reuse=False):
    if not reuse: export()
    config = json.loads(re.search(r'const GODOT_CONFIG = (\{.*?\});',(stage/'index.html').read_text(encoding='utf8'))[1])
    assert config['canvasResizePolicy'] == 0
    for name,expected in config['fileSizes'].items(): assert (stage/name).stat().st_size == expected
    # Ordinary browsers use Godot's IndexedDB-backed user filesystem.
    config.update(persistentPaths=['/userfs'],unloadAfterInit=True)
    raw_pck = (stage/'index.pck').read_bytes()
    pck,config['islands'] = planes(raw_pck,(root/'game/world/islands.bin').read_bytes())
    bundle = {name:(stage/name).read_bytes() for name in ['index.icon.png','index.audio.position.worklet.js','index.audio.worklet.js']}
    bundle['index.js'] = build.specialize((stage/'index.js').read_text(encoding='utf8')).encode()
    bundle['index.wasm.gz'] = gzip.compress((stage/'index.wasm').read_bytes(),compresslevel=9,mtime=0)
    bundle['index.pck.gz'] = gzip.compress(pck,compresslevel=9,mtime=0)
    bundle['host.js'] = (here/'standalone_host.js').read_bytes()
    for name in ['assets.js','deck.js','style.css']: bundle[name] = (here/name).read_bytes()
    bundle['index.html'] = standalone_shell(config).encode()
    assert all(re.fullmatch(r'[a-zA-Z0-9_.-]+',name) and len(data)<30*1024*1024 for name,data in bundle.items())
    release.mkdir(parents=True,exist_ok=True)
    web.mkdir(exist_ok=True)
    for name,data in bundle.items(): (web/name).write_bytes(data)
    shutil.copy2(root/'release'/'launch_web.py',release/'launch_web.py')
    shutil.copy2(root/'release'/'启动网页版-v1.6.0.cmd',release/'启动网页版.cmd')
    readme = '# Sky Assault Web v1.9.1\n\nDouble-click `启动网页版.cmd`, then open the local address shown in the window. Keep the `web` folder beside the launcher.\n'
    (release/'README.md').write_text(readme,encoding='utf8')
    with ZipFile(target,'w',ZIP_DEFLATED) as archive:
        for name in sorted(bundle): archive.writestr('web/'+name,bundle[name])
        for name in ['launch_web.py','启动网页版.cmd','README.md']:
            archive.write(release/name,name)
    verify(bundle)
    report = dict(version=version,mode='standalone web',storage='Godot user:// via /userfs + standalone local snapshot',
        sdk=False,zipBytes=target.stat().st_size,sha256=digest(target.read_bytes()),
        files={name:len(data) for name,data in sorted(bundle.items())})
    (reports/'standalone-web.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
    print(target,report['zipBytes'],report['sha256'])

if __name__ == '__main__':
    import argparse
    parser=argparse.ArgumentParser()
    parser.add_argument('--reuse',action='store_true')
    options=parser.parse_args()
    build_web(options.reuse)
