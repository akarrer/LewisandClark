"""Every sound in the game, made here from noise and sines: python tools/build_sounds.py

Nothing is recorded or downloaded, so nothing is owed to anyone. Loops are
crossfaded on themselves, so that they have no seam.
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "audio"


def band(rng, seconds, low, high, tilt=0.0):
    """Noise between two pitches, falling off as frequency**-tilt. It loops as made."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    keep = 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    spec = (rng.normal(size=f.size) + 1j * rng.normal(size=f.size)) * keep * np.maximum(f, 20.0) ** -tilt
    x = np.fft.irfft(spec, n)
    return x / np.sqrt(np.mean(x ** 2))


def sway(rng, seconds, slowest, floor):
    """A slow rise and fall between floor and 1, that also loops."""
    n = int(seconds * RATE)
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (k * t + rng.random())) / k ** 0.5 for k in range(1, slowest + 1))
    x = (x - x.min()) / (x.max() - x.min())
    return floor + (1 - floor) * x


def drops(rng, seconds, each_second, low, high, ring):
    n = int(seconds * RATE)
    x = np.zeros(n)
    for _ in range(int(seconds * each_second)):
        m = int(ring * RATE)
        t = np.arange(m) / RATE
        f = rng.uniform(low, high)
        d = np.sin(2 * np.pi * f * (1 + 1.5 * t) * t) * np.exp(-t * 6 / ring) * rng.uniform(0.1, 1) ** 2
        x[(rng.integers(n) + np.arange(m)) % n] += d
    return x / max(1e-9, np.sqrt(np.mean(x ** 2)))


def save(name, x, peak):
    x = x - x.mean()
    x = np.tanh(x / np.percentile(np.abs(x), 99.7) * 0.9)
    x = x / np.abs(x).max() * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{name:10s} {x.size / RATE:5.1f} s  peak {np.abs(x).max():.2f}  rms {np.sqrt(np.mean(x ** 2)):.3f}")


