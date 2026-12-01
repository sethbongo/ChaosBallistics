"""
Chaos Ballistics - procedural audio generator (arcade fighting-game soundtrack).

Synthesizes every sound effect and music track used by the game and writes
them to assets/audio/*.wav (24 kHz, 16-bit mono). Music loops are rendered
with their reverb tail folded back to the start and carry a RIFF "smpl" loop
chunk, so Godot loops them seamlessly. All audio is original work (CC0).

Tracks:
  music_menu    dark electronic, 96 BPM, A minor (loop)
  music_battle  electronic rock, 150 BPM, E minor (loop)
  music_boss    orchestral-electronic hybrid, 140 BPM, D minor (loop)
  music_victory short triumphant arcade theme (one-shot)
  music_defeat  dark dramatic sting (one-shot)

Usage:  python tools/gen_audio.py      (needs numpy + scipy)
"""
import os
import struct
import wave

import numpy as np
from scipy import signal

SR = 24000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(2026)


# ----------------------------------------------------------------------------- DSP helpers

def t_of(d):
    return np.arange(int(SR * d)) / SR


def env_adsr(n, a=0.005, d=0.1, s=0.6, r=0.1):
    out = np.zeros(n)
    A, D, R = int(a * SR), int(d * SR), int(r * SR)
    S = max(0, n - A - D - R)
    i = 0
    out[i:i + A] = np.linspace(0, 1, A, endpoint=False) if A else []
    i += A
    out[i:i + D] = np.linspace(1, s, D, endpoint=False)[: max(0, min(D, n - i))]
    i += D
    out[i:i + S] = s
    i += S
    rem = n - i
    if rem > 0:
        out[i:] = np.linspace(s, 0, rem)
    return out


def perc(n, decay):
    return np.exp(-np.arange(n) / (decay * SR))


def osc(freq, dur, kind="saw", detune=0.0, phase=None):
    t = t_of(dur)
    f = np.broadcast_to(np.asarray(freq, dtype=float), t.shape) * (1 + detune)
    ph = np.cumsum(f) / SR + (rng.random() if phase is None else phase)
    if kind == "saw":
        return 2 * (ph % 1.0) - 1
    if kind == "square":
        return np.where((ph % 1.0) < 0.5, 1.0, -1.0)
    if kind == "pulse":
        return np.where((ph % 1.0) < 0.25, 1.0, -1.0)
    if kind == "tri":
        return 2 * np.abs(2 * (ph % 1.0) - 1) - 1
    return np.sin(2 * np.pi * ph)


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


def lp(x, fc, order=2):
    fc = min(max(fc, 20), SR / 2 - 100)
    b, a = signal.butter(order, fc / (SR / 2), "low")
    return signal.lfilter(b, a, x)


def hp(x, fc, order=2):
    b, a = signal.butter(order, min(fc, SR / 2 - 100) / (SR / 2), "high")
    return signal.lfilter(b, a, x)


def bp(x, lo, hi, order=2):
    b, a = signal.butter(order, [lo / (SR / 2), min(hi, SR / 2 - 100) / (SR / 2)], "band")
    return signal.lfilter(b, a, x)


def sweep_lp(x, f0, f1):
    """Time-varying low-pass (filter sweep) in short blocks."""
    out = np.zeros_like(x)
    blk = 256
    zi = None
    n = len(x)
    for i in range(0, n, blk):
        fc = f0 + (f1 - f0) * (i / max(1, n))
        b, a = signal.butter(2, min(max(fc, 30), SR / 2 - 200) / (SR / 2), "low")
        if zi is None:
            zi = signal.lfilter_zi(b, a) * 0
        seg, zi = signal.lfilter(b, a, x[i:i + blk], zi=zi)
        out[i:i + blk] = seg
    return out


def drive(x, amt):
    return np.tanh(x * amt) / np.tanh(amt)


def reverb(x, secs=1.4, mix=0.25, damp=3000):
    n = int(secs * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / (secs * SR / 6.0))
    ir = lp(ir, damp)
    ir[0] = 0
    wet = signal.fftconvolve(x, ir)[: len(x)]
    wet /= (np.max(np.abs(wet)) or 1)
    return x * (1 - mix) + wet * mix * (np.max(np.abs(x)) or 1)


