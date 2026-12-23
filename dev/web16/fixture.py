"""Render local SDK lifecycle controls in an isolated test tree. Never added to release."""
from pathlib import Path
import zipfile,sys
from http.server import ThreadingHTTPServer,SimpleHTTPRequestHandler
from functools import partial
root=Path(__file__).resolve().parents[2]
dest=root/'artifacts/v16/qa/fixture'
dest.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(root/'release/SkyAssault-v1.6.0-Playables-Preview.zip') as z:
    for file in z.namelist():
        assert Path(file).name == file
        (dest/file).write_bytes(z.read(file))
sample = """
<div style="position:fixed;top:0;background:#000;color:#fff;padding:2px;z-index:9;font:14px monospace">
<strong>Local SDK test only</strong>
<button onclick="fixture.pause()">Platform pause</button>
<button onclick="fixture.resume()">Platform resume</button>
<button onclick="fixture.audio(!fixture.enabled)">Audio</button>
<span id="report"></span>
</div>
<script>
const fixture = { enabled:false }
const logFixture = message => document.querySelector('#report').textContent += ' / ' + message
window.ytgame = {
  IN_PLAYABLES_ENV:true,
  game:{
    firstFrameReady:()=>logFixture('visible'),
    gameReady:()=>logFixture('ready'),
    loadData:async()=>'[pilot]\\nmuted=false\\ndistance=3210.0\\n',
    saveData:async data=>logFixture(data.includes('3210') && !data.includes('language=')?'save OK':'check data')
  },
  system:{
    isAudioEnabled:()=>fixture.enabled,
    onAudioEnabledChange:cb=>fixture.audio=v=>{fixture.enabled=v;cb(v);logFixture('audio '+v)},
    onPause:cb=>fixture.pause=()=>{cb();logFixture('pause')},
    onResume:cb=>fixture.resume=()=>{cb();logFixture('resume')},
    getLanguage:async()=>'zh-CN'
  }
}
</script>
"""
p=dest/'index.html'
source=p.read_text(encoding='utf8')
sdk='<script src="https://www.youtube.com/game_api/v1"></script>'
assert sdk in source
p.write_text(source.replace(sdk,sample),encoding='utf8')
SimpleHTTPRequestHandler.extensions_map.update({'.wasm':'application/wasm','.js':'application/javascript'})
with ThreadingHTTPServer(('127.0.0.1',18762),partial(SimpleHTTPRequestHandler,directory=str(dest))) as server:
    print('Local SDK fixture   http://127.0.0.1:18762/',flush=True)
    try: server.serve_forever()
    except KeyboardInterrupt: pass
