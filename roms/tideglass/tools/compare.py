"""Play all 20 harbors in nitdmg and SameBoy. Align once at the first title frame."""
import subprocess
from check import practice, solution
from levels import TYPES, trace, boards

LCD = 160*144
SIZE = LCD+1536
BUTTONS = "right left up down a b select start".split()


# Offsets within the WRAM sample from frames.npk. The linker map names the
# corresponding fields in src/main.asm.
MODE, LEVEL, BEST = 0x500, 0x502, 0x504
CURSOR, LIT, MOVES, TICK = 0x518, 0x51b, 0x51c, 0x51f


def compare(script, end, checks):
    ours = subprocess.check_output(["../../build/frames", script, str(end)], timeout=40)
    assert len(ours) == end*SIZE
    frames = [ours[start:start+LCD] for start in range(0, len(ours), SIZE)]
    memory = [ours[start+LCD:start+SIZE] for start in range(0, len(ours), SIZE)]
    for f, (level, count, cursor, grid) in checks.items():
        state = memory[f-1]
        cells = "".join(TYPES[state[0x211+i//9*16+i%9]] for i in range(54))
        assert cells == grid and state[MOVES] == count and state[CURSOR] == cursor and state[LEVEL] == level, f
        assert state[LIT] == sum(grid[i] == "o" for i in trace(grid)), f

    first = next(i for i, state in enumerate(memory) if state[TICK] == 1)
    steps = dict(i.split(":") for i in script.split(","))
    held = 0
    masks = []
    for f in range(first+1, end+1):
        if str(f) in steps:
            keys = steps[str(f)]
            held = sum(1 << BUTTONS.index(k) for k in keys.split("+") if k)
        masks.append(held)
    other = subprocess.check_output(["build/sameboy"], input=bytes(masks), timeout=40)
    assert len(other) == len(masks)*LCD
    for i in range(len(masks)):
        theirs = other[i*LCD:(i+1)*LCD]
        ours = frames[first+i]
        if theirs != ours:
            mismatches = sum(a != b for a, b in zip(theirs, ours))
            raise ValueError(f"frame {i+first+1} differs by {mismatches} pixels")
    print(f"{len(masks)} identical frames")
    if checks:
        print(f"{len(checks)} board checks passed")
    return memory


if __name__ == "__main__":
    script, checks, end = solution()
    mem = compare(script, end, checks)
    assert mem[-1][MODE] == 5
    assert mem[-1][BEST:BEST+20] == bytes(len(moves) for *_, moves in boards())

    mem = compare(practice(), 360, {})

    def after(press):
        return mem[16 + 10*press + 7]

    assert after(1)[MODE] == 3 and after(1)[LEVEL] == 0  # locked
    assert after(5)[MODE] == 1 and after(5)[MOVES] == 0  # retry
    assert after(9)[CURSOR] == 2 and after(9)[MOVES] == 1
    assert after(10)[MOVES] == 0 and after(10)[0x200:0x400] == after(7)[0x200:0x400]
    assert after(13)[MODE] == 4 and after(14)[MOVES] == 1  # guide kept the move
    assert after(16)[MOVES] == 0 and after(16)[CURSOR] == 0
    assert after(21)[BEST+1] == 3 and after(22)[MODE] == 3
    assert after(23)[LEVEL] == 2 and after(24)[LEVEL] == 1
    assert after(26)[BEST+1] == 1
    assert after(28)[CURSOR] == 2
    assert after(30)[MODE] == 3 and after(31)[MODE] == 0
    assert after(32)[LEVEL] == 2 and after(32)[MODE] == 1
    print("Chart, retry, navigation, undo, guide and record checks passed")
