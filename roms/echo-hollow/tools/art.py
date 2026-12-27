"""Draw every tile, letter, map and cave for Echo Hollow.

Reads nothing, writes build/defs.inc and build/assets.inc. Run with
--preview to also write build/preview-title.png and preview-cave.png.
Shades in the bitmap strings: '.' is 0 (white / transparent), '+' is 1,
'o' is 2, '#' is 3 (black).
"""
import sys
from pathlib import Path

SH = {".": 0, "+": 1, "o": 2, "#": 3}
BUILD = Path(__file__).resolve().parent.parent / "build"

# Original 5x7 face, carved rather than typeset. Distinct from the
# other nitdmg ROMs: heavier bowls, a flat-topped A, a tailed Q.
FONT = {
 "A": "01110/10001/10001/11111/10001/10001/10001",
 "B": "11110/10001/10001/11110/10001/10001/11110",
 "C": "01111/10000/10000/10000/10000/10000/01111",
 "D": "11110/10001/10001/10001/10001/10001/11110",
 "E": "11111/10000/10000/11110/10000/10000/11111",
 "F": "11111/10000/10000/11110/10000/10000/10000",
 "G": "01111/10000/10000/10011/10001/10001/01111",
 "H": "10001/10001/10001/11111/10001/10001/10001",
 "I": "11111/00100/00100/00100/00100/00100/11111",
 "J": "00111/00010/00010/00010/00010/10010/01100",
 "K": "10001/10010/10100/11000/10100/10010/10001",
 "L": "10000/10000/10000/10000/10000/10000/11111",
 "M": "10001/11011/10101/10001/10001/10001/10001",
 "N": "10001/11001/10101/10011/10001/10001/10001",
 "O": "01110/10001/10001/10001/10001/10001/01110",
 "P": "11110/10001/10001/11110/10000/10000/10000",
 "Q": "01110/10001/10001/10001/10101/10010/01101",
 "R": "11110/10001/10001/11110/10100/10010/10001",
 "S": "01111/10000/10000/01110/00001/00001/11110",
 "T": "11111/00100/00100/00100/00100/00100/00100",
 "U": "10001/10001/10001/10001/10001/10001/01110",
 "V": "10001/10001/10001/10001/01010/01010/00100",
 "W": "10001/10001/10001/10101/10101/11011/10001",
 "X": "10001/10001/01010/00100/01010/10001/10001",
 "Y": "10001/10001/01010/00100/00100/00100/00100",
 "Z": "11111/00001/00010/00100/01000/10000/11111",
 "0": "01110/10001/10011/10101/11001/10001/01110",
 "1": "00100/01100/00100/00100/00100/00100/01110",
 "2": "01110/10001/00001/00010/00100/01000/11111",
 "3": "11110/00001/00001/01110/00001/00001/11110",
 "4": "00010/00110/01010/10010/11111/00010/00010",
 "5": "11111/10000/11110/00001/00001/10001/01110",
 "6": "00110/01000/10000/11110/10001/10001/01110",
 "7": "11111/00001/00010/00100/01000/01000/01000",
 "8": "01110/10001/10001/01110/10001/10001/01110",
 "9": "01110/10001/10001/01111/00001/00010/01100",
 ".": "00000/00000/00000/00000/00000/01100/01100",
 ",": "00000/00000/00000/00000/01100/00100/01000",
 "!": "00100/00100/00100/00100/00100/00000/00100",
 "?": "01110/10001/00001/00110/00100/00000/00100",
 ":": "00000/01100/01100/00000/01100/01100/00000",
 "'": "00100/00100/01000/00000/00000/00000/00000",
 "-": "00000/00000/00000/01110/00000/00000/00000",
 "/": "00001/00010/00010/00100/01000/01000/10000",
 "+": "00000/00100/00100/01110/00100/00100/00000",
 "*": "00000/10101/01110/11111/01110/10101/00000",
}


def pixels(rows):
    rows = [r for r in rows.split("/") if r]
    assert len(rows) == 8 and all(len(r) == 8 for r in rows), rows
    return [[SH[c] for c in r] for r in rows]


def tile_bytes(px):
    out = []
    for row in px:
        lo = hi = 0
        for i, v in enumerate(row):
            lo |= (v & 1) << (7 - i)
            hi |= (v >> 1 & 1) << (7 - i)
        out += [lo, hi]
    return bytes(out)


def fill(v, dots=()):
    px = [[v] * 8 for _ in range(8)]
    for x, y, d in dots:
        px[y][x] = d
    return px


