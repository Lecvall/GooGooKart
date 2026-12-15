from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from functools import partial
from pathlib import Path

base = Path(__file__).parent

class LocalHandler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
        self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
        self.send_header('Content-Security-Policy', "connect-src 'self' blob: data:")
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()

server = ThreadingHTTPServer(('127.0.0.1', 0), partial(LocalHandler, directory=str(base / 'public')))
(base / 'port.txt').write_text(str(server.server_port))
print('LOCAL_WEB_PORT', server.server_port, flush=True)
server.serve_forever()
