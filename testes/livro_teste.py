# Um EPUB com tudo o que atrapalha uma contagem de letras: itálicos, links, notas, tabela, emojis, espaços, imagens
import zipfile, io, random
from PIL import Image
random.seed(7); W = 'casa rua mãe coração você então além água pão mesmo quando ainda olhos mar noite tempo vida outro sempre nunca hoje José Capitu'.split()
fr = lambda n: ' '.join(random.choice(W) for _ in range(n)).capitalize() + random.choice(['.', '?', '!', '…'])
def par(i):
    t = [fr(random.randint(5, 14)) for _ in range(random.randint(2, 7))]; k = random.randint(0, len(t) - 1); q = i % 11
    if q == 1: t[k] = '<i>' + t[k] + '</i>'
    if q == 2: t[k] = '<b>' + t[k][:9] + '<i>' + t[k][9:] + '</i></b>'
    if q == 3: t[k] += ' 😀 &amp; “aspas” 𝒳 fim.'
    if q == 4: t[k] += '<a href="notas.xhtml#n%d" epub:type="noteref"><sup>%d</sup></a>' % (i % 5, i % 5 + 1)
    if q == 5: t[k] = 'H<sub>2</sub>O &lt;tag&gt; ' + t[k]
    if q == 6: t[k] = '<a href="https://exemplo.com">' + t[k] + '</a>'
    if q == 7: t[k] = t[k][:6] + '<i>' + t[k][6:12] + '</i>' + t[k][12:]
    s = ' '.join(t); return '<blockquote><p>%s</p></blockquote>' % s if q == 9 else '<p>%s</p>' % s
im = io.BytesIO(); Image.effect_mandelbrot((300, 200), (-2, -1, 1, 1), 40).save(im, 'PNG'); cp = io.BytesIO(); Image.linear_gradient('L').resize((400, 600)).save(cp, 'JPEG')
def monta(arq, tit, aut, caps, pars):
    z = zipfile.ZipFile(arq, 'w'); X = '<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><head><title/></head><body>%s</body></html>'
    z.writestr('META-INF/container.xml', '<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="c.opf" media-type="application/oebps-package+xml"/></rootfiles></container>')
    for c in range(caps): z.writestr('c%d.xhtml' % c, X % ('<h1 id="h">Capítulo %d</h1><h2>%s</h2>' % (c + 1, fr(3)) + ''.join(par(i) for i in range(pars)) + ('<hr/><img src="i.png"/><table><tr><th>Nome</th><th>Ano</th></tr><tr><td>Eça</td><td><i>1845</i></td></tr></table><ul><li>um</li><li>dois itens</li></ul>' if c % 2 else '') + '<p style="text-align:center">Fim</p>'))
    z.writestr('notas.xhtml', X % ('<h1>Notas</h1>' + ''.join('<p id="n%d">%d. %s</p>' % (i, i + 1, fr(9)) for i in range(5)))); z.writestr('i.png', im.getvalue()); z.writestr('cp.jpg', cp.getvalue())
    it = ['c%d' % c for c in range(caps)] + ['notas']; z.writestr('nav.xhtml', X % ('<nav epub:type="toc"><ol>' + ''.join('<li><a href="c%d.xhtml">Capítulo %d</a></li>' % (c, c + 1) for c in range(caps)) + '</ol></nav>'))
    z.writestr('c.opf', '<package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>%s</dc:title><dc:creator>%s</dc:creator><dc:language>pt</dc:language><dc:description>Uma sinopse de teste, com algumas linhas para ver como ela aparece no Início do Kindle. Conta a história de alguém que volta para casa depois de muitos anos e encontra tudo mudado, menos o mar.</dc:description></metadata><manifest>' % (tit, aut) + ''.join('<item id="%s" href="%s.xhtml" media-type="application/xhtml+xml"/>' % (i, i) for i in it) + '<item id="nav" href="nav.xhtml" properties="nav" media-type="application/xhtml+xml"/><item id="i" href="i.png" media-type="image/png"/><item id="cp" href="cp.jpg" media-type="image/jpeg" properties="cover-image"/></manifest><spine>' + ''.join('<itemref idref="%s"/>' % i for i in it) + '</spine></package>'); z.close()
