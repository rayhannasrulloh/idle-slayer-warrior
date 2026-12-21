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


# Chord-tone melody patterns: index into the current chord (0-3, +4 = octave up),
# None = rest. Each pattern is 32 eighth-note steps (4 chords x 8 steps).
MELODY_PATTERNS: dict[str, list[int | None]] = {
    "flow":   [4, None, 5, 6, 5, None, 4, 2,  4, None, 6, 7, 6, None, 4, 3,
               2, None, 4, 6, 5, None, 4, 2,  5, None, 4, 2, 3, 2, 1, None],
    "march":  [4, 4, None, 5, 6, None, 5, 4,  3, 3, None, 4, 5, None, 4, 3,
               4, None, 6, None, 5, 4, 3, None,  6, 5, 4, None, 3, None, 2, None],
    "sparse": [6, None, None, 5, None, None, 4, None,  7, None, None, 6, None, 4, None, None,
               5, None, None, 6, None, None, 4, None,  3, None, 4, None, 2, None, None, None],
    "drive":  [4, 6, 5, 6, 4, 6, 7, 6,  4, 6, 5, 6, 3, 5, 4, 5,
               4, 6, 5, 6, 4, 6, 7, 6,  7, 6, 5, 4, 3, 4, 2, None],
    "dirge":  [4, None, None, None, 5, None, 3, None,  4, None, None, None, 2, None, None, None,
               4, None, None, 5, 6, None, 5, None,  3, None, None, None, 2, None, 1, None],
}

# One spec per zone. Chords are four MIDI notes (root position, root first).
BGM_ZONES: dict[str, dict] = {
    # E minor, gentle forest lilt.
    "hollow": {"bpm": 108, "chords": [[52, 55, 59, 64], [48, 52, 55, 60], [50, 54, 57, 62], [47, 50, 54, 59]],
               "melody": "flow", "lead": "tri", "arp_duty": 0.25, "bass": "half", "drums": False},
    # A minor, quick mountain march.
    "ridge": {"bpm": 128, "chords": [[45, 48, 52, 57], [41, 45, 48, 53], [43, 47, 50, 55], [40, 44, 47, 52]],
              "melody": "march", "lead": "sq50", "arp_duty": 0.125, "bass": "pulse", "drums": True},
    # C minor, slow castle dread.
    "keep": {"bpm": 96, "chords": [[48, 51, 55, 60], [44, 48, 51, 56], [41, 44, 48, 53], [43, 47, 50, 55]],
             "melody": "dirge", "lead": "sq25", "arp_duty": 0.125, "bass": "half", "drums": False},
    # F# minor, bright icy shimmer.
    "frostfang": {"bpm": 112, "chords": [[54, 57, 61, 66], [50, 54, 57, 62], [57, 61, 64, 69], [52, 56, 59, 64]],
                  "melody": "sparse", "lead": "tri", "arp_duty": 0.0625, "bass": "root", "drums": False,
                  "arp_octave": 12},
    # G minor, slow underwater sway.
    "sunken": {"bpm": 90, "chords": [[43, 46, 50, 55], [39, 43, 46, 51], [48, 51, 55, 60], [50, 54, 57, 62]],
               "melody": "flow", "lead": "tri", "arp_duty": 0.5, "bass": "root", "drums": False, "vibrato": 0.6},
    # B minor, fast storm drive.
    "stormspire": {"bpm": 140, "chords": [[47, 50, 54, 59], [43, 47, 50, 55], [45, 49, 52, 57], [42, 46, 49, 54]],
                   "melody": "drive", "lead": "sq25", "arp_duty": 0.125, "bass": "pulse", "drums": True},
    # Eb minor, heavy final throne.
    "abyssal": {"bpm": 100, "chords": [[51, 54, 58, 63], [47, 51, 54, 59], [44, 47, 51, 56], [46, 50, 53, 58]],
                "melody": "march", "lead": "sq50", "arp_duty": 0.25, "bass": "pulse", "drums": True, "lead_octave": -12},
}


