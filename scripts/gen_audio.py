"""Generate original CC0 1.0 retro chiptune SFX and loopable BGM WAV files.

Outputs compact 16-bit mono PCM WAV files into `godot/assets/audio/`.
Usage: python scripts/gen_audio.py
"""

from __future__ import annotations

import math
import pathlib
import random
import struct
import wave

OUT_DIR = pathlib.Path(__file__).resolve().parent.parent / "godot" / "assets" / "audio"
SR = 16000


def write_wav(name: str, samples: list[float], sample_rate: int = SR) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    path = OUT_DIR / f"{name}.wav"
    frames = bytearray()
    for s in samples:
        clamped = max(-1.0, min(1.0, s))
        frames.extend(struct.pack("<h", int(clamped * 32767.0)))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(frames)
    print(f"wrote {path.name} ({len(frames) / 1024:.1f} KB, {len(samples) / sample_rate:.2f}s)")


def osc_square(phase: float, duty: float = 0.5) -> float:
    return 1.0 if (phase % 1.0) < duty else -1.0


def osc_tri(phase: float) -> float:
    p = phase % 1.0
    return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p


def env_ad(t: float, dur: float, attack: float = 0.005, power: float = 1.8) -> float:
    if t < 0.0 or t > dur:
        return 0.0
    if t < attack:
        return t / max(attack, 1e-6)
    rem = max(0.0, 1.0 - (t - attack) / max(dur - attack, 1e-6))
    return rem ** power


def gen_hit(rng: random.Random) -> list[float]:
    dur = 0.075
    n = int(SR * dur)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        freq = 240.0 * (1.0 - 0.68 * (t / dur))
        ph += freq / SR
        noise = rng.uniform(-1.0, 1.0) * 0.45
        tone = osc_square(ph, 0.25) * 0.55
        out.append((tone + noise) * env_ad(t, dur, 0.003, 2.2) * 0.34)
    return out


def gen_crit(rng: random.Random) -> list[float]:
    dur = 0.14
    n = int(SR * dur)
    out = []
    ph1 = 0.0
    ph2 = 0.0
    for i in range(n):
        t = i / SR
        f1 = 520.0 * (1.0 + 0.35 * (t / dur)) if t < 0.05 else 700.0 * (1.0 - 0.55 * ((t - 0.05) / 0.09))
        ph1 += f1 / SR
        ph2 += (f1 * 1.5) / SR
        noise = rng.uniform(-1.0, 1.0) * 0.35 * env_ad(t, 0.04, 0.001, 2.0)
        tone = osc_square(ph1, 0.35) * 0.55 + osc_tri(ph2) * 0.45
        out.append((tone + noise) * env_ad(t, dur, 0.002, 1.7) * 0.36)
    return out


def gen_skill(rng: random.Random) -> list[float]:
    dur = 0.24
    n = int(SR * dur)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        freq = 280.0 + 620.0 * (u ** 0.7) * (1.0 - 0.55 * u)
        ph += freq / SR
        shimmer = math.sin(2.0 * math.pi * 18.0 * t) * 0.2 + 0.8
        noise = rng.uniform(-1.0, 1.0) * 0.18 * (1.0 - u)
        out.append((osc_square(ph, 0.25) * 0.45 + osc_tri(ph * 2.0) * 0.35 + noise) * shimmer * env_ad(t, dur, 0.01, 1.4) * 0.32)
    return out


def gen_die(rng: random.Random) -> list[float]:
    dur = 0.16
    n = int(SR * dur)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        freq = 320.0 * (0.28 ** (t / dur))
        ph += freq / SR
        noise = rng.uniform(-1.0, 1.0) * 0.32
        out.append((osc_square(ph, 0.5) * 0.4 + noise) * env_ad(t, dur, 0.004, 1.9) * 0.28)
    return out


def gen_click() -> list[float]:
    dur = 0.035
    n = int(SR * dur)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += (880.0 if t < 0.014 else 1175.0) / SR
        out.append(osc_tri(ph) * env_ad(t, dur, 0.002, 2.0) * 0.26)
    return out


def gen_arpeggio(freqs: list[float], step_dur: float, tail: float, duty: float = 0.25, vol: float = 0.28) -> list[float]:
    total = len(freqs) * step_dur + tail
    n = int(SR * total)
    out = [0.0] * n
    for idx, f in enumerate(freqs):
        start = int(idx * step_dur * SR)
        dur = (step_dur * 1.15) if idx < len(freqs) - 1 else (step_dur + tail)
        ph = 0.0
        for i in range(int(dur * SR)):
            pos = start + i
            if pos >= n:
                break
            t = i / SR
            ph += f / SR
            val = osc_square(ph, duty) * 0.55 + osc_tri(ph * 0.5) * 0.45
            out[pos] += val * env_ad(t, dur, 0.006, 1.6) * vol
    return out


