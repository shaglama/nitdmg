"""Play check.py's two scripts on nitdmg and on SameBoy, side by side. From the
fourth frame of the title on, every pixel of every frame must be the same."""
import subprocess
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from check import NAMES, ROMDIR, STATE, TITLE, Console

LCD = 160 * 144


def feed(process, data):
    def run():
        process.stdin.write(data)
        process.stdin.close()
    threading.Thread(target=run, daemon=True).start()


def start(*command):
    return subprocess.Popen(command, cwd=ROMDIR, stdin=subprocess.PIPE,
                            stdout=subprocess.PIPE)


def compare(name, state):
    script = (ROMDIR / f"build/{name}.txt").read_text()
    end = int((ROMDIR / f"build/{name}.end").read_text())
    steps = dict(step.split(":") for step in script.split(","))
    held, masks = 0, bytearray()
    for frame in range(1, end + 1):
        if str(frame) in steps:
            keys = steps[str(frame)].split("+")
            held = sum(1 << NAMES.index(k) for k in keys if k)
        masks.append(held)
    ours = start("../../build/meadow", "/dev/null", "screens")
    feed(ours, bytes(masks))
    theirs, same = None, 0
    for frame in range(end):
        block = ours.stdout.read(LCD + STATE)
        assert len(block) == LCD + STATE
        memory = block[LCD:]
        age = memory[Console.SYM["wAge"]:][:2]
        if theirs is None and memory[Console.SYM["wMode"]] == TITLE and age == b"\3\0":
            theirs = start("build/sameboy")
            feed(theirs, bytes(masks[frame:]))
        if theirs:
            other = theirs.stdout.read(LCD)
            assert len(other) == LCD, f"{name}: SameBoy stopped at frame {frame + 1}"
            wrong = sum(a != b for a, b in zip(other, block)) if other != block[:LCD] else 0
            assert not wrong, f"{name}: {wrong} pixels differ in frame {frame + 1}"
            same += 1
    ours.stdout.read()
    assert ours.wait() == 0 and theirs.wait() == 0
    assert all(memory[Console.SYM[k]] == v for k, v in state.items()), name
    return f"{name}: {same} identical frames"


if __name__ == "__main__":
    with ThreadPoolExecutor() as pool:
        for part in [pool.submit(compare, "evening", {"wMode": 5}),
                     pool.submit(compare, "moonset", {"wMode": 4, "wState": 2})]:
            print(part.result(), flush=True)
