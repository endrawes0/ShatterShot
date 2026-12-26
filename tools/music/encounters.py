"""Encounter scores. Planning and volley share a harmonic timeline in each room."""
import combat
from score import CHORDS, Score, groove, pitch


# Each verse has a contrasting middle eight and a varied return.
ELITE = [
    ("Dm9",   "D5 - A4 - C5 E5 - D5"), ("G6",    "- B4 D5 . - E5 B4 -"),
    ("Dm/C",  "A4 C5 - A4 - F4 G4 -"), ("Bbmaj9","F4 . - A4 D5 - - -"),
    ("Gm9",   "G4 - Bb4 - D5 . A4 -"), ("Am7",   "- C5 E5 - G5 E5 - C5"),
    ("G6",    "B4 . D5 - E5 - D5 -"), ("A7b9",  "C#5 . - G4 - E4 A4 -"),
    ("Fmaj9", "- - A4 C5 . - G5 -"), ("C/E",    "E5 . . D5 C5 - - -"),
    ("G6",    "D5 . - B4 . - A4 G4"), ("Gm9",   "Bb4 . . - - - - -"),
    ("Bbmaj9","- F4 D5 . C5 . A4 -"), ("Am7",   "G4 - E4 - A4 . . -"),
    ("A7sus4","- A4 D5 - E5 . D5 -"), ("A7b9",  "C#5 . - - - A4 G4 E4"),
    ("Dm9",   "D5 - A4 C5 - E5 . -"), ("G6",    "- B4 D5 - E5 G5 - E5"),
    ("Dm/C",  "F5 - E5 - D5 C5 - A4"), ("F/A",  "C5 . - - - G4 A4 -"),
    ("Gm9",   "Bb4 - G4 - D5 . F5 -"), ("Bbmaj9","- F5 . D5 - C5 A4 -"),
    ("G6",    "B4 - D5 E5 . - D5 -"), ("A7sus4","A4 . - E4 . - - -"),
]

WARDEN = [
    ("Dm9",   "D4 . - - D4 - A3 -"), ("Bb/D",   "F4 - - D4 - Bb3 A3 -"),
    ("Dm9",   "C4 - E4 - - D4 . -"), ("Ebmaj7", "Eb4 . . - Bb3 - G3 -"),
    ("Dm9",   "D4 - A3 - C4 . E4 -"), ("Gm9",   "G4 - - D4 Bb3 . - -"),
    ("Bbmaj9","F4 . - D4 C4 - A3 -"), ("A7b9",  "C#4 - - A3 . - - -"),
    ("Gm9",   "G3 . Bb3 . - D4 F4 -"), ("Dm9",   "E4 . D4 . - - - -"),
    ("Ebmaj7","G4 - Eb4 - D4 . Bb3 -"), ("Bb/D", "F3 . . - - A3 Bb3 -"),
    ("Gm9",   "D4 . - Bb3 G3 . - -"), ("Ebmaj7", "Eb4 . - D4 - Bb3 . -"),
    ("A7sus4","E4 - D4 - E4 - D4 -"), ("A7b9",  "C#4 . - - - E3 A3 -"),
    ("Dm9",   "D4 - - A3 C4 - E4 -"), ("Bb/D",   "F4 - D4 . - F4 D4 -"),
    ("Dm9",   "A3 - C4 D4 . - A3 -"), ("Ebmaj7", "Eb4 - G4 . Bb4 - G4 -"),
    ("Dm9",   "A4 . - F4 - D4 C4 -"), ("Gm9",   "Bb3 . G3 . - D4 . -"),
    ("Ebmaj7","Eb4 - - Bb3 G3 . - -"), ("A7b9",  "A3 . . - - - - -"),
]

