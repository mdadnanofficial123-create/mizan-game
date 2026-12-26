"""Builds the people of Mizan: one skeleton and many clothing layers for each age, men and women.

Run without a window:  blender -b --factory-startup --python blender_src/people.py -- adult_m [more bodies]
Shapes are signed distance fields turned into meshes, so everything is smooth and can be rebuilt.
Blender space: X is the person's left, -Y is forward, Z is up. 1 unit is 1 metre.
"""
import bpy, sys, os, time, math
import numpy as np
import openvdb as vdb
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'godot_project', 'assets', 'ready', 'people')
A = lambda *v: np.array(v, float)

# H height, hh head height, sh shoulder joint, hip hip joint, limb thickness, belly, leg share of the height
BODIES = {
    'child_m': dict(H=1.30, hh=.205, sh=.118, hip=.062, limb=.80, chest=.108, waist=.098, belly=.0, leg=.485, neck=.036),
    'child_f': dict(H=1.30, hh=.205, sh=.114, hip=.062, limb=.76, chest=.104, waist=.094, belly=.0, leg=.485, neck=.034),
    'young_adult_m': dict(H=1.74, hh=.240, sh=.172, hip=.084, limb=.95, chest=.152, waist=.128, belly=.0, leg=.515, neck=.050),
    'young_adult_f': dict(H=1.64, hh=.232, sh=.150, hip=.086, limb=.84, chest=.138, waist=.118, belly=.0, leg=.515, neck=.043),
    'adult_m': dict(H=1.78, hh=.245, sh=.186, hip=.088, limb=1.08, chest=.168, waist=.148, belly=.014, leg=.51, neck=.057),
    'adult_f': dict(H=1.65, hh=.234, sh=.154, hip=.092, limb=.92, chest=.146, waist=.132, belly=.006, leg=.51, neck=.045),
    'elder_m': dict(H=1.70, hh=.242, sh=.168, hip=.086, limb=.92, chest=.152, waist=.150, belly=.034, leg=.505, neck=.048),
    'elder_f': dict(H=1.58, hh=.232, sh=.146, hip=.092, limb=.90, chest=.146, waist=.146, belly=.022, leg=.505, neck=.045),
}
# Three faces for each body: nose width, nose length, jaw width, chin, cheeks, lips, face length
FACES = {'a': (1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0), 'b': (1.28, .92, 1.12, .9, 1.25, 1.3, .96), 'c': (.86, 1.16, .9, 1.15, .85, .85, 1.05)}

# --- Distance fields ----------------------------------------------------------
def seg(p, a, b):
    a, b = A(*a), A(*b); d = b - a
    t = np.clip(((p - a) @ d) / max(d @ d, 1e-9), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * d, axis=-1), t
def cap(p, a, b, ra, rb):
    d, t = seg(p, a, b); return d - (ra + (rb - ra) * t)
def ell(p, c, r, tilt=0.0):
    q = p - A(*c)
    if tilt:
        ca, sa = math.cos(tilt), math.sin(tilt)
        q = np.stack([q[..., 0], q[..., 1] * ca + q[..., 2] * sa, -q[..., 1] * sa + q[..., 2] * ca], -1)
    r = A(*r); k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def union(k, *d):
    r = d[0]
    for x in d[1:]: r = smin(r, x, k)
    return r
def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def loft(p, keys, folds=0, amp=0.0):
    """Stacked ellipses. keys: (z, half width, half depth, y offset), low to high."""
    k = np.array(keys, float); z = p[..., 2]
    a, b, y = (np.interp(z, k[:, 0], k[:, i]) for i in (1, 2, 3))
    q = p[..., 1] - y
    r = np.sqrt((p[..., 0] / a) ** 2 + (q / b) ** 2)
    if folds:
        th = np.arctan2(q / b, p[..., 0] / a); low = np.clip((k[-1, 0] - z) / (k[-1, 0] - k[0, 0]), 0, 1) ** 2
        r = r - amp * low * (np.cos(folds * th) + .5 * np.cos((folds * 2 - 3) * th + 1))
    d = (r - 1) * np.minimum(a, b) * .92
    return np.maximum(d, np.maximum(k[0, 0] - z, z - k[-1, 0]))

# --- Meshes --------------------------------------------------------------------
made = []
def material(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)
def add(name, mat, verts, faces, weigh, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], [tuple(map(int, f)) for f in faces]); me.update()
    me.materials.append(material(mat))
    if smooth: me.shade_smooth()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    made.append((o, weigh)); return o
def solid(name, mat, f, lo, hi, vox, tris, weigh):
    lo, hi = A(*lo), A(*hi); n = np.ceil((hi - lo) / vox).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * vox for i in range(3)]
    d = np.empty(n, np.float32)
    for i in range(0, n[0], 24):
        g = np.stack(np.meshgrid(ax[0][i:i + 24], ax[1], ax[2], indexing='ij'), -1); d[i:i + 24] = f(g)
    grid = vdb.FloatGrid(1.0); grid.copyFromArray(np.clip(d, -1, .999))
    pts, tri, quad = grid.convertToPolygons(0.0, 0.0)
    pts = np.asarray(pts, float) * vox + lo
    faces = list(quad) + list(tri)
    o = add(name, mat, pts, faces, weigh)
    bpy.context.view_layer.objects.active = o
    count = len(quad) * 2 + len(tri)
    if count > tris:
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris / count
        with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o]): bpy.ops.object.modifier_apply(modifier='d')
    o.data.shade_smooth(); return o

