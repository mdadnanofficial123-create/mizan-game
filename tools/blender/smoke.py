"""Works out smoke and fire in Blender (Mantaflow) and writes moving picture sheets for the game.
Run in Blender:  blender -b --factory-startup -P smoke.py -- OUT_DIR CACHE_DIR RES puff|fire|blast ...
Each kind gives 8 x 8 pictures. NAME_a.png: light from the right, the left, above and how thick it is. NAME_b.png: light from below, from the
front, from behind, and how hot it is. The game mixes them by where the sun stands, so one sheet is right at every hour (smoke.gdshader)."""
import bpy, sys, os, math, time
import numpy as np

CELLS = 8
KINDS = {
    # last picture worked out, first one kept; size of the space; what flows in and until when; view: width in metres of the piece that is shown
    "puff": dict(last=78, first=13, size=(2.6, 2.6, 3.0), flow="SMOKE", until=9, density=1.6, beta=.35, alpha=.25, vort=.25, up=1.1, r=.26, dissolve=60, loop=False, side=128, view=(1.0, 2.1), flame=.9, thick=13),
    "fire": dict(last=150, first=70, size=(1.8, 1.8, 2.4), flow="BOTH", until=999, density=.25, beta=2.2, alpha=.5, vort=.8, up=.9, r=.38, dissolve=14, loop=True, side=192, view=None, flame=.42, thick=26),
    "blast": dict(last=74, first=7, size=(4.6, 4.6, 5.0), flow="BOTH", until=6, density=2.4, beta=1.2, alpha=.3, vort=.5, up=2.2, r=.62, dissolve=90, loop=False, side=192, view=(1.9, 5.2), flame=14, thick=5.5)}

def simulate(name, cache, res):
    k = KINDS[name]; bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.frame_start, sc.frame_end = 1, k["last"]
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, k["size"][2] / 2)); dom = bpy.context.object; dom.scale = k["size"]; bpy.ops.object.transform_apply(location=False, rotation=False)
    dom.modifiers.new("f", "FLUID").fluid_type = "DOMAIN"; d = dom.modifiers["f"].domain_settings
    d.domain_type = "GAS"; d.resolution_max = res; d.cache_directory = os.path.join(cache, name); d.cache_type = "REPLAY"; d.cache_frame_start, d.cache_frame_end = 1, k["last"]
    d.use_adaptive_domain = False; d.alpha, d.beta, d.vorticity = k["alpha"], k["beta"], k["vort"]; d.use_noise = False
    d.use_dissolve_smoke = True; d.dissolve_speed = k["dissolve"]; d.use_dissolve_smoke_log = True
    if k["flow"] == "BOTH": d.burning_rate, d.flame_smoke, d.flame_vorticity, d.flame_max_temp = .75, 1.0, .6, 3.0
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=k["r"], location=(0, 0, k["r"] + .12)); src = bpy.context.object
    if name == "fire": src.scale.z = .35
    t = bpy.data.textures.new("n", "CLOUDS"); t.noise_scale = .3 if name == "fire" else .22
    src.modifiers.new("f", "FLUID").fluid_type = "FLOW"; f = src.modifiers["f"].flow_settings
    f.flow_type, f.flow_behavior, f.density, f.temperature, f.fuel_amount = k["flow"], "INFLOW", k["density"], 1.2, 1.1
    f.use_initial_velocity = True; f.velocity_coord = (0, 0, k["up"]); f.use_texture = True; f.noise_texture = t; f.texture_size = .6; f.surface_distance = 1.0
    f.use_inflow = True; f.keyframe_insert("use_inflow", frame=1)
    if k["until"] < k["last"]: f.use_inflow = False; f.keyframe_insert("use_inflow", frame=k["until"])
    out = []
    for i in range(1, k["last"] + 1):
        src.location.x = .06 * math.sin(i * .37); src.location.y = .06 * math.cos(i * .53); f.texture_offset = i * .09
        sc.frame_set(i)
        if i < k["first"]: continue
        e = dom.evaluated_get(bpy.context.evaluated_depsgraph_get()).modifiers["f"].domain_settings; n = tuple(e.domain_resolution)
        def grid(g):
            a = np.array(g[:], dtype=np.float32) if len(g) else np.zeros(n[0] * n[1] * n[2], np.float32)
            return a.reshape(n[2], n[1], n[0])
        out.append((grid(e.density_grid), grid(e.flame_grid)))
    return out

