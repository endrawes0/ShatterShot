"""Stereo virtual instruments and circular mixing for ShatterShot."""
from pathlib import Path
import subprocess

from mido import MidiFile, tick2second
import numpy as np
from scipy import signal

RATE = 48000
TAU = 2 * np.pi

# Seconds of release, stereo position and effects send for each instrument.
VOICES = {
    "Glass": (1.2, 0, 1), "Embers": (.35, .52, .52), "Halo": (1.2, .55, .28),
    "Pulse": (.45, 0, 0), "Kit": (.75, 0, .09), "Brass": (.65, -.23, .42),
    "Sub": (.8, 0, 0), "Mallets": (1.6, -.18, .72), "Felt": (2.5, .31, .55),
    "Air": (4, .66, .61),
}


def envelope(t, duration, attack, release):
    return (1 - np.exp(-t / attack)) * np.exp(-np.maximum(t - duration, 0) / release)


def band(samples, lo, hi):
    return signal.sosfilt(signal.butter(2, (lo, hi), "bandpass", fs=RATE, output="sos"), samples)


def drums(key, t, duration, rng):
    noise = rng.standard_normal(t.size)
    if key == 36:
        # Soft-clipped thump with a short felt-beater transient.
        phase = TAU * (53 * t + 2.2 * (1 - np.exp(-t * 45)))
        thump = .58 * np.tanh(1.65 * np.sin(phase)) * np.exp(-10 * t)
        return thump + .12 * band(noise, 450, 3200) * np.exp(-180 * t)
    if key == 37:
        wood = np.sin(TAU * 486 * t) + .47 * np.sin(TAU * 1264 * t)
        return (.19 * wood + .22 * band(noise, 850, 4800)) * np.exp(-52 * t)
    if key == 38:
        # Staggered bursts of noise behind the drumhead give the backbeat a clap.
        bursts = sum(np.where(t >= at, np.exp(-125 * (t - at)), 0) for at in (0, .011, .023))
        snap = band(noise, 680, 5700) * (.29 * bursts + .26 * np.exp(-15 * t))
        body = np.sin(TAU * (176 * t + .56 * (1 - np.exp(-t * 110))))
        return .30 * body * np.exp(-24 * t) + snap
    if key in (42, 46):
        ring = sum(np.sin(TAU * hz * t) for hz in (5876, 7231, 8693))
        metal = band(noise, 5200, 11800) + .09 * ring
        return .19 * metal * np.exp(-(40 if key == 42 else 11) * t)
    if key == 45:
        return .33 * np.sin(TAU * (98 * t + 1.4 * (1 - np.exp(-36 * t)))) * np.exp(-10 * t)
    if key == 70:
        return .11 * band(noise, 3100, 9800) * envelope(t, .028, .014, .032)
    if key == 49:  # Reverse cymbal, with a soft tail on the downbeat.
        rise = np.exp(np.minimum(0, t - duration) * 3.8)
        return 0.07 * band(noise, 1800, 10800) * rise * np.exp(-np.maximum(0, t - duration) * 6)
    raise ValueError(f"Unmapped drum {key}")


