"""Synthesize Dawn District's mono PCM feedback sounds using the standard library."""
from dataclasses import dataclass
from math import ceil, exp, sin, tau
from pathlib import Path
from random import Random
from struct import pack
from wave import open as open_wave

TARGET = Path(__file__).resolve().parents[1] / "Pocket Borough/assets/audio/feedback"
RATE = 22050
TAIL = 0.13
CUES = {
    "build": ([392, 523.25], 0.052),
    "connect": ([392, 493.88, 587.33, 783.99], 0.086),
    "remove": ([329.63, 246.94], 0.066),
    "zone": ([659.25, 880], 0.034),
    "growth": ([392, 493.88, 659.25, 987.77], 0.102),
}


@dataclass(frozen=True)
class Voice:
    start: float
    duration: float
    frequency: float
    gain: float
    material: str
    slide: float = 0.0


# Each timbre has pitched partials, an attack, a decay, and a texture level.
TIMBRES = {
    "wood": (((1, 0.82), (2.76, 0.20)), 0.003, 24.0, 0.32),
    "metal": (((1, 0.76), (2.42, 0.20), (4.10, 0.10)), 0.004, 11.0, 0.09),
    "glass": (((1, 0.92), (2, 0.10), (3.56, 0.07)), 0.006, 8.0, 0.00),
    "felt": (((1, 0.88), (2, 0.18), (3, 0.06)), 0.013, 9.0, 0.02),
    "air": (((1, 0.56), (2, 0.10)), 0.067, 2.0, 0.50),
    "water": (((1, 0.82), (2, 0.13)), 0.008, 13.0, 0.06),
}
EXTRA_CUES = {
    "road": [
        Voice(0, 0.12, 196, 0.52, "wood", -28),
        Voice(0.032, 0.13, 288, 0.43, "wood", -32),
    ],
    "bridge": [
        Voice(0, 0.22, 207, 0.49, "wood"),
        Voice(0.066, 0.24, 415, 0.42, "metal"),
        Voice(0.13, 0.20, 554, 0.35, "metal"),
    ],
    "stop": [
        Voice(0, 0.22, 684, 0.44, "glass"),
        Voice(0.078, 0.21, 556, 0.35, "glass"),
    ],
    "airport": [
        Voice(0, 0.43, 196, 0.27, "air", 195),
        Voice(0.16, 0.24, 439, 0.31, "felt", 24),
        Voice(0.24, 0.31, 659, 0.30, "glass"),
    ],
    "power": [
        Voice(0, 0.20, 120, 0.32, "felt", 57),
        Voice(0.066, 0.26, 368, 0.42, "metal", 55),
    ],
    "water": [
        Voice(0, 0.19, 675, 0.36, "water", -130),
        Voice(0.095, 0.24, 844, 0.39, "water", -252),
    ],
    "blocked": [
        Voice(0, 0.11, 240, 0.37, "wood", -108),
        Voice(0.058, 0.15, 156, 0.34, "felt", -52),
    ],
    "morning": [
        Voice(0, 0.24, 349, 0.30, "felt"),
        Voice(0.085, 0.29, 523, 0.29, "felt"),
    ],
    "milestone": [
        Voice(0, 0.25, 440, 0.43, "felt"),
        Voice(0.10, 0.27, 554, 0.43, "glass"),
        Voice(0.21, 0.34, 740, 0.39, "glass"),
        Voice(0.35, 0.40, 880, 0.34, "felt"),
        Voice(0.35, 0.41, 554, 0.22, "glass"),
    ],
}


def render(notes, beat):
    frames = bytearray()
    for frame in range(ceil((len(notes) * beat + TAIL) * RATE)):
        value = 0.0
        for index, frequency in enumerate(notes):
            age = frame / RATE - index * beat
            if not 0 <= age <= beat + TAIL:
                continue
            phase = age * tau * frequency
            attack = min(age / 0.004, 1)
            release = min((beat + TAIL - age) / 0.018, 1)
            tone = sin(phase) + 0.21 * sin(phase * 2)
            value += 0.5 * tone * attack * exp(-age * 28) * release
        frames.extend(pack("<h", round(max(-1, min(1, value)) * 32767)))
    return frames


def render_voices(voices):
    frames = [0.0] * ceil(max(voice.start + voice.duration for voice in voices) * RATE)
    rng = Random(71)
    for voice in voices:
        partials, attack, decay, texture = TIMBRES[voice.material]
        start = round(voice.start * RATE)
        noise = 0.0
        for offset in range(min(ceil(voice.duration * RATE), len(frames) - start)):
            age = offset / RATE
            release = min((voice.duration - age) / 0.035, 1.0)
            envelope = min(age / attack, 1.0) * exp(-age * decay) * release
            phase = tau * age * (voice.frequency + 0.5 * voice.slide * age / voice.duration)
            tone = sum(gain * sin(phase * ratio) for ratio, gain in partials)
            noise += 0.12 * (rng.uniform(-1, 1) - noise)
            frames[start + offset] += voice.gain * envelope * (tone + texture * noise)
    return b"".join(pack("<h", round(max(-1, min(1, frame)) * 32767)) for frame in frames)


def write_cue(name, frames):
    with open_wave(str(TARGET / f"{name}.wav"), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(frames)


if __name__ == "__main__":
    TARGET.mkdir(parents=True, exist_ok=True)
    for name, (notes, beat) in CUES.items():
        write_cue(name, render(notes, beat))
    for name, voices in EXTRA_CUES.items():
        write_cue(name, render_voices(voices))