def glyph(ch, ink=0, paper=3):
    px = fill(paper)
    bits = FONT.get(ch)
    if bits:
        for y, row in enumerate(bits.split("/")):
            for x, b in enumerate(row):
                if b == "1":
                    px[y + 1][x + 1] = ink
    return px


def remap(px, table):
    return [[table[v] for v in row] for row in px]


# -- cave tiles, three lights: dark, dim, lit ---------------------------

def fog():
    return fill(3, [(2, 3, 2), (6, 6, 2), (4, 1, 2)])


def floor_tile(light, speck):
    if light == 0:
        return fog()
    paper = 2 if light == 1 else 1
    px = fill(paper)
    if speck:
        px[5][2] = paper + 1 if paper < 3 else 3
        px[2][6] = 3 if light == 1 else 2
    else:
        px[6][5] = 2 if light == 2 else 3
    return px


def wall_tile(light, kind):
    if light == 0:
        return fog()
    ink = 3
    face = 1 if light == 2 else 2
    px = fill(face)
    if kind == 0:
        for x in range(8):
            px[0][x] = ink
            px[7][x] = ink
        for y in range(8):
            px[y][0] = ink
        px[3][4] = ink
        px[4][5] = ink
    elif kind == 1:
        for y in range(8):
            px[y][0] = ink
            px[y][7] = ink
        px[2][3] = ink
        px[5][4] = ink
        px[0][2] = ink
        px[7][5] = ink
    else:
        for x in range(8):
            px[3][x] = ink
            px[7][x] = ink
        px[1][2] = ink
        px[5][6] = ink
        px[0][4] = ink
    return px


def exit_tile(light, open_):
    if light == 0:
        return fog()
    px = fill(2 if light == 1 else 1)
    frame = 3
    for i in range(8):
        px[0][i] = px[7][i] = px[i][0] = px[i][7] = frame
    if open_:
        for y in range(2, 6):
            for x in range(2, 6):
                px[y][x] = 0
        px[3][3] = px[4][4] = 1
    else:
        for y in range(2, 6):
            px[y][3] = px[y][4] = 3
        px[3][2] = px[3][5] = 3
    return px


def crystal_tile(light):
    if light == 0:
        return fog()
    px = floor_tile(light, 0)
    ink = 0 if light == 2 else 1
    mid = 3 if light == 2 else 2
    pts = [(3, 1), (4, 1), (2, 2), (5, 2), (2, 3), (5, 3),
           (3, 4), (4, 4), (3, 5), (4, 5), (3, 6), (4, 6)]
    for x, y in pts:
        px[y][x] = ink
    px[3][3] = px[3][4] = mid
    return px


HEART = pixels("......../.##..##./########/########/.######./..####../...##.../........")
HEART_E = pixels("......../.oo..oo./o......o/o......o/.o....o./..o..o../...oo.../........")
OIL_F = pixels("########/#......#/#......#/#......#/#......#/#......#/#......#/########")
OIL_E = pixels("########/#oooooo#/#oooooo#/#oooooo#/#oooooo#/#oooooo#/#oooooo#/########")
HUD = fill(3)

# sprites: 0 is transparent
PLAYER_D = [
 pixels("......../..oooo../.o++++o./.o+##+o./.o++++o./..oooo../...++.../........"),
 pixels("......../..oooo../.o++++o./.o+##+o./.o++++o./..oooo../..+..+../........"),
]
PLAYER_U = [
 pixels("......../..oooo../.o++++o./.o++++o./.o+##+o./..oooo../...++.../........"),
 pixels("......../..oooo../.o++++o./.o++++o./.o+##+o./..oooo../..+..+../........"),
]
PLAYER_L = [
 pixels("......../..oooo../.o++++o./o++##+o./.o++++o./..oooo../...++.../........"),
 pixels("......../..oooo../.o++++o./o++##+o./.o++++o./..oooo../..+..+../........"),
]
PLAYER_R = [
 pixels("......../..oooo../.o++++o./.o+##++o/.o++++o./..oooo../...++.../........"),
 pixels("......../..oooo../.o++++o./.o+##++o/.o++++o./..oooo../..+..+../........"),
]
BAT = [
 pixels("......../#......#/##.##.##/.######./..####../...##.../......../........"),
 pixels("#......#/##....##/.######./..####../...##.../......../......../........"),
]
SPARK = pixels("...++.../..+..+../.+.##.+./+.#..#+./+.#..#+./.+.##.+./..+..+../...++...")
RING = pixels("......../..oooo../.o....o./o......o/o......o/.o....o./..oooo../........")
MOTE = pixels("......../......../......../......../......../......../......../........")