monta('/tmp/a.epub', 'A Volta', 'Ana Prado', 6, 40); monta('/tmp/b.epub', 'Outro Mar', 'Ana Prado', 3, 12); monta('/tmp/g.epub', 'O Livro Comprido', 'Bento Lima', 30, 90)
# estante de demonstração: clássicos em domínio público, com texto inventado. Sem capa: o aplicativo cria uma
def limpo(arq, tit, aut, ano, gen, desc, caps=4):
    monta(arq, tit, aut, caps, 14); z = zipfile.ZipFile(arq); o = {n: z.read(n) for n in z.namelist()}; z.close(); s = o['c.opf'].decode()
    import re; s = re.sub('<dc:description>.*?</dc:description>', '<dc:description>%s</dc:description><dc:date>%s</dc:date><dc:subject>%s</dc:subject>' % (desc, ano, gen), s).replace(' properties="cover-image"', '').replace('id="cp"', 'id="xx"'); o['c.opf'] = s.encode(); del o['cp.jpg']; o['c.opf'] = re.sub(rb'<item id="xx"[^>]*>', b'', o['c.opf'])
    z = zipfile.ZipFile(arq, 'w'); [z.writestr(k, v) for k, v in o.items()]; z.close()
D = 'Bento Santiago, já velho e sozinho, decide contar a própria vida. Ele volta à adolescência na Rua de Matacavalos, quando se apaixona pela vizinha Capitu e tenta escapar da promessa da mãe de fazê-lo padre. Anos depois, já casado, uma suspeita começa a corroer tudo.'
C = [('Dom Casmurro', 'Machado de Assis', 1899, 'Romance', D), ('O Cortiço', 'Aluísio Azevedo', 1890, 'Romance', 'A vida apertada e barulhenta de um cortiço no Rio de Janeiro, e a ambição do seu dono.'), ('Memórias Póstumas de Brás Cubas', 'Machado de Assis', 1881, 'Romance', 'Um morto conta a própria vida, sem pressa e sem pena de ninguém.'), ('Os Maias', 'Eça de Queirós', 1888, 'Romance', 'Três gerações de uma família de Lisboa.'), ('Senhora', 'José de Alencar', 1875, 'Romance', 'Aurélia enriquece e compra o marido que a tinha deixado.'), ('Esaú e Jacó', 'Machado de Assis', 1904, 'Romance', 'Dois irmãos gêmeos discordam em tudo, menos no amor por Flora.'), ('A Escrava Isaura', 'Bernardo Guimarães', 1875, 'Romance', 'Isaura foge em busca da liberdade.'), ('Mensagem', 'Fernando Pessoa', 1934, 'Poesia', 'Poemas sobre a história e o destino de Portugal.'), ('Iracema', 'José de Alencar', 1865, 'Romance', 'O encontro de Iracema e Martim no Ceará.'), ('O Ateneu', 'Raul Pompeia', 1888, 'Romance', 'As lembranças de um menino num internato.'), ('A Moreninha', 'Joaquim Manuel de Macedo', 1844, 'Romance', 'Uma aposta entre amigos vira amor.'), ('Clara dos Anjos', 'Lima Barreto', 1948, 'Romance', 'Clara mora no subúrbio do Rio e se deixa enganar.'), ('Quincas Borba', 'Machado de Assis', 1891, 'Romance', 'Rubião herda uma fortuna, um cachorro e uma filosofia.'), ('Triste Fim de Policarpo Quaresma', 'Lima Barreto', 1915, 'Romance', 'Um patriota leva as suas ideias a sério demais.'), ('O Guarani', 'José de Alencar', 1857, 'Romance', 'Peri protege Ceci e a família dela.')]
for i, c in enumerate(C): limpo('/tmp/d%02d.epub' % i, *c)
