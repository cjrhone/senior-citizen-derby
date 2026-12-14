#!/usr/bin/env python3
"""Generates the soft per-racer booster loops in assets/sfx/.

Loops are built in the frequency domain (circular filtering) and from
signals with whole numbers of cycles, so they repeat without a click.
Run from the project root: python3 tools/make_boost_sfx.py
"""
import numpy as np, wave

SR = 22050
rng = np.random.default_rng(3)


def save(name, x, peak=0.5):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(f"assets/sfx/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def filtered_noise(n, lo, hi, tilt=0.0):
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    gain = 1 / (1 + (f / hi) ** 4) * (f / (f + lo + 1e-9))
    gain *= (np.maximum(f, 1) / 100.0) ** (-tilt)
    return np.fft.irfft(spec * gain, n)


def tone(t, hz):
    # Round to a whole number of cycles over the loop so it wraps cleanly.
    cycles = round(hz * t[-1]) or 1
    return np.sin(2 * np.pi * cycles * t / t[-1])


dur = 2.0
n = int(SR * dur)
t = np.arange(n) / SR * (dur / (dur - 1 / SR))

# Fred: a soft, puttering cart rocket. Low rumble that chugs 12 times a second.
rumble = filtered_noise(n, 40, 320, 0.5)
chug = 0.65 + 0.35 * (0.5 + 0.5 * tone(t, 12))
save("boost_fred", rumble * chug + 0.25 * tone(t, 70) * chug, 0.45)

# Doppel-Fred: the same rocket but darker, with a slow eerie wobble.
dark = filtered_noise(n, 30, 200, 0.7)
wob = 0.7 + 0.3 * tone(t, 1.5)
save("boost_doppel", dark * wob + 0.2 * tone(t, 55) * wob + 0.08 * tone(t, 82.5), 0.42)

# Gail: a smooth little turbine. Gentle whine over a soft breathy hiss.
hiss = filtered_noise(n, 150, 900, 0.3)
whine = 0.18 * tone(t, 330) + 0.08 * tone(t, 495) + 0.05 * tone(t, 660)
save("boost_gail", hiss * 0.8 + whine * (0.85 + 0.15 * tone(t, 3)), 0.42)

# Gurney Gary: an electric hospital-bed motor hum, with a heart-monitor blip
# every second.
hum = 0.5 * tone(t, 100) + 0.25 * tone(t, 200) + 0.1 * tone(t, 300)
hum += 0.35 * filtered_noise(n, 60, 500, 0.4)
blip = np.zeros(n)
for start in (0.0, 1.0):
    i0 = int(start * SR); L = int(0.07 * SR)
    env = np.sin(np.linspace(0, np.pi, L))
    blip[i0:i0 + L] += 0.5 * env * np.sin(2 * np.pi * 880 * np.arange(L) / SR)
save("boost_gary", hum * 0.7 + blip, 0.42)

# Scooter Stan: a buzzy little electric scooter motor with a soft putter.
buzz = 0.35 * tone(t, 150) + 0.18 * tone(t, 300) + 0.08 * tone(t, 450)
putter = 0.7 + 0.3 * (0.5 + 0.5 * tone(t, 9))
save("boost_stan", (buzz + 0.4 * filtered_noise(n, 80, 700, 0.4)) * putter, 0.4)

# Kick-in: a soft rising whoosh (replaces the harsh one-shot).
m = int(SR * 0.5)
w = filtered_noise(m, 80, 1200, 0.6)
env = np.minimum(np.linspace(0, 1, m) * 3, 1) * np.linspace(1, 0, m) ** 1.5
save("boost_start", w * env, 0.4)
# Soup can clank: a short metallic ring.
m = int(SR * 0.35)
tt = np.arange(m) / SR
ring = sum(a * np.sin(2 * np.pi * f * tt) * np.exp(-tt * d) for a, f, d in [(1, 1240, 14), (0.6, 1810, 18), (0.4, 2630, 24), (0.3, 3570, 30)])
hit = filtered_noise(m, 500, 4000, 0.0) * np.exp(-tt * 60) * 2
save("can_clank", ring + hit, 0.5)
print("ok")

# Dentures: three quick clacky chomps.
n = int(SR * 0.42)
tt = np.arange(n) / SR
x = np.zeros(n)
for k, at in enumerate((0.0, 0.13, 0.26)):
    i = int(at * SR)
    m = n - i
    e = np.exp(-np.arange(m) / SR * 70)
    click = filtered_noise(m, 900, 5000) * e
    knock = np.sin(2 * np.pi * (260 - 30 * k) * np.arange(m) / SR) * np.exp(-np.arange(m) / SR * 40)
    x[i:] += click * 1.0 + knock * 0.6
save("chomp", x, 0.55)

# Airhorn: a brassy two-note honk that swells for about a second.
n = int(SR * 1.25)
tt = np.arange(n) / SR
env = np.clip(tt / 0.9, 0, 1) ** 1.5 * np.clip((1.25 - tt) / 0.08, 0, 1)
vib = 1 + 0.006 * np.sin(2 * np.pi * 6 * tt)
x = np.zeros(n)
for hz in (415.0, 523.0, 622.0):
    ph = np.cumsum(hz * vib / SR)
    x += (2 * (ph % 1.0) - 1) * 0.5  # sawtooth
x = np.tanh(x * 1.5) * env
save("airhorn", x, 0.6)
