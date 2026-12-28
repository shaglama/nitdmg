"""Draw everything Evensong shows and write it, with the songs, to build/.

Every picture is drawn here, by rule or as text, in four shades from 0, white,
to 3, black. The scenes are painted whole, then cut into tiles.
"""
import sys
from math import cos, hypot, pi, sin
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import font  # noqa: E402
import songs  # noqa: E402

BUILD = HERE.parent / "build"
W, H = 160, 144
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


# --- canvas -----------------------------------------------------------------
class Canvas:
    def __init__(self, shade=3):
        self.at = [[shade] * W for _ in range(H)]

    def dot(self, x, y, shade):
        if 0 <= x < W and 0 <= y < H:
            self.at[y][x] = shade

    def stamp(self, x, y, rows, key):
        for dy, row in enumerate(rows):
            for dx, ch in enumerate(row):
                if ch in key:
                    self.dot(x + dx, y + dy, key[ch])

    def dither(self, x, y, level, dark, light):
        """LEVEL from 0 to 1 of the light shade among the dark."""
        self.dot(x, y, light if level * 16 > BAYER[y % 4][x % 4] + 0.5 else dark)

    def tile(self, col, row):
        return tuple(tuple(self.at[row * 8 + y][col * 8:col * 8 + 8]) for y in range(8))


def chance(n):
    """A fixed scatter: the same picture on every machine and every build."""
    n = (n * 2654435761 + 0x9E3779B9) & 0xFFFFFFFF
    n ^= n >> 15
    n = (n * 2246822519) & 0xFFFFFFFF
    return (n ^ n >> 13) / 2 ** 32


# --- the lettering of the title ---------------------------------------------
def arc(cx, cy, rx, ry, a, b):
    """Points along an arc from angle A to B, clockwise from the right."""
    n = 48
    return [(cx + rx * cos(pi * (a + (b - a) * i / n) / 180),
             cy + ry * sin(pi * (a + (b - a) * i / n) / 180)) for i in range(n + 1)]


def line(*points):
    out = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        out += [(x0 + (x1 - x0) * i / 24, y0 + (y1 - y0) * i / 24) for i in range(25)]
    return out


LETTERS = {         # strokes in a box 14 wide and 22 tall
    "E": [arc(8, 11, 7, 10, 48, 312), line((1.5, 11), (11, 11))],
    "V": [line((0.5, 1), (7, 21), (13.5, 1)), arc(-0.6, 2.4, 1.8, 1.6, 180, 330)],
    "N": [line((1.5, 1), (1.5, 21)), arc(7, 8.5, 5.5, 7.5, 180, 360),
          line((12.5, 8.5), (12.5, 21))],
    "S": [arc(7, 6, 5.4, 5, 330, 90), arc(7, 16, 5.8, 5, 270, 510)],
    "G": [arc(8, 11, 7, 10, 15, 312), line((8.5, 12), (14, 12)),
          line((14.2, 12), (14.2, 20.5))],
}


def letter(canvas, ch, left, top):
    """Rounded strokes with a dim edge, drawn by the distance to the pen."""
    pen = [p for stroke in LETTERS[ch] for p in stroke]
    for y in range(-2, 25):
        for x in range(-3, 19):
            d = min(hypot(px - x, py - y) for px, py in pen)
            if d < 1.15:
                canvas.dot(left + x, top + y, 0)
            elif d < 1.75:
                canvas.dot(left + x, top + y, 1)
            elif d < 2.35:
                canvas.dot(left + x, top + y, 2)


def moon(canvas, cx, cy, radius, glow):
    """A full moon with its seas, and light in the air about it."""
    seas = [(-3.5, -3, 2.9), (2.2, -4.2, 1.9), (3.4, 1.8, 2.7), (-2.4, 3.8, 1.8)]
    reach = int(radius + glow)
    for y in range(-reach, reach + 1):
        for x in range(-reach, reach + 1):
            d = hypot(x, y)
            if d <= radius:
                sea = any(hypot(x - sx * radius / 9, y - sy * radius / 9) < r * radius / 9
                          for sx, sy, r in seas)
                canvas.dot(cx + x, cy + y, 1 if sea or d > radius - 0.8 else 0)
            elif d <= reach and canvas.at[cy + y][cx + x] == 3:
                level = (1 - (d - radius) / glow) * 0.7
                canvas.dither(cx + x, cy + y, level, 3, 2)


