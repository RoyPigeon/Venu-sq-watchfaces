# Rigenera un carattere BMFont sostituendo i glifi con osifont (libero), mantenendo
# identiche le metriche (cella, offset, avanzamento) e lo spessore del tratto.
import sys, re
from PIL import Image, ImageDraw, ImageFont, ImageFilter
TTF, FNT, OUTDIR = sys.argv[1], sys.argv[2], sys.argv[3]
src = open(FNT).read()
page_name = re.search(r'file="([^"]+)"', src).group(1)
import os
page = Image.open(os.path.join(os.path.dirname(FNT), page_name)).convert("RGBA")
alpha = page.split()[3]
soft = len(set(alpha.getdata())) > 2               # carattere con bordi sfumati?
new_alpha = Image.new("L", page.size, 0)
S = 8                                              # sovracampionamento
font = ImageFont.truetype(TTF, 60 * S // 4)
cache = {}
def render(ch, stroke):
    k = (ch, stroke)
    if k not in cache:
        im = Image.new("L", (90 * S, 90 * S), 0)
        ImageDraw.Draw(im).text((10 * S, 10 * S), ch, font=font, fill=255, stroke_width=stroke, stroke_fill=255)
        cache[k] = im.crop(im.getbbox())
    return cache[k]
for m in re.finditer(r'char id=(\d+) x=(\d+) y=(\d+) width=(\d+) height=(\d+)', src):
    cid, x, y, w, h = map(int, m.groups())
    if w == 0 or h == 0 or chr(cid) == " ": continue
    orig = alpha.crop((x, y, x + w, y + h))
    bb = orig.point(lambda v: 255 if v >= 128 else 0).getbbox()
    if not bb: continue
    bw, bh = bb[2] - bb[0], bb[3] - bb[1]
    target = sum(1 for v in orig.crop(bb).getdata() if v >= 128) / (bw * bh)
    best = None
    for stroke in range(0, 40):
        g = render(chr(cid), stroke).resize((bw, bh), Image.BOX)
        cov = sum(1 for v in g.getdata() if v >= 128) / (bw * bh)
        err = abs(cov - target)
        if best is None or err < best[0]: best = (err, g)
        if cov > target + 0.05: break
    g = best[1]
    if not soft: g = g.point(lambda v: 255 if v >= 128 else 0)
    new_alpha.paste(g, (x + bb[0], y + bb[1]))
out = Image.merge("RGBA", (*Image.new("RGB", page.size, (255, 255, 255)).split(), new_alpha))
out.save(os.path.join(OUTDIR, page_name))
