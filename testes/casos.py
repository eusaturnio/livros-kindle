# Gera situações ao acaso e guarda o que o código do Livros (navegador) responde. Uso: python3 casos.py URL saida.jsonl
import sys
from playwright.sync_api import sync_playwright
JS = r"""()=>{const F=window.Folha,N=F.nuvem,R=n=>Math.floor(Math.random()*n),P=a=>a[R(a.length)],C=x=>JSON.parse(JSON.stringify(x)),T=1798000000000;
const mark=()=>{const a=R(900),pg=R(5)===0;return {id:'m'+R(30),a,b:a+1+R(80),c:P(['amarelo','azul','rosa']),s:P(['olá é','x "y"','😀 fim']),t:T+R(1e6),...(R(3)?{}:{nt:P(['nota A','nota B','nota A\nnota B'])}),...(R(6)?{}:{f:R(4)}),...(pg?{pg:1+R(3),r:[[R(100)/1e3,P([.1,.2]),.3,.02]]}:{}),...(R(5)?{}:{fv:1,tg:[P(['a','b']),'c']})}};
const uniq=l=>{const s=new Set();return l.filter(x=>!s.has(x.id)&&s.add(x.id))};
const livro=()=>({id:'L',kind:'texto',title:'Título '+R(2),author:P(['','Eça']),desc:P(['',null,'Sinopse']),nota:P([0,3,4.5]),year:P([null,1899]),pub:P([null,{avg:4.2,n:10}]),genres:P([[],['Romance'],['Romance','Drama']]),pastas:P([[],['quero'],['fav','quero']]),reads:P([[],[T],[T,T+5]]),pos:R(900),started:!!R(2),done:!R(4),opened:R(4)?T+R(1e6):0,len:P([1000,1000,1200]),n:undefined,lay:{al:'just',s:P([28,34])},st:P([[0,100,200],[0,150]]),toc:[],cover:{img:'L:capa',r:1.5,s:P(['#111','#222'])},fitas:P([[],[100],[300,100]]),marks:uniq(Array.from({length:R(6)},mark)),univ:P([undefined,{v:1,n:[{k:1}]},{n:[{k:1},{k:2}]}]),lv:3});
const muda=o=>{const n=livro(),q=C(o);for(const k in q)if(!['id','kind'].includes(k)&&!R(4)&&n[k]!==undefined)q[k]=C(n[k]);if(!R(5))delete q[P(['univ','desc','isbn'])];if(q.marks.length&&R(2))q.marks.splice(R(q.marks.length),1);if(R(2))q.marks=uniq([...q.marks,mark()]);if(q.marks[0]&&R(2))q.marks[0].nt='mudou '+R(3);return q};
const pags=()=>uniq(Array.from({length:R(3)},()=>({id:'L:'+R(4),updated:T+R(99),items:P([[],[{t:'nota',s:'a',id:'i1'}],[{t:'nota',s:'b',id:'i1'},{t:'x',id:'i2',v:[1,2]}]])})));
const bib=()=>({apagados:P([{}, {z:{t:'Z',em:5}}, {y:{t:'Y',em:7,junto:1}}]),pastas:uniq(P([[],[{id:'p1',n:P(['Férias','X'])}],[{id:'p1',n:'Férias'},{id:'p2',n:'B'}]])),metas:P([null,{u:'pag',pag:20,min:20},{u:'min',pag:20,min:30}]),cores:P([null,{azul:{c:'#abc',n:'Oi'}}]),dias:Object.fromEntries(['2026-12-22','2026-12-23','2026-12-24'].filter(()=>R(3)).map(d=>[d,{min:R(80)/4,n:R(30),...(R(2)?{ok:1}:{})}]))});
const out=[];for(let i=0;i<6000;i++){const b={livro:livro(),paginas:pags()},a={livro:muda(b.livro),paginas:R(2)?C(b.paginas):pags()},c={livro:R(6)?muda(b.livro):C(b.livro),paginas:R(2)?C(b.paginas):pags()},base=R(5)?b:null,e=[C(base),C(a),C(c)];out.push(JSON.stringify({q:'junta',e,s:N.canon(C(N.junta(base,C(a),C(c))))}))}
for(let i=0;i<3000;i++){const b=R(5)?bib():null,l=bib(),r=bib(),e=[C(b),C(l),C(r)];out.push(JSON.stringify({q:'bib',e,s:N.canon(C(N.juntaBib(b,l,r)))}))}return out}"""
with sync_playwright() as p:
    b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox', '--use-gl=swiftshader'])
    g = b.new_page(); g.goto(sys.argv[1]); g.wait_for_timeout(4000)
    open(sys.argv[2], 'w').write('\n'.join(g.evaluate(JS)))