def gen_boss_horn() -> list[float]:
    dur = 0.62
    n = int(SR * dur)
    out = []
    ph1 = 0.0
    ph2 = 0.0
    for i in range(n):
        t = i / SR
        f = 146.83 if t < 0.16 else 110.0
        ph1 += f / SR
        ph2 += (f * 1.498) / SR
        w = osc_square(ph1, 0.38) * 0.52 + osc_tri(ph2) * 0.48
        att = min(1.0, t / 0.04)
        rel = 1.0 if t < 0.42 else max(0.0, 1.0 - (t - 0.42) / 0.20)
        out.append(w * att * rel * 0.34)
    return out


def midi_to_hz(note: int) -> float:
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def gen_bgm_meadow() -> list[float]:
    """8-second seamless dark-fantasy chiptune loop in D minor (120 BPM, 16 beats)."""
    bpm = 120.0
    step_sec = 60.0 / bpm / 2.0  # 8th note = 0.25s -> 32 steps = 8.0s exact
    steps = 32
    total_n = int(SR * steps * step_sec)
    out = [0.0] * total_n

    # D minor -> Bb major -> C major -> A minor chord progression (8 steps each)
    chords = [
        [50, 53, 57, 62],  # Dm
        [46, 50, 53, 58],  # Bb
        [48, 52, 55, 60],  # C
        [45, 48, 52, 57],  # Am
    ]
    melody = [
        69, 0, 72, 74, 72, 0, 69, 65,
        67, 0, 70, 74, 70, 0, 67, 62,
        64, 0, 67, 72, 69, 0, 67, 64,
        69, 0, 67, 64, 65, 64, 62, 0,
    ]
    bass = [
        38, 0, 38, 0, 41, 0, 38, 0,
        34, 0, 34, 0, 38, 0, 34, 0,
        36, 0, 36, 0, 40, 0, 36, 0,
        33, 0, 33, 0, 36, 0, 38, 0,
    ]

    for s in range(steps):
        start = int(s * step_sec * SR)
        chord = chords[s // 8]
        arp_note = chord[s % 4]
        arp_f = midi_to_hz(arp_note)
        mel_note = melody[s]
        bas_note = bass[s]

        arp_len = int(step_sec * 0.92 * SR)
        ph_a = 0.0
        for i in range(arp_len):
            pos = (start + i) % total_n
            t = i / SR
            ph_a += arp_f / SR
            out[pos] += osc_square(ph_a, 0.125) * env_ad(t, step_sec * 0.92, 0.008, 2.0) * 0.065

        if mel_note > 0:
            mel_f = midi_to_hz(mel_note)
            mel_len = int(step_sec * 1.45 * SR)
            ph_m = 0.0
            for i in range(mel_len):
                pos = (start + i) % total_n
                t = i / SR
                ph_m += mel_f / SR
                out[pos] += osc_tri(ph_m) * env_ad(t, step_sec * 1.45, 0.015, 1.5) * 0.13

        if bas_note > 0:
            bas_f = midi_to_hz(bas_note)
            bas_len = int(step_sec * 1.2 * SR)
            ph_b = 0.0
            for i in range(bas_len):
                pos = (start + i) % total_n
                t = i / SR
                ph_b += bas_f / SR
                out[pos] += (osc_tri(ph_b) * 0.8 + osc_square(ph_b, 0.5) * 0.2) * env_ad(t, step_sec * 1.2, 0.01, 1.7) * 0.12

    # Tiny peak normalization for safe headroom
    peak = max(abs(x) for x in out) or 1.0
    scale = min(1.0, 0.72 / peak)
    return [x * scale for x in out]


def main() -> None:
    rng = random.Random(2026)
    write_wav("sfx_hit", gen_hit(rng))
    write_wav("sfx_crit", gen_crit(rng))
    write_wav("sfx_skill", gen_skill(rng))
    write_wav("sfx_die", gen_die(rng))
    write_wav("sfx_click", gen_click())
    write_wav("sfx_boss_horn", gen_boss_horn())
    write_wav("sfx_boss_clear", gen_arpeggio([293.66, 369.99, 440.0, 587.33], 0.09, 0.24, 0.30, 0.26))
    write_wav("sfx_level_up", gen_arpeggio([440.0, 554.37, 659.25, 880.0], 0.07, 0.20, 0.25, 0.24))
    write_wav("sfx_summon", gen_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.06, 0.16, 0.20, 0.22))
    write_wav("sfx_combine", gen_arpeggio([329.63, 440.0, 659.25], 0.075, 0.18, 0.35, 0.25))
    write_wav("bgm_meadow", gen_bgm_meadow())


if __name__ == "__main__":
    main()