# tile ids
T_FOG = 0
T_HUD = 1
T_HEART = 2
T_HEART_E = 3
T_OIL_F = 4
T_OIL_E = 5
T_FLOOR = 8          # 8..9 lit speck variants, then dim 10..11, dark is fog
T_WALL = 16          # 16..18 lit kinds, 19..21 dim
T_EXIT_C = 24        # closed lit/dim
T_EXIT_O = 26        # open lit/dim
T_CRYS = 28          # lit/dim crystal on floor
T_PLAYER = 128       # 8 tiles: dir*2 + frame, 8x8
T_BAT = 136
T_SPARK = 138
T_RING = 139
TILES_LEN = 160 * 16
T_TITLE = 128

# Caves: 20x16. # wall, . floor, C crystal, B bat, P start, E exit.
CAVES = [
 [
  "####################",
  "#P.....#......C....#",
  "#......#...........#",
  "#..C...#....####...#",
  "#......#....#......#",
  "####.###....#..B...#",
  "#..........##......#",
  "#....C.............#",
  "#..........####....#",
  "#..####............#",
  "#.....#......C.....#",
  "#.....#............#",
  "#..B..#....####....#",
  "#..........#.......#",
  "#.....E....#.......#",
  "####################",
 ],
 [
  "####################",
  "#P.......##........#",
  "#..####..##..C.....#",
  "#..#........####...#",
  "#..#..B............#",
  "#..#####....####...#",
  "#...........#......#",
  "#..C........#..C...#",
  "#...........#......#",
  "######..#####......#",
  "#..................#",
  "#..####....B..####.#",
  "#..#..........#....#",
  "#..#..C.......#....#",
  "#......E......#....#",
  "####################",
 ],
 [
  "####################",
  "#P..#..........C...#",
  "#...#..######......#",
  "#...#..#....#..B...#",
  "#...#..#....####...#",
  "#......#...........#",
  "####.###..C........#",
  "#........#####.....#",
  "#..C.....#.........#",
  "#........#....B....#",
  "#..#######.........#",
  "#..........####....#",
  "#..C.......#.......#",
  "#..........#...C...#",
  "#.....E....#.......#",
  "####################",
 ],
 [
  "####################",
  "#P.....#.....#.....#",
  "#..C...#..B..#..C..#",
  "#......#.....#.....#",
  "####.###.....#..####",
  "#..........###.....#",
  "#..####............#",
  "#.....#....C.......#",
  "#.....#............#",
  "#..####..######....#",
  "#........#....B....#",
  "#..C.....#.........#",
  "#........#....####.#",
  "#..B.....#..C.#....#",
  "#.....E..#....#....#",
  "####################",
 ],
 [
  "####################",
  "#P.#.......#....C..#",
  "#..#..C....#.......#",
  "#..####....####....#",
  "#..........#...B...#",
  "#..#####...#.......#",
  "#..#.......####....#",
  "#..#..B............#",
  "#..#.......C.......#",
  "#..#####.#####.....#",
  "#......#...........#",
  "#..C...#....####...#",
  "#......#....#..B...#",
  "#..#####....#..C...#",
  "#......E....#......#",
  "####################",
 ],
]


def parse_cave(rows):
    assert len(rows) == 16 and all(len(r) == 20 for r in rows)
    walls, crystals, bats = [], [], []
    start = exit_ = None
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            walls.append(1 if ch == "#" else 0)
            if ch == "C":
                crystals.append((x, y))
            elif ch == "B":
                bats.append((x, y))
            elif ch == "P":
                start = (x, y)
            elif ch == "E":
                exit_ = (x, y)
    assert start and exit_ and crystals
    return walls, start, exit_, crystals, bats


def cave_floor_map(rows, light=2, exit_open=False, taken=()):
    """A fully lit cave map for previews and the first paint after a ping-all."""
    grid = []
    taken = set(taken)
    for y, row in enumerate(rows):
        line = []
        for x, ch in enumerate(row):
            if ch == "#":
                line.append(T_WALL + ((x + y) % 3))
            elif ch == "E":
                line.append(T_EXIT_O if exit_open else T_EXIT_C)
            elif ch == "C" and (x, y) not in taken:
                line.append(T_CRYS)
            else:
                line.append(T_FLOOR + ((x * 3 + y) & 1))
        grid.append(line)
    return grid


