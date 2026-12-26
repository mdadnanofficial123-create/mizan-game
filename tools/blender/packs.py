"""Pieces of the MakeHuman asset packs (CC0) for our people: which ones we use, how they are read, cut apart and laid on any body.
The packs lie in third_party/makehuman_packs and are not in the repository; see ASSET_MANIFEST.json for where they come from.
Only numpy, so that people_textures.py can use it as well."""
import os, glob, re, json
import numpy as np
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'third_party', 'makehuman_packs')
S = 'makehuman_system_assets/'; C = S + 'clothes/'
# Picture sets. Each name is one layer of a texture array, in this order.
CLOTH = ['shirt', 'shirt_plain', 'jacket', 'tee', 'overalls', 'suit', 'sweater', 'polo', 'wool', 'shoe_brown', 'shoe_black', 'sneaker', 'weave']
HAIR = ['short01', 'short02', 'short03', 'short04', 'afro01', 'bob01', 'bob02', 'ponytail01', 'braid01', 'long01', 'viking', 'moustache', 'brows']
SKIN = [a + '_' + r + '_' + x for x in ('male', 'female') for a in ('young', 'middleage', 'old') for r in ('caucasian', 'asian', 'african')] + ['eyes']
# Layer in the game: folder, which loose parts of the mesh (None: all), picture set, picture, for whom.
WEAR = {'shirt': (C + 'male_casualsuit03', [0], 'cloth', 'shirt'), 'jeans': (C + 'male_casualsuit03', [1], 'cloth', 'shirt'), 'jacket': (C + 'male_casualsuit05', [0, 3], 'cloth', 'jacket'), 'jacket_shirt': (C + 'male_casualsuit05', [2], 'cloth', 'jacket'),
        'tee': (C + 'male_casualsuit06', [0], 'cloth', 'tee'), 'overalls': (C + 'male_worksuit01', 'rest', 'cloth', 'overalls'), 'overalls_tee': (C + 'male_worksuit01', [1], 'cloth', 'overalls'), 'suit': (C + 'male_elegantsuit01', 'dark', 'cloth', 'suit'), 'suit_shirt': (C + 'male_elegantsuit01', 'light', 'cloth', 'suit'), 'suit_trousers': (C + 'male_elegantsuit01', [1], 'cloth', 'suit'),
        'sweater': ('shirts01/clothes/toigo_fisherman_sweater', None, 'cloth', 'sweater'), 'polo': ('shirts01/clothes/namuhekam_male_polo_shirt', None, 'cloth', 'polo'), 'wool': ('pants01/clothes/toigo_wool_pants', None, 'cloth', 'wool'), 'shoe': (C + 'shoes01', [0, 1], 'cloth', 'shoe_brown'), 'sock': (C + 'shoes01', [2, 3], 'cloth', 'shoe_brown'), 'sneaker': (C + 'shoes05', [0, 1], 'cloth', 'sneaker')}
HEAD = {'hair_' + n: (S + 'hair/' + n, None, 'hair', n) for n in HAIR[:10]}
HEAD.update({'beard_long': ('bodyparts05/clothes/rehmanpolanski_beard_viking', None, 'hair', 'viking'), 'beard_moustache': ('bodyparts05/clothes/rehmanpolanski_moustache_viking', None, 'hair', 'moustache'), 'lash1': (S + 'eyelashes/eyelashes01', None, 'hair', 'brows'), 'lash4': (S + 'eyelashes/eyelashes04', None, 'hair', 'brows'),
             'eye': (S + 'eyes/low-poly', None, 'skin', 'eyes'), 'glasses1': ('glasses01/clothes/spamrakuen_tbm_glasses_frames_01', None, None, None), 'glasses2': ('glasses01/clothes/spamrakuen_sagerfrogs_glasses_01', [0, 1, 2, 5, 6], None, None), 'glasses3': ('glasses01/clothes/toigo_round_glasses_leopard', [2, 5, 6, 7, 8, 9, 10, 11, 12], None, None)})
HEAD['cap'] = ('hats01/clothes/toigo_maga_hat', None, None, None)
HEAD.update({'brow%d' % i: (S + 'eyebrows/eyebrow%03d' % i, None, 'hair', 'brows') for i in range(1, 13)})

def clean(folder):
    """Stops if a file of this piece names a licence other than CC0."""
    for f in glob.glob(os.path.join(ROOT, folder, '*.mh*')):
        t = open(f, encoding='latin1').read(2500).lower()
        if re.search(r'gpl|cc.?by|attribution', t): raise ValueError('Not clean CC0: ' + f)

def obj(folder):
    clean(folder); v, vt, f, ft = [], [], [], []
    for l in open(glob.glob(os.path.join(ROOT, folder, '*.obj'))[0], encoding='latin1'):
        p = l.split()
        if not p: continue
        if p[0] == 'v': v.append([float(x) for x in p[1:4]])
        elif p[0] == 'vt': vt.append([float(x) for x in p[1:3]])
        elif p[0] == 'f': q = [x.split('/') for x in p[1:]]; f.append([int(x[0]) - 1 for x in q]); ft.append([int(x[1]) - 1 for x in q])
    return np.array(v), np.array(vt), f, ft