def delay(x, secs, fb=0.35, mix=0.3):
    d = int(secs * SR)
    y = x.copy()
    for k in range(1, 5):
        if d * k >= len(x):
            break
        y[d * k:] += x[:-d * k] * (fb ** k) * mix / 0.35
    return y


def note(n):
    names = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7,
             "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
    nm, octv = (n[:-1], int(n[-1]))
    return 440.0 * 2 ** ((names[nm] + 12 * (octv + 1) - 69) / 12)


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def save(name, x, peak=0.9, loop=False):
    x = norm(x, peak)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    n = len(x)
    chunks = [b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16),
              b"data" + struct.pack("<I", len(data)) + data]
    if loop:
        # smpl chunk: one forward loop over the whole file
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
        chunks.append(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
    body = b"WAVE" + b"".join(chunks)
    with open(path, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", len(body)) + body)


class Track:
    """A timeline that instruments are mixed into; renders a seamless loop."""

    def __init__(self, bpm, bars, tail=2.5):
        self.bpm = bpm
        self.beat = 60.0 / bpm
        self.bars = bars
        self.length = int(self.beat * 4 * bars * SR)
        self.buf = {}
        self.tail = int(tail * SR)

    def bus(self, name):
        if name not in self.buf:
            self.buf[name] = np.zeros(self.length + self.tail + SR * 2)
        return self.buf[name]

    def put(self, name, x, beat_pos, gain=1.0):
        b = self.bus(name)
        i = int(beat_pos * self.beat * SR)
        if i >= len(b):
            return
        n = min(len(x), len(b) - i)
        b[i:i + n] += x[:n] * gain

    def mixdown(self, sends, loop=True):
        total = np.zeros_like(next(iter(self.buf.values())))
        for name, b in self.buf.items():
            g, rv = sends.get(name, (1.0, 0.0))
            y = b * g
            if rv > 0:
                y = reverb(y, 1.6, rv)
            total += y
        if loop:
            out = total[: self.length].copy()
            tail = total[self.length:self.length + self.tail]
            out[: len(tail)] += tail
            return out
        return total[: self.length + self.tail]


# ----------------------------------------------------------------------------- instruments

def kick(gain=1.0):
    n = int(0.32 * SR)
    t = np.arange(n) / SR
    f = 45 + 120 * np.exp(-t * 28)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
    click = hp(noise(0.01), 3000) * 0.4
    body[: len(click)] += click
    return drive(body * gain, 1.8)


def snare():
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    nz = bp(noise(0.28), 1200, 8000) * np.exp(-t * 14)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30) * 0.7
    return drive(nz + tone, 1.6)


def hat(open_=False):
    d = 0.22 if open_ else 0.05
    return hp(noise(d), 7000) * perc(int(d * SR), d / (2.5 if open_ else 4)) * 0.5


def crash():
    d = 1.8
    return hp(noise(d), 4500) * perc(int(d * SR), 0.5) * 0.45


def tom(f0=120, d=0.5, taiko=False):
    n = int(d * SR)
    t = np.arange(n) / SR
    f = f0 * (0.6 + 0.4 * np.exp(-t * 10))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * (5 if taiko else 9))
    skin = lp(noise(d), 1500) * np.exp(-t * 25) * (0.6 if taiko else 0.3)
    return drive(body + skin, 2.0 if taiko else 1.4)


def bass(freq, dur, cutoff=700, dist=2.0):
    x = osc(freq, dur, "saw") + osc(freq / 2, dur, "square") * 0.5
    x = sweep_lp(x, cutoff * 2, cutoff * 0.6)
    return drive(x * env_adsr(len(x), 0.004, 0.08, 0.7, 0.04), dist)


def power_chord(root, dur, mute=False, gain=1.0):
    """Distorted guitar: root + fifth + octave, through tanh drive and a cabinet-ish band-pass."""
    f = note(root) if isinstance(root, str) else root
    x = sum(osc(f * r, dur, "saw", detune=dt) for r, dt in ((1, 0), (1.5, 0.002), (2, -0.003), (1, 0.004)))
    x = drive(x * 0.8, 7.0)
    x = bp(x, 90, 3200 if not mute else 1400)
    e = env_adsr(len(x), 0.003, 0.05 if mute else 0.2, 0.15 if mute else 0.75, 0.03 if mute else 0.12)
    if mute:
        e *= perc(len(x), 0.09)
    return x * e * gain


