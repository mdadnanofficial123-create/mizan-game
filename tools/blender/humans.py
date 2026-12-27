"""Builds the people of Mizan from the MakeHuman base mesh: skin, eyes, hair and clothes as layers on one skeleton.
Run without a window:  blender -b --factory-startup -P tools/blender/humans.py -- adult_m [more bodies]
Layers and bones keep the names of blender_src/people.py, so looks, outfits and old saves stay valid.
The colour of a corner is a share of the colour that the game gives the layer: shadows in folds, lips, nails, the iris."""
import bpy, sys, os, math, time
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', '..', 'blender_src')]
import packs, humanbase, people
from people import A, step, cap, ell, smin, smax, union, seg
OUT = os.path.join(HERE, '..', '..', 'godot_project', 'assets', 'ready', 'people')
BODY = 13380
# sex, ages, muscle, weight
MIX = {'child_m': ('male', {'child': 1}, 0, 0), 'child_f': ('female', {'child': 1}, 0, 0), 'young_adult_m': ('male', {'young': 1}, .15, -.15), 'young_adult_f': ('female', {'young': 1}, 0, -.05),
       'adult_m': ('male', {'young': .72, 'old': .28}, .25, .10), 'adult_f': ('female', {'young': .75, 'old': .25}, 0, .12), 'elder_m': ('male', {'young': .22, 'old': .78}, -.15, .18), 'elder_f': ('female', {'young': .22, 'old': .78}, -.1, .2)}
# Six faces: how much of each part of the world (Africa, Asia, Europe and the Near East), and single features.
FACE = {'a': ((.10, .08, .82), {'nose/nose-hump-incr': .3, 'head/head-oval': .3, 'eyes/*-eye-scale-incr': .2}),
        'b': ((.62, .12, .26), {'nose/nose-scale-horiz-incr': .15, 'mouth/mouth-upperlip-volume-incr': .2, 'chin/chin-width-incr': .25, 'head/head-round': .2}),
        'c': ((.08, .62, .30), {'nose/nose-scale-vert-incr': .15, 'chin/chin-height-incr': .15, 'head/head-rectangular': .25, 'cheek/*-cheek-bones-incr': .3}),
        'd': ((.26, .20, .54), {'nose/nose-volume-incr': .3, 'nose/nose-point-down': .25, 'head/head-round': .35, 'cheek/*-cheek-volume-incr': .4, 'mouth/mouth-lowerlip-volume-incr': .25, 'eyes/*-eye-scale-incr': .35}),
        'e': ((.05, .05, .90), {'nose/nose-hump-incr': .6, 'nose/nose-scale-vert-incr': .3, 'nose/nose-width1-decr': .3, 'head/head-scale-horiz-decr': .15, 'cheek/*-cheek-volume-decr': .4, 'chin/chin-triangle': .3, 'eyes/*-eye-push1-in': .3}),
        'f': ((.38, .30, .32), {'head/head-square': .35, 'chin/chin-jaw-drop-incr': .2, 'nose/nose-scale-horiz-incr': .25, 'mouth/mouth-scale-horiz-incr': .3, 'eyebrows/eyebrows-trans-down': .3, 'forehead/forehead-scale-vert-incr': .2})}
# Finer hands, arms, ears and nostrils for everybody, and more character in single faces. From the asset packs.
FINE = {'pack/arms01/arms/mindfront_arm_lower_shape': .5, 'pack/arms01/arms/mindfront_arm_upper_shape': .4, 'pack/arms01/arms/mindfront_arm_wrist_ulna': .6, 'pack/hands01/hands/mindfront_hand_fingers_correction': .8, 'pack/hands01/hands/mindfront_hand_hypothenar': .5, 'pack/hands01/hands/mindfront_hand_thenar_eminence': .5,
        'pack/ears01/ears/mindfront_ear_details': .7, 'pack/nose01/nose/mindfront_nose_alar_crease': .6}
MORE = {'a': {'pack/nose01/nose/jujube_nasolabial_angle_crease': .3}, 'b': {'pack/nose01/nose/elvs_nose_widening_1': .4, 'pack/nose01/nose/elvs_bulbous_nose_1': .25}, 'c': {'pack/cheek01/cheek/elvs_high_chubby_cheekbones_1': .35}, 'd': {'pack/nose01/nose/elvs_bulbous_nose_1': .4, 'pack/cheek01/cheek/elvs_chipmunk_cheeks_low_1': .25},
        'e': {'pack/cheek01/cheek/elvs_sunken_cheeks_1': .35, 'pack/nose01/nose/jujube_nostril_rim_sharp': .4}, 'f': {'pack/nose01/nose/habanero_nostril_alar_rounding': .5, 'pack/ears01/ears/elvs_flap_ears_1': .25}}
base = None
FAST = os.environ.get('HUM_FAST', '') != ''  # For a quick look: clothes as they are cut, without letting them fall.
masks = {}
def mask(name):
    """A painted area of the skin, read at each vertex of the body."""
    if name not in masks:
        im = bpy.data.images.load(humanbase.DATA + '/textures/mpfb_%s.jpg' % name); w, h = im.size; px = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(h, w, 4)[..., 0]; bpy.data.images.remove(im)
        uv = np.zeros((len(base.v), 2))
        for f, u in zip(base.faces, base.face_uv): uv[f] = base.uv[u]
        masks[name] = np.array([px[np.clip(int(v * h) + dy, 0, h - 1), np.clip(int(u * w) + dx, 0, w - 1)] for u, v in uv for dy in (-6, 0, 6) for dx in (-6, 0, 6)]).reshape(-1, 9).mean(1)
    return masks[name]
def smooth(x, f, times=1):
    """Spreads a value over the neighbours in the mesh."""
    e = edges(); x = np.array(x, float)
    for _ in range(times):
        t = np.zeros_like(x); n = np.zeros(len(x)); np.add.at(t, e[:, 0], x[e[:, 1]]); np.add.at(t, e[:, 1], x[e[:, 0]]); np.add.at(n, e[:, 0], 1); np.add.at(n, e[:, 1], 1)
        n = np.maximum(n, 1); x = x * (1 - f) + (t / (n if x.ndim == 1 else n[:, None])) * f
    return x
def edges():
    if 'edges' not in masks: masks['edges'] = np.array(sorted({(min(a, b), max(a, b)) for f, g in zip(base.faces, base.group) if g == 'body' for a, b in zip(f, f[1:] + f[:1])}))
    return masks['edges']