def main():
    OUT.mkdir(exist_ok=True)
    r = np.random.default_rng(1804)
    save("river", band(r, 9, 180, 900, 0.5) * sway(r, 9, 5, 0.7) + 0.35 * drops(r, 9, 55, 350, 1100, 0.07), 0.5)
    save("wind", band(r, 14, 90, 520, 0.9) * sway(r, 14, 4, 0.25) + 0.12 * band(r, 14, 900, 2600) * sway(r, 14, 6, 0.0), 0.5)
    save("rain", band(r, 8, 900, 7000, 0.35) + 0.5 * drops(r, 8, 260, 1200, 4200, 0.012), 0.5)
    # Four breakers to the loop, each a rush that builds, falls and drags back.
    n = 24 * RATE
    t = np.arange(n) / RATE
    sea = 0.16 * band(r, 24, 60, 700, 0.6)
    for at, loud in ((0.5, 1.0), (6.8, 0.7), (12.4, 0.95), (18.7, 0.8)):
        s = (t - at) % 24
        sea += loud * np.where(s < 1.6, (s / 1.6) ** 2.5, np.exp(-(s - 1.6) / 1.5)) * band(r, 24, 70, 2600, 0.55)
        sea += loud * 0.22 * np.exp(-((s - 4.0) / 1.3) ** 2) * band(r, 24, 1800, 6000, 0.2)
    save("surf", sea, 0.6)
    # A great fall: weight underneath, a roar over it, and the hiss of the spray.
    own = np.random.default_rng(1306)   # so that the rest stay as they were
    fall = 1.0 * band(own, 12, 26, 130, 0.5) * sway(own, 12, 14, 0.72) + 0.85 * band(own, 12, 110, 900, 0.7) * sway(own, 12, 8, 0.82) + 0.28 * band(own, 12, 900, 5200, 0.5) * sway(own, 12, 20, 0.7)
    save("falls", fall, 0.7)
    # Crickets: three of them, never quite together.
    n = 10 * RATE
    t = np.arange(n) / RATE
    song = np.zeros(n)
    for pitch, chirps, loud in ((4150, 21, 1.0), (4480, 17, 0.6), (3900, 24, 0.45)):
        beat = (t * chirps / 10) % 1
        pulse = np.maximum(0, np.sin(2 * np.pi * beat * 4 / 0.45)) * (beat < 0.45)
        song += loud * pulse * np.sin(2 * np.pi * pitch * t)
    save("crickets", song, 0.28)
    # A flintlock: the snap of the lock, the report, and the country answering.
    t = np.arange(int(2.2 * RATE)) / RATE
    shot = band(r, 2.2, 60, 6000, 0.3) * np.exp(-t * 26) * 3 + np.sin(2 * np.pi * 62 * t * np.exp(-t * 2)) * np.exp(-t * 14) * 2.5
    for late, loud in ((0.19, 0.30), (0.43, 0.22), (0.78, 0.13)):
        s = np.clip(t - late, 0, None)
        shot += loud * (t > late) * band(r, 2.2, 80, 900, 0.6) * (1 - np.exp(-s * 40)) * np.exp(-s * 4)
    save("shot", shot * np.minimum(1, t * 900) * np.minimum(1, (2.2 - t) * 6), 0.95)
    t = np.arange(7 * RATE) / RATE
    roll = np.minimum(1, t * 3) * np.exp(-t * 0.62) * sway(r, 7, 22, 0.15)
    save("thunder", band(r, 7, 28, 260, 0.9) * roll * np.minimum(1, (7 - t) * 2), 0.9)
    for i in range(3):
        t = np.arange(int(0.2 * RATE)) / RATE
        step = band(r, 0.2, 90, 1500, 0.5) * np.exp(-t * 34) + 0.35 * band(r, 0.2, 1500, 5200) * np.exp(-((t - 0.05) / 0.03) ** 2)
        save(f"step_{i}", step * np.minimum(1, t * 300) * np.minimum(1, (0.2 - t) * 60), 0.45)
    # A foot put down in water and drawn out of it.
    wet = np.random.default_rng(1805)
    for i in range(3):
        n = int(0.5 * RATE)
        t = np.arange(n) / RATE
        slosh = band(wet, 0.5, 200, 2400, 0.6) * (np.exp(-((t - 0.07) / 0.045) ** 2) + 0.5 * np.exp(-((t - 0.25) / 0.08) ** 2))
        save(f"wade_{i}", (slosh + 0.25 * drops(wet, 0.5, 70, 500, 1700, 0.05) * np.exp(-t * 7)) * np.minimum(1, t * 200) * np.minimum(1, (0.5 - t) * 20), 0.45)
    # A Skirmish: an arrow going over, an arrow in the ground, a ball passing, a blow.
    t = np.arange(int(0.55 * RATE)) / RATE
    save("arrow", band(r, 0.55, 900, 4200, 0.4) * np.exp(-((t - 0.16) / 0.10) ** 2) * (1 + 0.5 * np.sin(2 * np.pi * 38 * t)), 0.5)
    t = np.arange(int(0.3 * RATE)) / RATE
    save("thud", band(r, 0.3, 70, 900, 0.6) * np.exp(-t * 30) * np.minimum(1, t * 900) + 0.5 * np.sin(2 * np.pi * 95 * t) * np.sin(2 * np.pi * 27 * t) * np.exp(-t * 18), 0.5)
    t = np.arange(int(0.4 * RATE)) / RATE
    save("whizz", np.sin(2 * np.pi * (2600 * t - 2300 * t ** 2)) * np.exp(-((t - 0.13) / 0.06) ** 2) + 0.5 * band(r, 0.4, 1500, 6000) * np.exp(-((t - 0.14) / 0.05) ** 2), 0.5)
    t = np.arange(int(0.35 * RATE)) / RATE
    save("struck", np.sin(2 * np.pi * 78 * t * np.exp(-t * 3)) * np.exp(-t * 16) + 0.5 * band(r, 0.35, 120, 1600, 0.5) * np.exp(-t * 40), 0.8)
    return 0


if __name__ == "__main__":
    sys.exit(main())
