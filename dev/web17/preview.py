"""Loopback-only playable QA. Everything is read from the final candidate ZIP.
The development adapter is never embedded in the ZIP. /hosted/ uses its exact HTML.
"""
import argparse, webbrowser, zipfile
from pathlib import Path
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
from urllib.parse import urlparse
here=Path(__file__).resolve().parent
release=here.parent if here.name=='LocalTest' else here.parents[1]/'release/Playables-v1.9.1'
bundle=release/'SkyAssault-v1.9.1-Playables.zip'
csp=(here/'csp.txt').read_text(encoding='utf8').strip()
args=argparse.ArgumentParser()
args.add_argument('--open',action='store_true')
args.add_argument('--port',type=int,default=18763)
opts=args.parse_args()
sdk=b'<script src="https://www.youtube.com/game_api/v1"></script>'
host=b'<script src="fixture.js"></script>'
types={'.html':'text/html; charset=utf-8','.js':'application/javascript','.css':'text/css','.bin':'application/octet-stream','.gz':'application/gzip','.png':'image/png'}
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.headers.get('Host') not in [f'127.0.0.1:{opts.port}',f'localhost:{opts.port}']:
            return self.send_error(400)
        path=urlparse(self.path).path
        real=path.startswith('/hosted/')
        name=path.removeprefix('/hosted/' if real else '/') or 'index.html'
        if '/' in name or '\\' in name:return self.send_error(404)
        if name=='fixture.js' and not real:
            data=(here/name).read_bytes()
        else:
            with zipfile.ZipFile(bundle) as z:
                if name not in z.namelist():return self.send_error(404)
                data=z.read(name)
            if name=='index.html' and not real:
                assert data.count(sdk)==1
                data=data.replace(sdk,host)
        self.send_response(200)
        self.send_header('Content-Type',types[Path(name).suffix])
        self.send_header('Cache-Control','no-store')
        self.send_header('Content-Security-Policy',csp)
        self.send_header('Content-Length',str(len(data)))
        self.end_headers()
        self.wfile.write(data)
with ThreadingHTTPServer(('127.0.0.1',opts.port),Handler) as server:
    url='http://127.0.0.1:%d/'%opts.port
    print('Sky Assault 1.9.1 | Local simulator | '+url+' | Ctrl+C to stop',flush=True)
    if opts.open:webbrowser.open(url)
    try: server.serve_forever()
    except KeyboardInterrupt: pass
