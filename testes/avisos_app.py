# o que outro aparelho faz para gerar avisos no Kindle: livro novo e leitura mais adiante
from app import App
import re, time, zipfile
# um livro novo a cada vez: o aplicativo não aceita o mesmo duas vezes
n = time.strftime('%H%M%S'); z = zipfile.ZipFile('/tmp/d03.epub'); w = zipfile.ZipFile('/tmp/novo.epub', 'w')
for i in z.namelist(): d = z.read(i); w.writestr(i, re.sub(rb'(<dc:(?:title|identifier)[^>]*>)[^<]*', rb'\g<1>Livro das ' + n.encode(), d) if i.endswith('.opf') else d.replace(b'</p>', b' ' + n.encode() + b'</p>', 3) if i.endswith('html') else d)
w.close(); a = App(dir='/tmp/perfil2'); a.sinc(); a.livro('/tmp/novo.epub')
a.js("""async()=>{const F=window.Folha,B=F.book,b=F.lib.books.find(x=>x.title==='Os Maias');const o=b.st.filter(x=>Math.abs(x-b.pos)>700);b.pos=o[Math.floor(Math.random()*o.length)];b.started=true;b.done=false;b.opened=Date.now();await B.save(b)}"""); print(a.sinc()); a.fim()
