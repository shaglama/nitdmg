"""Audit the cartridge, prove pars and write a shortest-turn playthrough."""
from pathlib import Path
from levels import boards, flip, trace


def solution():
    """Each press lasts three frames. Leave time to load a new board."""
    script = []
    checks = {}
    frame = 18

    def press(key, duration=7):
        nonlocal frame
        script.extend((f"{frame}:{key}", f"{frame+3}:"))
        frame += duration

    press("b")
    press("start")
    press("start", 12)
    for number, (name, grid, mirrors, moves) in enumerate(boards()):
        checks[frame-1] = (number, 0, 0, grid)
        current = 0
        board = list(grid)
        for count, move in enumerate(moves, 1):
            target = mirrors.index(move)
            distance = (target - current) % len(mirrors)
            if distance > len(mirrors)//2:
                distance -= len(mirrors)
            for _ in range(abs(distance)):
                press("right" if distance > 0 else "left")
            current = target
            press("a")
            flip(board, move)
            checks[frame-1] = (number, count, current, "".join(board))
        press("a", 12)
    return ",".join(script), checks, frame+30


def practice():
    """Try a locked harbor, undo a move, restart and improve a three-turn score."""
    keys = ("select right b start a b a start down a b left a start start start a "
            "right a a left a select right left a a a up start select b start")
    script = []
    for i, key in enumerate(keys.split()):
        frame = 16 + 10*i
        script.extend((f"{frame}:{key}", f"{frame+4}:"))
    return ",".join(script)


def check():
    rom = Path("tideglass.gb").read_bytes()
    assert len(rom) == 32768 and not any(rom[0x104:0x134])
    assert rom[0x134:0x13d] == b"TIDEGLASS"
    assert rom[0x147:0x14a] == b"\x1b\0\2"
    assert not (sum(rom[0x134:0x14e]) + 25) % 256
    assert sum(rom[:0x14e] + rom[0x150:]) % 65536 == int.from_bytes(rom[0x14e:0x150], "big")
    levels = list(boards())
    assert len(levels) == 20
    for name, grid, mirrors, moves in levels:
        trial = list(grid)
        for move in moves:
            flip(trial, move)
        assert all(i in trace(trial) for i, part in enumerate(grid) if part == "o")
        first = list(grid)
        for i in mirrors:
            flip(first, i)
            flip(first, i)
            assert first == list(grid)
    script, checks, frames = solution()
    Path("build/voyage.txt").write_text(script + "\n")
    Path("build/practice.txt").write_text(practice() + "\n")
    print(f"Header OK. {len(levels)} harbors, {len(checks)-20} turns. Replay through frame {frames}.")


if __name__ == "__main__":
    check()
