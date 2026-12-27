"""Shapes of real people from the MakeHuman base mesh (CC0), which comes with the MPFB add-on of Blender.
Only numpy: it reads the mesh and its shape targets, mixes a body, and gives the vertices in metres (X the person's left, -Y forward, Z up)."""
import os, gzip, json, glob
import numpy as np

def _data():
    for base in (os.environ.get('LOCALAPPDATA', '') + '/Packages/BlenderFoundation.Blender_*/LocalCache/Roaming/Blender Foundation/Blender/*', os.environ.get('APPDATA', '') + '/Blender Foundation/Blender/*'):
        for p in sorted(glob.glob(base + '/extensions/*/mpfb/data'), reverse=True): return p
    raise FileNotFoundError('The MPFB add-on is not installed in Blender')
DATA = _data()

HERE_ = os.path.dirname(os.path.abspath(__file__))
class Base:
    def __init__(s):
        v, uv, f, fu, group, g = [], [], [], [], [], ''
        for l in open(DATA + '/3dobjs/base.obj'):
            p = l.split()
            if not p: continue
            if p[0] == 'v': v.append([float(x) for x in p[1:4]])
            elif p[0] == 'vt': uv.append([float(x) for x in p[1:3]])
            elif p[0] == 'g': g = p[1]
            elif p[0] == 'f': q = [x.split('/') for x in p[1:]]; f.append([int(x[0]) - 1 for x in q]); fu.append([int(x[1]) - 1 for x in q]); group.append(g)
        s.v = np.array(v); s.uv = np.array(uv); s.faces = f; s.face_uv = fu; s.group = np.array(group)
        s.joints = {k: np.arange(r[0][0], r[0][1] + 1) for k, r in json.load(open(DATA + '/mesh_metadata/basemesh_vertex_groups.json')).items() if k.startswith('joint-')}
        s.weights = {k: np.array(w) for k, w in json.load(open(DATA + '/rigs/standard/weights.default.json'))['weights'].items() if w}
        b = json.load(open(DATA + '/rigs/standard/rig.default.json')); s.parents = {k: x['parent'] for k, x in b.get('bones', b).items()}
        s.cache = {}
    def target(s, name):
        if name not in s.cache:
            d = np.zeros_like(s.v)
            path = DATA + '/targets/' + name + '.target.gz'  # A few mixes are the plain body and have no file.
            if name.startswith('pack/'):  # pack/<pack>/<group>/<name>: from the MakeHuman asset packs (CC0).
                p = name.split('/'); path = os.path.join(HERE_, '..', '..', 'third_party', 'makehuman_packs', p[1], 'targets', p[2], p[3] + '.target')
            for l in (open(path) if name.startswith('pack/') else gzip.open(path, 'rt')) if os.path.exists(path) or 'proportions' not in name else ():
                p = l.split()
                if len(p) == 4 and p[0] != '#': d[int(p[0])] = [float(x) for x in p[1:]]
            s.cache[name] = d
        return s.cache[name]
    def shape(s, sex, ages, muscle=0.0, weight=0.0, race=(.34, .33, .33), ideal=.4, more={}):
        """ages: {'child': .., 'young': .., 'old': ..}; muscle and weight from -1 to 1; more: single targets with their share."""
        v = s.v.copy()
        def ways(x, what): return [(k, w) for k, w in (('average' + what, 1 - abs(x)), (('max' if x > 0 else 'min') + what, abs(x))) if w > 1e-6]
        for age, a in ages.items():
            for r, w in zip(('african', 'asian', 'caucasian'), race): v += a * w * s.target('macrodetails/%s-%s-%s' % (r, sex, age))
            for m, mw in ways(muscle, 'muscle'):
                for k, kw in ways(weight, 'weight'):
                    v += a * mw * kw * s.target('macrodetails/universal-%s-%s-%s-%s' % (sex, age, m, k))
                    if ideal: v += a * mw * kw * ideal * s.target('macrodetails/proportions/%s-%s-%s-%s-idealproportions' % (sex, age, m, k))
        for n, w in more.items():
            for t in ([n.replace('*', side) for side in 'lr'] if '*' in n else [n]): v += w * s.target(t)
        v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], -1) * .1; v[:, 2] -= v[:13380, 2].min(); return v
    def joint(s, v, name): return v[s.joints['joint-' + name]].mean(0)

