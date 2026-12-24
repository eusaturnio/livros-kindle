# Refaz fontes e ícones do plugin a partir do repositório do Livros. Uso: python3 ferramentas_recursos.py /caminho/livros
import sys, re, io
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
R = sys.argv[1]; P = 'livros.koplugin/'
def salva(f, n, fam, sub):
    for r in list(f['name'].names):
        if r.nameID in (1, 16): r.string = fam
        elif r.nameID in (2, 17): r.string = sub
        elif r.nameID == 4: r.string = fam + ' ' + sub
        elif r.nameID == 6: r.string = fam.replace(' ', '') + '-' + sub.replace(' ', '')
    b, i = 'Bold' in sub, 'Italic' in sub
    o = f['OS/2']; o.usWeightClass = 700 if b else 600 if 'Semi' in sub else 500 if 'Medium' in sub else 400; o.fsSelection = (o.fsSelection & ~0x61) | (0x20 if b else 0) | (1 if i else 0) | (0 if b or i else 0x40); f['head'].macStyle = (1 if b else 0) | (2 if i else 0)
    f.flavor = None; f.save(P + 'fontes/' + n + '.ttf')
def var(arq, w):
    f = TTFont(R + '/vendor/' + arq); ax = {a.axisTag: a.defaultValue for a in f['fvar'].axes}; ax['wght'] = w; return instancer.instantiateVariableFont(f, ax)
for w, n in ((400, 'Regular'), (500, 'Medium'), (600, 'SemiBold'), (700, 'Bold')): salva(var('inter.woff2', w), 'Inter-' + n, 'Inter', n)
for n, a in (('Regular', 'literata-400-normal'), ('Italic', 'literata-400-italic'), ('Bold', 'literata-700-normal')): salva(TTFont(R + '/vendor/' + a + '.woff2'), 'Literata-' + n, 'Literata', n)
for n, a in (('Regular', 'lora-400-normal'), ('Italic', 'lora-400-italic'), ('Bold', 'lora-700-normal')): salva(TTFont(R + '/vendor/' + a + '.woff2'), 'Lora-' + n, 'Lora', n)
for n, a in (('Regular', 'atkinson-400-normal'), ('Italic', 'atkinson-400-italic'), ('Bold', 'atkinson-700-normal')): salva(TTFont(R + '/vendor/' + a + '.woff2'), 'Atkinson-' + n, 'Atkinson', n)
for n, a in (('Regular', 'lexend-400-normal'), ('Bold', 'lexend-700-normal')): salva(TTFont(R + '/vendor/' + a + '.woff2'), 'Lexend-' + n, 'Lexend', n)
for n, a in (('Regular', 'opendyslexic-400-normal'), ('Italic', 'opendyslexic-400-italic'), ('Bold', 'opendyslexic-700-normal')): salva(TTFont(R + '/vendor/' + a + '.woff2'), 'OpenDyslexic-' + n, 'OpenDyslexic', n)
I = dict(re.findall(r"(\w+): '(M[^']+)'", open(R + '/js/util.js').read()))
# desenhados só para o Kindle
I.update(cima='M6 15l6-6 6 6', baixo='M6 9l6 6 6-6', wifi='M2 9c6-5.3 14-5.3 20 0M5.5 13c4-3.4 9-3.4 13 0M9 16.8c1.900-1.500 4.100-1.500 6 0M12 20.200h.01', moon='M20 14.500A8.500 8.500 0 1 1 9.500 4a7 7 0 0 0 10.500 10.500z', sync='M4 12a8 8 0 0 1 13.700-5.600L20 8.700M20 4v4.700h-4.700M20 12a8 8 0 0 1-13.700 5.600L4 15.300M4 20v-4.700h4.700',
    power='M12 3v9M6.500 7a8 8 0 1 0 11 0', bell='M6 10a6 6 0 0 1 12 0c0 5 2 6.500 2 6.500H4S6 15 6 10zM10 20h4', tela='M4 5h16v14H4zM8 15l5-6M12 15.500l4-5', aj='M4 5h16M4 10h16M4 15h16M4 20h16', al='M4 5h16M4 10h10M4 15h14M4 20h8', ac='M4 5h16M7 10h10M5 15h14M8 20h8')
for n in 'cima baixo wifi moon sync power bell tela aj al ac nuvem gear home shelf mark user search tune row grid left right dots x trash check plus minus menu type sun star book folder'.split():
    for s, c in (('', '#000'), ('-b', '#fff')):
        open(P + f'icones/{n}{s}.svg', 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24"><path d="{I[n]}" fill="{c if n == "star" else "none"}" stroke="{c}" stroke-width="{3 if n == "dots" else 1.9}" stroke-linecap="round" stroke-linejoin="round"/></svg>')
