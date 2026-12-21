"""Render original marker sounds. Requires FFmpeg with libvorbis to regenerate."""
from array import array
import math
from pathlib import Path
import random
import subprocess
import sys


RATE = 44100
LENGTH = 0.62
OUTPUT = Path(__file__).resolve().parents[1] / "ForeverGlimmer" / "Sounds"


def tone(t, frequency, attack, decay):
    if t <= 0:
        return 0
    envelope = (1 - math.exp(-t / attack)) * math.exp(-t / decay)
    return envelope * math.sin(math.tau * frequency * t)


def herb(t, noise):
    # A rising pair of soft plucks with a short breath at each attack.
    value = 0
    for start, note, strength in ((0, 587.33, 1), (0.125, 880, 0.88)):
        u = t - start
        if u >= 0:
            value += strength * (
                tone(u, note, .006, .104)
                + .22 * tone(u, note * 2.003, .007, .071)
                + .1 * tone(u, note * 3.01, .005, .044)
                + .13 * noise * math.exp(-u / .033)
            )
    return value


def ore(t, noise):
    # A single rounded impact with a slightly inharmonic, metallic ring.
    return (
        .65 * tone(t, 181, .001, .025)
        + .95 * tone(t, 392, .002, .114)
        + .58 * tone(t, 1042, .002, .14)
        + .32 * tone(t, 1569, .002, .11)
        + .20 * tone(t, 2383, .001, .067)
        + .15 * tone(t, 3180, .001, .047)
        + .46 * noise * math.exp(-t / .01)
    )


def treasure(t, noise):
    # A small pair of falling coin strikes with a brief higher ring.
    value = .19 * tone(t, 261.62, .0012, .023)
    for start, note, strength, tail in (
        (0, 1318.51, .78, .085), (.026, 1975.53, .21, .050), (.103, 987.77, 1, .118)
    ):
        u = t - start
        if u >= 0:
            value += strength * (
                tone(u, note, .0025, tail)
                + .14 * tone(u, note * 1.006, .004, .11)
                + .26 * tone(u, note * 2.016, .0015, .061)
                + .11 * tone(u, note * 3.278, .001, .041)
                + .058 * tone(u, note * 4.41, .001, .026)
                + .28 * tone(u, note / 2, .003, .068)
                + .22 * noise * math.exp(-u / .014)
            )
    return value


def render(cue):
    rng = random.Random(28)
    samples, noise = [], 0.0
    for i in range(round(RATE * LENGTH)):
        t = i / RATE
        noise = .74 * noise + .26 * rng.uniform(-1, 1)
        fade = min(1, t / .002, (LENGTH - t) / .080)
        samples.append(cue(t, noise) * fade)
    # Match the cues for energy and leave headroom for lossy encoding.
    rms = math.sqrt(sum(x*x for x in samples) / len(samples))
    scale = min(.13 / rms, .79 / max(map(abs, samples)))
    return [x * scale for x in samples]


def encode(ffmpeg, key, samples, volume):
    # PlaySoundFile has no gain parameter. Each step changes just this cue.
    gain = 10 ** ((volume - 100) * .3 / 20)
    pcm = array("h", (round(x * gain * 32767) for x in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    subprocess.run([
        ffmpeg, "-nostdin", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE),
        "-ac", "1", "-i", "pipe:0", "-bitexact", "-c:a", "libvorbis", "-q:a", "5",
        str(OUTPUT / f"{key}-{volume}.ogg"),
    ], input=pcm.tobytes(), check=True)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    for name, synth in (("herb", herb), ("ore", ore), ("treasure", treasure)):
        raw = render(synth)
        for level in range(10, 101, 10):
            encode(sys.argv[1] if len(sys.argv) > 1 else "ffmpeg", name, raw, level)
