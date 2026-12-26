"""Stereo virtual instruments and a circular mix for the Afterglow MIDI score."""
from pathlib import Path
import subprocess

from mido import MidiFile, tick2second
import numpy as np
from scipy import signal

RATE = 48000
TAU = 2 * np.pi


def envelope(t, duration, attack, release):
    return (1 - np.exp(-t / attack)) * np.exp(-np.maximum(t - duration, 0) / release)


def band(samples, lo, hi):
    return signal.sosfilt(signal.butter(2, (lo, hi), "bandpass", fs=RATE, output="sos"), samples)


def drums(key, t, duration, rng):
    noise = rng.standard_normal(t.size)
    if key == 36:  # Pitched kick settling on G1.
        phase = TAU * (49 * t + 2.7 * (1 - np.exp(-t * 48)))
        return 0.48 * np.tanh(1.8 * np.sin(phase)) * np.exp(-10 * t) + 0.045 * noise * np.exp(-300 * t)
    if key == 38:
        snap = band(noise, 950, 7600) * (1 + np.cos(280 * t) * np.exp(-35 * t))
        body = np.sin(TAU * (188 * t + 0.8 * (1 - np.exp(-t * 90))))
        return (0.22 * body + 0.23 * snap) * np.exp(-16 * t)
    if key == 42:
        return 0.16 * band(noise, 6300, 13700) * np.exp(-38 * t)
    if key == 49:  # Reverse cymbal, with a soft tail on the downbeat.
        rise = np.exp(np.minimum(0, t - duration) * 3.8)
        return 0.07 * band(noise, 1800, 10800) * rise * np.exp(-np.maximum(0, t - duration) * 6)
    raise ValueError(f"Unmapped drum {key}")


def voice(name, key, duration, rng):
    tail = {"Glass": 1.6, "Embers": 0.9, "Halo": 2.8, "Pulse": 0.45, "Kit": 0.9}[name]
    t = np.arange(round((duration + tail) * RATE)) / RATE
    if name == "Kit":
        return drums(key, t, duration, rng)
    phase = TAU * 440 * 2 ** ((key - 69) / 12) * t
    if name == "Glass":
        # Struck FM tine with a sustained, gently vibrating reed underneath.
        p = phase + 0.13 * np.sin(TAU * 5.1 * t) * (1 - np.exp(-3 * t))
        tine = np.sin(p + 1.55 * np.exp(-8 * t) * np.sin(2.005 * p))
        reed = 0.31 * np.sin(2 * p) + 0.13 * np.sin(3.002 * p) + 0.3 * np.sin(p * 0.998)
        body = (tine + reed) * (0.53 + 0.47 * np.exp(-4 * t))
        strike = 0.25 * np.sin(4.12 * phase) * np.exp(-16 * t)
        return 0.17 * (body + strike) * envelope(t, duration, .006, .19)
    if name == "Embers":
        pluck = np.sin(phase + 1.3 * np.sin(phase) * np.exp(-10 * t))
        return 0.18 * pluck * np.exp(-7 * t) * envelope(t, duration, .002, .12)
    if name == "Halo":
        # Pairs of slowly drifting oscillators. Stagger the vibrato for each voice.
        offset = rng.uniform(0, TAU)
        drift = 0.55 * np.sin(1.9 * t + offset)
        a = phase * 0.997 + drift
        b = phase * 1.003 - drift
        pad = np.sin(a) + np.sin(b) + 0.46 * np.sin(2 * a) + 0.24 * np.sin(3 * b)
        pad += (0.2 + 0.14 * np.sin(t * 2.6 + offset)) * np.sin(4 * b)
        return 0.085 * pad * envelope(t, duration, .24, .35)
    if name == "Pulse":
        osc = np.sin(phase) + .36 * np.sin(2 * phase) + .18 * np.sin(3 * phase)
        pick = (.28 * np.sin(4 * phase) + .16 * np.sin(5 * phase)) * np.exp(-9 * t)
        return .26 * np.tanh(osc + pick) * envelope(t, duration, .012, .05) * (.65 + .35 * np.exp(-2 * t))
    raise ValueError(f"Unmapped part {name}")


def notes(track, ppq, tempo):
    tick = 0
    held = {}
    for msg in track:
        tick += msg.time
        if msg.type not in ("note_on", "note_off"):
            continue
        time = tick2second(tick, ppq, tempo)
        if msg.type == "note_on" and msg.velocity:
            if msg.note in held:
                raise ValueError(f"Overlapping pitch {msg.note} in {track.name} at {time:.3f}s")
            held[msg.note] = (time, msg.velocity)
        else:
            start, velocity = held.pop(msg.note)
            yield start, msg.note, time - start, velocity
    if held:
        raise ValueError(f"Missing note-off in {track.name}")


def mix_note(stereo, sound, start, pan):
    # A note near the loop end releases over the next downbeat.
    index = round(start * RATE)
    count = min(len(sound), len(stereo) - index)
    for channel, gain in enumerate(np.sqrt([(1 - pan) / 2, (1 + pan) / 2])):
        stereo[index:index + count, channel] += sound[:count] * gain
        stereo[:len(sound) - count, channel] += sound[count:] * gain


def space(stereo, beat, rng):
    # Stereo dotted-eighth returns and a diffuse, damped room. Circular
    # convolution keeps the room alive across the loop without a fade to silence.
    wet = np.zeros_like(stereo)
    t = np.arange(round(2.8 * RATE)) / RATE
    for side in (0, 1):
        src = stereo[:, side]
        wet[:, 1 - side] += .23 * np.roll(src, round(beat * .75 * RATE))
        wet[:, side] += .10 * np.roll(src, round(beat * 1.5 * RATE))
        room = rng.standard_normal(len(t)) * np.exp(-2.65 * t) * (t > .033)
        room = band(room, 240, 6600)
        room /= np.linalg.norm(room)
        tail = signal.oaconvolve(src + 0.35 * stereo[:, 1 - side], room)
        tail[:len(room) - 1] += tail[len(src):]
        wet[:, side] += 0.14 * tail[:len(src)]
    return wet


def render(midi: Path, output: Path):
    score = MidiFile(midi)
    tempo = next(m.tempo for m in score.tracks[0] if m.type == "set_tempo")
    beat = tempo / 1_000_000
    rng = np.random.default_rng(576)
    mix = np.zeros((round(score.length * RATE), 2), dtype=np.float32)
    send = np.zeros_like(mix)
    for track in score.tracks[1:]:
        part = np.zeros_like(mix)
        for start, key, duration, velocity in notes(track, score.ticks_per_beat, tempo):
            sound = voice(track.name, key, duration, rng)
            pan = {"Glass": 0, "Embers": .48 if key > 70 else -.48,
                   "Halo": .54 if key % 2 else -.54, "Pulse": 0,
                   "Kit": .24 if key == 42 else 0}[track.name]
            mix_note(part, sound * (velocity / 100) ** 1.35, start, pan)
        mix += part
        send += part * {"Glass": 1, "Embers": .8, "Halo": .45, "Pulse": 0, "Kit": .13}[track.name]
    mix += space(send, beat, rng)
    mix = np.tanh(mix * 1.10) * 0.62
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE),
                    "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact",
                    "-metadata", "title=Afterglow", "-metadata", "album=ShatterShot", str(output)],
                   input=mix.astype("<f4").tobytes(), check=True)
    print(f"{output.name}: {score.length:.1f}s, {RATE} Hz stereo")
