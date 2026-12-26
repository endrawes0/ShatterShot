"""Notation and type 1 MIDI export shared by the ShatterShot scores."""
from mido import Message, MetaMessage, MidiFile, MidiTrack, bpm2tempo

PPQ = 480
# Channel, General MIDI preview program. The game uses the synths in render.py.
PARTS = {"Glass": (0, 85), "Embers": (1, 28), "Halo": (2, 4),
         "Pulse": (3, 33), "Brass": (4, 62), "Sub": (5, 38), "Mallets": (6, 11),
         "Felt": (7, 0), "Air": (8, 89), "Kit": (9, 0)}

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
    "Fmaj9":    "F2 E3 A3 C4 G4",
    "Am7":      "A1 G3 A3 C4 E4",
    "D7b9":     "D2 F#3 A3 C4 Eb4",
    "Ebmaj7":   "Eb2 G3 Bb3 D4 G4",
    "G13":      "G1 F3 B3 D4 E4",
    "Cmaj9":    "C2 E3 G3 B3 D4",
}


def pitch(name):
    return 12 * (int(name[-1]) + 1) + "C.D.EF.G.A.B".index(name[0]) + {"b": -1, "#": 1}.get(name[1], 0)


# Positions within a bar are sixteenths. Delay every second sixteenth
# to 58% of its eighth, keeping the downbeats and the loop length exact.
def groove(step):
    return step / 4 + (step % 2) * .04


class Score:
    def __init__(self, title, bpm, bars, parts, meter=4, key="Dm"):
        self.title = title
        self.bpm = bpm
        self.bars = bars
        self.meter = meter
        self.key = key
        self.parts = {name: [] for name in parts}
        self.bar = 0

    def note(self, part, beat, key, length, velocity):
        start = round((self.meter * self.bar + beat) * PPQ)
        end = start + round(length * PPQ)
        if not 0 <= start < end <= self.bars * self.meter * PPQ:
            raise ValueError(f"{part} note outside {self.title} in bar {self.bar + 1}")
        self.parts[part].extend([(start, key, velocity), (end, key, 0)])

    def melody(self, part, line, velocity, swing=0, gate=.93):
        """One cell per eighth. Dot holds the note, dash rests."""
        cells = line.split()
        if len(cells) != 2 * self.meter:
            raise ValueError(f"Wrong meter in {self.title}, bar {self.bar + 1}")
        for i, key in enumerate(cells):
            if key in ("-", "."):
                continue
            end = i + 1
            while end < len(cells) and cells[end] == ".":
                end += 1
            start = i / 2 + (i % 2) * swing
            length = (end / 2 - start) * gate
            self.note(part, start, pitch(key), length, velocity - (i % 2) * 7)

    def write_midi(self, path):
        score = MidiFile(type=1, ticks_per_beat=PPQ)
        conductor = MidiTrack()
        score.tracks.append(conductor)
        conductor.append(MetaMessage("track_name", name=self.title))
        conductor.append(MetaMessage("set_tempo", tempo=bpm2tempo(self.bpm)))
        conductor.append(MetaMessage("time_signature", numerator=self.meter, denominator=4))
        conductor.append(MetaMessage("key_signature", key=self.key))
        ticks = self.bars * self.meter * PPQ
        conductor.append(MetaMessage("end_of_track", time=ticks))
        for name, events in self.parts.items():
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
        score.save(path)
