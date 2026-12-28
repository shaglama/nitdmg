"""Check the Moonpool cartridge and exercise its basic game loop in nitdmg."""
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROMDIR = HERE.parent
LCD = 160 * 144
FRAME_SIZE = LCD + 2048


def symbols():
    found = {}
    for line in (ROMDIR / "build/moonpool.sym").read_text().splitlines():
        parts = line.split()
        if len(parts) == 2 and ":" in parts[0]:
            found[parts[1]] = int(parts[0].split(":")[1], 16) - 0xC000
    return found


SYM = symbols()


def header():
    rom = (ROMDIR / "moonpool.gb").read_bytes()
    assert len(rom) == 32768
    assert not any(rom[0x104:0x134])
    assert rom[0x134:0x13C] == b"MOONPOOL"
    assert rom[0x147:0x14A] == b"\0\0\0"
    assert not (sum(rom[0x134:0x14E]) + 25) % 256
    assert sum(rom[:0x14E] + rom[0x150:]) % 65536 == \
        int.from_bytes(rom[0x14E:0x150], "big")
    assert b"Made with Copilot" in rom
    print("Header and Copilot attribution OK.")


def run_frames(script, end):
    proc = subprocess.Popen(
        ["../../build/frames", script, str(end)], cwd=ROMDIR,
        stdout=subprocess.PIPE)
    last = None
    count = 0
    while True:
        block = proc.stdout.read(FRAME_SIZE)
        if not block:
            break
        assert len(block) == FRAME_SIZE
        last = block
        count += 1
    assert proc.wait() == 0
    assert count == end, (count, end)
    return last


def main():
    header()
    title = run_frames("", 90)
    assert title[LCD + SYM["wMode"]] == 0
    assert any(title[:LCD]), "title screen should not be blank"

    prefix = "70:start,78:,110:right,118:"
    play = run_frames(prefix, 175)
    state = play[LCD:]
    assert state[SYM["wMode"]] == 1, "Start should begin a game"
    assert state[SYM["wPlayerSpot"]] == 3, "Right should move one pool"
    assert state[SYM["wSeconds"]] < 60, "the game clock should count down"
    assert state[SYM["wBite"]] == 1, "the first fish should offer a bite"
    assert any(play[:LCD]), "game screen should not be blank"

    target = state[SYM["wFishSpot"]]
    player = state[SYM["wPlayerSpot"]]
    direction = "right" if target > player else "left"
    events = []
    frame = 176
    for step in range(abs(target - player)):
        key = direction + ("+a" if step == abs(target - player) - 1 else "")
        events.extend(((frame, key), (frame + 1, "")))
        frame += 2
    if target == player:
        events.extend(((frame, "a"), (frame + 1, "")))
    catch_script = prefix + "," + ",".join(
        f"{at}:{keys}" for at, keys in events)
    caught = run_frames(catch_script, frame + 2)[LCD:]
    assert caught[SYM["wScore"]] == 1, "reeling at the fish should catch it"
    assert caught[SYM["wBite"]] == 0, "a caught fish should end the bite"

    finished = run_frames(catch_script, 3700)[LCD:]
    assert finished[SYM["wMode"]] == 2, "the tide should end the game"
    assert finished[SYM["wScore"]] == 1
    assert finished[SYM["wBest"]] == 1
    assert finished[SYM["wSeconds"]] == 0
    print("Title, pool movement, catch, countdown, and results OK.")


if __name__ == "__main__":
    main()
