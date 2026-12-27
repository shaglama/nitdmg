"""Solve Tideglass boards independently of the Game Boy's ray tracer."""
from itertools import combinations
from pathlib import Path

MIRRORS = "/\\<>"
TYPES = ".o#@+ /\\<>"
WIDTH, HEIGHT = 9, 6


def trace(grid):
    """Return every illuminated cell. Light passes straight through a buoy."""
    source = grid.index("@")
    pending = [(source % WIDTH, source // WIDTH, 0)]
    visited = set()
    light = set()
    while pending:
        x, y, d = pending.pop()
        while (x, y, d) not in visited:
            visited.add((x, y, d))
            x += (1, 0, -1, 0)[d]
            y += (0, 1, 0, -1)[d]
            if not (0 <= x < WIDTH and 0 <= y < HEIGHT):
                break
            i = x + WIDTH*y
            tile = grid[i]
            if tile in "#@":
                break
            light.add(i)
            if tile == "+":
                pending.extend((x, y, j) for j in range(4) if j != (d ^ 2))
                break
            if tile in MIRRORS:
                d ^= 3 if tile in "/<" else 1
    return light


def flip(grid, pos):
    linked = grid[pos] in "<>"
    for i, tile in enumerate(grid):
        if (linked and tile in "<>") or i == pos:
            grid[i] = MIRRORS[MIRRORS.index(tile) ^ 1]


def switches(grid):
    return [i for i, tile in enumerate(grid)
            if tile in "/\\" or (tile in "<>" and not set(grid[:i]) & set("<>"))]


def solve(grid):
    """At most one turn per independent switch is needed. Try shortest first."""
    keys = switches(grid)
    targets = {i for i, tile in enumerate(grid) if tile == "o"}
    for cost in range(len(keys) + 1):
        for moves in combinations(keys, cost):
            copy = list(grid)
            for pos in moves:
                flip(copy, pos)
            if targets <= trace(copy):
                return moves
    raise ValueError("unreachable buoy")


def boards():
    for block in Path("src/levels.txt").read_text().strip().split("\n\n"):
        name, *rows = block.splitlines()
        assert len(name) <= 12 and len(rows) == HEIGHT and all(len(r) == WIDTH for r in rows)
        g = "".join(rows)
        assert set(g) <= set(TYPES) - {" "}
        assert g.count("@") == 1 and g.count("+") <= 1 and 1 <= g.count("o") <= 9
        assert g.count("<") + g.count(">") in (0, 2)
        mirrors = [i for i, tile in enumerate(g) if tile in MIRRORS]
        assert 1 <= len(mirrors) <= 12
        moves = solve(g)
        assert moves, name
        yield name, g, mirrors, moves


if __name__ == "__main__":
    for i, (name, grid, mirrors, moves) in enumerate(boards(), 1):
        print(f"{i:2}  {name:12}  {len(mirrors):2} mirrors   par {len(moves)}")