def build_tiles():
    tiles = [fill(0) for _ in range(160)]
    tiles[T_FOG] = fog()
    tiles[T_HUD] = HUD
    tiles[T_HEART] = HEART
    tiles[T_HEART_E] = HEART_E
    tiles[T_OIL_F] = OIL_F
    tiles[T_OIL_E] = OIL_E
    for light, base in ((2, T_FLOOR), (1, T_FLOOR + 2)):
        tiles[base] = floor_tile(light, 0)
        tiles[base + 1] = floor_tile(light, 1)
    for light, base in ((2, T_WALL), (1, T_WALL + 3)):
        for k in range(3):
            tiles[base + k] = wall_tile(light, k)
    tiles[T_EXIT_C] = exit_tile(2, False)
    tiles[T_EXIT_C + 1] = exit_tile(1, False)
    tiles[T_EXIT_O] = exit_tile(2, True)
    tiles[T_EXIT_O + 1] = exit_tile(1, True)
    tiles[T_CRYS] = crystal_tile(2)
    tiles[T_CRYS + 1] = crystal_tile(1)
    for code in range(32, 127):
        tiles[code] = glyph(chr(code).upper())
    tiles[T_PLAYER + 0] = PLAYER_D[0]
    tiles[T_PLAYER + 1] = PLAYER_D[1]
    tiles[T_PLAYER + 2] = PLAYER_U[0]
    tiles[T_PLAYER + 3] = PLAYER_U[1]
    tiles[T_PLAYER + 4] = PLAYER_L[0]
    tiles[T_PLAYER + 5] = PLAYER_L[1]
    tiles[T_PLAYER + 6] = PLAYER_R[0]
    tiles[T_PLAYER + 7] = PLAYER_R[1]
    tiles[T_BAT] = BAT[0]
    tiles[T_BAT + 1] = BAT[1]
    tiles[T_SPARK] = SPARK
    tiles[T_RING] = RING
    return tiles


def put(canvas, x, y, v):
    if 0 <= x < 160 and 0 <= y < 144:
        canvas[y][x] = v


