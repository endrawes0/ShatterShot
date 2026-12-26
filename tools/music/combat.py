"""Backspin. A half-time beat opens into a running backbeat for the volley."""
from score import CHORDS, Score, pitch

# The horn calls reduce Afterglow's D-A-C-E phrase to short syncopations.
# The softer lead takes over for eight bars between the two main sections.
BARS = [
    ("Dm9",    "D4 - - A3 C4 - E4 -"),
    ("Dm/C",   "F4 . - E4 D4 - - -"),
    ("Bbmaj9", "- A3 C4 D4 - F4 . -"),
    ("A7b9",   "E4 . - - - - C#4 -"),

    ("Dm9",    "D4 - D4 - - A3 C4 -"),
    ("F/A",    "C4 . - A3 - G3 A3 -"),
    ("Gm9",    "Bb3 - D4 . - F4 D4 -"),
    ("Bbmaj9", "- - A3 C4 D4 . - -"),
    ("Dm9",    "D4 . - A3 C4 - E4 -"),
    ("C9",     "G4 - E4 D4 . - C4 -"),
    ("Bbmaj9", "- F4 D4 - - C4 A3 ."),
    ("A7b9",   "Bb3 - A3 . - - - -"),

    ("Gm9",    "G3 - - D4 - Bb3 A3 -"),
    ("Am7",    "C4 . - E4 G4 - - E4"),
    ("Bbmaj9", "F4 . - D4 . - C4 -"),
    ("C9",     "G3 - C4 . - D4 E4 -"),
    ("Dm9",    "D4 - - A3 C4 - E4 -"),
    ("Ebmaj7", "Eb4 . - - Bb3 - G3 -"),
    ("A7sus4", "A3 - E4 - D4 . - A3"),
    ("A7b9",   "C#4 . . - - - - -"),

    ("Dm9",    "- A4 D5 . . C5 E5 ."),
    ("Dm/C",   "F5 . . E5 D5 . - -"),
    ("Bbmaj9", "- - A4 C5 . D5 A4 -"),
    ("F/A",    "G4 . . . - - - -"),
    ("Gm9",    "Bb4 . - A4 G4 - D4 -"),
    ("Am7",    "- E4 A4 . C5 - E5 -"),
    ("Bbmaj9", "F5 . - D5 . A4 C5 -"),
    ("A7b9",   "C#5 . . - - - - A4"),

    ("Dm9",    "D4 - - A3 C4 - E4 -"),
    ("Bb/D",   "F4 . - D4 - C4 A3 -"),
    ("Gm9",    "Bb3 - - D4 F4 - G4 -"),
    ("C9",     "- E4 . D4 - - C4 -"),
    ("Dm9",    "D4 - A3 - - C4 E4 -"),
    ("F/A",    "G4 . - F4 - C4 . -"),
    ("Bbmaj9", "D4 - - C4 A3 - F3 -"),
    ("A7sus4", "E3 . - A3 D4 - - -"),

    ("Gm9",    "- Bb3 D4 . - - F4 -"),
    ("Ebmaj7", "Eb4 . - D4 Bb3 . - -"),
    ("A7sus4", "E4 - D4 . - A3 E3 -"),
    ("A7b9",   "A3 - - - - - - C#4"),
]


def drums(note, bar, breakdown, kicks):
    for step in kicks:
        note("Kit", step / 4, 36, .14, 109 if step == 0 else 96)
    if bar == 39:
        for step in (8, 11, 14):
            note("Kit", step / 4, 45, .22, 100)
        return
    snare = (4, 12) if 12 <= bar < 19 or 28 <= bar < 36 else (8,)
    for step in snare:
        note("Kit", step / 4 + .017, 38, .16, 99)
    if breakdown:
        for step in (2, 6, 10, 14):
            note("Kit", step / 4, 42, .1, 49)
        return
    # Cut a hole in the hats for a triplet roll every other bar.
    for step in range(0, 16, 2):
        if step == 14 and bar % 2:
            for i, vel in enumerate((74, 47, 61)):
                note("Kit", 3.5 + i / 6, 42, .08, vel)
        else:
            note("Kit", step / 4, 46 if step == 6 else 42, .12, 64 if step % 4 == 0 else 51)
    if bar % 4 == 3:
        note("Kit", 3.25, 45, .16, 82)
    if bar in (3, 11, 27, 35):
        note("Kit", 2, 49, 2, 69)


def compose():
    song = Score("Backspin", 120, len(BARS), ("Brass", "Glass", "Halo", "Sub", "Kit"))
    note = song.note
    for bar, (chord, line) in enumerate(BARS):
        song.bar = bar
        bass, *keys = map(pitch, CHORDS[chord].split())
        breakdown = 20 <= bar < 28
        song.melody("Glass" if breakdown else "Brass", line, 83 if breakdown else 94, gate=.78)
        if bar in (1, 7, 11, 15, 31, 35):
            for i, key in enumerate(keys[-2:]):
                note("Glass", 3 + .5 * i, key + 12, .37, 71)
        # The keyboard marks the offbeats while the sub follows the kick.
        hits = [(0, 2.8)] if breakdown else [(.75, .32), (2.5, .57)]
        for beat, duration in hits:
            for key in keys:
                note("Halo", beat, key + (0 if breakdown else 12), duration, 65 if breakdown else 53)
        kicks = ((0, 6, 11), (0, 3, 10, 14), (0, 7, 10), (0, 5, 11))[bar % 4]
        if breakdown:
            kicks = (0, 10) if bar >= 24 else (0,)
        if bar in (19, 39):
            kicks = (0,)
        drums(note, bar, breakdown, kicks)
        # Keep the fundamental above 40 Hz, with short octave answers.
        if bass > 40:
            bass -= 12
        for i, step in enumerate(kicks):
            stop = kicks[i + 1] if i + 1 < len(kicks) else 16
            octave = 12 if step in (3, 7, 14) else 0
            length = min((stop - step) / 4 - .09, 2.48 if breakdown else 1.48)
            note("Sub", step / 4, bass + octave, length, 91 if i == 0 else 84)
    return song