def supersaw(freq, dur, cutoff=4200, vib=True):
    t = t_of(dur)
    f = np.full(len(t), freq)
    if vib:
        f = f * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.15) * 4, 0, 1))
    x = sum(osc(f, dur, "saw", detune=d) for d in (-0.012, -0.006, 0, 0.006, 0.012)) / 3
    return lp(x, cutoff) * env_adsr(len(x), 0.01, 0.1, 0.8, 0.08)


def pluck(freq, dur, kind="pulse", cutoff=3000):
    x = osc(freq, dur, kind)
    return lp(x, cutoff) * perc(len(x), 0.12)


def pad(freqs, dur, cutoff=1400, attack=0.6):
    x = sum(osc(f, dur, "saw", detune=d) for f in freqs for d in (-0.005, 0.005))
    return lp(x / len(freqs), cutoff) * env_adsr(int(dur * SR), attack, 0.5, 0.85, 0.6)


def strings(freq, dur, cutoff=2600):
    t = t_of(dur)
    f = freq * (1 + 0.004 * np.sin(2 * np.pi * 5 * t))
    x = sum(osc(f, dur, "saw", detune=d) for d in (-0.008, 0, 0.008))
    return lp(x, cutoff) * env_adsr(len(x), 0.05, 0.1, 0.9, 0.08)


def brass(freqs, dur):
    x = sum(osc(f, dur, "saw") for f in freqs)
    e = env_adsr(int(dur * SR), 0.02, 0.15, 0.7, 0.1)
    return sweep_lp(x, 600, 3000) * e / len(freqs)


# ----------------------------------------------------------------------------- music

def chord_notes(name, octv=3):
    root = name.rstrip("m5")
    minor = name.endswith("m")
    r = note(root + str(octv))
    third = r * (2 ** ((3 if minor else 4) / 12))
    return r, third, r * 1.5


def music_menu():
    tr = Track(96, 16)
    prog = ["Am", "F", "Dm", "E"] * 2           # 2 bars each
    for i, ch in enumerate(prog):
        b0 = i * 8
        r, th, fi = chord_notes(ch, 3)
        tr.put("pad", pad([r, th, fi, r * 2], tr.beat * 8, 1100), b0, 0.5)
        # pulsing bass eighths with a slow filter opening across the loop
        for k in range(16):
            tr.put("bass", bass(r / 2, tr.beat * 0.45, 380 + 40 * i, 1.6), b0 + k * 0.5, 0.55)
        # arpeggio (16ths) through chord tones, delayed
        arp = [r * 2, th * 2, fi * 2, r * 4, fi * 2, th * 2]
        for k in range(32):
            if i >= 1:
                tr.put("arp", pluck(arp[k % len(arp)], 0.2, "pulse", 2400), b0 + k * 0.25, 0.22)
        if i >= 2:
            for k in range(8):
                if k % 4 == 0:
                    tr.put("drums", kick(0.9), b0 + k)
                if k % 4 == 2:
                    tr.put("snare", snare(), b0 + k, 0.8)
                tr.put("drums", hat(), b0 + k + 0.5, 0.6)
                if k % 2 == 1:
                    tr.put("drums", hat(), b0 + k + 0.75, 0.35)
    mel = [("E5", 2), ("D5", 1), ("C5", 1), ("B4", 3), ("-", 1), ("A4", 2), ("C5", 1), ("E5", 1), ("D5", 2), ("G#4", 2),
           ("A4", 2), ("B4", 1), ("C5", 1), ("D5", 3), ("-", 1), ("F5", 2), ("E5", 1), ("D5", 1), ("E5", 4)]
    pos = 32
    for n_, d_ in mel:
        if n_ != "-":
            tr.put("lead", supersaw(note(n_), tr.beat * d_ * 0.95, 2400), pos, 0.28)
        pos += d_
    out = tr.mixdown({"pad": (1, 0.35), "bass": (1, 0), "arp": (1, 0.3), "drums": (1, 0.05), "snare": (1, 0.45), "lead": (1, 0.35)})
    out = delay(out, tr.beat * 0.75, 0.3, 0.15)
    save("music_menu", out, 0.85, loop=True)