def title_art():
    cv = [[3] * 160 for _ in range(144)]
    # cave mouth: a pale arch in the dark
    for y in range(18, 78):
        for x in range(160):
            dx, dy = x - 80, y - 78
            if dx * dx + dy * dy * 2 < 52 * 52 and y > 28:
                cv[y][x] = 2
            if dx * dx + dy * dy * 2 < 40 * 40 and y > 36:
                cv[y][x] = 1
    for y in range(78, 112):
        for x in range(28, 132):
            cv[y][x] = 1 if (x + y) % 7 else 2
    # hanging crystals
    for cx, top, h in ((48, 40, 10), (80, 34, 14), (112, 42, 9)):
        for i in range(h):
            w = 1 + (i < h // 2)
            for dx in range(-w, w + 1):
                put(cv, cx + dx, top + i, 0 if abs(dx) < w else 1)
    # surveyor with a horn, standing in the mouth
    for y in range(90, 110):
        for x in range(76, 85):
            put(cv, x, y, 3)
    for y in range(80, 91):
        for x in range(75, 86):
            put(cv, x, y, 0)
    for y in range(82, 86):
        put(cv, 78, y, 3)
        put(cv, 82, y, 3)
    for x in range(86, 100):
        put(cv, x, 92, 0)
        put(cv, x, 93, 0)
        put(cv, x, 94, 1)
    for y in range(89, 98):
        put(cv, 100, y, 0)
        put(cv, 101, y, 1)
    put(cv, 102, 90, 0)
    put(cv, 102, 96, 0)
    # ground
    for y in range(112, 144):
        for x in range(160):
            cv[y][x] = 3
    for x in range(160):
        cv[112][x] = 2
    # title
    text = "ECHO HOLLOW"
    for dy, dx, ink in ((1, 1, 2), (0, 0, 0)):
        for i, ch in enumerate(text):
            if ch not in FONT:
                continue
            for gy, row in enumerate(FONT[ch].split("/")):
                for gx, b in enumerate(row):
                    if b == "1":
                        put(cv, 16 + i * 12 + gx * 2 + dx,
                            8 + gy * 2 + dy, ink)
                        put(cv, 17 + i * 12 + gx * 2 + dx,
                            8 + gy * 2 + dy, ink)
                        put(cv, 16 + i * 12 + gx * 2 + dx,
                            9 + gy * 2 + dy, ink)
                        put(cv, 17 + i * 12 + gx * 2 + dx,
                            9 + gy * 2 + dy, ink)
    known = {tile_bytes(fill(3)): T_FOG, tile_bytes(HUD): T_HUD}
    tiles, grid = [], []
    for r in range(18):
        row = []
        for c in range(20):
            px = [cv[r * 8 + y][c * 8:c * 8 + 8] for y in range(8)]
            key = tile_bytes(px)
            if key not in known:
                assert len(tiles) < 120, "title backdrop needs too many tiles"
                known[key] = T_TITLE + len(tiles)
                tiles.append(px)
            row.append(known[key])
        grid.append(row)
    return tiles, grid


def db_lines(data, per=16):
    return "\n".join(
        "    db " + ",".join(str(b) for b in data[i:i + per])
        for i in range(0, len(data), per))


def main():
    tiles = build_tiles()
    tt, tgrid = title_art()
    parsed = [parse_cave(c) for c in CAVES]
    defs = [
        "; made by tools/art.py - do not edit",
        f"T_FOG EQU {T_FOG}", f"T_HUD EQU {T_HUD}",
        f"T_HEART EQU {T_HEART}", f"T_HEART_E EQU {T_HEART_E}",
        f"T_OIL_F EQU {T_OIL_F}", f"T_OIL_E EQU {T_OIL_E}",
        f"T_FLOOR EQU {T_FLOOR}", f"T_WALL EQU {T_WALL}",
        f"T_EXIT_C EQU {T_EXIT_C}", f"T_EXIT_O EQU {T_EXIT_O}",
        f"T_CRYS EQU {T_CRYS}",
        f"T_PLAYER EQU {T_PLAYER}", f"T_BAT EQU {T_BAT}",
        f"T_SPARK EQU {T_SPARK}", f"T_RING EQU {T_RING}",
        f"TILES_LEN EQU {TILES_LEN}",
        f"TITLE_LEN EQU {len(tt) * 16}",
        f"CAVE_COUNT EQU {len(CAVES)}",
        "CAVE_W EQU 20", "CAVE_H EQU 16", "CAVE_TILES EQU 320",
    ]
    assets = ["; made by tools/art.py - do not edit",
              'SECTION "Assets", ROM0', "Tiles:"]
    assets.append(db_lines(b"".join(tile_bytes(t) for t in tiles)))
    assets.append("TitleTiles:")
    assets.append(db_lines(b"".join(tile_bytes(t) for t in tt)))
    assets.append("TitleMap:")
    assets.append(db_lines([b for row in tgrid for b in row], 20))
    assets.append("CaveWalls:")
    for walls, start, exit_, crystals, bats in parsed:
        assets.append(db_lines(walls, 20))
    assets.append("CaveMeta:")
    for walls, start, exit_, crystals, bats in parsed:
        rec = [start[0], start[1], exit_[0], exit_[1],
               len(crystals), len(bats)]
        rec += [v for p in crystals for v in p]
        rec += [0, 0] * (6 - len(crystals))
        rec += [v for p in bats for v in p]
        rec += [0, 0] * (3 - len(bats))
        assert len(rec) == 6 + 12 + 6
        assets.append(db_lines(rec, 24))
    BUILD.mkdir(exist_ok=True)
    (BUILD / "defs.inc").write_text("\n".join(defs) + "\n")
    (BUILD / "assets.inc").write_text("\n".join(assets) + "\n")
    print(f"{len(tiles)} base tiles, {len(tt)} title tiles, {len(CAVES)} caves")
    if "--preview" in sys.argv:
        from PIL import Image
        grey = [(224, 248, 208), (136, 192, 112), (52, 104, 86), (8, 24, 32)]

        def render_grid(grid, bank, name, y0=0):
            h = len(grid)
            img = Image.new("RGB", (160, h * 8))
            for r, row in enumerate(grid):
                for c, t in enumerate(row):
                    tile = bank[t] if t < len(bank) else fill(3)
                    for y in range(8):
                        for x in range(8):
                            img.putpixel((c * 8 + x, r * 8 + y), grey[tile[y][x]])
            img.resize((480, h * 24), Image.NEAREST).save(BUILD / name)

        bank = list(tiles) + [fill(0)] * 96
        render_grid(cave_floor_map(CAVES[0]), bank, "preview-cave.png")
        for i, t in enumerate(tt):
            if T_TITLE + i < len(bank):
                bank[T_TITLE + i] = t
            else:
                bank.append(t)
        render_grid(tgrid, bank, "preview-title.png")
        print("previews written")


if __name__ == "__main__":
    main()
