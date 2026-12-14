"""Placeholder gore sounds: crunch (run over) and slice (split in half).
Run from the project root: python3 tools/make_gore_sfx.py"""
import math, random, struct, wave

RATE = 22050


def write(name, samples):
    peak = max(1e-6, max(abs(s) for s in samples))
    with wave.open(f"assets/sfx/{name}.wav", "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.9 * 32767)) for s in samples))


def crunch():
    random.seed(7)
    n = int(RATE * 0.45)
    out = [0.0] * n
    # Low thump.
    for i in range(int(RATE * 0.18)):
        t = i / RATE
        out[i] += math.sin(2 * math.pi * (90 - 200 * t) * t) * math.exp(-t * 22) * 0.9
    # A burst of bony cracks: short clicks of filtered noise.
    for k in range(14):
        start = int(RATE * random.uniform(0.0, 0.25))
        length = int(RATE * random.uniform(0.006, 0.02))
        amp = random.uniform(0.4, 1.0)
        prev = 0.0
        for i in range(length):
            if start + i >= n:
                break
            x = random.uniform(-1, 1)
            prev = prev * 0.3 + x * 0.7
            out[start + i] += prev * amp * (1 - i / length)
    # Squelch tail.
    prev = 0.0
    for i in range(int(RATE * 0.1), n):
        t = (i - RATE * 0.1) / RATE
        prev = prev * 0.92 + random.uniform(-1, 1) * 0.08
        out[i] += prev * 3.0 * math.exp(-t * 9) * (0.6 + 0.4 * math.sin(2 * math.pi * 23 * t))
    return out


def slice_():
    random.seed(3)
    n = int(RATE * 0.6)
    out = [0.0] * n
    # Metallic shing: a few detuned high partials with a fast attack.
    for f in (2400, 3170, 4020):
        for i in range(int(RATE * 0.35)):
            t = i / RATE
            out[i] += math.sin(2 * math.pi * f * t) * math.exp(-t * 14) * 0.25
    # Whoosh of noise sweeping down.
    prev = 0.0
    for i in range(int(RATE * 0.25)):
        t = i / RATE
        a = 0.2 + 0.7 * (t / 0.25)
        prev = prev * a + random.uniform(-1, 1) * (1 - a)
        out[i] += prev * math.sin(math.pi * t / 0.25) * 1.2
    # Wet splat as the halves part.
    prev = 0.0
    for i in range(int(RATE * 0.18), n):
        t = (i - RATE * 0.18) / RATE
        prev = prev * 0.9 + random.uniform(-1, 1) * 0.1
        out[i] += prev * 4.0 * math.exp(-t * 7) * (0.5 + 0.5 * math.sin(2 * math.pi * 17 * t))
    return out


write("crunch", crunch())
write("slice", slice_())
