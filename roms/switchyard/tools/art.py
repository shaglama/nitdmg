"""Draw every tile, letter and map for Sunfall Switchyard.

Reads nothing, writes build/defs.inc and build/assets.inc. Run with
--preview to also write build/preview-title.png and preview-play.png.
Shades in the bitmap strings: '.' is 0 (white on the background,
transparent in a sprite), '+' is 1, 'o' is 2, '#' is 3 (black).
"""
import sys
from pathlib import Path

SH = {".": 0, "+": 1, "o": 2, "#": 3}
BUILD = Path(__file__).resolve().parent.parent / "build"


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


# -- the original 5x7 font, one glyph a row of seven 5-bit strings ----
FONT = {
 "A": "01110/10001/10001/11111/10001/10001/10001",
 "B": "11110/10001/10001/11110/10001/10001/11110",
 "C": "01110/10001/10000/10000/10000/10001/01110",
 "D": "11100/10010/10001/10001/10001/10010/11100",
 "E": "11111/10000/10000/11110/10000/10000/11111",
 "F": "11111/10000/10000/11110/10000/10000/10000",
 "G": "01110/10001/10000/10111/10001/10001/01111",
 "H": "10001/10001/10001/11111/10001/10001/10001",
 "I": "01110/00100/00100/00100/00100/00100/01110",
 "J": "00111/00010/00010/00010/00010/10010/01100",
 "K": "10001/10010/10100/11000/10100/10010/10001",
 "L": "10000/10000/10000/10000/10000/10000/11111",
 "M": "10001/11011/10101/10101/10001/10001/10001",
 "N": "10001/11001/10101/10011/10001/10001/10001",
 "O": "01110/10001/10001/10001/10001/10001/01110",
 "P": "11110/10001/10001/11110/10000/10000/10000",
 "Q": "01110/10001/10001/10001/10101/10010/01101",
 "R": "11110/10001/10001/11110/10100/10010/10001",
 "S": "01111/10000/10000/01110/00001/00001/11110",
 "T": "11111/00100/00100/00100/00100/00100/00100",
 "U": "10001/10001/10001/10001/10001/10001/01110",
 "V": "10001/10001/10001/10001/10001/01010/00100",
 "W": "10001/10001/10001/10101/10101/11011/10001",
 "X": "10001/01010/00100/00100/00100/01010/10001",
 "Y": "10001/10001/01010/00100/00100/00100/00100",
 "Z": "11111/00001/00010/00100/01000/10000/11111",
 "0": "01110/10001/10011/10101/11001/10001/01110",
 "1": "00100/01100/00100/00100/00100/00100/01110",
 "2": "01110/10001/00001/00110/01000/10000/11111",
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
 "=": "00000/00000/11111/00000/11111/00000/00000",
 "(": "00010/00100/01000/01000/01000/00100/00010",
 ")": "01000/00100/00010/00010/00010/00100/01000",
 "<": "00010/00100/01000/10000/01000/00100/00010",
 ">": "01000/00100/00010/00001/00010/00100/01000",
 "%": "11001/11010/00010/00100/01000/01011/10011",
}


def glyph(ch, ink=0, paper=3):
    px = fill(paper)
    bits = FONT.get(ch)
    if bits:
        for y, row in enumerate(bits.split("/")):
            for x, b in enumerate(row):
                if b == "1":
                    px[y + 1][x + 1] = ink
    return px


# -- cargo icons live in MINI below, drawn once for signs and crates --


def remap(px, table):
    return [[table[v] for v in row] for row in px]


# hand-drawn 6x6 versions for the small panels on signs and crates
MINI = [
 "..##../..##../######/.####./##..##/#....#",   # star
 ".##.../####.#/######/#.####/####.#/.##...",   # fish
 "#.#.#./.####./##..##/##..##/.####./#.#.#.",   # gear
 "...#../.####./#.####/######/######/.####.",   # apple
]


