"""The eight songs, where their fireflies are, and the tune of the title.

art.py turns all of this into build/assets.inc, and model.py plays by it.
"""
from math import cos, pi, sin

# --- pitch ------------------------------------------------------------------
NAMES = "C C# D D# E F F# G G# A A# B".split()
LOWEST = 36                                     # C2, as MIDI counts


def pitch(name):
    """The number of a note such as F#4 in the table of frequencies."""
    letter, octave = name[:-1], int(name[-1])
    n = 12 * (octave + 1) + NAMES.index(letter) - LOWEST
    assert 0 <= n < 60, name
    return n


def registers():
    """The 11-bit frequencies of 60 semitones, for a square and for the wave."""
    square, wave = [], []
    for n in range(60):
        hz = 440 * 2 ** ((n + LOWEST - 69) / 12)
        square.append(max(0, round(2048 - 131072 / hz)))
        wave.append(max(0, round(2048 - 65536 / hz)))
    return square, wave


# --- how a firefly strays from its place ------------------------------------
STILL, SWAY, RING, EIGHT, RISE = range(5)


def paths():
    """128 steps of (dx, dy) for each way of moving."""
    turn = [2 * pi * i / 128 for i in range(128)]
    return [
        [(0, 0)] * 128,
        [(round(22 * sin(a)), round(3 * sin(2 * a))) for a in turn],
        [(round(14 * cos(a)), round(14 * sin(a))) for a in turn],
        [(round(24 * sin(a)), round(10 * sin(2 * a))) for a in turn],
        [(round(3 * sin(2 * a)), round(15 * sin(a))) for a in turn],
    ]


# --- the songs --------------------------------------------------------------
# A fly is (x, y, phase it starts at, note, way of moving, where on that path).
# They go from the lowest note to the highest. A frog is (column, row, frames
# until it first croaks, frames between croaks), and columns and rows are tiles.
# `tempo` is what a phase of 65536 gains each frame; `moon` is how many frames
# the moon takes over each of its 140 steps; `stars` are the last steps that
# still earn three and two.
class Song:
    def __init__(self, name, tempo, moon, stars, flies, frogs=(), hint=()):
        self.name, self.tempo, self.moon, self.stars = name, tempo, moon, stars
        self.flies, self.frogs, self.hint = flies, frogs, hint
        self.beat = round(65536 / tempo)


