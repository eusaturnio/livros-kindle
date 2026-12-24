import glob, shutil
from app import App
shutil.rmtree('/tmp/perfil2', ignore_errors=True); a = App(dir='/tmp/perfil2')
for f in reversed(sorted(glob.glob('/tmp/d??.epub'))): a.livro(f); a.g.wait_for_timeout(30)
a.js("""async()=>{const F=window.Folha,B=F.book,T=Date.now(),by=t=>F.lib.books.find(b=>b.title===t),p=async(t,o)=>{const b=by(t);Object.assign(b,o);await B.save(b)};
const d=by('Dom Casmurro'),x=await B.doc(d.id);d.pos=d.st[Math.floor(d.st.length*.24)];const a=d.pos+3;B.addMark(d,a,a+140,'amarelo',x);B.addMark(d,400,520,'azul',x);d.marks.find(m=>m.c==='azul').nt='Reler depois de terminar o livro.';B.addMark(d,a+400,a+480,'verde',x);d.started=true;d.opened=T;d.nota=5;d.pub={avg:4.3,n:2180};await B.save(d);
const m=by('Os Maias');await p('Os Maias',{started:true,pos:m.st[2],opened:T-9e7,pub:{avg:4.1,n:900}});await p('Memórias Póstumas de Brás Cubas',{done:true,reads:[T-4e9],nota:4.5});await p('Iracema',{done:true,reads:[T-6e9],nota:4});for(const t of ['A Moreninha','Triste Fim de Policarpo Quaresma','Mensagem','Quincas Borba'])await p(t,{pastas:['quero']});for(const t of ['Dom Casmurro','Memórias Póstumas de Brás Cubas'])await p(t,{pastas:['fav']});await p('Iracema',{pastas:['reler']});
const k=i=>F.stats.key(new Date(T-i*864e5));await F.db.kv('metas',{u:'pag',pag:20,min:20});await F.db.kv('dias',Object.fromEntries([14,24,20,31,22,26,20].map((n,i)=>[k(i),{min:n,n,...(n>=20?{ok:1}:{})}])))}""")
print(a.sinc()); a.fim()
