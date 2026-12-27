"""Models the plants of Mizan from scratch: trees, bushes, flowers, grass, crops, and what lies under them.
Run in Blender:  blender -b --factory-startup -P plants.py -- [names]        (names: pictures, a kind such as olive, a group such as city)
Writes godot_project/assets/ready/plants/<kind>.glb, one file for each kind, and the pictures they need beside it:
leaf_<name>.webp and leaf_<name>_n.webp (twigs of real leaves, seen from the front), bark_<name>.webp and _n.webp, and
<kind>_far.webp and _far_n.webp (the whole plant from 8 sides and 3 heights, for far away).
Written in the axes of the game: x across, y up. Every kind has forms a, b, c..., and every form a mesh for near, middle and far.
Surfaces are called "wood" and "leaves". Corners of leaves: r = light that reaches them, g = how freely they move, b = own tone.
Corners of wood: r = light, g = moss. The shaders are leaves.gdshader, bark.gdshader and far.gdshader; flora.gd puts it together."""
import bpy, math, os, sys, zlib
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "godot_project", "assets", "ready", "plants")) + os.sep
TMP = os.environ.get("TEMP", ".") + os.sep
UP = np.array([0.0, 1.0, 0.0]); TAU = math.tau; GOLD = 2.39996
rgb = lambda s: np.array([(int(s[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)])
def unit(v): v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def seeded(*a): return np.random.default_rng(zlib.crc32(repr(a).encode()))
def ease(a, b, x): t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def turn(v, axis, a):
    v, axis = np.asarray(v, float), unit(axis); return v * math.cos(a) + np.cross(axis, v) * math.sin(a) + axis * np.dot(axis, v) * (1 - math.cos(a))
def side_of(d, r=None):
    """Some direction across `d`."""
    q = np.cross(d, UP if r is None else r.normal(size=3)); return unit(q) if np.linalg.norm(q) > .05 else unit(np.cross(d, (1, 0, 0)))

# ---------------------------------------------------------------- Pictures
def save_pic(path, a):
    """`a`: rows from the top, 0 to 1."""
    a = np.clip(np.asarray(a, float), 0, 1); h, w, n = a.shape; a = a if n == 4 else np.concatenate([a, np.ones((h, w, 1))], 2)
    im = bpy.data.images.new("out", w, h, alpha=n == 4); im.pixels.foreach_set(a[::-1].astype(np.float32).ravel()); im.filepath_raw = path; im.file_format = "WEBP"; im.save(quality=93); bpy.data.images.remove(im)
def load_png(path):
    im = bpy.data.images.load(path, check_existing=False); im.colorspace_settings.name = "Non-Color"; w, h = im.size
    a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(h, w, 4)[::-1].astype(float)
def filled(a, clear=None):
    """Clear parts get the colour of what is near, so that no rim shows at the edges."""
    al = a[..., 3:4]; lay = [(a[..., :3] * (al > .5), (al > .5).astype(float))]
    while min(lay[-1][1].shape[:2]) > 1:
        c, w = lay[-1]; h2, w2 = c.shape[0] // 2 * 2, c.shape[1] // 2 * 2; q = lambda m: m[:h2:2, :w2:2] + m[1:h2:2, :w2:2] + m[:h2:2, 1:w2:2] + m[1:h2:2, 1:w2:2]
        lay.append((q(c), q(w)))
    c, w = lay[-1]; out = c / np.maximum(w, 1e-6)
    for c, w in lay[-2::-1]:
        up = np.repeat(np.repeat(out, 2, 0), 2, 1); up = np.pad(up, ((0, c.shape[0] - up.shape[0]), (0, c.shape[1] - up.shape[1]), (0, 0)), "edge"); out = np.where(w > 0, c / np.maximum(w, 1e-6), up)
    b = a.copy(); b[..., :3] = np.where(al > .5, a[..., :3], out); return b

class Heap:
    """Loose geometry for a picture: points, faces and a colour for each point."""
    def __init__(self): self.v, self.f, self.c, self.n = [], [], [], 0
    def add(self, v, f, c):
        v = np.asarray(v, float); self.v.append(v); self.f.append(np.asarray(f) + self.n); self.c.append(np.broadcast_to(np.clip(c, 0, 1), v.shape)); self.n += len(v)
    def grid(self, p, c):
        """`p`: (rows, columns, 3)."""
        a, b = p.shape[:2]; i = np.arange((a - 1) * b).reshape(a - 1, b)[:, :-1].ravel()
        self.add(p.reshape(-1, 3), np.stack([i, i + 1, i + b + 1, i + b], 1), np.broadcast_to(c, p.shape).reshape(-1, 3))
    def rod(self, path, r, col, sides=6):
        path = np.asarray(path, float); r = np.broadcast_to(np.asarray(r, float), len(path)); d = unit(np.gradient(path, axis=0)); s = unit(np.cross(d, (.13, .21, .97))); o = np.cross(d, s); a = np.linspace(0, TAU, sides + 1)
        self.grid(path[:, None] + (s[:, None] * np.cos(a)[None, :, None] + o[:, None] * np.sin(a)[None, :, None]) * r[:, None, None], col)
    def ball(self, at, r, col, n=10):
        a, b = np.meshgrid(np.linspace(0, math.pi, n), np.linspace(0, TAU, n * 2), indexing="ij"); p = np.stack([np.sin(a) * np.cos(b), np.cos(a), np.sin(a) * np.sin(b)], -1)
        self.grid(np.asarray(at) + p * np.asarray(r), col)

def studio(size, lens, heap_mesh, mats):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 24; s.cycles.use_denoising = False; s.cycles.device = "CPU"; s.cycles.max_bounces = 0; s.cycles.transparent_max_bounces = 48
    s.render.film_transparent = True; s.render.resolution_x, s.render.resolution_y = size; s.render.resolution_percentage = 100; s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA"; s.render.image_settings.color_depth = "8"; s.render.dither_intensity = 0
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); cam.data.type = "ORTHO"; cam.data.ortho_scale = lens[2]; cam.location = (lens[0], lens[1], 60); cam.data.clip_end = 200; s.camera = cam
    out = []
    for name, m, view in mats:
        for o in heap_mesh:
            for i, q in enumerate(m if isinstance(m, list) else [m]):
                if i < len(o.data.materials): o.data.materials[i] = q  # Not cleared: that would forget which face has which.
                else: o.data.materials.append(q)
        s.view_settings.view_transform = view; s.render.filepath = TMP + "plant_%s_%d.png" % (name, os.getpid()); bpy.ops.render.render(write_still=True); out.append(load_png(s.render.filepath)); os.remove(s.render.filepath)
    return out
def sweep():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for d in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras): [d.remove(x) for x in list(d)]
def shader(build):
    m = bpy.data.materials.new("m"); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); out = t.nodes.new("ShaderNodeOutputMaterial"); em = t.nodes.new("ShaderNodeEmission")
    def node(kind, **sets):
        q = t.nodes.new(kind)
        for k, v in sets.items():
            if k.startswith("in_"): q.inputs[int(k[3:])].default_value = v
            else: setattr(q, k, v)
        return q
    wire = lambda a, b: t.links.new(a, b); col, alpha = build(node, wire); wire(col, em.inputs[0])
    if alpha is None: wire(em.outputs[0], out.inputs[0])
    else:
        mix = node("ShaderNodeMixShader"); wire(alpha, mix.inputs[0]); wire(node("ShaderNodeBsdfTransparent").outputs[0], mix.inputs[1]); wire(em.outputs[0], mix.inputs[2]); wire(mix.outputs[0], out.inputs[0])
    return m
def as_color(node, wire, way):
    """A direction, painted as in a normal map."""
    a, b = node("ShaderNodeVectorMath", operation="SCALE"), node("ShaderNodeVectorMath", operation="ADD"); a.inputs[3].default_value = .5; wire(way, a.inputs[0]); wire(a.outputs[0], b.inputs[0]); b.inputs[1].default_value = (.5, .5, .5); return b.outputs[0]
def shoot(name, h, size=1024, depth=.09):
    """Takes the picture of a heap that lies in x -0.5 to 0.5 and y 0 to 1, with z towards the eye."""
    sweep(); me = bpy.data.meshes.new("h"); faces = np.concatenate(h.f); me.from_pydata(np.concatenate(h.v), [], faces.tolist()); me.shade_smooth()
    at = me.color_attributes.new("c", "FLOAT_COLOR", "POINT"); at.data.foreach_set("color", np.concatenate([np.concatenate(h.c), np.ones((h.n, 1))], 1).ravel()); ob = bpy.data.objects.new("h", me); bpy.context.collection.objects.link(ob)
    def paint(node, wire):
        c = node("ShaderNodeAttribute", attribute_name="c"); ao = node("ShaderNodeAmbientOcclusion", samples=8); ao.inputs["Distance"].default_value = depth; r = node("ShaderNodeMapRange", in_3=.42, in_4=1.12); wire(ao.outputs["AO"], r.inputs[0]); k = node("ShaderNodeVectorMath", operation="SCALE"); wire(c.outputs[0], k.inputs[0]); wire(r.outputs[0], k.inputs[3]); return k.outputs[0], None
    def ways(node, wire): return as_color(node, wire, node("ShaderNodeNewGeometry").outputs["Normal"]), None
    a, n = studio((size, size), (0, .5, 1.0), [ob], [("c", shader(paint), "Standard"), ("n", shader(ways), "Raw")])
    save_pic(OUT + "leaf_%s.webp" % name, filled(a)); n = filled(n)
    save_pic(OUT + "leaf_%s_n.webp" % name, n[::2, ::2, :3] if size > 512 else n[..., :3]); print("picture", name, "covered %.2f" % (a[..., 3] > .5).mean(), flush=True)

# Leaves: each puts one leaf on a heap. It starts at `at`, points along `d`, and its upper side looks along `n`.
def blade(h, r, at, d, n, L, W, col, form=lambda t: np.sin(np.pi * t ** .72) ** .9, fold=.25, curl=.35, veins=7, vein=1.35, rows=15, cols=9, ripple=0.0, under=None):
    d = unit(d); s = unit(np.cross(d, n)); n = np.cross(s, d); t = np.linspace(0, 1, rows)[:, None]; u = np.linspace(-1, 1, cols)[None]; w = np.maximum(form(t), .02) * W / 2
    bend = curl * r.uniform(.4, 1.6); y = t * L; z = -bend * L * t ** 2 * .5 + np.abs(u) * w * fold + ripple * W * np.sin(t * 19 + u * 2) * np.abs(u); x = u * w
    p = np.asarray(at) + d * y[..., None] + s * np.broadcast_to(x, (rows, cols))[..., None] + n * z[..., None]
    k = np.ones((rows, cols)) * r.normal(1, .10); mid = np.exp(-(u * 7) ** 2); lat = np.exp(-(((t * veins - np.abs(u) * 1.1) % 1 - .5) * 6.5) ** 2) * .45 if veins else 0
    c = col * (1 + r.normal(0, .035, 3))[None, None] * (k * (1 + (vein - 1) * np.maximum(np.broadcast_to(mid, k.shape), lat)) * (.90 + .16 * t) * (1 - .12 * np.abs(u) ** 3))[..., None]
    h.grid(p, c)
def lobed(lobes, depth, sharp=1.0):
    """A round leaf with pointed lobes, like that of a plane or a maple."""
    def put(h, r, at, d, n, L, W, col):
        d = unit(d); s = unit(np.cross(d, n)); n = np.cross(s, d); th = np.linspace(-2.45, 2.45, 61); q = np.linspace(0, 1, 7)[:, None]; near = np.min([np.abs(th - a) / (.36 if a else .40) for a, _ in lobes], 0); size = np.max([k * np.exp(-((th - a) / .50) ** 2) for a, k in lobes], 0)
        R = (1 - depth) * .62 + depth * size + .5 * depth * np.maximum(0, 1 - near) ** sharp * size; R = R * (1 + .035 * np.cos(th * 34)); y = q * R * np.cos(th) * L * .72 + .12 * L; x = q * R * np.sin(th) * W * .72; z = -.22 * L * (q * R) ** 2 * r.uniform(.4, 1.5) + .05 * L * np.cos(th * 5) * q
        rib = np.max([np.exp(-((th - a) * 14 * np.maximum(q, .15)) ** 2) for a, _ in lobes], 0); c = col * (1 + r.normal(0, .06, 3)) * (r.normal(1, .10) * (1 + .38 * rib) * (.93 + .1 * q))[..., None]
        h.grid(np.asarray(at) + d * y[..., None] + s * x[..., None] + n * z[..., None], c); h.rod([at, np.asarray(at) + d * .13 * L], .008 * L, col * 1.3, 4)
    return put
plane_leaf = lobed([(0, 1), (.82, .82), (-.82, .82), (1.75, .52), (-1.75, .52)], .72, 1.2)
def feather(pairs, L2, W2, twice=0, form=None, tip=True):
    """A leaf of many small ones along a rib. `twice`: the small ones are feathers themselves."""
    def put(h, r, at, d, n, L, W, col):
        d = unit(d); s = unit(np.cross(d, n)); n = np.cross(s, d); t = np.linspace(0, 1, 14); drop = r.uniform(.1, .5); rib = np.asarray(at) + d * (t * L)[:, None] - n * (drop * L * t ** 2 * .5)[:, None]; h.rod(rib, .006 * L + .0008, col * .9, 4); shape = form or (lambda q: np.sin(np.pi * (.12 + .80 * q)) ** .6)
        for i in range(pairs):
            q = .10 + .88 * (i + .5) / pairs; p = np.array([np.interp(q, t, rib[:, k]) for k in range(3)]); dd = unit(d - n * drop * q)
            for e in (-1, 1):
                w = unit(dd * .55 + s * e + n * r.normal(.05, .12)); ln = L2 * L * shape(q)
                if twice:
                    for j in range(twice):
                        z = (j + 1) / twice; b = p + w * ln * z
                        for g in (-1, 1): blade(h, r, b, unit(w * .7 + np.cross(n, w) * g), n + r.normal(0, .2, 3), ln * .30 * (1.1 - .5 * z), W2 * L, col, veins=0, rows=4, cols=3, curl=.1)
                    h.rod([p, p + w * ln], .0012, col * .9, 3)
                else: blade(h, r, p, w, n + r.normal(0, .15, 3), ln, W2 * L, col, rows=8, cols=5, veins=0, curl=.4)
        if tip and not twice: blade(h, r, rib[-1], d, n, L2 * L * .7, W2 * L, col, rows=8, cols=5, veins=0)
    return put

