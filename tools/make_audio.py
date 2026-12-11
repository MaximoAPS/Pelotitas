#!/usr/bin/env python3
"""Genera todo el audio de Pelotitas (SFX y música) por síntesis. Original del proyecto, sin samples externos.
Uso: python3 tools/make_audio.py  -> escribe assets/audio/sfx/*.wav y assets/audio/music/*.wav
"""
import os, wave
import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def t_of(d):
    return np.arange(int(SR * d)) / SR


def env(n, a=0.005, d=0.2, curve=4.0):
    t = np.arange(n) / SR
    att = np.clip(t / max(a, 1e-4), 0, 1)
    dec = np.exp(-curve * np.clip(t - a, 0, None) / max(d, 1e-4))
    return att * dec


def sine_sweep(f0, f1, d, shape=1.0):
    t = t_of(d)
    k = (t / d) ** shape
    f = f0 + (f1 - f0) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def square(f, t, duty=0.5):
    return np.where((t * f) % 1.0 < duty, 1.0, -1.0)


def tri(f, t):
    return 2 * np.abs(2 * ((t * f) % 1.0) - 1) - 1


def noise(n):
    return rng.uniform(-1, 1, n)


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def write(path, x, peak=0.85):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = np.clip(x / m * peak, -1, 1)
    data = (x * 32767).astype("<i2").tobytes()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)


