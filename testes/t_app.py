import json
from app import App
k = json.load(open('/tmp/kindle.json')); a = App(dir='/tmp/perfil2'); print(a.sinc()); f = a.ficha(k['id'])
ig = lambda x, y: json.dumps(x, sort_keys=True) == json.dumps(y, sort_keys=True)
for c in ('pos', 'started', 'done', 'opened', 'marks', 'fitas', 'nota', 'pastas', 'st', 'cover'): print(c, 'igual' if ig(f.get(c), k['livro'].get(c)) else ('DIFERENTE', f.get(c), k['livro'].get(c)))
t = a.js("async id=>{const F=window.Folha,b=F.lib.books.find(x=>x.id===id),d=await F.book.doc(id),m=b.marks[b.marks.length-1];return [m.s,F.book.text(d,m.a,m.b),F.book.pageOf(b,b.pos)]}", k['id']); print(t, t[0] == t[1])
d = a.js("()=>window.Folha.db.kv('dias')"); print('dias', {q: d.get(q, {}).get('n') for q in k['dias']} == {q: v.get('n') for q, v in k['dias'].items()}); a.fim()