def scaled(icon):
    """The mini glyph as an outline, centred with a one-pixel
    margin, so it reads as a line on signs and crates rather than a
    solid block filling the whole panel."""
    rows = MINI[icon].split("/")
    assert len(rows) == 6 and all(len(r) == 6 for r in rows)
    solid = [[c == "#" for c in r] for r in rows]
    out = fill(0)
    for y in range(6):
        for x in range(6):
            edge = solid[y][x] and any(
                not (0 <= x + dx < 6 and 0 <= y + dy < 6 and solid[y + dy][x + dx])
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if edge:
                out[y + 1][x + 1] = 1
    return out


def sign(icon, lit):
    # black glyph on a white panel, like the cart crates; lit inverts both
    base = fill(3 if lit else 0)
    src = scaled(icon)
    ink = 0 if lit else 3
    for y in range(8):
        for x in range(8):
            if src[y][x]:
                base[y][x] = ink
    frame = 1 if lit else 2
    for i in range(8):
        base[0][i] = base[7][i] = base[i][0] = base[i][7] = frame
    return base


def crate(icon):
    # sprite top half: a crate (shade 2 frame, 1 panels) with the
    # cargo glyph cut in black, transparent outside the crate
    px = fill(0)
    for y in range(1, 8):
        for x in range(8):
            px[y][x] = 1
    for x in range(8):
        px[1][x] = 2
        px[7][x] = 2
    for y in range(1, 8):
        px[y][0] = px[y][7] = 2
    src = scaled(icon)
    for y in range(8):
        for x in range(8):
            if src[y][x]:
                px[y][x] = 3
    return px


# cart bottom half: bed and two wheel frames (spokes in, spokes out)
CART_BOT = [
 "oooooooo/oooooooo/oo....oo/oo....oo/###..###/#.#..#.#/#.#..#.#/###..###",
 "oooooooo/oooooooo/oo....oo/oo....oo/###..###/##....##/##....##/###..###",
]
PUFF = "......../..++..../.++++.../++++++++/++++++++/++++++++/.++++++./..++++.."
SPARK = "...+..../...+..../...+..../+++++++./...+..../...+..../...+..../........"
ARROW_U = "...##.../..####../.######./...##.../...##.../...##.../...##.../........"
ARROW_D = "...##.../...##.../...##.../...##.../.######./..####../...##.../........"
CACTUS = "...oo.../o..oo..o/o..oo..o/o..oo..o/.oooooo./...oo.../...oo.../...oo..."
BRICK = "++o++o++/++o++o++/++o++o++/oooooooo/++o++o++/++o++o++/++o++o++/oooooooo"
ROOF = "oooooooo/oo#oo#oo/oooooooo/o#oo#ooo/oooooooo/oo#oo#oo/oooooooo/########"
ROCK = "oo#oo#oo/o#oooo#o/oooooo#o/#oo#oooo/oooo#oo#/oo#ooooo/o#oo#o#o/ooooooo#"
TUNNEL = "oo++++oo/o+####+o/o+####+o/o+####+o/o+####+o/o+####+o/o+####+o/oo++++oo"
DOOR = "oo####oo/o######o/o######o/o######o/o######o/o######o/o######o/oo####oo"


def key_box(direction):
    """A black-rimmed white key cap with a black arrow."""
    px = fill(0)
    for i in range(8):
        px[0][i] = px[7][i] = px[i][0] = px[i][7] = 3
    if direction == "U":
        pts = [(3, 1), (4, 1), (2, 2), (5, 2), (3, 3), (4, 3), (3, 4), (4, 4), (3, 5), (4, 5)]
    elif direction == "D":
        pts = [(3, 2), (4, 2), (3, 3), (4, 3), (3, 4), (4, 4), (2, 5), (5, 5), (3, 6), (4, 6)]
    else:
        pts = [(1, 3), (1, 4), (2, 2), (2, 5), (3, 3), (3, 4), (4, 3), (4, 4), (5, 3), (5, 4)]
    for x, y in pts:
        px[y][x] = 3
    return px


def track_tile(mask):
    px = fill(0)
    n, e, s, w = mask & 1, mask & 2, mask & 4, mask & 8
    if e or w:
        for x in (1, 6):
            for y in range(1, 7):
                px[y][x] = 2
    if n or s:
        for y in (1, 6):
            for x in range(1, 7):
                px[y][x] = 2
    def hrun(x0, x1):
        for x in range(x0, x1 + 1):
            px[2][x] = px[5][x] = 3
    def vrun(y0, y1):
        for y in range(y0, y1 + 1):
            px[y][2] = px[y][5] = 3
    if w: hrun(0, 4)
    if e: hrun(3, 7)
    if n: vrun(0, 4)
    if s: vrun(3, 7)
    return px


# -- tile allocation ----------------------------------------------------
(T_BLACK, T_WHITE, T_SAND, T_SAND2, T_ROCK, T_TUNNEL, T_BRICK, T_ROOF,
 T_DOOR, T_CACTUS, T_PEBBLE, T_LAMP_ON, T_LAMP_OFF, T_METER_F,
 T_METER_E) = range(15)
T_SIGN = 16        # 16..19 signs, 20..23 lit signs
T_ARR_U, T_ARR_D, T_ARR_UF, T_ARR_DF = 24, 25, 26, 27
T_KEY_L, T_KEY_U, T_KEY_D = 28, 29, 30
T_TRACK = 128      # 128+mask
T_CART = 232       # 16 tiles: cargo*4 + frame*2 pairs
T_PUFF, T_SPARK = 248, 250
T_TITLE = 128      # title backdrop tiles live at 128..231 on that scene
TILES_LEN = 252 * 16


def build_tiles():
    tiles = [fill(0) for _ in range(252)]
    tiles[T_BLACK] = fill(3)
    tiles[T_WHITE] = fill(0)
    tiles[T_SAND] = fill(0)
    tiles[T_SAND2] = fill(0, [(5, 6, 1)])
    tiles[T_ROCK] = pixels(ROCK)
    tiles[T_TUNNEL] = pixels(TUNNEL)
    tiles[T_BRICK] = pixels(BRICK)
    tiles[T_ROOF] = pixels(ROOF)
    tiles[T_DOOR] = pixels(DOOR)
    tiles[T_CACTUS] = pixels(CACTUS)
    tiles[T_PEBBLE] = fill(0, [(2, 5, 2), (3, 5, 2), (5, 3, 1), (6, 6, 2)])
    tiles[T_LAMP_ON] = pixels(
        "########/##....##/#......#/#......#/#......#/#......#/##....##/########")
    tiles[T_LAMP_OFF] = pixels(
        "########/##oooo##/#o####o#/#o####o#/#o####o#/#o####o#/##oooo##/########")
    tiles[T_METER_F] = fill(3, [(x, y, 0) for x in range(1, 7) for y in range(2, 6)])
    tiles[T_METER_E] = pixels(
        "########/#oooooo#/o######o/o######o/o######o/o######o/#oooooo#/########")
    for i in range(4):
        tiles[T_SIGN + i] = sign(i, False)
        tiles[T_SIGN + 4 + i] = sign(i, True)
    tiles[T_ARR_U] = pixels(ARROW_U)
    tiles[T_ARR_D] = pixels(ARROW_D)
    inv = [3, 2, 1, 0]
    tiles[T_ARR_UF] = remap(tiles[T_ARR_U], inv)
    tiles[T_ARR_DF] = remap(tiles[T_ARR_D], inv)
    tiles[T_KEY_L] = key_box("L")
    tiles[T_KEY_U] = key_box("U")
    tiles[T_KEY_D] = key_box("D")
    for code in range(32, 127):
        ch = chr(code)
        tiles[code] = glyph(ch.upper())
    for mask in range(16):
        tiles[T_TRACK + mask] = track_tile(mask)
    for cargo in range(4):
        for frame in range(2):
            top = T_CART + cargo * 4 + frame * 2
            tiles[top] = crate(cargo)
            tiles[top + 1] = pixels(CART_BOT[frame])
    tiles[T_PUFF] = pixels(PUFF)
    tiles[T_PUFF + 1] = fill(0)
    tiles[T_SPARK] = pixels(SPARK)
    tiles[T_SPARK + 1] = fill(0)
    return tiles


# -- the yard: nodes in tile cells, records in sprite pixels ------------
# (col, row, kind, next0, next1); kind 0 plain, 1/2/3 junctions A/B/C,
# 4 depot (next0 is the depot number). Sprite y is one row above the
# track row, so the cart's wheels sit on the rails.
NODES = [
 (2, 9, 0, 1, 1),
 (5, 9, 1, 2, 6),
 (5, 5, 0, 3, 3),
 (11, 5, 2, 4, 5),
 (11, 3, 0, 10, 10),
 (11, 7, 0, 11, 11),
 (5, 13, 0, 7, 7),
 (11, 13, 3, 8, 9),
 (11, 11, 0, 12, 12),
 (11, 15, 0, 13, 13),
 (17, 3, 4, 0, 0),
 (17, 7, 4, 1, 1),
 (17, 11, 4, 2, 2),
 (17, 15, 4, 3, 3),
]
SEGMENTS = [((0, 9), (2, 9)), ((2, 9), (5, 9)), ((5, 9), (5, 5)),
            ((5, 5), (11, 5)), ((11, 5), (11, 3)), ((11, 3), (17, 3)),
            ((11, 5), (11, 7)), ((11, 7), (17, 7)), ((5, 9), (5, 13)),
            ((5, 13), (11, 13)), ((11, 13), (11, 11)), ((11, 11), (17, 11)),
            ((11, 13), (11, 15)), ((11, 15), (17, 15))]
DEPOT_ROWS = [3, 7, 11, 15]
JA_ARROW, JB_ARROW, JC_ARROW = (6, 9), (12, 5), (12, 13)
JA_KEY, JB_KEY, JC_KEY = (6, 10), (12, 6), (12, 12)


def play_map():
    cells = {}
    for (x0, y0), (x1, y1) in SEGMENTS:
        x, y = x0, y0
        while True:
            cells.setdefault((x, y), 0)
            if (x, y) == (x1, y1):
                break
            x += (x1 > x) - (x1 < x)
            y += (y1 > y) - (y1 < y)
    for (x, y) in list(cells):
        mask = 0
        for bit, (dx, dy) in ((1, (0, -1)), (2, (1, 0)), (4, (0, 1)), (8, (-1, 0))):
            if (x + dx, y + dy) in cells:
                mask |= bit
        cells[(x, y)] = T_TRACK + mask
    grid = []
    for r in range(18):
        row = []
        for c in range(20):
            if r < 2 or r == 17:
                row.append(T_BLACK)
            elif (c, r) in cells:
                row.append(cells[(c, r)])
            else:
                row.append(T_SAND2 if (c * 7 + r * 13) % 11 == 0 else T_SAND)
        grid.append(row)
    for (c, r) in [(2, 3), (8, 15), (14, 9), (3, 16), (15, 2)]:
        grid[r][c] = T_PEBBLE
    grid[16][2] = T_CACTUS
    grid[2][14] = T_CACTUS
    # tunnel mouth over the entry track
    grid[8][0] = grid[10][0] = T_ROCK
    grid[9][0] = T_TUNNEL
    grid[8][1] = grid[10][1] = T_ROCK
    # depots: roof, door + sign + wall, wall
    for i, r in enumerate(DEPOT_ROWS):
        for c in (17, 18, 19):
            grid[r - 1][c] = T_ROOF
            grid[r + 1][c] = T_BRICK
        grid[r][17] = T_DOOR
        grid[r][18] = T_SIGN + i
        grid[r][19] = T_BRICK
    grid[JA_ARROW[1]][JA_ARROW[0]] = T_ARR_U
    grid[JB_ARROW[1]][JB_ARROW[0]] = T_ARR_U
    grid[JC_ARROW[1]][JC_ARROW[0]] = T_ARR_U
    grid[JA_KEY[1]][JA_KEY[0]] = T_KEY_L
    grid[JB_KEY[1]][JB_KEY[0]] = T_KEY_U
    grid[JC_KEY[1]][JC_KEY[0]] = T_KEY_D
    return grid


def put(canvas, x, y, v):
    if 0 <= x < 160 and 0 <= y < 144:
        canvas[y][x] = v


def title_art():
    """Composite the title backdrop as pixels, then slice it into
    deduped tiles at 128.. and return (tiles, grid of tile ids)."""
    cv = [[3] * 160 for _ in range(144)]
    # sun disc, top right, clear of the title line below it
    for y in range(144):
        for x in range(160):
            d = (x - 138) ** 2 + (y - 17) ** 2
            if d <= 15 ** 2:
                cv[y][x] = 0
            elif d <= 18 ** 2:
                cv[y][x] = 1
    # pyramid, left: pale face, darker face, both clear of the black sky
    for y in range(84, 112):
        half = (y - 84) + 2
        for x in range(34 - half, 34):
            put(cv, x, y, 1)
        for x in range(34, 34 + half):
            put(cv, x, y, 2)
    # mesa, right
    for y in range(94, 112):
        for x in range(104, 158):
            cv[y][x] = 1
    cv[93][104:158] = [0] * 54
    # ground and the track the title cart rolls on
    for y in range(112, 144):
        for x in range(160):
            cv[y][x] = 2
    for x in range(160):
        cv[112][x] = 1
    for x, y in [(12, 136), (48, 140), (90, 135), (130, 139), (70, 142)]:
        put(cv, x, y, 3)
        put(cv, x + 1, y, 3)
    for x in range(160):
        cv[124][x] = cv[127][x] = 0
        if x % 8 in (1, 6):
            for y in range(122, 130):
                cv[y][x] = 1
        cv[124][x] = cv[127][x] = 0
    # big title, font scaled twice, with a shade-2 shadow
    text = "SWITCHYARD"
    for dy, dx, ink in ((2, 2, 2), (0, 0, 0)):
        for i, ch in enumerate(text):
            for gy, row in enumerate(FONT[ch].split("/")):
                for gx, b in enumerate(row):
                    if b == "1":
                        for sy in range(2):
                            for sx in range(2):
                                put(cv, 18 + i * 12 + gx * 2 + sx + dx,
                                    44 + gy * 2 + sy + dy, ink)
    # slice into tiles
    known = {tile_bytes(fill(3)): T_BLACK, tile_bytes(fill(0)): T_WHITE}
    tiles, grid = [], []
    for r in range(18):
        row = []
        for c in range(20):
            px = [cv[r * 8 + y][c * 8:c * 8 + 8] for y in range(8)]
            key = tile_bytes(px)
            if key not in known:
                assert len(tiles) < 104, "title backdrop needs too many tiles"
                known[key] = T_TITLE + len(tiles)
                tiles.append(px)
            row.append(known[key])
        grid.append(row)
    return tiles, grid


def db_lines(data, per=16):
    return "\n".join(
        "    db " + ",".join(str(b) for b in data[i:i + per])
        for i in range(0, len(data), per))


def addr(cell):
    c, r = cell
    return 0x9800 + r * 32 + c


def main():
    tiles = build_tiles()
    play = play_map()
    tt, tgrid = title_art()
    nodes = []
    for c, r, kind, n0, n1 in NODES:
        nodes += [c * 8, r * 8 - 8, kind, n0, n1]
    defs = [
        "; made by tools/art.py - do not edit",
        f"T_BLACK EQU {T_BLACK}", f"T_WHITE EQU {T_WHITE}",
        f"T_SAND EQU {T_SAND}", f"T_SIGN EQU {T_SIGN}",
        f"T_LAMP_ON EQU {T_LAMP_ON}", f"T_LAMP_OFF EQU {T_LAMP_OFF}",
        f"T_METER_F EQU {T_METER_F}", f"T_METER_E EQU {T_METER_E}",
        f"T_ARR_U EQU {T_ARR_U}", f"T_ARR_D EQU {T_ARR_D}",
        f"T_ARR_UF EQU {T_ARR_UF}", f"T_ARR_DF EQU {T_ARR_DF}",
        f"T_CART EQU {T_CART}", f"T_PUFF EQU {T_PUFF}",
        f"T_SPARK EQU {T_SPARK}", f"TILES_LEN EQU {TILES_LEN}",
        f"TITLE_LEN EQU {len(tt) * 16}", f"NODE_COUNT EQU {len(NODES)}",
        f"MAP_JA_ARROW EQU ${addr(JA_ARROW):04x}",
        f"MAP_JB_ARROW EQU ${addr(JB_ARROW):04x}",
        f"MAP_JC_ARROW EQU ${addr(JC_ARROW):04x}",
    ]
    for i, r in enumerate(DEPOT_ROWS):
        defs.append(f"MAP_SIGN{i} EQU ${addr((18, r)):04x}")
    assets = ["; made by tools/art.py - do not edit",
              'SECTION "Assets", ROM0', "Tiles:"]
    assets.append(db_lines(b"".join(tile_bytes(t) for t in tiles)))
    assets.append("TitleTiles:")
    assets.append(db_lines(b"".join(tile_bytes(t) for t in tt)))
    assets.append("PlayMap:")
    assets.append(db_lines([b for row in play for b in row], 20))
    assets.append("TitleMap:")
    assets.append(db_lines([b for row in tgrid for b in row], 20))
    assets.append("Nodes:")
    assets.append(db_lines(nodes, 5))
    BUILD.mkdir(exist_ok=True)
    (BUILD / "defs.inc").write_text("\n".join(defs) + "\n")
    (BUILD / "assets.inc").write_text("\n".join(assets) + "\n")
    print(f"{len(tiles)} base tiles, {len(tt)} title tiles, {len(NODES)} nodes")
    if "--preview" in sys.argv:
        from PIL import Image
        grey = [(224, 248, 208), (136, 192, 112), (52, 104, 86), (8, 24, 32)]
        def render(grid, bank, name):
            img = Image.new("RGB", (160, 144))
            for r, row in enumerate(grid):
                for c, t in enumerate(row):
                    for y in range(8):
                        for x in range(8):
                            img.putpixel((c * 8 + x, r * 8 + y), grey[bank[t][y][x]])
            img.resize((480, 432), Image.NEAREST).save(BUILD / name)
        bank = list(tiles)
        render(play, bank, "preview-play.png")
        for i, t in enumerate(tt):
            bank[T_TITLE + i] = t
        render(tgrid, bank, "preview-title.png")
        # cart sprites side by side
        img = Image.new("RGB", (64, 16), grey[0])
        for cargo in range(4):
            for half in range(2):
                t = tiles[T_CART + cargo * 4 + half]
                for y in range(8):
                    for x in range(8):
                        if t[y][x]:
                            img.putpixel((cargo * 16 + x, half * 8 + y), grey[t[y][x]])
        img.resize((256, 64), Image.NEAREST).save(BUILD / "preview-carts.png")
        print("previews written")


if __name__ == "__main__":
    main()



