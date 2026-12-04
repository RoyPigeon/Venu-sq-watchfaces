import sys, json
DATA, OUT = sys.argv[1], sys.argv[2]
LIM = 3.3
STARS = json.load(open(DATA + "/stars.6.json"))["features"]
LINES = json.load(open(DATA + "/constellations.lines.json"))["features"]
CN = {c["id"]: c["properties"]["it"] for c in json.load(open(DATA + "/constellations.json"))["features"]}
def col(bv):
    try: bv = float(bv)
    except: bv = 0.6
    return 0 if bv < 0 else 1 if bv < 0.5 else 2 if bv < 1.1 else 3
st = sorted([(s["properties"]["mag"], s["geometry"]["coordinates"][0] % 360, s["geometry"]["coordinates"][1], col(s["properties"]["bv"]))
             for s in STARS if s["properties"]["mag"] <= LIM])
key = {(round(ra, 2), round(dec, 2)): i for i, (m, ra, dec, c) in enumerate(st)}
segs, names, cidx = [], [], {}
for f in LINES:
    for seg in f["geometry"]["coordinates"]:
        ks = [key.get((round(ra % 360, 2), round(dec, 2))) for ra, dec in seg]
        for a, b in zip(ks, ks[1:]):
            if a is not None and b is not None:
                if f["id"] not in cidx: cidx[f["id"]] = len(names); names.append(CN[f["id"]].upper())
                segs += [a, b, cidx[f["id"]]]
flat = []
for m, ra, dec, c in st: flat += [round(ra * 100), round(dec * 100), round(m * 100), c]
json.dump({"s": flat, "l": segs, "n": names}, open(OUT, "w"), ensure_ascii=False, separators=(",", ":"))
print(len(st), "stelle", len(segs) // 3, "segmenti", len(names), "costellazioni")
print("caratteri:", "".join(sorted(set("".join(names)))))