def gen_bgm_zone(spec: dict, seed: int) -> list[float]:
    """Seamless 32-step (4 chords x 8 eighth notes) chiptune loop from a zone spec."""
    rng = random.Random(seed)
    step_sec = 60.0 / float(spec["bpm"]) / 2.0
    steps = 32
    total_n = int(round(SR * steps * step_sec))
    out = [0.0] * total_n
    pattern = MELODY_PATTERNS[spec["melody"]]
    arp_oct = int(spec.get("arp_octave", 0))
    lead_oct = int(spec.get("lead_octave", 0))
    vibrato = float(spec.get("vibrato", 0.0))

    def chord_note(chord: list[int], idx: int) -> int:
        return chord[idx % 4] + 12 * (idx // 4)

    def add_voice(start: int, freq: float, dur: float, vol: float, wave_fn, attack: float, power: float) -> None:
        n = int(dur * SR)
        ph = 0.0
        for i in range(n):
            t = i / SR
            f = freq * (1.0 + 0.006 * vibrato * math.sin(2.0 * math.pi * 5.0 * t)) if vibrato > 0.0 else freq
            ph += f / SR
            out[(start + i) % total_n] += wave_fn(ph) * env_ad(t, dur, attack, power) * vol

    lead_fn = {
        "tri": osc_tri,
        "sq50": lambda ph: osc_square(ph, 0.5) * 0.55,
        "sq25": lambda ph: osc_square(ph, 0.25) * 0.6,
    }[spec["lead"]]
    duty = float(spec["arp_duty"])
    arp_fn = (lambda ph: osc_tri(ph)) if duty >= 0.5 else (lambda ph: osc_square(ph, duty))

    for s in range(steps):
        start = int(round(s * step_sec * SR))
        chord = spec["chords"][s // 8]
        # Arpeggio (up-down over chord tones)
        arp_idx = [0, 1, 2, 3, 2, 1, 2, 3][s % 8]
        add_voice(start, midi_to_hz(chord[arp_idx] + 12 + arp_oct), step_sec * 0.9, 0.06, arp_fn, 0.006, 2.0)
        # Lead
        m = pattern[s]
        if m is not None:
            add_voice(start, midi_to_hz(chord_note(chord, m) + 12 + lead_oct), step_sec * 1.45, 0.12, lead_fn, 0.015, 1.5)
        # Bass
        mode = spec["bass"]
        bass_note = chord[0] - 12
        play_bass = (mode == "pulse") or (mode == "half" and s % 2 == 0) or (mode == "root" and s % 8 in (0, 3, 6))
        if play_bass:
            note = bass_note + (7 if (mode == "pulse" and s % 4 == 3) else 0)
            add_voice(start, midi_to_hz(note), step_sec * (0.85 if mode == "pulse" else 1.8), 0.12,
                      lambda ph: osc_tri(ph) * 0.8 + osc_square(ph, 0.5) * 0.2, 0.01, 1.7)
        # Drums: kick on beats, noise hat on off-beats
        if spec.get("drums"):
            if s % 4 == 0:
                n = int(0.12 * SR)
                ph = 0.0
                for i in range(n):
                    t = i / SR
                    ph += (110.0 * (1.0 - t / 0.12) + 40.0) / SR
                    out[(start + i) % total_n] += math.sin(2.0 * math.pi * ph) * env_ad(t, 0.12, 0.002, 2.2) * 0.22
            elif s % 2 == 1:
                n = int(0.04 * SR)
                for i in range(n):
                    out[(start + i) % total_n] += (rng.random() * 2.0 - 1.0) * env_ad(i / SR, 0.04, 0.001, 2.5) * 0.05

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
    for i, (zone, spec) in enumerate(BGM_ZONES.items()):
        write_wav(f"bgm_{zone}", gen_bgm_zone(spec, 3000 + i))


if __name__ == "__main__":
    main()