def stars(canvas, top, bottom, seed, count):
    for i in range(count):
        x = int(chance(seed + i * 3) * W)
        y = top + int(chance(seed + i * 3 + 1) * (bottom - top))
        if canvas.at[y][x] == 3 and all(
                canvas.at[min(H - 1, max(0, y + b))][min(W - 1, max(0, x + a))] == 3
                for a in (-1, 0, 1) for b in (-1, 0, 1)):
            canvas.dot(x, y, 1 if chance(seed + i * 3 + 2) < 0.4 else 2)


def ridge(x, base, *waves):
    """The height of a line of hills that meets itself after 160 pixels."""
    return base + sum(size * sin(2 * pi * (x * n / W) + at) for n, size, at in waves)


def poplar(canvas, x, foot, tall):
    """A black tree like a flame, its foot at line FOOT."""
    for dy in range(tall):
        up = dy / tall
        half = 3.4 * sin(pi * min(1, up * 1.08) ** 0.8) if up < 0.9 else 0.8
        for dx in range(-3, 4):
            if abs(dx) <= half:
                canvas.dot(x + dx, foot - tall + dy, 3)


# --- the title and the last page --------------------------------------------
LAKE = (88, 112)                                # the lines that ripple


def lakeside(lettered):
    c = Canvas()
    if lettered:
        for i, ch in enumerate("EVENS"):
            letter(c, ch, 9 + 18 * i, 14)
        moon(c, 106, 25, 10, 9)
        letter(c, "N", 120, 14)
        letter(c, "G", 138, 14)
        mx = 106
    else:
        moon(c, 80, 26, 12, 12)
        mx = 80
    # the glow over the far shore, then two lines of hills
    for y in range(52, LAKE[0]):
        for x in range(W):
            if c.at[y][x] == 3:
                if y < 74:
                    c.dither(x, y, (y - 51) / 22, 3, 2)
                else:
                    c.dither(x, y, (y - 73) / 20, 2, 1)
    stars(c, 2, 62, 40 if lettered else 90, 54)
    for x in range(W):
        far = round(ridge(x, 77, (2, 3.5, 0.4), (5, 1.4, 2.0)))
        near = round(ridge(x, 82, (1, 3.2, 3.6), (4, 1.6, 0.7)))
        for y in range(far, LAKE[0]):
            c.dither(x, y, 0.45, 3, 2)
        for y in range(near, LAKE[0]):
            c.dot(x, y, 3)
    # three poplars and a hut with its lamp lit
    for x, tall in ((18, 23), (26, 29), (34, 20)):
        poplar(c, x, LAKE[0], tall)
    c.stamp(132, 76, ["....##....", "..######..", "##########", ".########.",
                      ".##LL####.", ".##LL####.", ".########.", ".########.",
                      ".########.", ".########."], {"#": 3, "L": 0})
    # the water, and the moon's road across it
    for y in range(*LAKE):
        deep = (y - LAKE[0]) / (LAKE[1] - LAKE[0])
        for x in range(W):
            c.dot(x, y, 3)
            run = (x + (y * 5) % 16) % 16
            if y % 4 == 1 and run < 9:
                c.dot(x, y, 2)
            if y % 8 == 3 and 11 <= run:
                c.dot(x, y, 2)
        half = 4 + deep * 9
        for x in range(int(mx - half), int(mx + half) + 1):
            edge = abs(x - mx) / half
            if y % 2 == 0 and edge < 0.55:
                c.dot(x, y, 0)
            elif y % 2 == 0 or edge < 0.4:
                c.dot(x, y, 1 if edge < 0.8 else 2)
    if lettered:                                # and the lamp in the hut
        for y in range(LAKE[0], LAKE[0] + 12, 2):
            c.dot(135 + y // 2 % 2, y, 1)
            c.dot(136 + y // 2 % 2, y, 1)
    # the near bank
    for x in range(W):
        top = LAKE[1] + 1 + (chance(x + 700) < 0.4) + (x % 5 == 2)
        for y in range(top, H):
            c.dot(x, y, 3)
        if chance(x + 900) < 0.22:
            for dy in range(2 + int(chance(x + 950) * 5)):
                c.dot(x + (dy > 3), top - dy, 3)
    return c


# --- the meadow -------------------------------------------------------------
STAFF = 112                                     # its first line
SKY = 24                                        # the meadow begins below this
HILLS = [(1, 2.6, 0.5), (3, 1.7, 2.2), (7, 0.7, 1.0)]

TUFTS = [["..........", "...#...#..", "..#..#.#..", "..#.#..#.#", "#.#.#.#.#.", ".##.#.##.."],
         ["......", ".#..#.", ".#.#..", "#.##.."], [".#..#", "..#.#", ".##.."]]
FLOWERS = [["..oo....", ".oLoo...", ".oooo...", "..##..o.", "..##.oLo", "......#."],
           [".o......", "oLo..o..", ".o..oLo.", ".#...o..", "..#.#...", "..##...."]]
STONE = ["..dddd..", ".dooood.", "dood##od", "d######d"]
SWARD = {"#": 2, "o": 2, "L": 1, "d": 2}   # nothing here is as bright as a glow

SWAYING = [                                     # one tile, leaning two ways
    ["........", "..#...#.", "..#..#..", "#..#.#..", "#..#.#.#", ".#.#.##.", ".###.#..", "........"],
    ["........", "...#...#", "...#..#.", ".#..#.#.", "#..#.#.#", ".#.#.##.", ".###.#..", "........"],
]

FROG = {            # the left half of each; the right is its mirror
    "IDLE": ["........", "........", "....##..", "...#oL#.", "...#oK##", "..#ooooo", ".#oooooo",
             ".#oKKKKK", ".#oooooo", "#o#ooooo", "#oo#oooo", "#oo#oooo", ".##o#ooo", "ddd####d",
             ".dddddpd", "...ddddd"],
    "PUFF": ["........", "....##..", "...#oL#.", "...#oK##", "..#ooooo", ".#oooooo", ".#oKKKKK",
             ".#oLLLLL", "#oLLLLLL", "#oLLLLLL", "#oLLLLLL", "#ooLLLLL", ".##oLLLL", "ddd####d",
             ".dddddpd", "...ddddd"],
    "CROAK": ["....##..", "...#oL#.", "...#oK##", "..#ooooo", ".#oooooo", ".#o#####", ".#oKKKKK",
              ".#oKKLLL", ".#oKKKKK", "#oo#####", "#oo#oooo", "#oo#oooo", ".##o#ooo", "ddd####d",
              ".dddddpd", "...ddddd"],
    "HUSH": ["........", "........", "....##..", "...#oo#.", "...#KK##", "..#ooooo", ".#oooooo",
             ".#oooKKK", ".#oooooo", "#o#ooooo", "#oo#oooo", "#oo#oooo", ".##o#ooo", "ddd####d",
             ".dddddpd", "...ddddd"],
}
FROG_KEY = {"#": 3, "o": 1, "L": 0, "K": 3, "d": 2, "p": 1, ".": 3}


def frog_tiles(pose):
    rows = [r + r[::-1] for r in FROG[pose]]
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), pose
    rows = [[FROG_KEY[ch] for ch in r] for r in rows]
    return [tuple(tuple(rows[y + j][x:x + 8]) for j in range(8))
            for y in (0, 8) for x in (0, 8)]


def pond(c, col, row):
    """Still water about a frog's leaf, five tiles by four, on the grid."""
    left, top = (col - 1) * 8, (row - 1) * 8
    for y in range(32):
        for x in range(32):
            d = hypot((x - 15.5) / 15.5, (y - 18.5) / 11.5)
            if d < 1:
                shore = d > 0.9
                ripple = y % 4 == 2 and (x + y * 3) % 12 < 6
                c.dot(left + x, top + y, 2 if shore or ripple else 3)
    c.stamp(left - 2, top + 8, ["..#.", ".o#.", ".o#o", "#o#o", "#.#o", "#.#."], SWARD)


CLEF = [            # original, 14 wide, on the staff's own lines
    "..............", ".......oo.....", "......o..o....", "......o..o....", "......o..o....",
    "......o.o.....", "......oo......", ".....oo.......", "....ooo.......", "...oo.o.......",
    "..oo..o.......", "..o...o.......", ".oo..ooooo....", ".oo.oo.o.oo...", ".oo.o..o..oo..",
    ".oo.o..o...o..", "..o.oo.o...o..", "..oo...o..oo..", "...oo..o.oo...", ".....ooooo....",
    ".......o......", ".......o......", "...oo..o......", "..oooo.o......", "..ooo..o......",
    "...ooooo......", "..............",
]
LINES = [4, 10, 16, 22, 28]                     # of the staff, below its top
BAR = 134                                       # where notes sound


def staff(c):
    for x in range(W):
        for y in range(STAFF, H):
            c.dot(x, y, 3)
        c.dot(x, STAFF, 2)
        if x < 138:
            for y in LINES:
                c.dot(x, STAFF + y, 2)
    c.stamp(1, STAFF + 2, CLEF, {"o": 1})
    for y in range(STAFF + LINES[0], STAFF + LINES[-1] + 1):
        c.dot(BAR, y, 1)
        c.dot(BAR + 2, y, 0)
        c.dot(BAR + 3, y, 0)


PIP = {
    "DIM": ["........", "...##...", "..#..#..", ".#....#.", ".#....#.", "..#..#..", "...##...",
            "........"],
    "LIT": ["...oo...", "..oLLo..", ".oLLLLo.", "oLLLLLLo", "oLLLLLLo", ".oLLLLo.", "..oLLo..",
            "...oo..."],
}
STAR = {
    "DIM": ["........", "........", "...#....", "..###...", "...#....", "........", "........",
            "........"],
    "LIT": ["...L....", "...L....", "..LLL...", "LLLLLLL.", "..LLL...", "...L....", "...L....",
            "........"],
}


def small(rows):
    return tuple(tuple({".": 3, "#": 2, "o": 1, "L": 0}[ch] for ch in r) for r in rows)


def meadow(number, song):
    c = Canvas()
    shift = number * 40 % W                     # each song looks another way
    for y in range(8, SKY):
        for x in range(W):
            if y < 20:
                c.dither(x, y, (y - 7) / 12, 3, 2)
            else:
                c.dither(x, y, (y - 19) / 8, 2, 1)
    stars(c, 1, 12, 300 + number, 24)
    for x in range(W):
        top = round(ridge((x + shift) % W, 18.5, *HILLS))
        for y in range(top, SKY + 4):
            c.dot(x, y, 3)
    for i in range(2 + number % 3):             # a few trees along the skyline
        at = (24 + number * 56 + i * 8 + i // 2 * 64) % W
        poplar(c, max(4, min(155, at)), SKY + 1, 11 + (number + i * 2) % 4)
    busy = [(f[0], f[1]) for f in song.flies if f[4] == songs.STILL]
    ponds = [(col * 8 + 8, row * 8 + 8) for col, row, *_ in song.frogs]

    def free(x, y, near):
        return all(hypot(x - a, y - b) > near for a, b in busy) and \
            all(abs(x - a) > 26 or abs(y - b) > 22 for a, b in ponds)

    placed = []
    for i in range(400):
        n = number * 1000 + i * 4
        x = int(chance(n) * 19) * 8
        y = 32 + int(chance(n + 1) * 9) * 8
        if len(placed) == 26:
            break
        if not free(x + 4, y + 4, 9) or any(abs(x - a) < 16 and abs(y - b) < 16
                                            for a, b in placed):
            continue
        placed.append((x, y))
        kind = chance(n + 2)
        if kind < 0.5:
            c.stamp(x, y, SWAYING[0], SWARD)
        elif kind < 0.62:
            c.stamp(x, y + 1, TUFTS[1], SWARD)
        elif kind < 0.74:
            c.stamp(x, y + 2, TUFTS[2], SWARD)
        elif kind < 0.86:
            c.stamp(x, y + 1, FLOWERS[0], SWARD)
        elif kind < 0.95:
            c.stamp(x, y + 1, FLOWERS[1], SWARD)
        else:
            c.stamp(x, y + 3, STONE, SWARD)
    for col, row, *_ in song.frogs:
        pond(c, col, row)
        c_rows = [r + r[::-1] for r in FROG["IDLE"]]
        c.stamp(col * 8, row * 8, c_rows, FROG_KEY)
    staff(c)
    return c


# --- sprites ----------------------------------------------------------------
# W white, L light, D dark, K black. Those with D use one palette, those with
# K the other.
FLIER = [
    ["......L..L......", ".......LL.......", ".LLL...LL...LLL.", "LWWWL.KLLK.LWWWL",
     "LWWWWLKLLKLWWWWL", ".LWWWWKLLKWWWWL.", "..LLWWKKKKWWLL..", "....LKWWWWKL....",
     ".....KWWWWK.....", "....KWWWWWWK....", "....KWWWWWWK....", ".....KWWWWK.....",
     "......KKKK......", "................", "................", "................"],
    ["................", "......L..L......", ".......LL.......", "......KLLK......",
     "......KLLK......", "...LLLKLLKLLL...", ".LLWWWKKKKWWWLL.", "LWWWWKWWWWKWWWWL",
     "LWWLLKWWWWKLLWWL", ".LL.KWWWWWWK.LL.", "....KWWWWWWK....", ".....KWWWWK.....",
     "......KKKK......", "................", "................", "................"],
]
BODY = [            # a firefly between its glows, 8 by 16
    ["........", "........", "........", "........", "L......L", "LL....LL", ".LL..LL.", "..LWWL..",
     "...WW...", "...WW...", "...DD...", "........", "........", "........", "........", "........"],
    ["........", "........", "........", "........", "........", "........", ".LL..LL.", "LLLWWLLL",
     "...WW...", "...WW...", "...DD...", "........", "........", "........", "........", "........"],
]
NOTE = {
    "FULL": ["..WWWW..", ".WWWWWW.", ".WWWWWW.", ".WWWWWW.", "..WWWW.."],
    "OPEN": ["..LLLL..", ".LKKKKL.", ".LKKKKL.", ".LKKKKL.", "..LLLL.."],
}
SPARK = [["........", "...WW...", "...WW...", "........"], ["...L....", "..LWL...", "...L....", "........"]]
CROAK_SIDE = ["..L.....", "...L....", "....L...", "....L...", "....L...", "....L...", "...L....", "..L....."]
CROAK_TOP = ["........", "..LLLL..", ".L....L.", "L......L"]


def halo(reach):
    """A glow 16 across: white at the heart, then thinning by a chequer."""
    rows = []
    for y in range(16):
        row = ""
        for x in range(8):                      # the right half is its mirror
            d = hypot(x - 7.5, y - 7.5) / reach
            chequer = (x + y) % 2 == 0
            if d < 0.40:
                row += "W"
            elif d < 0.62:
                row += "L"
            elif d < 0.80:
                row += "L" if chequer else "D"
            elif d < 1.0:
                row += "D" if chequer else "."
            else:
                row += "."
        rows.append(row)
    return rows


def full_moon():
    rows = []
    seas = [(-2.5, -2, 2.2), (2.6, -2.8, 1.4), (2.6, 1.8, 2.0), (-1.6, 3.4, 1.4)]
    for y in range(16):
        row = ""
        for x in range(16):
            a, b = x - 7.5, y - 7.5
            d = hypot(a, b)
            if d > 6.6:
                row += "."
            elif d > 5.9 or any(hypot(a - sx, b - sy) < r for sx, sy, r in seas):
                row += "L"
            else:
                row += "W"
        rows.append(row)
    return rows


# --- tiles as the Game Boy keeps them ---------------------------------------
def planes(tile):
    out = []
    for row in tile:
        out.append(sum((v & 1) << (7 - i) for i, v in enumerate(row)))
        out.append(sum((v >> 1) << (7 - i) for i, v in enumerate(row)))
    return bytes(out)


INK = {".": 0, "W": 1, "L": 2, "D": 3, "K": 3}


class Objects:
    """Pairs of tiles for sprites 8 by 16, by name."""

    def __init__(self):
        self.data, self.names = b"", {}

    def add(self, name, rows):
        rows = list(rows) + ["........"] * (16 - len(rows))
        assert len(rows) == 16 and all(len(r) == 8 for r in rows), name
        self.names[name] = len(self.data) // 16
        tile = [[INK[ch] for ch in r] for r in rows]
        self.data += planes(tile[:8]) + planes(tile[8:])


def objects():
    o = Objects()
    for i, rows in enumerate(FLIER):
        assert all(len(r) == 16 for r in rows)
        assert all(r == r[::-1] for r in rows), "a flier is its own mirror"
        o.add(f"O_FLIER{i}", [r[:8] for r in rows])
    for i, rows in enumerate(BODY):
        o.add(f"O_BODY{i}", rows)
    for name, reach in (("O_SMALL", 4.2), ("O_MIDDLE", 6.4), ("O_BIG", 8.4)):
        o.add(name, halo(reach))
    o.add("O_FULL", NOTE["FULL"])
    o.add("O_OPEN", NOTE["OPEN"])
    for i, rows in enumerate(SPARK):
        o.add(f"O_SPARK{i}", ["........"] * 6 + rows)
    o.add("O_SIDE", ["........"] * 4 + CROAK_SIDE)
    o.add("O_TOP", ["........"] * 6 + CROAK_TOP)
    disc = full_moon()
    o.add("O_MOON0", [r[:8] for r in disc])
    o.add("O_MOON1", [r[8:] for r in disc])
    return o


class Tiles:
    """The background tiles of one scene. FIXED slots come first, by name."""

    def __init__(self, room, fixed=()):
        self.room, self.order, self.index, self.names = room, [], {}, {}
        for name, tile in fixed:
            self.names[name] = self.slot(len(self.order))
            self.order.append(tile)
            self.index.setdefault(tile, len(self.order) - 1)

    @staticmethod
    def slot(n):
        """Tiles 80 to FF first, then 00 to 1F below the letters."""
        return 0x80 + n if n < 0x80 else n - 0x80

    def number(self, tile):
        if tile == BLANK:
            return 0x20
        if tile not in self.index:
            self.index[tile] = len(self.order)
            self.order.append(tile)
        return self.slot(self.index[tile])

    def map_of(self, canvas):
        return [[self.number(canvas.tile(x, y)) for x in range(20)] for y in range(18)]

    def data(self):
        assert len(self.order) <= self.room, (len(self.order), self.room)
        return b"".join(planes(t) for t in self.order)


BLANK = tuple((3,) * 8 for _ in range(8))
# Kept on every page, below the letters, in 1C-1F.
COMMON = [("T_STAR0", small(STAR["DIM"])), ("T_STAR1", small(STAR["LIT"])),
          ("T_PIP0", small(PIP["DIM"])), ("T_PIP1", small(PIP["LIT"]))]
COMMON_AT = 0x1C


def scenes():
    """Every picture's tiles and maps."""
    lake, night = Tiles(0x80 + COMMON_AT), Tiles(0x80 + COMMON_AT)
    title, finale = lakeside(True), lakeside(False)
    fixed = [("T_GRASS", small([r for r in SWAYING[0]]))]
    for pose in ("IDLE", "PUFF", "CROAK", "HUSH"):
        fixed += [(f"T_{pose}{i}", t) for i, t in enumerate(frog_tiles(pose))]
    field = Tiles(0x80 + COMMON_AT, fixed)
    fields = [meadow(i, s) for i, s in enumerate(songs.SONGS)]
    # The title's words lie on its near bank.
    words = {14: "    START  songs    ", 15: "    B  how to sing  ", 17: "   Made with Opus   "}
    last = {14: "  All in one voice", 15: "   00 stars of 24", 17: "   Made with Opus"}
    out = {
        "title": (lake, lake.map_of(title), title, words),
        "finale": (night, night.map_of(finale), finale, last),
    }
    for i, c in enumerate(fields):
        out[f"song{i}"] = (field, field.map_of(c), c, {})
    for tiles, rows, _, text in out.values():
        for y, line_ in text.items():
            for x, ch in enumerate(line_):
                if ch != " ":
                    rows[y][x] = ord(ch)
    return (lake, night, field), out


def letters():
    data = b""
    for code in range(0x20, 0x80):
        ch = chr(code)
        data += planes(font.tile(ch) if ch in font.glyphs() else BLANK)
    return data


# --- writing it down --------------------------------------------------------
def db(data, per=16):
    data = list(data)
    return "\n".join("    db " + ",".join(f"${b:02x}" for b in data[i:i + per])
                     for i in range(0, len(data), per))


def dw(data, per=8):
    data = list(data)
    return "\n".join("    dw " + ",".join(f"${b:04x}" for b in data[i:i + per])
                     for i in range(0, len(data), per))


def text(rows):
    allowed = set(font.glyphs())
    for r in rows:
        assert set(r) <= allowed, r
    return "\n".join(f'    db "{r}"' for r in rows)


RING_STEPS = 8          # frames that a flash takes to spread
REACH = 24              # how far a lamp is seen, in pixels
CROAK_REACH = 40        # and how far a croak is heard
MOON_FROM, MOON_TO = 10, 150


def widths(reach):
    """For each |dy|, the largest |dx| within REACH."""
    return [int((reach * reach - dy * dy) ** 0.5) for dy in range(reach + 1)]


def moon_height(x):
    return round(3 + 9 * ((x - 80) / 72) ** 2)


def fly_data(flies):
    tops = songs.staff_rows(len(flies))
    out = []
    for (x, y, phase, note, way, where), top in zip(flies, tops):
        assert 8 <= x <= 152 and 28 <= y <= 120, (x, y)
        out += [x, y, phase, songs.pitch(note), way, where, STAFF + top - 2]
    return out


def song_data(song):
    """As SONG_* in play.asm reads it."""
    gap = round(song.beat * 3 / 4)
    head = [song.tempo & 255, song.tempo >> 8, gap, song.moon,
            MOON_FROM + song.stars[0], MOON_FROM + song.stars[1],
            len(song.flies), len(song.frogs)]
    frogs = []
    for col, row, first, every in (list(song.frogs) + [(0, 0, 4, 4)] * 2)[:2]:
        assert first % 4 == 0 and every % 4 == 0 and every < 1024
        frogs += [col, row, first // 4, every // 4]
    return head + frogs + fly_data(song.flies)


def main():
    BUILD.mkdir(exist_ok=True)
    objs = objects()
    (lake, night, field), pictures = scenes()
    print(f"tiles: title {len(lake.order)}, last page {len(night.order)}, "
          f"meadow {len(field.order)}, "
          f"sprites {len(objs.data) // 16}")
    defs = ["; Made by tools/art.py."]
    for i, (name, _) in enumerate(COMMON):
        defs.append(f"{name} EQU ${COMMON_AT + i:02x}")
    for name, n in field.names.items():
        defs.append(f"{name} EQU ${n:02x}")
    for name, n in objs.names.items():
        defs.append(f"{name} EQU ${n:02x}")
    defs += [f"SONGS EQU {len(songs.SONGS)}", f"REACH EQU {REACH}",
             f"CROAK_REACH EQU {CROAK_REACH}", f"RING_STEPS EQU {RING_STEPS}",
             f"MOON_FROM EQU {MOON_FROM}", f"MOON_TO EQU {MOON_TO}",
             f"LAKE_TOP EQU {LAKE[0]}", f"LAKE_END EQU {LAKE[1]}",
             f"STAFF_TOP EQU {STAFF}", f"SKY_END EQU {SKY}",
             f"EIGHTH EQU {songs.EIGHTH}", f"REST EQU {songs.REST}"]
    (BUILD / "defs.inc").write_text("\n".join(defs) + "\n")

    a = ["; Made by tools/art.py.", 'SECTION "Pictures", ROMX, BANK[1]']

    def block(name, body, data_len=None):
        a.append(f"{name}:\n{body}\n{name}End:")

    block("Letters", db(letters()))
    block("Common", db(b"".join(planes(t) for _, t in COMMON)))
    block("Sprites", db(objs.data))
    for name, tiles in (("Lake", lake), ("Night", night), ("Field", field)):
        data = tiles.data()
        block(f"{name}High", db(data[:0x800]))
        block(f"{name}Low", db(data[0x800:]))
    block("GrassLeaning", db(b"".join(planes(small(rows)) for rows in SWAYING)))
    for name, (_, rows, _, _) in pictures.items():
        block(f"Map_{name}", db(sum(rows, []), 20))
    block("GuideText", text(sum(songs.GUIDE, [])))
    block("ProgrammeText", text(songs.PROGRAMME))
    block("HintText", text([line_.ljust(18) for s in songs.SONGS for line_ in s.hint]))
    for name in songs.NOTICES:
        block(f"Notice_{name}", text(songs.notice(name)))

    a.append('SECTION "Numbers", ROM0')
    square, wave = songs.registers()
    block("SquarePitch", dw(square))
    block("WavePitch", dw(wave))
    block("LampWidths", db(widths(REACH)))
    block("CroakWidths", db(widths(CROAK_REACH)))
    block("MoonHeights", db([moon_height(x) for x in range(W)]))
    ripple = [round(1.7 * sin(2 * pi * i / 16) + 0.8 * sin(2 * pi * i * 3 / 32))
              for i in range(32)]
    rings = []
    for step in range(RING_STEPS):
        r = 7 + (REACH - 7) * (step + 1) / RING_STEPS
        for k in range(8):
            t = 2 * pi * (k + 0.5 * (step % 2)) / 8
            rings += [round(r * cos(t)) & 255, round(r * sin(t)) & 255]
    block("Rings", db(rings))
    a.append("SongTable:\n" + "\n".join(f"    dw Song{i}, Map_song{i}"
                                        for i in range(len(songs.SONGS))))
    for i, s in enumerate(songs.SONGS):
        a.append(f"Song{i}:\n{db(song_data(s))}")
    a.append(f"TitleFlies:\n{db(fly_data(songs.TITLE_FLIES))}")
    a.append(f"FinaleFlies:\n{db(fly_data(songs.FINALE_FLIES))}")
    for name, part in zip(("Melody", "Broken", "Bass"), songs.tune()):
        a.append(f"Tune{name}:\n{db([v for pair in part for v in pair] + [255])}")
    # A soft bell for the wave channel: the note, a little of its octave.
    curve = [sin(2 * pi * (i + 0.5) / 32) + 0.28 * sin(4 * pi * (i + 0.5) / 32)
             for i in range(32)]
    high = max(abs(v) for v in curve)
    nibbles = [round(7.5 + 7.5 * v / high) for v in curve]
    block("BellWave", db([nibbles[i] << 4 | nibbles[i + 1] for i in range(0, 32, 2)]))
    a.append('SECTION "Ripple", ROM0, ALIGN[5]')
    block("Ripple", db([v & 255 for v in ripple]))
    a.append('SECTION "Paths", ROM0, ALIGN[8]')
    a.append("Paths:\n" + "\n".join(db([v & 255 for p in path for v in p])
                                    for path in songs.paths()))
    (BUILD / "assets.inc").write_text("\n".join(a) + "\n")
    return pictures


if __name__ == "__main__":
    main()
