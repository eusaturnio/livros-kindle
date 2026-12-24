from app import App
import sys
a = App(dir='/tmp/perfil2')
if sys.argv[1] == '1':
    print(a.js("""async()=>{const F=window.Folha,B=F.book,b=F.lib.books.find(x=>x.title==='Senhora'),d=await B.doc(b.id);B.addMark(b,500,560,'azul',d);b.marks[b.marks.length-1].id='celular1';b.nota=3.5;b.pos=300;b.started=true;b.opened=Date.now()+5000;await B.save(b);const k=F.stats.key(),q=await F.db.kv('dias');q[k].n+=4;await F.db.kv('dias',q);await F.stats.load();const g=F.lib.books.find(x=>x.title==='O Guarani');F.lib.books=F.lib.books.filter(x=>x!==g);await B.remove(g);return q[k].n}""")); print(a.sinc())
else:
    print(a.sinc()); print(a.js("()=>{const b=window.Folha.lib.books.find(x=>x.title==='Senhora');return [b.marks.map(m=>m.id+':'+m.c+':'+m.nt).sort(),b.pos,b.pastas,b.nota]}"), a.js("async()=>(await window.Folha.db.kv('dias'))[window.Folha.stats.key()]"), a.js("()=>window.Folha.lib.books.length"))
a.fim()
