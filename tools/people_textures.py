"""Makes the picture sets of the people from the MakeHuman asset packs (CC0): python tools/people_textures.py
Three grids of pictures of 1024 by 1024, which Godot reads as texture arrays. The order is that of tools/blender/packs.py.
  cloth.png  R tone, G B normal, A soft shadow     hair.png  RGB tone, A cover     skin.png  RGB tone, A roughness
Tone is how much lighter or darker a place is than the middle of its piece, so that the game can give every piece its own colour:
stored as the root of tone / 2.5."""
import os, sys, glob, json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'blender')); sys.dont_write_bytecode = True
import packs
OUT = os.path.join(HERE, '..', 'godot_project', 'assets', 'ready', 'people'); N = 1024
def load(path, size=N, mode='RGBA'):
    im = Image.open(path).convert(mode); return np.asarray(im.resize((size, size), Image.LANCZOS) if im.size != (size, size) else im, np.float32) / 255
def lin(x): return np.where(x < .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
def code(tone): return np.sqrt(np.clip(tone, 0, 2.5) / 2.5)
def find(folder, *words):
    for w in words:
        for p in sorted(glob.glob(os.path.join(packs.ROOT, folder, '*.png'))):
            if w.lower() in os.path.basename(p).lower(): return p
def cover(vt, ft, use, size=N):
    im = Image.new('L', (size, size)); d = ImageDraw.Draw(im)
    for i in use: d.polygon([(vt[k][0] * size, (1 - vt[k][1]) * size) for k in ft[i]], fill=255)
    return np.asarray(im) > 0
def fill(x, m):
    """Spreads the picture past the edge of its pieces, so that no seam shows from far away."""
    x = x * m[..., None]; w = m.astype(np.float32)
    if x.shape[0] == 1: return x / max(w[0, 0], 1e-6)
    h = x.shape[0] // 2; a = x.reshape(h, 2, h, 2, -1).sum((1, 3)); b = w.reshape(h, 2, h, 2).sum((1, 3)); a = a / np.maximum(b, 1e-6)[..., None]; low = fill(a, b > 0); up = low.repeat(2, 0).repeat(2, 1); return np.where(m[..., None], x, up)
def grid(layers, name, wide):
    high = -(-len(layers) // wide); o = np.zeros((high * N, wide * N, layers[0].shape[2]), np.uint8)
    for i, l in enumerate(layers): o[i // wide * N:(i // wide + 1) * N, i % wide * N:(i % wide + 1) * N] = np.clip(l * 255 + .5, 0, 255)
    Image.fromarray(o).save(os.path.join(OUT, name + '.png'))
    path = os.path.join(OUT, name + '.png.import')
    if not os.path.exists(path): open(path, 'w', newline='\n').write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[deps]\n\nsource_file="res://assets/ready/people/%s.png"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\ncompress/lossy_quality=0.7\ncompress/hdr_compression=1\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal=%d\nslices/vertical=%d\n' % (name, wide, high))
    print(name, len(layers), 'pictures', o.shape)

def cloth():
    light = {}; out = {}
    def make(name, folder, parts, plain=(), normal=None):
        """parts: lists of loose parts that each get a middle tone of their own."""
        v, vt, f, ft = packs.obj(folder); pic = lin(load(find(folder, 'diffuse', 'base_color', 'shirt-knit.png', 'shirt_basic.png', 'wool'), N)[..., :3]) @ [.2126, .7152, .0722]; tone = np.ones((N, N), np.float32); all_ = np.zeros((N, N), bool)
        n = find(folder, 'normal', 'norm.png'); n = load(n)[..., :3] if n else np.ones((N, N, 3), np.float32) * [.5, .5, 1]; ao = find(folder, '_ao'); ao = load(ao, N, 'L') if ao else np.ones((N, N), np.float32)
        for use in parts:
            m = cover(vt, ft, use); mid = np.median(pic[m]); tone[m] = 1.0 if use in plain else pic[m] / max(mid, .003); all_ |= m
        x = np.stack([code(tone), n[..., 0], n[..., 1], ao], -1); out[name] = fill(x.astype(np.float32), all_)
    p = lambda k: packs.part(*packs.WEAR[k][:2])[4]; C = packs.C
    make('shirt', C + 'male_casualsuit03', [p('shirt'), p('jeans')]); q = p('shirt'); make('shirt_plain', C + 'male_casualsuit03', [q, p('jeans')], [q])
    make('jacket', C + 'male_casualsuit05', [p('jacket'), p('jacket_shirt'), packs.part(C + 'male_casualsuit05', [1])[4]]); q = p('tee'); make('tee', C + 'male_casualsuit06', [q, packs.part(C + 'male_casualsuit06', [1])[4]], [q]); make('overalls', C + 'male_worksuit01', [p('overalls'), p('overalls_tee')])
    v, vt, f, ft = packs.obj(C + 'male_elegantsuit01'); pic = lin(load(find(C + 'male_elegantsuit01', 'diffuse'))[..., :3]).mean(-1); jacket = packs.loose(f, len(v))[0]; bright = []
    for i in jacket:
        t = vt[ft[i]].mean(0); bright.append(pic[int(np.clip((1 - t[1]) * N, 0, N - 1)), int(np.clip(t[0] * N, 0, N - 1))])
    # The shirt, and with it the tie: every island of the picture that has white in it.
    isl = packs.loose([ft[i] for i in jacket], len(vt)); light = sorted(jacket[k] for q in isl if np.mean([bright[k] > .25 for k in q]) > .22 for k in q)
    json.dump({'suit_light': light}, open(os.path.join(HERE, 'blender', 'packs_parts.json'), 'w')); print('suit: %d of %d faces are shirt and tie' % (len(light), len(jacket)))
    make('suit', C + 'male_elegantsuit01', [p('suit'), p('suit_shirt'), p('suit_trousers')])
    for k in ('sweater', 'polo', 'wool'): make(k, packs.WEAR[k][0], [p(k)])
    for k, d in (('shoe_brown', 'shoes01'), ('shoe_black', 'shoes04')): make(k, C + d, [p('shoe'), p('sock')])
    make('sneaker', C + 'shoes05', [p('sneaker'), packs.part(C + 'shoes05', [2, 3])[4]])
    # Woven cloth with faint folds, which repeats without a seam; for everything we make ourselves.
    y, x = np.mgrid[0:N, 0:N] / N * np.pi * 2; rng = np.random.default_rng(2); h = np.zeros((N, N))
    for _ in range(26):
        a, b = rng.integers(1, 9), rng.integers(-3, 4); h += np.sin(a * x + b * y + rng.uniform(0, 6.3) + 1.2 * np.sin(rng.integers(1, 3) * y + rng.uniform(0, 6.3))) / (a + abs(b) + 1) ** .9
    thread = np.where((np.floor(x / np.pi * 128) + np.floor(y / np.pi * 128)) % 2 > 0, np.abs(np.sin(x * 128)), np.abs(np.sin(y * 128))); full = h * .16 + thread * .035
    dx, dy = (np.roll(full, -1, 1) - np.roll(full, 1, 1)) * 7, (np.roll(full, -1, 0) - np.roll(full, 1, 0)) * 7; l = np.sqrt(dx * dx + dy * dy + 1); slub = np.asarray(Image.fromarray((rng.random((N, 32)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), float) / 255
    out['weave'] = np.stack([code(.93 + .10 * thread + .05 * (slub - .5) + .012 * h), .5 - dx / l * .5, .5 + dy / l * .5, np.ones((N, N))], -1).astype(np.float32)
    grid([out[k] for k in packs.CLOTH], 'cloth', 4)

def hair():
    out = []
    for k in packs.HAIR[:-1]:
        folder = next(v[0] for v in packs.HEAD.values() if v[3] == k); im = load(find(folder, 'diffuse', 'viking')); a = im[..., 3]; t = lin(im[..., :3]) @ [.2126, .7152, .0722]
        if a.min() > .9: a = np.ones_like(a)
        mid = (t * a).sum() / a.sum(); x = fill(code(np.clip(t / mid, .12, 2.5))[..., None].astype(np.float32), a > .35); out.append(np.concatenate([x.repeat(3, 2), a[..., None]], 2)); print('  ', k, 'cover %.2f' % a.mean())
    o = np.zeros((N, N, 4), np.float32); o[..., :3] = code(1)
    for n, (folder, _, _, pic) in packs.HEAD.items():
        if pic != 'brows': continue
        i = int(n[4:]) - 1 if n.startswith('brow') else 11 + {'1': 1, '4': 2}[n[4:]]; o[i // 4 * 256:i // 4 * 256 + 256, i % 4 * 256:i % 4 * 256 + 256, 3] = load(find(folder, 'eye'), 256)[..., 3]
    grid(out + [o], 'hair', 4)

def shine():
    """How rough the skin is: forehead, nose and lips have a little grease, cheeks are dull. In the places of our own picture."""
    import humanbase
    b = humanbase.Base(); box = packs.islands(b); v = b.shape('male', {'young': 1}); eye = b.joint(v, 'l-eye'); mouth = b.joint(v, 'mouth'); head = np.array([box.get(i) == 'head' for i in range(len(b.faces))])
    tip = v[np.argmin(np.where(np.abs(v[:, 0]) < .01, v[:, 1], 9) + (np.arange(len(v)) > 13379) * 9)]; q = v; front = 1 / (1 + np.exp((v[:, 1] - eye[1] - .02) / .008))
    spot = lambda x, y, z, rx, rz: np.exp(-((np.abs(q[:, 0]) - x) / rx) ** 2 - ((q[:, 2] - z) / rz) ** 2) * front
    r = .60 - .20 * spot(0, 0, tip[2] + .008, .012, .022) - .15 * spot(0, 0, eye[2] + .050, .034, .018) - .16 * spot(0, 0, mouth[2], .020, .007) - .07 * spot(0, 0, mouth[2] - .035, .014, .012) - .06 * spot(.045, 0, eye[2] - .018, .012, .010)
    im = Image.new('F', (N, N), .60); d = ImageDraw.Draw(im)
    for i in np.nonzero(head)[0]:
        t = [packs.skin_uv(b.uv[k], 'head') for k in b.face_uv[i]]; d.polygon([(x * N, (1 - y) * N) for x, y in t], fill=float(np.mean(r[b.faces[i]])))
    k = 9; a = np.asarray(im)
    for _ in range(3):
        for ax in (0, 1): c = np.cumsum(np.pad(a, [(k + 1, k) if j == ax else (0, 0) for j in (0, 1)], mode='edge'), ax, dtype=np.float64); a = ((c[2 * k + 1:] - c[:-2 * k - 1]) if ax == 0 else (c[:, 2 * k + 1:] - c[:, :-2 * k - 1])) / (2 * k + 1)
    return a.astype(np.float32)
def skin():
    out = []; dull = shine()
    def box(im, b, w, h): x0, y0, x1, y1 = (int(round(k * im.width)) for k in b); return im.crop((x0, y0, x1, y1)).resize((w, h), Image.LANCZOS)
    for n in packs.SKIN[:-1]:
        folder = packs.S + 'skins/' + '_'.join((n.split('_')[0], n.split('_')[1], n.split('_')[2])); packs.clean(folder); im = Image.open(find(folder, 'diffuse')).convert('RGB'); a = lin(np.asarray(im, np.float32) / 255); s = a.shape[0]
        mid = np.median(a[int(.42 * s):int(.60 * s), int(.90 * s):int(.955 * s)].reshape(-1, 3), 0); body = np.median(a[int(.10 * s):int(.20 * s), int(.05 * s):int(.16 * s)].reshape(-1, 3), 0)
        t = a / mid; y, x = np.mgrid[0:s, 0:s] / s
        # Only arms and lower legs of this part are ever seen. The trunk is one plain colour.
        trunk = ((x < .63) & (y > .27) & (y < .66)) | ((x > .17) & (x < .585) & (y < .66)); t[trunk] = body / mid
        q = Image.fromarray((code(t) * 255 + .5).astype(np.uint8)); o = Image.new('RGB', (N, N), tuple(int(k * 255) for k in code(body / mid)))
        for name in ('other', 'mouth', 'limb', 'foot', 'hand', 'head'):
            src, d = packs.BOX[name]; px = [int(round(k * N)) for k in d]; o.paste(box(q, src, px[2] - px[0], px[3] - px[1]), (px[0], px[1]))
        o = np.asarray(o, np.float32) / 255; l = o.mean(-1); out.append(np.dstack([o, np.clip(dull - (l - .632) * .25, .3, .8)]))  # Dark places are pores and creases.
    o = np.full((N, N, 4), .06, np.float32); names = ('brown', 'brownlight', 'grey', 'green', 'bluegreen', 'blue', 'lightblue', 'deepblue', 'ice')
    for i, k in enumerate(names): c = 341; im = load(os.path.join(packs.ROOT, packs.S, 'eyes', 'materials', k + '_eye.png'), c); a = im[..., 3:]; o[i // 3 * c:i // 3 * c + c, i % 3 * c:i % 3 * c + c, :3] = code(lin(im[..., :3]) * a + .7 * (1 - a))
    grid(out + [o], 'skin', 4)
if __name__ == '__main__':
    for k in sys.argv[1:] or ('cloth', 'hair', 'skin'): globals()[k]()
