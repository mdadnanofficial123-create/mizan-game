"""Makes the small streets and the building plots of the island from data/world/layout.json.
python tools/world/make_world.py        Writes streets.json and plots.json beside it and checks them.
python tools/world/make_world.py mecca  The same for the small map in data/world/mecca."""
import json, math, os, random, sys
from collections import defaultdict
import numpy as np
from PIL import Image, ImageDraw
from off_road import reach as onto_road
from shape import DATA, coast, height, length, load, noise, smooth

PLACE = sys.argv[1] + "/" if len(sys.argv) > 1 else ""
L = load(PLACE + "layout.json")
KINDS = L["road_kinds"]
X0, Z0, X1, Z1 = L["frame"]
rng = random.Random(41)
MAIN = ("motorway", "highway", "avenue", "track")

def mask(polys, grow=0):
    """A picture of the island, one dot for each metre."""
    im = Image.new("L", (X1 - X0, Z1 - Z0), 0)
    d = ImageDraw.Draw(im)
    for p in polys:
        q = [(x - X0, z - Z0) for x, z in p]
        d.polygon(q, fill=1)
        if grow:
            d.line(q + q[:2], fill=1, width=int(grow * 2), joint="curve")
    return im

def stroke(d, line, half, fill=1):
    q = [(x - X0, z - Z0) for x, z in line]
    d.line(q, fill=fill, width=max(1, int(round(half * 2))), joint="curve")
    for x, z in (q[0], q[-1]):
        d.ellipse((x - half, z - half, x + half, z + half), fill=fill)

def at(a, x, z):
    i, j = int(z - Z0), int(x - X0)
    return a[i, j] if 0 <= i < a.shape[0] and 0 <= j < a.shape[1] else 0

land_im = mask([coast(L)] + [smooth(i["outline"], True) for i in L["islands"]])
LAND = np.array(land_im)
water_im = Image.new("L", land_im.size, 0)
wd = ImageDraw.Draw(water_im)
for r in L["rivers"]:
    if r.get("dry"):
        continue
    line = smooth(r["points"], False, 6.0)
    for a, b in zip(line, line[1:]):
        stroke(wd, [a[:2], b[:2]], (a[2] + b[2]) / 4)
for k in L["lakes"]:
    if not k.get("dry"):
        wd.polygon([(x - X0, z - Z0) for x, z in smooth(k["outline"], True)], fill=1)
WATER = np.array(water_im) | (1 - LAND)

# --- Lines -------------------------------------------------------------------
lines = []  # {pts, kind, name, main, district}
def add(pts, kind, name="", main=True, district="", fixed=""):
    lines.append({"pts": np.array(pts, float)[:, :2], "kind": kind, "name": name, "main": main, "district": district, "fixed": fixed})

for r in L["roads"]:
    p = smooth(r["points"], r.get("closed", False), 7.0)
    if r.get("closed"):
        p = np.vstack([p, p[:1]])
    add(p, r["kind"], r["name"])

# The streets of the present city, node for node.
P = L.get("present_city", {"missing": []})  # Only the island has it.
gone = {tuple(m) for m in P["missing"]} | {(c, d, a, b) for a, b, c, d in P["missing"]}
spot = lambda c, r: (P["columns"][c - P["first"]], P["rows"][r - P["first"]])
for c in range(-2, 7) if "columns" in P else ():
    for r in range(-2, 7):
        for dc, dr in ((1, 0), (0, 1)):
            e = (c, r, c + dc, r + dr)
            if c + dc < 7 and r + dr < 7 and e not in gone:
                add([spot(c, r), spot(c + dc, r + dr)], "street", "", True, "present", "%d,%d>%d,%d" % e)

def inside_of(d):
    return np.array(mask([d["outline"]])), np.array(mask([d["outline"]], 46))