def sprig(r, leaf, L, W, cols, sides=6, per=7, angle=52, reach=.45, flat=.5, opposite=False, bark="6a5638", length=.86, wobble=.05, end=3, thick=.007, first=.16, rise=48, bloom=None):
    """A twig that starts at the middle of the lower edge, with side twigs and leaves all round them."""
    stems, todo = [], []
    def stem(at, d, ln, n):
        pts = [np.array(at, float)]
        for i in range(n): d = unit(d + r.normal(0, wobble, 3) * (1, 1, .6) + UP * .02); pts.append(pts[-1] + d * ln / n)
        return np.array(pts)
    main = stem((0, 0, 0), (r.normal(0, .04), 1, 0), length, 12); stems.append((main, thick))
    for i in range(sides):
        t = first + (.86 - first) * (i + r.uniform(.2, .8)) / max(sides, 1); p = np.array([np.interp(t * 12, np.arange(13), main[:, k]) for k in range(3)]); e = 1 if i % 2 else -1; a = math.radians(rise * r.uniform(.8, 1.2))
        stems.append((stem(p, (e * math.sin(a), math.cos(a), r.normal(0, .35)), reach * (1 - .55 * t) * r.uniform(.85, 1.15), 8), thick * .62))
    for k, (pts, th) in enumerate(stems):
        m = len(pts) - 1; many = per if k else int(per * 1.7); turn0 = r.uniform(0, TAU)
        for i in range(many):
            t = (.12 if k else .20) + (.88 if k else .8) * (i + .5) / many; p = np.array([np.interp(t * m, np.arange(m + 1), pts[:, q]) for q in range(3)]); j = min(int(t * m), m - 1); d = unit(pts[j + 1] - pts[j])
            for e in ((0, math.pi) if opposite else (0,)): todo.append((p, d, turn0 + i * (math.pi / 2 if opposite else GOLD) + e, angle))
        for q in range(end): todo.append((pts[-1], unit(pts[-1] - pts[-2]), turn0 + q * TAU / max(end, 1), angle * .45))
    h = Heap(); out = []
    for p, d, a, an in todo:
        s = unit(np.cross(d, (0, 0, 1))); o = np.cross(s, d); w = unit(s * math.cos(a) + o * math.sin(a) * flat); an = math.radians(an * r.uniform(.75, 1.25)); q = unit(d * math.cos(an) + w * math.sin(an)); face = unit(np.array([0, 0, 1.0]) + r.normal(0, .38, 3) + UP * .1)
        out.append((p, q, face, L * r.uniform(.72, 1.15)))
    # Kept inside the picture, with the foot in place.
    far = np.array([[abs(p[0] + q[0] * l) + .25 * W, p[1] + q[1] * l] for p, q, _, l in out]); k = min(.485 / far[:, 0].max(), .985 / far[:, 1].max()); k2 = min(1.0, max(k, .8)) if k < 1 else min(k, 1.12)
    for pts, th in stems: h.rod(pts * k, np.linspace(th, th * .45, len(pts)), rgb(bark), 6)
    for p, q, f, l in out: leaf(h, r, p * k, q, f, l * k, l * k * W / L, cols[r.integers(len(cols))] * r.uniform(.86, 1.12))
    if bloom: bloom(h, r, [(p * k, q, f) for p, q, f, l in out], [s[0] * k for s in stems])
    return h

greens = lambda *a: [rgb(x) for x in a]
def needles(h, r, path, L, W, cols, step, angle, tuft=2, flat=.45, back=0.0):
    path = np.asarray(path); ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); n = max(2, int(ln[-1] / step))
    for i in range(n):
        s = ln[-1] * (i + .5) / n; p = np.array([np.interp(s, ln, path[:, k]) for k in range(3)]); j = min(np.searchsorted(ln, s), len(path) - 1); d = unit(path[j] - path[j - 1]); x = unit(np.cross(d, (0, 0, 1))); o = np.cross(x, d)
        for q in range(tuft):
            a = r.uniform(0, TAU); w = unit(x * (math.copysign(1, math.cos(a)) * .5 + math.cos(a)) + o * math.sin(a) * flat); g = math.radians(angle * r.uniform(.7, 1.3)); blade(h, r, p, d * math.cos(g) + w * math.sin(g), np.array([0, 0, 1.0]) + r.normal(0, .3, 3), L * r.uniform(.8, 1.1), W, cols[r.integers(len(cols))], form=lambda t: np.clip(np.minimum(t * 14, (1 - t) * 5), .1, 1), veins=0, rows=4, cols=3, curl=.25)
def arc(at, d, ln, n=8, droop=0.0, r=None, wob=0.0):
    pts, d = [np.asarray(at, float)], unit(d)
    for i in range(n): d = unit(d - UP * droop / n + (r.normal(0, wob, 3) if r is not None else 0)); pts.append(pts[-1] + d * ln / n)
    return np.array(pts)

def pic_fir():
    r = seeded("fir"); h = Heap(); c = greens("2f4d33", "3a5a38", "446540"); main = arc((0, 0, 0), (0, 1, 0), .93, 12); h.rod(main, np.linspace(.008, .003, 13), rgb("6b5540")); needles(h, r, main, .055, .0052, c, .0055, 55)
    for i in range(13):
        t = .06 + .86 * i / 13
        for e in (-1, 1):
            q = arc((0, .93 * t, 0), (e * math.sin(1.02 - .2 * t), math.cos(1.02 - .2 * t), r.normal(0, .12)), .50 * (1 - t) ** .8 + .05, 8, -.12, r, .03); q[:, 0] = np.clip(q[:, 0], -.455, .455); h.rod(q, .0035, rgb("6b5540"), 4); needles(h, r, q, .048, .0052, c, .0060, 55)
            if t < .55:
                for g in (-1, 1): z = arc(q[4], unit(q[5] - q[4]) + np.array([g * .5, .5 * -g * e, 0]), .11 * (1 - t), 4); h.rod(z, .0025, rgb("6b5540"), 4); needles(h, r, z, .040, .005, c, .0070, 55)
    return h
def pic_pine():
    r = seeded("pine"); h = Heap(); c = greens("49683a", "57763f", "3f5d38", "6a8347")
    for i in range(9):
        t = i / 8; e = 1 if i % 2 else -1; at = np.array([0, .10 + .52 * t, 0]); d = unit((e * (1.0 - .9 * t), .75 + .5 * t, r.normal(0, .25))) if i < 8 else UP; q = arc(at, d, .26 - .10 * t, 8, -.25, r, .04); q[:, 0] = np.clip(q[:, 0], -.33, .33); h.rod(q, np.linspace(.006, .004, 9), rgb("7a5f42"), 5)
        needles(h, r, q[3:], .20, .0042, c, .0042, 42, 3, .8)
        for k in range(26): blade(h, r, q[-1], unit(unit(q[-1] - q[-2]) + r.normal(0, .45, 3) * (1, 1, .6)), np.array([0, 0, 1.0]) + r.normal(0, .3, 3), .19 * r.uniform(.7, 1.05), .0042, c[k % 4], form=lambda t: np.clip((1 - t) * 6, .1, 1), veins=0, rows=5, cols=3, curl=.3)
    h.rod(arc((0, 0, 0), UP, .62, 8), np.linspace(.009, .005, 9), rgb("7a5f42")); return h
def pic_scales(name, cols, spread, dens, thick):
    """Cypress and tamarisk: twigs that are green themselves, forked again and again."""
    r = seeded(name); h = Heap(); c = greens(*cols)
    def go(at, d, ln, depth):
        q = arc(at, d, ln, 6, 0, r, .05); q[:, 0] = np.clip(q[:, 0], -.48, .48); q[:, 1] = np.clip(q[:, 1], 0, .985); col = c[r.integers(len(c))] * r.uniform(.8, 1.2); m = 17; t = np.linspace(0, 1, m); p = np.stack([np.interp(t, np.linspace(0, 1, 7), q[:, k]) for k in range(3)], 1)
        h.rod(p, thick * (1.5 - .45 * depth) * (1 + .30 * (np.arange(m) % 2)) * np.linspace(1, .55, m), (rgb("6a5638") if depth == 0 else col), 5)
        if depth < 3:
            for i in range(dens[depth]):
                t = .14 + .84 * (i + .5) / dens[depth]; e = 1 if i % 2 else -1; b = np.array([np.interp(t, np.linspace(0, 1, 7), q[:, k]) for k in range(3)]); go(b, unit(unit(d) * math.cos(spread) + np.array([d[1], -d[0], 0]) * e * math.sin(spread) + r.normal(0, .12, 3)), ln * (.55 - .30 * t) * r.uniform(.8, 1.2), depth + 1)
    go((0, 0, 0), (0, 1, 0), .95, 0); return h
def pic_frond(cols, pairs=74, spread=1.05, top=.42, wide=.021, hang=.0):
    r = seeded("frond", cols[0]); h = Heap(); c = greens(*cols); h.rod([(0, 0, 0), (0, .5, 0), (0, .97, 0)], [.014, .009, .002], c[-1] * 1.5, 7)
    for i in range(pairs):
        t = i / (pairs - 1); y = .015 + .95 * t; ln = .46 * math.sin(math.pi * (.12 + .80 * t)) ** .55
        for e in (-1, 1):
            a = spread - (spread - top) * t + r.normal(0, .05); d = np.array([e * math.sin(a), math.cos(a), r.normal(.12, .16)]); blade(h, r, (0, y, 0), d, np.array([e * -.5, 0, 1.0]) + r.normal(0, .2, 3), min(ln * r.uniform(.88, 1.05), (.995 - y) / max(.2, d[1]) if t > .5 else 9), wide, c[r.integers(len(c))], form=lambda t: np.clip(np.minimum(.35 + t * 5, (1 - t) * 1.9), .04, 1), veins=0, rows=9, cols=5, fold=.7, curl=.25 + hang)
    return h
def pic_fan():
    r = seeded("fan"); h = Heap(); c = greens("6d8a45", "7a964e", "5f7c3f"); h.rod([(0, 0, 0), (0, .30, 0)], [.012, .010], rgb("8a8a4a"), 7)
    for i in range(46):
        a = -2.35 + 4.7 * (i + .5) / 46; ln = .47 * (1 - .10 * abs(a) / 2.35) * r.uniform(.94, 1.03) * (1 if abs(a) < 1.9 else .8); d = np.array([math.sin(a), math.cos(a), r.normal(.05, .05)])
        if .34 + d[1] * ln > .985: ln = .645 / max(.2, d[1])
        blade(h, r, (0, .34, 0), d, np.array([0, 0, 1.0]) + r.normal(0, .15, 3), ln, .052, c[i % 3], form=lambda t: np.clip(np.minimum(.04 + t * 1.7, (1 - t) * 2.2), .03, 1), veins=0, rows=13, cols=5, fold=.5, curl=.3)
    return h
def petals(h, r, at, face, R, n, col, eye, cup=.35, wide=.7, rows=6):
    face = unit(face); s = unit(np.cross(face, (.3, .8, .1))); o = np.cross(face, s)
    for i in range(n): a = TAU * i / n + r.normal(0, .06); w = s * math.cos(a) + o * math.sin(a); blade(h, r, at, unit(w + face * cup), face - w * cup, R * r.uniform(.9, 1.1), R * wide, col, form=lambda t: np.sin(np.pi * np.clip(t ** .9 * .86 + .06, 0, 1)) ** .7, veins=0, rows=rows, cols=5, curl=.5, fold=.12)
    if eye is not None: h.ball(np.asarray(at) + face * R * .12, R * .24, eye, 6)
def with_flowers(count, R, n, cols, eye=None, cup=.35, wide=.7, bunch=1, spread=.03):
    def put(h, r, leaves, stems):
        ends = [p for p in leaves if p[0][1] > .25]; r.shuffle(ends)
        for p, q, f in ends[:count]:
            for k in range(bunch):
                at = p + r.normal(0, spread, 3) * (bunch > 1) + np.array([0, 0, .05]); at[0] = np.clip(at[0], -.49 + R, .49 - R); at[1] = min(at[1], .985 - R); petals(h, r, at, np.array([0, 0, 1.0]) + r.normal(0, .5, 3) + UP * .2, R * r.uniform(.8, 1.1), n, cols[r.integers(len(cols))], eye, cup, wide)
    return put
def with_fruit(count, R, cols, squash=1.0):
    def put(h, r, leaves, stems):
        ends = [p for p in leaves if .3 < p[0][1] < .8 and abs(p[0][0]) < .36]; r.shuffle(ends)
        for p, q, f in ends[:count]: h.ball(p + np.array([0, -R, .03]), (R, R * squash, R), cols[r.integers(len(cols))] * r.uniform(.85, 1.1), 12)
    return put
def tuft(r, n, L, W, cols, lean=.35, base=.05, form=None, curl=.5, rows=9, y=0.0, veins=0, lo=.55):
    """Blades that rise together from the foot of the picture."""
    h = Heap()
    for i in range(n):
        x = r.normal(0, base); a = np.clip(x / max(base, .01) * lean * .6 + r.normal(0, lean * .5), -1.2, 1.2); d = unit((math.sin(a), math.cos(a), r.normal(0, .25))); ln = L * r.uniform(lo, 1.0); q = min(1.0, .485 / max(.01, abs(x + d[0] * ln)), .98 / max(.01, y + d[1] * ln)); s = -1 if a < 0 else 1
        blade(h, r, (x, y, r.normal(0, base * .5)), d, np.array([-s * math.cos(a) * .75, math.sin(abs(a)) * .75, .8]) + r.normal(0, .25, 3), ln * q, W * r.uniform(.8, 1.2), cols[r.integers(len(cols))] * r.uniform(.75, 1.15), form=form or (lambda t: np.clip(np.minimum(.5 + t * 2, (1 - t) * 1.7), .03, 1)), veins=veins, rows=rows, cols=5, curl=curl, fold=.45)
    return h
def pic_wheat():
    r = seeded("wheat"); c = greens("b79a4c", "c4a655", "a58b45", "98913f"); h = tuft(r, 46, .62, .011, c, .30, .13)
    for i in range(30):
        x = r.uniform(-.36, .36); q = arc((x * .75, 0, r.normal(0, .05)), (x * .25, 1, 0), r.uniform(.66, .84), 9, r.uniform(-.05, .1), r, .015); h.rod(q, .0028, c[2], 4); d = unit(q[-1] - q[-2] + np.array([np.sign(x) * .12, -.05, 0]))
        for k in range(9):
            p = q[-1] + d * .0125 * k
            for e in (-1, 1): s = unit(np.cross(d, (0, 0, 1))) * e; h.ball(p + s * .0055, (.0052, .0092, .0055), c[k % 2] * 1.15, 5); blade(h, r, p + s * .005, unit(d + s * .28), (0, 0, 1), .055, .0014, c[1] * 1.2, veins=0, rows=3, cols=3)
    return h
