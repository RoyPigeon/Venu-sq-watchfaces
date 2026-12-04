# Cifre a 7 segmenti disegnate a mano: segmenti esagonali con le punte smussate.
from PIL import ImageDraw
SEGS = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd",
        "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g", " ": ""}
def seg_polys(x, y, w, h, t):
    """Poligoni dei 7 segmenti di una cifra nel riquadro (x, y, w, h), spessore t."""
    h2 = h / 2; e = t / 2; g = t / 4      # g = piccolo stacco tra segmenti
    k = e * 0.7                           # lunghezza delle punte smussate
    def hor(cx0, cx1, cy):
        return [(cx0 + g, cy), (cx0 + g + k, cy - e), (cx1 - g - k, cy - e), (cx1 - g, cy), (cx1 - g - k, cy + e), (cx0 + g + k, cy + e)]
    def ver(cxx, cy0, cy1):
        return [(cxx, cy0 + g), (cxx + e, cy0 + g + k), (cxx + e, cy1 - g - k), (cxx, cy1 - g), (cxx - e, cy1 - g - k), (cxx - e, cy0 + g + k)]
    L, Rr, T, M, B = x + e, x + w - e, y + e, y + h2, y + h - e
    return {"a": hor(L, Rr, T), "g": hor(L, Rr, M), "d": hor(L, Rr, B),
            "f": ver(L, T, M), "b": ver(Rr, T, M), "e": ver(L, M, B), "c": ver(Rr, M, B)}
from PIL import Image, ImageFilter
S = 4   # disegno in alta risoluzione, poi riduco a pixel netti
def text7_mask(s, w, h, t, gap=3):
    """Maschera (pixel pieni o vuoti) di una stringa a 7 segmenti."""
    width = 0
    for ch in s: width += (t + gap) if ch == ":" else (int(w * 0.7) + gap) if ch == "%" else (w + gap)
    width = int(round(width))
    big = Image.new("L", ((width + 2) * S, (h + 2) * S), 0); d = ImageDraw.Draw(big)
    x = 1
    for ch in s:
        if ch == ":":
            for cy in (h * 0.3, h * 0.7):
                d.rectangle([x * S, (1 + cy - t / 2) * S, (x + t) * S, (1 + cy + t / 2) * S], fill=255)
            x += t + gap
        elif ch == "%":
            q = t + 0.5
            d.rectangle([x * S, 2 * S, (x + q) * S, (2 + q) * S], fill=255)
            d.rectangle([(x + w * 0.7 - q) * S, (h - q) * S, (x + w * 0.7) * S, h * S], fill=255)
            d.line([((x + w * 0.7) * S, 2 * S), (x * S, h * S)], fill=255, width=int(S * 1.6))
            x += int(w * 0.7) + gap
        elif ch == "-":
            # trattino: barretta larga quasi quanto una cifra, all'altezza del segmento centrale
            d.rectangle([(x + 1) * S, (1 + h / 2 - t / 2) * S, (x + w - 1) * S, (1 + h / 2 + t / 2) * S], fill=255)
            x += w + gap
        else:
            polys = seg_polys(x * S, S, w * S, h * S, t * S)
            for sg in SEGS.get(ch, ""):
                d.polygon(polys[sg], fill=255)
            x += w + gap
    small = big.resize((width + 2, h + 2), Image.BOX)
    return small.point(lambda v: 255 if v >= 110 else 0)
def draw_text7(d, s, x, y, w, h, t, col, gap=3, outline=(0, 0, 0)):
    """Disegna sull'immagine di d (ImageDraw) il testo a 7 segmenti con contorno."""
    img = d._image
    m = text7_mask(s, w, h, t, gap)
    if outline:
        o = m.filter(ImageFilter.MaxFilter(3))
        img.paste(outline, (x - 1, y - 1), o)
    img.paste(col, (x - 1, y - 1), m)
    return x + m.width