def warped(d):
    s = d["streets"]
    o = np.array(d["outline"], float)
    mid = (o.min(0) + o.max(0)) / 2
    far = np.linalg.norm(o - mid, axis=1).max() + 60
    t = math.radians(s.get("turn", 0))
    seed = sum(map(ord, d["id"]))
    def cuts(cell):
        out, v = [], -far + rng.random() * cell * 0.5
        while v < far:
            out.append(v)
            v += cell * rng.uniform(0.72, 1.36)
        return out
    us, vs = cuts(s["cell"][0]), cuts(s["cell"][1])
    def place(u, v):
        x = mid[0] + u * math.cos(t) - v * math.sin(t)
        z = mid[1] + u * math.sin(t) + v * math.cos(t)
        b = s["bend"]
        return [x + b * noise(x, z, 260, seed) + b * 0.35 * noise(x, z, 110, seed + 2), z + b * noise(x, z, 240, seed + 1) + b * 0.35 * noise(x, z, 120, seed + 3)]
    for along, across, flip in ((us, vs, False), (vs, us, True)):
        for w in across:
            shift = 0.0
            for a, b in zip(along, along[1:]):
                if rng.random() < s["drop"] * (1.0 if not flip else 1.5):
                    continue
                n = max(2, int((b - a) / 7))
                pts = [place(*((w, a + (b - a) * i / n) if flip else (a + (b - a) * i / n, w))) for i in range(n + 1)]
                add([[float(q[0]), float(q[1])] for q in pts], "street", "", False, d["id"])

def cells(d):
    """Alleys: the edges between uneven cells, as they grow round courtyards."""
    s = d["streets"]
    o = np.array(d["outline"], float)
    lo, hi = o.min(0) - 90, o.max(0) + 90
    c = s["cell"][0]
    pts = []
    for i in range(int((hi[0] - lo[0]) / c)):
        for j in range(int((hi[1] - lo[1]) / c)):
            pts.append((lo[0] + (i + 0.5 + (j % 2) * 0.35 + rng.uniform(-0.36, 0.36)) * c, lo[1] + (j + 0.5 + rng.uniform(-0.36, 0.36)) * c))
    pts = np.array(pts)
    seen = {}
    for i, p in enumerate(pts):
        near = [k for k in np.argsort(((pts - p) ** 2).sum(1))[1:22]]
        poly = [(p[0] - 3 * c, p[1] - 3 * c, -1), (p[0] + 3 * c, p[1] - 3 * c, -1), (p[0] + 3 * c, p[1] + 3 * c, -1), (p[0] - 3 * c, p[1] + 3 * c, -1)]
        for k in near:  # Cut the cell along the middle line to each neighbour. Each corner knows who made the side that starts there.
            q = pts[k]
            m, n = (p + q) / 2, q - p
            side = lambda v: (v[0] - m[0]) * n[0] + (v[1] - m[1]) * n[1]
            new = []
            for a, b in zip(poly, poly[1:] + poly[:1]):
                sa, sb = side(a), side(b)
                if sa <= 0:
                    new.append(a)
                if (sa <= 0) != (sb <= 0):
                    f = sa / (sa - sb)
                    new.append((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, k if sa <= 0 else a[2]))
            poly = new
            if not poly:
                break
        for a, b in zip(poly, poly[1:] + poly[:1]):
            if a[2] >= 0:
                seen[(min(i, a[2]), max(i, a[2]))] = (a[:2], b[:2])
    for a, b in seen.values():
        if rng.random() < s["drop"]:
            continue
        a, b = np.array(a), np.array(b)
        long = np.linalg.norm(b - a)
        if long < 3:
            add([a, b], "alley", "", False, d["id"])
            continue
        n = np.array([-(b - a)[1], (b - a)[0]]) / long
        add([a, a + (b - a) * 0.5 + n * rng.uniform(-0.09, 0.09) * long, b], "alley", "", False, d["id"])

DIST = {d["id"]: d for d in L["districts"]}
CORE, WIDE = {}, {}
for d in L["districts"]:
    if "streets" in d:
        CORE[d["id"]], WIDE[d["id"]] = inside_of(d)
        (cells if d["streets"]["how"] == "alleys" else warped)(d)

# Small streets stop at water, at the end of their district and at the motorway.
motor = Image.new("L", land_im.size, 0)
md = ImageDraw.Draw(motor)
for l in lines:
    if l["kind"] == "motorway":
        stroke(md, l["pts"], 26)
for r in L["rails"]:
    if not r.get("present"):
        stroke(md, smooth(r["points"], False, 7.0), 11)
def keep_free(d):
    """The ground of the present city, or what the layout keeps free itself."""
    if "columns" in P:
        d.rectangle((-228 - X0, -228 - Z0, 228 - X0, 347 - Z0), fill=1)
        d.rectangle((-352 - X0, 150 - Z0, -222 - X0, 560 - Z0), fill=1)
    for o in L.get("keep_free", []):
        d.polygon([(x - X0, z - Z0) for x, z in o["outline"]], fill=1)
