# Google Drive de mentira para os testes: o mesmo estado atende o aplicativo (http 9080) e o Kindle (https 9443).
import json, re, hashlib, threading, ssl, time, sys, itertools
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs
F = {}; N = itertools.count(1); L = threading.RLock(); LOG = []; ESTADO = dict(aprovado=False, etiquetas=True, cair=0, vence=False, github={})
def agora(): return time.strftime('%Y-%m-%dT%H:%M:%S.', time.gmtime()) + '%03dZ' % (time.time() * 1000 % 1000)
def fic(f, kindle):
    o = {k: v for k, v in f.items() if k != 'b'}
    if f.get('b') is not None: o.update(sha256Checksum=hashlib.sha256(f['b']).hexdigest(), size=str(len(f['b'])))
    if kindle and not ESTADO['etiquetas']: o.pop('appProperties', None)
    return o
class H(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def manda(self, cod, o=None, cab=None):
        b = o if isinstance(o, bytes) else b'' if o is None else json.dumps(o).encode()
        self.send_response(cod); self.send_header('Content-Length', str(len(b))); self.send_header('Access-Control-Allow-Origin', '*'); self.send_header('Access-Control-Allow-Headers', '*'); self.send_header('Access-Control-Allow-Methods', '*'); self.send_header('Access-Control-Expose-Headers', '*')
        for k, v in (cab or {}).items(): self.send_header(k, v)
        self.end_headers(); self.wfile.write(b)
    def do_OPTIONS(self): self.manda(200)
    def tudo(self):
        kindle = self.server.kindle; u = urlparse(self.path); q = {k: v[0] for k, v in parse_qs(u.query).items()}; p = u.path; m = self.command
        corpo = self.rfile.read(int(self.headers.get('Content-Length') or 0))
        with L:
            LOG.append(('K' if kindle else 'A') + ' ' + m + ' ' + p + ('?alt' if 'alt' in q else ''))
            if p == '/_estado': ESTADO.update(json.loads(corpo or b'{}')); return self.manda(200, {'log': LOG[-400:], 'arquivos': [dict(fic(f, False)) for f in F.values()]})
            if p == '/_zera': LOG.clear(); return self.manda(200, {})
            if ESTADO['cair'] > 0 and kindle: ESTADO['cair'] -= 1; self.close_connection = True; return self.connection.close()
            if p.startswith('/gh/'): 
                g = ESTADO['github'].get(p[4:].split('?')[0]); return self.manda(200, bytes.fromhex(g) if isinstance(g, str) else g) if g is not None else self.manda(404, {})
            f = parse_qs(corpo.decode('utf8', 'ignore')) if p in ('/device/code', '/token', '/revoke') else {}
            if p == '/device/code': return self.manda(200, dict(device_code='D1', user_code='WXYZ-KLMN', verification_url='https://www.google.com/device', expires_in=1800, interval=1))
            if p == '/token':
                if 'refresh_token' in f: return self.manda(400, {'error': 'invalid_grant'}) if ESTADO['vence'] else self.manda(200, dict(access_token='T%d' % next(N), expires_in=3600))
                return self.manda(200, dict(access_token='T1', refresh_token='R1', expires_in=3600, scope='https://www.googleapis.com/auth/drive.file')) if ESTADO['aprovado'] else self.manda(428, {'error': 'authorization_pending'})
            if p == '/revoke': return self.manda(200, {})
            if not (self.headers.get('Authorization') or '').startswith('Bearer '): return self.manda(401, {'error': {}})
            if p == '/drive/v3/about': return self.manda(200, {'user': {'displayName': 'Teste', 'emailAddress': 'teste@exemplo.com', 'permissionId': 'P1'}, 'storageQuota': {'limit': '1000000000', 'usage': '1'}})
            if p == '/drive/v3/files/generateIds': return self.manda(200, {'ids': ['f%d' % next(N) for _ in range(int(q.get('count', 10)))]})
            if p == '/drive/v3/files' and m == 'GET':
                s = q.get('q', ''); l = [f for f in F.values() if bool(f['trashed']) == ('trashed=true' in s)]
                if 'appProperties' in s: l = [f for f in l if f.get('appProperties', {}).get('app') == 'livros' and (not kindle or ESTADO['etiquetas'])]
                return self.manda(200, {'files': [fic(f, kindle) for f in l], 'incompleteSearch': False})
            if p == '/drive/v3/files' and m == 'POST':
                o = json.loads(corpo); o.update(trashed=False, createdTime=agora(), modifiedTime=agora(), headRevisionId=None); F[o['id']] = o; return self.manda(200, fic(o, kindle))
            x = re.match(r'^/(upload/)?drive/v3/files(?:/([^/]+))?$', p)
            if x and x[1]:
                t = q.get('uploadType')
                if t == 'multipart':
                    c = re.search('boundary=(.+)', self.headers['Content-Type'])[1].encode(); ps = corpo.split(b'--' + c); meta = json.loads(ps[1].split(b'\r\n\r\n', 1)[1].strip()); b = ps[2].split(b'\r\n\r\n', 1)[1]; b = b[:-2]
                elif t == 'media': meta, b = {}, corpo
                else: return self.manda(400, {})
                i = x[2] or meta.pop('id'); f = F.get(i)
                if m == 'POST':
                    f = dict(id=i, trashed=False, createdTime=agora()); F[i] = f
                if not f: return self.manda(404, {})
                f.update({k: v for k, v in meta.items() if v is not None}); f['b'] = b; f['headRevisionId'] = 'r%d' % next(N); f['modifiedTime'] = agora(); return self.manda(200, fic(f, kindle))
            if x and x[2]:
                f = F.get(x[2])
                if not f: return self.manda(404, {})
                if m == 'PATCH': f.update(json.loads(corpo or b'{}')); f['explicitlyTrashed'] = f['trashed']; return self.manda(200, fic(f, kindle))
                if 'alt' in q:
                    r = self.headers.get('Range')
                    if r: a, z = map(int, re.match(r'bytes=(\d+)-(\d+)', r).groups()); return self.manda(206, f['b'][a:z + 1])
                    return self.manda(200, f['b'])
                return self.manda(200, fic(f, kindle))
        self.manda(404, {})
    do_GET = do_POST = do_PATCH = do_DELETE = tudo
a = ThreadingHTTPServer(('127.0.0.1', 9080), H); a.kindle = False
b = ThreadingHTTPServer(('127.0.0.1', 9443), H); b.kindle = True; c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain('/tmp/c.pem', '/tmp/k.pem'); b.socket = c.wrap_socket(b.socket, server_side=True, do_handshake_on_connect=False)
threading.Thread(target=a.serve_forever, daemon=True).start(); print('pronto', flush=True); b.serve_forever()
