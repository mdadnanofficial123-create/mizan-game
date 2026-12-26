"""Makes the quiet layers of the city's sound from noise alone: rain on roofs, cars and umbrellas, tyres, wind in the ears
and the far city. Nothing is recorded or downloaded. Needs numpy only.

python make_layers.py <godot_project/assets/audio/layers>
Every loop is made in a circle, so it has no seam. All of it is soft: little above 4 kHz and no hard edges.
"""
import os, sys, wave
import numpy as np

OUT = sys.argv[1]
rng = np.random.default_rng(11)


def noise(seconds, rate, low, high, sides=1, steep=4):
    """Noise between two pitches with gentle slopes. Made in a circle: the end runs into the start."""
    n = int(seconds * rate)
    f = np.fft.rfftfreq(n, 1 / rate)
    g = 1 / (1 + (f / high) ** steep) ** 0.5 * ((f / low) ** 4 / (1 + (f / low) ** 4)) ** 0.5
    d = np.stack([np.fft.irfft(np.fft.rfft(rng.normal(size=n)) * g, n) for _ in range(sides)], 1)
    return d / (d ** 2).mean() ** 0.5


def swell(seconds, rate, parts, depth):
    """A slow rise and fall between 1 - depth and 1, whole turns only so that it closes."""
    t = np.arange(int(seconds * rate)) / rate / seconds
    s = sum(np.sin(2 * np.pi * (k * t + rng.random())) for k in parts) / len(parts)
    return (1 - depth * (0.5 + 0.5 * s))[:, None]


def drops(seconds, rate, each_second, tones, fade, sides=2):
    """Single drops: short round knocks, each with its own pitch, strength and side."""
    n = int(seconds * rate)
    d = np.zeros((n, sides))
    for _ in range(int(each_second * seconds)):
        long = int(rate * fade * 7)
        t = np.arange(long) / rate
        f = rng.uniform(*tones)
        knock = np.sin(2 * np.pi * f * t * (1 - 0.8 * t)) * np.exp(-t / fade) * np.minimum(1, t / 0.0025)
        knock *= rng.uniform(0.15, 1.0) ** 2
        pan = rng.uniform(0.2, 0.8)
        at = (int(rng.integers(n)) + np.arange(long)) % n
        for c in range(sides):
            d[at, c] += knock * (1.0 if sides == 1 else (pan if c else 1 - pan))
    return d / (d ** 2).mean() ** 0.5


def save(name, d, rate, target):
    d = d * 10 ** (target / 20) / (d ** 2).mean() ** 0.5
    top = 0.5
    over = np.abs(d) > top * 0.6
    d[over] = np.sign(d[over]) * (top * 0.6 + top * 0.4 * np.tanh((np.abs(d[over]) - top * 0.6) / (top * 0.4)))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(d.shape[1])
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes((d * 32767).astype("<i2").tobytes())
    m = np.abs(np.fft.rfft(d.mean(1))) ** 2
    fr = np.fft.rfftfreq(len(d), 1 / rate)
    seam = np.abs(d[0] - d[-1]).max() / np.abs(np.diff(d, axis=0)).max()
    print("%-11s %4.1fs peak %.2f  centre %4d Hz  above 4 kHz %4.1f%%  seam %.2f of the largest step" % (name, len(d) / rate, np.abs(d).max(), (m * fr).sum() / m.sum(), 100 * m[fr > 4000].sum() / m.sum(), seam))


os.makedirs(OUT, exist_ok=True)
R = 22050
# Rain. A roof answers low and dull, the sheet of a car rounder and closer, the cloth of an umbrella light and quick.
save("roof", noise(11, R, 110, 520, 2) * swell(11, R, [2, 5], 0.25) + 0.5 * drops(11, R, 70, (170, 420), 0.012), R, -28)
save("metal", 0.7 * noise(9, R, 200, 900, 2) * swell(9, R, [2, 3], 0.2) + 0.8 * drops(9, R, 90, (330, 900), 0.009), R, -28)
save("brolly", 0.7 * noise(9, R, 300, 1700, 2) * swell(9, R, [2, 5], 0.25) + 0.7 * drops(9, R, 110, (450, 1500), 0.004), R, -29)
# Tyres on smooth ground, on loose ground, and through water.
save("tyre", noise(7, R, 90, 620) * swell(7, R, [3, 7, 11], 0.15), R, -27)
crunch = np.interp(np.arange(7 * R) / R, np.arange(0, 7, 1 / 60), np.append(rng.random(419) ** 2, 0))[:, None]
crunch[-1] = crunch[0]
save("tyre_rough", 0.6 * noise(7, R, 80, 500) + 1.6 * noise(7, R, 250, 1500) * crunch, R, -27)
save("tyre_wet", noise(8, R, 700, 2600, 1, 5) * swell(8, R, [3, 5, 9], 0.3) + 0.4 * noise(8, R, 120, 600), R, -29)
# Air rushing past the ears, and the city as it is heard from afar.
save("gust", noise(14, 11025, 90, 430, 2) * swell(14, 11025, [2, 3, 7], 0.55), 11025, -27)
save("far", noise(16, 11025, 45, 190, 2, 3) * swell(16, 11025, [1, 3], 0.35), 11025, -27)