def music_battle():
    tr = Track(150, 16)
    riff = ["E", "E", "C", "D", "E", "E", "G", "F#"]       # bar roots
    for bar in range(16):
        b0 = bar * 4
        root = riff[bar % 8]
        f = note(root + "2")
        # drums: driving rock beat with fills
        for k in range(8):
            pos = b0 + k * 0.5
            if k in (0, 3, 4) or (bar % 4 == 3 and k == 7):
                tr.put("kick", kick(1.0), pos)
            if k in (2, 6):
                tr.put("snare", snare(), pos)
            tr.put("hats", hat(k % 2 == 1 and bar % 2 == 1), pos, 0.7)
        if bar % 4 == 3:
            for k in range(4):
                tr.put("snare", snare(), b0 + 3 + k * 0.25, 0.6 + k * 0.1)
        if bar % 8 == 0:
            tr.put("hats", crash(), b0, 0.9)
        # palm-muted chugs with open accents on beat 1
        for k in range(8):
            mute = not (k == 0 or (bar % 2 == 1 and k == 6))
            tr.put("gtr", power_chord(f * 2, tr.beat * (0.48 if mute else 1.0), mute, 0.9), b0 + k * 0.5)
        # bass doubles the guitar an octave down
        for k in range(8):
            tr.put("bass", bass(f, tr.beat * 0.45, 600, 2.4), b0 + k * 0.5, 0.75)
    # lead riff in the second half
    lead = [("B4", 1), ("D5", 0.5), ("E5", 1.5), ("G5", 1), ("F#5", 0.5), ("E5", 0.5), ("D5", 1), ("B4", 2),
            ("C5", 1), ("E5", 0.5), ("G5", 1.5), ("A5", 1), ("G5", 0.5), ("F#5", 0.5), ("D5", 1), ("E5", 2),
            ("B4", 1), ("D5", 0.5), ("E5", 1.5), ("G5", 1), ("B5", 1), ("A5", 1), ("G5", 2),
            ("A5", 1), ("G5", 0.5), ("F#5", 0.5), ("E5", 1), ("D5", 1), ("E5", 4)]
    pos = 32
    for n_, d_ in lead:
        tr.put("lead", supersaw(note(n_), tr.beat * d_ * 0.92, 5000), pos, 0.32)
        pos += d_
    out = tr.mixdown({"kick": (1.1, 0), "snare": (0.9, 0.25), "hats": (0.5, 0.1), "gtr": (0.55, 0.1), "bass": (0.7, 0), "lead": (0.9, 0.3)})
    save("music_battle", out, 0.88, loop=True)


