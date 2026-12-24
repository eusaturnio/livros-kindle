from app import App
a = App(dir='/tmp/perfil2'); a.sinc(); ids = [a.livro('/tmp/r.pdf'), a.livro('/tmp/q.cbz')]
a.js("""async ids=>{const F=window.Folha,b=F.lib.books.find(x=>x.id===ids[0]);b.marks=[{id:'pdf1',pg:2,a:1,b:1,r:[[0.119,0.1,0.5,0.0226]],s:'Pagina 2 linha 1',c:'verde',t:Date.now()}];b.pos=1;b.started=true;b.opened=Date.now();await F.book.save(b)}""", ids); print(ids, a.sinc()); a.fim()
