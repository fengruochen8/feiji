"""Start the local Sky Assault web build without exposing the project folder."""
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from functools import partial
import webbrowser, sys
root=Path(__file__).resolve().parent/'web'
class FlightHandler(SimpleHTTPRequestHandler):
    extensions_map={**SimpleHTTPRequestHandler.extensions_map,'.js':'application/javascript','.wasm':'application/wasm','.pck':'application/octet-stream'}
    def end_headers(self):
        self.send_header('Cache-Control','no-store')
        super().end_headers()
    def list_directory(self, path):
        self.send_error(404)
try:
    server=ThreadingHTTPServer(('127.0.0.1',18761),partial(FlightHandler,directory=str(root)))
except OSError:
    if '--test' in sys.argv: raise
    server=ThreadingHTTPServer(('127.0.0.1',0),partial(FlightHandler,directory=str(root)))
url='http://127.0.0.1:%s/'%server.server_port
print('Sky Assault',url,'  |  Ctrl+C to close',flush=True)
if '--test' not in sys.argv: webbrowser.open(url)
with server:
    try: server.serve_forever()
    except KeyboardInterrupt: pass