keep_free(md)
MOTOR = np.array(motor)
shore = np.array(water_im) | (1 - LAND)
kept = []
for l in lines:
    if l["main"]:
        kept.append(l)
        continue
    run = []
    for a, b in list(zip(l["pts"], l["pts"][1:])) + [(None, None)]:
        ok = a is not None
        if ok:
            for f in np.linspace(0, 1, max(2, int(np.linalg.norm(b - a) / 3))):
                q = a + (b - a) * f
                ok = ok and at(WIDE[l["district"]], *q) and not at(shore, *q) and not at(MOTOR, *q)
        if ok:
            run = run or [a]
            run.append(b)
        elif run:
            kept.append(dict(l, pts=np.array(run)))
            run = []
lines = kept

# --- Graph: cut every line where it meets another ----------------------------
def graph(lines):
    grid = defaultdict(list)
    for i, l in enumerate(lines):
        for k, (a, b) in enumerate(zip(l["pts"], l["pts"][1:])):
            for gx in range(int(min(a[0], b[0]) // 40), int(max(a[0], b[0]) // 40) + 1):
                for gz in range(int(min(a[1], b[1]) // 40), int(max(a[1], b[1]) // 40) + 1):
                    grid[gx, gz].append((i, k))
    cuts = defaultdict(list)
    done = set()
    for cell in grid.values():
        for m, (i, k) in enumerate(cell):
            for j, q in cell[m + 1:]:
                if (i == j) or ((i, k), (j, q)) in done:
                    continue
                done.add(((i, k), (j, q)))
                a, b = lines[i]["pts"][k:k + 2]
                c, d = lines[j]["pts"][q:q + 2]
                r, s = b - a, d - c
                den = r[0] * s[1] - r[1] * s[0]
                if abs(den) < 1e-9:
                    continue
                t = ((c - a)[0] * s[1] - (c - a)[1] * s[0]) / den
                u = ((c - a)[0] * r[1] - (c - a)[1] * r[0]) / den
                if -1e-6 <= t <= 1 + 1e-6 and -1e-6 <= u <= 1 + 1e-6:
                    cuts[i].append((k + t, a + r * t))
                    cuts[j].append((q + u, a + r * t))
    # An end that nearly touches another line is joined to it.
    for i, l in enumerate(lines):
        for end, place in ((0, 0.0), (-1, len(l["pts"]) - 1.0)):
            p = l["pts"][end]
            best = (13.0 if l["main"] else 9.0, None)
            for gx in (-1, 0, 1):
                for gz in (-1, 0, 1):
                    for j, q in grid.get((int(p[0] // 40) + gx, int(p[1] // 40) + gz), []):
                        if j == i:
                            continue
                        c, d = lines[j]["pts"][q:q + 2]
                        f = np.clip(np.dot(p - c, d - c) / max(np.dot(d - c, d - c), 1e-9), 0, 1)
                        far = np.linalg.norm(p - c - (d - c) * f)
                        if far < best[0]:
                            best = (far, (j, q + f, c + (d - c) * f))
            if best[1]:
                j, f, where = best[1]
                cuts[j].append((f, where))
                cuts[i].append((place, where))
    pieces = []
    for i, l in enumerate(lines):
        p = l["pts"]
        marks = sorted(cuts[i], key=lambda c: c[0])
        marks = [(0.0, p[0])] * int(not marks or marks[0][0] > 0.02) + marks + [(len(p) - 1.0, p[-1])] * int(not marks or marks[-1][0] < len(p) - 1.02)
        for (f, a), (g, b) in zip(marks, marks[1:]):
            mid = [p[k] for k in range(int(math.floor(f + 1e-6)) + 1, int(math.ceil(g - 1e-6)))]
            q = np.array([a] + mid + [b])
            if length(q) > 0.5:
                pieces.append(dict(l, pts=q))
    return pieces

pieces = graph(lines)

# Join ends that lie close together into one node. Nodes on main roads stay where they are.
ends = []
for i, e in enumerate(pieces):
    ends += [(e["pts"][0], i, 0), (e["pts"][-1], i, 1)]
boss = list(range(len(ends)))
def root(i):
    while boss[i] != i:
        boss[i] = boss[boss[i]]
        i = boss[i]
    return i
near = defaultdict(list)
for i, (p, k, _) in enumerate(ends):
    near[int(p[0] // 14), int(p[1] // 14)].append(i)
for i, (p, k, _) in enumerate(ends):
    for gx in (-1, 0, 1):
        for gz in (-1, 0, 1):
            for j in near[int(p[0] // 14) + gx, int(p[1] // 14) + gz]:
                if j <= i:
                    continue
                both = pieces[k]["main"] and pieces[ends[j][1]]["main"]
                old = pieces[k]["fixed"] and pieces[ends[j][1]]["fixed"]
                small = pieces[k]["kind"] == "alley" and pieces[ends[j][1]]["kind"] == "alley"
                if np.linalg.norm(p - ends[j][0]) < (1.0 if old else 9.0 if both else 7.0 if small else 13.0):
                    boss[root(j)] = root(i)
groups = defaultdict(list)
for i in range(len(ends)):
    groups[root(i)].append(i)
where, node_of = {}, {}
for g, members in groups.items():
    strong = [i for i in members if pieces[ends[i][1]]["fixed"]] or [i for i in members if pieces[ends[i][1]]["main"]] or members
    where[g] = np.mean([ends[i][0] for i in strong], 0)
    for i in members:
        node_of[ends[i][1], ends[i][2]] = g
edges = []
seen = {}
for i, e in enumerate(pieces):
    a, b = node_of[i, 0], node_of[i, 1]
    p = e["pts"].copy()
    long = length(p)
    if a == b and long < 60:
        continue
    # Move the ends to the node, and let the line follow softly.
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]) / long
    p += np.outer(1 - s, where[a] - p[0]) + np.outer(s, where[b] - p[-1])
    key = (min(a, b), max(a, b))
    if key in seen and abs(length(seen[key]["pts"]) - length(p)) < 12:
        if e["main"] and not seen[key]["main"]:
            seen[key].update(pts=p, kind=e["kind"], name=e["name"], main=True, a=a, b=b, district=e["district"], fixed=e["fixed"])
        continue
    seen[key] = dict(e, pts=p, a=a, b=b)
    edges.append(seen[key])

def ways(edges):
    w = defaultdict(list)
    for e in edges:
        w[e["a"]].append(e)
        w[e["b"]].append(e)
    return w

# Clear away: pieces that hug a main road, loose ends, islands of streets nobody can reach.
near_main = Image.new("L", land_im.size, 0)
nd = ImageDraw.Draw(near_main)
for e in edges:
    if e["main"] and e["kind"] != "track":
        stroke(nd, e["pts"], KINDS[e["kind"]]["half"] + 13)
HUG = np.array(near_main)
def bad(e):
    if e["main"]:
        return False
    s = [at(HUG, *q) for q in e["pts"][1:-1]] or [0]
    out = [at(CORE[e["district"]], *q) for q in e["pts"]]
    return length(e["pts"]) > 24 and np.mean(s) > 0.62 or (np.mean(out) < 0.3 and length(e["pts"]) > 60)
edges = [e for e in edges if not bad(e)]
while True:
    w = ways(edges)
    drop = [e for e in edges if not e["main"] and any(len(w[n]) == 1 and (length(e["pts"]) < 38 or not at(CORE[e["district"]], *where[n]) or DIST[e["district"]]["streets"]["how"] == "blocks") for n in (e["a"], e["b"]))]
    if not drop:
        break
    gone_ids = {id(e) for e in drop}
    edges = [e for e in edges if id(e) not in gone_ids]
w = ways(edges)
reach, todo = set(), [next((e["a"] for e in edges if e["fixed"]), edges[0]["a"])]
while todo:
    n = todo.pop()
    if n in reach:
        continue
    reach.add(n)
    todo += [e["b"] if e["a"] == n else e["a"] for e in w[n]]
lost = [e for e in edges if e["a"] not in reach]
lost_main = [e["name"] for e in lost if e["main"]]
edges = [e for e in edges if e["a"] in reach]

# Two short pieces in a row without a side street are one street.
def merge(edges):
    while True:
        w = ways(edges)
        for n, es in w.items():
            if len(es) == 2 and es[0] is not es[1] and es[0]["kind"] == es[1]["kind"] and es[0]["name"] == es[1]["name"] and not es[0]["fixed"] and not es[1]["fixed"]:
                p, q = es
                a = p["pts"] if p["b"] == n else p["pts"][::-1]
                b = q["pts"] if q["a"] == n else q["pts"][::-1]
                s, t = (p["a"] if p["b"] == n else p["b"]), (q["b"] if q["a"] == n else q["a"])
                if s == t or length(a) + length(b) > 420:
                    continue
                p.update(pts=np.vstack([a, b[1:]]), a=s, b=t)
                edges = [e for e in edges if e is not q]
                break
        else:
            return edges
edges = merge(edges)

def thin(p, tol=0.18):
    """Leaves out points that lie on the way anyway."""
    keep = [0, len(p) - 1]
    stack = [(0, len(p) - 1)]
    while stack:
        i, j = stack.pop()
        if j - i < 2:
            continue
        d = p[j] - p[i]
        n = np.linalg.norm(d)
        q = p[i + 1:j] - p[i]
        far = np.abs(q[:, 0] * d[1] - q[:, 1] * d[0]) / n if n > 1e-6 else np.linalg.norm(q, axis=1)
        k = int(far.argmax())
        if far[k] > tol:
            keep.append(i + 1 + k)
            stack += [(i, i + 1 + k), (i + 1 + k, j)]
    return p[sorted(keep)]

w = ways(edges)
order = sorted({n for e in edges for n in (e["a"], e["b"])}, key=lambda n: (round(where[n][1] / 64), where[n][0]))
number = {n: i for i, n in enumerate(order)}
STREET_NAMES = ["Jasmine", "Cedar", "Lamp", "Well", "Copper", "Weavers'", "Almond", "Olive", "Dove", "Fig", "Mill", "Rain", "Silk", "Salt", "Star", "Garden", "Potters'", "Falcon", "Date", "Honey", "Ink", "Mercy", "Amber", "Reed", "Saffron", "Thyme", "Pearl", "Rose", "Swift", "Cypress", "Mint", "Quiet", "Carpenters'", "Heron", "Myrtle", "Scholars'", "Tamarind", "Bridge", "Sparrow", "Musk"]
out_edges = []
for e in edges:
    p = thin(e["pts"])
    wet = [bool(at(WATER, *(a + (b - a) * f))) for a, b in zip(p, p[1:]) for f in np.linspace(0, 1, max(2, int(np.linalg.norm(b - a) / 4)))]
    name = e["name"]
    if not name and not e["fixed"]:
        ending = "Alley" if e["kind"] == "alley" else ("Crescent" if length(p) > 1.25 * np.linalg.norm(p[-1] - p[0]) else "Street")
        name = STREET_NAMES[(number[e["a"]] * 7 + number[e["b"]]) % len(STREET_NAMES)] + " " + ending
    o = {"a": number[e["a"]], "b": number[e["b"]], "kind": e["kind"], "name": name, "district": e["district"], "long": round(length(p), 1), "line": [[round(float(x), 1), round(float(z), 1)] for x, z in p]}
    if any(wet):
        o["bridge"] = True
    if e["fixed"]:
        o["old"] = e["fixed"]
    out_edges.append(o)
out_nodes = []
for n in order:
    kinds = {e["kind"] for e in w[n]}
    kind = "interchange" if "motorway" in kinds and len(kinds) > 1 else ("lights" if "avenue" in kinds and len(w[n]) >= 3 and len(kinds - {"alley"}) else ("end" if len(w[n]) == 1 else "junction"))
    out_nodes.append([round(float(where[n][0]), 1), round(float(where[n][1]), 1), kind])

# Where a railway and a road cross, one of them needs a bridge.
crossings = []
for r in L["rails"]:
    if r.get("present"):
        continue
    line = smooth(r["points"], False, 10.0)
    for i, e in enumerate(out_edges):
        for a, b in zip(e["line"], e["line"][1:]):
            a, b = np.array(a), np.array(b)
            for c, d in zip(line, line[1:]):
                t, s = b - a, d - c
                den = t[0] * s[1] - t[1] * s[0]
                if abs(den) < 1e-9 or min(np.abs(a - c)) > 60 and max(np.abs(a - c)) > 400:
                    continue
                u = ((c - a)[0] * s[1] - (c - a)[1] * s[0]) / den
                v = ((c - a)[0] * t[1] - (c - a)[1] * t[0]) / den
                if 0 <= u <= 1 and 0 <= v <= 1:
                    crossings.append({"rail": r["id"], "road": i, "at": [round(float(q), 1) for q in a + t * u], "how": "level" if e["kind"] in ("track", "highway") else "bridge"})

def write(name, head, lists):
    with open(os.path.join(DATA, name), "w", encoding="utf-8", newline="\n") as f:
        f.write("{\n" + ",\n".join('"%s": %s' % (k, json.dumps(v, ensure_ascii=False)) for k, v in head.items()))
        for k, v in lists.items():
            f.write(',\n"%s": [\n' % k + ",\n".join(json.dumps(i, ensure_ascii=False, separators=(",", ":")) for i in v) + "\n]")
        f.write("\n}\n")

write(PLACE + "streets.json", {"about": "Made by tools/world/make_world.py from layout.json. Do not edit. nodes: [x, z, kind]. A road joins the nodes a and b along its line. old: the same road in the present roads.gd."},
    {"nodes": out_nodes, "edges": out_edges, "rail_crossings": crossings})

# --- Plots -------------------------------------------------------------------
FULL = Image.new("L", land_im.size, 0)
full = ImageDraw.Draw(FULL)
for e in out_edges:
    k = KINDS[e["kind"]]
    stroke(full, e["line"], k["half"] + k["walk"] + (3.0 if e["kind"] == "motorway" else 0.2))
for n in out_nodes:
    if n[2] != "end":
        full.ellipse((n[0] - X0 - 9, n[1] - Z0 - 9, n[0] - X0 + 9, n[1] - Z0 + 9), fill=1) if n[2] != "junction" else None
for r in L["rails"]:
    if not r.get("present"):
        stroke(full, smooth(r["points"], False, 7.0), 7)
keep_free(full)
YARD = {"tower": 34, "masjid": 38, "fort": 62, "train": 40, "sport": 100, "school": 62, "hospital": 46, "wheel": 34, "factory": 80, "gate": 14, "prison": 60, "craft": 24}
for m in L["landmarks"]:
    r = YARD.get(m["icon"], 0)
    full.ellipse((m["at"][0] - r - X0, m["at"][1] - r - Z0, m["at"][0] + r - X0, m["at"][1] + r - Z0), fill=1)
for a in L["airfields"]:
    if not a.get("present"):
        stroke(full, a["runway"], 60)
        full.rectangle((a["terminal"][0] - 110 - X0, a["terminal"][1] - 30 - Z0, a["terminal"][0] + 110 - X0, a["terminal"][1] + 30 - Z0), fill=1)
wet_full = Image.fromarray(np.where(np.array(water_im) | (1 - LAND), 255, 0).astype(np.uint8))
FULL.paste(1, (0, 0), wet_full)

# width, depth, gap to the next, distance from the pavement
SIZES = {"downtown": ((24, 40), (24, 36), 9, 3), "neon": ((12, 24), (12, 18), 0.6, 0.2), "midrise": ((14, 26), (12, 16), 1.5, 1.0), "estate": ((13, 24), (11, 15), 2.5, 1.2), "suburb": ((10, 15), (9, 13), 7, 5.5), "old": ((8, 13), (8, 13), 0.3, 0.1),
    "town": ((9, 15), (8, 13), 1.0, 0.4), "village": ((8, 13), (8, 12), 2.5, 0.8), "industry": ((26, 52), (22, 40), 8, 5), "port": ((24, 46), (14, 26), 7, 4), "resort": ((15, 30), (13, 18), 7, 5), "lodging": ((16, 28), (13, 18), 1.5, 1.0), "tents": ((8, 8), (8, 8), 0.8, 0.4)}
plots = []
def free(box):
    xs, zs = [p[0] for p in box], [p[1] for p in box]
    x0, z0, x1, z1 = int(min(xs)) - 1, int(min(zs)) - 1, int(max(xs)) + 2, int(max(zs)) + 2
    if x0 < X0 or z0 < Z0 or x1 >= X1 or z1 >= Z1:
        return False
    im = Image.new("L", (x1 - x0, z1 - z0), 0)
    ImageDraw.Draw(im).polygon([(x - x0, z - z0) for x, z in box], fill=1)
    a = np.array(FULL.crop((x0 - X0, z0 - Z0, x1 - X0, z1 - Z0)))
    return not (np.array(im) & a).any()
def build(e, dist, line, side, size, seen_from):
    k = KINDS[e["kind"]]
    pts = np.array(line)
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    cum = np.concatenate([[0], np.cumsum(seg)])
    s = 6.0
    while s < cum[-1] - 6:
        w = rng.uniform(*size[0]) * (1.0 if e["kind"] != "avenue" else 1.1)
        d = rng.uniform(*size[1])
        placed = False
        for shrink in (1.0, 0.72):
            ww, dd = w * shrink, d * shrink
            if s + ww > cum[-1] - 3:
                break
            def spot(q):
                i = min(int(np.searchsorted(cum, q, "right")) - 1, len(seg) - 1)
                return pts[i] + (pts[i + 1] - pts[i]) * (q - cum[i]) / max(seg[i], 1e-6)
            a, b = spot(s), spot(s + ww)
            t = (b - a) / max(np.linalg.norm(b - a), 1e-6)
            n = np.array([-t[1], t[0]]) * side
            m = (a + b) / 2
            bulge = max(0.0, max((np.dot(spot(s + ww * f) - m, n) for f in (0.25, 0.5, 0.75)), default=0.0))  # On the inner side of a bend the road comes closer.
            m = m + n * (k["half"] + k["walk"] + size[3] + bulge + 0.4 + dd / 2)
            box = [m + t * i * ww / 2 + n * j * dd / 2 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            if free(box) and (dist is None or at(WIDE[dist["id"]], *m)):
                ImageDraw.Draw(FULL).polygon([(q[0] - X0, q[1] - Z0) for q in box], fill=1)
                yaw = math.degrees(math.atan2(-n[0], -n[1])) % 360  # The front (+Z) looks at the road.
                plots.append({"x": m[0], "z": m[1], "w": ww, "d": dd, "yaw": yaw, "dist": dist["id"] if dist else seen_from, "kind": e["kind"], "end": min(s, cum[-1] - s - ww)})
                s += ww + size[2] * rng.uniform(0.7, 1.4)
                placed = True
                break
        if not placed:
            s += 3.0
for e in sorted(out_edges, key=lambda e: ["avenue", "street", "alley", "highway", "track", "motorway", "walkway"].index(e["kind"])):
    if e["kind"] == "motorway" or "old" in e or e.get("bridge"):
        continue
    mid = e["line"][len(e["line"]) // 2]
    dist = DIST.get(e["district"])
    for side in (1, -1):
        if dist is None and e["kind"] != "track":  # A main road: whatever district lies on this side.
            pts = np.array(e["line"], float)
            t = np.vstack([np.diff(pts, axis=0), pts[-1:] - pts[-2:-1]])
            n = np.stack([-t[:, 1], t[:, 0]], 1) / np.maximum(np.linalg.norm(t, axis=1), 1e-6)[:, None] * side
            votes = defaultdict(int)
            for q in pts + n * 32:
                for i in CORE:
                    if at(CORE[i], *q):
                        votes[i] += 1
            if not votes:
                continue
            d2 = DIST[max(votes, key=votes.get)]
            build(e, d2, e["line"], side, SIZES[d2["kind"]], "")
        elif dist is not None:
            build(e, dist, e["line"], side, SIZES[dist["kind"]], "")
# Farms along the roads of the valley and the olive hills.
farm = np.array(mask([z["outline"] for z in L["zones"] if z["id"] in ("farmland", "olives", "gardens")]))
for e in out_edges:
    if e["kind"] in ("track", "highway"):
        for side in (1, -1):
            pts = np.array(e["line"])
            for q in range(2, len(pts) - 2, 1):
                if at(farm, *pts[q]) and rng.random() < 0.30:
                    build(e, None, pts[q - 1:q + 2], side, ((10, 18), (9, 13), 60, 9), "farm")
for p in plots:
    d = DIST.get(p["dist"])
    if d is None:
        p["h"], p["tone"] = rng.uniform(4, 7), "d8c09a"
        p["use"] = "farm"
        continue
    lo, hi = d["heights"]
    if "peak" in d:
        near_peak = math.exp(-(math.dist((p["x"], p["z"]), d["peak"]) / 240) ** 2)
        p["h"] = lo + (hi - lo) * (0.10 + 0.84 * near_peak) * rng.uniform(0.35, 1.0)
        p["h"] = min(p["h"], 7.0 * min(p["w"], p["d"]))
    else:
        p["h"] = rng.uniform(lo, hi) if p["kind"] == "avenue" else rng.uniform(lo, lo + (hi - lo) * 0.75)
    p["tone"] = rng.choice(d["tones"])
    p["use"] = {"industry": "works", "port": "works", "downtown": "office", "lodging": "lodging", "tents": "tent"}.get(d["kind"], "home")
    if d["kind"] == "neon" or (d["kind"] in ("midrise", "resort") and p["kind"] == "avenue"):
        p["use"] = "flats_over_shops"

# Shops and services: each kind evenly through the neighbourhoods, first on avenues and corners.
for what, rule in L["needs"].items():
    if what == "about":
        continue
    spots = []
    pool = [p for p in plots if p["dist"] in DIST and p["use"] in ("home", "office", "flats_over_shops", "works", "lodging") and (rule["in"] == "all" or p["dist"] in rule["in"])]
    pool.sort(key=lambda p: (p["kind"] != "avenue") * 1.0 + (p["end"] > 14) * 0.8 + rng.random() * 1.6)
    if what in ("school", "clinic", "masjid", "police"):
        pool.sort(key=lambda p: p["w"] < 13)
    here = defaultdict(int)
    for p in pool:
        if all((p["x"] - x) ** 2 + (p["z"] - z) ** 2 > (rule["every"] * (0.8 if DIST[p["dist"]]["kind"] in ("old", "neon", "town", "village") else 1.0)) ** 2 for x, z in spots):
            spots.append((p["x"], p["z"]))
            p["use"] = what
            if DIST[p["dist"]]["kind"] != "downtown" and what in ("masjid", "fuel", "market", "garage"):
                p["h"] = min(p["h"], 8.0)

ids = [d["id"] for d in L["districts"]] + ["farm"]
plots.sort(key=lambda p: (p["z"] // L["tile"], p["x"] // L["tile"]))
rows = [[round(p["x"], 1), round(p["z"], 1), round(p["w"], 1), round(p["d"], 1), round(p["h"], 1), round(p["yaw"], 1), p["use"], ids.index(p["dist"]), p["tone"]] for p in plots]
# The sheet that keeps houses off the roads is a little coarse. Whoever still reaches onto a pavement or road becomes smaller by as much.
for again in range(4):
    over = [(r, max(k[0], k[1])) for r, k in zip(rows, onto_road(rows, out_edges, KINDS, [])) if k[1] > 0.1]
    for r, k in over:
        for i in (2, 3):
            r[i] = round(r[i] - 2 * k - 0.1, 1)
print("buildings that still reach onto a pavement: %d" % len(over))
write(PLACE + "plots.json", {"about": "Made by tools/world/make_world.py. Do not edit. plots: [x, z, width along the street, depth, height, yaw in degrees (the front looks to +Z before turning), use, district, colour]", "districts": ids}, {"plots": rows})

# --- Report ------------------------------------------------------------------
def total(kind):
    return sum(e["long"] for e in out_edges if e["kind"] == kind) / 1000
print("land %.2f km2 of a frame of %.1f km2" % (LAND.sum() / 1e6, LAND.size / 1e6))
print("nodes %d, roads %d: %s" % (len(out_nodes), len(out_edges), ", ".join("%s %.1f km" % (k, total(k)) for k in KINDS)))
print("cut off and left out: %d small streets, main roads: %s" % (len(lost), sorted(set(lost_main)) or "none"))
print("buildings %d; %s" % (len(rows), ", ".join("%s %d" % (i, sum(p["dist"] == i for p in plots)) for i in ids)))
uses = defaultdict(int)
for p in plots:
    uses[p["use"]] += 1
print("uses", dict(uses))
tiles = defaultdict(int)
for p in plots:
    tiles[p["x"] // 128, p["z"] // 128] += 1
print("tiles with buildings %d, most in one %d, tallest %.0f m, rail crossings %d" % (len(tiles), max(tiles.values()), max(p["h"] for p in plots), len(crossings)))
straight = [e for e in out_edges if "old" not in e and e["long"] > 40]
bent = [e for e in straight if e["long"] > 1.01 * math.dist(e["line"][0], e["line"][-1])]
print("bent roads %d of %d" % (len(bent), len(straight)))
if lost_main:
    sys.exit("some main roads are not joined to the rest")
