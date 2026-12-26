# /// script
# requires-python = ">=3.11"
# dependencies = ["mido==1.3.3", "numpy==2.2.6", "scipy==1.15.3"]
# ///
"""Afterglow — ShatterShot main theme. Run with uv run tools/music/main_theme.py."""

import argparse
from pathlib import Path

from mido import Message, MetaMessage, MidiFile, MidiTrack, bpm2tempo

HERE = Path(__file__).resolve().parent
MIDI = HERE / "Afterglow.mid"
OGG = HERE.parents[1] / "assets/music/MainMenuTheme.ogg"
BPM = 100
PPQ = 480
# Channel, General MIDI preview program. The game mix uses the synths in render.py.
PARTS = {"Glass": (0, 11), "Embers": (1, 10), "Halo": (2, 89),
         "Pulse": (3, 38), "Kit": (9, 0)}

# Each bar is a bass note and a four-part upper voicing, low to high.
CHORDS = {
    "Dm9":      "D2 F3 A3 C4 E4",
    "Bbmaj9":   "Bb1 F3 A3 C4 D4",
    "Gm9":      "G1 F3 A3 Bb3 D4",
    "A7sus4":   "A1 E3 G3 A3 D4",
    "A7":       "A1 E3 G3 C#4 E4",
    "Fadd9":    "F2 F3 A3 C4 G4",
    "C/E":      "E2 G3 C4 D4 E4",
    "C9":       "C2 G3 Bb3 D4 E4",
    "Dm/C":     "C2 F3 A3 D4 F4",
    "G6":       "G1 G3 B3 D4 E4",
    "Bb/D":     "D2 F3 Bb3 C4 F4",
    "F/A":      "A1 F3 A3 C4 G4",
}
# Eighth notes. A dot holds the previous note and a dash leaves space.
SCORE = [
    # The pickup comes out of the previous lap's suspended chord.
    ("Dm9",     "- - A4 D5 . . C5 A4"),
    ("Bbmaj9",  "F4 . . - A4 . C5 ."),
    ("Gm9",     "D5 . - A4 Bb4 . G4 ."),
    ("A7sus4",  "E4 . . . - - - -"),
    ("Dm9",     "- A4 D5 . . C5 E5 ."),
    ("Dm/C",    "F5 . . E5 D5 . A4 ."),
    ("Bbmaj9",  "C5 . A4 . F4 . G4 A4"),
    ("A7",      "E4 . . - - E4 A4 C#5"),
    # Full statement over the broken bass figure.
    ("Dm9",     "D5 . . A4 C5 . E5 ."),
    ("Bbmaj9",  "F5 . . . - E5 D5 A4"),
    ("F/A",     "C5 . G4 A4 . . C5 ."),
    ("C9",      "D5 . . C5 G4 . E4 ."),
    ("Gm9",     "- D4 G4 . Bb4 . A4 G4"),
    ("Bbmaj9",  "F4 . . A4 D5 . F5 ."),
    ("A7sus4",  "E5 . D5 . - A4 E5 D5"),
    ("A7",      "C#5 . . . . - A4 G4"),
    # Lift into F major. The high voice answers the opening interval.
    ("Fadd9",   "A4 . . C5 . . G5 ."),
    ("C/E",     "E5 . . . D5 . C5 ."),
    ("Dm9",     "- A4 C5 D5 . . E5 ."),
    ("G6",      "B4 . . . - - D5 E5"),
    ("Bbmaj9",  "F5 . C5 . . A4 D5 ."),
    ("F/A",     "G5 . . . F5 . C5 ."),
    ("Gm9",     "Bb4 . D5 . G5 . F5 ."),
    ("A7sus4",  "E5 . . D5 . - - A4"),
    # Reprise, then clear the drums and leave the leading tone hanging.
    ("Dm9",     "D5 . . A4 C5 . E5 ."),
    ("Bb/D",    "F5 . . E5 D5 . A4 ."),
    ("Gm9",     "Bb4 . G4 D5 . . F5 ."),
    ("C9",      "G5 . E5 . D5 . C5 ."),
    ("Bbmaj9",  "A4 . . D5 . C5 A4 ."),
    ("Gm9",     "G4 . . - D4 . F4 G4"),
    ("A7sus4",  "A4 . . E4 . . D4 ."),
    ("A7",      "C#4 . . . - - - -"),
]