class Human(people.Person):
    def __init__(s, name):
        global base
        if base is None: base = humanbase.Base()
        super().__init__(name, dict(people.BODIES[name])); s.made = []; sex, ages, mu, we = MIX[name]; s.bodies = {}; s.raw, s.lay = {}, {}
        for face in ('b', 'c', 'd', 'e', 'f', 'a'):  # The first face comes last: the skeleton stays as it fits that one.
            race, more = FACE[face]; more = {**more, **MORE[face], **FINE}; s.raw[face] = base.shape(sex, ages, mu, we, race, .4, more); s.bodies[face], s.names, s.W = humanbase.fit(base, s.raw[face], s); s.lay[face] = s.carry
        s.v = s.bodies['a']; s.tri = [[f[0], f[i], f[i + 1]] for f, g in zip(base.faces, base.group) if g == 'body' for i in range(1, len(f) - 1)]
        s.tree = BVHTree.FromPolygons([tuple(x) for x in s.v], s.tri); s.i = {n: k for k, n in enumerate(s.names)}
        for f, d in s.bodies.items():  # The lips close.
            mid = d[base.joints['joint-mouth']].mean(0); near = np.nonzero((mask('lips') > .3) & (np.abs(d[:, 0]) < .012))[0]; line = d[near][:, 2].mean(); q = d - [0, 0, line]
            low = s.share('jaw') if False else (q[:, 2] < 0) * 1.0; d[:, 2] += (np.arange(len(d)) < BODY) * .0028 * s.hh / .24 * np.exp(-(q[:, 2] / .016) ** 2 - (d[:, 0] / .030) ** 2) * np.exp(-np.maximum(0, d[:, 1] - d[near][:, 1].min() - .012) / .006) * np.where(low > 0, 1, -.35)
        # The other faces melt into the same neck.
        k = step(s.zn - .015 * s.H, s.zn + .03 * s.H, s.v[:, 2])[:, None]
        for f in 'bcdef': d = s.bodies[f]; at = np.array([0, s.eyes(d)[1] - s.eyes(s.v)[1], s.eyes(d)[2] - s.eyes(s.v)[2]]); s.bodies[f] = s.v + (d - at - s.v) * k; s.at = getattr(s, 'at', {}); s.at[f] = at
    def eyes(s, v): return v[base.joints['joint-l-eye']].mean(0)
    def share(s, *names): return sum(s.W[:, s.i[n]] for n in names)

    # --- Layers ----------------------------------------------------------------
    def add(s, name, v, faces, names, w, tint=None, shade=1.0):
        """Keeps a layer. tint: a colour share for each vertex. shade: how dark the corners become where little light comes."""
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, q)) for q in v], [], [tuple(map(int, f)) for f in faces]); me.update(); me.shade_smooth()
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); s.made.append([o, names, np.asarray(w, float), np.ones((len(v), 3)) if tint is None else np.asarray(tint, float), shade]); return o
    def cut(s, name, v, keep, tint=None, shade=1.0, group='body', but=None):
        """A layer out of the base mesh: the faces whose vertices are all in `keep`."""
        pick = [i for i, (f, g) in enumerate(zip(base.faces, base.group)) if g == group and all(keep[k] for k in f) and not (but is not None and all(but[k] for k in f))]; faces = [base.faces[i] for i in pick]; used = np.array(sorted({i for f in faces for i in f})); new = {o: n for n, o in enumerate(used)}; box = packs.islands(base)
        o = s.add(name, v[used], [[new[i] for i in f] for f in faces], s.names, s.W[used], None if tint is None else tint[used], shade)
        s.paint(o, [[packs.skin_uv(base.uv[k], box[i]) for k in base.face_uv[i]] for i in pick]); return o
    def paint(s, o, corners):
        """Gives each corner of each face its place in the picture."""
        o.data.uv_layers.new(name='UVMap').data.foreach_set('uv', np.array([c for q in corners for c in q], np.float32).ravel())
    def piece(s, name, spec, head=False, shade=.5, share=None, sides=False, most=None):
        """A piece of the asset packs on this body. head: it follows each face. sides: cut into a left and a right one."""
        folder, which, _, pic = spec; v, vt, faces, ft, use = packs.part(folder, which); n = len(v); q, ix, w = packs.lay(folder, n, s.raw['a']); full = (base.full[ix] * np.clip(w, 0, 1)[..., None]).sum(1); full /= np.maximum(full.sum(1, keepdims=True), 1e-9)
        v, W = s.lay['a'](q, full); others = {}
        if head:
            k = step(s.zn - .015 * s.H, s.zn + .03 * s.H, v[:, 2])[:, None]
            for f in 'bcdef': others[f] = v + (s.lay[f](packs.lay(folder, n, s.raw[f])[0], full)[0] - s.at[f] - v) * k
        for side in (('.L', 1), ('.R', -1)) if sides else (('', 0),):
            pick = [i for i in use if not side[1] or v[faces[i]][:, 0].mean() * side[1] > 0]; used = np.array(sorted({k for i in pick for k in faces[i]})); new = {o: n for n, o in enumerate(used)}
            o = s.add(name + side[0], v[used], [[new[k] for k in faces[i]] for i in pick], *((s.names, W[used]) if share is None else share(side[0], v[used])), None, shade)
            if pic: s.paint(o, [[packs.tile_uv(name, vt[k]) for k in ft[i]] for i in pick])
            if others:
                o.shape_key_add(name='Basis')
                for f in 'bcdef': o.shape_key_add(name=f).data.foreach_set('co', others[f][used].astype(np.float32).ravel())
            if most and len(pick) > most:
                g = [o.vertex_groups.new(name=x) for x in s.names]
                for i, row in enumerate(W[used]):
                    for j in np.nonzero(row > .004)[0]: g[j].add([i], float(row[j]), 'REPLACE')
                m = o.modifiers.new('d', 'DECIMATE'); m.ratio = most / len(pick); bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = bpy.data.meshes.new_from_object(e); o.modifiers.remove(m); o.data = me; W2 = np.zeros((len(me.vertices), len(s.names)))
                for i, x in enumerate(me.vertices):
                    for h in x.groups: W2[i, h.group] = h.weight
                o.vertex_groups.clear(); s.made[-1][2] = W2; s.made[-1][3] = np.ones((len(W2), 3))
        return o
    def make_skin(s):
        H = s.H; v = s.v; z = v[:, 2]; ax = np.abs(v[:, 0]); body = np.arange(len(v)) < BODY
        arm = {k: s.share(*(n + k for n in ('upper_arm', 'forearm', 'hand', 'thumb1', 'thumb2', 'index1', 'index2', 'fingers1', 'fingers2'))) for k in ('.L', '.R')}
        neck = body & (z > s.zs - (.012 if s.f or s.child else .045) * H) & (ax < s.sj[0] * .80) & (arm['.L'] + arm['.R'] < .3)
        for face, fv in s.bodies.items(): s.cut('head_' + face, fv, neck, np.repeat((1 - .85 * np.clip(mask('inside-mouth') * 1.6, 0, 1))[:, None], 3, 1), .9)
        t = None
        for k, m in (('.L', 1), ('.R', -1)):
            u = (v * [m, 1, 1] - s.wr) @ s.arm; far = (v * [m, 1, 1] - s.sj) @ s.arm; whole = arm[k] > .5; le = np.linalg.norm(s.el - s.sj)
            s.cut('hand' + k, v, body & whole & (u > -.035 * H), t); s.cut('arm' + k, v, body & whole & (far > le * .35), t, but=body & whole & (u > -.035 * H))
            leg = s.share('shin' + k, 'foot' + k, 'toes' + k) > .5; s.cut('foot' + k, v, body & leg & (z < .10 * H), t); s.cut('calf' + k, v, body & leg & (z < s.kneez * 1.02), t, but=body & leg & (z < .10 * H))
    def make_face(s):
        """Eyes, teeth, brows and lashes."""
        only = lambda n, c: ([n], np.ones((c, 1)))
        for k, m, side in (('.L', 1, 'l'), ('.R', -1, 'r')):
            ball = s.v[np.unique([i for f, g in zip(base.faces, base.group) if g == 'helper-%s-eye' % side for i in f])]; e = (ball.max(0) + ball.min(0)) / 2; r = (ball.max(0) - ball.min(0))[0] / 2; s.er = r
            for n in ('eye', 'lid'): a, b, up, z = s.bones[n + k]; s.bones[n + k] = (e, e + (b - a), up, z)
        for face, fv in s.bodies.items():
            tree = BVHTree.FromPolygons([tuple(x) for x in fv], s.tri); e = s.eyes(fv); hh = s.hh
            def on(x, z, lift):
                hit = tree.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0))); return np.array(hit[0]) + np.array(hit[1]) * lift
            # Teeth come along with the jaw.
            keep = np.zeros(len(fv), bool); keep[14992:15128] = True; t = np.ones((len(fv), 3)); W = s.W.copy(); s.W = np.zeros_like(W); s.W[14992:15060, s.i['jaw']] = 1; s.W[15060:15128, s.i['head']] = 1
            if s.W[15060, s.i['head']]: up = fv[14992:15060, 2].mean() > fv[15060:15128, 2].mean()
            if up: s.W[14992:15128] = s.W[14992:15128][::-1]
            faces = [f for f, g in zip(base.faces, base.group) if 'teeth' in g]; used = np.array(sorted({i for f in faces for i in f})); new = {o: n for n, o in enumerate(used)}; s.add('mouth_' + face, fv[used] * A(.72, 1, 1) + A(0, .010, 0), [[new[i] for i in f] for f in faces], s.names, s.W[used], np.repeat((1 - .93 * step(.009 * hh / .235, .017 * hh / .235, np.abs(fv[used][:, 0])))[:, None], 3, 1), .8); s.W = W
        s.piece('eye', packs.HEAD['eye'], True, 0, lambda k, v: (['eye' + k], np.ones((len(v), 1))), True)
        for m in s.made:  # The upper lid throws a shadow on the ball.
            if m[0].name.startswith('eye'): z = np.array([x.co[2] for x in m[0].data.vertices]); m[3] = np.repeat((1 - .6 * step(s.er * .08, s.er * .50, z - s.eyes(s.v)[2]))[:, None], 3, 1)
        for n, spec in packs.HEAD.items():
            if n.startswith('brow'): s.piece(n, spec, True, 0)
            elif n.startswith('lash'): s.piece(n, spec, True, 0)

    # --- Clothes: cut round the body, then dropped on it as real cloth --------------
    def field(s):
        """How far each point round the body is from the skin, on a grid."""
        import openvdb as vdb
        vox = .008; pts = s.v[:BODY] / vox; s.g0 = np.floor(pts.min(0)).astype(int) - 14; n = np.ceil(pts.max(0)).astype(int) + 14 - s.g0
        grid = vdb.FloatGrid.createLevelSetFromPolygons((pts - s.g0).astype(np.float32), triangles=np.array(s.tri, np.uint32), halfWidth=12); arr = np.full(n, 12., np.float32); grid.copyToArray(arr); s.grid, s.vox = arr * vox * (1.0 if abs(arr).max() > 6 else 1 / vox), vox
    def d(s, p):
        q = p / s.vox - s.g0; n = np.array(s.grid.shape); i = np.clip(np.floor(q).astype(int), 0, n - 2); t = np.clip(q - i, 0, 1); r = 0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1): r = r + s.grid[i[..., 0] + a, i[..., 1] + b, i[..., 2] + c] * (t[..., 0] if a else 1 - t[..., 0]) * (t[..., 1] if b else 1 - t[..., 1]) * (t[..., 2] if c else 1 - t[..., 2])
        return r
    def measure(s):
        """Half widths and depths of this body, for cloth that hangs free of it."""
        v, H = s.v[:BODY], s.H; trunk = s.share('hips', 'spine', 'chest', 'thigh.L', 'thigh.R', 'shin.L', 'shin.R')[:BODY] > .6; s.girth = []
        for z in np.linspace(.03 * H, s.zs, 40):
            q = v[trunk & (np.abs(v[:, 2] - z) < .02 * H)]
            if len(q): s.girth.append((z, np.abs(q[:, 0]).max(), -q[:, 1].min(), q[:, 1].max()))
        s.girth = np.array(s.girth); w = lambda z: np.interp(z, s.girth[:, 0], s.girth[:, 1]); s.p.update(chest=float(w(s.zs - .10 * H)), waist=float(w(s.hipz + .10 * H)), sh=s.sj[0], neck=.06 * s.H / 1.78, belly=0.)
    def surface(s, f, lo, hi, vox):
        import openvdb as vdb
        lo, hi = A(*lo), A(*hi); n = np.ceil((hi - lo) / vox).astype(int) + 1; ax = [lo[i] + np.arange(n[i]) * vox for i in range(3)]; d = np.empty(n, np.float32)
        for i in range(0, n[0], 16): d[i:i + 16] = f(np.stack(np.meshgrid(ax[0][i:i + 16], ax[1], ax[2], indexing='ij'), -1))
        g = vdb.FloatGrid(1.0); g.copyFromArray(np.clip(d, -1, .999)); pts, tri, quad = g.convertToPolygons(0., 0.); return np.asarray(pts, float) * vox + lo, [tuple(int(k) for k in q) for q in list(quad) + list(tri)]
    def near_weights(s, v, legs=None):
        """The share of each bone, from the skin below. For long dresses `legs` gives the part below the hips."""
        W = np.zeros((len(v), len(s.names))); tri = np.array(s.tri); smoothw = masks.get(('w', s.name))
        if smoothw is None: smoothw = masks[('w', s.name)] = smooth(s.W, .5, 4)
        for i, q in enumerate(v):
            at, n, k, dist = s.tree.find_nearest(Vector(q)); t = tri[k]; w = 1 / (np.linalg.norm(s.v[t] - np.array(at), axis=1) + 1e-4); W[i] = (smoothw[t] * w[:, None]).sum(0) / w.sum()
        for n in s.names:  # Cloth does not follow fingers.
            if n.startswith(('thumb', 'index', 'fingers')): W[:, s.i['hand' + n[-2:]]] += W[:, s.i[n]]; W[:, s.i[n]] = 0
        if legs is not None:
            names, L = legs(v); full = np.zeros_like(W)
            for j, n in enumerate(names): full[:, s.i[n]] += L[:, j]
            k = (1 - step(s.hipz - .20 * s.H, s.hipz - .02 * s.H, v[:, 2]))  # The seat goes with the hips, like the trousers under it.
            k = k * (np.abs(v[:, 0]) < s.sj[0] + .02 * s.H) ; hang = W[:, [s.i[b + q] for b in ('forearm', 'hand') for q in ('.L', '.R')]].sum(1); k = k * (1 - np.clip(hang * 2, 0, 1)); W = W * (1 - k)[:, None] + full * k[:, None]
        return W / np.maximum(W.sum(1, keepdims=True), 1e-9)
    def drop(s, v, faces, pin, frames=36, stiff=1.0, gap=.0035, over=None, folds=.028):
        """Lets cloth fall on the body. pin: how firmly each corner is held."""
        sc = bpy.context.scene; bm = bpy.data.meshes.new('body'); bm.from_pydata([tuple(x) for x in s.v[:BODY]], [], [f for f, g in zip(base.faces, base.group) if g == 'body']); body = bpy.data.objects.new('body', bm); sc.collection.objects.link(body)
        c = body.modifiers.new('c', 'COLLISION').settings if False else None; body.modifiers.new('c', 'COLLISION'); body.collision.thickness_outer = gap; body.collision.cloth_friction = 12
        below = None
        if over: bo = bpy.data.meshes.new('below'); bo.from_pydata(*[over[0], [], over[1]]); below = bpy.data.objects.new('below', bo); sc.collection.objects.link(below); below.modifiers.new('c', 'COLLISION'); below.collision.thickness_outer = gap; below.collision.cloth_friction = 12
        me = bpy.data.meshes.new('cloth'); me.from_pydata([tuple(x) for x in v], [], faces); o = bpy.data.objects.new('cloth', me); sc.collection.objects.link(o); g = o.vertex_groups.new(name='pin')
        for i in np.nonzero(pin > .01)[0]: g.add([int(i)], float(pin[i]), 'REPLACE')
        m = o.modifiers.new('cloth', 'CLOTH'); q = m.settings; q.quality = 9; q.mass = .25; q.tension_stiffness = q.compression_stiffness = 15 * stiff; q.shear_stiffness = 4 * stiff; q.bending_stiffness = .05 * stiff; q.air_damping = 2.5; q.shrink_min = q.shrink_max = -folds if stiff <= 1 else 0; q.vertex_group_mass = 'pin'; q.pin_stiffness = 1.0
        m.collision_settings.distance_min = gap; m.collision_settings.collision_quality = 3; m.point_cache.frame_start = 1; m.point_cache.frame_end = frames; sc.frame_start, sc.frame_end = 1, frames
        for t in range(1, frames + 1): sc.frame_set(t)
        e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); out = np.empty(len(e.data.vertices) * 3); e.data.vertices.foreach_get('co', out); out = out.reshape(-1, 3).copy(); sc.frame_set(1); bpy.data.objects.remove(o); bpy.data.objects.remove(body)
        if below: bpy.data.objects.remove(below)
        # Where the cloth was torn long or thrown away it goes back to how it was cut, and its surroundings half way.
        e_ = np.array([(a, b) for q in faces for a, b in zip(q, q[1:] + q[:1])]); long_ = np.linalg.norm(out[e_[:, 0]] - out[e_[:, 1]], axis=1) / np.maximum(np.linalg.norm(v[e_[:, 0]] - v[e_[:, 1]], axis=1), .006); far = np.linalg.norm(out - v, axis=1); bad = ~np.isfinite(far) | (far > .13); np.logical_or.at(bad, e_.ravel(), np.repeat(long_ > np.where(v[e_[:, 0], 2] < .16 * s.H, 3.2, 1.9), 2)); out[~np.isfinite(far)] = v[~np.isfinite(far)]; back = bad * 1.0
        for _ in range(9):
            t, c = np.zeros(len(v)), np.zeros(len(v))
            for a, b in ((0, 1), (1, 0)): np.add.at(t, e_[:, a], back[e_[:, b]]); np.add.at(c, e_[:, a], 1)
            back = np.maximum(back * (1 if _ < 3 else .97), t / np.maximum(c, 1))
        if bad[v[:, 2] < .16 * s.H].any(): back = np.maximum(back, 1 - step(.07 * s.H, .24 * s.H, v[:, 2]))  # A torn hem goes back all the way round, or the part that stayed sticks out like a horn.
        back = np.clip(back * 1.6, 0, 1)[:, None]; out = out * (1 - back) + v * back
        print('   %s: cloth of %d corners, %.1f %% torn and put back' % (s.name, len(v), bad.mean() * 100), file=open(os.environ.get('PEOPLE_LOG', os.path.join(HERE, 'humans.log')), 'a'))
        return s.clear(out, gap, over)
    def clear(s, out, gap, over):
        near = s.d(out); g = np.stack([(s.d(out + np.eye(3)[a] * .002) - near) / .002 for a in range(3)], 1); g /= np.maximum(np.linalg.norm(g, axis=1), .2)[:, None]; out += g * np.maximum(0, gap * .9 - near)[:, None]  # Never inside the skin.
        if over:
            tree = BVHTree.FromPolygons(*over)
            for i, q in enumerate(out):
                at, n, k, dist = tree.find_nearest(Vector(q)); n = np.array(n); side = (q - np.array(at)) @ n
                if dist < .06 and side < .008: out[i] = q + n * (.008 - side)
        return out
    def garment(s, name, f, box, cutaway, tris, pin, legs=None, vox=.011, frames=36, stiff=1.0, hem=.004, gap=.0035, only=None, over=None, fit=None):
        """f: the outside of the cloth. cutaway(points): above 0 where it is taken away again, so that it is one open sheet."""
        vox *= max(s.H / 1.78, .8); v, F = s.surface(f, *box, vox); F = np.array([q if len(q) == 4 else (*q, q[2]) for q in F]); gone = cutaway(v) > 0; keep = (~gone[F]).any(1); F = F[keep]; rim = np.unique(F); rim = rim[gone[rim]]; start = v[rim].copy()
        for _ in range(6):  # Corners past the edge are laid on it.
            q = v[rim]; h = 1e-4; g0 = cutaway(q); gr = np.stack([(cutaway(q + np.eye(3)[a] * h) - g0) / h for a in range(3)], 1); v[rim] = q - gr * (np.maximum(g0, -1) / np.maximum((gr ** 2).sum(1), 1e-6))[:, None].clip(-.02, .02)
        go = v[rim] - start; far = np.linalg.norm(go, axis=1); v[rim] = start + go * np.minimum(1, 2.6 * vox / np.maximum(far, 1e-9))[:, None]
        used = np.unique(F); new = np.zeros(len(v), int); new[used] = np.arange(len(used)); v, F = v[used], new[F]; F = [tuple(dict.fromkeys(q)) for q in F]; e_ = np.array(sorted({(min(a, b), max(a, b)) for q in F for a, b in zip(q, q[1:] + q[:1])})); many = {}
        for q in F:
            for a, b in zip(q, q[1:] + q[:1]): k = (min(a, b), max(a, b)); many[k] = many.get(k, 0) + 1
        edge = np.array([many[tuple(k)] == 1 for k in e_]); on = np.zeros(len(v), bool); on[e_[edge].ravel()] = True
        def even(v, times, share=.5):
            """Evens out the squares: the inside by all neighbours, an edge only along itself."""
            for _ in range(times):
                t, n = np.zeros_like(v), np.zeros(len(v))
                for use, who in ((~edge, ~on), (edge, on)):
                    E_ = e_[use] if use is edge else e_
                    for a, b in ((0, 1), (1, 0)): k = who[E_[:, a]]; np.add.at(t, E_[k, a], v[E_[k, b]]); np.add.at(n, E_[k, a], 1)
                v = v + (t / np.maximum(n, 1)[:, None] - v) * share * (n > 0)[:, None]
            return v
        v = even(v, 6)
        if FAST: v = s.clear(v, gap, over); frames = 0
        if frames: v = s.drop(v, F, pin(v), frames, stiff, gap, over)
        elif over: v = s.clear(v, gap, over)
        v = even(v, 2, .35)
        if fit: v = fit(v)
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(x) for x in v], [], F); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active = o
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); parts = []; seen = set()  # Loose crumbs go.
        for q in bm.verts:
            if q in seen: continue
            part, todo = [], [q]; seen.add(q)
            while todo:
                x = todo.pop(); part.append(x)
                for e in x.link_edges:
                    y = e.other_vert(x)
                    if y not in seen: seen.add(y); todo.append(y)
            parts.append(part)
        big = max(map(len, parts)); bmesh.ops.delete(bm, geom=[x for p in parts if len(p) < big * .12 for x in p], context='VERTS')
        rim = [e for e in bm.edges if e.is_boundary]; bm.normal_update(); inward = {x: x.co - x.normal * hem + Vector((0, 0, 0)) for e in rim for x in e.verts}; r = bmesh.ops.extrude_edge_only(bm, edges=rim); back = {}
        for x in r['geom']:
            if isinstance(x, bmesh.types.BMVert): near = min((e.other_vert(x) for e in x.link_edges if e.other_vert(x) in inward), key=lambda y: (y.co - x.co).length, default=None); x.co = inward[near] if near else x.co
        bm.to_mesh(me); bm.free(); me.update(); me.calc_loop_triangles(); count = len(me.loop_triangles)
        if count > tris: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris / count; bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = bpy.data.meshes.new_from_object(e)
        w = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', w); w = w.reshape(-1, 3); Fs = [tuple(p.vertices) for p in me.polygons]; bpy.data.objects.remove(o)
        return s.add(name, w, Fs, *(only(w) if only else (s.names, s.near_weights(w, legs))), None, .8)

    def lift(s, name, under, gap, low=0.0, round_=False):
        """Moves a finished piece outwards until it lies over another one. round_: straight away from the middle of the body, so that folds of the lower piece do not matter."""
        o = next(m[0] for m in s.made if m[0].name == name); tree = BVHTree.FromPolygons(*under); v = np.array([x.co for x in o.data.vertices]); go = np.zeros_like(v); E_ = np.array([e.vertices for e in o.data.edges])
        for i, q in enumerate(v):
            if q[2] < low: continue
            if round_:
                r = Vector((q[0], q[1] - s.bones['hips'][0][1], 0)).normalized(); hit = tree.ray_cast(Vector(q) + r * .06, -r, .06 + gap)
                if hit[0]: go[i] = np.array(r) * (.06 + gap - hit[3])
                continue
            at, n, k, dist = tree.find_nearest(Vector(q)); n = np.array(n) * (1 if n.dot(s.tree.find_nearest(at)[1]) >= 0 else -1); side = (q - np.array(at)) @ n  # Seams are folded inwards; out is always away from the body.
            if dist < .045 and side < gap: go[i] = n * (gap - side)
        need = np.linalg.norm(go, axis=1)
        for _ in range(4):  # The cloth round it comes along a little.
            t, c = np.zeros_like(go), np.zeros(len(go))
            for a, b in ((0, 1), (1, 0)): np.add.at(t, E_[:, a], go[E_[:, b]]); np.add.at(c, E_[:, a], 1)
            t /= np.maximum(c, 1)[:, None]; more = np.linalg.norm(t, axis=1) > np.linalg.norm(go, axis=1); go[more] = t[more]
        o.data.vertices.foreach_set('co', (v + go).astype(np.float32).ravel()); o.data.update()
    def make_clothes(s):
        H = s.H; u = H / 1.78; s.field(); s.measure(); arm_len = (s.wr - s.sj) @ s.arm; legs = s.body_weights(.055); gz = s.girth
        flip = lambda p: np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1); along = lambda p: (flip(p) - s.sj) @ s.arm; box = lambda z0, z1: ((-s.wr[0] - .10 * u, -.34 * u, z0), (s.wr[0] + .10 * u, .32 * u, z1))
        nz, hd = s.bones['neck'][0], s.bones['head'][0]; neckline = lambda p: s.zn + .012 * H + (p[..., 1] - nz[1]) * .42
        def hang(p, e, flare, top, low=0.0):
            """Cloth that hangs from chest and hips: a smooth hull round the body, wider below."""
            z = p[..., 2]; grow = np.clip((top - z) / top, 0, 1); hold = lambda k: np.interp(z, gz[:, 0], np.array([gz[(gz[:, 0] >= q - .001) & (gz[:, 0] < q + .34 * u), k].max() for q in gz[:, 0]]))
            a = hold(1) * .96 + e + flare * grow; f, b = hold(2) + e + flare * grow * .8, hold(3) + e * .8 + flare * grow * .8; c = (b - f) / 2; h = (f + b) / 2
            r = np.sqrt((p[..., 0] / a) ** 2 + ((p[..., 1] - c) / h) ** 2); return np.maximum((r - 1) * np.minimum(a, h) * .9, z - top)
        def sleeve(p, e, end, wide=0.0):
            q = flip(p); t = np.clip(along(p) / arm_len, 0, 1); line = np.where((t < s_el)[..., None], s.sj + (s.el - s.sj) * np.clip(t / s_el, 0, 1)[..., None], s.el + (s.wr - s.el) * np.clip((t - s_el) / (1 - s_el), 0, 1)[..., None]); r = np.interp(t, [0, s_el, .8, 1], [.043, .043, .037, .031]) * u * (.86 if s.f or s.child else 1) + e + wide * t; return np.maximum(np.linalg.norm(q - line, axis=-1) - r, along(p) - end)
        s_el = np.linalg.norm(s.el - s.sj) / arm_len
        wmax = np.array([gz[(gz[:, 0] >= q - .001) & (gz[:, 0] < q + .34 * u), 1].max() for q in gz[:, 0]])
        def side_of(p, e=0., flare=0.):
            """Above 0: beside the trunk and beside the cloth that hangs from it."""
            t = s.zs - .10 * H; return np.abs(p[..., 0]) - np.interp(p[..., 2], gz[:, 0], wmax) - e - (flare or 0) * np.clip((t - p[..., 2]) / t, 0, 1) - .014 * u
        def top(e, sleeve_e, end, wide=0., flare=None, body=True):
            """Shirt, robe or dress as one closed shape."""
            def f(p):
                d = s.d(p) - e; d = np.maximum(d, np.minimum(along(p) - end, side_of(p, e, flare)) if body else side_of(p, e)); d = smin(d, sleeve(p, sleeve_e, end, wide), .012 * u)
                h = hang(p, e + .004, flare or 0, s.zs - .10 * H); d = smin(d, h, .035 * u); return d
            return f
        off_arm = lambda v: np.linalg.norm(flip(v) - s.sj - along(v)[:, None] * s.arm, axis=1)
        neck_cut = lambda v: np.where(np.hypot(v[:, 0], v[:, 1] - nz[1]) < .115 * u, v[:, 2] - neckline(v), v[:, 2] - s.zn - .05 * H)
        def opening(hem, end, e=0., flare=0.): return lambda v: np.maximum(np.maximum(hem - v[:, 2], neck_cut(v)), np.minimum(np.minimum(along(v) - end, side_of(v, e, flare)), np.abs(v[:, 0]) - .27 * u))  # Only out at the hands, never at the back of the robe.
        def yoke(end=None):
            def w(v):
                p = np.clip((v[:, 2] - (s.zs - .012 * H)) / (.05 * H), 0, 1) * .8 + (neck_cut(v) > -.022 * u) * .2
                return p if end is None else np.maximum(p, (off_arm(v) < .12 * u) * np.clip((along(v) - end + .035 * H) / (.02 * H), 0, 1) * .9)
            return w
        shirt_hem, kurta_hem = s.hipz - .055 * H, s.hipz - .20 * H; full = arm_len - .004 * H; short = arm_len * s_el * .92; s.out = {}
        def shirtlike(name, hem, e, sl, end, tris, wide=.0, flare=.0, legs=None, stiff=1.0, cuff=False, gap=.009, more=None, frames=36, over=None):
            c = opening(hem, end, e, flare); o = s.garment(name, top(e, sl, end, wide, flare, sl > 0), box(hem - .03, s.zn + .08 * H), c if more is None else (lambda v: np.maximum(c(v), more(v))), tris, yoke(end if cuff else None), legs, stiff=stiff, gap=gap, frames=frames, over=over)
            if name in ('kurta', 'thobe', 'abaya'): s.lift(name, sheet('wool'), .007, .12 * H, True)  # They fall on the body, and are then laid over the trousers. Trousers in the simulation would catch them.
            s.out[name] = s.solid_of(o); s.sheet[name] = ([tuple(v.co) for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
        for n, spec in packs.WEAR.items():
            if n in ('shoe', 'sock', 'sneaker'): s.piece(n, spec, sides=True)
            else: s.piece(n, spec, most=2600 if n == 'suit' else None)
        def sheet(*names):
            V, F = [], []
            for o in s.made:
                if o[0].name in names: b_ = len(V); V += [tuple(v.co) for v in o[0].data.vertices]; F += [tuple(b_ + i for i in p.vertices) for p in o[0].data.polygons]
            return V, F
        # Pushed out where the piece under it would show through.
        legs_ = ('jeans', 'wool', 'suit_trousers')
        for n in legs_ + ('overalls',):
            for k in ('.L', '.R'):
                for w in ('sock', 'shoe', 'sneaker'): s.lift(n, sheet(w + k), .005, .085 * H)
        for n in ('shirt', 'jacket', 'tee', 'sweater', 'polo'):
            for k in legs_[:2]: s.lift(n, sheet(k), .007, 0, True)
        s.sheet = {'trousers': sheet('jeans', 'wool'), 'shirt': sheet('shirt')}; s.out['shirt'] = BVHTree.FromPolygons(*s.sheet['shirt'])
        # Trousers.
        waist = s.hipz + .055 * H
        def trousers(e, end):
            def f(p):
                q = flip(p); t = np.clip((s.hipz - p[..., 2]) / (s.hipz - s.ank), 0, 1); hip = s.bones['thigh.L'][0]; x = np.interp(t, [0, 1], [hip[0], s.bones['foot.L'][0][0]]); r_ = np.interp(t, [0, .10, .5, 1], [.080, .086, .070, .066]) * u * (.92 if s.child else 1) + e
                leg = np.maximum(np.hypot(q[..., 0] - x, p[..., 1] - np.interp(t, [0, .5, 1], [0, -.005, .010])) - r_, p[..., 2] - s.hipz + .02); return np.maximum(np.maximum(np.maximum(smin(s.d(p) - .005 - e * .5 - .006 * np.clip(t * 6, 0, 1), leg, .02 * u), end - .02 - p[..., 2]), p[..., 2] - waist - .02), np.abs(p[..., 0]) - .24 * u)
            return f
        belt = lambda v: np.clip((v[:, 2] - (waist - .035 * H)) / (.03 * H), 0, 1); lb = lambda z0: ((-.26 * u, -.24 * u, z0 - .05), (.26 * u, .26 * u, waist + .05)); ends = lambda z: (lambda v: np.maximum(z - v[:, 2], v[:, 2] - waist))
        s.garment('shorts', trousers(.012, s.kneez + .02 * H), lb(s.kneez), ends(s.kneez + .02 * H), 1600, belt)
        shirtlike('kurta', kurta_hem, .020 if s.f else .014, .012, full, 4200, .0, (.09 if s.f else .05) * u, legs); shirtlike('thobe', .078 * H, .015, .014, full, 5200, .0, .07 * u, legs)
        if s.f: shirtlike('abaya', .056 * H, .024, .018, arm_len + .012, 5600, .022, .10 * u, legs, .8, gap=.012)
        # Worn over a shirt.
        hole = lambda v: np.where(np.abs(v[:, 0]) > s.sj[0] * .78, .088 * u - np.linalg.norm((flip(v) - s.sj - A(.0, 0, -.045 * u)) * [.55, 1, 1], axis=1), -1); sides = lambda v: np.where(v[:, 2] > s.zs - .16 * H, np.abs(v[:, 0]) - s.sj[0] * .92, -1)
        shirtlike('vest', shirt_hem - .02 * H, .024, -.03, 9., 2000, frames=0, more=lambda v: np.maximum(np.maximum(np.maximum(np.maximum(hole(v), sides(v)), side_of(v, .024)), v[:, 2] - s.zs - (.040 if s.child else .2) * H), np.where((v[:, 1] < 0), .006 * u + .05 * u * np.clip((v[:, 2] - (s.zs - .14 * H)) / (.12 * H), 0, 1) - np.abs(v[:, 0]), -1)), over=s.sheet['shirt'])
        s.make_trims(shirt_hem, kurta_hem)
        if s.f: s.make_scarf(legs)
    def solid_of(s, o): return BVHTree.FromPolygons([v.co[:] for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
    def strip(s, name, rows, tint=None, weigh=None, close=False):
        """A band of faces between rows of points."""
        rows = [np.asarray(x) for x in rows]; n = len(rows[0]); v = np.concatenate(rows); F = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(rows) - 1) for j in range(n if close else n - 1)]; return v, F
    def join(s, name, pieces, weigh=None, tint=None, shade=.5):
        V, F, C = [], [], []
        for p in pieces: k = sum(len(x) for x in V); V.append(p[0]); F += [tuple(i + k for i in q) for q in p[1]]; C.append(np.ones((len(p[0]), 3)) * (p[2] if len(p) > 2 else 1))
        v = np.concatenate(V); o = s.add(name, v, F, *(weigh(v) if weigh else (s.names, s.near_weights(v))), np.concatenate(C), shade)
        if name.startswith(('hair', 'beard')):  # Whole numbers name a lock, the rest is the place across it; below 0 is a skin of hair and how dense it is.
            uv = np.concatenate([p[3] if len(p) > 3 else np.tile([-2., 0.], (len(p[0]), 1)) for p in pieces]); ix = np.empty(len(o.data.loops), int); o.data.loops.foreach_get('vertex_index', ix); o.data.uv_layers.new(name='UVMap').data.foreach_set('uv', uv[ix].astype(np.float32).ravel())
        return o
    def ring_at(s, tree, z, lift, n=56, tilt=0.0, mid=0.0, y0=0.0):
        out = []
        for j in range(n):
            a = math.tau * j / n; w = Vector((math.sin(a), -math.cos(a), 0)); zz = z - tilt * math.cos(a); h = tree.ray_cast(Vector((mid, y0, zz)), w); out.append(np.array(h[0]) + np.array(w) * lift if h[0] else np.array([mid, y0, zz]) + np.array(w) * .07)
        return np.array(out)
    def make_trims(s, shirt_hem, kurta_hem):
        H, u = s.H, s.H / 1.78; ny = s.bones['neck'][0][1]; tree = BVHTree.FromPolygons([tuple(x) for x in s.v], s.tri); zc = s.zs - .11 * H
        def collar(cloth, fold):
            base_ = s.ring_at(tree, s.zn + .012 * H, .005 * u, 48, .024 * u, 0, ny); d = base_ - A(0, ny, 0) * [0, 1, 0]; o = np.stack([d[:, 0], d[:, 1], d[:, 2] * 0], 1); o /= np.linalg.norm(o, axis=1)[:, None]; front = np.clip(-o[:, 1], 0, 1)[:, None] ** 6; up = A(0, 0, 1)
            rows = [base_ + o * .004 - up * .014 * u, base_ + o * .003 + up * .006 * u, base_ - o * .001 + up * .017 * u]
            if fold: rows += [base_ + o * .002 + up * .020 * u, base_ + o * .007 * u + up * .017 * u, base_ + o * .015 * u - up * (.004 + .018 * front) * u]
            v, F = s.strip('', rows, close=True); keep = np.abs(v[:, 0]) > (.0025 if fold else .0) * u; n = len(base_); F = [q for q in F if not (max(q) >= n * 3 and all(abs(v[i][0]) < .014 * u and v[i][1] < ny for i in q))]; return v, F
        def placket(name, low, wide=.014):
            t = s.out[name]; zz = np.linspace(s.zn + .002 * H, low, 26); rows = [];
            for x in (-wide, -wide * .96, wide * .96, wide):
                row = []
                for z in zz:
                    h = t.ray_cast(Vector((x * u, -1, z)), Vector((0, 1, 0))); row.append(np.array(h[0]) + A(0, -.0028 if abs(x) < wide else .001, 0) if h[0] else (row[-1] + A(0, 0, -.01) if row else A(x * u, ny - .06 * u, z)))
                rows.append(row)
            out = [s.strip('', rows)]
            for z in np.arange(s.zn - .035 * H, low + .01, -.052 * H):
                h = t.ray_cast(Vector((0, -1, z)), Vector((0, 1, 0)))
                if h[0]: c = np.array(h[0]) + A(0, -.0045, 0); ring = np.array([c + A(math.cos(a), 0, math.sin(a)) * .0055 * u for a in np.linspace(0, math.tau, 9)[:-1]]); out.append((np.concatenate([ring, ring + A(0, .003, 0), [c]]), [(i, (i + 1) % 8, 16) for i in range(8)] + [(i, i + 8, (i + 1) % 8 + 8, (i + 1) % 8) for i in range(8)], A(.62, .58, .52)))
            return out
        s.join('thobe_trim', [collar('thobe', False)] + placket('thobe', zc - .07 * H)); s.join('kurta_trim', [collar('kurta', False)] + placket('kurta', zc - .06 * H))
        t = s.out['vest']; bands = []
        for z in (s.hipz + .055 * H, s.zs - .155 * H):
            v, F = s.strip('', [s.ring_at(t, z + d, .003, 64) for d in (-.022 * u, .022 * u)], close=True); F = [q for q in F if not all(abs(v[i][0]) < .02 * u and v[i][1] < 0 for i in q)]; bands.append((v, F))
        s.join('vest_trim', bands)
        # Apron: a sheet on the front, a strap round the neck and one round the waist.
        t = s.out['shirt']; zw, zt = s.hipz + .09 * H, s.zs - .055 * H; rows = []; zz = np.linspace(kurta_hem, zt, 22)
        for z in zz:
            w = np.interp(z, [kurta_hem, zw, zw + .02 * H, zt], [.20, .185, .165, .085]) * u; row = []
            for x in np.linspace(-1, 1, 15):
                h = t.ray_cast(Vector((x * w, -1, max(z, shirt_hem + .015))), Vector((0, 1, 0))); y = (h[0][1] if h[0] else .0) - .008; row.append(A(x * w, y - .010 * u * np.clip((s.hipz - z) / (.15 * H), 0, 1) + .006 * u * math.sin(x * 9) * np.clip((s.hipz - z) / (.2 * H), 0, 1), z))
            rows.append(row)
        belt = s.strip('', [s.ring_at(t, zw + d, .009, 56) for d in (-.010 * u, .010 * u)], close=True); pocket = [[A(q[0], q[1] - .005, q[2]) for q in row[4:11]] for row in rows[8:12]]
        straps = []
        for m in (-1, 1):
            pts = []; 
            for a in np.linspace(0, 1, 10):
                x, y = m * u * (.080 - .020 * a), np.interp(a, [0, 1], [-.10, .06]) * u; h = t.ray_cast(Vector((x, y, s.zn + .3)), Vector((0, 0, -1))); pts.append(np.array(h[0]) + A(0, -.004, .006) if h[0] else A(x, y, s.zs))
            pts[0] = rows[-1][0 if m < 0 else -1]; straps.append(s.strip('', [[q + A(-.009 * u, 0, 0) for q in pts], [q + A(.009 * u, 0, 0) for q in pts]]))
        s.join('apron', [s.strip('', rows), (*s.strip('', pocket), .93), belt] + straps)
        # Bag on the back.
        t = s.out['shirt']; z0 = s.zs - .17 * H; yb = max(t.ray_cast(Vector((x, 1, z0 + dz)), Vector((0, -1, 0)))[0][1] for x in (-.06, 0, .06) for dz in (-.08, 0, .08))
        def bag(p):
            q = (p - A(0, yb + .065 * u, z0)) / u; b = np.linalg.norm(np.maximum(np.abs(q) - A(.115, .035, .165), 0), axis=-1) - .028; pk = np.linalg.norm(np.maximum(np.abs(q - A(0, .062, -.065)) - A(.080, .012, .065), 0), axis=-1) - .016; pk = np.maximum(pk, -(np.abs(q[..., 2] + .015) - .0025)); return smin(b, pk, .008) * u
        v, F = s.surface(bag, (-.17 * u, yb - .03, z0 - .22 * u), (.17 * u, yb + .18 * u, z0 + .22 * u), .0085 * u); parts = [(v, F)]
        for m in (-1, 1):
            pts = []
            for a in np.linspace(0, 1, 18):
                x = m * u * np.interp(a, [0, .5, 1], [.075, .098, .125]); 
                if a < .45: h = t.ray_cast(Vector((x, -.02 * u + .10 * u * (1 - a / .45), s.zn + .3)), Vector((0, 0, -1)))
                else: h = t.ray_cast(Vector((x, -1, np.interp(a, [.45, 1], [s.zs + .00 * H, z0 - .11 * u]))), Vector((0, 1, 0)))
                if h[0]: pts.append(np.array(h[0]) + np.array(h[1]) * .006)
            pts = [A(m * .07 * u, yb + .05 * u, z0 + .15 * u)] + pts + [A(m * .13 * u, yb + .03 * u, z0 - .13 * u)]; pts = np.array(pts); parts.append(s.strip('', [pts + A(-.021 * u, 0, 0), pts + A(-.019 * u, 0, 0) + A(0, -.005, .004), pts + A(.019 * u, 0, 0) + A(0, -.005, .004), pts + A(.021 * u, 0, 0)]))
        s.join('bag', parts, lambda v: (['chest', 'spine'], np.stack([step(z0 - .16 * u, z0 + .05 * u, v[:, 2]) * .7 + .3, 1 - (step(z0 - .16 * u, z0 + .05 * u, v[:, 2]) * .7 + .3)], 1)), None, .8)
        if s.name == 'elder_m':
            c = s.hand(.62, .0, .10); tube = lambda a, b, ra, rb, n=10: s.strip('', [[a + (b - a) * t_ + A(math.cos(w), math.sin(w), 0) * (ra + (rb - ra) * t_) for w in np.linspace(0, math.tau, n + 1)[:-1]] for t_ in (0, .5, 1)], close=True); hook = [c + A(0, math.sin(a) * .045 - .045, math.cos(a) * .045 - .02) for a in np.linspace(0, math.pi * .9, 9)]; low = A(c[0] + .02, c[1], .0)
            pts = [low, c + A(0, 0, -.02)] + [c + A(0, -.045 + .045 * math.cos(a), -.02 + .045 * math.sin(a)) for a in np.linspace(.3, math.pi, 8)]; rows = []
            for i, q in enumerate(pts):
                d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d = d / np.linalg.norm(d); x = A(1, 0, 0); y = np.cross(d, x); y /= np.linalg.norm(y); rows.append([q + (x * math.cos(w) + y * math.sin(w)) * (.009 + .002 * min(i, 1)) for w in np.linspace(0, math.tau, 11)[:-1]])
            s.join('stick', [s.strip('', rows, close=True)], lambda v: (['hand.L'], np.ones((len(v), 1))))
    def make_scarf(s, legs):
        """A headscarf: close round the face, over the neck, shoulders and chest."""
        H, u, hh = s.H, s.H / 1.78, s.hh; e = s.eyes(s.v); face = A(0, e[1], e[2] - .028 * hh / .235); ears = s.v[:BODY][mask('ears')[:BODY] > .5]; ey = ears[:, 1].mean()
        def f(p):
            q = p - s.head; head = np.maximum(s.d(p) - (.0075 + .012 * step(ey - .055 * u, ey + .01 * u, p[..., 1])) * u, s.zn - .02 * H - p[..., 2]); chin = ell(p, face + A(0, .066, -.080 * hh / .235), (.056 * u, .056 * u, .036 * u)); neck = cap(p, A(0, s.bones['neck'][0][1] - .004, s.zs + .004 * H), A(0, ey - .014 * u, face[2] - .070 * hh / .235), .128 * u, .058 * u)
            over = np.maximum(s.d(p) - .052 * u, (s.zs - .20 * H) - p[..., 2]); over = np.maximum(np.maximum(over, np.abs(p[..., 0]) - s.sj[0] - .05 * u), p[..., 2] - s.zn + .01 * H);  # Only the shoulders, never the head.
            x_ = np.abs(p[..., 0]); fold = .0038 * u * np.sin(92 / u * p[..., 2] + 34 / u * x_ + 1.4 * np.sin(23 / u * p[..., 0])) * step(face[2] - .03 * u, face[2] - .09 * u, p[..., 2])  # It lies in slanted folds from the chin down.
            return smin(smin(smin(head, chin, .012), neck, .03), over, .05 * u) + fold
        low = lambda v: s.zs - .160 * H + .120 * H * np.clip(np.abs(v[:, 0]) / s.sj[0], 0, 1.5) ** 2 + .35 * H * np.clip(np.abs(v[:, 0]) / s.sj[0] - .8, 0, 1) ** 2 + .02 * H * np.clip(v[:, 1] / .1, 0, 1)
        oval = lambda v: np.where(v[:, 1] < ey - .012 * u, (1 - np.sqrt((v[:, 0] / (.063 * hh / .235)) ** 2 + ((v[:, 2] - face[2]) / (.088 * hh / .235)) ** 2)) * .06, -1)
        def fit(v):
            g0 = s.d(v); g = np.stack([(s.d(v + np.eye(3)[a] * .002) - g0) / .002 for a in range(3)], 1); g /= np.maximum(np.linalg.norm(g, axis=1), .3)[:, None]; w_ = step(-.030, -.003, oval(v)); return v - g * ((g0 - .0035 * u) * w_)[:, None]
        pin = lambda v: np.maximum(np.clip(1 - np.abs(oval(v)) / .012, 0, 1) * (v[:, 1] < ey) * .95, np.clip((v[:, 2] - e[2]) / (.04 * u), 0, 1) * .9)
        def w(v):
            W = s.near_weights(v); t = step(s.zn - .005 * H, s.zn + .045 * H, v[:, 2])[:, None]; h = np.zeros_like(W); h[:, s.i['head']] = 1; W[:, s.i['chest']] += W[:, s.i['neck']] * .5; W[:, s.i['neck']] *= .5; return s.names, W * (1 - t) + h * t
        s.garment('scarf', f, ((-s.sj[0] - .12 * u, -.34 * u, s.zs - .22 * H), (s.sj[0] + .12 * u, .30 * u, H + .06)), lambda v: np.maximum(low(v) - v[:, 2], oval(v)), 4600, pin, None, .0095, 30, .7, .005, .008, w, s.sheet['abaya'], fit); s.lift('scarf', s.sheet['abaya'], .007)

    # --- Hair: a cap that follows the skull, and locks that lie on it ----------------
    def make_hair(s):
        hh, u = s.hh, s.hh / .235; v = s.v; e = s.eyes(v); body = np.arange(len(v)) < BODY; facem = smooth(np.clip(mask('face') * 1.2, 0, 1), .5, 2); ears = smooth(mask('ears'), .5, 1); lips = smooth(mask('lips'), .5, 1); q = v - A(0, 0, 0); ear = v[:BODY][mask('ears')[:BODY] > .5]; ez, eyy, ex = ear[:, 2].mean(), ear[:, 1].mean(), np.abs(ear[:, 0]).max(); mouth = v[base.joints['joint-mouth']].mean(0); lipz = v[mask('lips') > .5][:, 2]; up_lip, lo_lip = lipz.max(), lipz.min(); chin = s.H - hh; ax = np.abs(v[:, 0]); normal = s.normals(v); crown = A(0, s.head[1] + .035 * u, s.H - .004)
        back_line = np.interp(v[:, 1], [eyy - .02 * u, eyy + .03 * u, eyy + .08 * u], [ez + .012 * u, ez - .030 * u, ez - .048 * u]); fore = s.H - .062 * u + .75 * np.clip(ax - .032 * u, 0, 1)*-1 - .10 * np.clip(v[:, 1] - e[1], 0, 1)
        front = np.where(v[:, 1] < eyy - .015 * u, v[:, 2] - fore - np.clip(v[:, 1] - e[1] - .035 * u, 0, .08) * -1.2, v[:, 2] - back_line); burn = np.where((np.abs(v[:, 1] - (eyy - .024 * u)) < .011 * u), v[:, 2] - (ez - .004 * u), -1); side = np.where((v[:, 1] > e[1] + .062 * u) & (v[:, 1] < eyy), v[:, 2] - (ez + .018 * u), -1); scalp = np.maximum(np.maximum(front, burn), side)
        scalp = np.where(body & (ears < .35) & (s.share('head', 'neck') > .6) & (ax < ex + .01), scalp, -1); cover = np.clip(scalp / (.010 * u) + .15, 0, 1); cover = smooth(cover, .5, 1) * (ears < .35)
        thinning = np.clip(((v[:, 2] - (ez + .035 * u)) / (.03 * u)), 0, 1); only = lambda w: (['head'], np.ones((len(w), 1)))
        line = np.interp(ax, [0, .020 * u, .034 * u, .055 * u, ex], [up_lip + .013 * u, up_lip + .010 * u, lo_lip + .012 * u, mouth[2] + .012 * u, ez + .004 * u]); bz = np.minimum(line - v[:, 2], (v[:, 2] - (chin - .030 * u + .35 * np.clip(v[:, 1] - e[1] - .02, 0, 1))) * 1.0); beard = np.where(body & (v[:, 1] < eyy - .010 * u) & (lips < .25) & (s.share('head', 'jaw', 'neck') > .6) & (mask('inside-mouth') < .2), np.clip(bz / (.009 * u) + .1, 0, 1), 0); beard = beard * (1 - .75 * ((ax > .017 * u) & (ax < .026 * u) & (v[:, 2] > lo_lip - .012 * u) & (v[:, 2] < lo_lip))); beard = smooth(beard, .4, 1) * (lips < .3) * (1 - .62 * step(mouth[2] - .004 * u, ez + .01 * u, v[:, 2]))
        def flow(p, n, where):
            """Which way hair lies."""
            if where == 'back': w = A(p[0] * 1.5, 1, .25 if p[1] < crown[1] else -.6)
            elif where == 'beard': w = A(np.sign(p[0]) * .15, -.05, -1)
            elif where == 'side': w = A(1.0 if p[2] > ez + .07 * u else np.sign(p[0]) * .2, .55, -.15 if p[2] > ez + .07 * u else -1)
            else: w = p - crown; w = w / (np.linalg.norm(w) + 1e-6) + (A(.9, .55, 0) if p[1] < crown[1] and p[2] > ez + .06 * u else A(0, .5, -.4))
            w = w - n * (w @ n); return w / (np.linalg.norm(w) + 1e-9)
        sub = lambda name, m, thick, bump, tone: s.shell(name, v, normal, m, thick, bump, tone)
        def hair(name, m, thick, many, long, wide, where='top', lift=.35, curl=0.0, bump=.002, extra=(), seed=1, weigh=only, full_=1.0):
            rng = np.random.default_rng(seed); parts = []
            for lift_, dense, tone in ((.45, 1.5, .55), (1.0, .75, .80)):  # Two skins of short hair; the shader opens them up into single hairs.
                cap_v, cap_f, cm = s.shell(v, normal, m, thick * lift_ * u, bump * lift_ * u)
                if len(cap_f): parts.append((cap_v, cap_f, tone, np.stack([-1 - np.clip(cm * dense * full_, 0, 1), cm * 0], 1))); F = np.array([t for t in s.tri if m[t].min() > .25]); area = np.linalg.norm(np.cross(v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]]), axis=1); pick = rng.choice(len(F), many, p=area / area.sum()); V, Q, C, U = [], [], [], []
            for num, k in enumerate(pick):
                b = rng.dirichlet((1, 1, 1)); t = F[k]; p = b @ v[t]; n = b @ normal[t]; n /= np.linalg.norm(n); c = b @ m[t]; w = flow(p, n, where); a = rng.normal(0, .28 + curl); x = np.cross(n, w); w = w * math.cos(a) + x * math.sin(a); x = np.cross(n, w); l = long * u * rng.uniform(.6, 1.15) * (.45 + .55 * c); l = min(l, max(.004 * u, (p[2] - up_lip) * 1.0)) if where == 'beard' and p[2] > up_lip and abs(p[0]) < .030 * u else l; wd = wide * 1.7 * u * rng.uniform(.6, 1.2); r_ = p + n * thick * u * c * .55; k0 = len(V); tone = rng.uniform(.62, 1.12); bend = rng.uniform(.5, 1.2) * l / (.105 * u)
                for i, (t_, ww) in enumerate(((0, .7), (.35, 1), (.7, .8), (1, .12))):
                    twist = curl * 3.0 * t_ ; o = r_ + w * l * (math.sin(bend * t_) / bend if bend > .05 else t_) + n * (lift * l * t_ * (1 - t_ * .75) - l * (1 - math.cos(bend * t_)) / max(bend, .05)) + x * math.sin(twist * 2) * curl * l * .4; V += [o - x * wd * ww / 2, o + x * wd * ww / 2 + n * wd * .12]; C += [A(1, 1, 1) * tone * (.70 + .30 * t_)] * 2; U += [(num + 1, 1 - t_), (num + 1.999, 1 - t_)]
                Q += [(k0 + 2 * i, k0 + 2 * i + 1, k0 + 2 * i + 3, k0 + 2 * i + 2) for i in range(3)]
            parts.append((np.array(V), Q, np.array(C), np.array(U))); s.join(name, parts + list(extra), weigh, None, .45)
        for n, spec in packs.HEAD.items():
            if n.startswith('hair') or n == 'cap' or (n.startswith('beard') and not s.f and not s.child): s.piece(n, spec, True, .35, None if n in ('hair_ponytail01', 'hair_braid01', 'hair_long01', 'hair_bob01') or n.startswith('beard') else lambda k, v: only(v))
            elif n.startswith('glasses'): s.piece(n, spec, True, 0, lambda k, v: only(v))
        if not s.f and not s.child:
            jw = s.W[:, s.i['jaw']]
            def bw(w):
                out = np.zeros((len(w), 2)); 
                for i, p in enumerate(w): at, n, k, d = s.tree.find_nearest(Vector(p)); out[i, 1] = np.clip(jw[s.tri[k]].mean() + .25 * (p[2] < chin + .01), 0, 1)
                out[:, 0] = 1 - out[:, 1]; return ['head', 'jaw'], out
            low = np.clip((lo_lip - v[:, 2]) / (.03 * u), 0, 1); hair('beard_stubble', beard, .0011, 200, .005, .0016, 'beard', bump=.0001, weigh=bw, full_=.30); hair('beard_short', beard, .0025, 850, .008, .0022, 'beard', .15, bump=.0003, weigh=bw, full_=.7); hair('beard_full', beard, .006, 950, .020, .0036, 'beard', .2, .1, .0012, weigh=bw)
        # Headwear on this skull.
        ring = v[body & (np.abs(v[:, 2] - (s.H - .075 * u)) < .008 * u)]; w0, y0, y1 = np.abs(ring[:, 0]).max(), ring[:, 1].min(), ring[:, 1].max(); c = A(0, (y0 + y1) / 2, 0); hz = s.H - .070 * u; d2 = (y1 - y0) / 2
        def rest(v, by=.0075):
            v = np.array(v, float); c_ = A(0, c[1], hz); w_ = v - c_; w_[:, 2] = np.maximum(w_[:, 2] - .035 * u, 0); w_ /= np.linalg.norm(w_, axis=1)[:, None]
            for _ in range(3): v += w_ * np.maximum(0, by * u - s.d(v))[:, None]
            return v
        def hat(name, rows, tris=None, extra=(), n=44): crown_, F_ = s.strip('', [[A(math.sin(a) * (w0 + o), c[1] - math.cos(a) * (d2 + o), z + ti * math.cos(a)) for a in np.linspace(0, math.tau, n + 1)[:-1]] for o, z, ti in rows], close=True); s.join(name, [(rest(crown_), F_)] + list(extra), only, None, .4)
        t = .012 * u; hat('kufi', [(.003 * u, hz, t), (.006 * u, hz - .002 * u, t), (.0075 * u, hz + .004 * u, t), (.0065 * u, hz + .012 * u, t), (.0075 * u, hz + .015 * u, t), (.006 * u, hz + .034 * u, t * .7), (-.001 * u, hz + .052 * u, t * .4), (-.014 * u, hz + .067 * u, t * .1), (-.036 * u, hz + .077 * u, 0), (-w0 + .001, hz + .081 * u, 0)])
        def turban(p):
            x, y, z = p[..., 0], p[..., 1] - c[1], p[..., 2]; r_ = np.maximum(s.d(p) - .010 * u, hz + .002 * u - .16 * y - z)
            for i in range(6):
                ti = (.14 + .03 * i) * (1 if i % 2 else -1); zz = hz + (.010 + .0118 * i) * u + ti * x - .16 * y; R = (1.02, 1.10, 1.13, 1.05, .84, .50)[i]; r_ = smin(r_, np.sqrt((np.sqrt((x / (w0 + .004 * u)) ** 2 + (y / (d2 + .004 * u)) ** 2) - R) ** 2 * (w0 * d2) + (z - zz) ** 2) - .0175 * u, .003 * u)
            return r_
        tv, tf = s.surface(turban, (-w0 - .06 * u, y0 - .07 * u, hz - .06 * u), (w0 + .06 * u, y1 + .07 * u, s.H + .05 * u), .0065 * u); s.join('turban', [(tv, tf)], only, None, .8)
    def normals(s, v):
        t = np.array(s.tri); n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); out = np.zeros_like(v)
        for k in range(3): np.add.at(out, t[:, k], n)
        return out / np.maximum(np.linalg.norm(out, axis=1)[:, None], 1e-12)
    def shell(s, v, normal, m, thick, bump):
        """The skin of an area, lifted. It thins out and sinks in at the edge."""
        faces = [f for f, g in zip(base.faces, base.group) if g == 'body' and max(m[i] for i in f) > .06]
        if not faces: return np.zeros((0, 3)), [], np.zeros(0)
        used = np.array(sorted({i for f in faces for i in f})); new = {o: n for n, o in enumerate(used)}; p = v[used]; rough = np.sin(p[:, 0] * 420) * np.sin(p[:, 1] * 390 + 1) * np.sin(p[:, 2] * 410 + 2); return p + normal[used] * ((thick + bump * rough) * step(.05, .6, m[used]) + .0009)[:, None], [[new[i] for i in f] for f in faces], m[used]
    # --- Finish ------------------------------------------------------------------
    def shade_all(s):
        """Soft shadows in ears, between fingers and under folds, painted once."""
        rng = np.random.default_rng(1); d = rng.normal(size=(40, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
        for o, names, W, tint, shade in s.made:
            me = o.data; v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3); n = np.empty_like(v).ravel(); me.vertices.foreach_get('normal', n); n = n.reshape(-1, 3); c = np.ones(len(v))
            if shade:
                tree = BVHTree.FromPolygons([tuple(x) for x in v], [tuple(p.vertices) for p in me.polygons]); reach = .10
                for i in range(len(v)):
                    w = d @ n[i]; up = np.nonzero(w > .08)[0]; at = Vector(v[i] + n[i] * .0012); hit = 0.0
                    for j in up:
                        h = tree.ray_cast(at, Vector(d[j]), reach)
                        if h[0]: hit += w[j] * (1 - h[3] / reach * .6)
                    c[i] = 1 - shade * hit / w[up].sum()
            col = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); rgba = np.ones((len(v), 4), np.float32); warm = c[:, None] ** np.array([.85, 1.1, 1.15]) if o.name.startswith(('head', 'hand', 'foot', 'arm', 'calf')) else c[:, None]; rgba[:, :3] = tint * warm; col.data.foreach_set('color', rgba.ravel()); me.color_attributes.active_color = col
    def follow(s):
        """Hair, beards, glasses and scarves get the shape of each other face as a shape key."""
        tri = np.array(s.tri); trees = {}
        for o, *_ in s.made:
            if o.data.shape_keys or not o.name.startswith(('beard', 'scarf', 'kufi', 'turban')): continue
            v = np.array([q.co[:] for q in o.data.vertices]); T = np.empty((len(v), 3), int); B = np.empty((len(v), 3))
            for i, q in enumerate(v): at, n, k, d = s.tree.find_nearest(Vector(q)); T[i] = tri[k]; w = 1 / (np.linalg.norm(s.v[tri[k]] - np.array(at), axis=1) + 1e-4); B[i] = w / w.sum()
            o.shape_key_add(name='Basis'); was = np.empty(len(v))
            for i, q in enumerate(v): at, n, k, d = s.tree.find_nearest(Vector(q)); was[i] = (q - np.array(at)) @ np.array(n)
            for f in 'bcdef':
                go = ((smooth(s.bodies[f] - s.v, .5, 2))[T] * B[..., None]).sum(1); go[:, 0] *= not o.name.startswith('glasses'); new = v + go
                if not o.name.startswith('glasses'):
                    if f not in trees: trees[f] = BVHTree.FromPolygons([tuple(x) for x in s.bodies[f]], s.tri)
                    for i, q in enumerate(new):
                        at, n, k, d = trees[f].find_nearest(Vector(q)); n = np.array(n); lack = min(was[i], .012) - (q - np.array(at)) @ n
                        if lack > 0 and was[i] > -.002 and d < .03: new[i] = q + n * lack
                o.shape_key_add(name=f).data.foreach_set('co', new.ravel())
    def finish(s):
        s.follow(); rig = s.rig(); total = 0
        for o, *_ in s.made:  # What we make ourselves gets woven cloth, laid on from the side it faces, one picture for 30 cm.
            if o.data.uv_layers: continue
            q = []
            for p in o.data.polygons:
                n = [abs(x) for x in p.normal]; a = (0, 1) if n[2] > .8 else ((1, 2) if n[0] > n[1] else (0, 2)); q.append([(o.data.vertices[i].co[a[0]] / .3, o.data.vertices[i].co[a[1]] / .3) for i in p.vertices])
            s.paint(o, q)
        for o, names, W, tint, shade in s.made:
            W = W.copy(); order = np.argsort(-W, 1)
            if W.shape[1] > 4: np.put_along_axis(W, order[:, 4:], 0, 1)
            W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
            for j, n in enumerate(names):
                ix = np.nonzero(W[:, j] > .004)[0]
                if len(ix) == 0: continue
                g = o.vertex_groups.new(name=n)
                for i in ix: g.add([int(i)], float(W[i, j]), 'REPLACE')
            o.parent = rig; o.modifiers.new('rig', 'ARMATURE').object = rig; o.data.calc_loop_triangles(); total += len(o.data.loop_triangles)
        return total
    def build(s, out=OUT):
        t = time.time(); s.make_skin(); s.make_face(); s.make_clothes(); s.make_hair(); s.shade_all(); total = s.finish(); path = os.path.join(out, s.name + '.glb')
        for o in bpy.data.objects: o.select_set(o.type == 'ARMATURE' or any(o == m[0] for m in s.made))
        bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_animations=False, export_skins=True, export_yup=True, export_apply=False, export_def_bones=False, export_texcoords=True, export_morph=True, export_morph_normal=False, export_tangents=False, export_vertex_color='ACTIVE', export_materials='NONE')
        return '%s: %d layers, %d triangles, %.0f s' % (s.name, len(s.made), total, time.time() - t)

if __name__ == '__main__':
    log = open(os.environ.get('PEOPLE_LOG', os.path.join(HERE, 'humans.log')), 'a')
    try:
        for n in sys.argv[sys.argv.index('--') + 1:]:
            bpy.ops.wm.read_factory_settings(use_empty=True); print(Human(n).build(), file=log, flush=True)
    except Exception:
        import traceback; print(traceback.format_exc(), file=log, flush=True)
    print('END', file=log, flush=True)
