#!/usr/bin/env python3
#
#  Copyright © 2026 Gaoliang Luo. All rights reserved.
#
#  This software and associated documentation are proprietary
#  and confidential. Unauthorized copying, modification,
#  distribution, or use of this software is strictly prohibited.
#
#  Created by Gaoliang Luo.
#
# The promotional videos' sound, synthesised here so every note is ours: an upbeat
# 120 bpm track on the "royal road" progression (Fmaj7 G7 Em7 Am7, loved in Japanese
# and Chinese pop) whose drop lands on the frame the app's icon does, and sound effects
# on the cues each film records (whooshes on cuts, pops on captions, taps, a coin on a
# saving, a bell on a reminder, a hit on the call to action). Writes, per film, the mix
# and an effects-only track (for posts that use a trending sound instead).
#   audio.py cues.json out_prefix
import json
import sys
import numpy as np

SR = 48000
BPM = 120
BEAT = 60 / BPM
BAR = 4 * BEAT
RNG = np.random.default_rng(11)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env_ad(n, attack, decay, sustain=0.0, release=None):
    """Attack, then exponential decay toward `sustain`; `release` fades the last part."""
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    d = sustain + (1 - sustain) * np.exp(-np.maximum(t - attack, 0) / max(decay, 1e-4))
    e = a * d
    if release:
        r = int(release * SR)
        if 0 < r < n:
            e[-r:] *= np.linspace(1, 0, r) ** 2
    return e


def saw(freq, t, phase=0.0):
    x = (t * freq + phase) % 1.0
    return 2 * x - 1


def fft_filter(x, lo=None, hi=None, slope=2):
    """Static band filter in the frequency domain, with gentle (Butterworth-like) slopes."""
    n = len(x)
    size = 1 << int(np.ceil(np.log2(max(n, 2))))
    X = np.fft.rfft(x, size, axis=0)
    f = np.fft.rfftfreq(size, 1 / SR)
    g = np.ones_like(f)
    if hi:
        g *= 1 / np.sqrt(1 + (f / hi) ** (2 * slope))
    if lo:
        g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * slope))
    if X.ndim > 1:
        g = g[:, None]
    return np.fft.irfft(X * g, size, axis=0)[:n]