def sfx():
    out = os.path.join(ROOT, "sfx")
    d = 0.32; n = int(SR * d)
    # Disparos por elemento.
    fire = lowpass(noise(n), 2500) * env(n, 0.005, 0.18) + 0.5 * sine_sweep(420, 140, d) * env(n, 0.002, 0.12)
    water = sine_sweep(260, 820, 0.18, 0.6) * env(int(SR * 0.18), 0.003, 0.1)
    water = np.concatenate([water, 0.5 * sine_sweep(320, 900, 0.12, 0.6) * env(int(SR * 0.12), 0.002, 0.06)])
    earth = sine_sweep(160, 55, d) * env(n, 0.002, 0.16) + 0.35 * lowpass(noise(n), 700) * env(n, 0.001, 0.08)
    air = sine_sweep(700, 1900, 0.25, 0.5) * env(int(SR * 0.25), 0.02, 0.14) + 0.25 * lowpass(noise(int(SR * 0.25)), 4000) * env(int(SR * 0.25), 0.01, 0.1)
    for i, x in enumerate([fire, water, earth, air]):
        write(f"{out}/shoot_{i}.wav", x, 0.6)
    n = int(SR * 0.25)
    write(f"{out}/hit.wav", 0.8 * sine_sweep(220, 70, 0.25) * env(n, 0.001, 0.12) + 0.6 * lowpass(noise(n), 3000) * env(n, 0.001, 0.05))
    n = int(SR * 0.4); t = t_of(0.4)
    f = 180 + 260 * np.exp(-t * 18) + 18 * np.sin(2 * np.pi * 22 * t) * np.exp(-t * 6)
    write(f"{out}/bonk.wav", np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.002, 0.28))
    n = int(SR * 0.3)
    write(f"{out}/wall.wav", sine_sweep(110, 45, 0.3) * env(n, 0.001, 0.15) + 0.5 * lowpass(noise(n), 1200) * env(n, 0.001, 0.04))
    n = int(SR * 0.6)
    write(f"{out}/explode.wav", lowpass(noise(n), 1500) * env(n, 0.003, 0.35) + 0.6 * sine_sweep(120, 35, 0.6) * env(n, 0.002, 0.3), 0.7)
    n = int(SR * 0.35)
    write(f"{out}/whoosh.wav", lowpass(noise(n), 1800) * np.sin(np.pi * np.arange(n) / n) ** 2, 0.5)
    n = int(SR * 0.06)
    write(f"{out}/click.wav", square(1200, t_of(0.06), 0.3) * env(n, 0.001, 0.03), 0.35)
    write(f"{out}/back.wav", square(700, t_of(0.06), 0.3) * env(n, 0.001, 0.03), 0.35)
    n = int(SR * 0.12)
    write(f"{out}/beep.wav", tri(660, t_of(0.12)) * env(n, 0.002, 0.08), 0.5)
    n = int(SR * 0.4)
    write(f"{out}/go.wav", tri(1320, t_of(0.4)) * env(n, 0.002, 0.25), 0.55)
    n = int(SR * 0.3)
    write(f"{out}/ready.wav", tri(988, t_of(0.3)) * env(n, 0.002, 0.15) * 0.5, 0.3)

    def notes_seq(freqs, step, wave_fn=tri, tail=0.4):
        total = int(SR * (step * len(freqs) + tail))
        x = np.zeros(total)
        for i, fq in enumerate(freqs):
            s = int(SR * step * i); dd = step + tail; m = int(SR * dd)
            seg = wave_fn(fq, t_of(dd)) * env(m, 0.003, dd * 0.5)
            x[s:s + m] += seg[: total - s]
        return x
    write(f"{out}/levelup.wav", notes_seq([523, 659, 784, 1047, 1319], 0.08), 0.6)
    write(f"{out}/win.wav", notes_seq([523, 659, 784, 659, 784, 1047], 0.11, lambda f, t: 0.6 * square(f, t, 0.25) + tri(f, t)), 0.55)
    write(f"{out}/lose.wav", notes_seq([392, 370, 349, 262], 0.18), 0.5)
    write(f"{out}/unlock.wav", notes_seq([784, 1175, 1568], 0.06), 0.5)


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def music(name, bpm, prog, arp_pattern, bass_oct=36, lead=None, drums=True, swing=0.0):
    beat = 60.0 / bpm
    bars = len(prog)
    total = int(SR * beat * 4 * bars)
    x = np.zeros(total + SR)
    def add(start_s, seg):
        s = int(start_s * SR)
        x[s:s + len(seg)] += seg[: len(x) - s]
    for b, chord in enumerate(prog):
        bar0 = b * 4 * beat
        root = chord[0]
        # Bajo: corcheas.
        for k in range(8):
            fq = mtof(bass_oct + root + (12 if k % 4 == 3 else 0))
            d = beat * 0.45
            add(bar0 + k * beat / 2, 0.5 * tri(fq, t_of(d)) * env(int(SR * d), 0.003, d * 0.8, 2.5))
        # Arpegio: semicorcheas.
        for k in range(16):
            idx = arp_pattern[k % len(arp_pattern)]
            note = 60 + root + chord[1][idx % len(chord[1])] + 12 * (idx // len(chord[1]))
            d = beat * 0.24
            off = swing * beat / 4 if k % 2 else 0
            add(bar0 + k * beat / 4 + off, 0.16 * square(mtof(note), t_of(d), 0.25) * env(int(SR * d), 0.002, d * 0.6, 3))
        if lead:
            for (pos, length, note) in lead[b % len(lead)]:
                d = beat * length
                v = 0.22 * (tri(mtof(note), t_of(d)) + 0.3 * square(mtof(note), t_of(d), 0.5)) * env(int(SR * d), 0.01, d, 1.2)
                add(bar0 + pos * beat, v)
        if drums:
            for k in range(4):
                n = int(SR * 0.25)
                kick = sine_sweep(150, 40, 0.25) * env(n, 0.001, 0.12)
                add(bar0 + k * beat, 0.7 * kick)
                if k in (1, 3):
                    m = int(SR * 0.18)
                    add(bar0 + k * beat, 0.35 * lowpass(noise(m), 5000) * env(m, 0.001, 0.07))
                for h in (0.5,):
                    m = int(SR * 0.04)
                    add(bar0 + (k + h) * beat, 0.12 * noise(m) * env(m, 0.001, 0.015))
    # Cola al principio para que el loop no corte.
    tail = x[total:]
    x = x[:total]
    x[: len(tail)] += tail
    write(os.path.join(ROOT, "music", name + ".wav"), x, 0.6)


if __name__ == "__main__":
    sfx()
    MAJ = [0, 4, 7]; MIN = [0, 3, 7]
    # Menú: tranquilo, Do mayor (I - vi - IV - V).
    music("menu", 96, [(0, MAJ + [11]), (9, MIN + [10]), (5, MAJ + [11]), (7, MAJ + [10])] * 2,
          [0, 1, 2, 3, 2, 1, 0, 2], drums=False,
          lead=[[(0, 1.5, 76), (1.5, 0.5, 74), (2, 2, 72)], [(0, 1, 72), (1, 1, 69), (2, 2, 76)], [(0, 1.5, 77), (1.5, 0.5, 76), (2, 2, 72)], [(0, 2, 74), (2, 2, 71)]])
    # Combate: enérgico, La menor (i - VI - III - VII).
    music("battle", 132, [(9, MIN), (5, MAJ), (0, MAJ), (7, MAJ)] * 2, [0, 2, 1, 2, 3, 2, 1, 2], swing=0.0,
          lead=[[(0, 0.5, 81), (0.5, 0.5, 84), (1, 1, 83), (2, 0.5, 79), (2.5, 1.5, 81)], [(0, 1, 77), (1, 1, 81), (2, 2, 84)],
                [(0, 0.5, 79), (0.5, 0.5, 84), (1, 1, 88), (2, 2, 86)], [(0, 1, 83), (1, 1, 79), (2, 2, 83)]])
    print("ok")
