# Ricava gli strati di bagliore (corpo, alone) dal nucleo, dilatandolo glifo per glifo.
import sys, re, numpy as np
from PIL import Image
CORE_PNG, FNT, OUT_PNG, R = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
core = np.array(Image.open(CORE_PNG).split()[3]) >= 128
out = np.zeros_like(core)
r = int(R + 0.5); yy, xx = np.mgrid[-r:r + 1, -r:r + 1]; k = (xx * xx + yy * yy) <= R * R + R * 0.5
for m in re.finditer(r'char id=(\d+) x=(\d+) y=(\d+) width=(\d+) height=(\d+)', open(FNT).read()):
    cid, x, y, w, h = map(int, m.groups())
    if w == 0 or h == 0: continue
    c = core[y:y + h, x:x + w]; o = np.zeros_like(c)
    for dy, dx in zip(*np.nonzero(k)):
        dy -= r; dx -= r
        o[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] |= c[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    out[y:y + h, x:x + w] = o
a = Image.fromarray((out * 255).astype("uint8"))
Image.merge("RGBA", (*Image.new("RGB", a.size, (255, 255, 255)).split(), a)).save(OUT_PNG)
