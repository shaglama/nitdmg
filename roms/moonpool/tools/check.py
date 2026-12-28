"""Check the Moonpool cartridge and exercise its basic game loop in nitdmg."""
import subprocess
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROMDIR = HERE.parent
from art import FONT, ICON_ROWS, icon, pool_choices  # noqa: E402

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


def run_frames(script, end, watch_mode=None):
    proc = subprocess.Popen(
        ["../../build/frames", script, str(end)], cwd=ROMDIR,
        stdout=subprocess.PIPE)
    last = None
    count = 0
    mode_frame = None
    while True:
        block = proc.stdout.read(FRAME_SIZE)
        if not block:
            break
        assert len(block) == FRAME_SIZE
        last = block
        count += 1
        if (watch_mode is not None and mode_frame is None and
                block[LCD + SYM["wMode"]] == watch_mode):
            mode_frame = count
    assert proc.wait() == 0
    assert count == end, (count, end)
    return (last, mode_frame) if watch_mode is not None else last


def expected_text_row(parts):
    pixels = bytearray(160 * 8)
    for column, text in parts:
        for offset, char in enumerate(text):
            if char == " ":
                continue
            for y, bits in enumerate(FONT[char].split("/")):
                for x, bit in enumerate(bits):
                    if bit == "1":
                        pixels[y * 160 + (column + offset) * 8 + x + 1] = 3
    return pixels


def assert_text_row(frame, row, parts):
    start = row * 8 * 160
    expected = expected_text_row(parts)
    assert frame[start:start + len(expected)] == expected, \
        f"unexpected rendered text on tile row {row}"


def assert_icon_row(frame, row, column, icon_index):
    expected = bytearray(160 * 8)
    for y, pixels in enumerate(icon(ICON_ROWS[icon_index])):
        for x, shade in enumerate(pixels):
            expected[y * 160 + column * 8 + x] = shade
    start = row * 8 * 160
    assert frame[start:start + len(expected)] == expected, \
        f"unexpected icon on tile row {row}, column {column}"


def assert_pool_row(frame, row, fish_spot, fish_icon):
    expected = bytearray(160 * 8)
    for spot in range(5):
        index = fish_icon if spot == fish_spot else 2
        pixels = icon(ICON_ROWS[index])
        column = 2 + 4 * spot
        for y, tile_row in enumerate(pixels):
            for x, shade in enumerate(tile_row):
                expected[y * 160 + column * 8 + x] = shade
    start = row * 8 * 160
    assert frame[start:start + len(expected)] == expected, \
        f"unexpected pond or fish tiles on tile row {row}"


def main():
    header()
    assert Counter(pool_choices()[1:]) == Counter({spot: 51 for spot in range(5)})
    title = run_frames("", 90)
    assert title[LCD + SYM["wMode"]] == 0
    assert any(title[:LCD]), "title screen should not be blank"
    assert_text_row(title, 3, [(6, "MOONPOOL")])

    prefix = "70:start,78:,110:right,118:"
    play = run_frames(prefix, 175)
    state = play[LCD:]
    assert state[SYM["wMode"]] == 1, "Start should begin a game"
    assert state[SYM["wPlayerSpot"]] == 3, "Right should move one pool"
    assert state[SYM["wSeconds"]] < 60, "the game clock should count down"
    assert state[SYM["wBite"]] == 1, "the first fish should offer a bite"
    assert any(play[:LCD]), "game screen should not be blank"
    assert_text_row(play, 14, [(1, "BITE:"), (7, "!")])
    assert_icon_row(play, 12, 2 + 4 * state[SYM["wPlayerSpot"]], 3)
    target = state[SYM["wFishSpot"]]
    assert_pool_row(play, 10, target, 1)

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
    catch_frame = run_frames(catch_script, frame + 2)
    caught = catch_frame[LCD:]
    assert caught[SYM["wScore"]] == 1, "reeling at the fish should catch it"
    assert caught[SYM["wBite"]] == 0, "a caught fish should end the bite"
    assert_text_row(catch_frame, 14, [(1, "BITE:"), (7, ".")])
    assert_icon_row(catch_frame, 12, 2 + 4 * target, 3)
    assert_pool_row(catch_frame, 10, target, 4)

    finished_frame, over_frame = run_frames(catch_script, 3700, watch_mode=2)
    assert over_frame is not None, "the game should reach the results screen"
    finished = finished_frame[LCD:]
    assert finished[SYM["wMode"]] == 2, "the tide should end the game"
    assert finished[SYM["wScore"]] == 1
    assert finished[SYM["wBest"]] == 1
    assert finished[SYM["wSeconds"]] == 0
    assert_text_row(finished_frame, 13, [(1, "A/START: FISH AGAIN")])

    last_tick_a = catch_script + f",{over_frame - 1}:a,{over_frame + 1}:"
    last_tick = run_frames(last_tick_a, 3700)[LCD:]
    assert last_tick[SYM["wMode"]] == 2, \
        "A pressed on the final tick should not skip the results screen"
    assert last_tick[SYM["wSeconds"]] == 0

    arrival = run_frames("70:start,78:,158:right,159:,160:right+a,161:", 161)
    state = arrival[LCD:]
    assert state[SYM["wFishTick"]] == 90
    assert state[SYM["wFishSpot"]] == 4
    assert state[SYM["wPlayerSpot"]] == 4
    assert state[SYM["wScore"]] == 1
    assert state[SYM["wBite"]] == 0
    assert_text_row(arrival, 14, [(1, "BITE:"), (7, ".")])
    assert_icon_row(arrival, 12, 18, 3)
    assert_pool_row(arrival, 10, 4, 4)
    print("Title, pool movement, catch, countdown, and results OK.")


if __name__ == "__main__":
    main()