def music_boss():
    tr = Track(140, 16)
    prog = ["Dm", "Bb", "Gm", "A"]
    for bar in range(16):
        b0 = bar * 4
        ch = prog[(bar // 2) % 4]
        r, th, fi = chord_notes(ch, 3)
        if ch == "A":
            th = r * 2 ** (4 / 12)
        # strings ostinato (16ths)
        arp = [r, fi, r * 2, fi, th * 2, fi, r * 2, fi]
        for k in range(16):
            tr.put("str", strings(arp[k % 8] * 2, tr.beat * 0.24, 3200), b0 + k * 0.25, 0.22)
        # sustained low strings / choir pad
        if bar % 2 == 0:
            tr.put("pad", pad([r / 2, r, th, fi], tr.beat * 8, 900, 0.3), b0, 0.5)
            tr.put("brass", brass([r, th, fi], tr.beat * 0.9), b0, 0.6)
            tr.put("brass", brass([r, th, fi], tr.beat * 0.45), b0 + 1.5, 0.5)
            tr.put("hits", tom(70, 1.2, True), b0, 1.0)
        # taiko + electronic kit
        for k in range(8):
            pos = b0 + k * 0.5
            if k in (0, 3, 5):
                tr.put("drums", kick(1.0), pos)
            if k in (2, 6):
                tr.put("snare", snare(), pos)
            tr.put("drums", hat(), pos, 0.4)
        for k, p_ in enumerate((2.5, 3.0, 3.25, 3.5)):
            if bar % 2 == 1:
                tr.put("hits", tom(110 - k * 10, 0.6, True), b0 + p_, 0.8)
        for k in range(8):
            tr.put("bass", bass(r / 2, tr.beat * 0.45, 500, 2.0), b0 + k * 0.5, 0.6)
        if bar % 4 == 0:
            tr.put("drums", crash(), b0, 0.8)
    mel = [("D5", 2), ("A4", 1), ("D5", 1), ("F5", 2), ("E5", 1), ("D5", 1), ("C#5", 3), ("A4", 1), ("E5", 4),
           ("F5", 2), ("G5", 1), ("A5", 1), ("Bb5", 2), ("A5", 1), ("G5", 1), ("A5", 4), ("C#6", 2), ("D6", 2)]
    pos = 32
    for n_, d_ in mel:
        tr.put("lead", supersaw(note(n_), tr.beat * d_ * 0.95, 4200) * 0.6 + strings(note(n_), tr.beat * d_ * 0.95) * 0.4, pos, 0.35)
        pos += d_
    out = tr.mixdown({"str": (0.8, 0.3), "pad": (0.8, 0.4), "brass": (0.9, 0.3), "hits": (1.0, 0.35), "drums": (0.9, 0.1),
                      "snare": (0.9, 0.3), "bass": (0.7, 0), "lead": (1.0, 0.35)})
    save("music_boss", out, 0.88, loop=True)


def music_victory():
    tr = Track(140, 3, tail=1.5)
    hits = [("C", 0, 0.5), ("C", 0.5, 0.5), ("Bb", 1.0, 1.0), ("C", 2.0, 2.0), ("F", 4.0, 1.0), ("G", 5.0, 1.0), ("C", 6.0, 4.0)]
    for root, pos, d in hits:
        f = note(root + "3")
        tr.put("gtr", power_chord(f, tr.beat * d * 0.98, False, 1.0), pos)
        tr.put("bass", bass(f / 2, tr.beat * d * 0.9, 800, 2.0), pos, 0.7)
        tr.put("kick", kick(), pos)
        tr.put("brass", brass([f * 2, f * 2 * 2 ** (4 / 12), f * 3], tr.beat * d), pos, 0.5)
    for k in range(4):
        tr.put("snare", snare(), 3.0 + k * 0.25, 0.5 + k * 0.12)
    tr.put("kick", crash(), 0)
    tr.put("kick", crash(), 6.0)
    mel = [("G5", 0.5), ("G5", 0.5), ("F5", 1.0), ("G5", 2.0), ("A5", 1.0), ("B5", 1.0), ("C6", 4.0)]
    pos = 0
    for n_, d_ in mel:
        tr.put("lead", supersaw(note(n_), tr.beat * d_ * 0.95, 5000), pos, 0.35)
        pos += d_
    out = tr.mixdown({"gtr": (0.6, 0.15), "bass": (0.7, 0), "kick": (1, 0.1), "snare": (1, 0.3), "brass": (0.8, 0.3), "lead": (1, 0.35)}, loop=False)
    save("music_victory", out, 0.88)


def music_defeat():
    tr = Track(70, 2, tail=2.5)
    tr.put("pad", pad([note("D2"), note("A2"), note("D3"), note("F3")], tr.beat * 8, 700, 0.4), 0, 0.7)
    tr.put("hits", tom(55, 2.5, True), 0, 1.0)
    tr.put("hits", tom(50, 2.5, True), 4, 0.9)
    mel = [("A4", 1), ("G4", 1), ("F4", 1), ("E4", 1), ("D4", 3)]
    pos = 0.5
    for n_, d_ in mel:
        tr.put("lead", strings(note(n_), tr.beat * d_ * 0.95, 1800), pos, 0.5)
        pos += d_
    tr.put("gtr", power_chord(note("D2"), tr.beat * 4, False, 0.6), 4)
    out = tr.mixdown({"pad": (0.8, 0.5), "hits": (1, 0.5), "lead": (1, 0.5), "gtr": (0.5, 0.4)}, loop=False)
    save("music_defeat", out, 0.85)


# ----------------------------------------------------------------------------- sound effects

def mixs(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def effects():
    # UI: retro arcade blips
    save("ui_click", osc(1320, 0.045, "square") * perc(int(0.045 * SR), 0.02) * 0.6 + osc(1980, 0.045, "square") * perc(int(0.045 * SR), 0.008) * 0.3, 0.55)
    save("ui_back", osc(np.linspace(700, 380, int(0.08 * SR)), 0.08, "square") * perc(int(0.08 * SR), 0.04), 0.5)
    save("turn", mixs(osc(880, 0.09, "square") * perc(int(0.09 * SR), 0.05), np.concatenate([np.zeros(int(0.08 * SR)), osc(1318, 0.14, "square") * perc(int(0.14 * SR), 0.07)])), 0.45)
    save("coin", mixs(osc(988, 0.07, "square") * 0.8, np.concatenate([np.zeros(int(0.07 * SR)), osc(1319, 0.3, "square") * perc(int(0.3 * SR), 0.12)])), 0.45)
    notes = [523, 659, 784, 1047, 1319, 1568]
    save("unlock", mixs(*[np.concatenate([np.zeros(int(0.055 * SR * i)), osc(f, 0.18, "square") * perc(int(0.18 * SR), 0.08)]) for i, f in enumerate(notes)]), 0.45)
    # launches
    w = noise(0.28)
    save("shot_light", mixs(sweep_lp(w, 6000, 500) * perc(len(w), 0.1), osc(np.linspace(220, 60, int(0.14 * SR)), 0.14, "sine") * perc(int(0.14 * SR), 0.05)), 0.8)
    save("shot_heavy", drive(mixs(osc(np.linspace(110, 35, int(0.35 * SR)), 0.35, "sine") * perc(int(0.35 * SR), 0.12) * 1.3, sweep_lp(noise(0.3), 2500, 300) * perc(int(0.3 * SR), 0.08)), 2.0), 0.9)
    t = t_of(0.4)
    fm = np.sin(2 * np.pi * np.cumsum(600 + 900 * np.sin(2 * np.pi * 37 * t) * np.exp(-t * 6)) / SR)
    save("shot_magic", mixs(fm * perc(len(t), 0.12) * 0.6, hp(noise(0.4), 4000) * perc(len(t), 0.06) * 0.5, osc(np.linspace(300, 1400, len(t)), 0.4, "saw") * perc(len(t), 0.1) * 0.25), 0.75)
    r = noise(0.6)
    save("rocket", mixs(lp(r, 1800) * env_adsr(len(r), 0.01, 0.2, 0.6, 0.3), osc(np.linspace(80, 260, len(r)), 0.6, "saw") * perc(len(r), 0.25) * 0.4, drive(osc(np.linspace(140, 40, int(0.2 * SR)), 0.2, "sine") * perc(int(0.2 * SR), 0.06), 2)), 0.85)
    # impacts
    def explosion(d, deep):
        n = noise(d)
        boom = sweep_lp(n, 3500, 120) * perc(len(n), d / 4)
        sub = osc(np.linspace(deep * 2.2, deep * 0.5, int(d * 0.7 * SR)), d * 0.7, "sine") * perc(int(d * 0.7 * SR), d / 5)
        crack = hp(noise(0.03), 2000) * 1.2
        return reverb(drive(mixs(boom, sub * 1.4, crack), 2.5), 1.2, 0.22, 2200)
    save("explosion_small", explosion(0.7, 70), 0.9)
    save("explosion_big", explosion(1.5, 55), 0.95)
    def punch(hi=1.0):
        n = int(0.22 * SR)
        thump = osc(np.linspace(160 * hi, 50, n), 0.22, "sine") * perc(n, 0.06)
        smack = bp(noise(0.22), 800, 6000) * perc(n, 0.025) * 1.3
        return drive(mixs(thump * 1.2, smack), 3.0)
    save("hit", punch(), 0.9)
    t = t_of(0.8)
    ring = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-k * t) for f, a, k in ((1860, 1.0, 6), (2790, 0.6, 8), (4150, 0.4, 11)))
    save("headshot", reverb(mixs(punch(1.4) * 1.3, ring * 0.35, hp(noise(0.05), 3000) * perc(int(0.05 * SR), 0.01) * 1.5), 0.8, 0.2), 0.95)
    t = t_of(0.35)
    clank = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-k * t) for f, a, k in ((420, 1, 18), (1130, 0.6, 22), (2410, 0.4, 30)))
    save("bounce", mixs(clank, bp(noise(0.05), 1500, 6000) * perc(int(0.05 * SR), 0.01)), 0.75)
    save("boing", mixs(clank * 0.8, osc(np.linspace(300, 160, len(t)), 0.35, "tri") * perc(len(t), 0.08) * 0.5), 0.7)
    t = t_of(0.5)
    ping = np.sin(2 * np.pi * np.cumsum(np.linspace(3200, 1900, len(t))) / SR) * np.exp(-t * 8)
    save("metal", mixs(ping * 0.6, clank[: len(t)] if len(clank) >= len(t) else clank), 0.7)
    t = t_of(0.7)
    save("special", mixs(osc(np.linspace(120, 900, len(t)), 0.7, "saw") * env_adsr(len(t), 0.05, 0.3, 0.6, 0.2) * 0.5,
                         sweep_lp(noise(0.7), 300, 6000) * env_adsr(len(t), 0.1, 0.3, 0.5, 0.2) * 0.6), 0.75)
    c_ = noise(0.7)
    spikes = (rng.random(len(c_)) > 0.982).astype(float)
    spikes = np.convolve(spikes, np.exp(-np.arange(240) / 30.0), mode="same")
    buzz = osc(np.full(len(c_), 110), 0.7, "saw") * (0.5 + 0.5 * osc(np.full(len(c_), 13), 0.7, "square"))
    save("lightning", mixs(hp(c_, 1200) * spikes * 1.2, lp(buzz, 2000) * perc(len(c_), 0.3) * 0.5, lp(noise(0.7), 200) * perc(len(c_), 0.2)), 0.85)
    t = t_of(1.6)
    gong = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-k * t) for f, a, k in ((73, 1, 1.6), (110, 0.7, 2), (174, 0.5, 2.6), (277, 0.3, 3.5)))
    swell = hp(noise(1.6), 2500) * np.clip(t / 0.5, 0, 1) ** 3 * np.exp(-np.clip(t - 0.5, 0, None) * 9) * 0.5
    save("finish", reverb(mixs(drive(gong, 1.5), swell, kick(1.2) * 1.2), 1.6, 0.3), 0.92)
    save("victory", reverb(mixs(kick(1.2), crash() * 0.6, power_chord("C3", 0.9) * 0.7), 1.0, 0.2), 0.9)
    save("defeat", reverb(mixs(tom(50, 1.5, True), power_chord("D2", 1.2) * 0.4), 1.4, 0.35), 0.85)
    s = noise(0.5)
    save("splash", lp(s, 1600) * env_adsr(len(s), 0.01, 0.1, 0.5, 0.3) * (0.6 + 0.4 * np.sin(2 * np.pi * 22 * t_of(0.5))), 0.7)
    save("pop", mixs(osc(np.linspace(500, 120, int(0.09 * SR)), 0.09, "sine") * perc(int(0.09 * SR), 0.025), hp(noise(0.02), 2500) * 0.4), 0.7)
    cr = noise(0.9)
    save("crumble", drive(lp(cr, 700) * (0.4 + 0.6 * (rng.random(len(cr)) > 0.96)) * env_adsr(len(cr), 0.02, 0.3, 0.5, 0.4) + osc(np.linspace(80, 40, len(cr)), 0.9, "sine") * perc(len(cr), 0.3) * 0.6, 2.0), 0.8)
    save("lava", hp(noise(0.6), 3000) * env_adsr(int(0.6 * SR), 0.02, 0.2, 0.6, 0.3) * (0.7 + 0.3 * (rng.random(int(0.6 * SR)) > 0.9)), 0.5)
    # voices: aggressive formant grunts (pitch-shifted per fighter in game)
    def voice(f0, f1, dur, formants):
        t = t_of(dur)
        f = np.geomspace(f0, f1, len(t))
        src = drive(osc(f, dur, "saw") + osc(f * 1.01, dur, "saw"), 1.5)
        y = sum(bp(src, lo, hi) * g for lo, hi, g in formants)
        y += bp(noise(dur), 2000, 6000) * 0.15 * perc(len(t), 0.03)
        return y * env_adsr(len(t), 0.01, 0.06, 0.8, 0.08)
    save("voice_attack", voice(170, 130, 0.26, ((500, 900, 1.0), (1100, 1600, 0.6), (2300, 3000, 0.3))), 0.7)
    save("voice_hurt", voice(200, 110, 0.3, ((350, 700, 1.0), (900, 1300, 0.5), (2200, 2800, 0.2))), 0.7)
    save("ko", reverb(mixs(punch(0.8) * 1.4, tom(45, 1.5, True), crash() * 0.4), 1.4, 0.3), 0.95)


if __name__ == "__main__":
    effects()
    music_menu()
    music_battle()
    music_boss()
    music_victory()
    music_defeat()
    print("audio written to", os.path.normpath(OUT))