def pic_reed():
    r = seeded("reed"); c = greens("6f7f3c", "7f8c46", "8c8d4e", "5f7238"); h = Heap()
    for i in range(9):
        x = r.uniform(-.27, .27); top = r.uniform(.62, .84); q = arc((x, 0, r.normal(0, .06)), (x * .25, 1, 0), top, 10, 0, r, .012); h.rod(q, np.linspace(.0065, .003, 11), c[2], 6)
        for k in range(8): j = 2 + k; e = 1 if k % 2 else -1; blade(h, r, q[min(j, 10)], (e * r.uniform(.5, .9), 1, r.normal(0, .3)), (-e * .5, .3, .8), r.uniform(.18, .30) * (1 if abs(x + e * .2) < .46 else .5), .017, c[r.integers(4)], form=lambda t: np.clip(np.minimum(.5 + t * 3, (1 - t) * 1.5), .02, 1), veins=0, curl=.8)
        for k in range(150): t = r.uniform(0, 1); p = q[-1] + UP * .13 * t; w = r.normal(0, 1, 3) * (1, .3, 1); blade(h, r, p, unit(w * .5 + UP * .9 + np.array([.25, 0, 0])), (0, 0, 1), .038 * (1 - .5 * t), .0035, rgb(("8d7358", "a08a68", "7c6450")[k % 3]), veins=0, rows=3, cols=3)
    return h
def pic_herb(kind):
    """What grows low, seen from the side: flowers of the beds, crops, weeds, ferns."""
    r = seeded(kind); g = greens("5b7f3a", "6a8d42", "4d7034")
    if kind == "marigold": h = sprig(r, blade, .11, .034, g, 8, 6, 55, .42, .6, length=.7, bark="6b8440"); p, R, n, c, e, cup, wd = 15, .052, 16, greens("e88a1a", "f0a524", "d96a14"), rgb("b85a10"), .5, .42
    elif kind == "petunia": h = sprig(r, blade, .12, .062, g, 9, 6, 60, .45, .6, length=.62, bark="6b8440"); p, R, n, c, e, cup, wd = 17, .058, 5, greens("c23a8e", "e9e2ee", "7d3fa8", "d9486e"), rgb("e8d77a"), .3, 1.15
    elif kind == "rose": h = sprig(r, blade, .13, .070, greens("3f6a34", "4b783a", "5c8640"), 9, 7, 55, .45, .6, length=.80); p, R, n, c, e, cup, wd = 9, .052, 13, greens("c22f3a", "b5243a", "d9566a"), rgb("8f1c2a"), 1.0, .85
    elif kind == "daisy": h = tuft(r, 34, .34, .024, g, .7, .10); p, R, n, c, e, cup, wd = 0, .045, 14, greens("f2ede2"), rgb("e3b23c"), .1, .34
    elif kind == "lavender":
        h = tuft(r, 70, .50, .010, greens("8b9a78", "7d8d6b", "98a684"), .5, .12)
        for i in range(34):
            x = r.uniform(-.38, .38); q = arc((x * .5, .1, r.normal(0, .06)), (x * .9, 1, 0), r.uniform(.55, .80), 8, 0, r, .02); h.rod(q, .0024, rgb("8b9a68"), 4)
            for k in range(26): t = k / 26; h.ball(q[-1] - unit(q[-1] - q[-2]) * .16 * t + r.normal(0, .0055, 3), (.0075, .009, .0075), rgb(("7a5fae", "8d72c0", "6a4f9c")[k % 3]), 5)
        return h
    elif kind == "tulip":
        h = tuft(r, 26, .58, .055, greens("6f9156", "7d9c60", "5f8450"), .45, .16, curl=.35, veins=0)
        for i in range(11):
            x = -.36 + .072 * i + r.normal(0, .015); q = arc((x * .8, 0, r.normal(0, .06)), (x * .2, 1, 0), r.uniform(.70, .84), 8, 0, r, .01); h.rod(q, .006, rgb("7d9c60"), 6); col = greens("d9362e", "e8b32e", "e9e2ee", "c2417a")[i % 4]
            for k in range(6): a = TAU * k / 6; w = np.array([math.cos(a), 0, math.sin(a)]); blade(h, r, q[-1] + w * .008, UP + w * .28, w * -1, .115, .058, col * (1.08 if k % 2 else .92), curl=-.55, veins=0, rows=9, cols=5, fold=-.3)
        return h
    elif kind == "weed":
        h = tuft(r, 24, .55, .012, greens("7d8c4a", "8f9a58", "6b7f40"), .6, .10)
        for i in range(7): x = r.uniform(-.3, .3); q = arc((x * .3, 0, 0), (x * 1.3, 1, r.normal(0, .3)), r.uniform(.45, .78), 9, 0, r, .06); q[:, 0] = np.clip(q[:, 0], -.42, .42); h.rod(q, .0034, g[0], 5); [blade(h, r, q[k], unit((1 if (k + i) % 2 else -1, .55, r.normal(0, .5))), (0, .2, 1), .115 * (1.15 - .08 * k), .036, g[(k + i) % 3], rows=10, ripple=.10) for k in range(1, 10)]; petals(h, r, q[-1] + np.array([0, .0, .01]), (r.normal(0, .4), .6, .8), .024, 12, rgb("e3c33c"), None, .3, .35)
        return h
    elif kind == "dandelion":
        h = Heap()
        for i in range(30): a = r.uniform(-1.5, 1.5); blade(h, r, (r.normal(0, .02), .01, 0), (math.sin(a), max(.12, math.cos(a) * .6), r.normal(.2, .3)), (0, .6, .8), r.uniform(.28, .46), .085, g[i % 3], form=lambda t: np.sin(np.pi * t ** 1.35) ** .7 * (1 - .45 * ((t * 6) % 1)), rows=31, veins=0, curl=.6, fold=.3)
        p, R, n, c, e, cup, wd = 0, .036, 22, greens("ecc52a"), rgb("d9a41e"), .25, .22
    elif kind == "fern":  # One frond: a rib with feathers that get shorter towards both ends.
        h = Heap(); feather(17, .30, .0125, 9, lambda q: (1 - q) ** .75 * min(1, .40 + 2.6 * q))(h, r, (0, 0, 0), (0, 1, 0), (0, 0, 1), .99, .1, greens("55803a", "648f42", "4a7236")[1])
        return h
    elif kind == "cabbage":
        h = Heap()
        for i in range(34): a = i * GOLD; t = i / 34; w = np.array([math.cos(a), 0, math.sin(a)]); blade(h, r, (0, .05, 0) + w * .02, unit(w * (1.15 - .85 * t) + UP * (.30 + .8 * t)), unit(UP * (1 - .8 * t) - w * (.2 + .8 * t)), .43 - .12 * t, .34 - .08 * t, greens("7f9d62", "8fae6c", "6d8d58")[i % 3] * (.85 + .35 * t), form=lambda q: np.clip(np.sin(np.pi * q ** .6) ** .6, .10, 1), rows=17, cols=13, ripple=.05, curl=-.35 + .5 * (1 - t), veins=6, vein=1.5, fold=-.1)
        return h
    elif kind == "maize":
        h = Heap()
        for i, x in enumerate((-.20, .02, .22)):
            q = arc((x, 0, .04 * i), (0, 1, 0), .82 + .04 * i, 12, 0, r, .012); h.rod(q, np.linspace(.013, .006, 13), g[0] * 1.1, 8)
            for k in range(9): e = 1 if k % 2 else -1; ln = r.uniform(.28, .40) * (1 - .04 * k); ln = min(ln, (.48 - e * x) / .72); blade(h, r, q[1 + k], (e * .8, .9, r.normal(0, .3)), (-e * .6, .5, .6), ln * 1.2, .050, g[(k + i) % 3] * 1.1, form=lambda t: np.clip(np.minimum(.5 + t * 3, (1 - t) * 1.4), .02, 1), veins=0, vein=1.6, curl=1.3, rows=17, ripple=.04)
            for k in range(9): blade(h, r, q[-1], (r.normal(0, .5), 1, r.normal(0, .4)), (0, 0, 1), .10, .006, rgb("c4a866"), veins=0, rows=5, cols=3)
            h.ball(q[6] + np.array([.03, .02, .02]), (.022, .070, .022), rgb("9cb060"), 10)
        return h
    elif kind == "sunflower":
        h = Heap()
        for i, x in enumerate((-.24, .0, .23)):
            q = arc((x, 0, .03 * i), (0, 1, 0), (.72, .84, .66)[i], 10, 0, r, .012); h.rod(q, np.linspace(.012, .008, 11), g[1], 8)
            for k in range(8): e = 1 if k % 2 else -1; blade(h, r, q[1 + k], (e, .55, r.normal(0, .4)), (0, .5, .8), .21, .15, g[(k + i) % 3], form=lambda t: np.sin(np.pi * t ** .55) ** .8, curl=.8)
            petals(h, r, q[-1] + np.array([0, .02, .05]), (r.normal(0, .15), -.1, 1), .118, 22, rgb("eeb21e"), None, .15, .26, 8); h.ball(q[-1] + np.array([0, .02, .055]), (.058, .058, .022), rgb("4a3018"), 12)
        return h
    elif kind == "drygrass": return tuft(r, 120, .95, .0085, greens("bfa86a", "cdb87c", "a8915a", "b7a05e"), .62, .06, curl=.7, lo=.35)
    elif kind == "blades": return tuft(r, 90, .95, .016, greens("6f8f45", "7f9d4e", "5f8040", "98a75c"), .5, .13, curl=.6, lo=.4)
    elif kind == "bramble": h = sprig(r, blade, .12, .078, greens("3f6535", "4d733a", "64803f", "8a6a3a"), 10, 8, 60, .55, .8, length=.75, bark="7a4a3a"); p, R, n, c, e, cup, wd = 10, .018, 5, greens("2a1a2a", "7a1f2a"), rgb("2a1a2a"), 1.0, .9
    if kind in ("daisy", "dandelion"):
        for i in range(9 if kind == "daisy" else 4): x = r.uniform(-.34, .34); q = arc((x * .4, 0, 0), (x * .9, 1, r.normal(0, .2)), r.uniform(.42, .85) * (1 if kind == "daisy" else .75), 8, 0, r, .03); h.rod(q, .0034, g[1], 5); petals(h, r, q[-1], (x, .7, .9), R, n, c[0], e, cup, wd)
    else:
        done = 0
        for k in range(400):
            q = h.v[r.integers(len(h.v))][-1]
            if q[1] < .32 or done >= p: continue
            done += 1; at = q + np.array([0, .02, .06]); at[0] = np.clip(at[0], -.44, .44); at[1] = min(at[1], .93); petals(h, r, at, np.array([0, .35, 1.0]) + r.normal(0, .35, 3), R * r.uniform(.85, 1.1), n, c[r.integers(len(c))], e, cup, wd)
            if kind == "rose": petals(h, r, at + np.array([0, .003, .012]), (0, .2, 1), R * .62, 9, c[0] * .9, None, 1.3, .9)
    return h
def pic_house(kind):
    """The big leaves of plants in pots, one to a picture."""
    r = seeded(kind); h = Heap(); z = (0, 0, 1)
    if kind == "monstera":
        h.rod([(0, 0, 0), (0, .16, 0)], .010, rgb("5b7f3a")); th = np.linspace(-2.9, 2.9, 241); q = np.linspace(0, 1, 13)[:, None]; heart = .50 * (1 - .13 * np.cos(th) + .05 * np.abs(th)) * np.where(np.abs(th) > 2.5, 1 - (np.abs(th) - 2.5) * .9, 1); slit = np.clip(np.abs(((np.abs(th) * 2.9 + .35) % 1) - .5) * 7, 0, 1); cut = np.where((np.abs(th) > .25) & (np.abs(th) < 2.3), .45 + .55 * slit, 1); R = heart * cut
        x = q * R * np.sin(th) * .93; y = .43 + q * R * np.cos(th) * 1.05; x, y = np.clip(x, -.485, .485), np.clip(y, .01, .985); rib = np.exp(-(x * 60) ** 2) + .5 * np.exp(-((((np.abs(th) * 2.9 + .85) % 1) - .5) * 9) ** 2); h.grid(np.stack([x, y, .06 * np.cos(np.abs(th) * 18) * q * .25 - .25 * x ** 2 - .2 * (y - .43) ** 2], -1), rgb("3f6d35") * (1 + .35 * rib)[..., None])
    elif kind == "snake":
        for i in range(7): x = -.27 + .09 * i; blade(h, r, (x * .6, 0, .02 * (i % 3)), (x * .45, 1, 0), z, r.uniform(.70, .97), .095, rgb("4d6f45"), form=lambda t: np.clip(np.minimum(.6 + t, (1 - t) * 3.0), .03, 1) ** .8, veins=0, rows=41, cols=9, curl=.05, fold=.35); g = h.c[-1].reshape(41, 9, 3).copy(); t = np.linspace(0, 1, 41)[:, None]; u = np.abs(np.linspace(-1, 1, 9))[None]; g *= (1 + .45 * np.sin(t * 60 + 2 * np.sin(t * 23) + u))[..., None] * .8; g = np.where((u > .8)[..., None], rgb("c9c46a"), g); h.c[-1] = np.clip(g.reshape(-1, 3), 0, 1)
    elif kind == "banana": h.rod([(0, 0, 0), (0, .99, 0)], [.014, .003], rgb("8fae5c")); blade(h, r, (0, .02, .004), UP, z, .96, .62, rgb("54853f"), form=lambda t: np.clip(np.sin(np.pi * np.clip(t * .97 + .03, 0, 1)) ** .45, .02, 1), rows=61, cols=21, veins=26, vein=1.25, curl=.15, ripple=.02)
    return h
def pic_agave():
    r = seeded("agave"); h = Heap(); blade(h, r, (0, 0, 0), UP, (0, 0, 1), .985, .30, rgb("7f9a80"), form=lambda t: np.clip(np.minimum(.72 + t * 1.2, (1 - t) * 2.2), .02, 1) ** .9 * (1 + .05 * (np.sin(t * 90) > .3)), rows=81, cols=13, veins=0, curl=.1, fold=.5); g = h.c[-1].reshape(81, 13, 3).copy(); g[:, (0, -1)] = rgb("c9b878"); g[-6:] = rgb("5a3a28"); h.c[-1] = g.reshape(-1, 3); return h
def pic_fallen(cols, put, L, W, n):
    """Leaves on the ground, seen from above."""
    r = seeded("fallen", cols[0]); h = Heap(); c = greens(*cols)
    for i in range(n): a = r.uniform(0, TAU); q = math.sqrt(r.uniform(0, 1)) * .42; b = r.uniform(0, TAU); put(h, r, (math.cos(a) * q, .5 + math.sin(a) * q, .002 * i), (math.cos(b), math.sin(b), r.normal(0, .15)), np.array([0, 0, 1.0]) + r.normal(0, .25, 3), L * r.uniform(.7, 1.1), W, c[i % len(c)])
    return h
