"""Build the shared tile atlas, maps, navigation tables and level data."""
from pathlib import Path
from art import LETTERS, Picture, cell, screens
from levels import TYPES, boards

out = Path("build")
out.mkdir(exist_ok=True)
defs = []
data = []
tiles = [bytes(16)]*384
atlas = {}


def add(name, contents):
    (out / (name + ".bin")).write_bytes(bytes(contents))
    data.append(f'{name}:: INCBIN "build/{name}.bin"')


def define(name, value):
    defs.append(f"DEF {name} EQU {value}")


# Unsigned background addressing for play, signed for the coastal panorama.
# The type is shared in the intersection ($8800..$8bff).
for i, char in enumerate(LETTERS, 128):
    s = Picture(8, 8)
    s.letter(1, 0, char, 0)
    tiles[i] = s.tile(0, 0)
    atlas[tiles[i]] = i
    defs.append(f'CHARMAP "{char}", {i}')
define("SPACE", 128)
define("ZERO", 128 + list(LETTERS).index("0"))


def text(word):
    return [128 + list(LETTERS).index(c) for c in word]


free = iter([*range(128), *range(128+len(LETTERS), 192)])
sea = iter(range(192, 384))


def tile_id(s, x, y, title=False):
    pattern = s.tile(x, y)
    if pattern in atlas:
        return atlas[pattern]  # shared type
    key = (title, pattern)
    if key not in atlas:
        i = next(sea if title else free, None)
        if i is None:
            raise ValueError("No free tiles in this part of the atlas")
        atlas[key] = i
        tiles[i] = pattern
    i = atlas[key]
    return i % 256


for name in ("Corner", "Glimmer", "Spark", "Pointer"):
    s = Picture(8, 8, 0)
    if name == "Corner":
        s.box(0, 0, 6, 2, 1)
        s.box(0, 0, 2, 6, 1)
    elif name == "Pointer":
        for i in range(4):
            s.box(i+1, i, 1, 7-i*2, 1)
    else:
        s.box(1, 3, 5, 1, 1)
        if name == "Spark":
            s.box(3, 1, 1, 5, 1)
        else:
            s.box(3, 3, 3, 1, 2)
    sprite = tile_id(s, 0, 0)
    define(name.upper(), sprite)
    if name == "Spark":
        spark = sprite

# Gray digits for the turn counter, set one pixel below the tile edge.
for i, c in enumerate("0123456789"):
    s = Picture(8, 8)
    s.letter(1, 1, c, 1)
    t = tile_id(s, 0, 0)
    if not i:
        base = t
        define("GRAY", t)
    assert t == base + i

for name, s in screens():
    add(name, [tile_id(s, x, y, name in ("Harbor", "Ending"))
               for y in range(0, 144, 8) for x in range(0, 160, 8)])

masks = {".": [0, 5, 10, 15], "o": [0, 5, 10, 15], "#": [0], "@": [1], "+": [0, 15],
         "/": [0, 3, 12, 15], "\\": [0, 6, 9, 15]}
masks["<"], masks[">"] = masks["/"], masks["\\"]
cells = bytearray(len(TYPES)*64)
for kind, valid in masks.items():
    for mask in valid:
        s = cell(kind, mask)
        start = TYPES.index(kind)*64 + mask*4
        cells[start:start+4] = bytes(tile_id(s, x, y) for y in (0, 8) for x in (0, 8))
add("Cells", cells)
# Two bursts above the bay. At most eight sprites share a line.
burst = []
for x, y in [(78, 43), (140, 53)]:
    for phase in range(16):
        radius = phase + 1
        for k, (dx, dy) in enumerate([(12, 0), (9, 9), (0, 12), (-9, 9),
                                     (-12, 0), (-9, -9), (0, -12), (9, -9)]):
            px = x + dx*radius//12
            py = y + dy*radius//12 + phase*phase//28
            visible = phase < 15 - 3*(k % 2)
            burst.extend([py+13 if visible else 0, px+5, spark, 0])
add("Fireworks", burst)
add("Tiles", b"".join(tiles))
print(f"{len(atlas)} unique tiles out of 384")


def position(index):
    return (index//9+1)*16 + index%9+1


def neighbor(mirrors, index, step):
    """Move to the closest mirror on the next occupied row, wrapping at the edge."""
    x, y = index % 9, index // 9
    for delta in range(1, 7):
        row = (y+step*delta) % 6
        choices = [i for i in mirrors if i//9 == row]
        if choices:
            return mirrors.index(min(choices, key=lambda i: abs(i%9-x)))


levels = list(boards())
assert len(levels) == 20
# 12 letters, par, target count, 54 cells, then up to twelve 5-byte records.
# Each level is exactly 128 bytes.
table = []
for name, grid, mirrors, moves in levels:
    record = text(name.ljust(12)) + [len(moves), grid.count("o")]
    record.extend(TYPES.index(c) for c in grid)
    for j, index in enumerate(mirrors):
        record.extend([position(index), (j+1) % len(mirrors), (j-1) % len(mirrors),
                       neighbor(mirrors, index, -1), neighbor(mirrors, index, 1)])
    table.extend(record + [0]*(128-len(record)))
add("Levels", table)
add("Pars", [len(moves) for _, _, _, moves in levels])
(out / "defs.inc").write_text("\n".join(defs) + "\n")
(out / "assets.inc").write_text("\n".join(data) + "\n")
