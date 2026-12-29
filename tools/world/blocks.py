"""What fills a block behind its houses: gardens with walls, back houses round a court, car parks, playgrounds, pocket parks, squares, small pitches.
fill() looks for the free places itself, the largest first, so that nothing stands on a road or on another thing. Used by noor_on_map.py."""
import math
import numpy as np
from PIL import Image, ImageDraw
import roofs as R


def beside(a, corners, best):
    o = a.copy(); f = np.maximum if best else np.minimum
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)) + (((1, 1), (1, -1), (-1, 1), (-1, -1)) if corners else ()): o = f(o, np.roll(a, (dy, dx), (0, 1)))
    return o


def distance_transform_edt(ok):
    """About how many metres it is to the next thing that is taken, up to 60."""
    a = ok.astype(np.uint8); a[0] = a[-1] = 0; a[:, 0] = a[:, -1] = 0; sum_ = a.astype(np.float32)
    for i in range(60):
        a = beside(a, i % 2, False)
        if not a.any(): break
        sum_ += a
    return sum_ + ((np.arange(sum_.size).reshape(sum_.shape) * 7919) % 97) * 1e-4  # No two alike, so that a flat top has one highest place.


def maximum_filter(a, n):
    for _ in range(n // 2): a = beside(a, True, True)
    return a


def quad(c, w, h, a): return [(c[0] + x * w / 2 * math.cos(a) - y * h / 2 * math.sin(a), c[1] + x * w / 2 * math.sin(a) + y * h / 2 * math.cos(a)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def fill(d, px, m, view, allowed, taken, plots, rnd):
    """allowed, taken: sheets of one pixel a metre. plots: [x, z, w, depth, h, yaw, kind of district]. Returns more houses: (corners in metres, height, kind)."""
    more, W, H = [], taken.width, taken.height
    td = ImageDraw.Draw(taken); tp = lambda p: (p[0] - view[0], p[1] - view[1])
    def free(q):
        s = [tp(p) for p in q]; x0, y0, x1, y1 = int(min(p[0] for p in s)), int(min(p[1] for p in s)), int(max(p[0] for p in s)) + 2, int(max(p[1] for p in s)) + 2
        if x0 < 0 or y0 < 0 or x1 > W or y1 > H: return False
        k = Image.new("L", (x1 - x0, y1 - y0), 0); ImageDraw.Draw(k).polygon([(p[0] - x0, p[1] - y0) for p in s], fill=1)
        return not (np.array(k) * np.array(taken.crop((x0, y0, x1, y1)))).any()
    def take(q): td.polygon([tp(p) for p in q], fill=255)
    P = lambda q: [px(p) for p in q]
    def wall(q, col="#a8977a"): d.line(P(q) + P(q[:1]), fill=col, width=max(1, round(.35 * m)))
    def grass(q, col="#c3d6a0"): d.polygon(P(q), fill=col)
    # A garden or court behind each house, as wide as the house: this is what makes plots of a block.
    for x, z, w, dd, h, yaw, kind in plots:
        if kind in ("downtown", "industry", "port"): continue
        a = -math.radians(yaw)
        for deep in (13, 10, 7, 5):
            c = (x + math.sin(a) * (dd + deep) / 2, z - math.cos(a) * (dd + deep) / 2); q = quad(c, w - .3, deep - .3, a)
            if not free(quad((x + math.sin(a) * (dd / 2 + deep / 2 + 1.6), z - math.cos(a) * (dd / 2 + deep / 2 + 1.6)), w - 2, deep - 1.6, a)): continue
            take(q); k = rnd.random()
            if kind in ("old", "town", "village"): grass(q, "#e6d3ab")
            elif k < .5: grass(q)
            elif k < .75: grass(q, "#dccfb4")
            else:
                grass(q, "#cdbb93")
                for v in range(int(deep / 1.4)): t = -.8 + v * 2.6 / deep; d.line([R.at(P(q), -.8, t), R.at(P(q), .8, t)], fill="#86a95e", width=max(1, round(.6 * m)))
            wall(q); s = P(q)
            if deep > 6 and rnd.random() < .6: R.tree(d, R.at(s, rnd.uniform(-.6, .6), rnd.uniform(-.6, 0)), rnd.uniform(1.4, 2.2) * m, rnd)
            if deep > 9 and rnd.random() < .45: more.append((quad(R.at(q, rnd.choice((-.55, .55)), -.6), 3.4, 2.8, a), 2.4, "shed"))
            break
    # Then the open middles, the largest first.
    nearest = np.array([[p[0], p[1], p[5]] for p in plots]); count = {}
    for round_ in range(14):
        room = distance_transform_edt((np.array(taken) == 0) & (np.array(allowed) > 0)); top = (room == maximum_filter(room, 9)) & (room > 3.2)
        spots = sorted(((room[y, x], x + view[0] + .5, y + view[1] + .5) for y, x in zip(*np.nonzero(top))), reverse=True); done = []
        for r, x, z in spots:
            if any(math.dist((x, z), o[1:]) < r + o[0] + 1 for o in done): continue
            done.append((r, x, z)); c = (x, z); a = -math.radians(nearest[((nearest[:, :2] - c) ** 2).sum(1).argmin(), 2]); r -= 1.0
            def made(n): count[n] = count.get(n, 0) + 1
            if r > 20:
                r = min(r, 44); big = ("park", "pitch", "square", "court")[count.get("large", 0) % 4]; made("large"); made(big)
                q = quad(c, r * 1.6, r * 1.15, a) if big != "park" else [(x + math.cos(t * math.pi / 9) * r * (.88 + .1 * math.sin(t * 2.1)), z + math.sin(t * math.pi / 9) * r * (.88 + .1 * math.cos(t * 1.7))) for t in range(18)]
                take(q); s = P(q)
                if big == "park":
                    grass(q, "#b9d99a"); wall(q, "#8fae76"); o = px(c); k = r * .2 * m
                    for t in (0.3, 1.5, 2.6): d.line([px((x - math.cos(t + a) * r * .85, z - math.sin(t + a) * r * .85)), px((x + math.cos(t + a) * r * .85, z + math.sin(t + a) * r * .85))], fill="#ecdfbd", width=round(1.8 * m))
                    d.ellipse([o[0] - k * 1.4, o[1] - k * 1.4, o[0] + k * 1.4, o[1] + k * 1.4], fill="#ecdfbd"); d.ellipse([o[0] - k, o[1] - k, o[0] + k, o[1] + k], fill="#8cc4dc", outline="#d8c79c", width=max(1, round(.5 * m)))
                    for _ in range(int(r * 1.3)): t, g = rnd.uniform(0, 6.28), rnd.uniform(.38, .8) * r; R.tree(d, px((x + math.cos(t) * g, z + math.sin(t) * g)), rnd.uniform(1.7, 2.9) * m, rnd)
                elif big == "pitch":
                    grass(q, "#a9d391"); wall(q, "#7f9d6a"); i = R.part(s, -.88, -.82, .88, .82); w_ = max(1, round(.3 * m)); d.line(i + i[:1], fill="white", width=w_); d.line([R.at(s, 0, -.82), R.at(s, 0, .82)], fill="white", width=w_); o = px(c); k = r * .16 * m; d.ellipse([o[0] - k, o[1] - k, o[0] + k, o[1] + k], outline="white", width=w_)
                elif big == "square":
                    grass(q, "#e9d9b6"); wall(q); n = int(r * 1.6 / 4)
                    for i in range(n): d.line([R.at(s, -1 + 2 * i / n, -1), R.at(s, -1 + 2 * i / n, 1)], fill="#dcc9a2", width=max(1, round(.2 * m)))
                    R.ball(d, px(c), 2.6 * m, "#8cc4dc")
                    for u in (-.7, -.35, .35, .7):
                        for v in (-.75, .75): R.tree(d, R.at(s, u, v), 2.0 * m, rnd)
                else:
                    grass(q, "#cfdcae"); wall(q)
                    for u, v in ((-.62, -.55), (0, -.55), (.62, -.55), (-.62, .55), (.62, .55)): more.append((quad(R.at(q, u, v), r * .4, r * .36, a), 9, "block"))
                    R.tree(d, px(c), 3 * m, rnd); R.tree(d, R.at(s, 0, .5), 2.4 * m, rnd)
            elif r > 9:
                what = ("parking", "houses", "play", "garden", "houses", "yard")[count.get("middle", 0) % 6]; made("middle"); made(what); q = quad(c, r * 1.6, r * 1.15, a); take(q); s = P(q)
                if what == "parking":
                    d.polygon(s, fill="#c9c9c8"); wall(q, "#9a9a98"); n = int(r * 1.5 / 2.7)
                    for i in range(n):
                        for v in (-.62, .62):
                            u = -.92 + 1.84 * (i + .5) / n; d.line([R.at(s, u - .92 / n, v - .3), R.at(s, u - .92 / n, v + .3)], fill="white", width=max(1, round(.2 * m)))
                            if rnd.random() < .6: R.car(d, R.at(s, u, v), a + math.pi / 2, m, rnd.choice(("#c94f43", "#e9e6df", "#3f6f8c", "#5b6066", "#d9a441", "#2f7d6b")))
                elif what == "play":
                    grass(q, "#e2c98f"); wall(q, "#8fae76"); k = r * .28 * m; o = R.at(s, -.35, 0); d.ellipse([o[0] - k, o[1] - k, o[0] + k, o[1] + k], fill="#efe0b4", outline="#c94f43", width=max(1, round(.5 * m)))
                    d.line([R.at(s, .2, -.4), R.at(s, .7, .1)], fill="#3f6f8c", width=round(1.0 * m)); d.line([R.at(s, .2, .5), R.at(s, .75, .5)], fill="#c94f43", width=round(.6 * m))
                    for u, v in ((-.85, -.8), (.85, -.8), (-.85, .8), (.85, .8)): R.tree(d, R.at(s, u, v), 1.7 * m, rnd)
                elif what == "garden":
                    grass(q, "#bfd89f"); wall(q, "#8fae76"); d.line([R.at(s, -1, 0), R.at(s, 1, 0)], fill="#ecdfbd", width=round(1.4 * m))
                    for i in range(8): R.tree(d, R.at(s, -.8 + (i % 4) * .53, rnd.choice((-.6, .6))), rnd.uniform(1.4, 2.3) * m, rnd)
                elif what == "yard":
                    grass(q, "#d5cab2"); wall(q); more.append((quad(R.at(q, 0, -.5), r * 1.1, r * .45, a), 4.5, "shed"))
                    for i in range(4): o = R.at(s, -.6 + i * .4, .5); k = .7 * m; d.rectangle([o[0] - k, o[1] - k, o[0] + k, o[1] + k], fill=rnd.choice(("#b08a5a", "#8d6e48", "#6b8a99", "#b5552e")))
                else:
                    grass(q, "#dcd2b4"); wall(q)
                    for u, v in ((-.58, -.45), (.5, -.5), (-.5, .5), (.55, .48)): more.append((quad(R.at(q, u, v), r * .52, r * .42, a + rnd.uniform(-.06, .06)), rnd.uniform(4, 8), "house"))
                    R.tree(d, px(c), 1.8 * m, rnd)
            else:
                q = quad(c, r * 1.5, r * 1.3, a); take(q); k = rnd.random()
                if r > 4.5 and k < .45: more.append((quad(c, r * 1.35, r * 1.15, a), rnd.uniform(3.5, 6.5), "house"))
                elif k < .7: grass(q, "#c9d9a6"); R.tree(d, px(c), min(r * .7, 2.4) * m, rnd)
                elif r > 3: grass(q, "#d9ccae"); wall(q); R.car(d, px(c), a, m, rnd.choice(("#5b6066", "#c94f43", "#e9e6df")))
    print("in the blocks:", count, "more houses", len(more))
    return more