PICTURES = {
    "plane": lambda: sprig(seeded("plane"), plane_leaf, .27, .27, greens("6d8c3f", "7b9a49", "5f7f3a", "88a052"), 5, 4, 62, .42, .5, bark="7a6a4a", length=.80),
    "ficus": lambda: sprig(seeded("ficus"), blade, .135, .056, greens("35602f", "3f6c34", "2d5429", "56803e"), 8, 8, 50, .48, .6, bark="8a8274"),
    "jacaranda": lambda: sprig(seeded("jac"), feather(13, .24, .018, 5), .40, .05, greens("5f8a42", "6d9a4c", "7da657"), 4, 3, 55, .34, .5, end=2, bark="7d6a50", length=.66),
    "jacbloom": lambda: sprig(seeded("jb"), feather(9, .20, .018, 4), .26, .05, greens("6d9a4c", "7da657"), 6, 2, 60, .45, .5, end=1, bark="7d6a50", length=.78, bloom=with_flowers(30, .030, 5, greens("8a6fc4", "9d84d4", "7a5cb4", "b09ae0"), None, .9, .8, 9, .040)),
    "poplar": lambda: sprig(seeded("pop"), lambda h, r, a, d, n, L, W, c: blade(h, r, a, d, n, L, W, c, form=lambda t: np.sin(np.pi * t ** .52) ** .9), .125, .105, greens("63883f", "729648", "557a38", "8aa552"), 7, 7, 62, .46, .6, bark="7d735c"),
    "olive": lambda: sprig(seeded("olive"), blade, .115, .021, greens("6b7a4c", "7b8a5c", "94a07a", "5b6b42", "a5ae8e"), 9, 9, 46, .50, .7, opposite=True, bark="8c8474"),
    "orange": lambda: sprig(seeded("orange"), blade, .15, .066, greens("34602c", "3f6e32", "2c5427", "588038"), 7, 7, 56, .44, .6, bark="6d6248"),
    "pome": lambda: sprig(seeded("pome"), blade, .095, .032, greens("5a8238", "6a9242", "4c7432", "84a04a"), 9, 9, 52, .50, .7, opposite=True, bark="8a7a62"),
    "oak": lambda: sprig(seeded("oak"), lambda h, r, a, d, n, L, W, c: blade(h, r, a, d, n, L, W, c, form=lambda t: np.sin(np.pi * t ** 1.25) ** .75 * (1 + .22 * np.sin(t * 29)), rows=31), .175, .105, greens("567a36", "64883e", "4a6c30", "7c9246"), 7, 6, 55, .46, .6, bark="6a5c48"),
    "birch": lambda: sprig(seeded("birch"), lambda h, r, a, d, n, L, W, c: blade(h, r, a, d, n, L, W, c, form=lambda t: np.sin(np.pi * t ** .58) ** .95 * (1 + .06 * np.sin(t * 70)), rows=21), .095, .068, greens("7a9a45", "88a850", "6b8c3e", "a0b058"), 9, 8, 58, .52, .7, bark="5a4638"),
    "box": lambda: sprig(seeded("box"), blade, .062, .036, greens("48703a", "557e40", "3d6233", "6d9248"), 13, 11, 52, .50, .8, opposite=True, bark="6d6248"),
    "oleander": lambda: sprig(seeded("ole"), blade, .22, .034, greens("4c7440", "5a824a", "426838"), 6, 9, 42, .44, .6, bark="7d7a5c", bloom=with_flowers(10, .034, 5, greens("d9668a", "e48aa4", "cf5078"), rgb("f0d0c0"), .35, .95, 4, .04)),
    "bougain": lambda: sprig(seeded("bou"), blade, .10, .058, greens("4f7a38", "5f8a40"), 9, 5, 55, .52, .7, bark="7d6a50", bloom=with_flowers(44, .038, 3, greens("c2247e", "d43a92", "b01c6c", "e05aa6"), None, .7, 1.0, 4, .040)),
    "shrub": lambda: sprig(seeded("shrub"), blade, .115, .062, greens("52793a", "618a42", "456a34", "7a944a"), 9, 7, 56, .50, .7, bark="6a5638"),
    "dry": lambda: sprig(seeded("dry"), blade, .040, .013, greens("9a9464", "8a8a5a", "a8a070", "7d7f52"), 15, 7, 50, .55, .8, bark="8f7f64", thick=.006),
    "acacia": lambda: sprig(seeded("aca"), feather(10, .26, .014, 6), .21, .05, greens("667f42", "76904c", "59723a"), 9, 6, 58, .50, .6, bark="7a6448", end=2),
    "tamarisk": lambda: pic_scales("tam", ("7f9468", "8fa276", "72885e", "b0909a"), .62, (15, 9, 4), .0050),
    "cypress": lambda: pic_scales("cyp", ("3a5a38", "466842", "2f4d30"), .60, (17, 10, 5), .0075),
    "fir": pic_fir, "pine": pic_pine,
    "palm": lambda: pic_frond(("6f8a52", "7d9860", "61794a", "8c9e68")), "deadpalm": lambda: pic_frond(("9a7f56", "ab9064", "866c48"), 50, 1.3, .7, .016, .5), "fan": pic_fan,
    "fallen": lambda: pic_fallen(("a8803a", "8f5f2e", "b5933f", "7a5a34", "94823c"), plane_leaf, .15, .15, 34), "fallen2": lambda: pic_fallen(("9c8038", "a86a30", "7d6a3a", "b09a48"), blade, .11, .045, 62),
    "wheat": pic_wheat, "reed": pic_reed, "agave": pic_agave, **{k: (lambda k=k: pic_herb(k)) for k in ("marigold", "petunia", "rose", "daisy", "lavender", "tulip", "weed", "dandelion", "fern", "cabbage", "maize", "sunflower", "drygrass", "blades", "bramble")}, **{k: (lambda k=k: pic_house(k)) for k in ("monstera", "snake", "banana")}}
BIG = "plane ficus jacaranda jacbloom poplar olive orange pome oak birch palm fan fir pine cypress acacia".split()

# Bark: a piece that repeats without a seam. Across is round the trunk, down is along it.
def cloud(r, n, beta=1.6, across=1.0, along=1.0, low=1):
    fy, fx = np.meshgrid(np.fft.fftfreq(n) * n / along, np.fft.fftfreq(n) * n / across, indexing="ij"); f = np.hypot(fx, fy); a = np.where(f >= low, 1 / np.maximum(f, 1) ** beta, 0); z = np.fft.ifft2(a * np.exp(1j * r.uniform(0, TAU, (n, n)))).real; return z / z.std()
def cells(r, n, count, across=1.0, along=1.0, warp=0.0):
    """How far it is to the edge between plates, and which plate this is."""
    p = r.uniform(0, 1, (count, 2)); y, x = np.meshgrid(np.arange(n) / n, np.arange(n) / n, indexing="ij"); x = (x + warp * cloud(r, n, 2.0)) % 1; y = (y + warp * cloud(r, n, 2.0)) % 1; best = np.full((n, n), 9.0); second = best.copy(); which = np.zeros((n, n), int)
    for i, (a, b) in enumerate(p):
        dx = np.abs(x - a); dy = np.abs(y - b); d = np.hypot(np.minimum(dx, 1 - dx) * across, np.minimum(dy, 1 - dy) * along); q = d < best; second = np.where(q, best, np.minimum(second, d)); which[q] = i; best = np.minimum(best, d)
    return second - best, which
def bark(name, n=512):
    r = seeded("bark", name); mix = lambda a, b, t: a[None, None] * (1 - t[..., None]) + b[None, None] * t[..., None]; norm = lambda z: (z - z.min()) / (z.max() - z.min()); deep = 1.0
    fine = cloud(r, n, 1.1, .7, 1.4)
    if name == "oak": e, w = cells(r, n, 70, 1.0, .30, .014); z = ease(0, .022, e) * .8 + .07 * cloud(r, n, 1.3, 1, .3) + .03 * fine; c = mix(rgb("463a2e"), rgb("9a8a74"), np.clip(z * .95, 0, 1)); deep = 5
    elif name == "pine": e, w = cells(r, n, 46, 1.0, .55, .03); z = ease(0, .03, e) * .75 + .06 * cloud(r, n, 1.2) + .03 * fine; c = mix(rgb("3a2a20"), rgb("a8744e"), np.clip(z, 0, 1)) * (1 + .18 * np.sin(w * 2.1))[..., None]; deep = 5
    elif name == "olive": q = cloud(r, n, 1.7, 1.0, .28); z = .5 + .22 * q - .25 * np.exp(-(cloud(r, n, 2.0, 1, .4) * 3) ** 2) + .05 * fine; c = mix(rgb("55493c"), rgb("a89c86"), np.clip(z, 0, 1)); deep = 4
    elif name == "plane":
        e, w = cells(r, n, 60, 1.0, .8, .035); t = np.array([.0, .35, .7, 1.0])[w % 4]; z = .5 + .10 * t * ease(0, .006, e) + .02 * fine; pal = np.array([rgb("bdb49a"), rgb("aaa388"), rgb("948d74"), rgb("b0a288")]); c = pal[w % 4] * (1 + .07 * fine)[..., None]; deep = 3
    elif name == "smooth": z = .5 + .05 * cloud(r, n, 1.9, .6, 1.6) + .03 * fine; c = mix(rgb("6f685c"), rgb("a29a8a"), np.clip(.5 + .22 * cloud(r, n, 1.8, .8, 1.2), 0, 1)); deep = 2.5
    elif name == "birch":
        a = cloud(r, n, 1.3, .16, 2.2); mark = ease(1.35, 1.9, a); e, w = cells(r, n, 5, .8, 1.6, .05); big = (1 - ease(0, .10, e)) * ease(.3, 1.1, cloud(r, n, 1.7)); z = .6 - .25 * mark - .3 * big + .02 * fine; c = mix(mix(rgb("d9d4c6"), rgb("f1eee6"), np.clip(.5 + .3 * cloud(r, n, 1.7), 0, 1)).reshape(-1, 3).mean(0), rgb("2e2822"), np.clip(mark * .85 + big, 0, 1)) * (1 + .05 * fine)[..., None]; deep = 2.5
    elif name == "palm":  # Rows of the feet of old leaves.
        y, x = np.meshgrid(np.arange(n) / n, np.arange(n) / n, indexing="ij"); x, y = x + .006 * cloud(r, n, 2.0), y + .008 * cloud(r, n, 2.0); u, v = (x * 6 + y * 5), (y * 5 - x * 6); a = np.abs((u % 1) - .5) * 2; b = np.abs((v % 1) - .5) * 2; e = 1 - np.maximum(a, b); up = ((u % 1) + (v % 1)) / 2; z = ease(0, .22, e) * (.45 + .55 * up) + .06 * cloud(r, n, 1.2, .3, 1.6) + .04 * fine; c = mix(rgb("3a2e22"), rgb("9c8466"), np.clip(z, 0, 1)); deep = 6
    elif name == "fibre": z = .5 + .20 * cloud(r, n, 1.4, 1.0, .10) + .05 * fine; c = mix(rgb("5a4536"), rgb("a08a72"), np.clip(z, 0, 1)); deep = 3.5
    elif name == "rock": z = .5 + .20 * cloud(r, n, 1.8) + .07 * cloud(r, n, 1.0); e, w = cells(r, n, 14, 1, 1, .06); z -= .22 * (1 - ease(0, .015, e)); c = mix(rgb("6b675f"), rgb("b0aa9c"), np.clip(z, 0, 1)); deep = 4
    elif name == "dead": z = .5 + .20 * cloud(r, n, 1.5, 1.0, .12) - .3 * ease(1.3, 1.8, cloud(r, n, 1.5, 1, .1)) + .04 * fine; c = mix(rgb("5d554a"), rgb("b3a896"), np.clip(z, 0, 1)); deep = 4
    elif name == "cut": y, x = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n), indexing="ij"); q = np.hypot(x, y) + .03 * cloud(r, n, 2.2); z = .6 + .12 * np.sin(q * 62) + .04 * fine; c = mix(rgb("6b4f34"), rgb("c4a27a"), np.clip(z, 0, 1)) * np.where(q > .90, .45, 1.0)[..., None]; deep = 2
    gx = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) * deep * 2.2; gy = (np.roll(z, -1, 0) - np.roll(z, 1, 0)) * deep * 2.2; nn = unit(np.stack([-gx, gy, np.ones_like(z)], -1)); c = np.clip(c, 0, 1) ** (1 / 2.2)
    save_pic(OUT + "bark_%s.webp" % name, c); save_pic(OUT + "bark_%s_n.webp" % name, nn * .5 + .5); print("bark", name, flush=True)
BARKS = ["oak", "pine", "olive", "plane", "smooth", "birch", "palm", "fibre", "rock", "dead", "cut"]

# ---------------------------------------------------------------- Models
def normals_of(v, f):
    n = np.zeros_like(v); a = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); [np.add.at(n, f[:, k], a) for k in range(3)]; return unit(n)
class Mesh:
    """Triangles by picture: {picture: [points, normals, uv, colours, faces]}. Pictures are called bark_..., leaf_..., grass or far."""
    def __init__(self): self.p = {}
    def add(self, pic, v, n, uv, c, f):
        q = self.p.setdefault(pic, [[], [], [], [], [], 0]); v = np.asarray(v, float).reshape(-1, 3); q[0].append(v); q[1].append(np.asarray(n, float).reshape(-1, 3)); q[2].append(np.asarray(uv, float).reshape(-1, 2)); q[3].append(np.broadcast_to(np.asarray(c, float), (len(v), 3)) if np.ndim(c) == 1 else np.asarray(c, float).reshape(-1, 3)); q[4].append(np.asarray(f, int).reshape(-1, 3) + q[5]); q[5] += len(v)
    def points(self): return np.concatenate([np.concatenate(q[0]) for q in self.p.values()])
    def count(self): return sum(len(f) for q in self.p.values() for f in q[4])
    def tube(self, pic, path, radii, sides, light=1.0, moss=0.0, lumps=None, tile=1.0):
        path, radii = np.asarray(path, float), np.asarray(radii, float); m = len(path); d = unit(np.gradient(path, axis=0)); along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); a = np.linspace(0, TAU, sides + 1); s = side_of(d[0]); v = np.zeros((m, sides + 1, 3)); n = v.copy()
        for i in range(m):
            s = unit(s - d[i] * np.dot(s, d[i])); o = np.cross(d[i], s); w = s[None] * np.cos(a)[:, None] + o[None] * np.sin(a)[:, None]; k = radii[i] * (lumps(path[i], a) if lumps else 1.0); v[i] = path[i] + w * np.reshape(k, (-1, 1)); n[i] = w
        i = np.arange(m - 1)[:, None] * (sides + 1) + np.arange(sides)[None]; i = i.ravel(); f = np.concatenate([np.stack([i, i + 1, i + sides + 1], 1), np.stack([i + 1, i + sides + 2, i + sides + 1], 1)])
        if lumps: q = normals_of(v.reshape(-1, 3), f).reshape(m, sides + 1, 3); q[:, 0] = q[:, -1] = unit(q[:, 0] + q[:, -1]); n = q  # Bumps in the shape show in its light.
        round_ = max(1, round(radii.max() * TAU / tile * 1.0)); u = np.broadcast_to(a[None] / TAU * round_, (m, sides + 1)); t = np.broadcast_to(along[:, None] / tile, (m, sides + 1)); c = np.zeros((m, sides + 1, 3)); c[..., 0] = np.reshape(np.broadcast_to(light, m), (m, 1)); c[..., 1] = np.clip(np.reshape(np.broadcast_to(moss, m), (m, 1)) * (.3 + .7 * np.clip(n[..., 1] + .5, 0, 1)), 0, 1); self.add(pic, v, n, np.stack([u, t], -1), c, f)
    def card(self, pic, at, way, face, high, wide, rows=1, light=1.0, bend=.18, shade=None, round_=.5, free=1.0, own=0.0, cols=1, fold=0.0, box=(0, 0, 1, 1), foot=0.0):
        """A bent card that starts at `at` and points along `way`. `shade` is the way its light comes from."""
        way = unit(way); side = np.cross(way, face); side = unit(side) if np.linalg.norm(side) > .05 else side_of(way); up = np.cross(side, way); t = np.linspace(0, 1, rows + 1)[:, None]; u = np.linspace(-.5, .5, cols + 1)[None]; T, U = np.broadcast_arrays(t, u)
        v = np.asarray(at) + way * (T * high)[..., None] + side * (U * wide)[..., None] - UP * (bend * high * T ** 2)[..., None] - up * (np.abs(U) * fold * wide)[..., None]; base = unit(shade if shade is not None else up); n = unit(base + side * (U * round_ * 2)[..., None] + up * (.15 + 0 * T)[..., None]); c = np.stack([np.broadcast_to(light, T.shape) * np.ones_like(T), foot + (1 - foot) * T * free, np.full(T.shape, own)], -1)
        i = (np.arange(rows)[:, None] * (cols + 1) + np.arange(cols)[None]).ravel(); f = np.concatenate([np.stack([i, i + 1, i + cols + 1], 1), np.stack([i + 1, i + cols + 2, i + cols + 1], 1)]); self.add(pic, v, n, np.stack([box[0] + (U + .5) * (box[2] - box[0]), box[1] + T * (box[3] - box[1])], -1), c, f)
    def lump(self, pic, v, f, light=1.0, moss=0.0, tile=1.0, uv=None):
        n = normals_of(v, f); g = np.abs(n); a = np.argmax(g, 1); q = np.where((a == 0)[:, None], v[:, (2, 1)], np.where((a == 1)[:, None], v[:, (0, 2)], v[:, (0, 1)])) / tile if uv is None else uv; c = np.zeros_like(v); c[:, 0] = light; c[:, 1] = np.clip(moss * ease(-.1, .6, n[:, 1]), 0, 1); self.add(pic, v, n, q, c, f)

