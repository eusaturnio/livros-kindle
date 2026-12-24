# Controla o Livros de verdade no navegador, ligado ao Drive de mentira
from playwright.sync_api import sync_playwright
import base64, json
class App:
    def __init__(s, url='http://localhost:8123/index.html', dir='/tmp/perfil'):
        s.p = sync_playwright().start(); s.c = s.p.chromium.launch_persistent_context(dir, executable_path='/usr/bin/google-chrome', args=['--no-sandbox', '--use-gl=swiftshader', '--enable-unsafe-swiftshader'], viewport=dict(width=500, height=900)); s.g = s.c.pages[0]; s.abre(url)
    def abre(s, url='http://localhost:8123/index.html'):
        s.g.goto(url); s.g.wait_for_timeout(4000)
        s.g.evaluate("""()=>{const F=window.Folha,D=F.drive,G=F.google;D.fetch=(u,o)=>fetch(String(u).replace('https://www.googleapis.com','http://localhost:9080'),{method:o.method,headers:o.headers,body:o.body});D.token=async()=>'app';G.ok=()=>true;D.limits.SMALL=1e9;F.nuvem.on=true;F.nuvem.auto=false;return F.cofre.conf('ligado',true)}""")
    def js(s, f, a=None): return s.g.evaluate(f, a)
    def livro(s, arq):
        return s.js("""async([b,n])=>{const F=window.Folha,u=Uint8Array.from(atob(b),c=>c.charCodeAt(0)),f=new File([u],n),P=await F.formats.open(f),b0=await F.book.create(P,f);F.lib.books.push(b0);await F.book.save(b0);return b0.id}""", [base64.b64encode(open(arq, 'rb').read()).decode(), arq.split('/')[-1]])
    def sinc(s):
        for _ in range(8):
            r = s.js("async()=>{const F=window.Folha;F.lib.closeAll?.();const r=await F.nuvem.roda();return [r,F.nuvem.st,F.nuvem.passo]}")
            if r[0]: return r
            s.g.wait_for_timeout(500)
        return r
    def ficha(s, id): return s.js("async id=>{const {pages,...r}=await window.Folha.db.get('books',id);return JSON.parse(JSON.stringify(r))}", id)
    def fim(s): s.c.close(); s.p.stop()
