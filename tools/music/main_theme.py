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
BPM = 80
PPQ = 480
# Channel, General MIDI preview program. The game mix uses the synths in render.py.
PARTS = {"Glass": (0, 85), "Embers": (1, 28), "Halo": (2, 4),
         "Pulse": (3, 33), "Kit": (9, 0)}

# Each bar is a bass note and a four-part upper voicing, low to high.
CHORDS = {
    "Dm9":      "D2 F3 A3 C4 E4",
    "Bbmaj9":   "Bb1 F3 A3 C4 D4",
    "Gm9":      "G1 F3 A3 Bb3 D4",
    "A7sus4":   "A1 E3 G3 A3 D4",
    "A7b9":     "A1 G3 Bb3 C#4 E4",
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
    # Open with two bars of keys and bass before the lead answers.
    ("Dm9",     "- - - - - - - -"),
    ("Bbmaj9",  "- - - - - - A4 C5"),
    ("Gm9",     "D5 . - A4 Bb4 . G4 ."),
    ("A7sus4",  "E4 . . . - - - -"),
    ("Dm9",     "- A4 D5 . . C5 E5 ."),
    ("Dm/C",    "F5 . . E5 D5 . A4 ."),
    ("Bbmaj9",  "C5 . A4 . F4 . G4 A4"),
    ("A7b9",    "E4 . - - - - A4 C#5"),
    # Full statement over the broken bass figure.
    ("Dm9",     "D5 . - A4 C5 . E5 -"),
    ("Bbmaj9",  "F5 . . - - E5 D5 A4"),
    ("F/A",     "C5 . G4 A4 . . C5 ."),
    ("C9",      "D5 . . C5 G4 . E4 ."),
    ("Gm9",     "- D4 G4 . Bb4 . A4 G4"),
    ("Bbmaj9",  "F4 . . A4 D5 . F5 ."),
    ("A7sus4",  "E5 . D5 . - A4 E5 D5"),
    ("A7b9",    "C#5 . . . . - A4 G4"),
    # Lift into F major. The high voice answers the opening interval.
    ("Fadd9",   "- - - - - - - -"),
    ("C/E",     "- - - - - - G4 E4"),
    ("Dm9",     "- A4 C5 D5 . . E5 ."),
    ("G6",      "B4 . . . - - D5 E5"),
    ("Bbmaj9",  "F5 . C5 . . A4 D5 ."),
    ("F/A",     "G5 . . . F5 . C5 ."),
    ("Gm9",     "Bb4 . D5 . G5 . F5 ."),
    ("A7sus4",  "E5 . . D5 . - - A4"),
    # Reprise, then clear the drums and leave the leading tone hanging.
    ("Dm9",     "D5 . - A4 C5 . E5 -"),
    ("Bb/D",    "F5 . . E5 D5 . A4 ."),
    ("Gm9",     "Bb4 . G4 D5 . . F5 ."),
    ("C9",      "G5 . E5 . D5 . C5 ."),
    ("Bbmaj9",  "A4 . . D5 . C5 A4 ."),
    ("Gm9",     "G4 . . - D4 . F4 G4"),
    ("A7sus4",  "A4 . . - - - - -"),
    ("A7b9",    "- - - - - - - -"),
]


def pitch(name):
    return 12 * (int(name[-1]) + 1) + "C.D.EF.G.A.B".index(name[0]) + {"b": -1, "#": 1}.get(name[1], 0)


# Positions within a bar are sixteenths. Delay every second sixteenth
# to 58% of its eighth, keeping the downbeats and the loop length exact.
def groove(step):
    return step / 4 + (step % 2) * .04