LEVIATHAN = [
    ("Gm9",   "D5 . . A4 Bb4 ."), ("Dm9",    "C5 . E5 . . -"),
    ("Ebmaj7","G5 . . . D5 ."), ("Bbmaj9",  "- C5 D5 . A4 -"),
    ("Gm9",   "Bb4 . G4 . D4 ."), ("Dm9",    "F4 . . - A4 ."),
    ("Ebmaj7","Bb4 . . D5 . Eb5"), ("A7b9",  "E5 . . . . -"),
    ("Dm9",   "A4 . . - - -"), ("Dm/C",     "- F4 A4 C5 . ."),
    ("Bbmaj9","D5 . . C5 A4 ."), ("F/A",     "G4 . . . - -"),
    ("Gm9",   "- D4 G4 Bb4 . ."), ("Am7",    "C5 . . E5 . ."),
    ("Bbmaj9","F5 . E5 D5 . ."), ("C9",      "G5 . . . . -"),
    ("Gm9",   "D5 . A4 Bb4 . ."), ("Dm9",    "- C5 E5 F5 . ."),
    ("Ebmaj7","G5 . . Bb5 . G5"), ("Bbmaj9", "F5 . D5 . . -"),
    ("Gm9",   "D5 . Bb4 . G4 ."), ("Ebmaj7", "Eb4 . G4 Bb4 . ."),
    ("Dm9",   "A4 . . E4 . F4"), ("D7b9",    "F#4 . . . - -"),
]

CROWN = [
    ("Dm9",   "D4 - A3 C4 - E4 . -"), ("F/A",   "A4 C5 - G5 . - F5 E5"),
    ("Bbmaj9","D4 - F4 - - C4 A3 -"), ("C9",    "- G4 D5 . E5 - G5 -"),
    ("Dm9",   "D4 . - A3 C4 - E4 -"), ("Ebmaj7","Eb5 - Bb4 D5 - G5 . -"),
    ("A7sus4","E4 - D4 - - A3 E4 -"), ("A7b9",  "C#5 . . - - E5 A4 -"),
    ("Bbmaj9","F4 . . D4 - A3 . -"), ("C9",     "E5 . D5 - - G4 C5 ."),
    ("Dm9",   "A4 . F4 - E4 . D4 -"), ("G6",     "B4 . - D5 . E5 G5 -"),
    ("Gm9",   "G4 . - F4 D4 - Bb3 -"), ("Am7",   "C5 - E5 . - G5 E5 -"),
    ("Bbmaj9","F4 - A4 . - F4 D4 -"), ("A7b9",   "C#5 - E5 G5 Bb5 - A5 -"),
    ("Dm9",   "D4 . - A3 C4 . E4 -"), ("Bb/D",   "F5 . - E5 D5 . A4 -"),
    ("Gm9",   "Bb3 . G3 D4 . - F4 -"), ("C9",    "G5 . E5 . D5 . C5 -"),
    ("Ebmaj7","G4 - Eb4 D4 - Bb3 . -"), ("Bbmaj9","F5 - D5 C5 - A4 . -"),
    ("A7sus4","A3 - E4 - D4 - A3 -"), ("A7b9",   "C#5 . - A4 . - - -"),
]

# Title, tempo, beats per bar and score. Every version can switch on the same sample.
FIGHTS = {
    "combat": ("Backspin", 120, 4, combat.BARS),
    "elite": ("Crosscurrent", 112, 4, ELITE),
    "boss1": ("Iron Circuit", 104, 4, WARDEN),
    "boss2": ("Undertow", 84, 3, LEVIATHAN),
    "boss3": ("Twin Suns", 128, 4, CROWN),
}


def planning(room):
    title, bpm, meter, bars = FIGHTS[room]
    title = "Sightlines" if room == "combat" else title + " Still"
    song = Score(title, bpm, len(bars), ("Halo", "Felt", "Air", "Kit"), meter)
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.note("Halo", 0, root, meter - .4, 91)
        for i in (0, 2, 3):
            song.note("Air", .04 * i, keys[i], meter - .28, 48)
        # Broken chords and a rim click imply the pulse. Restrict the main
        # melody to short quotations so players have space to read their cards.
        for i in range(meter):
            index = ((0, 2, 1, 3) if bar % 2 == 0 else (1, 3, 2, 0))[i]
            song.note("Halo", i + .51, keys[index], .4, 58 if i % 2 == 0 else 49)
        if bar % 4 in (0, 1):
            song.melody("Felt", line, 68, gate=.81)
        elif bar % 4 == 2:
            song.note("Felt", 1.5, keys[2] + 12, 1, 60)
        song.note("Kit", 0, 36, .1, 71)
        song.note("Kit", meter / 2, 37, .13, 57)
        if bar % 2:
            song.note("Kit", meter - .5, 70, .1, 63)
    return song