def voice(name, key, duration, rng):
    tail = VOICES[name][0]
    t = np.arange(round((duration + tail) * RATE)) / RATE
    if name == "Kit":
        return drums(key, t, duration, rng)
    phase = TAU * 440 * 2 ** ((key - 69) / 12) * t
    if name == "Brass":
        # Two detuned reeds with a short attack pitched up into the note.
        p = phase * (1 - .045 * np.exp(-24 * t))
        reeds = np.sin(p * .996) + np.sin(p * 1.004)
        edge = (.62 * np.sin(2 * p) + .4 * np.sin(3 * p)) * np.exp(-3 * t)
        return .145 * np.tanh(reeds + edge) * envelope(t, duration, .012, .067)
    if name == "Sub":
        # A descending 808 transient, with enough overtones for small speakers.
        p = phase + 1.55 * (1 - np.exp(-34 * t))
        body = np.sin(p) + .29 * np.sin(2 * p) + .19 * np.sin(3 * p)
        return .35 * np.tanh(1.45 * body) * np.exp(-.48 * t) * envelope(t, duration, .005, .07)
    if name == "Mallets":
        ring = np.sin(phase) + .34 * np.sin(4.006 * phase) * np.exp(-9 * t)
        tremolo = .9 + .1 * np.cos(TAU * 5.2 * t)
        return .25 * ring * tremolo * np.exp(-2.6 * t) * envelope(t, duration, .003, .17)
    if name == "Felt":
        strings = np.sin(phase) + .53 * np.sin(phase * 1.002)
        hammer = (.44 * np.sin(phase * 2.001) + .21 * np.sin(phase * 3.006)) * np.exp(-3.2 * t)
        return .144 * (strings + hammer) * np.exp(-1.4 * t) * envelope(t, duration, .008, .29)
    if name == "Air":
        drift = .39 * np.sin(2.2 * t + rng.uniform(0, TAU))
        cloud = np.sin(phase * .996 + drift) + np.sin(phase * 1.004 - drift)
        return .085 * (cloud + .29 * np.sin(2 * phase)) * envelope(t, duration, .41, .57)
    if name == "Glass":
        # Scoop up to the melody, then bring in a little vibrato.
        p = phase * (1 - .032 * np.exp(-26 * t))
        p += .27 * np.sin(TAU * 4.7 * t) * (1 - np.exp(-3 * t))
        reed = np.sin(p) + .22 * np.sin(2 * p) + .12 * np.sin(3.002 * p)
        tine = np.sin(p + 1.1 * np.sin(2.003 * p)) * np.exp(-10 * t)
        return .155 * (reed + .51 * tine) * envelope(t, duration, .018, .13)
    if name == "Embers":
        # The high harmonics of a palm-muted string decay first.
        pluck = sum(np.sin(h * phase) * np.exp(-h * 5 * t) for h in range(1, 6))
        scrape = band(rng.standard_normal(len(t)), 900, 3900) * np.exp(-90 * t)
        return .094 * (pluck + 1.1 * scrape) * envelope(t, duration, .001, .027)
    if name == "Halo":
        # Electric piano tines. The brassier sidebands die before the fundamental.
        p = phase + .12 * np.sin(TAU * 3.8 * t)
        bell = np.sin(p + 1.18 * np.sin(2.007 * p) * np.exp(-5.2 * t))
        body = np.sin(p * .998) + .27 * np.sin(2 * p)
        return .111 * (bell + .63 * body) * np.exp(-1.08 * t) * envelope(t, duration, .004, .13)
    if name == "Pulse":
        p = phase + .22 * (1 - np.exp(-55 * t))
        finger = (.55 * np.sin(3 * p) + .31 * np.sin(5 * p)) * np.exp(-13 * t)
        osc = np.sin(p) + .36 * np.sin(2 * p) + finger
        return .34 * np.tanh(osc * 1.24) * envelope(t, duration, .006, .046) * np.exp(-.52 * t)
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
    # Short stereo returns and a diffuse, damped room. Circular
    # convolution keeps the room alive across the loop without a fade to silence.
    wet = np.zeros_like(stereo)
    t = np.arange(round(2.8 * RATE)) / RATE
    for side in (0, 1):
        src = stereo[:, side]
        wet[:, 1 - side] += .16 * np.roll(src, round(beat * .54 * RATE))
        wet[:, side] += .065 * np.roll(src, round(beat * 1.04 * RATE))
        room = rng.standard_normal(len(t)) * np.exp(-2.65 * t) * (t > .033)
        room = band(room, 240, 6600)
        room /= np.linalg.norm(room)
        tail = signal.oaconvolve(src + 0.35 * stereo[:, 1 - side], room)
        tail[:len(room) - 1] += tail[len(src):]
        wet[:, side] += 0.14 * tail[:len(src)]
    return wet


def tape(stereo):
    # Pitch drift repeats over the full loop. Keep the bass and drums stable.
    frames = len(stereo)
    phase = np.arange(frames) * (TAU / frames)
    delay = RATE * (.00052 * np.sin(69 * phase) + .000047 * np.sin(551 * phase))
    index = np.arange(frames) + delay
    left = np.floor(index).astype(int)
    blend = (index - left).astype(np.float32)[:, None]
    shifted = stereo[left % frames] * (1 - blend) + stereo[(left + 1) % frames] * blend
    return np.tanh(shifted * 2) * .54


def render(midi: Path, output: Path, gain=.59):
    score = MidiFile(midi)
    tempo = next(m.tempo for m in score.tracks[0] if m.type == "set_tempo")
    beat = tempo / 1_000_000
    rng = np.random.default_rng(576)
    mix = np.zeros((round(score.length * RATE), 2), dtype=np.float32)
    send = np.zeros_like(mix)
    kit = np.zeros_like(mix)
    bass = np.zeros_like(mix)
    duck = np.ones(len(mix), dtype=np.float32)
    t = np.arange(round(.30 * RATE)) / RATE
    release = 1 - .36 * (1 - np.exp(-450 * t)) * np.exp(-15 * t)
    for track in score.tracks[1:]:
        part = np.zeros_like(mix)
        _, position, send_level = VOICES[track.name]
        for start, key, duration, velocity in notes(track, score.ticks_per_beat, tempo):
            sound = voice(track.name, key, duration, rng)
            if track.name == "Kit" and key == 36:
                index = (round(start * RATE) + np.arange(len(release))) % len(mix)
                duck[index] = np.minimum(duck[index], release)
            pan = position
            if track.name in ("Halo", "Felt", "Air") and key < 60:
                pan = -position
            if key < 45:
                pan = 0
            if track.name == "Kit" and key in (42, 46, 70):
                pan = -.26
            mix_note(part, sound * (velocity / 100) ** 1.35, start, pan)
        if track.name == "Halo":
            # Electric piano tremolo moves between speakers once per beat.
            tremolo = .31 * np.sin(TAU * np.arange(len(part)) / (RATE * beat))
            part[:, 0] *= 1 + tremolo
            part[:, 1] *= 1 - tremolo
        if track.name == "Kit":
            kit += part
        elif track.name in ("Pulse", "Sub"):
            bass += part
        else:
            mix += part
        send += part * send_level
    mix = tape(mix + space(send, beat, rng))
    mix = np.tanh(kit + (mix + bass) * duck[:, None]) * gain
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE),
                    "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact",
                    "-metadata", f"title={score.tracks[0].name}", "-metadata", "album=ShatterShot", str(output)],
                   input=mix.astype("<f4").tobytes(), check=True)
    print(f"{output.name}: {score.length:.1f}s, {RATE} Hz stereo")
