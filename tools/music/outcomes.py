"""The same opening interval resolves in opposite directions on the results screens."""
from score import CHORDS, Score, pitch


def victory():
    # First Light. Raise F to F# for the final statement, then settle into a
    # quieter groove while the player reads the run report.
    chords = {
        **CHORDS,
        "D6":    "D2 F#3 A3 B3 E4",
        "Bm7":   "B1 F#3 A3 B3 D4",
        "Gmaj7": "G1 F#3 B3 D4 G4",
        "Em9":   "E2 G3 B3 D4 F#4",
        "A9":    "A1 G3 B3 C#4 E4",
    }
    bars = [
        ("D6",    "D4 . - A3 B3 . E4 ."), ("Gmaj7", "F#4 . . G4 A4 - B4 ."),
        ("Bm7",   "D5 . B4 . - A4 F#4 ."), ("A9",   "E4 . . - - E4 A4 C#5"),
        ("D6",    "D5 . - A4 B4 . E5 ."), ("Bm7",   "F#5 . . E5 D5 . A4 ."),
        ("Gmaj7", "B4 . D5 . G5 . F#5 ."), ("A9",   "E5 . C#5 . . - - -"),
        ("Em9",   "- G4 B4 . D5 . . -"), ("A9",     "C#5 . B4 A4 . - - -"),
        ("D6",    "F#4 . A4 . E5 . D5 ."), ("Bm7",  "B4 . . - A4 . . -"),
        ("Gmaj7", "G4 . . B4 D5 . A4 -"), ("D6",    "F#4 . . . - - - -"),
        ("Em9",   "E4 . G4 . B4 . D5 ."), ("A9",    "C#5 . . - - - - -"),
    ]
    song = Score("First Light", 100, len(bars), ("Brass", "Glass", "Halo", "Pulse", "Kit"), key="D")
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, chords[chord].split())
        song.melody("Brass" if bar < 4 else "Glass", line, 91 if bar < 4 else 78)
        for i, key in enumerate(keys):
            song.note("Halo", i * .024, key, 1.83, 74)
            song.note("Halo", 2.52, key, .7, 64)
        song.note("Pulse", 0, root, 1.82, 97)
        song.note("Pulse", 2.5, root + 7, .88, 83)
        song.note("Kit", 0, 36, .18, 96)
        song.note("Kit", 2, 38 if bar < 8 else 37, .17, 92)
        if bar < 8:
            song.note("Kit", 2.5, 36, .18, 76)
            for beat in (.5, 1.5, 2.5, 3.5):
                song.note("Kit", beat, 46 if beat == 3.5 else 42, .15, 67)
    return song


def defeat():
    # Last Ember. The unanswered pickup lands on a descending bass line.
    bars = [
        ("Dm9",   "D5 . . A4 C5 . E5 ."), ("Dm/C",  "D5 . . . - - - -"),
        ("Bbmaj9","C5 . A4 . . - F4 ."), ("F/A",    "G4 . . . - - - -"),
        ("Gm9",   "Bb4 . . A4 G4 . D4 ."), ("Dm9",  "F4 . E4 . . . - -"),
        ("Ebmaj7","Eb4 . . . G4 . Bb4 ."), ("A7b9", "A4 . . . - - - -"),
        ("Dm9",   "D4 . . A3 C4 . E4 ."), ("Bbmaj9","F4 . . E4 D4 . - -"),
        ("Gm9",   "Bb3 . D4 . . . - -"), ("A7sus4", "A3 . . . - - - -"),
    ]
    song = Score("Last Ember", 64, len(bars), ("Felt", "Air", "Halo"))
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.melody("Felt", line, 84 if bar < 4 else 73)
        song.note("Halo", 0, root, 3.35, 95)
        for i, key in enumerate(keys):
            song.note("Air", i * .085, key, 3.42, 54)
        for i in range(3):
            song.note("Halo", 1.5 + i * .75, keys[3 - i], .66, 56 - i * 4)
    return song