def elite():
    title, bpm, meter, bars = FIGHTS["elite"]
    song = Score(title, bpm, len(bars), ("Glass", "Halo", "Embers", "Pulse", "Kit"), meter)
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.melody("Glass", line, 84, swing=.035, gate=.73)
        for step in (2, 7, 13):
            for key in keys:
                song.note("Halo", groove(step), key, .36, 64)
        for step in (3, 6, 10, 15):
            song.note("Embers", groove(step), keys[(step + bar) % 4] + 12, .13, 80)
        for step, offset, length in ((0, 0, .66), (3, 12, .25), (6, 7, .4), (9, 0, .9), (14, 12, .3)):
            song.note("Pulse", groove(step), root + offset, length, 97 if offset == 0 else 81)
        for step in (0, 3, 9, 14):
            song.note("Kit", groove(step), 36, .18, 96)
        for step in (4, 12):
            song.note("Kit", groove(step) + .018, 38, .12, 96)
        for step in range(0, 16, 2):
            song.note("Kit", step / 4, 46 if step == 6 else 42, .12, 66 if step % 4 else 53)
        if bar % 4 == 3:
            for i in range(3):
                song.note("Kit", 3.5 + i / 6, 45, .09, 60 + 12 * i)
    return song


def warden():
    title, bpm, meter, bars = FIGHTS["boss1"]
    song = Score(title, bpm, len(bars), ("Brass", "Mallets", "Halo", "Sub", "Kit"), meter)
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.melody("Brass", line, 99, gate=.77)
        # Four rotating accents echo the Warden's shields.
        for i in range(4):
            strong = i == bar % 4
            song.note("Kit", i, 45, .22, 102 if strong else 61)
            song.note("Mallets", i + .5, keys[(bar + i) % 4] + 12, .31, 73 if strong else 53)
        for beat in (0, 1.5, 2.75):
            song.note("Sub", beat, root, .88 if beat == 0 else .6, 96)
            song.note("Kit", beat, 36, .15, 99)
        for key in keys:
            song.note("Halo", 1, key + 12, .36, 64)
        song.note("Kit", 2.01, 38, .2, 108)
        if bar % 4 == 3:
            song.note("Kit", 3.5, 46, .15, 74)
    return song


def leviathan():
    title, bpm, meter, bars = FIGHTS["boss2"]
    song = Score(title, bpm, len(bars), ("Glass", "Air", "Halo", "Sub", "Kit"), meter)
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        song.melody("Glass", line, 85)
        for key in keys:
            song.note("Air", 0, key, 2.77, 59)
        # Two groups of three eighths over a three-beat falling bass.
        for i, index in enumerate((0, 1, 3, 2, 1, 0)):
            song.note("Halo", i / 2, keys[index], .39, 69)
            song.note("Kit", i / 2, 70, .11, 69 if i % 3 == 0 else 45)
        song.note("Sub", 0, root + 12, .83, 77)
        song.note("Sub", 1, root, 1.78, 93)
        song.note("Kit", 0, 36, .2, 106)
        song.note("Kit", 1.52, 38, .16, 89)
        song.note("Kit", 2.5, 45, .24, 94)
        if bar % 4 == 3:
            song.note("Kit", 1, 49, 2, 83)
    return song


def crown():
    title, bpm, meter, bars = FIGHTS["boss3"]
    song = Score(title, bpm, len(bars), ("Brass", "Glass", "Halo", "Sub", "Kit"), meter)
    for bar, (chord, line) in enumerate(bars):
        song.bar = bar
        root, *keys = map(pitch, CHORDS[chord].split())
        # Two cores trade phrases and finally play in octaves together.
        voice = "Glass" if bar % 2 else "Brass"
        song.melody(voice, line, 85 if bar % 2 else 99, gate=.87)
        if bar >= 16:
            other = "Brass" if bar % 2 else "Glass"
            for i, key in enumerate(line.split()):
                if key not in (".", "-"):
                    song.note(other, i / 2, pitch(key) + (-12 if bar % 2 else 12), .34, 71)
        for i in range(8):
            song.note("Halo", i / 2, keys[(i * 3 + bar) % 4], .37, 73)
            song.note("Kit", i / 2, 46 if i in (3, 7) else 42, .09, 68 if i % 2 else 48)
        for beat in (0, 1.75, 2.5, 3.5):
            song.note("Sub", beat, root + (12 if beat == 3.5 else 0), .39 if beat else 1.3, 95)
            song.note("Kit", beat, 36, .17, 98)
        for beat in (1, 3):
            song.note("Kit", beat, 38, .16, 100)
        if bar % 4 == 3:
            song.note("Kit", 2, 49, 2, 78)
    return song
