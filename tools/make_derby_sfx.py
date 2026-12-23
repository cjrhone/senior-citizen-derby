"""Rebuild the original arcade cues and seamless vehicle loops. Requires NumPy."""
from pathlib import Path
import wave
import numpy as np

DEST = Path(__file__).resolve().parents[1] / "assets" / "sfx"
RATE = 44100
TAU = 2 * np.pi
rng = np.random.default_rng(559)


def time(duration):
    return np.arange(round(RATE * duration)) / RATE


def save(name, signal, peak=0.83, loop=False):
    signal = signal - signal.mean()
    if not loop:
        signal[:72] *= np.linspace(0, 1, 72)
        signal[-440:] *= np.linspace(1, 0, 440)
    signal = np.tanh(signal / np.max(np.abs(signal)) * 1.4)
    samples = np.round(signal * (32767 * peak / np.max(np.abs(signal)))).astype("<i2")
    with wave.open(str(DEST / (name + ".wav")), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(samples.tobytes())


def noise(t, center, width):
    # Periodic band-limited noise. No loop seam, even at half speed.
    bins = np.fft.rfftfreq(len(t), 1 / RATE)
    spectrum = np.exp(-0.5 * ((bins - center) / width) ** 2)
    spectrum *= np.minimum(1, bins / 55)
    y = np.fft.irfft(spectrum * np.exp(1j * rng.uniform(0, TAU, len(bins))), n=len(t))
    return y / np.std(y)


def note(t, hz, start=0, decay=12, bend=0, bright=0.23):
    u = np.maximum(0, t - start)
    phase = TAU * hz * (u + bend * (1 - np.exp(-22 * u)) / 22)
    env = (1 - np.exp(-670 * u)) * np.exp(-u * decay)
    return env * (np.sin(phase) + bright * np.sin(phase * 2.004) +
                  bright * 0.48 * np.cos(phase * 3.02) * np.exp(-6 * u))


def jingle(name, freqs, spacing, decay, length, bend=0.035):
    t = time(length)
    x = sum(note(t, f, i * spacing, decay, bend) for i, f in enumerate(freqs))
    save(name, x + noise(t, 2200, 1300) * np.exp(-170 * t) * 0.11, 0.69)


DEST.mkdir(exist_ok=True, parents=True)
# Five notes of a C major pentatonic scale underpin the menus and pickups.
jingle("ui_move", [523, 784], 0.026, 38, 0.17)
jingle("ui_accept", [523, 659, 1046], 0.052, 16, 0.43)
jingle("ui_back", [659, 392], 0.046, 22, 0.29, -0.08)
jingle("candy_pickup", [880, 1319, 1760], 0.035, 22, 0.32, -0.23)
jingle("item_ready", [392, 523, 784, 1046], 0.045, 14, 0.55)
jingle("checkpoint", [523, 659], 0.043, 20, 0.25)
jingle("grid_tick", [262, 523], 0.019, 15, 0.32, 0.18)
jingle("grid_go", [523, 659, 784, 1046], 0.032, 9, 0.68)
for i, hz in enumerate([392, 523, 659], 1):
    t = time(0.45)
    chime = note(t, hz, decay=11, bend=-0.44) + note(t, hz * 1.5, 0.077, 13, -0.18)
    save(f"drift_{i}", chime + 0.42 * note(t, hz * 2, 0.102, 11), 0.72)

# Two contrasting impacts. A rubbery suspension knock, then sheet metal chatter.
t = time(0.43)
hit = note(t, 76, decay=18, bend=2.8) + 0.55 * noise(t, 210, 140) * np.exp(-26 * t)
save("suspension", hit + note(t, 182, 0.052, 27, -0.4) * 0.42)
t = time(0.71)
hit = sum(note(t, f, start, decay, 0.014) * weight for f, start, decay, weight in [
    (167, 0, 9, 1), (336, 0.014, 12, 0.44), (450, 0.045, 11, 0.34),
    (763, 0.023, 12, 0.23), (1028, 0.09, 19, 0.25), (1201, 0.16, 18, 0.13)])
save("metal_crumple", hit + noise(t, 1740, 900) * 0.51 * np.exp(-16 * t))

# A quick intake of air and a pitch dive for the camera cutaway.
t = time(0.85)
swish = noise(t, 1240, 830) * np.exp(-((t - 0.107) / 0.07) ** 2)
wind = noise(t, 240, 155) * np.exp(-((t - 0.19) / 0.156) ** 2)
save("cutaway", 0.30 * swish + 0.43 * wind + note(t, 58, 0.109, 5.3, 2.5))

# Integer-cycle phase modulation keeps rotating parts continuous over the loop.
t = time(1.0)
wheel = noise(t, 202, 145) * 0.22 + noise(t, 790, 380) * 0.055
wobble = np.sin(TAU * 6 * t) + np.sin(TAU * 15 * t) * 0.4
rattle = sum(note(t, rng.uniform(315, 475), i / 15 + 0.007, 115, 0.39) for i in range(14))
save("casters", wheel * (1 + 0.23 * wobble) + 0.48 * rattle, 0.72, True)
phase = TAU * 124 * t + 0.39 * wobble
motor = np.sin(phase) * 0.48 + np.sin(phase * 2) * 0.28 + np.cos(phase * 5) * 0.08
save("scooter_motor", motor + wheel * 0.52, 0.69, True)
skid = noise(t, 1330, 620) + noise(t, 710, 160) * 0.78 + noise(t, 296, 145) * 0.68
rubber = np.sin(TAU * 760 * t + 3 * np.sin(TAU * 3 * t) + wobble)
save("tire_scrub", (skid + 0.74 * rubber) * (0.95 + 0.14 * wobble), 0.78, True)