SONGS = [
    Song("Duet", 0x0380, 40, (22, 44), [
        (36, 80, 0x00, "D4", STILL, 0),
        (122, 58, 0x80, "A4", STILL, 0),
    ], hint=("Glow beside one",
             "firefly just as",
             "the other one",
             "does.")),
    Song("Trio", 0x0380, 40, (27, 52), [
        (30, 52, 0x00, "G4", STILL, 0),
        (82, 90, 0x58, "B4", STILL, 0),
        (134, 54, 0xB0, "D5", STILL, 0),
    ], hint=("Two in time are",
             "a beat to join.",
             "Keep it in your",
             "head as you fly.")),
    Song("Quartet", 0x0400, 40, (36, 66), [
        (26, 86, 0x00, "E4", STILL, 0),
        (58, 46, 0x40, "G4", STILL, 0),
        (98, 90, 0x80, "B4", STILL, 0),
        (138, 48, 0xC0, "D5", STILL, 0),
    ], frogs=[(14, 9, 300, 560)],
        hint=("A croak puts them",
              "off. Glow at the",
              "frog in time and",
              "it will hush.")),
    Song("Quintet", 0x0400, 40, (42, 76), [
        (24, 48, 0x00, "C4", STILL, 0),
        (46, 90, 0x34, "E4", STILL, 0),
        (80, 60, 0x68, "G4", EIGHT, 0),
        (116, 92, 0x9C, "B4", STILL, 0),
        (138, 50, 0xD0, "D5", STILL, 0),
    ], hint=("One of these will",
             "not sit still.",
             "Catch it as it",
             "comes by.")),
    Song("Sextet", 0x0400, 42, (48, 86), [
        (22, 68, 0x00, "D4", STILL, 0),
        (54, 44, 0x2C, "F#4", SWAY, 0),
        (56, 94, 0x58, "A4", STILL, 0),
        (98, 50, 0x84, "B4", STILL, 0),
        (112, 92, 0xB0, "D5", STILL, 0),
        (142, 60, 0xD8, "F#5", RISE, 32),
    ], frogs=[(9, 8, 360, 600)],
        hint=("Sing to the ones",
              "by the frog last.",
              "The moon is not",
              "in any hurry.")),
    Song("Septet", 0x0440, 42, (58, 98), [
        (20, 46, 0x00, "F3", STILL, 0),
        (26, 92, 0x24, "C4", STILL, 0),
        (62, 60, 0x48, "E4", STILL, 0),
        (90, 98, 0x70, "G4", STILL, 0),
        (96, 44, 0x94, "A4", STILL, 0),
        (120, 86, 0xB8, "C5", STILL, 0),
        (144, 54, 0xDC, "E5", STILL, 0),
    ], frogs=[(5, 9, 320, 680), (15, 8, 660, 680)],
        hint=("Two frogs, and",
              "they take turns.",
              "Shine on each one",
              "on the beat.")),
    Song("Octet", 0x0440, 42, (66, 106), [
        (18, 58, 0x00, "G3", STILL, 0),
        (34, 96, 0x20, "D4", STILL, 0),
        (50, 48, 0x40, "G4", RING, 0),
        (78, 82, 0x60, "A4", STILL, 0),
        (90, 44, 0x80, "B4", STILL, 0),
        (112, 96, 0xA0, "D5", STILL, 0),
        (122, 54, 0xC0, "F#5", EIGHT, 64),
        (146, 86, 0xE0, "A5", STILL, 0),
    ], frogs=[(5, 8, 340, 680), (16, 9, 680, 680)],
        hint=("They pull at each",
              "other. Get close",
              "to the beat, and",
              "they will settle.")),
    Song("Encore", 0x0500, 42, (70, 110), [
        (22, 50, 0x00, "D3", RISE, 0),
        (32, 92, 0x20, "A3", STILL, 0),
        (56, 62, 0x40, "D4", RING, 40),
        (76, 96, 0x60, "F#4", SWAY, 90),
        (92, 46, 0x80, "A4", STILL, 0),
        (116, 72, 0xA0, "C#5", EIGHT, 20),
        (124, 98, 0xC0, "E5", STILL, 0),
        (144, 48, 0xE0, "A5", STILL, 0),
    ], frogs=[(3, 8, 320, 640), (13, 5, 640, 640)],
        hint=("Everything at",
              "once, and a beat",
              "that is quicker.",
              "Bravo for coming.")),
]

# Flies that only decorate: over the lake of the title, and of the last page.
TITLE_FLIES = [
    (20, 66, 0x00, "D4", RING, 0), (44, 90, 0x37, "D4", EIGHT, 30),
    (30, 99, 0x5E, "D4", SWAY, 64), (72, 74, 0x81, "D4", EIGHT, 90),
    (86, 88, 0x9C, "D4", RING, 50), (112, 80, 0xB3, "D4", SWAY, 10),
    (134, 88, 0xD5, "D4", RING, 100), (142, 70, 0xF0, "D4", RISE, 20),
]
FINALE_FLIES = [
    (24, 70, 0x00, "D4", STILL, 0), (38, 84, 0x00, "D4", STILL, 0),
    (54, 94, 0x00, "D4", STILL, 0), (71, 99, 0x00, "D4", STILL, 0),
    (89, 99, 0x00, "D4", STILL, 0), (106, 94, 0x00, "D4", STILL, 0),
    (122, 84, 0x00, "D4", STILL, 0), (136, 70, 0x00, "D4", STILL, 0),
]


def staff_rows(n):
    """How far down the 32-pixel staff each of n notes sits, lowest first."""
    step = {2: 9, 3: 6, 4: 6, 5: 5, 6: 4, 7: 3, 8: 3}[n]
    top = 16 - step * (n - 1) / 2
    return [int(top + step * (n - 1 - i)) for i in range(n)]


