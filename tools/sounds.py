"""Make Bramble's sounds from scratch: python tools/sounds.py (needs numpy, which
the Python inside Blender has).

Writes art/sounds/*.wav. How loud each one plays is set in src/speech/voice.gd.
"""
import pathlib
import wave

import numpy as np

RATE = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "art" / "sounds"
rng = np.random.default_rng(7)


def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def curve(t, *points):
    """Straight lines between (time, value) points."""
    return np.interp(t, [p[0] for p in points], [p[1] for p in points])


def band(signal, centre, q):
    """A band-pass filter whose centre, in Hz, may change over time."""
    centre = np.broadcast_to(centre, signal.shape)
    low = mid = 0.0
    out = np.empty_like(signal)
    f = 2 * np.sin(np.pi * np.minimum(centre, RATE / 7) / RATE)
    for i, x in enumerate(signal):
        low += f[i] * mid
        high = x - low - mid / q
        mid += f[i] * high
        out[i] = mid
    return out


def noise(t):
    return rng.uniform(-1, 1, len(t))


def buzz(pitch, harmonics):
    """A rough, voice-like tone with a changing pitch."""
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    return sum(np.sin(phase * n) / n for n in range(1, harmonics + 1))


def flap():
    t = times(0.34)
    sweep = curve(t, (0, 200), (0.09, 480), (0.34, 140))
    air = band(band(noise(t), sweep, 1.1), sweep, 1.1)  # twice, to take off the hiss
    return air * curve(t, (0, 0), (0.08, 1), (0.16, 0.5), (0.34, 0))


def inhale():
    t = times(0.62)
    sweep = curve(t, (0, 400), (0.62, 1300))
    air = band(band(noise(t), sweep, 1.8), sweep, 1.8)
    return air * curve(t, (0, 0), (0.45, 1), (0.56, 0.8), (0.62, 0))


def roar():
    t = times(1.35)
    deep = band(noise(t), 130 + 25 * np.sin(t * 31), 1.2) * 2.2
    sweep = curve(t, (0, 450), (0.12, 700), (1.35, 220))
    middle = band(band(noise(t), sweep, 0.9), sweep, 0.9) * 1.6
    flutter = 1 + 0.35 * band(noise(t), 14, 1.5) / 0.05
    crackle = np.zeros(len(t))
    for start in rng.integers(0, len(t) - 400, 75):
        crackle[start:start + 400] += rng.uniform(0.3, 1) * rng.uniform(-1, 1, 400) * np.exp(-np.arange(400) / 45)
    shape = curve(t, (0, 0), (0.07, 1), (0.8, 0.85), (1.35, 0))
    return (np.tanh((deep + middle) * np.clip(flutter, 0.4, 1.6)) + band(crackle, 1700, 0.9) * 0.5) * shape


def clink():
    t = times(0.6)
    out = np.zeros(len(t))
    for delay, strength, base in ((0, 1, 2150), (0.07, 0.6, 2560), (0.16, 0.3, 2310)):
        late = np.maximum(t - delay, 0)
        for ratio, loud, fade in ((1, 1, 9), (1.52, 0.6, 13), (2.43, 0.45, 20), (3.31, 0.25, 30)):
            out += strength * loud * np.sin(2 * np.pi * base * ratio * late) * np.exp(-late * fade) * np.clip(late * 900, 0, 1)
    return out * curve(t, (0, 1), (0.5, 1), (0.6, 0))


def snore():
    t = times(3.0)
    rattle = buzz(curve(t, (0, 62), (0.9, 78), (1.3, 60)), 16)
    flutter = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 27 * t))
    flutter = np.convolve(flutter, np.ones(160) / 160, "same")
    breath_in = (band(rattle, 330, 2.5) + 0.5 * band(noise(t), 520, 1.5)) * flutter
    breath_out = band(noise(t), curve(t, (1.6, 900), (3.0, 420)), 2.0) * 0.45
    return (breath_in * curve(t, (0, 0), (0.45, 0.8), (0.95, 1), (1.25, 0))
            + breath_out * curve(t, (1.55, 0), (1.9, 1), (3.0, 0)))


def chirp():
    t = times(0.3)
    pitch = curve(t, (0, 430), (0.08, 820), (0.17, 690), (0.3, 980)) * (1 + 0.025 * np.sin(2 * np.pi * 34 * t))
    return buzz(pitch, 4) * curve(t, (0, 0), (0.02, 1), (0.13, 0.55), (0.19, 0.9), (0.3, 0))


def growl():
    t = times(0.95)
    throat = buzz(curve(t, (0, 84), (0.3, 104), (0.95, 72)) * (1 + 0.03 * np.sin(2 * np.pi * 9 * t)), 22)
    rough = 0.6 + 0.4 * np.sin(2 * np.pi * 26 * t)
    voice = band(throat, 420, 1.6) + 0.6 * band(throat, 950, 2.0) + 0.3 * band(noise(t), 700, 1.0)
    return np.tanh(1.4 * voice * rough) * curve(t, (0, 0), (0.12, 0.8), (0.4, 1), (0.95, 0))


def yelp():
    t = times(0.26)
    pitch = curve(t, (0, 520), (0.06, 1180), (0.26, 640)) * (1 + 0.02 * np.sin(2 * np.pi * 40 * t))
    return buzz(pitch, 5) * curve(t, (0, 0), (0.015, 1), (0.14, 0.7), (0.26, 0))


def bonk():
    t = times(0.5)
    thud = np.sin(2 * np.pi * np.cumsum(curve(t, (0, 190), (0.1, 75), (0.5, 60))) / RATE) * np.exp(-t * 14)
    knock = band(noise(t), 900, 1.2) * np.exp(-t * 70) * 1.5
    wobble = np.sin(2 * np.pi * np.cumsum(430 + 60 * np.sin(2 * np.pi * 15 * t)) / RATE) * np.exp(-t * 9) * 0.3
    return thud + knock + wobble


def purr():
    t = times(1.2)
    flutter = (0.5 + 0.5 * np.sin(2 * np.pi * 27 * t)) ** 3
    throat = buzz(curve(t, (0, 62), (0.6, 70), (1.2, 60)), 30)
    voice = band(throat, 240, 1.2) + 0.5 * band(noise(t), 450, 1.0)
    return voice * (0.15 + flutter) * curve(t, (0, 0), (0.15, 1), (0.55, 0.8), (0.85, 1), (1.2, 0))


OUT.mkdir(parents=True, exist_ok=True)
for make in (flap, inhale, roar, clink, snore, chirp, growl, yelp, bonk, purr):
    sound = make()
    sound = sound - sound.mean()
    edge = int(0.004 * RATE)  # no clicks at either end
    sound[:edge] *= np.linspace(0, 1, edge)
    sound[-edge:] *= np.linspace(1, 0, edge)
    sound *= 0.85 / np.abs(sound).max()
    with wave.open(str(OUT / f"{make.__name__}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())
    loud = np.sqrt(np.convolve(sound ** 2, np.ones(3200) / 3200, "valid").max())
    spectrum = np.abs(np.fft.rfft(sound)) ** 2
    centre = (spectrum * np.fft.rfftfreq(len(sound), 1 / RATE)).sum() / spectrum.sum()
    print(f"{make.__name__:7} {len(sound) / RATE:.2f} s  loudest 0.1 s {20 * np.log10(loud):6.1f} dB  centre {centre:5.0f} Hz")
