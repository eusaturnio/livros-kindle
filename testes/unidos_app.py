# dois aparelhos com o mesmo livro. 1: cria a segunda cópia; 2: o aplicativo sincroniza e une as duas
from app import App
import sys
a = App(dir='/tmp/perfil2')
if sys.argv[1] == '1':
    # como se outro aparelho tivesse posto o mesmo livro: cópia com outro identificador e sem impressão digital igual ainda
    print(a.js("""async()=>{const F=window.Folha,B=F.book,b=F.lib.books.find(x=>x.title==='O Ateneu'),d=await B.doc(b.id),id='zz'+b.id,cp=JSON.parse(JSON.stringify({...b,id,dig:'espera'}));for(const [k,v] of Object.entries(b))if(v instanceof Blob)cp[k]=v;const c=await F.db.get('blobs',b.cover.img);cp.cover={...b.cover,img:id+':capa'};await F.db.put('blobs',{...c,id:id+':capa'});await F.db.put('docs',{...(await F.db.get('docs',b.id)),id});B.setPages(cp);F.lib.books.push(cp);await B.save(cp);return [b.id,id]}"""), a.sinc())
else:
    print(a.js("""async()=>{const F=window.Folha,l=F.lib.books.filter(x=>x.title==='O Ateneu');const z=l.find(x=>x.id.startsWith('zz')),o=l.find(x=>x!==z);if(z){z.dig=o.dig;await F.book.save(z)}return l.length}"""), a.sinc(), a.js("()=>window.Folha.lib.books.filter(x=>x.title==='O Ateneu').map(b=>[b.id,b.pos,(b.marks||[]).map(m=>m.s)])"))
a.fim()