# --- the tune ---------------------------------------------------------------
# An evening song in G, four beats to the bar and sixteen bars. The melody is
# written as note and length in eighths; the harmony as a chord for each bar
# or half bar, from which the broken chords and the bass are made.
MELODY = """
B4 4  D5 2  G5 2   |  F#5 3 E5 1  D5 4   |  E5 3  D5 1  B4 2  G4 2  |  A4 6  - 2
B4 3  D5 1  F#5 2  A5 2   |  G5 3  F#5 1  E5 4  |  C5 2  E5 2  G5 2  E5 2  |  F#5 3 E5 1  D5 4
G5 4  E5 2  B4 2   |  F#5 4  D5 2  A4 2  |  E5 3  C5 1  A4 2  C5 2  |  B4 6  D5 2
E5 2  G5 2  B5 3  A5 1  |  F#5 4  G5 2  E5 2  |  C5 2  E5 2  D5 2  A4 2  |  G4 6  - 2
"""
CHORDS = """
G G Em7 Em7 Cmaj7 Cmaj7 D D  Bm7 Bm7 Em Em Am7 Am7 D7 D7
Cmaj7 Cmaj7 Bm7 Bm7 Am7 Am7 G G  Cmaj7 Cmaj7 Bm7 Em Am7 D7 G G
"""
SHAPES = {          # the bass, and the four broken notes above it
    "G": ("G2", "D4 G3 B3 G3"), "Em7": ("E3", "D4 G3 B3 G3"),
    "Cmaj7": ("C3", "E4 G3 B3 G3"), "D": ("D3", "D4 F#3 A3 F#3"),
    "Bm7": ("B2", "D4 F#3 A3 F#3"), "Em": ("E3", "E4 G3 B3 G3"),
    "Am7": ("A2", "E4 G3 C4 G3"), "D7": ("D3", "C4 F#3 A3 F#3"),
}
EIGHTH = 16                                     # frames: half a bar is 64
REST = 60


def tune():
    """Three lists of (note, length in eighths): melody, broken chords, bass."""
    melody = []
    for bar in MELODY.replace("\n", "|").split("|"):
        words = bar.split()
        if not words:
            continue
        notes = [(REST if n == "-" else pitch(n), int(length))
                 for n, length in zip(words[::2], words[1::2])]
        assert sum(length for _, length in notes) == 8, bar
        melody += notes
    chords = CHORDS.split()
    assert len(chords) == 32
    broken = [(pitch(n), 1) for c in chords for n in SHAPES[c][1].split()]
    bass = [(pitch(SHAPES[c][0]), 4) for c in chords]
    total = {sum(length for _, length in part) for part in (melody, broken, bass)}
    assert total == {128}, total
    return melody, broken, bass


# --- words ------------------------------------------------------------------
def page(*lines):
    rows = [line.ljust(20) for line in lines]
    rows += [" " * 20] * (18 - len(rows))
    assert len(rows) == 18 and all(len(r) == 20 for r in rows), rows
    return rows


GUIDE = [
    page("",
         "    How to sing",
         "",
         " Each firefly has a",
         " note, and sings it",
         " whenever it glows.",
         "",
         " Fly close and glow",
         " with A. It starts",
         " again from your",
         " light.",
         "",
         " So glow by one as",
         " the others do, and",
         " it will join them.",
         "",
         "",
         " A more      B back"),
    page("",
         "    The meadow",
         "",
         " The staff shows the",
         " beat. Notes sound",
         " as they reach the",
         " bar. Those near you",
         " are filled in.",
         "",
         " Frogs croak and put",
         " singers off. Glow",
         " at one to hush it.",
         "",
         " Bring all together",
         " for four beats, and",
         " before moonset.",
         "",
         " A back"),
]

PROGRAMME = page("",
                 "  Tonight's songs",
                 "",
                 *[f"   {i + 1} {s.name}" for i, s in enumerate(SONGS)],
                 "", "", "", "", "", "",
                 " A sing     B title")

# What slides in over the staff: four rows each. The stars go in at row 0.
NOTICES = {
    "PAUSE": ("", "  A moment's rest", " START      SELECT", " go on      leave"),
    "WON": ("", "   In unison!", "", " A next     B again"),
    "LOST": ("", "  The moon is down.", "", " A again    B leave"),
}


def notice(name):
    rows = [line.ljust(20) for line in NOTICES[name]]
    assert all(len(r) == 20 for r in rows), rows
    return rows