def ball_faces(rows, cols):
    i = (np.arange(rows)[:, None] * (cols + 1) + np.arange(cols)[None]).ravel(); return np.concatenate([np.stack([i, i + 1, i + cols + 1], 1), np.stack([i + 1, i + cols + 2, i + cols + 1], 1)])
def ball(rows, cols):
    a, b = np.meshgrid(np.linspace(0, math.pi, rows + 1), np.linspace(0, TAU, cols + 1), indexing="ij"); return np.stack([np.sin(a) * np.cos(b), np.cos(a), np.sin(a) * np.sin(b)], -1).reshape(-1, 3), ball_faces(rows, cols)

# --- Skeletons: chains of (points, radii), and places where twigs with leaves sit (point, way)
def colonize(r, trunk, blobs, count, step, kill, rise=.05, gnarl=.12, limit=1800, stems=()):
    """Branches grow towards free places in the crown, until each is taken."""
    pts = []
    vol = np.array([b[3] * b[4] * b[5] for b in blobs]); share = r.choice(len(blobs), count, p=vol / vol.sum())
    for i in share: b = blobs[i]; w = unit(r.normal(size=3)) * r.uniform(0, 1) ** .38; pts.append(np.array(b[:3]) + w * b[3:6])
    pts = np.array(pts); pos = [np.asarray(p, float) for p in trunk]; par = [-1] + list(range(len(pos) - 1)); 
    for s in stems:  # Main limbs that are there from the start.
        last = len(trunk) - 1
        for p in s: pos.append(np.asarray(p, float)); par.append(last); last = len(pos) - 1
    near = np.full(len(pts), 1e9); who = np.zeros(len(pts), int); fresh = list(range(len(pos))); kids = np.zeros(limit + 400, int)
    for _ in range(260):
        for i in fresh:
            if i < 2 and len(trunk) > 3: continue
            d = np.linalg.norm(pts - pos[i], axis=1); q = d < near; near[q] = d[q]; who[q] = i
        keep = near > kill; pts, near, who = pts[keep], near[keep], who[keep]; fresh = []
        if not len(pts) or len(pos) > limit: break
        for i in np.unique(who):
            if kids[i] > 3: near[who == i] = 1e9; continue
            way = unit(unit(pts[who == i] - pos[i]).mean(0) + r.normal(0, gnarl, 3) + UP * rise + .45 * unit(pos[i] - pos[par[i]] if par[i] >= 0 else UP)); q = pos[i] + way * step
            if kids[i] and min(np.linalg.norm(q - pos[k]) for k in range(max(0, len(pos) - 300), len(pos)) if par[k] == i or k == i) < step * .25: near[who == i] = 1e9; continue
            kids[i] += 1; pos.append(q); par.append(i); fresh.append(len(pos) - 1)
        if not fresh: break
    return np.array(pos), np.array(par)
def thicken(pos, par, thick, tip=.005, smooth=2):
    n = len(pos); kids = [[] for _ in range(n)]; [kids[par[i]].append(i) for i in range(1, n)]
    def pipe(e):
        w = np.zeros(n)
        for i in range(n - 1, -1, -1): w[i] = max(tip ** e, sum(w[k] for k in kids[i]))
        return w ** (1 / e)
    lo, hi = 1.2, 5.0
    for _ in range(18): e = (lo + hi) / 2; (lo, hi) = (e, hi) if pipe(e)[0] > thick else (lo, e)
    rad = pipe(e); main = [max(k, key=lambda q: rad[q]) if k else -1 for k in kids]
    for _ in range(smooth): p2 = pos.copy(); m = [i for i in range(1, n) if main[i] >= 0]; p2[m] = pos[m] * .5 + pos[par[m]] * .25 + pos[[main[i] for i in m]] * .25; pos = p2
    chains, todo = [], [(0, None)]
    while todo:
        i, f = todo.pop(); line = [f] if f is not None else []; first = i
        while i >= 0: line.append(i); todo += [(k, i) for k in kids[i] if k != main[i]]; i = main[i]
        rr = rad[line].copy()
        if f is not None: rr[0] = min(rad[f] * .92, rad[first] * 1.35)
        chains.append((pos[line], rr))
    depth = np.zeros(n, int)
    for i in range(n - 1, 0, -1): depth[par[i]] = max(depth[par[i]], depth[i] + 1)
    ends = [(pos[i], unit(pos[i] - pos[par[i]])) for i in range(1, n) if depth[i] <= 2 and i > 5]
    return chains, ends
def flat_ends(chains, share=.4, gap=.22):
    out = []
    for p, q in chains:
        ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        for s in np.arange(ln[-1] * share, ln[-1] + gap * .5, gap): s = min(s, ln[-1]); j = min(max(np.searchsorted(ln, s), 1), len(p) - 1); out.append((np.array([np.interp(s, ln, p[:, k]) for k in range(3)]), unit(p[j] - p[j - 1])))
    return out

def roots(r, thick, spread=.9, lobes=5):
    ph, k = r.uniform(0, TAU), lobes; h = thick * 1.6; return lambda p, a: 1 + spread * math.exp(-max(p[1], 0) / h) * (.62 + .38 * np.cos(k * a + ph) + .2 * np.cos((k - 2) * a + ph * 2)) + .05 * np.sin(3 * a + p[1] * 2.2) + .03 * np.sin(7 * a - p[1] * 3)
LEVELS = {"near": (1.0, 1.0, 2, .006), "mid": (.30, 1.62, 1, .022)}
def flesh(r, chains, ends, bark_, pics, count, size, wide=1.0, thick=.15, flare=.9, bend=.18, lift=.45, follow=.75, moss=0.0, dim=(.40, .70), tile=.8, spread=.5, rootlets=True, squash=1.0):
    """Trunk, branches and cards of leaves for near and middle. `pics` is {picture: share}."""
    out = {}; order = r.permutation(len(ends)); count = min(count, len(ends) * 4); pick = [ends[order[i % len(order)]] for i in range(count)]; at = np.array([p[0] for p in pick]); way = np.array([p[1] for p in pick]); mid = at.mean(0)
    way = unit(way * follow + unit(at - mid) * .35 + r.normal(0, spread, at.shape) + UP * lift * .3); heart = at + way * size * .5; big = np.abs(heart - mid).max()
    away = np.zeros_like(at); above = np.zeros(count)
    for i in range(count): d = heart[i] - heart; l = np.linalg.norm(d, axis=1); away[i] = (unit(d) * np.exp(-(l / (size * .9)) ** 2)[:, None]).sum(0); up = -d[:, 1]; above[i] = ((up > .1) & (np.hypot(d[:, 0], d[:, 2]) < .45 * up + size * .3)).sum()
    above = above / max(np.percentile(above, 90), 1); light = dim[0] + dim[1] * np.exp(-above * 1.5) ; shade = unit(unit(away) * .6 + unit(heart - mid) * .65 + UP * .30); face = unit(UP * lift + shade * .7 + r.normal(0, .5, at.shape)); own = r.uniform(0, 1, count); names = list(pics); which = r.choice(len(names), count, p=np.array([pics[k] for k in names], float) / sum(pics.values())); sizes = size * r.uniform(.78, 1.18, count)
    for lod, (share, grow, rows, least) in LEVELS.items():
        m = Mesh(); flare_ = roots(r, thick, flare)
        for i, (p, q) in enumerate(chains):
            if q.max() < least and i: continue
            if lod == "mid" and len(p) > 4: k = sorted(set(list(range(0, len(p), 2 if i else 1)) + [len(p) - 1])); p, q = p[k], q[k]
            sides = int(np.clip(4 + q.max() * 62, 4, 15)) if lod == "near" else int(np.clip(3 + q.max() * 26, 3, 8)); y = p[:, 1]; m.tube(bark_, p, q, sides, np.clip(.62 + .38 * ease(-.05, .35, y), 0, 1) * (1 - .30 * ease(mid[1] - big * .8, mid[1], y)), moss * (1 - ease(.1, 1.3, y)) if moss else 0.0, flare_ if i == 0 else None, tile)
        if rootlets and lod == "near":
            for i in range(6): a = TAU * i / 6 + r.uniform(-.3, .3); w = np.array([math.cos(a), 0, math.sin(a)]); l = thick * r.uniform(2.4, 4.0); m.tube(bark_, [w * thick * .8 + UP * thick * .75, w * (thick + l * .3) + UP * thick * .22, w * (thick + l * .65) + UP * thick * .05 + np.cross(w, UP) * r.normal(0, .06), w * (thick + l) - UP * thick * .4], np.array([.50, .42, .30, .08]) * thick, 7, .75, moss, None, tile)
        for i in range(int(count * share)): m.card(names[which[i]], at[i], way[i], face[i], sizes[i] * grow * squash, sizes[i] * grow * wide, rows, light[i], bend, shade[i], .45, 1.0, own[i])
        out[lod] = m
    return out

# --- Trees
def round_tree(kind, form, tall, trunk, thick, crown, blobs, bark_, pics, count, size, step=.30, kill=.42, points=900, rise=.05, gnarl=.12, lean=.06, twist=0.0, **more):
    """`crown`: (half width, half height), `trunk`: height of the first fork."""
    r = seeded(kind, form); w, h = crown; mid = tall - h; path, p, d = [np.array([0, -.12, 0])], np.array([0, -.12, 0]), unit((r.normal(0, lean), 1, r.normal(0, lean))); n = 9
    for i in range(n): d = unit(d + np.array([r.normal(0, .05 + twist), .10, r.normal(0, .05 + twist)])); p = p + d * (trunk + .12) / n; path.append(p)
    top = path[-1]; bl = [(top[0] * .5, mid, top[2] * .5, w * .62, h * .70, w * .62)]
    for i in range(blobs): a = i * GOLD + r.uniform(0, .8); q = r.uniform(.50, .66); y = r.uniform(-.45, .62); s = r.uniform(.34, .48); bl.append((top[0] * .5 + math.cos(a) * w * q, mid + y * h, top[2] * .5 + math.sin(a) * w * q, w * s, h * s * 1.05, w * s))
    pos, par = colonize(r, path, bl, points, step, kill, rise, gnarl); chains, ends = thicken(pos, par, thick); return flesh(r, chains, ends, bark_, pics, count, size, thick=thick, **more)
def leader_tree(kind, form, tall, thick, bark_, pics, count, size, bare=.14, levels=22, whorl=5, width=lambda t: 1.9 * (1 - t) ** .9 + .2, rise=lambda t: -.1 + .6 * t, droop=.1, gap=.22, share=.25, lean=.02, wob=.012, twigs=2, **more):
    """One trunk to the top, with branches in rings round it."""
    r = seeded(kind, form); p, d, path = np.array([0, -.12, 0]), unit((r.normal(0, lean), 1, r.normal(0, lean))), []
    for i in range(17): path.append(p); d = unit(d + np.array([r.normal(0, wob), .12, r.normal(0, wob)])); p = p + d * (tall + .12) / 16
    path = np.array(path); t = np.linspace(0, 1, 17); trunk = (path, thick * (1 - t) ** .85 + .008); chains, ends = [trunk], []
    for i in range(levels):
        q = bare + (1 - bare) * ((i + r.uniform(.1, .9)) / levels) ** .95; at = np.array([np.interp(q, t, path[:, k]) for k in range(3)]); many = max(2, int(round(whorl * (1 - .35 * q) * r.uniform(.8, 1.2))))
        for k in range(many):
            a = TAU * k / many + i * 1.3 + r.uniform(-.35, .35); up = rise((q - bare) / (1 - bare)) + r.normal(0, .10); ln = max(.12, width((q - bare) / (1 - bare)) * r.uniform(.72, 1.12)); b = arc(at, (math.cos(a) * math.cos(up), math.sin(up), math.sin(a) * math.cos(up)), ln, 6, droop, r, .05); th = min(thick * (1 - q) * .55, .010 + ln * .016); c = (b, np.linspace(th, .004, 7)); chains.append(c); ends += flat_ends([c], share, gap)
            for g in range(int(twigs * min(1.0, ln))): j = r.integers(2, 5); bd = unit(b[j + 1] - b[j]); s = np.cross(bd, UP) * (1 if g % 2 else -1); c = (arc(b[j], bd + s * r.uniform(.7, 1.1), ln * .38, 4, droop, r, .05), np.linspace(th * .5, .003, 5)); chains.append(c); ends += flat_ends([c], .3, gap)
    ends += [(path[-1], UP)] * 3 + flat_ends([(path[-4:], trunk[1][-4:])], .1, gap); return flesh(r, chains, ends, bark_, pics, count, size, thick=thick, **more)
