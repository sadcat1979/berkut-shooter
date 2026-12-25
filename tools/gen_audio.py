#!/usr/bin/env python3
"""Procedural audio generator for Berkut: Star Frontier.

Creates all SFX and two looping music tracks as 16-bit mono WAV files.
Pure standard library (no numpy required). Run from anywhere:

    python tools/gen_audio.py
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
TAU = math.pi * 2.0
random.seed(20261223)


def write_wav(name, samples, peak=0.88):
    path = os.path.join(OUT, name)
    m = max(1e-9, max(abs(s) for s in samples))
    k = peak / m
    frames = bytearray()
    for s in samples:
        v = int(max(-1.0, min(1.0, s * k)) * 32767)
        frames += struct.pack("<h", v)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(frames))
    print(f"  {name:<20} {len(samples) / SR:5.2f}s  {os.path.getsize(path) // 1024} KB")


def buf(seconds):
    return [0.0] * int(seconds * SR)


def env_ad(t, attack, decay):
    if t < attack:
        return t / attack
    return math.exp(-(t - attack) * decay)


def osc(kind, phase):
    p = phase - math.floor(phase)
    if kind == "sine":
        return math.sin(p * TAU)
    if kind == "tri":
        return 4.0 * abs(p - 0.5) - 1.0
    if kind == "saw":
        return 2.0 * p - 1.0
    if kind == "square":
        return 1.0 if p < 0.5 else -1.0
    return 0.0


def sweep(f0, f1, dur, curve=1.0, kind="sine", decay=30.0, attack=0.003, noise=0.0):
    n = int(dur * SR)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / SR
        k = (t / dur) ** curve
        f = f0 + (f1 - f0) * k
        phase += f / SR
        s = osc(kind, phase)
        if noise > 0.0:
            s = s * (1.0 - noise) + random.uniform(-1.0, 1.0) * noise
        out[i] = s * env_ad(t, attack, decay)
    return out


def noise_burst(dur, decay, lowpass=1.0, attack=0.002, sub_f0=0.0, sub_f1=0.0, sub_gain=0.0):
    n = int(dur * SR)
    out = [0.0] * n
    lp = 0.0
    phase = 0.0
    for i in range(n):
        t = i / SR
        white = random.uniform(-1.0, 1.0)
        lp += (white - lp) * lowpass
        s = lp * env_ad(t, attack, decay)
        if sub_gain > 0.0:
            f = sub_f0 + (sub_f1 - sub_f0) * (t / dur)
            phase += f / SR
            s += math.sin(phase * TAU) * sub_gain * env_ad(t, 0.004, decay * 0.7)
        out[i] = s
    return out


def mix_into(dst, src, at_sec, gain=1.0, wrap=False):
    start = int(at_sec * SR)
    n = len(dst)
    for i, s in enumerate(src):
        j = start + i
        if wrap:
            j %= n
        elif j >= n:
            break
        dst[j] += s * gain


def concat(*parts):
    out = []
    for p in parts:
        out.extend(p)
    return out


# ----------------------------------------------------------------------------
# SFX
# ----------------------------------------------------------------------------
def gen_sfx():
    print("SFX:")
    # Player shot: crisp descending laser chirp
    a = sweep(1750, 520, 0.085, curve=0.55, kind="square", decay=42.0, noise=0.18)
    b = sweep(2600, 900, 0.06, curve=0.5, kind="sine", decay=55.0)
    mix_into(a, b, 0.0, 0.45)
    write_wav("shoot.wav", a, 0.55)

    # Enemy shot: lower, duller
    a = sweep(640, 190, 0.13, curve=0.7, kind="saw", decay=26.0, noise=0.10)
    b = sweep(320, 110, 0.13, curve=0.7, kind="sine", decay=22.0)
    mix_into(a, b, 0.0, 0.6)
    write_wav("enemy_shoot.wav", a, 0.5)

    # Hit spark
    a = noise_burst(0.06, 90.0, lowpass=0.55)
    b = sweep(2400, 1100, 0.05, curve=0.6, kind="square", decay=70.0)
    mix_into(a, b, 0.0, 0.35)
    write_wav("hit.wav", a, 0.45)

    # Small explosion
    a = noise_burst(0.34, 15.0, lowpass=0.22, sub_f0=150, sub_f1=45, sub_gain=0.9)
    b = noise_burst(0.12, 45.0, lowpass=0.7)
    mix_into(a, b, 0.0, 0.5)
    write_wav("explode_small.wav", a, 0.8)

    # Big explosion
    a = noise_burst(1.0, 5.2, lowpass=0.12, attack=0.004, sub_f0=110, sub_f1=28, sub_gain=1.0)
    b = noise_burst(0.45, 12.0, lowpass=0.45)
    c = noise_burst(0.15, 30.0, lowpass=0.85)
    mix_into(a, b, 0.0, 0.55)
    mix_into(a, c, 0.0, 0.35)
    write_wav("explode_big.wav", a, 0.92)

    # Player hit
    a = sweep(760, 70, 0.55, curve=0.7, kind="saw", decay=6.5, noise=0.25)
    b = noise_burst(0.45, 9.0, lowpass=0.3, sub_f0=120, sub_f1=40, sub_gain=0.7)
    mix_into(a, b, 0.0, 0.7)
    write_wav("player_hit.wav", a, 0.85)

    # Wave start sting (A4 - E5 - A5)
    out = buf(0.62)
    for i, semi in enumerate([0, 7, 12]):
        f = 440.0 * 2 ** (semi / 12.0)
        note = sweep(f, f, 0.34, kind="square", decay=11.0, attack=0.004)
        note2 = sweep(f * 2, f * 2, 0.34, kind="tri", decay=14.0, attack=0.004)
        mix_into(note, note2, 0.0, 0.4)
        mix_into(out, note, i * 0.085, 0.5)
    write_wav("wave_start.wav", out, 0.5)

    # Wave clear sting (A4 - C5 - E5 - A5)
    out = buf(0.8)
    for i, semi in enumerate([0, 3, 7, 12]):
        f = 440.0 * 2 ** (semi / 12.0)
        note = sweep(f, f, 0.5, kind="tri", decay=8.0, attack=0.004)
        note2 = sweep(f, f, 0.5, kind="sine", decay=6.0, attack=0.004)
        mix_into(note, note2, 0.0, 0.6)
        mix_into(out, note, i * 0.075, 0.45)
    write_wav("wave_clear.wav", out, 0.5)

    # Boss alarm: two-tone siren
    dur = 1.7
    n = int(dur * SR)
    out = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 392.0 if (t * 3.2) % 1.0 < 0.5 else 311.0
        ph += f / SR
        s = osc("saw", ph) * 0.55 + osc("square", ph * 0.5) * 0.25
        g = min(1.0, t / 0.08) * min(1.0, (dur - t) / 0.25)
        out[i] = s * g
    write_wav("boss_alarm.wav", out, 0.55)

    # Boss phase change: heavy impact + rising sweep
    out = buf(0.9)
    a = noise_burst(0.75, 5.0, lowpass=0.14, sub_f0=95, sub_f1=32, sub_gain=1.0)
    b = sweep(110, 880, 0.65, curve=1.6, kind="saw", decay=3.2, attack=0.08)
    mix_into(out, a, 0.0, 0.9)
    mix_into(out, b, 0.08, 0.35)
    write_wav("boss_phase.wav", out, 0.9)

    # Victory fanfare
    out = buf(2.6)
    chord = [0, 4, 7, 12, 16, 19]
    for i, semi in enumerate([0, 4, 7, 12]):
        f = 440.0 * 2 ** (semi / 12.0)
        note = sweep(f, f, 0.3, kind="square", decay=10.0, attack=0.004)
        mix_into(out, note, i * 0.11, 0.42)
    for semi in chord:
        f = 440.0 * 2 ** (semi / 12.0)
        note = sweep(f, f, 1.8, kind="tri", decay=2.2, attack=0.03)
        note2 = sweep(f * 1.003, f * 1.003, 1.8, kind="saw", decay=2.4, attack=0.05)
        mix_into(note, note2, 0.0, 0.3)
        mix_into(out, note, 0.5, 0.4)
    bass = sweep(110, 110, 1.8, kind="tri", decay=2.0, attack=0.02)
    mix_into(out, bass, 0.5, 0.7)
    write_wav("victory.wav", out, 0.85)

    # Game over: descending minor chords
    out = buf(2.0)
    seq = [(0, 0.0), (-2, 0.28), (-4, 0.56), (-5, 0.84)]
    for root, at in seq:
        for semi in (root, root + 3, root + 7, root + 12):
            f = 440.0 * 2 ** (semi / 12.0)
            note = sweep(f, f * 0.985, 0.95, kind="saw", decay=3.0, attack=0.01)
            mix_into(out, note, at, 0.28)
        bass = sweep(110.0 * 2 ** (root / 12.0), 110.0 * 2 ** (root / 12.0), 0.95, kind="tri", decay=2.6)
        mix_into(out, bass, at, 0.55)
    write_wav("game_over.wav", out, 0.8)


# ----------------------------------------------------------------------------
# Music
# ----------------------------------------------------------------------------
def midi_freq(semi_from_a4):
    return 440.0 * 2 ** (semi_from_a4 / 12.0)


def add_note(track, start, dur, freq, kind, amp, attack, decay, detune=0.0, vibrato=0.0):
    """Adds a note to a cyclic buffer (wrap-around = seamless loop)."""
    n = len(track)
    start_i = int(start * SR) % n
    count = int(dur * SR)
    ph = 0.0
    for i in range(count):
        t = i / SR
        if t < dur - 0.03:
            g = min(1.0, t / attack) if attack > 0 else 1.0
            g *= math.exp(-max(0.0, t - attack) * decay)
        else:
            g = max(0.0, 1.0 - (t - (dur - 0.03)) / 0.03) * math.exp(-max(0.0, t - attack) * decay)
        f = freq * (1.0 + detune * math.sin(t * TAU * 0.7)) if vibrato else freq
        ph += f / SR
        track[(start_i + i) % n] += osc(kind, ph) * g * amp


def add_noise(track, start, dur, amp, decay, highpass=0.0):
    n = len(track)
    start_i = int(start * SR) % n
    count = int(dur * SR)
    lp = 0.0
    for i in range(count):
        t = i / SR
        w = random.uniform(-1.0, 1.0)
        if highpass > 0.0:
            lp += (w - lp) * highpass
            s = w - lp
        else:
            s = w
        g = min(1.0, t / 0.002) * math.exp(-t * decay)
        track[(start_i + i) % n] += s * g * amp


def add_kick(track, start, amp):
    n = len(track)
    start_i = int(start * SR) % n
    count = int(0.22 * SR)
    ph = 0.0
    for i in range(count):
        t = i / SR
        f = 48.0 + 110.0 * math.exp(-t * 34.0)
        ph += f / SR
        g = math.exp(-t * 13.0) * min(1.0, t / 0.002)
        track[(start_i + i) % n] += math.sin(ph * TAU) * g * amp


def lowpass_track(track, k):
    lp = 0.0
    for i in range(len(track)):
        lp += (track[i] - lp) * k
        track[i] = lp


def gen_music():
    print("Music:")
    bpm = 120.0
    beat = 60.0 / bpm
    bars = 16
    length = bars * 4 * beat  # 32 s
    n = int(length * SR)

    bass = [0.0] * n
    pad = [0.0] * n
    arp = [0.0] * n
    drums = [0.0] * n
    lead = [0.0] * n

    # Am, Am, F, G | Am, C, F, E   (second half repeats with variation)
    prog_a = [[0, 3, 7], [0, 3, 7], [-4, 0, 3], [-2, 2, 5],
              [0, 3, 7], [3, 7, 10], [-4, 0, 3], [-5, -1, 2]]
    roots_a = [0, 0, -4, -2, 0, 3, -4, -5]

    for bar in range(bars):
        t0 = bar * 4 * beat
        part_b = bar >= 8
        ci = bar % 8
        root = roots_a[ci]
        chord = prog_a[ci]

        # --- Bass: driving 8ths with octave jumps
        for step in range(8):
            t = t0 + step * beat * 0.5
            semi = root - 24 + (12 if step in (3, 7) else 0)
            f = midi_freq(semi)
            acc = 1.0 if step % 2 == 0 else 0.72
            add_note(bass, t, beat * 0.5 * 0.92, f, "saw", 0.34 * acc, 0.004, 7.5)
            add_note(bass, t, beat * 0.5 * 0.92, f * 0.5, "square", 0.16 * acc, 0.004, 6.0)
            if part_b and step % 2 == 1:
                add_note(bass, t + beat * 0.25, beat * 0.25 * 0.9, f * 2.0, "saw", 0.16, 0.003, 14.0)

        # --- Pad: slow swelling chord
        for semi in chord:
            f = midi_freq(semi - 12)
            add_note(pad, t0, 4 * beat * 1.05, f, "saw", 0.075, 0.35, 0.9, detune=0.004)
            add_note(pad, t0, 4 * beat * 1.05, f * 1.005, "tri", 0.085, 0.3, 0.9, detune=0.003)
            if part_b:
                add_note(pad, t0, 4 * beat * 1.05, f * 2.0, "tri", 0.035, 0.4, 0.8)

        # --- Arpeggio: 16th notes through chord
        pattern = [0, 1, 2, 1, 0, 2, 1, 2, 0, 1, 2, 1, 0, 2, 1, 2]
        for step in range(16):
            if not part_b and bar < 2 and step % 2 == 1:
                continue  # sparse intro
            t = t0 + step * beat * 0.25
            semi = chord[pattern[step]] + 12 + (12 if part_b else 0)
            f = midi_freq(semi)
            amp = (0.13 if not part_b else 0.16) * (1.0 if step % 4 == 0 else 0.72)
            add_note(arp, t, beat * 0.25 * 1.6, f, "square", amp, 0.003, 13.0)
            # dotted-eighth echo
            add_note(arp, t + beat * 0.75, beat * 0.25 * 1.6, f, "square", amp * 0.38, 0.003, 13.0)
            add_note(arp, t + beat * 1.5, beat * 0.25 * 1.6, f, "square", amp * 0.16, 0.003, 13.0)

        # --- Drums
        for b in range(4):
            t = t0 + b * beat
            if b in (0, 2) or (part_b and b == 3 and bar % 2 == 1):
                add_kick(drums, t, 0.95)
            if b in (1, 3) and (bar >= 2):
                add_noise(drums, t, 0.16, 0.30 if part_b else 0.22, 22.0, highpass=0.25)
                add_note(drums, t, 0.12, 190.0, "tri", 0.25, 0.002, 26.0)
            for h in range(2):
                ht = t + h * beat * 0.5
                if (bar >= 2) or h == 1:
                    add_noise(drums, ht, 0.045, 0.12 if h == 0 else 0.08, 70.0, highpass=0.75)

        # --- Lead hook in second half
        if part_b:
            hook = [(0.0, 12), (0.5, 10), (1.0, 7), (1.5, 10), (2.0, 12), (2.5, 15), (3.0, 12), (3.5, 10)]
            for off, semi in hook:
                t = t0 + off * beat
                f = midi_freq(semi + (0 if bar % 2 == 0 else 0))
                add_note(lead, t, beat * 0.45, f, "saw", 0.10, 0.01, 5.5, vibrato=True)
                add_note(lead, t + beat * 0.5, beat * 0.45, f, "tri", 0.06, 0.01, 6.5)

    # Gentle filtering / mixing
    lowpass_track(bass, 0.35)
    lowpass_track(pad, 0.10)
    lowpass_track(arp, 0.55)
    lowpass_track(lead, 0.40)

    mix = [0.0] * n
    for i in range(n):
        mix[i] = (bass[i] * 0.95 + pad[i] * 0.9 + arp[i] * 0.85 + drums[i] * 0.8 + lead[i] * 0.9)
    write_wav("music.wav", mix, 0.82)

    # ------------------------------------------------------------------
    # Boss theme: faster, darker, 144 BPM, 8 bars (~13.3 s)
    # ------------------------------------------------------------------
    bpm = 144.0
    beat = 60.0 / bpm
    bars = 8
    length = bars * 4 * beat
    n = int(length * SR)

    bass = [0.0] * n
    pad = [0.0] * n
    arp = [0.0] * n
    drums = [0.0] * n
    lead = [0.0] * n

    # Dm, Dm, Bb, C | Dm, F, Gm, A
    prog = [[-7, -4, 0], [-7, -4, 0], [1, 5, 8], [3, 7, 10],
            [-7, -4, 0], [-4, 0, 3], [-2, 1, 5], [0, 4, 7]]
    roots = [-7, -7, 1, 3, -7, -4, -2, 0]

    for bar in range(bars):
        t0 = bar * 4 * beat
        root = roots[bar]
        chord = prog[bar]

        # Bass: relentless 16ths
        for step in range(16):
            t = t0 + step * beat * 0.25
            semi = root - 24 + (12 if step in (2, 6, 10, 14) else 0)
            f = midi_freq(semi)
            acc = 1.0 if step % 4 == 0 else (0.8 if step % 2 == 0 else 0.6)
            add_note(bass, t, beat * 0.25 * 0.9, f, "saw", 0.36 * acc, 0.003, 10.0)
            add_note(bass, t, beat * 0.25 * 0.9, f * 0.5, "square", 0.18 * acc, 0.003, 8.0)

        # Pad: dark chord
        for semi in chord:
            f = midi_freq(semi - 12)
            add_note(pad, t0, 4 * beat * 1.03, f, "saw", 0.085, 0.2, 1.0, detune=0.006)
            add_note(pad, t0, 4 * beat * 1.03, f * 1.006, "saw", 0.07, 0.25, 1.0, detune=0.005)

        # Arp: 16th stabs, two octaves
        pattern = [0, 2, 1, 2, 0, 2, 1, 2, 0, 2, 1, 2, 0, 2, 1, 2]
        for step in range(16):
            t = t0 + step * beat * 0.25
            semi = chord[pattern[step]] + 12
            f = midi_freq(semi)
            amp = 0.14 * (1.0 if step % 4 == 0 else 0.68)
            add_note(arp, t, beat * 0.25 * 1.4, f, "square", amp, 0.002, 16.0)
            add_note(arp, t + beat * 0.5, beat * 0.25 * 1.4, f, "square", amp * 0.3, 0.002, 16.0)

        # Drums: four-on-the-floor + snare + hats
        for b in range(4):
            t = t0 + b * beat
            add_kick(drums, t, 1.0)
            if b in (1, 3):
                add_noise(drums, t, 0.18, 0.36, 20.0, highpass=0.22)
                add_note(drums, t, 0.12, 200.0, "tri", 0.28, 0.002, 24.0)
            for h in range(4):
                ht = t + h * beat * 0.25
                add_noise(drums, ht, 0.035, 0.11 if h % 2 == 0 else 0.065, 85.0, highpass=0.8)

        # Lead: menacing motif
        motif = [(0.0, 0), (0.5, 0), (1.0, -2), (1.5, 0), (2.0, 3), (2.5, 2), (3.0, 0), (3.5, -2)]
        for off, semi in motif:
            t = t0 + off * beat
            f = midi_freq(semi + 12)
            add_note(lead, t, beat * 0.48, f, "saw", 0.13, 0.008, 6.0, vibrato=True)
            add_note(lead, t, beat * 0.48, f * 1.005, "square", 0.05, 0.008, 7.0)
            add_note(lead, t + beat * 0.75, beat * 0.48, f, "saw", 0.045, 0.008, 6.0)

    lowpass_track(bass, 0.4)
    lowpass_track(pad, 0.12)
    lowpass_track(arp, 0.6)
    lowpass_track(lead, 0.45)

    mix = [0.0] * n
    for i in range(n):
        mix[i] = (bass[i] * 0.95 + pad[i] * 0.9 + arp[i] * 0.82 + drums[i] * 0.78 + lead[i] * 0.95)
    write_wav("music_boss.wav", mix, 0.85)


if __name__ == "__main__":
    gen_sfx()
    gen_music()
    print("Done.")
