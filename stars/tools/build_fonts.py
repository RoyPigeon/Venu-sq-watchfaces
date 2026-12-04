# Genera i caratteri BMFont (pixel pieni, senza antialias) per Stars.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from seg7 import text7_mask
OUT = sys.argv[1]
def write_font(name, glyphs, line_h, base):
    """glyphs: lista (char, maschera L, xoffset, yoffset, xadvance)."""
    W = sum(g[1].width + 2 for g in glyphs); H = max(g[1].height for g in glyphs) + 2
    page = Image.new("RGBA", (W, H), (255, 255, 255, 0)); x = 1; rows = []
    for ch, m, xo, yo, adv in glyphs:
        page.paste((255, 255, 255, 255), (x, 1), m)
        rows.append('char id=%d x=%d y=1 width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15'
                    % (ord(ch), x, m.width, m.height, xo, yo, adv))
        x += m.width + 2
    page.save("%s/%s.png" % (OUT, name))
    with open("%s/%s.fnt" % (OUT, name), "w") as f:
        f.write('info face="%s" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1\n' % (name, line_h))
        f.write('common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0\n' % (line_h, base, W, H))
        f.write('page id=0 file="%s.png"\n' % name)
        f.write('chars count=%d\n' % len(rows)); f.write("\n".join(rows) + "\n")
def seg_font(name, chars, w, h, t, gap, outline):
    gl = []
    for ch in chars:
        m = text7_mask(ch, w, h, t, gap)
        if outline: m = m.filter(ImageFilter.MaxFilter(3))
        adv = (t + gap) if ch == ":" else (int(w * 0.7) + gap) if ch == "%" else (w + gap)
        gl.append((ch, m, 0, 0, adv))
    write_font(name, gl, h + 2, h + 2)
def ttf_font(name, path, size, chars):
    f = ImageFont.truetype(path, size); asc, desc = f.getmetrics(); gl = []
    for ch in chars:
        adv = round(f.getlength(ch))
        if ch == " ":
            gl.append((ch, Image.new("L", (1, 1), 0), 0, 0, adv)); continue
        im = Image.new("L", (size * 2, asc + desc + 4), 0); d = ImageDraw.Draw(im); d.fontmode = "1"
        d.text((size // 2, asc), ch, font=f, fill=255, anchor="ls")
        bb = im.getbbox(); m = im.crop(bb)
        gl.append((ch, m, bb[0] - size // 2, bb[1], adv))
    write_font(name, gl, asc + desc, asc)
seg_font("seg_big", "0123456789:-", 11, 20, 3, 2, False)
seg_font("seg_big_o", "0123456789:-", 11, 20, 3, 2, True)
seg_font("seg_small", "0123456789%-", 10, 18, 3, 2, False)
seg_font("seg_small_o", "0123456789%-", 10, 18, 3, 2, True)
LIB = "/usr/share/fonts/truetype/liberation/LiberationSansNarrow-"
ttf_font("label", LIB + "Regular.ttf", 10, "ABCDEFGHILMNOPQRSTUV ")
ttf_font("planet", LIB + "Regular.ttf", 9, "MVGSaceinortuv")
ttf_font("cardinal", LIB + "Bold.ttf", 11, "NESO")