def beat_pattern(note, bar, sparse):
    # Let the keys ring on their own in the middle eight and on the turnaround.
    if bar in (16, 17, 31):
        return
    kicks = ((0, 6, 9), (0, 3, 10), (0, 7, 10, 14), (0, 6, 11))[bar % 4]
    for step in kicks:
        if not sparse or step in (0, 9, 10):
            note("Kit", groove(step), 36, .18, 108 if step == 0 else 92)
    for step in (4, 12):
        note("Kit", groove(step) + .033, 37 if sparse else 38, .14, 89 if step == 4 else 95)
    if not sparse:
        note("Kit", groove(11 if bar % 2 else 7), 38, .09, 39)
        for step in ((3, 13) if bar % 2 else (5, 9)):
            note("Kit", groove(step), 42, .08, 42)
    for step in range(0, 16, 2):
        if sparse and step % 4 == 0:
            continue
        if step == 14 and bar % 4 == 3:
            # Triplet pickup into the next phrase.
            for i, vel in enumerate((69, 42, 55)):
                note("Kit", 3.5 + i / 6, 42, .08, vel)
        else:
            hat = 46 if step == 10 and bar % 4 == 2 else 42
            note("Kit", groove(step) + .009, hat, .12, (59, 44, 66, 39)[step // 2 % 4])
    if bar in (7, 15, 23, 27):
        note("Kit", 2, 49, 2, 57)


def bass_line(note, bar, root, sparse):
    # Answer the kick with a clipped octave, then walk into the next root.
    if bar == len(SCORE) - 1:
        note("Pulse", 0, root, 1.66, 84)
        return
    next_chord = SCORE[bar + 1][0]
    target = pitch(CHORDS[next_chord].split()[0])
    approach = target - 1 if target > root else target + 1
    if sparse:
        note("Pulse", .02, root, 2.26, 88)
        if bar % 2:
            note("Pulse", groove(14), approach, .37, 68)
        return
    # In first inversion the chord's fifth is a minor third above the bass.
    fifth = root + {"F/A": 3, "C/E": 3, "Bb/D": 3, "Dm/C": 9}.get(SCORE[bar][0], 7)
    patterns = (
        [(0, root, 1.19, 99), (6, root + 12, .24, 74), (9, root, .83, 90), (14, approach, .38, 73)],
        [(0, root, .57, 94), (3, root, .23, 76), (6, fifth, .63, 81), (10, root, 1.1, 96)],
        [(0, root, 1.36, 97), (7, root + 12, .25, 78), (10, fifth, .56, 82), (14, root, .32, 91)],
        [(0, root, .88, 99), (6, root, .30, 81), (8, fifth, .57, 78), (11, root + 12, .23, 81),
         (14, approach, .36, 76)],
    )
    for step, key, length, velocity in patterns[bar % 4]:
        note("Pulse", groove(step) + .015, key, length, velocity)


def compose():
    parts = {name: [] for name in PARTS}

    def note(part, beat, key, length, velocity):
        start = round((4 * bar + beat) * PPQ)
        end = start + round(length * PPQ)
        parts[part].extend([(start, key, velocity), (end, key, 0)])

    for bar, (chord, line) in enumerate(SCORE):
        root, *upper = map(pitch, CHORDS[chord].split())
        sparse = bar in (0, 1, 16, 17, 18, 19, 30, 31)
        melody = line.split()
        assert len(melody) == 8
        for i, key in enumerate(melody):
            if key in ("-", "."):
                continue
            end = i + 1
            while end < 8 and melody[end] == ".":
                end += 1
            # Lay the lead a little behind the snare, with a few sixteenth pickups.
            behind = .031 if i % 2 == 0 else .058
            if i == 3 and bar in (8, 12, 24):
                behind = .29
            note("Glass", i / 2 + behind, pitch(key), (end - i) / 2 - behind - .06,
                 81 if i in (0, 3, 6) else 71)

        # Roll the voicing up from the left hand. The second stab is a reply.
        if sparse:
            comp = [(0, 2.67, 76), (13, .43, 61)]
        elif bar % 2:
            comp = [(0, .52, 73), (5, 1.06, 68), (11, .56, 76)]
        else:
            comp = [(0, 1.24, 78), (7, .34, 64), (10, .89, 71)]
        for step, length, velocity in comp:
            for i, key in enumerate(upper):
                note("Halo", groove(step) + .011 * i, key, length, velocity - 2 * i)

        # Muted guitar double stops in the rests between piano attacks.
        if not sparse:
            chops = [(3, 61), (9, 47), (14, 63)] if bar % 2 else [(5, 49), (9, 64), (15, 56)]
            for step, vel in chops:
                for i in (1, 3):
                    note("Embers", groove(step) + .006 * i, upper[i] + 12, .12, vel)
        bass_line(note, bar, root, sparse)
        beat_pattern(note, bar, sparse)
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