def loose(faces, n):
    """The loose parts of a mesh as lists of faces, largest first."""
    top = list(range(n))
    def r(a):
        while top[a] != a: top[a] = top[top[a]]; a = top[a]
        return a
    for q in faces:
        for b in q[1:]: top[r(b)] = r(q[0])
    d = {}
    for i, q in enumerate(faces): d.setdefault(r(q[0]), []).append(i)
    return sorted(d.values(), key=len, reverse=True)

def part(folder, which):
    """Faces, picture places and used corners of the wanted loose parts."""
    v, vt, f, ft = obj(folder); c = loose(f, len(v))
    if which in ('dark', 'light'):  # The white shirt and the tie inside the suit; found by people_textures.py.
        light = set(json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'packs_parts.json')))['suit_light']); return v, vt, f, ft, sorted(i for i in c[0] if (i in light) == (which == 'light'))
    pick = range(len(c)) if which is None else ([i for i in range(len(c)) if i != 1] if which == 'rest' else which)
    return v, vt, f, ft, sorted(i for k in pick if k < len(c) for i in c[k])

def hold(folder, n):
    """How each corner hangs on three corners of the body: numbers, shares, distance, and the lengths that scale the distance."""
    ix, w, off, scale, on = [], [], [], {}, False
    for l in open(glob.glob(os.path.join(ROOT, folder, '*.mhclo'))[0], encoding='latin1'):
        p = l.split()
        if not p or p[0].startswith('#'): continue
        if p[0] in ('x_scale', 'y_scale', 'z_scale'): scale[p[0][0]] = (int(p[1]), int(p[2]), float(p[3]))
        elif p[0] == 'verts': on = True
        elif on:
            try: q = [float(x) for x in p]
            except ValueError: on = not ix; continue
            if len(ix) >= n: on = False; continue
            if len(q) == 1: ix.append([int(q[0])] * 3); w.append([1, 0, 0]); off.append([0, 0, 0])
            else: ix.append([int(x) for x in q[:3]]); w.append(q[3:6]); off.append(q[6:9] if len(q) > 8 else [0, 0, 0])
    assert len(ix) == n, (folder, len(ix), n)
    return np.array(ix), np.array(w), np.array(off), scale

def lay(folder, n, raw):
    """Where the corners lie on the body `raw` (metres, X left, -Y forward, Z up), and the numbers to share its bones by."""
    ix, w, off, scale = hold(folder, n); size = np.ones(3)
    for a, (key, ax) in enumerate((('x', 0), ('y', 2), ('z', 1))):
        if key in scale: p, q, d = scale[key]; size[a] = abs(raw[p, ax] - raw[q, ax]) / d
        else: size[a] = .1
    o = off * size; o = np.stack([o[:, 0], -o[:, 2], o[:, 1]], 1); return (raw[ix] * w[..., None]).sum(1) + o, ix, w

# --- Skin pictures are packed again: only what is ever seen, and nothing of the trunk ------------
# From (left, top, right, bottom) in the picture of MakeHuman to the same in ours.
BOX = {'head': ((.632, .172, .996, .862), (0, 0, .528, 1)), 'hand': ((.352, .785, .785, 1), (.532, 0, 1, .234)), 'foot': ((.004, .795, .372, 1), (.532, .238, .980, .490)), 'limb': ((0, 0, .775, .872), (.532, .494, .932, .944)), 'mouth': ((.75, .85, .932, .99), (.936, .494, .998, .542)), 'other': ((0, .35, .17, .47), (.936, .546, .998, .60))}
def islands(base):
    """For each face of the body the box its picture lies in."""
    if hasattr(base, 'box_of'): return base.box_of
    use = [i for i, g in enumerate(base.group) if g == 'body']; c = loose([base.face_uv[i] for i in use], len(base.uv)); out = {}
    for q in c:
        t = base.uv[np.unique([k for i in q for k in base.face_uv[use[i]]])]; x0, y0, x1, y1 = t[:, 0].min(), 1 - t[:, 1].max(), t[:, 0].max(), 1 - t[:, 1].min(); best = 'other'
        for n in ('mouth', 'hand', 'foot', 'head', 'limb'):
            a = BOX[n][0]
            if x0 > a[0] - .004 and y0 > a[1] - .004 and x1 < a[2] + .004 and y1 < a[3] + .004: best = n; break
        for i in q: out[use[i]] = best
    base.box_of = out; return out
def skin_uv(uv, box):
    """From a place in the picture of MakeHuman to ours. Both count from the bottom."""
    a, b = BOX[box]; x = (uv[0] - a[0]) / (a[2] - a[0]); y = (1 - uv[1] - a[1]) / (a[3] - a[1]); return (b[0] + min(max(x, 0), 1) * (b[2] - b[0]), 1 - (b[1] + min(max(y, 0), 1) * (b[3] - b[1])))
def tile_uv(layer, uv):
    """Brows and lashes share one picture of 4 by 4, eyes one of 3 by 3 (the game moves those on)."""
    m = re.match(r'(brow|lash)(\d+)', layer)
    if m: i = int(m[2]) - 1 if m[1] == 'brow' else 11 + {'1': 1, '4': 2}[m[2]]; return ((min(max(uv[0], .004), .996) + i % 4) / 4, 1 - (min(max(1 - uv[1], .004), .996) + i // 4) / 4)
    if layer.startswith('eye'): return (uv[0] / 3, 1 - (1 - uv[1]) / 3)
    return uv