class Person:
    def __init__(s, name, p):
        s.name, s.p, s.f = name, p, name.endswith('_f'); s.child = name.startswith('child')
        H, L = p['H'], p['limb']; s.H, s.hh, s.L = H, p['hh'], L
        s.hipz = H * p['leg']; s.kneez = H * p['leg'] * .53; s.ank = H * .045
        s.zn = H - s.hh * 1.10; s.zs = s.zn - H * .032; s.head = A(0, -.012 * H / 1.78, H - s.hh * .5)
        s.r = lambda mm: mm * .001 * L * H / 1.78     # limb radius from millimetres on an average adult
        a = math.radians(67); s.arm = A(math.cos(a), 0, -math.sin(a)); s.palm = A(-math.sin(a), 0, -math.cos(a))
        s.sj = A(p['sh'], .004, s.zs); s.el = s.sj + s.arm * H * .170; s.wr = s.el + s.arm * H * .148 + A(0, -.008, 0)
        s.hl = H * .104
        s.bones = {}
        s.skeleton()

    # Hand frame: along the arm, thumb side (forward), palm normal.
    def hand(s, u, t, n): return s.wr + s.arm * u * s.hl + A(0, -1, 0) * t * s.hl + s.palm * n * s.hl
    FING = {'index': (.215, .47, .44), 'middle': (.072, .50, .49), 'ring': (-.07, .48, .45), 'small': (-.205, .43, .36)}
    def skeleton(s):
        H, c, hh = s.H, s.head, s.hh; B = {}
        up = lambda z: A(0, 0, z)
        B['root'] = (up(0), up(.1), None, None)
        B['hips'] = (up(s.hipz + .015 * H), up(s.hipz + .075 * H), 'root', None)
        B['spine'] = (up(s.hipz + .075 * H), up(s.hipz + .16 * H), 'hips', None)
        B['chest'] = (up(s.hipz + .16 * H), up(s.zn - .005 * H), 'spine', None)
        B['neck'] = (up(s.zn - .005 * H), up(c[2] - hh * .30), 'chest', None)
        B['head'] = (up(c[2] - hh * .30), up(H), 'neck', None)
        B['jaw'] = (c + A(0, -.02, -.10) * hh * 1, c + A(0, -.36, -.40) * hh, 'head', None)
        for k, m in (('.L', 1), ('.R', -1)):
            M = A(m, 1, 1); pal = tuple(s.palm * M)
            e = c + A(.150, -.318, .03) * hh
            B['eye' + k] = (e * M, (e + A(0, -.1, 0) * hh) * M, 'head', None)
            B['lid' + k] = (e * M, (e + A(0, -.1, .02) * hh) * M, 'head', None)
            b = c + A(.07, -.40, .16) * hh
            B['brow' + k] = (b * M, (b + A(.15, .05, 0) * hh) * M, 'head', None)
            B['shoulder' + k] = (A(.022, 0, s.zs + .004 * H) * M, s.sj * M, 'chest', None)
            B['upper_arm' + k] = (s.sj * M, s.el * M, 'shoulder' + k, None)
            B['forearm' + k] = (s.el * M, s.wr * M, 'upper_arm' + k, None)
            B['hand' + k] = (s.wr * M, s.hand(.47, .02, 0) * M, 'forearm' + k, pal)
            t = [s.hand(.10, .17, .04), s.hand(.33, .36, .10), s.hand(.56, .41, .12)]
            B['thumb1' + k] = (t[0] * M, t[1] * M, 'hand' + k, pal); B['thumb2' + k] = (t[1] * M, t[2] * M, 'thumb1' + k, pal)
            for bone, fi in (('index', 'index'), ('fingers', 'ring')):
                x, y, l = s.FING[fi]; x = x if bone == 'index' else -.065
                q = [s.hand(y, x, 0), s.hand(y + l * .47, x, .012), s.hand(y + l, x, .045)]
                B[bone + '1' + k] = (q[0] * M, q[1] * M, 'hand' + k, pal); B[bone + '2' + k] = (q[1] * M, q[2] * M, bone + '1' + k, pal)
            hj, kn, an = A(s.p['hip'], 0, s.hipz), A(s.p['hip'] * .98, -.006, s.kneez), A(s.p['hip'] * .96, .012, s.ank)
            ball = A(s.p['hip'] * 1.04, -.083 * H, .012 * H)
            B['thigh' + k] = (hj * M, kn * M, 'hips', None); B['shin' + k] = (kn * M, an * M, 'thigh' + k, None)
            B['foot' + k] = (an * M, ball * M, 'shin' + k, (0, 0, 1)); B['toes' + k] = (ball * M, (ball + A(0, -.038 * H, 0)) * M, 'foot' + k, (0, 0, 1))
        s.bones = B
    def rig(s):
        arm = bpy.data.armatures.new('rig'); o = bpy.data.objects.new('rig', arm); bpy.context.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT')
        for n, (a, b, up, z) in s.bones.items():
            e = arm.edit_bones.new(n); e.head, e.tail = Vector(a), Vector(b)
            e.align_roll(Vector(z) if z else Vector((0, -1, 0)))
            if up: e.parent = arm.edit_bones[up]
        bpy.ops.object.mode_set(mode='OBJECT'); return o

    # --- Weights: nearest bones, softly ---------------------------------------
    def near(s, names, power=5, bias={}):
        def w(v):
            W = np.stack([1 / (seg(v, *s.bones[n][:2])[0] * bias.get(n, 1) + .006) ** power for n in names], -1)
            return names, W
        return w
    def body_weights(s, legs=False):
        """Clothes on the trunk and arms. Arms take over smoothly past the shoulder."""
        names = ['hips', 'spine', 'chest', 'neck'] + [b + k for k in ('.L', '.R') for b in ('shoulder', 'upper_arm', 'forearm', 'hand')] + ['thigh.L', 'thigh.R', 'shin.L', 'shin.R']
        ix = {n: i for i, n in enumerate(names)}
        def w(v):
            W = np.zeros((len(v), len(names))); z = v[:, 2]; ax = np.abs(v[:, 0])
            side = np.where(v[:, 0] > 0, 0, 4)
            q = v * np.where(v[:, :1] > 0, A(1, 1, 1), A(-1, 1, 1))
            along = (q - s.sj) @ s.arm                                     # past the shoulder joint, along the arm
            off = np.linalg.norm(q - s.sj - np.clip(along, 0, 9)[:, None] * s.arm, axis=1)
            # The nearer of sleeve and trunk wins, so the side of the chest stays still when the arm moves.
            hipw = s.p['hip'] + .09 * s.H / 1.78
            trunk = np.interp(z, [0, s.hipz, s.hipz + .10 * s.H, s.zs - .11 * s.H, s.zs], [hipw + legs * 3.2, hipw + legs * .8, s.p['waist'] + legs * .4, s.p['chest'], s.p['chest'] * .93])
            closer = (ax - trunk - .012) - (off - s.r(50) - .012)
            arm = step(-.040 * s.H, .040 * s.H, along) * step(-.012 * s.H, .016 * s.H, closer)
            le = (s.el - s.sj) @ s.arm; lw = (s.wr - s.sj) @ s.arm; j = .024 * s.H
            fore = step(le - j, le + j, along)
            i = np.arange(len(v))
            W[i, 5 + side] += arm * (1 - fore); W[i, 6 + side] += arm * fore
            rest = 1 - arm
            sh = rest * step(.25, 1.0, ax / s.sj[0]) * step(s.zs - .10 * s.H, s.zs, z) * .75; W[i, 4 + side] += sh; rest = rest - sh
            b1, b2, b3 = s.hipz + .075 * s.H, s.hipz + .16 * s.H, s.zn + .012 * s.H; j = .035 * s.H
            u1, u2, u3 = step(b1 - j, b1 + j, z), step(b2 - j, b2 + j, z), step(b3 - .02 * s.H, b3 + .02 * s.H, z)
            W[:, ix['hips']] += rest * (1 - u1); W[:, ix['spine']] += rest * u1 * (1 - u2); W[:, ix['chest']] += rest * u2 * (1 - u3); W[:, ix['neck']] += rest * u3
            if legs:
                low = W[:, ix['hips']] * (1 - step(s.hipz - .07 * s.H, s.hipz + .035 * s.H, z))
                W[:, ix['hips']] -= low
                soft = .10 if legs > .02 else .035; shin = 1 - step(s.kneez - soft * s.H, s.kneez + soft * s.H, z)
                wide = legs * s.H; left = step(-wide, wide, v[:, 0])
                for k, part in (('.L', left), ('.R', 1 - left)):
                    W[:, ix['thigh' + k]] += low * part * (1 - shin); W[:, ix['shin' + k]] += low * part * shin
            return names, W
        return w
    def hand_weights(s, v):
        names = [b + k for k in ('.L', '.R') for b in ('forearm', 'hand', 'thumb1', 'thumb2', 'index1', 'index2', 'fingers1', 'fingers2')]
        W = np.zeros((len(v), 16)); q = v * np.where(v[:, :1] > 0, A(1, 1, 1), A(-1, 1, 1)); o = np.where(v[:, 0] > 0, 0, 8)
        u = ((q - s.wr) @ s.arm) / s.hl; i = np.arange(len(v))
        D = np.stack([seg(q, s.hand(y, x, 0), s.hand(y + l, x, .045))[0] for x, y, l in s.FING.values()]
                     + [np.minimum(seg(q, *s.bones['thumb1.L'][:2])[0], seg(q, *s.bones['thumb2.L'][:2])[0])], -1) / s.hl
        near = 1 / (D + .01) ** 6; near /= near.sum(1, keepdims=True)
        idx, thumb, rest = near[:, 0], near[:, 4], near[:, 1] + near[:, 2] + near[:, 3]
        root = step(.42, .53, u); mid = step(.66, .74, u)
        tr = step(.20, .34, thumb) * step(.08, .2, u); tm = step(.31, .39, u)
        arm = 1 - step(-.10, .10, u)
        W[i, o + 2] = tr * (1 - tm); W[i, o + 3] = tr * tm; f = (1 - tr) * root
        W[i, o + 4] = f * idx * (1 - mid); W[i, o + 5] = f * idx * mid; W[i, o + 6] = f * rest * (1 - mid); W[i, o + 7] = f * rest * mid
        W[i, o + 1] = np.clip(1 - W.sum(1), 0, 1) * (1 - arm); W[i, o] = arm * (1 - tr)
        return names, W

    # --- Head ------------------------------------------------------------------
    def skull(s, face):
        nw, nl, jw, ch, ck, li, fl = FACES[face]; c, hh = s.head, s.hh; f = s.f; k = s.child
        jw *= .90 if f else 1.0; jw *= .92 if k else 1.0; ch *= .82 if k else (.9 if f else 1.0); nw *= .86 if f or k else 1.0; nl *= .72 if k else (.9 if f else 1.0)
        def d(p):
            q = (p - c) / hh; q = np.stack([np.abs(q[..., 0]), q[..., 1], q[..., 2]], -1)
            skull = ell(q, (0, .055, .13), (.345, .405, .37)); fc = ell(q, (0, -.125, -.10), (.285, .27, .36 * fl))
            chin = ell(q, (0, -.275, -.385 * fl), (.115 * jw, .10 * ch, .095)); jaw = cap(q, (.215 * jw, .0, -.215), (.07, -.25, -.375 * fl), .085, .075)
            cheek = ell(q, (.185, -.235, -.075), (.105 * ck, .10 * ck, .10)); cheek = smin(cheek, ell(q, (.135, -.225, -.21), (.13, .12, .13)), .05) if f or k else cheek; brow = cap(q, (0, -.325, .115), (.20, -.275, .125), .05 if f or k else .062, .05)
            x = union(.09, skull, fc); x = union(.07, x, chin, jaw, cheek); x = smin(x, brow, .06)
            x = smin(x, ell(q, (0, -.335, -.225), (.12, .075, .085)), .06)
            x = smax(x, -ell(q, (.150, -.435, .028), (.098, .105, .068)), .05)
            nose = union(.03, cap(q, (0, -.365, .085), (0, -.385 - .075 * nl, -.085), .024, .042 * nw), ell(q, (.042 * nw, -.392, -.098), (.034 * nw, .042, .032)))
            x = smin(x, nose, .035)
            ear = np.maximum(ell(q, (.345, .035, -.005), (.034, .072, .108), .15), -ell(q, (.385, .022, .012), (.028, .040, .066), .15))
            x = smin(x, ear, .02)
            return x * hh
        return d
    def neckd(s, p):
        r = s.p['neck']; a = A(0, .012, s.zn - .045 * s.H); return cap(p, a, s.head + A(0, .02, -.16) * s.hh, r * 1.12, r * .98)
    def front(s, d, x, z):
        """How far forward the skin is at (x, z) of the head, in head units."""
        y = np.linspace(-.7, 0, 1400); q = np.stack([np.full_like(y, x), y, np.full_like(y, z)], -1) * s.hh + s.head
        return y[np.argmax(d(q) < 0)]
    def make_head(s):
        c, hh = s.head, s.hh; box = lambda a, b: (c + A(*a) * hh, c + A(*b) * hh)
        jawline = lambda v: None
        def weigh(v):
            q = (v - c) / hh; neck = 1 - step(-.62, -.34, q[:, 2] - .35 * np.clip(-q[:, 1], -.1, .3)); low = 1 - step(s.zn - .02 * s.H, s.zn + .012 * s.H, v[:, 2])
            jaw = (1 - step(-.275, -.215, q[:, 2])) * step(.02, .16, -q[:, 1]) * (1 - neck)
            return ['head', 'jaw', 'neck', 'chest'], np.stack([(1 - neck) * (1 - jaw), jaw, neck * (1 - low), neck * low], -1)
        s.head_w = weigh; only = lambda n: (lambda v: ([n], np.ones((len(v), 1))))
        for face in FACES:
            d = s.skull(face); li = FACES[face][5] * (1.12 if s.f else .92); lo, hi = box((-.43, -.56, -.60), (.43, .5, .54)); lo[2] = s.zn - .05 * s.H
            solid('head_' + face, 'skin', lambda p: smin(d(p), s.neckd(p), .03), lo, hi, hh / 88, 2800, weigh)
            # Lips follow the skin. The lower one hangs on the jaw, and the dark between them opens.
            def arc(z, w, r, lift, n=9):
                out = []
                for i in range(n):
                    t = i / (n - 1) * 2 - 1; x = t * w; zz = z + lift * (1 - t * t) ; out.append((A(x, s.front(d, x, zz) + .004, zz), r * (1 - .62 * t * t)))
                return out
            def tube(pts):
                return lambda p: union(.004, *[cap((p - c) / hh, pts[i][0], pts[i + 1][0], pts[i][1], pts[i + 1][1]) for i in range(len(pts) - 1)]) * hh
            up, dn = arc(-.206, .086 if s.f or s.child else .096, .014 * li, .002), arc(-.216, .078 if s.f or s.child else .088, .018 * li, -.018)
            both = lambda p: np.minimum(tube(up)(p), tube(dn)(p))
            def lipw(v):
                q = (v - c) / hh; j = (1 - step(-.218, -.206, q[:, 2])) * (1 - step(.05, .098, np.abs(q[:, 0]))); return ['head', 'jaw'], np.stack([1 - j, j], -1)
            lo, hi = box((-.14, -.52, -.29), (.14, -.26, -.15)); solid('lips_' + face, 'lips', both, lo, hi, hh / 190, 420, lipw)
            n = 10; V, F = [], []
            for i in range(n + 1):
                x = (i / n * 2 - 1) * .082
                for zz in (-.203, -.214): V.append(c + A(x, s.front(d, x, zz) - .003, zz) * hh)
            for i in range(n): F.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
            add('mouth_' + face, 'mouth', V, F, lambda v: (['head', 'jaw'], np.stack([np.arange(len(v)) % 2 == 0, (np.arange(len(v)) % 2 == 1) * np.where(np.abs((v[:, 0] - c[0]) / hh) > .07, 0, 1) + 1e-6], -1).astype(float)))
            for k, m in (('.L', 1), ('.R', -1)):
                th = .0125 if s.f else .019
                pts = [(A(m * x, s.front(d, x, z) - .002, z), r) for x, z, r in ((.062, .128, th), (.12, .146, th * 1.1), (.18, .150, th * .9), (.235, .130, th * .5))]
                lo, hi = box((min(m * .03, m * .28), -.48, .08), (max(m * .03, m * .28), -.2, .2)); solid('brow%s_%s' % (k, face), 'hair', tube(pts), lo, hi, hh / 170, 130, only('brow' + k))
        # Eyes: ball, iris, pupil, and lids that turn around the eye.
        re = .079
        def patch(name, mat, centre, r, e0, e1, a0, a1, bone, ne=7, na=12, shape=None):
            V, F = [], []
            for i in range(ne + 1):
                for j in range(na + 1):
                    a = a0 + (a1 - a0) * j / na; lo = e0 + (shape(j / na) if shape else 0); e = math.radians(lo + (e1 - lo) * i / ne); a = math.radians(a)
                    V.append(centre + A(math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)) * r * hh)
            w = na + 1
            for i in range(ne):
                for j in range(na): F.append((i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j))
            add(name, mat, V, F, only(bone))
        def disc(name, mat, centre, r, ang, bone):
            V, F = [centre + A(0, -r, 0) * hh], []
            for ring in (1, 2):
                for j in range(16):
                    t = math.radians(ang * ring / 2); a = math.tau * j / 16; V.append(centre + A(math.sin(t) * math.cos(a), -math.cos(t), math.sin(t) * math.sin(a)) * r * hh)
            for j in range(16):
                k = (j + 1) % 16; F += [(0, 1 + j, 1 + k), (1 + j, 17 + j, 17 + k, 1 + k)]
            add(name, mat, V, F, only(bone))
        for k, m in (('.L', 1), ('.R', -1)):
            e = c + A(m * .150, -.318, .03) * hh
            patch('eye' + k, 'white', e, re, -60, 60, -80, 80, 'eye' + k, 8, 12)
            disc('iris' + k, 'iris', e, re * 1.012, 30, 'eye' + k); disc('pupil' + k, 'pupil', e, re * 1.02, 14, 'eye' + k)
            bow = lambda t: -12 * math.sin(math.pi * t) ** .8 * -1
            patch('lid' + k, 'skin', e, re * 1.10, 12 if s.f or s.child else 8, 105, -88, 88, 'lid' + k, 6, 14, bow)
            patch('lash' + k, 'lash', e, re * 1.125, 10.5 if s.f or s.child else 6.5, 20 if s.f else (15 if s.child else 12), -76, 76, 'lid' + k, 1, 14, lambda t: 11 * math.sin(math.pi * t) ** .8)
            patch('underlid' + k, 'skin', e, re * 1.09, -100, -30, -88, 88, 'head', 5, 14)
    def make_hair(s):
        c, hh = s.head, s.hh; base = s.skull('a'); W = s.head_w; hw = lambda v: (['head'], np.ones((len(v), 1)))
        Q = lambda p: (p - c) / hh
        lo, hi = c + A(-.56, -.62, -.62) * hh, c + A(.56, .72, .80) * hh
        def scalp(p, t, line=.30, side=.0, back=-.24, top=0.0):
            """Hair over the skull, open at the face and around the ears."""
            q = Q(p); x = np.abs(q[..., 0])
            sk = ell(q, (0, .055 - top * .3, .13), (.350 + t * .8, .415 + t + top * .4, .375 + t + top))
            face = smax(-(q[..., 1] + .13 + side), -(line - .35 * x * x * 4 - q[..., 2]) * -1 * -1, .04)
            front = np.maximum(q[..., 1] + .10 - .25 * np.clip(x - .2, 0, 1), q[..., 2] - line + .9 * x * x)
            low = np.maximum(back - q[..., 2], 0) if False else back + .35 * np.clip(-q[..., 1] + .1, 0, 1) * 1.1 - q[..., 2]
            ear = -ell(np.stack([x, q[..., 1], q[..., 2]], -1), (.37, .02, -.02), (.10, .10, .125))
            comb = np.sin(q[..., 0] * 62 + 7 * np.sin(q[..., 1] * 5) + 2 * q[..., 2]); sk = sk + .34 * t * comb * step(.5, .1, np.abs(q[..., 0])); front = front + .016 * np.sin(q[..., 0] * 47 + 1)
            return smax(smax(smax(sk, -front * 1.0, .03), low, .03), ear, .02)
        def out(n, f, tris=1100, w=hw, vox=64, mat='hair', a=lo, b=hi): solid(n, mat, lambda p: f(p) * hh, a, b, hh / vox, tris, w)
        curl = lambda p, k, a: a * (np.sin(Q(p)[..., 0] * k) * np.sin(Q(p)[..., 1] * k + 1) * np.sin(Q(p)[..., 2] * k + 2))
        out('hair_buzz', lambda p: scalp(p, .012), 900)
        out('hair_short', lambda p: scalp(p, .030, .32, top=.05), 2000, vox=80)
        out('hair_side', lambda p: union(.10, scalp(p, .028, .33, top=.04), ell(Q(p), (.07, -.19, .43), (.21, .19, .10)) + .010 * np.sin(Q(p)[..., 0] * 55 + 9 * Q(p)[..., 1])), 2200, vox=80)
        out('hair_curly', lambda p: scalp(p, .085, .285) + curl(p, 34, .028), 1900)
        out('hair_thin', lambda p: smax(scalp(p, .014, .5, .0), Q(p)[..., 2] - .20, .03), 700)
        if s.f or s.child:
            bun = lambda p: union(.04, scalp(p, .03, .30, 0, -.30), ell(Q(p), (0, .47, .20), (.17, .15, .16)))
            out('hair_bun', bun, 1800, vox=74)
            def longh(p):
                q = Q(p); fall = np.maximum(ell(q, (0, .19, -.30), (.37, .24, .62)) + .012 * np.sin(np.arctan2(q[..., 0], q[..., 1]) * 17), -(q[..., 1] + .02)); return union(.06, scalp(p, .035, .30, 0, -.40), fall)
            a, b = lo.copy(), hi.copy(); a[2] = c[2] - 1.0 * hh
            def lw(v):
                q = (v - c) / hh; t = 1 - step(-.75, -.30, q[:, 2]); return ['head', 'chest'], np.stack([1 - t, t], -1)
            out('hair_long', longh, 2200, lw, 64, 'hair', a, b)
        # Beards sit on the jaw and leave the mouth free.
        if not s.f and not s.child:
            def beard(t, drop):
                def f(p):
                    q = Q(p); x = np.abs(q[..., 0]); skin = base(p) / hh
                    b = skin - t * step(.0, .12, .10 - q[..., 2])
                    if drop: b = union(.08, b, ell(q, (0, -.27, -.44 - drop * .5), (.17 + drop * .1, .12, .10 + drop * .62)))
                    top = q[..., 2] - np.interp(x, [0, .10, .16, .22, .30, .36], [-.150, -.158, -.20, -.17, -.03, .06])
                    mouth = -ell(np.stack([x, q[..., 1], q[..., 2]], -1), (0, -.40, -.216), (.112, .16, .040))
                    side = q[..., 1] - .02 - .05 * step(-.3, 0, q[..., 2]); under = -.56 - drop * 1.6 - q[..., 2]
                    return smax(smax(smax(b, top, .02), mouth, .012), np.maximum(side, under), .03)
                return f
            a, b = lo.copy(), hi.copy(); a[2] = c[2] - 1.15 * hh; b[2] = c[2] + .12 * hh; b[1] = c[1] + .12 * hh
            def bw(v):
                n, w = W(v); return n[:2], np.stack([w[:, 0] + w[:, 2] + w[:, 3], w[:, 1]], -1)
            for n, t, dr in (('stubble', .010, 0), ('short', .030, .02), ('full', .046, .10), ('long', .050, .26)): out('beard_' + n, beard(t, dr), 1100, bw, 84, 'beard', a, b)
        # Headwear.
        sk = lambda p, t: ell(Q(p), (0, .055, .13), (.350 + t * .85, .412 + t, .375 + t))
        tilt = lambda p, z: z - .16 * Q(p)[..., 1] - Q(p)[..., 2]
        out('kufi', lambda p: smax(smax(sk(p, .055), tilt(p, .225), .015), Q(p)[..., 2] - .545, .05), 700, hw, 64, 'headwear')
        brim = lambda p: np.maximum(ell(Q(p), (0, -.40, .235), (.27, .34, .10)), np.abs(Q(p)[..., 2] - .245 - .10 * (Q(p)[..., 1] + .35) + .5 * Q(p)[..., 0] ** 2) - .014)
        out('cap', lambda p: smin(smax(sk(p, .06), tilt(p, .20), .015), np.maximum(brim(p), Q(p)[..., 1] + .24), .015), 1000, hw, 72, 'headwear')
        def turban(p):
            q = Q(p); r = smax(sk(p, .05), tilt(p, .25), .02)
            for i in range(5):
                t = (.10 + .05 * i) * (1 if i % 2 else -1); z = .275 + i * .055; R = .385 - .035 * i
                h = q[..., 2] - z - t * q[..., 0] + .14 * (q[..., 1] - .05)
                r = smin(r, np.sqrt((np.sqrt((q[..., 0] / .94) ** 2 + ((q[..., 1] - .05) / 1.10) ** 2) - R) ** 2 + h * h) - .068, .012)
            return r
        out('turban', turban, 2000, hw, 72, 'headwear')
        # Glasses.
        V = lambda x, y, z: A(x, y, z)
        def glasses(p):
            q = Q(p); x = np.abs(q[..., 0]); y0 = -.43 + .25 * x * x * 4 * .5
            rim = np.sqrt((np.sqrt(((x - .150) / 1.12) ** 2 + (q[..., 2] - .022) ** 2) - .098) ** 2 + (q[..., 1] - y0) ** 2) - .010
            m = np.stack([x, q[..., 1], q[..., 2]], -1); br = cap(m, (0, -.445, .045), (.05, -.435, .035), .010, .010); arm = cap(m, (.262, -.395, .045), (.372, .04, .055), .010, .009)
            return np.minimum(rim, np.minimum(br, arm))
        out('glasses', glasses, 900, hw, 130, 'glasses', c + A(-.42, -.52, -.12) * hh, c + A(.42, .10, .17) * hh)

    # --- Hands and feet ----------------------------------------------------------
    def make_limbs(s):
        L = s.hl; inv = lambda p: np.stack([(p - s.wr) @ s.arm, (p - s.wr) @ A(0, -1, 0), (p - s.wr) @ s.palm], -1) / L
        fat = 1.0 if not s.f else .86; fat *= 1.12 if s.child else 1
        def hand(p):
            q = inv(p); w = .118 * fat
            palm = union(.06, cap(q, (.12, .10, .0), (.44, .175, .0), .085 * fat, .062 * fat), cap(q, (.12, -.06, .0), (.42, -.17, .0), .085 * fat, .056 * fat), cap(q, (.10, .02, 0), (.44, .01, 0), .085 * fat, .062 * fat))
            palm = smax(palm, np.abs(q[..., 2]) - .082 * fat, .04)
            r = smin(palm, cap(q, (-.05, .0, 0), (.14, .02, 0), s.r(26) / L, .105 * fat), .06)
            for x, y, l in s.FING.values():
                a, b, e = (y - .03, x, .0), (y + l * .47, x, .012), (y + l - .04, x, .045); t = .056 * fat if l > .4 else .049 * fat
                r = smin(r, union(.02, cap(q, a, b, t, t * .92), cap(q, b, e, t * .92, t * .78)), .022)
            r = smin(r, union(.03, cap(q, (.10, .13, .03), (.33, .345, .10), .085 * fat, .064 * fat), cap(q, (.33, .345, .10), (.53, .40, .12), .064 * fat, .052 * fat)), .05)
            return r * L
        arms = lambda p: union(.03, cap(p, s.sj, s.el, s.r(47), s.r(37)), cap(p, s.el, s.el + (s.wr - s.el) * .35, s.r(38), s.r(37)), cap(p, s.el + (s.wr - s.el) * .35, s.wr, s.r(37), s.r(26)))
        for k, m in (('.L', 1), ('.R', -1)):
            M = A(m, 1, 1); flip = lambda f: (lambda p: f(p * M))
            pts = np.array([s.wr - s.arm * L * .22, s.wr + s.arm * L * 1.05]); lo, hi = pts.min(0) - .5 * L * A(.62, 1, .62), pts.max(0) + .5 * L * A(.62, .8, .62)
            a, b = np.minimum(lo * M, hi * M), np.maximum(lo * M, hi * M)
            f = lambda p: np.maximum(smin(hand(p), cap(p, s.el + (s.wr - s.el) * .5, s.wr, s.r(35), s.r(26)), .02), -((p - s.wr) @ s.arm) - L * .20)
            solid('hand' + k, 'skin', flip(f), a, b, L / 95, 1500, s.hand_weights)
            pts = np.array([s.sj, s.wr]); lo, hi = pts.min(0) - .07, pts.max(0) + .07; a, b = np.minimum(lo * M, hi * M), np.maximum(lo * M, hi * M)
            solid('arm' + k, 'skin', flip(arms), a, b, .006, 420, s.body_weights())
            # Foot, and shoe over it.
            fx, H = s.p['hip'], s.H; wide = 1.0 if not s.f else .9
            def foot(p, t=0.0, toes=True):
                q = (p - A(fx, 0, 0)) / (H / 1.78); w = wide * (1.15 if s.child else 1)
                r = union(.03, ell(q, (0, .022, .036), (.034 * w + t, .043 + t, .038 + t)), cap(q, (.0, .0, .060), (.006, -.10, .030), .036 * w + t, .030 * w + t), ell(q, (.006, -.135, .024), (.046 * w + t, .062 + t, .024 + t)))
                if toes:
                    for i, (x, y, rr) in enumerate(((-.022, -.200, .0150), (-.002, -.205, .0110), (.014, -.198, .0105), (.028, -.187, .0100), (.040, -.172, .0095))):
                        r = smin(r, cap(q, (x * w, -.150, .018), (x * w, y, .012), .014, rr), .010)
                else: r = smin(r, ell(q, (.004, -.165, .028), (.043 * w + t, .060 + t, .024 + t)), .03)
                an = cap(q, (0, .008, .05), (0, .006, .16), .030 * s.L * 1.1 + t, .034 * s.L * 1.1 + t)
                return smax(smin(r, an, .03), -q[..., 2] + .001, .006) * H / 1.78
            shin = lambda p: cap(p, (fx, .010, s.ank), (fx, .004, s.kneez + .01), s.r(31), s.r(50))
            calf = lambda p: smin(shin(p), ell(p, (fx, .022, s.kneez * .72), (s.r(48), s.r(52), H * .075)), .03)
            fw = s.near(['shin' + k, 'foot' + k, 'toes' + k], 6)
            def fw(v, k=k):
                y = -v[:, 1] / H; toe = step(.074, .092, y); up = step(s.ank - .012 * H, s.ank + .022 * H, v[:, 2]) * (1 - step(.03, .06, y)); return ['shin' + k, 'foot' + k, 'toes' + k], np.stack([up, (1 - up) * (1 - toe), (1 - up) * toe], -1)
            lo, hi = A(fx - .08, -.145 * H, -.005), A(fx + .08, .06 * H, s.kneez * .98); a, b = np.minimum(lo * M, hi * M), np.maximum(lo * M, hi * M)
            solid('calf' + k, 'skin', flip(calf), a, b, .006 * H / 1.78, 300, fw)
            hi[2] = .115 * H; a, b = np.minimum(lo * M, hi * M), np.maximum(lo * M, hi * M)
            solid('foot' + k, 'skin', flip(lambda p: np.maximum(smin(foot(p), shin(p), .02), p[..., 2] - .10 * H)), a, b, .0036 * H / 1.78, 1100, fw)
            hi[2] = .105 * H; a, b = np.minimum(lo * M, hi * M), np.maximum(lo * M, hi * M); a[2] = -.004
            solid('shoe' + k, 'shoe', flip(lambda p: np.maximum(foot(p, .008, False), p[..., 2] - .062 * H - .1 * (p[..., 1]) )), a, b, .0045 * H / 1.78, 480, fw)
            solid('sole' + k, 'sole', flip(lambda p: np.maximum(foot(p, .012, False), p[..., 2] - .011 * H)), a, b, .0045 * H / 1.78, 200, fw)

    # --- Clothes ------------------------------------------------------------------
    def make_clothes(s):
        H, p_ = s.H, s.p; ch, wa, be, sh, hj = p_['chest'], p_['waist'], p_['belly'], p_['sh'], p_['hip']
        u = H / 1.78; zc, zw = s.zs - .11 * H, s.hipz + .10 * H
        hipw = hj + .090 * u * (1.06 if s.f else 1)
        def trunk(p, e, hem, flare=0.0, folds=0, amp=0.0):
            top = s.zn + .004 * H
            keys = [(hem, hipw + e + flare, ch * .72 + e + flare * .92 + be, -be * .4)]
            if hem < s.hipz - .02: keys.append((s.hipz - .01, hipw + e + flare * .22, ch * .74 + e + be + flare * .2, -be * .6))
            keys += [(zw, max(wa, wa + (hipw - wa) * (.55 if flare else .2)) + e, ch * .66 + e + be, -be), (zc, ch + e, ch * .70 + e, .0), (s.zs - .02 * H, ch * .97 + e, ch * .60 + e, .004), (s.zs + .012 * H, sh * .62 + e, ch * .42 + e, .006), (top, p_['neck'] * 1.25 + e, p_['neck'] * 1.25 + e, .008)]
            return loft(p, keys, folds, amp)
        def trap(p, e):
            q = p * 1.0; q[..., 0] = np.abs(q[..., 0]); return cap(q, (.012, .010, s.zn - .030 * H), s.sj + A(-.012, .004, .004 * H), .044 * u + e, .036 * u + e)
        def sleeves(p, e, to, wide=0.0):
            q = p * 1.0; q[..., 0] = np.abs(q[..., 0]); end = s.el + (s.wr - s.el) * to if to > 0 else s.sj + (s.el - s.sj) * (1 + to)
            r = cap(q, s.sj + A(-.02, 0, 0), s.el if to > 0 else end, s.r(50) + e, s.r(41) + e + wide * .4)
            if to > 0: r = smin(r, cap(q, s.el, end, s.r(41) + e + wide * .4, s.r(30) + e + wide), .02)
            return np.maximum(r, (q - end) @ s.arm)
        def garment(e, hem, to, flare=0, folds=0, amp=0, wide=0.0):
            def f(p):
                d = smin(trunk(p, e, hem, flare, folds, amp), trap(p, e), .03 * u); d = smin(d, sleeves(p, e, to, wide), .045 * u)
                inside = trunk(p, e - .012, hem - .1, flare, folds, amp); hollow = np.maximum(inside, p[..., 2] - hem - .05)
                nk = cap(p, (0, .008, s.zn - .012 * H), s.head, p_['neck'] * 1.05, p_['neck'] * 1.2); return smax(np.maximum(d, -hollow), -nk, .006)
            return f
        reach = s.wr[0] + .09
        def put(name, mat, f, z0, tris, w, vox=.0085, x=reach, z1=None): solid(name, mat, f, (-x, -.36 * u, z0 - .02), (x, .34 * u, (z1 or s.zn + .03 * H)), vox * max(u, .78), tris, w)
        T, K = s.body_weights(), s.body_weights(.012); S = s.body_weights(.055)
        shirt_hem, kurta_hem, ankle = s.hipz - .035 * H, s.hipz - .17 * H, .055 * H
        shirt = garment(.015, shirt_hem, .97); put('shirt', 'top', shirt, shirt_hem, 2000, K)
        put('tee', 'top', garment(.014, shirt_hem, -.32), shirt_hem, 1500, K)
        kurta = garment(.014, kurta_hem, .98, .022, 7, .02); put('kurta', 'top', kurta, kurta_hem, 2200, S)
        thobe = garment(.018, ankle, .99, .050 if not s.f else .07, 8, .035, .006); put('thobe', 'top', thobe, ankle, 2600, S)
        if s.f:
            abaya = garment(.026, .028 * H, 1.0, .125 * u, 10, .05, .022); put('abaya', 'top', abaya, .028 * H, 3000, S)
            # Scarf: round the face and over the neck, then a cape that follows the dress below it.
            c, hh = s.head, s.hh; under = garment(.046, 0, .9)
            def scarf(p):
                q = (p - c) / hh; x = np.abs(q[..., 0]); h = ell(q, (0, .045, .10), (.405, .475, .43)); h = union(.10, h, ell(q, (0, -.10, -.26), (.30, .30, .30)))
                nk = cap(p, (0, .01, s.zn - .06 * H), c + A(0, .0, -.30) * hh, p_['neck'] * 1.95, p_['neck'] * 1.85) / hh
                fold = .010 * np.sin(np.arctan2(p[..., 0], -p[..., 1] + .02) * 11 + p[..., 2] * 9) * step(.0, -.12 * H, p[..., 2] - s.zn)
                low = s.zs - .150 * H + .075 * H * np.clip(np.abs(p[..., 0]) / sh, 0, 1.6) ** 2 - p[..., 2]
                cape = smax(under(p) - fold * u, low, .008) / hh; r = union(.09, h, nk, cape)
                return smax(r, -ell(np.stack([x, q[..., 1], q[..., 2]], -1), (0, -.50, -.035), (.262, .42, .385)), .022) * hh
            def scarfw(v):
                q = (v - c) / hh; n, w = S(v); t = step(-.66, -.40, q[:, 2]); return n + ['head'], np.concatenate([w * (1 - t)[:, None], t[:, None]], 1)
            solid('scarf', 'scarf', scarf, (-sh - .16 * u, -.36 * u, s.zs - .17 * H), (sh + .16 * u, .34 * u, H + .06), .0072 * max(u, .78), 3400, scarfw)
        # Collar and front band, just proud of the cloth.
        def trimmed(f, low, collar=.022):
            def g(p):
                band = np.maximum(np.abs(p[..., 0]) - .016 * u, np.maximum(low - p[..., 2], p[..., 1])); neck = np.maximum(cap(p, (0, .008, s.zn - .03 * H), s.head, p_['neck'] * 1.22 + .012, p_['neck'] * 1.24 + .012), np.abs(p[..., 2] - s.zn - .004 * H - .25 * p[..., 1]) - collar * u * .62)
                nk = cap(p, (0, .008, s.zn - .012 * H), s.head, p_['neck'] * 1.08, p_['neck'] * 1.12)
                return np.minimum(np.maximum(f(p) - .0035, np.maximum(band, -(p[..., 1] + 9))), np.maximum(neck, -nk))
            return g
        put('shirt_trim', 'trim', trimmed(shirt, shirt_hem), shirt_hem, 700, T, .006, .16)
        put('thobe_trim', 'trim', trimmed(thobe, zc - .06 * H), zc - .06 * H, 600, T, .006, .16)
        put('kurta_trim', 'trim', trimmed(kurta, zc - .04 * H), zc - .04 * H, 600, T, .006, .16)
        def trousers(p, e=.0, end=.052):
            q = p * 1.0; q[..., 0] = np.abs(q[..., 0]); a, b, c_ = A(hj, .0, s.hipz), A(hj * .98, -.004, s.kneez), A(hj * .98, .008, end * H)
            leg = union(.03, cap(q, a - A(.004, 0, .012), b, s.r(67) + e, s.r(60) + e), cap(q, b, c_, s.r(60) + e, s.r(51) + e))
            pel = loft(p, [(s.hipz - .055 * H, hipw * .78, ch * .58, .004), (s.hipz - .01 * H, hipw - .026, ch * .56 + be * .4, .004), (s.hipz + .025 * H, wa - .02, ch * .52 + be * .5, -be * .3)])
            inn = cap(q, A(hj * .98, .008, 0), c_ + A(0, 0, .012), s.r(42) + e, s.r(42) + e)
            return np.maximum(np.maximum(union(.035, leg, pel), end * H - p[..., 2]), -inn)
        put('trousers', 'pants', trousers, .05 * H, 1700, K, .0075, .24, zw)
        put('shorts', 'pants', lambda p: trousers(p, .012, (s.kneez + .02) / H), s.kneez, 1000, K, .0075, .26, zw)
        def jacket(p):
            f = garment(.028, shirt_hem - .02 * H, .95)(p); gap = np.maximum(np.abs(p[..., 0]) - .035 * u - .10 * np.clip(p[..., 2] - zc, 0, 1), p[..., 1] - .0)
            return smax(f, -gap, .008)
        put('jacket', 'jacket', jacket, shirt_hem - .02 * H, 2200, K)
        def vest(p):
            f = trunk(p, .036, shirt_hem, .012); q = p * 1.0; q[..., 0] = np.abs(q[..., 0]); hole = cap(q, s.sj - s.arm * .03, s.el, s.r(74), s.r(80)); gap = np.maximum(np.abs(p[..., 0]) - .012, p[..., 1])
            nk = cap(p, (0, -.03, s.zn - .03 * H), s.head, p_['neck'] * 1.7, p_['neck'] * 1.8); return smax(smax(smax(f, -hole, .01), -gap, .006), -nk, .01)
        put('vest', 'jacket', vest, shirt_hem, 1200, K)
        stripes = lambda p: np.maximum(vest(p) - .003, np.minimum(np.abs(p[..., 2] - zw - .02 * H), np.abs(p[..., 2] - zc - .0 * H)) - .017 * u)
        put('vest_trim', 'stripe', stripes, shirt_hem, 600, K, .007)
        ap = lambda p: np.maximum(np.maximum(np.maximum(trunk(p, .030, kurta_hem, .02), -trunk(p, .018, kurta_hem - .1, .02)), p[..., 1] + .02), np.maximum(np.abs(p[..., 0]) - np.interp(p[..., 2], [zw, zc], [hipw * .92, .085 * u]), p[..., 2] - zc - .035 * H))
        put('apron', 'apron', ap, kurta_hem, 800, S, .0075, .24, zc + .05 * H)
        yb = ch * .70 + .02
        def bag(p):
            q = p * 1.0; q[..., 0] = np.abs(q[..., 0]); z = (s.zs + zw) / 2 - .01
            b = np.maximum(np.maximum(np.abs(p[..., 0]) - .115 * u, np.abs(p[..., 1] - yb - .055 * u) - .035 * u), np.abs(p[..., 2] - z) - .155 * u); b = smin(b, ell(p, (0, yb + .10 * u, z - .05 * u), (.09 * u, .04 * u, .08 * u)), .02) - .018 * u
            strap = np.maximum(np.maximum(trunk(p, .030, zw), -trunk(p, .017, zw - .1)), np.maximum(np.abs(q[..., 0] - ch * .58) - .017 * u, zw + .05 * H - p[..., 2])); return np.minimum(b, strap)
        put('bag', 'bag', bag, zw, 900, s.near(['chest', 'spine'], 4), .0075, .24)
        if s.name == 'elder_m':
            tip = s.hand(.32, .02, .10)
            put('stick', 'stick', lambda p: np.minimum(cap(p, tip + A(0, -.05, .0), (tip[0], tip[1], tip[2] - .80), .011, .009), cap(p, tip + A(0, .05, .0), tip + A(0, -.06, 0), .013, .013)), 0, 200, lambda v: (['hand.L'], np.ones((len(v), 1))), .005)

    def build(s):
        t = time.time(); rig = s.rig(); s.make_head(); s.make_hair(); s.make_limbs(); s.make_clothes(); total = 0
        for o, weigh in made:
            me = o.data; v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v); names, W = weigh(v.reshape(-1, 3))
            W = np.asarray(W, float); order = np.argsort(-W, 1); 
            if W.shape[1] > 4: np.put_along_axis(W, order[:, 4:], 0, 1)
            W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
            for j, n in enumerate(names):
                g = o.vertex_groups.get(n) or o.vertex_groups.new(name=n)
                for i in np.nonzero(W[:, j] > .004)[0]: g.add([int(i)], float(W[i, j]), 'REPLACE')
            o.parent = rig; o.modifiers.new('rig', 'ARMATURE').object = rig; me.calc_loop_triangles(); total += len(me.loop_triangles)
        path = os.path.join(OUT, s.name + '.glb')
        bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_animations=False, export_skins=True, export_yup=True, export_apply=False, export_def_bones=False, export_texcoords=False, export_tangents=False)
        return '%s: %d layers, %d triangles, %.0f s' % (s.name, len(made), total, time.time() - t)

if __name__ == '__main__':
    log = open(os.environ.get('PEOPLE_LOG', os.path.join(HERE, 'people.log')), 'a')
    try:
        for n in sys.argv[sys.argv.index('--') + 1:]:
            bpy.ops.wm.read_factory_settings(use_empty=True); made.clear(); print(Person(n, BODIES[n]).build(), file=log, flush=True)
    except Exception:
        import traceback; print(traceback.format_exc(), file=log, flush=True)
    print('END', file=log, flush=True)
