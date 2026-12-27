"""Three views of the main theme, from the route to the workshop."""
from score import CHORDS, Score, groove, pitch


def shop():
    # Pocket Change. A walking bass connects two sets of ii-V turnarounds.
    bars = [
        ("Fmaj9",  "- A4 C5 - E5 . D5 C5"),
        ("Am7",    "A4 - - E4 G4 . - -"),
        ("D7b9",   "- F#4 A4 C5 Eb5 - D5 -"),
        ("Gm9",    "Bb4 . - D5 - A4 G4 -"),
        ("C9",     "- E4 G4 - Bb4 D5 . -"),
        ("F/A",    "C5 . - A4 - - - -"),
        ("Gm9",    "D5 - A4 C5 . - Bb4 G4"),
        ("C9",     "E4 . . - - - G4 Bb4"),
        ("Am7",    "C5 . - E5 G5 - E5 C5"),
        ("D7b9",   "- A4 C5 - F#4 . - -"),
        ("Gm9",    "G4 - Bb4 D5 . - A4 -"),
        ("G13",    "B4 . - E5 D5 - - -"),
        ("Cmaj9",  "- B4 G4 - E4 . D4 -"),
        ("Am7",    "C4 - E4 - G4 - A4 C5"),
        ("Dm9",    "D5 . - A4 C5 - E5 -"),
        ("C9",     "- - G4 Bb4 - C5 D5 -"),
        ("Fmaj9",  "E5 . - D5 C5 . A4 -"),
        ("F/A",    "- - C5 A4 - G4 . -"),
        ("Bbmaj9", "F4 - A4 - C5 D5 . -"),
        ("G13",    "- B4 D5 E5 . - G5 -"),
        ("Am7",    "E5 - - C5 A4 - G4 E4"),
        ("D7b9",   "F#4 . A4 - C5 . - -"),
        ("Gm9",    "Bb4 - G4 - D4 . - G4"),
        ("C9",     "E4 . - - - - - -"),
    ]
    song = Score("Pocket Change", 96, len(bars), ("Mallets", "Embers", "Halo", "Pulse", "Kit"), key="F")
    note = song.note
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.melody("Mallets", line, 75, swing=.09, gate=.69)
        target = pitch(CHORDS[bars[(bar + 1) % len(bars)][0]].split()[0])
        fifth = root + (3 if chord == "F/A" else 7)
        approach = target + (1 if target < root else -1)
        # A short high thumb note interrupts the walk on alternate measures.
        walk = [(0, root, .81), (4, fifth, .72), (8, root + 12, .61), (12, approach, .87)]
        if bar % 2:
            walk = [(0, root, 1.24), (6, root + 12, .21), (9, fifth, .79), (14, approach, .34)]
        for step, key, length in walk:
            note("Pulse", groove(step), key, length, 85 if step == 0 else 73)
        for step in ((0, 7, 10) if bar % 2 == 0 else (2, 9)):
            for i, key in enumerate(keys):
                note("Halo", groove(step) + i * .009, key, .41 if step else .9, 61)
        for step in (3, 6, 13):
            for key in keys[1:3]:
                note("Embers", groove(step), key + 12, .11, 55 if step != 6 else 68)
        for step in (0, 10):
            note("Kit", step / 4, 36, .18, 83 if step == 0 else 69)
        for step in (4, 12):
            note("Kit", step / 4 + .029, 37, .12, 90)
        for i in range(8):
            note("Kit", i / 2 + (i % 2) * .09, 70, .14, 61 if i % 2 else 39)
        if bar % 4 == 3:
            note("Kit", 3.61, 46, .16, 54)
    return song


def rest():
    # Blue Hour. Slow triple time, with the opening leap stretched over two bars.
    bars = [
        ("Bbmaj9", "D5 . . . - A4"), ("F/A",    "C5 . . . . -"),
        ("Dm9",    "E5 . . D5 . ."), ("Am7",    "- - C5 . A4 ."),
        ("Gm9",    "Bb4 . . . A4 -"), ("Fmaj9",  "G4 . F4 . . ."),
        ("A7sus4", "E4 . . . - -"), ("A7b9",   "- - - - - -"),
        ("Dm9",    "A4 . . D5 . ."), ("Dm/C",   "F5 . E5 . D5 -"),
        ("Bbmaj9", "C5 . . . A4 ."), ("F/A",    "G4 . . . . -"),
        ("Gm9",    "- D4 G4 . Bb4 ."), ("C9",    "D5 . . . C5 ."),
        ("Fmaj9",  "A4 . . G4 - -"), ("Am7",    "E4 . . . . -"),
        ("Bbmaj9", "D5 . . . - A4"), ("C9",    "C5 . E5 . G5 ."),
        ("Dm9",    "F5 . . . E5 -"), ("F/A",    "C5 . . . . -"),
        ("Gm9",    "Bb4 . . A4 . G4"), ("Dm9",  "F4 . . . . -"),
        ("Am7",    "E4 . . - - -"), ("Fmaj9",  "- - - - - -"),
    ]
    song = Score("Blue Hour", 72, len(bars), ("Felt", "Air", "Mallets"), meter=3)
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.melody("Felt", line, 81, gate=.96)
        song.note("Felt", 0, root, 2.71, 88)
        for i in (0, 2, 3):
            song.note("Air", 0, keys[i], 2.82, 53)
        for i, key in enumerate((keys[0], keys[1], keys[2], keys[1])):
            song.note("Felt", .49 + i * .51, key, .76, (56, 53, 49, 44)[i])
        if bar % 4 == 3:
            song.note("Mallets", 1.5, keys[3] + 12, .75, 43)
            song.note("Mallets", 2.5, keys[1] + 12, .45, 38)
    return song


def route():
    # Waypoints. The lead is passed from the reed to a distant bell.
    bars = [
        ("Dm9",    "- - D5 . - - A4 ."), ("C/E",   "C5 . . - E5 . - -"),
        ("Fmaj9",  "G5 . . . - - E5 -"), ("Bbmaj9", "D5 . - C5 . . - -"),
        ("Gm9",    "- G4 . Bb4 - - D5 ."), ("Am7",  "C5 . . A4 . - - -"),
        ("Bbmaj9", "F4 . - A4 . C5 . -"), ("A7sus4","E4 . . . - - - -"),
        ("G6",     "B4 . . - D5 . E5 ."), ("Cmaj9", "G5 . . E5 . . - -"),
        ("Fmaj9",  "- A4 . C5 E5 . D5 -"), ("Dm9",  "A4 . . . - - - -"),
        ("Gm9",    "Bb4 . . D5 . - A4 -"), ("F/A",  "G4 . A4 . C5 . - -"),
        ("Bbmaj9", "D5 . . A4 C5 . . -"), ("A7sus4","E5 . . . - - - -"),
    ]
    song = Score("Waypoints", 80, len(bars), ("Glass", "Air", "Mallets", "Halo", "Kit"))
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.melody("Mallets" if bar % 4 in (1, 3) else "Glass", line, 67)
        song.note("Halo", 0, root, 3.49, 98)
        for i in (0, 1, 3):
            song.note("Air", 0, keys[i], 3.58, 49)
        for i, index in enumerate((0, 2, 1, 3, 2)):
            song.note("Halo", (.53, 1, 1.78, 2.52, 3.25)[i], keys[index], .66, 57)
        if bar % 4 != 3:
            song.note("Kit", 0, 36, .21, 67)
            song.note("Kit", 2.03, 37, .18, 56)
            song.note("Kit", 3.54, 70, .22, 50)
    return song
