"""Makes the game's sound files from free (CC0) recordings.

python make_audio.py <folder with the unpacked downloads> <godot_project/assets/audio/sfx>
Needs numpy and soundfile. Sources and licences: godot_project/assets/audio/CREDITS.md
Every sound is trimmed, softened, faded and brought to one loudness, so that nothing is harsh.
"""
import glob, os, sys
import numpy as np
import soundfile as sf

SRC, OUT = sys.argv[1], sys.argv[2]
RATE = 44100


def find(name):
    hits = [f for f in glob.glob(os.path.join(SRC, "**", name), recursive=True) if "__MACOSX" not in f]
    if not hits:
        raise SystemExit("missing: " + name)
    return sorted(hits)[0]


def load(name, stereo=False):
    d, r = sf.read(find(name), always_2d=True)
    d = d if stereo and d.shape[1] > 1 else d.mean(1, keepdims=True)
    if r != RATE:
        n = int(len(d) * RATE / r)
        at = np.linspace(0, len(d) - 1, n)
        d = np.stack([np.interp(at, np.arange(len(d)), d[:, c]) for c in range(d.shape[1])], 1)
    return d


def band(d, low, high):
    """Gentle slopes, 12 dB an octave, no ringing."""
    f = np.fft.rfftfreq(len(d), 1 / RATE)[:, None]
    g = 1 / (1 + (f / high) ** 4) ** 0.5
    if low:
        g = g * ((f / low) ** 4 / (1 + (f / low) ** 4)) ** 0.5
    return np.fft.irfft(np.fft.rfft(d, axis=0) * g, len(d), axis=0)


def level(d, target):
    """Same loudness for all: the loudest 50 ms sit at `target` dB, and no peak goes above -3 dB."""
    w = int(RATE * 0.05)
    p = np.convolve((d ** 2).mean(1), np.ones(w) / w, "same").max() ** 0.5
    d = d * (10 ** (target / 20) / max(p, 1e-6))
    top = 10 ** (-3 / 20)
    over = np.abs(d) > top * 0.7
    d[over] = np.sign(d[over]) * (top * 0.7 + top * 0.3 * np.tanh((np.abs(d[over]) - top * 0.7) / (top * 0.3)))
    return d


def shot(out, name, target=-17, low=60, high=7000, longest=2.0, tail=0.12, start=None):
    d = band(load(name), low, high)
    loud = np.abs(d[:, 0]) > np.abs(d).max() * 0.03
    a = max(0, int(np.argmax(loud)) - 200) if start is None else int(start * RATE)
    z = min(len(d) - int(np.argmax(loud[::-1])) + int(RATE * 0.05), a + int(longest * RATE))
    d = d[a:z].copy()
    rise = min(130, len(d))
    d[:rise] *= np.linspace(0, 1, rise)[:, None]
    t = min(int(tail * RATE), len(d) // 2)
    d[-t:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, t)))[:, None]
    save(out, level(d, target))


def loop(out, name, target=-24, low=60, high=9000, start=0.0, seconds=20.0, fold=1.5, stereo=True):
    d = band(load(name, stereo), low, high)
    n, k = int(seconds * RATE), int(fold * RATE)
    d = d[int(start * RATE):]
    n = min(n, len(d) - k)
    body = d[:n].copy()
    ramp = np.linspace(0, 1, k)[:, None]
    body[:k] = body[:k] * ramp ** 0.5 + d[n:n + k] * (1 - ramp) ** 0.5
    save(out, body * (10 ** (target / 20) / max((body ** 2).mean() ** 0.5, 1e-6)))


def save(out, d):
    path = os.path.join(OUT, out + ".ogg")
    d = np.clip(d, -0.98, 0.98).astype(np.float32)
    with sf.SoundFile(path, "w", RATE, d.shape[1], format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(d), 40000):
            f.write(d[i:i + 40000])


def tone(out, notes, target=-22):
    """Warm, soft chimes: a few partials that fade at their own pace."""
    d = np.zeros(int(RATE * 1.4))
    for at, f, gain in notes:
        t = np.arange(len(d) - int(at * RATE)) / RATE
        s = sum(np.sin(2 * np.pi * f * m * t) * g * np.exp(-t * e) for m, g, e in [(1, 1, 5), (2.0, 0.25, 9), (3.01, 0.08, 14)])
        d[int(at * RATE):] += s * gain * np.minimum(1, t * 120)
    save(out, level(d[:, None], target))


