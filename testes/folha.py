import sys, glob, os
from PIL import Image
l = sorted(glob.glob('/tmp/fotos/%s*.png' % (sys.argv[1] if len(sys.argv) > 1 else ''))); n = int(sys.argv[2]) if len(sys.argv) > 2 else 4
w = Image.new('L', (n * 610, ((len(l) + n - 1) // n) * 810), 128)
for i, f in enumerate(l): w.paste(Image.open(f).convert('L').resize((600, 800)), ((i % n) * 610, (i // n) * 810))
w.save('/tmp/folha.png'); print([os.path.basename(f) for f in l])
