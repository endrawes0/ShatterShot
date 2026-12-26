# /// script
# requires-python = ">=3.11"
# dependencies = ["mido==1.3.3", "numpy==2.2.6", "scipy==1.15.3"]
# ///
"""Afterglow — ShatterShot main theme. Run with uv run tools/music/main_theme.py."""

import argparse
from pathlib import Path

from score import CHORDS, Score, groove, pitch

HERE = Path(__file__).resolve().parent
MUSIC = HERE.parents[1] / "assets/music"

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
    song = Score("Afterglow", 80, len(SCORE), ("Glass", "Embers", "Halo", "Pulse", "Kit"))
    note = song.note
    for bar, (chord, line) in enumerate(SCORE):
        song.bar = bar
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
    return song


if __name__ == "__main__":
    from render import render
    from functools import partial
    import combat, encounters, outcomes, rooms

    tracks = {
        "menu": ("MainMenu", compose, .59),
        "combat": ("Combat", combat.compose, .64),
        "shop": ("Shop", rooms.shop, .57),
        "rest": ("Rest", rooms.rest, .71),
        "map": ("Map", rooms.route, .78),
        "victory": ("Victory", outcomes.victory, .63),
        "defeat": ("Defeat", outcomes.defeat, .70),
        "elite": ("Elite", encounters.elite, .65),
        "boss1": ("Boss1", encounters.warden, .67),
        "boss2": ("Boss2", encounters.leviathan, .67),
        "boss3": ("Boss3", encounters.crown, .65),
    }
    for room in encounters.FIGHTS:
        key = "planning" if room == "combat" else room + "_planning"
        asset = "Planning" if room == "combat" else tracks[room][0] + "Planning"
        tracks[key] = (asset, partial(encounters.planning, room), .78)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--track", choices=[*tracks, "all"], default="menu")
    parser.add_argument("--from-midi", type=Path, help="Render an edited score without rewriting the MIDI")
    parser.add_argument("--output", type=Path, help="Destination Ogg Vorbis file")
    args = parser.parse_args()
    if args.track == "all" and (args.from_midi or args.output):
        parser.error("Choose one track with --from-midi or --output")
    for name, (asset, arrange, gain) in tracks.items():
        if args.track not in (name, "all"):
            continue
        midi = args.from_midi
        if midi is None:
            song = arrange()
            midi = HERE / (song.title.replace(" ", "") + ".mid")
            song.write_midi(midi)
        render(midi, args.output or MUSIC / (asset + "Theme.ogg"), gain)