def sweep_filter(x, cutoff, mode="low", q=0.0):
    """A filter whose cutoff follows `cutoff(t)` (Hz, an array over time), by STFT."""
    win, hop = 2048, 512
    w = np.hanning(win)
    n = len(x)
    pad = np.concatenate([np.zeros(win), x, np.zeros(win)])
    out = np.zeros_like(pad)
    norm = np.zeros_like(pad)
    f = np.fft.rfftfreq(win, 1 / SR)
    for start in range(0, len(pad) - win, hop):
        seg = pad[start:start + win] * w
        center = min(max(start + win // 2 - win, 0), n - 1)
        fc = cutoff[center]
        if mode == "low":
            g = 1 / np.sqrt(1 + (f / fc) ** 4)
            if q:
                g *= 1 + q * np.exp(-((f - fc) / (fc * 0.25)) ** 2)
        else:   # band
            g = np.exp(-((np.log2(np.maximum(f, 1) / fc)) / 0.6) ** 2)
        out[start:start + win] += np.fft.irfft(np.fft.rfft(seg) * g, win) * w
        norm[start:start + win] += w ** 2
    return (out / np.maximum(norm, 1e-6))[win:win + n]


def reverb(x, seconds=1.8, mix=0.25, damp=5000, pre=0.012):
    """Convolution with a decaying stereo noise tail; `x` stereo (n, 2)."""
    n_ir = int(seconds * SR)
    t = np.arange(n_ir) / SR
    ir = RNG.standard_normal((n_ir, 2)) * np.exp(-t / (seconds / 6.9))[:, None]
    ir = fft_filter(ir, hi=damp, slope=1)
    ir[: int(pre * SR)] = 0
    ir /= np.sqrt((ir ** 2).sum(axis=0))
    size = 1 << int(np.ceil(np.log2(len(x) + n_ir)))
    wet = np.fft.irfft(np.fft.rfft(x, size, axis=0) * np.fft.rfft(ir, size, axis=0), size, axis=0)[: len(x)]
    return x * (1 - mix) + wet * mix * 1.6


def pan(mono, p):
    """Constant-power pan, p in -1..1 (a number or an array)."""
    a = (np.asarray(p) + 1) * np.pi / 4
    return np.stack([mono * np.cos(a), mono * np.sin(a)], axis=-1)


def place(bus, sound, at, gain=1.0):
    i = int(round(at * SR))
    if i >= len(bus):
        return
    if i < 0:
        sound = sound[-i:]
        i = 0
    n = min(len(sound), len(bus) - i)
    if sound.ndim == 1:
        sound = np.stack([sound, sound], axis=-1)
    bus[i:i + n] += sound[:n] * gain


# Instruments --------------------------------------------------------------------------

def kick(vel=1.0):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    f = 46 + 110 * np.exp(-t / 0.035)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.28)
    click = fft_filter(RNG.standard_normal(n) * np.exp(-t / 0.004), lo=1500) * 0.35
    return np.tanh((body + click) * 1.6) * vel


def clap(vel=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    noise = RNG.standard_normal(n)
    e = np.zeros(n)
    for k, off in enumerate((0.0, 0.011, 0.022)):
        e += np.exp(-np.maximum(t - off, 0) / 0.006) * (t >= off) * (0.8 if k < 2 else 1)
    e += 0.5 * np.exp(-np.maximum(t - 0.022, 0) / 0.09) * (t >= 0.022)
    return fft_filter(noise * e, lo=900, hi=5200) * vel


def hat(open_=False, vel=1.0):
    n = int((0.32 if open_ else 0.07) * SR)
    t = np.arange(n) / SR
    e = np.exp(-t / (0.11 if open_ else 0.018))
    return fft_filter(RNG.standard_normal(n) * e, lo=7500) * vel


def pluck(freq, dur=0.32, bright=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    tri = 2 * np.abs(saw(freq, t)) - 1
    tone = 0.6 * np.sin(2 * np.pi * freq * t) + 0.4 * tri * bright + 0.12 * saw(freq * 2, t) * bright
    return tone * env_ad(n, 0.002, 0.11, 0.0, release=0.03)


def bell(freq, dur=1.2, vel=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    mod = np.sin(2 * np.pi * freq * 3.5 * t) * 2.2 * np.exp(-t / 0.18)
    tone = np.sin(2 * np.pi * freq * t + mod) * np.exp(-t / (dur * 0.35))
    tone += 0.25 * np.sin(2 * np.pi * freq * 2 * t) * np.exp(-t / 0.15)
    return tone * np.clip(t / 0.003, 0, 1) * vel


def pad_chord(notes, dur, attack=0.08, release=0.25):
    n = int((dur + release) * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for note in notes:
        f = midi(note)
        for d, p in ((-0.11, -0.8), (-0.05, -0.35), (0.0, 0.0), (0.05, 0.35), (0.11, 0.8)):
            v = saw(f * 2 ** (d / 12), t, RNG.random())
            out += pan(v, p) * 0.12
    e = env_ad(n, attack, 10, 1.0)
    rel = int(release * SR)
    e[-rel:] *= np.linspace(1, 0, rel) ** 1.5
    return out * e[:, None]


def bass_note(note, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = midi(note)
    tone = 0.75 * np.sin(2 * np.pi * f * t) + 0.35 * saw(f, t)
    tone = fft_filter(tone, hi=650)
    return tone * env_ad(n, 0.004, 0.22, 0.35, release=0.03)


def noise_sweep(dur, f0, f1, mode="band", shape="up"):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = RNG.standard_normal(n)
    cut = f0 * (f1 / f0) ** (t / dur)
    y = sweep_filter(x, cut, mode=mode)
    if shape == "up":
        e = (t / dur) ** 2.2
    elif shape == "bell":
        e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.6
    else:
        e = np.exp(-t / (dur * 0.3))
    return y * e


# Sound effects ------------------------------------------------------------------------

def sfx(kind):
    if kind == "whoosh":
        d = 0.42
        n = int(d * SR)
        t = np.arange(n) / SR
        x = RNG.standard_normal(n)
        cut = 500 * (5200 / 500) ** np.sin(np.pi * t / d * 0.9)
        y = sweep_filter(x, cut, mode="band") * np.sin(np.pi * t / d) ** 1.8
        return pan(y * 0.9, np.linspace(-0.7, 0.7, n))
    if kind == "suck":
        y = noise_sweep(0.55, 300, 6000, mode="band", shape="up")
        return pan(y * 0.9, 0)
    if kind == "flick":
        n = int(0.06 * SR)
        t = np.arange(n) / SR
        y = fft_filter(RNG.standard_normal(n) * np.exp(-t / 0.012), lo=1800, hi=7000)
        return pan(y * 0.7, RNG.uniform(-0.6, 0.6))
    if kind == "pop":
        n = int(0.09 * SR)
        t = np.arange(n) / SR
        f = 520 + 700 * np.exp(-t / 0.018)
        y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.03)
        y += fft_filter(RNG.standard_normal(n) * np.exp(-t / 0.002), lo=3000) * 0.15
        return pan(y * 0.55, 0)
    if kind == "tap":
        n = int(0.06 * SR)
        t = np.arange(n) / SR
        y = (np.sin(2 * np.pi * 2300 * t) * 0.6 + np.sin(2 * np.pi * 3700 * t) * 0.3) * np.exp(-t / 0.008)
        y += fft_filter(RNG.standard_normal(n) * np.exp(-t / 0.0015), lo=2500) * 0.3
        return pan(y * 0.6, 0.1)
    if kind == "coin":
        out = np.zeros((int(0.9 * SR), 2))
        for k, (note, p) in enumerate(((84, -0.3), (88, 0.1), (91, 0.35), (96, 0.0))):
            place(out, pan(bell(midi(note), 0.6, 0.5 if k < 3 else 0.35), p), k * 0.055)
        return reverb(out, 1.2, 0.3)
    if kind == "ding":
        out = np.zeros((int(1.4 * SR), 2))
        place(out, pan(bell(midi(88), 1.2, 0.6), -0.1), 0.0)
        place(out, pan(bell(midi(95), 1.2, 0.5), 0.1), 0.13)
        return reverb(out, 1.5, 0.3)
    if kind in ("impact", "hit"):
        n = int(1.6 * SR)
        t = np.arange(n) / SR
        f = 32 + 60 * np.exp(-t / 0.09)
        sub = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.5)
        crash = fft_filter(RNG.standard_normal(n) * np.exp(-t / 0.35), lo=2500) * 0.25
        y = pan(np.tanh(sub * 1.5) * 0.9 + crash, 0)
        return reverb(y, 2.2, 0.25)
    raise ValueError(kind)


# The track ----------------------------------------------------------------------------

PROG = [  # (pad voicing, bass root)
    ([53, 57, 60, 64], 41),   # Fmaj7
    ([55, 59, 62, 65], 43),   # G7
    ([52, 55, 59, 62], 40),   # Em7
    ([57, 60, 64, 67], 45),   # Am7
]
FINAL = ([48, 55, 60, 62, 64, 67], 36)   # Cadd9: home, for the call to action
# A two-bar motif on the bell, as (16th step, note, length in 16ths).
MOTIF = [(0, 76, 2), (2, 79, 2), (4, 81, 4), (8, 79, 2), (10, 76, 2), (12, 74, 4), (16, 76, 6), (24, 72, 2), (26, 74, 2), (28, 76, 4)]


def track(duration, drop, outro):
    n = int((duration + 2.5) * SR)
    pad_bus = np.zeros((n, 2))
    arp_bus = np.zeros((n, 2))
    bass_bus = np.zeros((n, 2))
    drum_bus = np.zeros((n, 2))
    lead_bus = np.zeros((n, 2))
    fx_bus = np.zeros((n, 2))
    origin = drop - BAR * np.ceil(drop / BAR)   # bar lines fall on the drop
    kicks = []
    b = 0
    while True:
        bs = origin + b * BAR
        if bs >= duration:
            break
        be = bs + BAR
        in_main = drop - 1e-6 <= bs < outro - 1e-6
        in_intro = bs < drop - 1e-6
        notes, root = PROG[int(round((bs - drop) / BAR)) % 4]
        seg_end = min(be, outro) if bs < outro else be
        if bs < outro:
            place(pad_bus, pad_chord(notes, seg_end - bs, attack=0.35 if in_intro else 0.05), bs, 1.5 if in_intro else 1.0)
            if in_intro:
                # A light pulse under the hook, so the opening never sits still.
                for e8 in range(8):
                    at = bs + e8 * BEAT / 2
                    if at < drop - 0.05:
                        place(drum_bus, pan(hat(vel=0.3 if e8 % 2 else 0.18), 0.2), at, 0.5)
                    if e8 in (2, 6) and drop - BAR - 1e-6 <= at < drop - 0.05:
                        place(drum_bus, pan(clap(0.45), 0.0), at, 0.5)
            # 16th-note arpeggio, an octave up.
            pattern = [0, 1, 2, 3, 2, 1, 2, 3, 0, 2, 1, 3, 2, 1, 3, 2]
            for s in range(16):
                at = bs + s * BEAT / 4
                if at >= seg_end:
                    break
                note = notes[pattern[s]] + 12
                vel = (0.9 if s % 4 == 0 else 0.6) * (0.55 if in_intro else 1.0)
                place(arp_bus, pan(pluck(midi(note), bright=0.6 if in_intro else 1.0) * vel, 0.35 * (1 if s % 2 else -1)), at)
            if in_main:
                for beat in range(4):
                    at = bs + beat * BEAT
                    if at >= seg_end:
                        break
                    place(drum_bus, pan(kick(), 0), at, 0.72)
                    kicks.append(at)
                    if beat in (1, 3):
                        place(drum_bus, pan(clap(), 0.05), at, 0.55)
                    place(drum_bus, pan(hat(vel=0.5), 0.25), at + BEAT / 2, 0.5)
                    place(drum_bus, pan(hat(vel=0.25), -0.2), at + BEAT / 4, 0.4)
                    place(drum_bus, pan(hat(vel=0.25), -0.2), at + 3 * BEAT / 4, 0.4)
                    if beat == 3 and b % 2 == 1:
                        place(drum_bus, pan(hat(True, 0.4), 0.3), at + BEAT / 2, 0.45)
                for e8 in range(8):
                    at = bs + e8 * BEAT / 2
                    if at >= seg_end:
                        break
                    place(bass_bus, pan(bass_note(root + (12 if e8 % 4 == 3 else 0), BEAT / 2 * 0.95), 0), at)
                # The motif over every other pair of bars.
                k = int(round((bs - drop) / BAR))
                if k % 4 in (0, 1):
                    for step, note, length in MOTIF:
                        at = bs - (k % 2) * BAR + step * BEAT / 4
                        if bs <= at < seg_end:
                            place(lead_bus, pan(bell(midi(note), length * BEAT / 4 + 0.5, 0.5), 0.0), at)
        b += 1
    # The call to action: home chord, a last bell phrase, a long tail.
    tail = duration - outro + 1.5
    place(pad_bus, pad_chord(FINAL[0], tail, attack=0.02, release=1.2), outro, 1.1)
    place(bass_bus, pan(bass_note(FINAL[1], 1.2), 0), outro, 1.2)
    for k, note in enumerate((72, 76, 79, 84)):
        place(lead_bus, pan(bell(midi(note), 1.4, 0.55), (-0.3, -0.1, 0.1, 0.3)[k]), outro + 0.25 + k * BEAT / 2)
    # Build into the drop: a rising filtered noise and a swell.
    rise = min(1.8, drop)
    if rise > 0.3:
        place(fx_bus, pan(noise_sweep(rise, 300, 9000, mode="band", shape="up"), 0), drop - rise, 0.5)
    # Intro pad: opens up toward the drop.
    t = np.arange(n) / SR
    cutoff = np.where(t < drop, 350 * (4500 / 350) ** np.clip(t / max(drop, 0.1), 0, 1), 5200)
    cutoff = np.where(t >= outro, 5200 * np.exp(-(t - outro) / 2.5) + 900, cutoff)
    pad_bus = np.stack([sweep_filter(pad_bus[:, 0], cutoff, q=0.6), sweep_filter(pad_bus[:, 1], cutoff, q=0.6)], axis=-1)
    arp_bus = np.stack([sweep_filter(arp_bus[:, 0], cutoff * 1.4), sweep_filter(arp_bus[:, 1], cutoff * 1.4)], axis=-1)
    # Sidechain: pad, arp and bass breathe with the kick.
    duck = np.ones(n)
    for k in kicks:
        i = int(k * SR)
        m = min(n - i, int(0.4 * SR))
        duck[i:i + m] = np.minimum(duck[i:i + m], 1 - 0.6 * np.exp(-np.arange(m) / SR / 0.11))
    duck = duck[:, None]
    # Echo on the arpeggio (dotted eighth), then a shared room.
    delay = int(0.75 * BEAT * SR)
    echo = np.zeros_like(arp_bus)
    echo[delay:] += arp_bus[:-delay] * 0.32
    echo[2 * delay:] += arp_bus[:-2 * delay] * 0.12
    echo = echo[:, ::-1]
    music = (pad_bus * 0.42 * duck + (arp_bus + echo) * 0.30 * duck + bass_bus * 0.55 * duck + drum_bus * 0.75
             + lead_bus * 0.30 + fx_bus * 0.5)
    music = reverb(music, 1.6, 0.18)
    end = int(duration * SR)
    music = music[:end]
    fade = int(0.35 * SR)
    music[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 1.5
    return music


def effects(duration, cues):
    n = int(duration * SR)
    bus = np.zeros((n, 2))
    cache = {}
    gains = {"whoosh": 0.42, "suck": 0.5, "flick": 0.28, "pop": 0.32, "tap": 0.45, "coin": 0.55, "ding": 0.6,
             "impact": 0.75, "hit": 0.7}
    for at, kind, gain in cues:
        if kind not in cache or kind in ("flick",):
            cache[kind] = sfx(kind)
        place(bus, cache[kind], at, gains[kind] * gain)
    return bus


def write_wav(path, x):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype("<i2").tobytes()
    import wave
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def main(cues_path, out_prefix):
    spec = json.load(open(cues_path))
    duration = spec["duration"]
    marks = spec["marks"]
    drop = marks.get("drop", 2.0)
    outro = marks.get("outro", duration - 3)
    music = track(duration, drop, outro)
    fx = effects(duration, spec["cues"])
    mix = np.tanh((music * 0.8 + fx) * 1.1) / np.tanh(1.1)
    write_wav(out_prefix + "_mix.wav", mix * 0.9)
    only = np.tanh(fx * 1.3) / np.tanh(1.3)
    write_wav(out_prefix + "_sfx.wav", only * 0.9)
    print(out_prefix, f"peak mix {np.abs(mix).max():.2f}, rms {np.sqrt((mix ** 2).mean()):.3f}")


if __name__ == "__main__":
    main(*sys.argv[1:3])
