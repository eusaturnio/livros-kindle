# o que outro aparelho faz para gerar avisos no Kindle: livro novo e leitura mais adiante
from app import App
a = App(dir='/tmp/perfil2'); a.sinc(); a.livro('/tmp/g.epub')
a.js("""async()=>{const F=window.Folha,B=F.book,b=F.lib.books.find(x=>x.title==='Os Maias');b.pos=b.st[6]||b.st.at(-1);b.started=true;b.done=false;b.opened=Date.now();await B.save(b)}"""); print(a.sinc()); a.fim()