def fruit(out, r, col_pic, n, R, low, share=1.0):
    """Fruit that hangs from the lower side of the crown. Drawn with the picture of a fruit skin."""
    v = [q for k, q in out["near"].p.items() if k.startswith("leaf")][0]; at = np.concatenate(v[0]); y0, y1 = at[:, 1].min(), at[:, 1].max(); mid = at.mean(0); wide = np.percentile(np.hypot(at[:, 0] - mid[0], at[:, 2] - mid[2]), 88)
    high = (at[:, 1] - y0) / (y1 - y0); far = np.hypot((at[:, 0] - mid[0]) / wide, (at[:, 2] - mid[2]) / wide) ** 2 + (2 * high - 1) ** 2; spots = at[(high > low) & (high < .78) & (far > np.percentile(far, 55)) & (far < np.percentile(far, 90))]
    for i in range(n):
        p = spots[r.integers(len(spots))]; p = mid + (p - mid) * .97 - UP * R * .6
        for lod, (rows, cols) in (("near", (6, 9)), ("mid", (3, 5))):
            if lod == "mid" and i % 2: continue
            b, f = ball(rows, cols); g = R * (1.35 if lod == "mid" else 1); uv = np.stack([b[:, 0] * .4 + .5, b[:, 1] * .4 + .5], 1); c = np.zeros_like(b); c[:, 0] = .75 + .25 * b[:, 1]; out[lod].add(col_pic, p + b * g, b, uv, c, f)
    return out

def palm_tree(form):
    r = seeded("palm", form); tall = (5.7, 6.6, 4.6)[form]; t = np.linspace(0, 1, 33); way = r.uniform(0, TAU); bow = np.array([math.cos(way), 0, math.sin(way)]) * r.uniform(.25, .8); path = np.stack([bow * q ** 2 + UP * (tall * q - .1) for q in t]); out = {}; top = path[-1]
    for lod in ("near", "mid"):
        m = Mesh(); step = 1 if lod == "near" else 4; rad = .165 + .10 * np.exp(-t * 14) + .055 * ease(.86, .97, t) - .10 * ease(.975, 1, t); m.tube("bark_palm", path[::step], rad[::step], 14 if lod == "near" else 7, .62 + .38 * ease(0, .08, t[::step]) - .25 * ease(.9, 1, t[::step]), 0, lambda p, a: 1 + .035 * np.sin(a * 5 + p[1] * 9) + .03 * np.sin(p[1] * 41), .9)
        if lod == "near":  # Feet of cut leaves under the crown.
            for i in range(46): a = i * GOLD; q = .80 + .19 * i / 46; p = np.array([np.interp(q, t, path[:, k]) for k in range(3)]); w = np.array([math.cos(a), 0, math.sin(a)]); m.tube("bark_palm", [p + w * .16, p + w * .235 + UP * .10, p + w * .27 + UP * .22], [.052, .042, .022], 5, .8, 0, None, .6)
        n = 46 if lod == "near" else 26
        for i in range(n + (10 if lod == "near" else 5)):
            dead = i >= n; k = (i % n) / n; a = i * GOLD; e = 1.32 - 1.85 * k ** .9 if not dead else -1.0 - r.uniform(0, .3); w = np.array([math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)]); ln = r.uniform(2.35, 2.85) * (1 if not dead else .62) * (.62 if k < .12 and not dead else 1); rows = 9 if lod == "near" else 4; p, d, line = top + w * .12, unit(w), []; line = [p]
            for j in range(rows): d = unit(d - UP * (.55 if not dead else .25) * ln / rows * (.25 + 1.1 * j / rows)); p = p + d * ln / rows; line.append(p)
            frond(m, "leaf_deadpalm" if dead else "leaf_palm", np.array(line), a, (.95 if lod == "near" else 1.15) * (1 if not dead else .7), (.62 + .40 * (1 - k)) if not dead else .7, r)
        for i in range(6):  # Dates.
            a = i * 1.07 + .4; w = np.array([math.cos(a), 0, math.sin(a)]); e = top + w * .52 - UP * (.42 + .1 * (i % 2)); m.tube("fruit_date", [top, top + w * .34 + UP * .16, e + UP * .15], [.018, .016, .012], 4, .9)
            for j in range(34 if lod == "near" else 7): b, f = ball(3, 5); g = .024 if lod == "near" else .06; q = e + r.normal(0, 1, 3) * (.07, .13, .07) - UP * .08; c = np.zeros_like(b); c[:, 0] = r.uniform(.6, 1); m.add("fruit_date", q + b * (g, g * 1.5, g), b, b[:, :2] * .4 + .5, c, f)
        out[lod] = m
    return out
def frond(m, pic, line, a, wide, light, r, fold=.42):
    """A long leaf along a line, folded like an open book."""
    d = unit(np.gradient(line, axis=0)); s = np.array([-math.sin(a), 0, math.cos(a)]); s = unit(s + UP * r.normal(0, .25)); n = len(line); v, nn, uv, c = [], [], [], []
    for i in range(n):
        q = unit(s - d[i] * np.dot(s, d[i])); up = np.cross(q, d[i]); up = up if up[1] > 0 or abs(up[1]) < .2 else -up; t = i / (n - 1)
        for u in (-.5, 0, .5): v.append(line[i] + q * u * wide - up * abs(u) * fold * wide); nn.append(unit(up + q * u * .9 + UP * .35)); uv.append((u + .5, t)); c.append((light * (.72 + .28 * t), t, .5))
    f = []
    for i in range(n - 1):
        for h in (0, 1): k = i * 3 + h; f += [(k, k + 1, k + 3), (k + 1, k + 4, k + 3)]
    m.add(pic, v, nn, uv, c, f)
def fan_palm(form):
    r = seeded("fanpalm", form); tall = (6.6, 5.2)[form]; t = np.linspace(0, 1, 25); bow = np.array([r.normal(0, .25), 0, r.normal(0, .25)]); path = np.stack([bow * q ** 2 + UP * (tall * q - .1) for q in t]); top = path[-1]; out = {}
    for lod in ("near", "mid"):
        m = Mesh(); s = 1 if lod == "near" else 4; rad = .15 + .13 * np.exp(-t * 9) + .08 * ease(.80, .9, t) - .16 * ease(.97, 1, t); m.tube("bark_fibre", path[::s], rad[::s], 13 if lod == "near" else 7, .65 + .35 * ease(0, .08, t[::s]), 0, lambda p, a: 1 + .05 * np.sin(p[1] * 26) + .03 * np.sin(4 * a), .8)
        n = 42 if lod == "near" else 24
        for i in range(n + (26 if lod == "near" else 14)):
            dead = i >= n; k = (i % n) / n if not dead else (i - n) / 26; a = i * GOLD; e = 1.35 - 1.75 * k if not dead else -1.15 - .25 * k; w = np.array([math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)]); base = top - UP * (.05 if not dead else .10 + .9 * k); st = r.uniform(.55, .85) if not dead else .30; p = base + w * st - UP * .10 * st
            if lod == "near" and not dead: m.tube("fruit_green", [base, base + w * st * .5, p], [.016, .013, .010], 4, .8)
            m.card("leaf_fan" if not dead else "leaf_deadpalm", p - w * .30, unit(w - UP * .15), unit(UP * math.cos(e) - np.array([math.cos(a), 0, math.sin(a)]) * math.sin(e) + r.normal(0, .15, 3)), 1.05 if not dead else .95, 1.15 if not dead else .75, 3, (.70 + .32 * (1 - k)) if not dead else .72, .38 if not dead else .1, unit(w * .5 + UP * .8), .6, 1, .5, 2, .22)
        out[lod] = m
    return out

CITY = {
    "plane": (3, lambda f: round_tree("plane", f, 6.6, 2.35, .165, (2.45, 2.15), 8, "bark_plane", {"leaf_plane": 1}, 980, .80, bend=.22, wide=1.05)),
    "ficus": (3, lambda f: round_tree("ficus", f, 5.6, 2.10, .165, (2.15, 1.70), 7, "bark_smooth", {"leaf_ficus": 1}, 1250, .66, step=.26, kill=.36, dim=(.34, .76))),
    "jacaranda": (3, lambda f: round_tree("jacaranda", f, 6.4, 2.20, .145, (2.60, 1.75), 7, "bark_smooth", {"leaf_jacaranda": (.8, .35, .55)[f], "leaf_jacbloom": (.2, .65, .45)[f]}, 900, .82, gnarl=.16, bend=.25, lean=.10)),
    "poplar": (2, lambda f: leader_tree("poplar", f, 9.2, .165, "bark_birch" if f == 9 else "bark_smooth", {"leaf_poplar": 1}, 1050, .70, bare=.17, levels=26, whorl=4, width=lambda t: 1.55 * np.sin(math.pi * (.16 + .80 * t)) ** .8 * 1.0, rise=lambda t: .85 + .3 * t, droop=-.10, gap=.24, share=.3, lift=.3)),
    "cypress": (3, lambda f: leader_tree("cypress", f, (8.6, 7.4, 9.4)[f], .135, "bark_fibre", {"leaf_cypress": 1}, 1150, .72, bare=.05, levels=30, whorl=5, width=lambda t: .80 * np.sin(math.pi * (.20 + .78 * t)) ** .75 + .04, rise=lambda t: 1.12 + .2 * t, droop=-.25, gap=.22, share=.25, lift=.1, spread=.28, follow=1.0, bend=.03, dim=(.36, .74), wide=.9)),
    "olive": (3, lambda f: round_tree("olive", f, 4.9, 1.45, .185, (2.15, 1.65), 6, "bark_olive", {"leaf_olive": 1}, 1150, .64, step=.24, kill=.36, gnarl=.26, twist=.10, lean=.16, flare=1.3, spread=.6, dim=(.46, .62))),
    "orange": (3, lambda f: fruit(round_tree("orange", f, 4.6, 1.55, .115, (1.62, 1.50), 6, "bark_smooth", {"leaf_orange": 1}, 950, .60, step=.24, kill=.34, lean=.04, dim=(.34, .76)), seeded("oranges", f), "fruit_orange", 44, .052, .10)),
    "pome": (3, lambda f: fruit(round_tree("pome", f, 4.5, 1.25, .105, (1.80, 1.55), 6, "bark_olive", {"leaf_pome": 1}, 1050, .60, step=.24, kill=.34, gnarl=.20, twist=.06, dim=(.42, .66)), seeded("pomes", f), "fruit_red", 34, .062, .08)),
    "palm": (3, palm_tree), "fanpalm": (2, fan_palm),
}
# --- Bushes, flowers, grass
def bush(kind, form, pics, count, size, wide=.60, high=.92, bark_="bark_smooth", stems=9, core=.45, dim=(.36, .74), flat=.82, wild=.10, lift=.4, foot=.03):
    """Many stems from the ground, and a crown down to the feet. A dark heart keeps it from being looked through."""
    r = seeded(kind, form); chains, ends = [], []; bl = [(0, high * .52, 0, wide * .84, high * .46, wide * .84)] + [(math.cos(a) * wide * .5, high * r.uniform(.35, .70), math.sin(a) * wide * .5, wide * .44, high * .30, wide * .44) for a in r.uniform(0, TAU, 5)]
    for i in range(stems): a = i * GOLD; w = np.array([math.cos(a), 0, math.sin(a)]) * r.uniform(.2, 1); p = arc(w * .06 - UP * .03, w * .7 + UP, high * r.uniform(.6, .85), 6, -.2, r, .10); chains.append((p, np.linspace(.013, .004, 7) * (1 + high * .2)))
    for i in range(count):
        b = bl[0] if i % 3 else bl[1 + i % 5]; q = unit(r.normal(size=3)); q[1] = q[1] * 1.0; at = np.array(b[:3]) + q * np.array(b[3:]) * r.uniform(.72, 1.0 + wild) * .80; at[1] = max(at[1], foot * high); ends.append((at, unit(q + UP * .25)))
    out = flesh(r, chains, ends, bark_, pics, count, size, 1.0, .02, 0, .12, lift, flat, 0, dim, .5, .45, False)
    if core:
        for lod in ("near", "mid"): v, f = ball(7, 9) if lod == "near" else ball(4, 6); v = v * np.array([wide * core, high * .44 * core / .60, wide * core]) + UP * high * .48; c = np.zeros_like(v); c[:, 0] = .62; c[:, 2] = .5; out[lod].add("leaf_core", v, unit(v - UP * high * .4), np.full((len(v), 2), .5), c, f)
    return out
def hedge(form):
    """One piece of 1.2 m, clipped. The next one joins on along x."""
    r = seeded("hedge", form); out = {}
    for lod, n, s in (("near", 520, .27), ("mid", 170, .44)):
        m = Mesh(); v, f = ball(6, 8); v = np.sign(v) * np.abs(v) ** .45 * np.array([.60, .33, .17]) + UP * .38; c = np.zeros_like(v); c[:, 0] = .5; m.add("leaf_core", v, unit(v - UP * .4), np.full((len(v), 2), .5), c, f)
        for i in range(n):
            k = r.uniform(); x = r.uniform(-.60, .60); w = np.array([0, 1, 0]) if k < .30 else np.array([0, 0, 1 if k < .65 else -1]); at = np.array([x, .82, r.uniform(-.24, .24)]) if k < .30 else np.array([x, .10 + .72 * r.uniform() ** .8, w[2] * .26]); at = at - w * s * .42; m.card("leaf_box", at, unit(w + r.normal(0, .42, 3) + UP * .25), unit(UP * .5 + w * .5 + r.normal(0, .5, 3)), s * r.uniform(.85, 1.1), s, 1, .46 + .54 * min(1, at[1] / .75), .06, unit(w + UP * .35), .4, .5, r.uniform())
        out[lod] = m
    return out
def clump(kind, form, pic, many, high, wide, spread=.16, crossed=3, light=(.72, 1.0), bend=.10, bark_=None, tilt=.18):
    """A low plant of a few pictures that stand round one another."""
    r = seeded(kind, form); out = {}
    for lod, share in (("near", 1.0), ("mid", .5)):
        m = Mesh()
        for i in range(max(2, int(many * share))):
            a = i * math.pi / crossed + r.uniform(-.25, .25); w = np.array([math.cos(i * GOLD), 0, math.sin(i * GOLD)]) * spread * math.sqrt((i + .3) / many); f = np.array([math.cos(a), 0, math.sin(a)]); h = high * r.uniform(.82, 1.10); m.card(pic, w - UP * .015, UP + w / max(spread, .01) * tilt + r.normal(0, .05, 3), f, h, wide * h / high * (1 if lod == "near" else 1.15), 2 if lod == "near" else 1, r.uniform(*light), bend, unit(UP + w * .8), .5, 1.0, r.uniform(), 1, 0, foot=0)
        out[lod] = m
    return out