# --- Onto our skeleton -------------------------------------------------------
def unit(a): return a / max(np.linalg.norm(a), 1e-9)
def frame(along, side):
    """A turned set of axes: first `along`, then the part of `side` that is square to it."""
    a = unit(along); b = unit(side - a * (side @ a)); return np.stack([a, b, np.cross(a, b)], 1)
def bone_of(b):
    """Which bone of the game a bone of MakeHuman belongs to. None: look at its parent."""
    k = b[-2:] if b[-2:] in ('.L', '.R') else ''; n = b[:-2] if k else b
    if n in ('root', 'spine05', 'pelvis'): return 'hips'
    if n in ('spine04', 'spine03'): return 'spine'
    if n in ('spine02', 'spine01', 'breast'): return 'chest'
    if n in ('clavicle', 'shoulder01'): return 'shoulder' + k
    if n.startswith('upperarm'): return 'upper_arm' + k
    if n.startswith('lowerarm'): return 'forearm' + k
    if n == 'wrist' or n.startswith('metacarpal'): return 'hand' + k
    if n.startswith('finger'): i, j = int(n[6]), int(n[8]); return ('thumb' if i == 1 else 'index' if i == 2 else 'fingers') + ('1' if j == 1 else '2') + k
    if n.startswith('upperleg'): return 'thigh' + k
    if n.startswith('lowerleg'): return 'shin' + k
    if n == 'foot': return 'foot' + k
    if n.startswith('toe'): return 'toes' + k
    if n.startswith('neck'): return 'neck'
    if n in ('head', 'jaw'): return n
    if n == 'eye': return 'eye' + k
    if n.startswith('orbicularis03'): return 'lid' + k
    if n.startswith('oculi'): return 'brow' + k

