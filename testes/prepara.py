import json, shutil, sys
from app import App
shutil.rmtree('/tmp/perfil', ignore_errors=True); a = App(); out = {}
for f in ['/tmp/a.epub', '/tmp/b.epub', '/tmp/g.epub'] + sys.argv[1:]: out[f] = a.livro(f); print(f, out[f], flush=True)
# marcações, ponto da leitura e gabarito: posição → texto, segundo o próprio aplicativo
g = a.js("""async ids=>{const F=window.Folha,B=F.book,o={};for(const id of ids){const b=F.lib.books.find(x=>x.id===id),d=await B.doc(id),R=n=>Math.floor(Math.random()*n);if(!d.blocks.length)continue;const t=[];for(let i=0;i<700;i++){const p=R(d.len-60),z=p+1+R(i%3?60:400);t.push([p,z,B.text(d,p,z)])}o[id]={len:d.len,t,pg:Array.from({length:60},()=>{const p=R(d.len);return [p,B.pageOf(b,p)]}),n:B.count(b)};for(let i=0;i<5;i++){const p=R(d.len-300);B.addMark(b,p,p+20+R(150),['amarelo','azul','rosa','verde','roxo'][i],d)}b.marks[0].nt='Nota do celular';b.fitas=[b.st[3]||0];b.pos=b.st[4]||0;b.started=true;b.opened=Date.now();await B.save(b)}await F.db.kv('metas',{u:'pag',pag:20,min:20});await F.db.kv('dias',{'2026-12-23':{min:12,n:21,ok:1}});return o}""", list(out.values()))
print(a.sinc()); json.dump(dict(ids=out, g=g), open('/tmp/gabarito.json', 'w')); a.fim()
