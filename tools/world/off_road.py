"""No building may stand on a road. Measures every plot of the island (plots.json) against every road (streets.json), the railway too.
python tools/world/off_road.py        Exit 1 when a building reaches into a carriageway; what stands on a pavement is told as well.
make_world.py uses reach() too and makes such a building a little smaller."""
import collections, json, math, sys
import numpy as np


def reach(plots, edges, kinds, rails):
    """For each plot [x, z, width, depth, height, yaw, ...]: (metres into a road, metres into road or pavement, name of the road)."""
    seg, cell, out = [], collections.defaultdict(list), []
    def add(line, half, walk, name):
        for a, b in zip(line, line[1:]):
            i = len(seg); seg.append((*a, *b, half, walk, name)); r = half + walk + 45
            for x in range(int((min(a[0], b[0]) - r) // 40), int((max(a[0], b[0]) + r) // 40) + 1):
                for z in range(int((min(a[1], b[1]) - r) // 40), int((max(a[1], b[1]) + r) // 40) + 1): cell[x, z].append(i)
    for e in edges: add(e["line"], kinds[e["kind"]]["half"], kinds[e["kind"]]["walk"], "%s %s" % (e["kind"], e["name"]))
    for r in rails: add(r, 2.0, 0.0, "railway")
    S = np.array([s[:6] for s in seg])
    for x, z, w, d, h, yaw in (p[:6] for p in plots):
        near = cell[int(x // 40), int(z // 40)]
        if not near: out.append((-9.0, -9.0, "")); continue
        u, v = (g.ravel() for g in np.meshgrid(np.linspace(-w / 2, w / 2, max(3, int(w) + 1)), np.linspace(-d / 2, d / 2, max(3, int(d) + 1))))
        a = math.radians(yaw); px, pz = x + u * math.cos(a) + v * math.sin(a), z - u * math.sin(a) + v * math.cos(a)
        s = S[near]; dx, dz = s[:, 2] - s[:, 0], s[:, 3] - s[:, 1]
        t = np.clip(((px[:, None] - s[:, 0]) * dx + (pz[:, None] - s[:, 1]) * dz) / np.maximum(dx * dx + dz * dz, 1e-6), 0, 1)
        gap = np.hypot(px[:, None] - s[:, 0] - t * dx, pz[:, None] - s[:, 1] - t * dz).min(axis=0)
        road, both = s[:, 4] - gap, s[:, 4] + s[:, 5] - gap
        out.append((float(road.max()), float(both.max()), seg[near[int(both.argmax())]][6]))
    return out


if __name__ == "__main__":
    load = lambda f: json.load(open("godot_project/data/world/" + f, encoding="utf-8"))
    d, net = load("plots.json"), load("streets.json"); P = d["plots"]
    R = reach(P, net["edges"], load("layout.json")["road_kinds"], load("map.json")["rails"])
    print("buildings %d, roads %d" % (len(P), len(net["edges"])))
    bad = []
    for name, hits in (("ON A ROAD", [(r[0], p, r[2]) for p, r in zip(P, R) if r[0] > 0.15]), ("on a pavement only", [(r[1], p, r[2]) for p, r in zip(P, R) if r[0] <= 0.15 < r[1]])):
        print(name, len(hits)); bad.append(len(hits))
        for k, p, road in sorted(hits, key=lambda h: -h[0])[:10]: print("   %.1f m deep: %s in %s at %.0f %.0f, %s" % (k, p[6], d["districts"][p[7]], p[0], p[1], road))
    sys.exit(bool(bad[0]))
