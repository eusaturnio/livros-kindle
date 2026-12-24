# Publica no servidor de testes uma versão do plugin. Uso: github_falso.py igual|nova|estragada|quebrada|trava
import os, sys, json, hashlib, urllib.request
P = '/home/claude/livros-kindle/livros.koplugin'; m = sys.argv[1]; fs = {}
for d, _, ns in os.walk(P):
    for n in ns: p = os.path.join(d, n); fs[os.path.relpath(p, P)] = open(p, 'rb').read()
if m != 'igual': fs['versao.lua'] = b'return { v = "1.0.%d", data = "2026-12-25" }\n' % {'nova': 1, 'estragada': 2, 'quebrada': 3, 'trava': 4}[m]; fs['novidade.txt'] = m.encode()
if m == 'quebrada': fs['livros_app.lua'] = b'error("versao com defeito")\n'
if m == 'trava': fs['livros_app.lua'] += b'\n'; fs['livros_app.lua'] = fs['livros_app.lua'].replace(b'return App\n', b'os.exit(139)\nreturn App\n')
R = 'eusaturnio/livros-kindle'; sha = lambda b: hashlib.sha1(b'blob %d\0' % len(b) + b).hexdigest(); j = lambda o: json.dumps(o).encode().hex(); c = hashlib.sha1(m.encode()).hexdigest()
g = {f'repos/{R}/commits/main': j(dict(sha=c, commit=dict(message='Letras mais nítidas e estante mais rápida\n\ndetalhes', tree=dict(sha='T' + c)))), f'repos/{R}/git/trees/T{c}': j(dict(truncated=False, tree=[dict(path='README.md', type='blob', sha='x')] + [dict(path='livros.koplugin/' + n, type='blob', sha=sha(b)) for n, b in fs.items()]))}
for n, b in fs.items(): g[f'raw/{R}/{c}/livros.koplugin/{n}'] = (b + b'x' if m == 'estragada' and n == 'novidade.txt' else b).hex()
urllib.request.urlopen('http://localhost:9080/_estado', json.dumps(dict(github=g)).encode()); print('publicada', m, len(fs), 'arquivos')