def seen(density, flame, thick, hot):
    """What one sees from the front (along y): cover, and the light that reaches each place from six sides."""
    a = density * thick; T = lambda x, ax, back: np.exp(-(np.flip(np.cumsum(np.flip(x, ax), ax), ax) if back else np.cumsum(x, ax)) * .55)
    to_eye = np.exp(-np.cumsum(a, 1)); own = 1 - np.exp(-a); w = own * np.concatenate([np.ones_like(to_eye[:, :1]), to_eye[:, :-1]], 1); cover = w.sum(1)
    mean = lambda L: (w * L).sum(1) / np.maximum(cover, 1e-4)
    soft = lambda L: .12 + .88 * L  # Light goes round corners in smoke.
    right, left, top, low, front, back = (soft(mean(T(a, ax, b))) for ax, b in ((2, True), (2, False), (0, True), (0, False), (1, False), (1, True)))
    heat = 1 - np.exp(-(np.maximum(flame - .12, 0) ** 1.6 * to_eye).sum(1) * thick * hot)
    seen_at = np.clip(cover / .03, 0, 1)  # Where nothing is, the light of the whole, so that no dark rim bleeds in.
    right, left, top, low, front, back = (x * seen_at + (1 - seen_at) * float((x * cover).sum() / max(cover.sum(), 1e-4)) for x in (right, left, top, low, front, back))
    return [np.flipud(x) for x in (right, left, top, cover, low, front, back, heat)]

def fit(x, side, middle, wide):
    """A square piece around the middle, `wide` cells across. What lies outside is empty."""
    h, w = x.shape; at = (np.arange(side) + .5) / side - .5; ys, xs = middle[0] + at * wide, middle[1] + at * wide
    y0, x0 = np.floor(ys).astype(int), np.floor(xs).astype(int); fy, fx = (ys - y0)[:, None], (xs - x0)[None]
    def p(yy, xx):
        ok = ((yy >= 0) & (yy < h))[:, None] & ((xx >= 0) & (xx < w))[None]
        return x[np.clip(yy, 0, h - 1)][:, np.clip(xx, 0, w - 1)] * ok
    return (p(y0, x0) * (1 - fx) + p(y0, x0 + 1) * fx) * (1 - fy) + (p(y0 + 1, x0) * (1 - fx) + p(y0 + 1, x0 + 1) * fx) * fy

def rim(side, floor):
    """Thins out towards the border, so that no straight edge is ever seen."""
    a = (np.arange(side) + .5) / side; soft = lambda d: np.clip(d / .14, 0, 1) ** 2 * (3 - 2 * np.clip(d / .14, 0, 1))
    x = soft(a) * soft(1 - a); y = soft(a) * (np.clip((1 - a) / .12, 0, 1) if floor else soft(1 - a)); return y[:, None] * x[None]

def save(path, four):
    h, w = four[0].shape; im = bpy.data.images.new("x", w, h, alpha=True, float_buffer=False); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.flipud(np.stack(four, -1)).astype(np.float32).ravel()); im.filepath_raw = path; im.file_format = "PNG"; im.save()

def sheet(name, frames, folder):
    k = KINDS[name]; N = CELLS * CELLS
    if k["loop"]:  # The end runs over into the beginning.
        extra = len(frames) - N; frames = [tuple(a * (i / extra) + b * (1 - i / extra) for a, b in zip(frames[i], frames[N + i])) if i < extra else frames[i] for i in range(N)]
    else: frames = [frames[round(i * (len(frames) - 1) / (N - 1))] for i in range(N)]
    SIDE = k["side"]; big = [np.zeros((SIDE * CELLS, SIDE * CELLS), np.float32) for _ in range(8)]; edge = rim(SIDE, k["loop"])
    cell = k["size"][2] / frames[0][0].shape[0]; mids = []; shown = []
    for d, f in frames:
        d, f = np.maximum(d, 0), np.maximum(f, 0); shown.append(seen(d, f, k["thick"] * cell, k["flame"])); c = shown[-1][3]; m = max(c.sum(), 1e-4)
        mids.append(((c.sum(1) * np.arange(c.shape[0])).sum() / m, (c.sum(0) * np.arange(c.shape[1])).sum() / m))
    t = np.arange(N); line = [np.polyval(np.polyfit(t, [m[i] for m in mids], 3), t) for i in (0, 1)]  # The middle moves smoothly.
    for i, pics in enumerate(shown):
        r, c = divmod(i, CELLS); h, w = pics[0].shape
        if k["view"]: middle = (line[0][i], line[1][i]); wide = (k["view"][0] + (k["view"][1] - k["view"][0]) * (i / (N - 1)) ** .6) / cell
        else: wide = h; middle = (h / 2 - .5, w / 2 - .5)
        for j, x in enumerate(pics):
            y = fit(x, SIDE, middle, wide); big[j][r * SIDE:(r + 1) * SIDE, c * SIDE:(c + 1) * SIDE] = np.clip(y * edge if j in (3, 7) else y, 0, 1)
    save(folder + "/" + name + "_a.png", big[:4]); save(folder + "/" + name + "_b.png", big[4:])
    return float(big[3].max()), float(big[3].mean()), float(big[7].max())

if __name__ == "__main__" and "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]
    for n in a[3:]:
        t = time.time(); fr = simulate(n, a[1], int(a[2])); s = sheet(n, fr, a[0]); print("SHEET", n, "%.0f s" % (time.time() - t), fr[0][0].shape, s, flush=True)
