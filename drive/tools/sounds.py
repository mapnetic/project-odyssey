#!/usr/bin/env python3
"""The car's sounds, made here (no recordings): loops the game speeds up and slows down.   python sounds.py <folder>

engine_<rpm>.wav  an old four-cylinder at that speed, pulling: its firings (two a turn) through a short exhaust, no two
                  cylinders quite alike, the valves' ticking over it
starter.wav       the starter turning it over         road.wav  the tyres on the road         gravel.wav  on dirt
skid.wav          the tyres sliding                   steam.wav the radiator boiling          flat.wav    a flat tyre, a turn
bump.wav          into something (once)
hum.wav, whine.wav, wind.wav   the electric car: its warning hum, its motor, the wind on the microphone
"""
import sys
import wave
from pathlib import Path

import numpy as np

R = 22050
rng = np.random.default_rng(11)
out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)


def save(name, x, level):
    x = x - x.mean()
    x = np.tanh(x / (np.sqrt((x ** 2).mean()) + 1e-9) * 0.55) / 0.55
    x = x / np.sqrt((x ** 2).mean()) * level
    with wave.open(str(out / (name + '.wav')), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((np.clip(x, -0.98, 0.98) * 32767).astype('<i2').tobytes())
    print('%-12s %.2f s  rms %.3f  peak %.2f' % (name, len(x) / R, np.sqrt((x ** 2).mean()), np.abs(x).max()))


def ring(x, tones):
    """x through resonances (Hz, how long they ring in s, how strong), round the loop: no seam"""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / R)
    h = np.zeros(len(f), complex)
    for hz, t, a in tones:
        w0, w, g = 2 * np.pi * hz, 2 * np.pi * f, 1 / t
        h += a * w0 * g / (w0 ** 2 - w ** 2 + 2j * g * w + g * g)
    return np.fft.irfft(np.fft.rfft(x) * h, n)


def noise(n, lo, hi, tilt=0.0):
    f = np.fft.rfftfreq(n, 1 / R)
    s = np.exp(2j * np.pi * rng.random(len(f))) * (f > lo) * (f < hi) * np.maximum(f, 1.0) ** tilt
    return (lambda y: y / y.std())(np.fft.irfft(s, n))


for rpm in (900, 1700, 2900, 4500):
    turns = 2 * round(1.6 * rpm / 60 / 2)                   # (whole cycles, two turns each: the loop closes)
    n = int(round(turns * 60 / rpm * R))
    fires = turns * 2
    t = np.arange(n) / n * fires                            # in firings
    x = np.zeros(n)
    each = np.array((1.0, 0.86, 1.07, 0.92))
    hiss = noise(n, 200, 5000, -0.4)
    for k in range(fires):
        p = (t - k - rng.normal(0, 0.012)) % fires          # firings since this one
        a = each[k % 4] * rng.normal(1, 0.05)
        x += a * np.exp(-p * 7.0) * (p < 3) * (1 + 0.55 * hiss)
    x -= x.mean()
    y = ring(x, ((72, 0.030, 1.0), (128, 0.020, 0.9), (235, 0.012, 0.6), (430, 0.006, 0.45), (900, 0.003, 0.25)))
    y /= y.std()
    tick = np.zeros(n)
    for k in range(fires * 2):
        p = (t * 2 - k) % (fires * 2)
        tick += np.exp(-p * 40.0) * (p < 1) * rng.normal(1, 0.25)
    y += 0.10 * tick * noise(n, 2200, 6500)
    y += 0.10 * np.sin(2 * np.pi * np.arange(n) / n * turns * 11) * rpm / 4500      # (the fan, the gears)
    save('engine_%d' % rpm, y, 0.20)

n = int(R * 1.2)
t = np.arange(n) / R
labour = 0.5 + 0.5 * np.sin(2 * np.pi * 5 * t - 1)
save('starter', (np.sign(np.sin(2 * np.pi * 95 * t + 1.2 * np.sin(2 * np.pi * 5 * t))) * 0.5 + 0.7 * noise(n, 300, 2600, -0.3))
     * (0.35 + 0.65 * labour), 0.14)
n = R * 3
save('road', noise(n, 40, 1400, -0.7), 0.12)
crunch = np.zeros(n)
at = rng.integers(0, n, 900)
for i, a in zip(at, rng.exponential(1, 900)):
    k = np.arange(180)
    crunch[(i + k) % n] += a * np.exp(-k / 26) * rng.normal(size=180)
save('gravel', crunch / crunch.std() + 0.5 * noise(n, 60, 900, -0.6), 0.12)
t = np.arange(n) / R
save('skid', np.sin(2 * np.pi * 820 * t + 5 * np.sin(2 * np.pi * 7 * t)) * (1 + 0.4 * noise(n, 5, 60)) + 0.8 * noise(n, 700, 2600), 0.10)
save('steam', noise(n, 1500, 9000, -0.2) * (1 + 0.25 * noise(n, 1, 14)), 0.10)
n = int(R * 60 / 60 / 4)                                   # a quarter of a second: one turn at some 27 km/h
k = np.arange(n) / R
save('flat', np.exp(-k * 38) * np.sin(2 * np.pi * 62 * k) * 2 + np.exp(-k * 70) * noise(n, 200, 1500), 0.16)
n = int(R * 0.55)
k = np.arange(n) / R
save('bump', np.exp(-k * 13) * np.sin(2 * np.pi * 70 * k) + 0.7 * np.exp(-k * 22) * noise(n, 150, 4000, -0.3), 0.18)
n = R * 2                                                  # (whole turns of every tone in it: no seam)
t = np.arange(n) / R
save('hum', sum(a * np.sin(2 * np.pi * f * t + p) * (1 + .25 * np.sin(2 * np.pi * b * t)) for f, a, p, b in
                ((196, 1, 0, 1.5), (294, .7, 1, 2), (392.5, .45, 2, 1), (588, .22, 0, 2.5))) + .10 * noise(n, 250, 1800, -.4), 0.12)
save('whine', sum(a * np.sin(2 * np.pi * f * t + .6 * np.sin(2 * np.pi * 9 * t)) for f, a in    # (at 36 km/h; its gear, the current's own tones)
                  ((310, .5), (620, 1), (1240, .55), (1395, .25), (2480, .22))) + .12 * noise(n, 500, 3500, -.3), 0.10)
save('wind', noise(n, 60, 1500, -.8) * (1 + .45 * noise(n, .4, 3)), 0.10)
