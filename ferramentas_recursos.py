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
I = dict(re.findall(r"(\w+): '(M[^']+)'", open(R + '/js/util.js').read()))
for n in 'nuvem gear home shelf mark user search tune row grid left right dots x trash check plus minus menu type sun star book folder'.split():
    for s, c in (('', '#000'), ('-b', '#fff')):
        open(P + f'icones/{n}{s}.svg', 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24"><path d="{I[n]}" fill="{c if n == "star" else "none"}" stroke="{c}" stroke-width="{3 if n == "dots" else 1.9}" stroke-linecap="round" stroke-linejoin="round"/></svg>')