def rosette(kind, form, pic, n, long, wide, rise=(1.25, .15), rows=4, cols=2, fold=.35, bend=.10, stem=0.0, base=.02, light=(.62, 1.0)):
    """Leaves that all come from one place, like an agave or a plant in a pot."""
    r = seeded(kind, form); out = {}
    for lod in ("near", "mid"):
        m = Mesh(); k = n if lod == "near" else max(5, n * 2 // 3)
        for i in range(k):
            t = i / max(k - 1, 1); a = i * GOLD + r.uniform(-.2, .2); e = rise[0] + (rise[1] - rise[0]) * t + r.normal(0, .07); w = np.array([math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)]); o = np.array([math.cos(a), 0, math.sin(a)]); s = r.uniform(.85, 1.1) * (.70 + .30 * math.sin(math.pi * min(1, t + .25))); up = unit(UP * math.cos(e) - o * math.sin(e)); at = o * base
            if stem: st = stem * r.uniform(.75, 1.1) * s; q = arc(at, unit(w * .7 + UP * .7), st, 5, .35); m.tube("fruit_green", q, np.linspace(.008, .005, 6) * (long / .3) ** .5, 5 if lod == "near" else 3, .8); at = q[-1]; w = unit(w * .9 - UP * .35 + o * .3); up = unit(UP + o * .3)
            m.card(pic, at, w, up, long * s, wide * s, rows if lod == "near" else 2, light[1] - (light[1] - light[0]) * t, bend, unit(up + UP * .3), .5, .8 if stem else .25, r.uniform(), cols if lod == "near" else 1, fold)
        out[lod] = m
    return out
def grass(form):
    """Bent blades that end in a point. in the game uv.y is the height along the blade (glTF turns it over, so it is written the other way here), uv.x lies across it, red is its own tone."""
    out = {}
    for lod, n, bends, wide in (("near", (11, 9, 12)[form], 3, (.016, .021, .012)[form]), ("mid", 5, 1, .036)):
        r = seeded("grass", form); m = Mesh(); v, uv, c, f = [], [], [], []
        for i in range(n):
            a = TAU * i / n + r.uniform(0, .8); root = np.array([math.cos(a), 0, math.sin(a)]) * r.uniform(.01, .19); b = a + r.normal(0, .55); w = np.array([math.cos(b), 0, math.sin(b)]); s = np.array([-w[2], 0, w[0]]) * wide * r.uniform(.7, 1.15); tall = r.uniform(*((.14, .30), (.11, .24), (.20, .40))[form]); lean = r.uniform(.04, .19); own = r.uniform(); k = len(v)
            for j in range(bends + 1):
                t = j / (bends + 1); p = root + w * lean * t * t + UP * tall * (t - .18 * t * t)
                for e in (-1, 1): v.append(p + s * e * .5 * (1 - .55 * t ** 2) ); uv.append((.5 + e * .5, 1 - t)); c.append((own, 0, 0))
            v.append(root + w * lean + UP * tall * .82); uv.append((.5, 0)); c.append((own, 0, 0))
            for j in range(bends): q = k + j * 2; f += [(q, q + 1, q + 2), (q + 1, q + 3, q + 2)]
            f.append((k + bends * 2, k + bends * 2 + 1, k + bends * 2 + 2))
        m.add("grass", v, np.broadcast_to(UP, (len(v), 3)), np.array(uv), np.array(c), f); out[lod] = m
    return out
def litter(form):
    r = seeded("litter", form); out = {}
    for lod, n in (("near", 7), ("mid", 3)):
        m = Mesh()
        for i in range(n):
            a = i * GOLD; p = np.array([math.cos(a), 0, math.sin(a)]) * .42 * math.sqrt(i / max(n - 1, 1)) + UP * (.012 + .004 * i); b = r.uniform(0, TAU); w = np.array([math.cos(b), r.uniform(.0, .03), math.sin(b)]); m.card("leaf_fallen" + ("" if form else "2"), p - w * .38, w, UP, .76, .76, 2, r.uniform(.8, 1.0), 0, UP, .1, .10, r.uniform(), 2, -.03)
        out[lod] = m
    return out
def branch_down(form):
    r = seeded("branch", form); chains = []
    p = arc((-.7, .035, 0), (1, .02, .1), 1.5, 9, .0, r, .13); p[:, 1] = np.clip(p[:, 1], .02, .10) + .01; chains.append((p, np.linspace(.030, .008, 10)))
    for i in range(6): j = 2 + i; q = arc(p[j], (r.uniform(.4, .9), r.uniform(-.05, .35), 1 if i % 2 else -1), r.uniform(.25, .55), 5, .3, r, .14); q[:, 1] = np.maximum(q[:, 1], .012); chains.append((q, np.linspace(.012, .004, 6)))
    out = {}
    for lod in ("near", "mid"):
        m = Mesh(); [m.tube("bark_dead", a, b * (1 if lod == "near" else 1.3), 6 if lod == "near" else 3, .85, .25, None, .4) for a, b in (chains if lod == "near" else chains[:4])]; e = [c[0][-1] for c in chains]
        for i in range(9 if lod == "near" else 4): b = r.uniform(0, TAU); q = e[i % len(e)]; m.card("leaf_dry", np.array([q[0], max(.02, q[1]), q[2]]), (math.cos(b), .15, math.sin(b)), UP + r.normal(0, .4, 3), .30, .30, 1, .9, .1, UP, .3, .3, .5)
        out[lod] = m
    return out
def crop(kind, form, pic, many, high, wide, row=1.0, light=(.78, 1.0)):
    """A piece of a row, `row` metres along x, thick enough to brush through."""
    r = seeded(kind, form); out = {}
    for lod, share in (("near", 1.0), ("mid", .5)):
        m = Mesh(); k = int(many * share)
        for i in range(k): x = -row / 2 + row * (i + .5) / k + r.normal(0, .03); a = r.uniform(-.7, .7) + (math.pi / 2 if i % 4 == 3 else 0); m.card(pic, (x, -.02, r.normal(0, .10)), UP + r.normal(0, .06, 3), (math.sin(a), 0, math.cos(a)), high * r.uniform(.85, 1.08), wide * (1 if lod == "near" else 1.25), 2 if lod == "near" else 1, r.uniform(*light), .04, UP + np.array([0, 0, .3 * (1 if i % 2 else -1)]), .5, 1, r.uniform())
        out[lod] = m
    return out
LOW = {
    "bush": (3, lambda f: bush("bush", f, {"leaf_shrub": 1}, 300, .36)), "box": (2, lambda f: bush("box", f, {"leaf_box": 1}, 300, .27, .56, .95, wild=.0)),
    "oleander": (3, lambda f: bush("oleander", f, {"leaf_oleander": 1}, 270, .46, .60, .96, lift=.1)), "bougain": (2, lambda f: bush("bougain", f, {"leaf_bougain": 1}, 270, .40, .64, .90, wild=.22, dim=(.45, .65))), "rose": (2, lambda f: bush("rose", f, {"leaf_rose": 1}, 160, .38, .46, .88, core=.40, stems=6)),
    "hedge": (2, hedge), "grass": (3, grass), "daisy": (2, lambda f: clump("daisy", f, "leaf_daisy", 4, .30, .32, .10)), "dandelion": (2, lambda f: clump("dandelion", f, "leaf_dandelion", 3, .24, .30, .03)),
    "marigold": (2, lambda f: clump("marigold", f, "leaf_marigold", 8, .36, .36)), "petunia": (2, lambda f: clump("petunia", f, "leaf_petunia", 8, .34, .38)), "lavender": (2, lambda f: clump("lavender", f, "leaf_lavender", 9, .62, .60, .20)), "tulip": (2, lambda f: clump("tulip", f, "leaf_tulip", 6, .46, .46, .15)),
    "weed": (3, lambda f: clump("weed", f, ("leaf_weed", "leaf_blades", "leaf_dandelion")[f], (5, 6, 4)[f], (.46, .38, .26)[f], (.44, .42, .34)[f], .10)), "tallgrass": (2, lambda f: clump("tallgrass", f, "leaf_blades", 9, (.75, .55)[f], .75, .14)), "reed": (3, lambda f: clump("reed", f, "leaf_reed", 8, (1.9, 2.3, 1.6)[f], 1.15, .38, tilt=.05, bend=.03)),
    "litter": (2, litter), "branch": (2, branch_down), "wheat": (2, lambda f: crop("wheat", f, "leaf_wheat", 13, .84, .62)), "maize": (2, lambda f: crop("maize", f, "leaf_maize", 5, 1.75, 1.15)), "sunflower": (2, lambda f: crop("sunflower", f, "leaf_sunflower", 5, 1.45, 1.05)), "cabbage": (2, lambda f: rosette("cabbage", f, "leaf_banana", 1, .1, .1) if f > 1 else clump("cabbage", f, "leaf_cabbage", 5, .62, .56, .02, 5, tilt=0)),
    "monstera": (2, lambda f: rosette("monstera", f, "leaf_monstera", 13, .34, .34, (1.2, .1), 4, 2, .10, .30, .42)), "snakeplant": (2, lambda f: clump("snakeplant", f, "leaf_snake", 5, .92, .62, .12, 3, tilt=.10, bend=.0)), "banana": (2, lambda f: rosette("banana", f, "leaf_banana", 9, .62, .24, (1.35, .55), 6, 2, .22, .45, .30)), "fernpot": (2, lambda f: rosette("fernpot", f, "leaf_fern", 15, .66, .56, (1.0, .05), 4, 2, .05, .35)),
    "figpot": (2, lambda f: round_tree("figpot", f, .98, .30, .022, (.36, .33), 4, "bark_smooth", {"leaf_ficus": 1}, 150, .24, step=.06, kill=.09, points=220, rootlets=False, flare=.2)),
}
# --- Forest and desert
def dead_tree(form):
    r = seeded("dead", form); path = arc((0, -.1, 0), (r.normal(0, .06), 1, r.normal(0, .06)), (5.2, 3.6)[form], 12, 0, r, .05); chains = [(path, np.linspace(.20, .075, 13))]
    for i in range((13, 8)[form]): j = r.integers(4, 12); a = i * GOLD; b = arc(path[j], (math.cos(a), r.uniform(-.1, .6), math.sin(a)), r.uniform(.5, 1.5) * (1.2 - j / 14), 6, .1, r, .16); chains.append((b, np.linspace(.045, .008, 7))); chains.append((arc(b[3], unit(b[4] - b[3]) + r.normal(0, .7, 3), .4, 4, 0, r, .15), np.linspace(.018, .004, 5)))
    out = {}
    for lod in ("near", "mid"):
        m = Mesh(); fl = roots(r, .2, 1.1)
        for i, (p, q) in enumerate(chains): m.tube("bark_dead", p, q, (13 if i == 0 else 6) if lod == "near" else (7 if i == 0 else 3), .7 + .3 * ease(0, .4, p[:, 1]), .8 * (1 - ease(.2, 1.6, p[:, 1])), fl if i == 0 else None, .8)
        m.tube("bark_dead", [path[-1], path[-1] + UP * .16, path[-1] + UP * .30 + r.normal(0, .02, 3)], [.075, .05, .006], 7, .9, 0, None, .8); out[lod] = m
    return out
def log(form):
    r = seeded("log", form); L = (3.2, 2.2, .55)[form]; R = (.24, .19, .27)[form]; out = {}
    for lod, s in (("near", 15), ("mid", 8)):
        m = Mesh(); q = seeded("log2", form)
        if form < 2: p = np.stack([np.array([-L / 2 + L * t, R * .82 + .02 * math.sin(t * 5), .10 * math.sin(t * 3)]) for t in np.linspace(0, 1, 9)]); rad = np.linspace(R, R * .74, 9)
        else: p = np.array([(0, y, 0) for y in np.linspace(-.1, L, 7)]); rad = np.linspace(R * 1.25, R, 7)
        bump = (lambda P, a: 1 + .07 * np.sin(2 * a + P[0] * 2) + .04 * np.sin(5 * a + P[0] * 5)) if form < 2 else roots(q, R, .8); m.tube("bark_oak", p, rad, s, .85, 1.0, bump, .8)
        for e, i in ((-1, 0), (1, -1)):
            if form == 2 and e < 0: continue
            d = np.array([e, 0, 0.0]) if form < 2 else UP; a = np.linspace(0, TAU, s + 1); x = side_of(d); o = np.cross(d, x); v = np.concatenate([[p[i] + d * .01], p[i] + (x[None] * np.cos(a)[:, None] + o[None] * np.sin(a)[:, None]) * rad[i] * 1.03]); f = np.array([(0, k + 1, k + 2) for k in range(s)]); g = np.zeros_like(v); g[:, 0] = 1; g[0, 0] = .8; m.add("bark_cut", v, np.broadcast_to(d, v.shape), np.concatenate([[(.5, .5)], np.stack([.5 + .48 * np.cos(a), .5 + .48 * np.sin(a)], 1)]), g, f[:, ::-1] if np.dot(np.cross(v[2] - v[0], v[1] - v[0]), d) > 0 else f)
        if form < 2: m.tube("bark_oak", [p[5], p[5] + np.array([.12, .28, .16]), p[5] + np.array([.2, .46, .25])], [.07, .05, .035], 7, .9, .5, None, .6)
        out[lod] = m
    return out
def rock(form):
    r = seeded("rock", form); planes = [(unit(r.normal(size=3) * (1, .8, 1)), r.uniform(.62, .90)) for _ in range(17)]; ph = r.uniform(0, TAU, (6, 4)); size = np.array([(.95, .62, .75), (.62, .85, .58), (1.35, .48, 1.0), (.42, .30, .36)][form]); out = {}
    for lod, a, b in (("near", 22, 32), ("mid", 9, 13)):
        v, f = ball(a, b)
        for n, d in planes: q = v @ n; v = v - np.maximum(0, q - d)[:, None] * n * .92
        v = v * (1 + .035 * sum(np.sin(v @ (p[:3] * 2.2 - 6) + p[3]) for p in ph) / 2.2)[:, None]; v = v * size + UP * size[1] * .55; m = Mesh(); m.lump("bark_rock", v, f, .55 + .45 * ease(-.05, size[1] * .7, v[:, 1]), .95, 1.1); q = m.p["bark_rock"]; n = q[1][0].reshape(a + 1, b + 1, 3); n[:, 0] = n[:, -1] = unit(n[:, 0] + n[:, -1]); out[lod] = m
    return out
def acacia(f):
    r = seeded("acacia", f); w, tall = (2.9, 2.3, 3.3)[f], (4.9, 3.9, 5.6)[f]; path = arc((0, -.1, 0), (r.normal(0, .10), 1, r.normal(0, .10)), tall * .24, 6, -.1, r, .06); bl = [(math.cos(i * GOLD) * w * .60 * math.sqrt(i / 8), tall - .42 - .20 * (i % 3) * .5, math.sin(i * GOLD) * w * .60 * math.sqrt(i / 8), w * .42, .26, w * .42) for i in range(9)]
    stems = []
    for i in range(4 + f % 2): a = i * TAU / (4 + f % 2) + r.uniform(-.4, .4); q = arc(path[-1], (math.cos(a) * .75, 1, math.sin(a) * .75), tall * .62, 9, .35, r, .06); stems.append(q[1:])
    pos, par = colonize(r, path, bl, 900, .28, .40, -.02, .12, stems=stems); chains, ends = thicken(pos, par, .15); return flesh(r, chains, ends, "bark_fibre", {"leaf_acacia": 1}, 820, .70, 1.05, .15, .8, .10, 1.1, .7, 0, (.45, .62), .7, .4)