def pitch(name):
    return 12 * (int(name[-1]) + 1) + "C.D.EF.G.A.B".index(name[0]) + {"b": -1, "#": 1}.get(name[1], 0)


def compose():
    parts = {name: [] for name in PARTS}

    def note(part, beat, key, length, velocity):
        start = round((4 * bar + beat) * PPQ)
        end = start + round(length * PPQ)
        parts[part].extend([(start, key, velocity), (end, key, 0)])

    for bar, (chord, line) in enumerate(SCORE):
        root, *upper = map(pitch, CHORDS[chord].split())
        phrase = bar % 8
        strong = 8 <= bar < 16 or 20 <= bar < 28
        melody = line.split()
        assert len(melody) == 8
        for i, key in enumerate(melody):
            if key in ("-", "."):
                continue
            end = i + 1
            while end < 8 and melody[end] == ".":
                end += 1
            accent = 9 if i in (0, 3, 6) else 0
            note("Glass", i / 2, pitch(key), (end - i) / 2 - 0.055, 78 + accent + 9 * strong)

        for i, key in enumerate(upper):
            note("Halo", i * 0.02, key, 3.9, [58, 54, 49, 44][i] + 8 * strong)
        # Off-beat sparks move between the two sides of the lead.
        if bar < 31:
            contour = (0, 2, 1, 3) if phrase % 2 == 0 else (1, 2, 0, 2)
            for i, index in enumerate(contour):
                if (bar < 4 or bar >= 28 or 16 <= bar < 20) and i in (0, 2):
                    continue
                note("Embers", i + 0.51, upper[index] + 12, 0.22, (43, 54, 41, 61)[i])
                if strong and i in (0, 2):
                    note("Embers", i + 0.77, upper[1] + 12, 0.16, 34)

        if strong:
            for beat, offset, length, vel in [(0, 0, 1.16, 96), (1.5, 12, .38, 70),
                                               (2.25, 0, .58, 86), (3.5, 7, .36, 75)]:
                note("Pulse", beat, root + offset, length, vel)
        else:
            note("Pulse", 0, root, 3.42, 73 if bar < 4 or bar >= 28 else 86)

        if bar in (3, 7, 15, 19, 23, 27, 31):
            note("Kit", 2, 49, 2, 74 if bar != 31 else 40)
        if strong or 4 <= bar < 8:
            for beat in ([0, 1.5, 2.25] if strong else [0, 2.5]):
                note("Kit", beat, 36, .25, 105 if beat == 0 else 85)
            for beat in ([1, 3] if strong else [3]):
                note("Kit", beat + .018, 38, .25, 86 if strong else 62)
            for i in range(8):
                note("Kit", i * .5 + (i % 2) * .011, 42, .14, (32, 62, 39, 52)[i % 4])
            if phrase in (3, 7):
                note("Kit", 3.75, 38, .16, 46)
    return parts


def write_midi():
    score = MidiFile(type=1, ticks_per_beat=PPQ)
    conductor = MidiTrack()
    score.tracks.append(conductor)
    conductor.append(MetaMessage("track_name", name="Afterglow"))
    conductor.append(MetaMessage("set_tempo", tempo=bpm2tempo(BPM)))
    conductor.append(MetaMessage("time_signature", numerator=4, denominator=4))
    conductor.append(MetaMessage("key_signature", key="Dm"))
    ticks = len(SCORE) * 4 * PPQ
    conductor.append(MetaMessage("end_of_track", time=ticks))
    for name, events in compose().items():
        channel, program = PARTS[name]
        track = MidiTrack()
        score.tracks.append(track)
        track.append(MetaMessage("track_name", name=name))
        track.append(Message("program_change", channel=channel, program=program))
        last = 0
        for tick, key, vel in sorted(events):
            track.append(Message("note_on" if vel else "note_off", channel=channel,
                                 note=key, velocity=vel, time=tick - last))
            last = tick
        track.append(MetaMessage("end_of_track", time=ticks - last))
    score.save(MIDI)


if __name__ == "__main__":
    from render import render
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--from-midi", type=Path, help="Render an edited score without rewriting the MIDI")
    parser.add_argument("--output", type=Path, default=OGG, help="Destination Ogg Vorbis file")
    args = parser.parse_args()
    if args.from_midi is None:
        write_midi()
    render(args.from_midi or MIDI, args.output)