os.makedirs(OUT, exist_ok=True)
for i in range(6):
    shot(f"step_stone_{i}", f"Fantozzi-Stone{'LR'[i % 2]}{i // 2 + 1}.ogg", -25, 70, 3200, 0.4)
for i, n in enumerate(["00", "01", "03", "07", "02", "06"]):
    shot(f"step_floor_{i}", f"footstep{n}.ogg", -25, 50, 2600, 0.35)
for i, n in enumerate(["04", "05", "09"]):
    shot(f"step_carpet_{i}", f"footstep{n}.ogg", -30, 50, 900, 0.35)
for i in range(6):
    shot(f"step_grass_{i}", f"Fantozzi-Sand{'LR'[i % 2]}{i // 2 + 1}.ogg", -27, 90, 3800, 0.42)
for i in range(3):
    shot(f"step_wet_{i}", f"sfx100v2_footstep_wet_0{i + 1}.ogg", -25, 80, 5000, 0.4)
for i, n in enumerate(["qubodup-DoorOpen01.ogg", "doorOpen_2.ogg", "doorOpen_1.ogg"]):
    shot(f"door_open_{i}", n, -22, 60, 3000, 1.0, 0.3)
for i, n in enumerate(["qubodup-DoorClose01.ogg", "qubodup-DoorClose03.ogg", "doorClose_4.ogg"]):
    shot(f"door_close_{i}", n, -21, 50, 3600, 0.9, 0.3)
shot("slide", "sfx100v2_air_01.ogg", -29, 120, 2500, 1.0, 0.5)
shot("car_door_open", "door_opening.wav", -21, 50, 5000)
shot("car_door_close", "door_closing.wav", -19, 40, 4500)
shot("engine_start", "generic_car_startengine.wav", -22, 50, 3500)
loop("engine", "loop_1_0.wav", -21, 45, 900, 0, 0.6, 0.06, False)
for i in range(4):
    shot(f"cloth_{i}", f"cloth{i + 1}.ogg", -29, 70, 4500, 0.7, 0.2)
for i in range(3):
    shot(f"page_{i}", f"bookFlip{i + 1}.ogg", -26, 120, 6500)
shot("book", "bookPlace1.ogg", -23, 60, 4000)
shot("coins_0", "handleCoins.ogg", -25, 300, 8000)
shot("coins_1", "handleCoins2.ogg", -25, 300, 8000)
shot("latch", "metalLatch.ogg", -28, 100, 2200)
shot("pot", "metalPot1.ogg", -25, 120, 4500, 1.4, 0.5)
shot("chop", "chop.ogg", -23, 70, 4500)
shot("bag", "dropLeather.ogg", -24, 50, 4500)
for i in range(3):
    shot(f"swallow_{i}", f"swallow-0{i + 1}.flac", -27, 80, 4500)
shot("bottle", "bottle-open-02.flac", -27, 100, 6000)
for i, n in enumerate(["water_splash-01.flac", "water_splash-04.flac", "water_splash-02.flac"]):
    shot(f"splash_{i}", n, -22, 70, 3800, 1.3, 0.4)
for i, n in enumerate(["wood_hit_05.ogg", "wood_hit_08.ogg", "wood_hammer_02.ogg"]):
    shot(f"thud_{i}", n, -22, 45, 1500, 0.4, 0.15)
for i, n in enumerate(["sfx100v2_hit_01.ogg", "sfx100v2_hit_02.ogg"]):
    shot(f"hit_{i}", n, -22, 50, 2200, 0.45, 0.2)
shot("crash_0", "metal_slam_01.ogg", -17, 40, 3800, 0.8, 0.3)
shot("crash_1", "sfx100v2_metal_hit_01.ogg", -19, 60, 4200, 0.9, 0.3)
for i in range(3):
    shot(f"tool_{i}", ["tools_04.ogg", "tools_01.ogg", "metal_hit_03.ogg"][i], -28, 120, 2600)
