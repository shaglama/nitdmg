"""Play the check.py scripts in nitdmg and SameBoy. Align once at the
first title frame (wFrame == 3); every pixel must match from there."""
import subprocess
from pathlib import Path

from check import SYM

LCD = 160 * 144
SIZE = LCD + 2048
BUTTONS = "right left up down a b select start".split()
MODE = SYM["wMode"]
FRAME = SYM["wFrame"]


def compare(name, end, final_mode):
    script = Path(f"build/{name}.txt").read_text().strip()
    ours = subprocess.check_output(
        ["../../build/frames", script, str(end)], timeout=300)
    assert len(ours) == end * SIZE
    frames = [ours[s:s + LCD] for s in range(0, len(ours), SIZE)]
    memory = [ours[s + LCD:s + SIZE] for s in range(0, len(ours), SIZE)]
    assert memory[-1][MODE] == final_mode, (name, memory[-1][MODE])
    first = next(i for i, st in enumerate(memory)
                 if st[MODE] == 0 and st[FRAME] == 3 and st[FRAME + 1] == 0)
    steps = dict(i.split(":") for i in script.split(","))
    held, masks = 0, []
    for f in range(first + 1, end + 1):
        if str(f) in steps:
            keys = steps[str(f)]
            held = sum(1 << BUTTONS.index(k) for k in keys.split("+") if k)
        masks.append(held)
    other = subprocess.check_output(
        ["build/sameboy"], input=bytes(masks), timeout=300)
    assert len(other) == len(masks) * LCD
    for i in range(len(masks)):
        theirs = other[i * LCD:(i + 1) * LCD]
        if theirs != frames[first + i]:
            bad = sum(a != b for a, b in zip(theirs, frames[first + i]))
            raise ValueError(f"{name}: frame {i + first + 1} differs by {bad} pixels")
    print(f"{name}: {len(masks)} identical frames")


if __name__ == "__main__":
    survey = Path("build/survey.txt").read_text().strip()
    end = max(int(s.split(":")[0]) for s in survey.split(",")) + 80
    compare("survey", end, 5)
    compare("lost", 3600, 4)
