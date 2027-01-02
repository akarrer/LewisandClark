"""Cruzatte's fiddle, bowed here from sines and noise: python tools/build_fiddle.py

The reel is after "Soldier's Joy", which every fiddler of 1804 had and no two
played alike; this setting is our own. The air is newly made for the game.
Nothing is recorded or downloaded.
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "audio"
STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def pitch(name):
    sharp = name.count("#")
    return 440.0 * 2 ** ((STEP[name[0]] + sharp - 9) / 12 + int(name[-1]) - 4)


def abc(text):
    """"D4 F#4:2 A4:.5/" -> [(hertz, beats, drone)]. R is a rest, / lets the open string ring with it."""
    out = []
    for w in text.replace("|", " ").split():
        drone = w.endswith("/")
        name, _, beats = w.rstrip("/").partition(":")
        out.append((0.0 if name == "R" else pitch(name), float(beats or 1), drone))
    return out


def body(f):
    """What the box gives back of each pitch: air, wood, and the brightness of the bridge."""
    g = 0.25 + 0.0 * f
    for mid, wide, loud in ((280, 55, 0.9), (465, 70, 1.0), (560, 90, 0.7), (1000, 260, 0.55), (2500, 750, 0.75), (4200, 900, 0.25)):
        g = g + loud / (1 + ((f - mid) / wide) ** 2)
    return g


def bow(notes, beat, rng, vibrato, bite, push):
    total = sum(b for _, b, _ in notes) * beat + 1.2
    n = int(total * RATE)
    f = np.zeros(n)
    amp = np.zeros(n)
    ring = np.zeros(n)
    at = 0.0
    held = 440.0
    for i, (hz, beats, drone) in enumerate(notes):
        long = beats * beat * (1 + rng.normal() * 0.012)
        a, b = int(at * RATE), min(n, int((at + long) * RATE))
        t = np.arange(b - a) / RATE
        if hz > 0:
            # A finger comes down a shade under the note, and finds it.
            bend = 1 - 0.011 * np.exp(-t / 0.018) * (1 if held != hz else 0.3)
            shake = 1 + vibrato * np.sin(2 * np.pi * (5.3 + rng.normal() * 0.2) * t + rng.random() * 6) * np.clip((t - 0.18) / 0.35, 0, 1)
            f[a:b] = hz * bend * shake * (1 + rng.normal() * 0.0012)
            swell = np.minimum(1, t / bite) * (1 - push * np.cos(np.pi * np.clip(t / long, 0, 1)) * 0.5)
            tail = np.clip((long - t) / 0.035, 0.25, 1)
            loud = (0.86 + 0.14 * rng.random()) * (1.12 if drone else 1.0)
            amp[a:b] = swell * tail * loud
            if drone:
                ring[a:b] = np.minimum(1, t / 0.03) * tail
            held = hz
        else:
            f[a:b] = held
        at += long
    f[f == 0] = held
    soft = np.ones(160) / 160
    amp = np.convolve(amp, soft, "same")
    ring = np.convolve(ring, soft, "same")
    x = voice(f, amp, rng)
    # The open string that lies nearest under the tune.
    low = np.where(f > 500, 440.0, np.where(f > 330, 293.66, 196.0))
    x += 0.34 * voice(low, ring, rng)
    # Rosin: the bow's own hiss, where the bow is moving.
    hiss = np.fft.rfft(rng.normal(size=n))
    q = np.fft.rfftfreq(n, 1 / RATE)
    hiss = np.fft.irfft(hiss * np.exp(-((q - 3300) / 1500) ** 2), n)
    x += 0.035 * hiss / hiss.std() * amp * x.std()
    return x


def voice(f, amp, rng):
    phase = 2 * np.pi * np.cumsum(f * (1 + 0.0006 * np.convolve(rng.normal(size=f.size), np.ones(400) / 20, "same"))) / RATE
    x = np.zeros(f.size)
    for k in range(1, 34):
        h = f * k
        x += np.where(h < RATE * 0.45, body(h) / k ** 1.05, 0) * np.sin(k * phase + (k * k) * 0.35)
    return x * amp


def outdoors(x):
    """A little of it comes back off the bank and the trees."""
    y = x.copy()
    for late, loud in ((0.023, 0.20), (0.041, 0.16), (0.067, 0.12), (0.113, 0.09), (0.171, 0.06), (0.262, 0.035)):
        d = int(late * RATE)
        y[d:] += loud * np.convolve(x, np.ones(6) / 6, "same")[:-d]
    return y


REEL_A = """B4 | A4/ F#4 D4 F#4 A4/ F#4 D4 F#4 | A4/ D5 D5 C#5 D5:2/ C#5 B4 | A4/ F#4 D4 F#4 A4/ F#4 D4 F#4 | G4/ E4 E4 D4 E4:2/ C#5 B4 |
A4/ F#4 D4 F#4 A4/ F#4 D4 F#4 | A4/ D5 D5 C#5 D5:2/ E5 F#5 | G5/ F#5 E5 D5 C#5/ A4 B4 C#5 | D5:2/ D5/ C#5 D5:3/"""
REEL_B = """E5 | F#5:2/ F#5 G5 F#5/ E5 D5 F#5 | E5:2/ E5 F#5 E5/ D5 C#5 E5 | F#5:2/ F#5 G5 F#5/ E5 D5 F#5 | E5/ C#5 A4 B4 C#5:2/ D5 E5 |
F#5/ A5 F#5 G5 F#5/ E5 D5 F#5 | E5/ G5 E5 F#5 E5/ D5 C#5 D5 | E5/ F#5 G5 E5 C#5/ A4 B4 C#5 | D5:2/ D5/ C#5 D5:3/"""
AIR_A = """D4 | F#4:2 A4 | B4:1.5 A4:.5 F#4 | A4:2 D5 | B4:1.5 A4:.5 F#4 | E4:2 D4:.5 E4:.5 | F#4:2 A4 | B4 D5 B4 | A4:1.5 F#4:.5 E4 | D4:2/"""
AIR_B = """A4 | D5:2 E5 | F#5:1.5 E5:.5 D5 | B4:2 D5 | A4:2/ A4 | D5:2 E5 | F#5 A5 F#5 | E5:1.5 D5:.5 B4 | A4:2 F#4 | B4:1.5 A4:.5 F#4 | E4:2 D4:.5 E4:.5 | D4:4/"""


def save(name, x, peak):
    x = x - x.mean()
    x[-int(0.4 * RATE):] *= np.linspace(1, 0, int(0.4 * RATE))
    x = np.tanh(x / np.percentile(np.abs(x), 99.8) * 0.8)
    x = x / np.abs(x).max() * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{name:12s} {x.size / RATE:5.1f} s  rms {np.sqrt(np.mean(x ** 2)):.3f}")


def lean(notes, by):
    """Pairs of quick notes are never quite even: the first is leaned on."""
    out, at = [], 0.0
    for hz, b, d in notes:
        out.append((hz, b + (by if b == 1 and int(round(at)) % 2 == 1 else -by if b == 1 else 0), d))
        at += b
    return out


def main():
    r = np.random.default_rng(1761)
    a, b = lean(abc(REEL_A), 0.09), lean(abc(REEL_B), 0.09)
    save("fiddle_reel", outdoors(bow(a + a + b + b, 0.158, r, 0.0015, 0.018, 0.25)), 0.6)
    save("fiddle_air", outdoors(bow(abc(AIR_A) + abc(AIR_B), 1.0, r, 0.0052, 0.11, -0.25)), 0.6)
    return 0


if __name__ == "__main__":
    sys.exit(main())