shot("thunder_0", "sfx100v2_thunder_01.ogg", -17, 25, 2500, 5.2, 2.0)
shot("bell", "rotating_bicycle_bell-1.ogg", -27, 300, 6500, 1.3, 0.4)
loop("tap", "sfx100v2_loop_water_01.ogg", -27, 120, 7000, 0, 5.5, 0.7, False)
loop("river", "sfx100v2_loop_water_03.ogg", -27, 80, 6000, 0, 8.5, 1.0, False)
loop("rain", "amb_rain_loop_1.ogg", -25, 100, 9000, 5, 40, 3.0)
loop("wind", "wind%20background%20noise%202.wav", -26, 110, 1600, 2, 36, 4.0)
loop("birds", "birds-isaiah658.ogg", -30, 500, 9000, 0, 28, 2.0)
loop("city", "gatve%20Varniu_2.ogg", -27, 60, 4500, 1, 52, 4.0)
loop("crowd", "crowd_shouting.ogg", -30, 150, 2200, 1, 22, 3.0)
shot("click", "click_001.ogg", -30, 200, 4500, 0.12, 0.05)
shot("open", "drop_002.ogg", -29, 100, 3500, 0.3, 0.1)
shot("close", "drop_004.ogg", -29, 100, 3000, 0.3, 0.1)
tone("note", [(0, 523.3, 1), (0.13, 784.0, 0.8)])
tone("good", [(0, 523.3, 1), (0.1, 659.3, 0.9), (0.2, 784.0, 0.8)])
tone("wrong", [(0, 311.1, 1), (0.14, 261.6, 0.9)], -24)

rng = np.random.default_rng(4)
# A horn: two reeds, rounded off. Brakes on asphalt: a narrow band of noise that falls a little.
t = np.arange(int(RATE * 0.38)) / RATE
horn = sum(np.tanh(1.6 * np.sin(2 * np.pi * f * t)) for f in (349, 440)) * np.minimum(1, np.minimum(t, 0.38 - t) * 40)
save("horn", level(band(horn[:, None], 150, 1800), -22))
t = np.arange(int(RATE * 0.8)) / RATE
rough = band(rng.normal(size=(len(t), 1)), 500, 1100)[:, 0] * (0.8 + 0.2 * np.sin(2 * np.pi * 31 * t)) * np.sin(np.pi * t / 0.8) ** 0.7
save("skid", level(rough[:, None], -25))
# Crickets for warm nights: three, each with its own pitch and rhythm.
n = RATE * 12
night = np.zeros((n, 2))
t = np.arange(n) / RATE
for f, beat, pan, gain in [(4150, 2.0, 0.2, 1), (4420, 1.5, 0.8, 0.7), (3900, 2.5, 0.5, 0.5)]:
    chirp = np.clip(np.sin(2 * np.pi * beat * t), 0, 1) ** 2 * (0.5 + 0.5 * np.sin(2 * np.pi * 34 * t)) ** 2
    s = np.sin(2 * np.pi * f * t) * chirp * gain
    night += np.stack([s * (1 - pan), s * pan], 1)
save("crickets", night * (10 ** (-36 / 20) / (night ** 2).mean() ** 0.5))
# One slow breath for the stillness of prayer.
t = np.arange(RATE * 5) / RATE
air = band(rng.normal(size=(len(t), 1)), 200, 900)[:, 0]
env = np.where(t < 1.8, np.sin(np.pi * np.clip(t / 1.8, 0, 1)) * 0.6, np.clip(np.sin(np.pi * np.clip((t - 1.9) / 2.5, 0, 1)), 0, 1) ** 1.5)
save("breath", level((air * env)[:, None], -30))

total = 0
for f in sorted(glob.glob(os.path.join(OUT, "*.ogg"))):
    d, r = sf.read(f, always_2d=True)
    m = d.mean(1)
    spec = np.abs(np.fft.rfft(m)) ** 2
    fr = np.fft.rfftfreq(len(m), 1 / r)
    total += os.path.getsize(f)
    print("%-16s %5.2fs peak %.2f  centre %5d Hz  above 5 kHz %4.1f%%" % (os.path.basename(f)[:-4], len(m) / r, abs(d).max(), (spec * fr).sum() / spec.sum(), 100 * spec[fr > 5000].sum() / spec.sum()))
print("total %.1f MB" % (total / 1e6))
