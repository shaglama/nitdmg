"""Compare Moonpool's complete fishing round pixel by pixel with SameBoy."""
import subprocess
from pathlib import Path

from check import LCD, SYM

ROMDIR = Path(__file__).resolve().parent.parent
SIZE = LCD + 2048
SAMEBOY_RECORD = LCD + 3
BUTTONS = "right left up down a b select start".split()


def compare_round():
    assert SYM["wMode"] == 0 and SYM["wFrame"] == 1
    script = "70:start,78:,110:right,118:"
    end = 3700
    ours = subprocess.check_output(
        ["../../build/frames", script, str(end)], cwd=ROMDIR, timeout=300)
    assert len(ours) == end * SIZE
    frames = [ours[offset:offset + LCD]
              for offset in range(0, len(ours), SIZE)]
    memory = [ours[offset + LCD:offset + SIZE]
              for offset in range(0, len(ours), SIZE)]
    assert memory[-1][SYM["wMode"]] == 2
    first = next(i for i, state in enumerate(memory)
                 if state[SYM["wMode"]] == 0 and
                 state[SYM["wFrame"]] == 3 and state[SYM["wFrame"] + 1] == 0)
    nitdmg_frames = {
        (state[SYM["wMode"]], state[SYM["wFrame"]],
         state[SYM["wFrame"] + 1]): frames[i]
        for i, state in enumerate(memory[first:], first)
    }

    steps = dict(item.split(":") for item in script.split(","))
    held = 0
    masks = []
    for frame in range(first + 1, end + 1):
        # SameBoy consumes the mask after its callback, one frame ahead of the
        # frame number written by nitdmg's keys_at driver.
        if str(frame + 1) in steps:
            keys = steps[str(frame + 1)]
            held = sum(1 << BUTTONS.index(key)
                       for key in keys.split("+") if key)
        masks.append(held)

    theirs = subprocess.check_output(
        ["build/sameboy"], input=bytes(masks), cwd=ROMDIR, timeout=300)
    assert len(theirs) % SAMEBOY_RECORD == 0
    count = 0
    for offset in range(0, len(theirs), SAMEBOY_RECORD):
        state = theirs[offset:offset + 3]
        key = (state[0], state[1], state[2])
        if key not in nitdmg_frames:
            raise AssertionError(f"SameBoy emitted an unexpected game frame {key}")
        other = theirs[offset + 3:offset + SAMEBOY_RECORD]
        ours_frame = nitdmg_frames[key]
        if other != ours_frame:
            different = sum(a != b for a, b in zip(other, ours_frame))
            raise AssertionError(
                f"game frame {state[1]} differs by {different} pixels")
        count += 1
    assert count > 3000, count
    print(f"SameBoy: {count} identical frames through the results screen")


if __name__ == "__main__":
    compare_round()
