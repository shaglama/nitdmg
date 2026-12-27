"""Audit the cartridge and play every hollow by script.

The header is checked on its own. Then a planner walks the cave
maps, writes a key script that gathers every crystal and leaves by
the open mouth, and confirms on nitdmg that the survey is finished.
A second, unattended run must lose the first hollow when the lamp
oil runs out.
"""
import subprocess
import sys
from collections import deque
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROMDIR = HERE.parent
sys.path.insert(0, str(HERE))
from art import CAVES, parse_cave  # noqa: E402

LCD = 160 * 144
SIZE = LCD + 2048
DIRS = {(1, 0): "right", (-1, 0): "left", (0, -1): "up", (0, 1): "down"}


def symbols():
    out = {}
    for line in (ROMDIR / "build/echo-hollow.sym").read_text().splitlines():
        parts = line.split()
        if len(parts) == 2 and ":" in parts[0]:
            out[parts[1]] = int(parts[0].split(":")[1], 16) - 0xC000
    return out


SYM = symbols()


def header():
    rom = (ROMDIR / "echo-hollow.gb").read_bytes()
    assert len(rom) == 32768 and not any(rom[0x104:0x134])
    assert rom[0x134:0x13F] == b"ECHO HOLLOW"
    assert rom[0x147:0x14A] == b"\x1b\0\2"
    assert not (sum(rom[0x134:0x14E]) + 25) % 256
    assert sum(rom[:0x14E] + rom[0x150:]) % 65536 == \
        int.from_bytes(rom[0x14E:0x150], "big")
    assert b"Made with Grok" in rom
    print("Header OK (32 KiB MBC5+RAM+battery, blank logo bytes).")


def walkable(walls, x, y):
    return 0 <= x < 20 and 0 <= y < 16 and not walls[y * 20 + x]


def bfs(walls, start, goal):
    q = deque([start])
    prev = {start: None}
    while q:
        x, y = q.popleft()
        if (x, y) == goal:
            path = []
            cur = goal
            while cur != start:
                path.append(cur)
                cur = prev[cur]
            path.reverse()
            return path
        for dx, dy in DIRS:
            nx, ny = x + dx, y + dy
            if walkable(walls, nx, ny) and (nx, ny) not in prev:
                prev[(nx, ny)] = (x, y)
                q.append((nx, ny))
    raise AssertionError(f"no path {start} -> {goal}")


def cave_route(rows):
    walls, start, exit_, crystals, _bats = parse_cave(rows)
    left = set(crystals)
    pos = start
    route = []
    while left:
        best = None
        for crystal in left:
            path = bfs(walls, pos, crystal)
            if best is None or len(path) < len(best[0]):
                best = (path, crystal)
        path, crystal = best
        route.extend(path)
        pos = crystal
        left.remove(crystal)
    route.extend(bfs(walls, pos, exit_))
    return start, route


def run_frames(script, end):
    proc = subprocess.Popen(
        ["../../build/frames", script, str(end)],
        cwd=ROMDIR, stdout=subprocess.PIPE)
    count, last = 0, None
    while True:
        block = proc.stdout.read(SIZE)
        if not block:
            break
        assert len(block) == SIZE
        last = block[LCD:]
        count += 1
    assert proc.wait() == 0
    assert count == end, (count, end)
    return last


def first_mode(script, end, mode):
    proc = subprocess.Popen(
        ["../../build/frames", script, str(end)],
        cwd=ROMDIR, stdout=subprocess.PIPE)
    found = None
    n = 0
    while True:
        block = proc.stdout.read(SIZE)
        if not block:
            break
        n += 1
        mem = block[LCD:]
        if found is None and mem[SYM["wMode"]] == mode:
            found = n
    assert proc.wait() == 0
    return found


def plan():
    boot = "70:start,78:"
    play_at = first_mode(boot, 140, 2)
    assert play_at, "title never started the survey"
    steps = [(70, "start"), (78, "")]
    frame = play_at + 8
    pos_holder = []
    for index, rows in enumerate(CAVES, 1):
        start, route = cave_route(rows)
        pos = start
        pos_holder.append((index, start, len(route)))
        # a short horn so the first room is readable
        steps.append((frame, "a"))
        steps.append((frame + 3, ""))
        frame += 28
        i = 0
        while i < len(route):
            nx, ny = route[i]
            dx, dy = nx - pos[0], ny - pos[1]
            key = DIRS[(dx, dy)]
            run = 1
            while i + run < len(route):
                ax, ay = route[i + run]
                bx, by = route[i + run - 1]
                if (ax - bx, ay - by) != (dx, dy):
                    break
                run += 1
            hold = run * 8
            steps.append((frame, key))
            steps.append((frame + hold, ""))
            frame += hold + 2
            pos = route[i + run - 1]
            i += run
        # leave the hollow, or finish the survey
        frame += 24
        steps.append((frame, "a"))
        steps.append((frame + 4, ""))
        frame += 28
    steps.append((frame + 10, ""))
    script = ",".join(f"{f}:{k}" for f, k in steps)
    return script, frame + 80, pos_holder


def main():
    header()
    for i, rows in enumerate(CAVES, 1):
        start, route = cave_route(rows)
        print(f"Cave {i}: {len(route)} steps from {start}.")
    script, end, _ = plan()
    (ROMDIR / "build/survey.txt").write_text(script)
    last = run_frames(script, end)
    mode = last[SYM["wMode"]]
    won = last[SYM["wWon"]]
    print(f"Survey run ended in mode {mode}, won={won}, "
          f"cave={last[SYM['wCave']]}, hearts={last[SYM['wHearts']]}.")
    assert mode == 5 and won == 1, "the planned survey did not finish"

    lost_end = 3600
    lost = run_frames("", lost_end)
    (ROMDIR / "build/lost.txt").write_text("60:start,68:")
    # unattended after starting: oil drains, then the dark keeps you
    lost_script = "70:start,78:"
    lost = run_frames(lost_script, lost_end)
    (ROMDIR / "build/lost.txt").write_text(lost_script)
    print(f"Unattended run ended in mode {lost[SYM['wMode']]}, "
          f"hearts={lost[SYM['wHearts']]}, oil={lost[SYM['wOil']]}.")
    assert lost[SYM["wMode"]] == 4, "an unattended hollow should be lost"
    print("Survey and lost-hollow scripts written.")


if __name__ == "__main__":
    main()