def fit(b, v, p):
    """Stands the mesh `v` straight, with the arms hanging, and gives `p` (a Person of people.py) the joints of this body.
    Nothing is squeezed: lengths and widths stay as they are in the mesh.
    Gives the places of all vertices, the names of the bones and the share each bone has in each vertex."""
    M = np.array([-1., 1, 1]); size_of = lambda a, c: np.linalg.norm(b.joint(v, a) - b.joint(v, c)); top = v[:13380, 2].max()
    raise_ = b.joint(v, 'l-ankle')[2] + size_of('l-upper-leg', 'l-knee') + size_of('l-knee', 'l-ankle') - b.joint(v, 'l-upper-leg')[2]  # Straight legs are longer than spread ones.
    grow = p.H / (top + raise_); v = v * grow; J = lambda n: b.joint(v, n); L_ = lambda a, c: np.linalg.norm(J(a) - J(c)); raise_ = p.H - v[:13380, 2].max()
    ey, oy = J('l-eye')[2], J('l-shoulder')[1] * .5 + J('l-upper-leg')[1] * .5
    p.p['hip'] = J('l-upper-leg')[0] * .92; p.ank = J('l-ankle')[2]; p.kneez = p.ank + L_('l-knee', 'l-ankle'); p.hipz = J('l-upper-leg')[2] + raise_
    p.sj = np.array([J('l-shoulder')[0] * .98, J('l-shoulder')[1] - oy, J('l-shoulder')[2] + raise_]); p.zs = p.sj[2]; p.zn = J('neck')[2] + raise_
    p.el = p.sj + p.arm * L_('l-shoulder', 'l-elbow'); p.wr = p.el + p.arm * L_('l-elbow', 'l-hand') + np.array([0, -.012, 0]) * p.H / 1.78
    p.hl = L_('l-hand', 'l-finger-3-1') + sum(L_('l-finger-3-%d' % (i + 1), 'l-finger-3-%d' % i) for i in (1, 2, 3))
    skull = v[:13380][(v[:13380, 2] > ey) & (np.abs(v[:13380, 0]) < .05 * p.H)]; chin = v[b.weights['jaw'][b.weights['jaw'][:, 1] > .5][:, 0].astype(int)][:, 2].min()
    p.hh = v[:13380, 2].max() - chin; p.head = np.array([0, skull[:, 1].mean() - oy, p.H - p.hh * .5]); p.skeleton()
    B = p.bones; T = {}
    def trunk(q):
        return q + np.array([0, -oy, raise_])
    def seg(a0, a1, b0, b1, sa=None, sb=None, thick=1.0, along=None):
        """From the piece a0-a1 of the mesh to b0-b1 of the skeleton."""
        if sa is None:
            x, y = unit(a1 - a0), unit(b1 - b0); c = np.cross(x, y); n = np.linalg.norm(c); ang = np.arctan2(n, x @ y); k = c / max(n, 1e-9); K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]]); R = np.eye(3) + np.sin(ang) * K + (1 - np.cos(ang)) * K @ K
        else: R = frame(b1 - b0, sb) @ frame(a1 - a0, sa).T
        d = unit(a1 - a0); l = np.linalg.norm(b1 - b0) / np.linalg.norm(a1 - a0) if along is None else along
        return lambda q: b0 + ((q - a0) * thick + np.outer((q - a0) @ d, d) * (l - thick)) @ R.T
    for k, m, side in (('.L', 'l', 1), ('.R', 'r', -1)):
        F = M if side < 0 else np.ones(3); j = lambda n: J(m + '-' + n); at = lambda x: x * F; fwd = np.array([0., -1, 0])
        sh, el, wr = j('shoulder'), j('elbow'), j('hand'); dsh, d_el, dwr = at(p.sj), at(p.el), at(p.wr); knuckle, thumbside = j('finger-3-1'), j('finger-2-1') - j('finger-5-1')
        shift = dsh - trunk(sh[None])[0]; far = lambda q, x0=J('l-clavicle')[0], x1=sh[0] * side: np.clip((q[:, :1] * side - x0) / (x1 - x0), 0, 1)
        T['shoulder' + k] = lambda q, shift=shift, far=far: trunk(q) + shift * far(q)
        T['upperarm01' + k] = T['upperarm02' + k] = seg(sh, el, dsh, d_el)
        plain = seg(el, wr, d_el, dwr); turned = seg(el, wr, d_el, dwr, thumbside, fwd); T['lowerarm01' + k] = lambda q, a=plain, c=turned: .65 * a(q) + .35 * c(q); T['lowerarm02' + k] = lambda q, a=plain, c=turned: .2 * a(q) + .8 * c(q)
        size = 1.0; armd = at(p.arm)
        hand = seg(wr, knuckle, dwr, dwr + armd, thumbside, fwd, size, size); T['hand' + k] = hand; palm = at(p.palm)
        for i in range(1, 6):
            q = [j('finger-%d-%d' % (i, n)) for n in (1, 2, 3, 4)]; d = [hand(q[0][None])[0]]; ways = []
            for n in range(3):
                w = hand(q[n + 1][None])[0] - hand(q[n][None])[0]; l = np.linalg.norm(w)
                if i > 1: x = unit(w); spread = x @ fwd; w = unit(armd + fwd * spread * .55 + palm * (.05 + .07 * n)) * l   # Fingers nearly straight, as the poses expect.
                d.append(d[-1] + w); T['finger%d-%d%s' % (i, n + 1, k)] = seg(q[n], q[n + 1], d[n], d[n + 1], thumbside, fwd, size, size) if i > 1 else (lambda q, h=hand: h(q))
            if i == 1: d = [hand(x[None])[0] for x in q]
            name = {1: 'thumb', 2: 'index', 4: 'fingers'}.get(i)
            if name: B[name + '1' + k] = (d[0], d[1], 'hand' + k, tuple(palm)); B[name + '2' + k] = (d[1], d[3], name + '1' + k, tuple(palm))
        up, kn, an, toe = j('upper-leg'), j('knee'), j('ankle'), j('foot-1'); dh, dk, da = (at(np.array(B[n + '.L'][0])) if side > 0 else np.array(B[n + '.R'][0]) for n in ('thigh', 'shin', 'foot'))
        T['upperleg01' + k] = T['upperleg02' + k] = seg(up, kn, dh, dk); T['lowerleg01' + k] = T['lowerleg02' + k] = seg(kn, an, dk, da)
        w = (j('foot-2') - an) * [1, 1, 0]; turn = np.arctan2(w[0], -w[1]) - side * .07; c, s_ = np.cos(-turn), np.sin(-turn); R = np.array([[c, -s_, 0], [s_, c, 0], [0, 0, 1]])
        def foot(q, an=an, da=da, R=R):
            r = (q - an) @ R.T + da; r[:, 2] = q[:, 2] * da[2] / an[2]; return r
        T['foot' + k] = foot; ball = foot(toe[None])[0]; ball[2] = .012 * p.H; B['foot' + k] = (da, ball, 'shin' + k, (0, 0, 1)); B['toes' + k] = (ball, ball + np.array([0, -.038 * p.H, 0]), 'foot' + k, (0, 0, 1))
        e = trunk(j('eye')[None])[0]; B['eye' + k] = (e, e + np.array([0, -.1 * p.hh, 0]), 'head', None); B['lid' + k] = (e, e + np.array([0, -.1, .02]) * p.hh, 'head', None)
        br = e + np.array([-side * .01, -.02, .022]); B['brow' + k] = (br, br + np.array([side * .035, .012, 0]), 'head', None)
    nk, hd = trunk(J('neck')[None])[0], trunk(J('head')[None])[0]; B['chest'] = (B['chest'][0], nk, 'spine', None); B['neck'] = (nk, hd, 'chest', None); B['head'] = (hd, np.array([0, hd[1], p.H]), 'neck', None)
    ja = trunk(J('jaw')[None])[0]; B['jaw'] = (ja, ja + np.array([0, -.36, -.30]) * p.hh, 'head', None)
    names = list(B); bones = [n for n in b.weights]
    if not hasattr(b, 'full'):
        b.full = np.zeros((len(v), len(bones)))
        for k, mh in enumerate(bones): w = b.weights[mh]; b.full[w[:, 0].astype(int), k] = w[:, 1]
    def carry(q, share):
        """Moves points of the unfitted body along with it. share: how much each bone of MakeHuman holds each point."""
        out = np.zeros_like(q); total = np.zeros(len(q)); ours_ = np.zeros((len(q), len(names)))
        for col, mh in enumerate(bones):
            ix = np.nonzero(share[:, col] > 1e-6)[0]
            if len(ix) == 0: continue
            n = mh
            while bone_of(n) is None: n = b.parents[n]
            ours = bone_of(n); t = mh
            while t not in T and bone_of(t) is None and b.parents[t]: t = b.parents[t]
            way = T.get(t) or T.get(ours) or (T['foot' + mh[-2:]] if ours.startswith('toes') else trunk); k = share[ix, col]
            out[ix] += way(q[ix]) * k[:, None]; total[ix] += k; ours_[ix, names.index(ours)] += k
        ok = total > 1e-6; out[ok] /= total[ok, None]; ours_[ok] /= total[ok, None]; out[~ok] = trunk(q[~ok]); ours_[~ok, names.index('head')] = 1
        return out, ours_
    p.carry = lambda q, share: carry(q * grow, share)
    out, share = carry(v, b.full); return out, names, share