def euphorbia(form):
    """A candlestick: ribbed columns that bend up from one trunk."""
    r = seeded("euphorbia", form); arms = [arc((0, -.05, 0), UP, (2.6, 1.7)[form], 10, 0, r, .02)]
    for i in range((9, 6)[form]): a = i * GOLD; y = .45 + .10 * i; arms.append(arc((0, y, 0), (math.cos(a), .25, math.sin(a)), (2.0, 1.2)[form] * r.uniform(.7, 1) - y * .25, 10, -4.0, r, .02))
    out = {}
    for lod, s in (("near", 21), ("mid", 7)):
        m = Mesh()
        for i, p in enumerate(arms): t = np.linspace(0, 1, len(p)); m.tube("bark_succulent", p, .105 * (1 if i == 0 else .82) * np.clip((1 - t) * 6, .1, 1) ** .5 * (.62 + .38 * ease(0, .2, t) if i else 1), s, .75 + .25 * ease(0, .6, p[:, 1]), 0, (lambda P, a: 1 + .16 * np.cos(7 * a)) if lod == "near" else None, .5)
        out[lod] = m
    return out
def pear(form):
    """Prickly pear: flat pads on one another."""
    r = seeded("pear", form); pads = [(np.array([0, -.03, 0]), unit((r.normal(0, .1), 1, 0)), unit((r.normal(), 0, r.normal())), .34)]; i = 0
    while len(pads) < (24, 15)[form]:
        at, d, n, s = pads[i]; i += 1
        for k in range(2 + (i < 3)): e = (k - .5) * 1.3 + r.normal(0, .2); q = turn(d, n, e); pads.append((at + d * s * .55 + q * s * .42, unit(q + UP * .3 + r.normal(0, .15, 3)), unit(n + r.normal(0, .5, 3)), s * r.uniform(.82, 1.0)))
    out = {}
    for lod, a, b in (("near", 7, 13), ("mid", 4, 7)):
        m = Mesh()
        for at, d, n, s in pads: v, f = ball(a, b); n = unit(n - d * np.dot(n, d)); x = np.cross(d, n); w = v[:, :1] * .36 * s * (1 + .18 * v[:, 1:2]) * x + (v[:, 1:2] * .5 + .5) * s * d + v[:, 2:] * .055 * s * n * 1.6; m.add("bark_succulent", at + w, unit(v[:, :1] * x * .5 + v[:, 1:2] * d * .4 + v[:, 2:] * n * 1.6), np.stack([v[:, 0], v[:, 1]], 1) * s * 1.2, (.72 + .28 * min(1, at[1]), 0, 0), f)
        if lod == "near": [m.add("fruit_red", at + d * s * .98 + turn(d, n, g) * .02 + ball(4, 6)[0] * (.022, .032, .022), ball(4, 6)[0], np.full((35, 2), .5), (.9, 0, 0), ball(4, 6)[1]) for at, d, n, s in pads[-9:] for g in (-.5, .5)]
        out[lod] = m
    return out
def bare_shrub(form):
    r = seeded("dryshrub", form); chains = []
    for i in range(14): a = i * GOLD; w = np.array([math.cos(a), 0, math.sin(a)]); q = arc(w * .04, w * r.uniform(.4, 1.1) + UP, r.uniform(.45, .85) * (1, .7, 1.2)[form], 7, 0, r, .13); chains.append((q, np.linspace(.013, .003, 8))); [chains.append((arc(q[j], unit(q[j + 1] - q[j]) + r.normal(0, .55, 3), r.uniform(.18, .34), 4, 0, r, .12), np.linspace(.006, .002, 5))) for j in (2, 3, 4, 5)]
    return flesh(r, chains, flat_ends(chains, .35, .10), "bark_dead", {"leaf_dry": 1}, 150, .32, 1.0, .01, 0, .05, .3, .8, 0, (.6, .5), .4, .5, False)
FOREST = {
    "pine": (3, lambda f: leader_tree("pine", f, (9.0, 7.6, 8.4)[f], .19, "bark_pine", {"leaf_pine": 1}, 1000, .72, bare=(.42, .30, .5)[f], levels=15, whorl=5, width=lambda t: 2.0 * (1 - t) ** .55 * (.65 + .35 * min(1, t * 4)) + .15, rise=lambda t: .12 + .7 * t, droop=-.35, gap=.24, share=.42, lean=.05, wob=.05, twigs=3, lift=.7, bend=.04, spread=.35)),
    "fir": (3, lambda f: leader_tree("fir", f, (8.3, 7.2, 9.0)[f], .165, "bark_pine" if f == 1 else "bark_fibre", {"leaf_fir": 1}, 1150, .74, bare=.09, levels=27, whorl=7, width=lambda t: 1.95 * (1 - t) ** .88 + .12, rise=lambda t: -.22 + .75 * t, droop=.05, gap=.25, share=.18, twigs=3, lift=1.5, bend=.12, spread=.16, lean=.02)),
    "oak": (3, lambda f: round_tree("oak", f, 7.4, 1.95, .215, (3.15, 2.55), 10, "bark_oak", {"leaf_oak": 1}, 1150, .88, step=.32, kill=.46, points=1000, gnarl=.22, twist=.05, flare=1.3, moss=.8)),
    "birch": (3, lambda f: leader_tree("birch", f, (8.2, 7.2, 9.0)[f], .105, "bark_birch", {"leaf_birch": 1}, 900, .62, bare=.26, levels=24, whorl=3, width=lambda t: 1.75 * np.sin(math.pi * (.22 + .74 * t)) ** .9, rise=lambda t: .75 + .2 * t, droop=.95, gap=.24, share=.30, lean=.05, wob=.05, twigs=3, lift=0, bend=.35, spread=.35, dim=(.48, .58))),
    "fern": (2, lambda f: rosette("fern", f, "leaf_fern", 15, (.85, .62)[f], (.62, .46)[f], (1.15, .25), 4, 2, .05, .30)), "hazel": (2, lambda f: bush("hazel", f, {"leaf_birch": 1}, 170, .62, .80, 1.7, core=0, stems=13, dim=(.42, .64))), "bramble": (2, lambda f: bush("bramble", f, {"leaf_bramble": 1}, 130, .42, .75, .62, core=0, stems=11, wild=.25)),
    "deadtree": (2, dead_tree), "log": (3, log), "rock": (4, rock),
}
DESERT = {
    "acacia": (3, acacia), "tamarisk": (2, lambda f: round_tree("tamarisk", f, 3.9, .75, .115, (2.0, 1.55), 7, "bark_fibre", {"leaf_tamarisk": 1}, 1000, .78, step=.24, kill=.36, gnarl=.22, twist=.12, lean=.2, bend=.45, dim=(.5, .55))),
    "dryshrub": (3, bare_shrub), "euphorbia": (2, euphorbia), "pear": (2, pear), "agave": (2, lambda f: rosette("agave", f, "leaf_agave", (30, 22)[f], (.72, .46)[f], (.23, .15)[f], (1.45, .12), 5, 2, .30, -.12, 0, .03)), "drygrass": (3, lambda f: clump("drygrass", f, "leaf_drygrass", 9, (.55, .75, .40)[f], (.62, .80, .50)[f], .10)),
}
GROUPS = {"city": CITY, "low": LOW, "forest": FOREST, "desert": DESERT}
ALL = {k: v for g in GROUPS.values() for k, v in g.items()}
FAR = set(CITY) | {"bush", "box", "oleander", "bougain", "pine", "fir", "oak", "birch", "hazel", "deadtree", "rock", "acacia", "tamarisk", "euphorbia"}

# --- Out of Blender
def solid_of(m, name, own_axes=False):
    """A mesh of Blender. `own_axes`: as in the game, for the pictures from afar."""
    v, n, uv, c, f, k, off = [], [], [], [], [], [], 0; mats = []
    for i, (pic, q) in enumerate(m.p.items()):
        mats.append(pic); [a.append(np.concatenate(b)) for a, b in ((v, q[0]), (n, q[1]), (uv, q[2]), (c, q[3]))]; t = np.concatenate(q[4]); f.append(t + off); k += [i] * len(t); off += q[5]
    v, n, uv, c, f = map(np.concatenate, (v, n, uv, c, f)); n = unit(n)
    if not own_axes: v, n = v[:, (0, 2, 1)] * (1, -1, 1), n[:, (0, 2, 1)] * (1, -1, 1)
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f.tolist())
    for p in mats: me.materials.append(bpy.data.materials.get(p) or bpy.data.materials.new(p))
    me.polygons.foreach_set("material_index", k); me.polygons.foreach_set("use_smooth", [True] * len(f)); l = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", l); me.uv_layers.new(name="uv").data.foreach_set("uv", uv[l].ravel())
    a = me.color_attributes.new("light", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.concatenate([np.clip(c, 0, 1), np.ones((len(c), 1))], 1).ravel()); me.color_attributes.active_color = a; me.normals_split_custom_set_from_vertices(n.tolist())
    if own_axes: b = me.color_attributes.new("way", "FLOAT_COLOR", "POINT"); b.data.foreach_set("color", np.concatenate([n, np.ones((len(n), 1))], 1).ravel())
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); return ob
CELL, HEIGHTS = 128, (5, 35, 65)
FLAT = {"fruit_orange": "e08a1e", "fruit_red": "b5342a", "fruit_date": "a8682a", "fruit_green": "6d8a45", "leaf_core": "3f5c30", "bark_succulent": "6f8f62"}
def far_mats(m, way):
    out = []
    for pic in m.p:
        def paint(node, wire, pic=pic):
            a = None
            if pic in FLAT: c = node("ShaderNodeRGB"); c.outputs[0].default_value = (*rgb(FLAT[pic]), 1); c = c.outputs[0]
            else:
                q = node("ShaderNodeTexImage", image=bpy.data.images.load(OUT + pic + ".webp", check_existing=True)); wire(node("ShaderNodeUVMap", uv_map="uv").outputs[0], q.inputs[0]); c = q.outputs[0]
                if pic.startswith("leaf"): g = node("ShaderNodeMath", operation="GREATER_THAN"); g.inputs[1].default_value = .42; wire(q.outputs[1], g.inputs[0]); a = g.outputs[0]
            if way: t = node("ShaderNodeVectorTransform", vector_type="NORMAL", convert_from="OBJECT", convert_to="WORLD"); wire(node("ShaderNodeAttribute", attribute_name="way").outputs[1], t.inputs[0]); return as_color(node, wire, t.outputs[0]), a
            s = node("ShaderNodeSeparateColor"); wire(node("ShaderNodeAttribute", attribute_name="light").outputs[0], s.inputs[0]); k = node("ShaderNodeVectorMath", operation="SCALE"); wire(s.outputs[0], k.inputs[3])
            if pic.startswith("bark"): x = node("ShaderNodeMix", data_type="RGBA"); wire(s.outputs[1], x.inputs["Factor"]); y = [i for i in x.inputs if i.type == "RGBA"]; wire(c, y[0]); y[1].default_value = (*rgb("66753a"), 1); c = [o for o in x.outputs if o.type == "RGBA"][0]
            wire(c, k.inputs[0]); return k.outputs[0], a
        out.append(shader(paint))
    return out
def from_afar(kind, forms):
    """The whole plant from 8 sides and 3 heights, one below the other for each form. Returns the middle and half size of each."""
    from mathutils import Matrix, Vector
    rows_, ways_, out = [], [], []
    for m in forms:
        sweep(); v = m.points(); cy = (v[:, 1].max() + v[:, 1].min()) / 2; R = np.linalg.norm(v - UP * cy, axis=1).max() * 1.02; out.append((cy, R)); ob = solid_of(m, "far", True); obs = []
        for j, e in enumerate(HEIGHTS):
            for i in range(8): o = ob.copy(); o.matrix_world = Matrix.Translation(((i + .5) * 2 * R, (2.5 - j) * 2 * R, 0)) @ Matrix.Rotation(math.radians(e), 4, "X") @ Matrix.Rotation(-i * math.pi / 4, 4, "Y") @ Matrix.Translation((0, -cy, 0)); bpy.context.collection.objects.link(o); obs.append(o)
        bpy.data.objects.remove(ob); a, n = studio((CELL * 8, CELL * 3), (8 * R, 3 * R, 16 * R), obs[:1], [("fc", far_mats(m, False), "Standard"), ("fn", far_mats(m, True), "Raw")]); rows_.append(a); ways_.append(n)
    a = np.concatenate(rows_); n = filled(np.concatenate(ways_)); a = filled(a); a[..., 3] = np.clip((a[..., 3] - .12) * 1.5, 0, 1); save_pic(OUT + kind + "_far.webp", a); save_pic(OUT + kind + "_far_n.webp", n[..., :3]); return out
def model(kind):
    count, build = ALL[kind]; made = [build(f) for f in range(count)]; far = from_afar(kind, [m["near"] for m in made]) if kind in FAR else None; sweep(); said = []
    for i, m in enumerate(made):
        if far:  # A square that stands where the picture was taken, red at its upper corners. The shader turns it to the eye.
            cy, R = far[i]; q = Mesh(); q.add("far", [(-R, cy - R, 0), (R, cy - R, 0), (R, cy + R, 0), (-R, cy + R, 0)], [(0, 0, 1)] * 4, [(0, 1 - (3 * i + 1) / (3 * count)), (.125, 1 - (3 * i + 1) / (3 * count)), (.125, 1 - 3 * i / (3 * count)), (0, 1 - 3 * i / (3 * count))], [(0, 0, 0), (0, 0, 0), (1, 0, 0), (1, 0, 0)], [(0, 1, 2), (0, 2, 3)]); m["far"] = q
        for lod, q in m.items(): solid_of(q, "abcd"[i] + "_" + lod)
        said.append("/".join(str(q.count()) for q in m.values()) + " %.1fm" % m["near"].points()[:, 1].max())
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=OUT + kind + ".glb", export_format="GLB", export_yup=True, export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_texcoords=True, export_normals=True, export_image_format="NONE", export_animations=False)
    print("plant", kind, said, flush=True)

def main(names):
    os.makedirs(OUT, exist_ok=True); todo = []
    for n in names or ["pictures", *GROUPS]: todo += ["bark_" + b for b in BARKS] + ["leaf_" + p for p in PICTURES] if n == "pictures" else list(GROUPS[n]) if n in GROUPS else [n]
    for n in todo:
        if n.startswith("bark_"): bark(n[5:])
        elif n.startswith("leaf_"): shoot(n[5:], PICTURES[n[5:]](), 1024 if n[5:] in BIG else 512)
        else: model(n)
if __name__ == "__main__" and "--" in sys.argv: main(sys.argv[sys.argv.index("--") + 1:])
