"""Audit the cartridge and play a full week by script.

The header and the node graph are checked on their own. Then an
autoplayer drives the real ROM through nitdmg (tools/frames.npk):
it reads the carts from work RAM, works out which junctions each
cart needs and when, and appends the switch flips to a key script
until the week is won. The script is written to build/week.txt.
A second, unattended run (correct only for star carts by default)
must reach the game-over screen and is written to build/lost.txt.
"""
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROMDIR = HERE.parent
sys.path.insert(0, str(HERE))
from art import NODES  # noqa: E402

LCD = 160 * 144
SIZE = LCD + 1536
DAYS = [(10, 42, 170), (12, 50, 150), (14, 58, 135),
        (16, 68, 120), (20, 80, 105)]
JKEY = {1: "left", 2: "up", 3: "down"}


def symbols():
    out = {}
    for line in (ROMDIR / "build/switchyard.sym").read_text().splitlines():
        parts = line.split()
        if len(parts) == 2 and ":" in parts[0]:
            out[parts[1]] = int(parts[0].split(":")[1], 16) - 0xC000
    return out


SYM = symbols()


def header():
    rom = (ROMDIR / "switchyard.gb").read_bytes()
    assert len(rom) == 32768 and not any(rom[0x104:0x134])
    assert rom[0x134:0x13E] == b"SWITCHYARD"
    assert rom[0x147:0x14A] == b"\x1b\0\2"
    assert not (sum(rom[0x134:0x14E]) + 25) % 256
    assert sum(rom[:0x14E] + rom[0x150:]) % 65536 == \
        int.from_bytes(rom[0x14E:0x150], "big")
    assert b"Made with Muse Wonder Full" in rom
    print("Header OK (32 KiB MBC5+RAM+battery, blank logo bytes).")


def graph():
    def pos(n):
        c, r = NODES[n][0], NODES[n][1]
        return c * 8, r * 8 - 8

    for cargo in range(4):
        want = {1: cargo >= 2, 2: cargo & 1, 3: cargo & 1}
        node, seen = 0, set()
        while True:
            assert node not in seen
            seen.add(node)
            kind, n0, n1 = NODES[node][2], NODES[node][3], NODES[node][4]
            if kind == 4:
                assert n0 == cargo, (cargo, n0)
                break
            nxt = (n1 if want[kind] else n0) if kind else n0
            x0, y0 = pos(node)
            x1, y1 = pos(nxt)
            assert x0 == x1 or y0 == y1
            node = nxt
    # the RNG in src/main.asm: a 16-bit Galois LFSR, taps $b400
    state, steps = 0xACE1, 0
    while True:
        carry = state & 1
        state >>= 1
        if carry:
            state ^= 0xB400
        steps += 1
        assert state != 0
        if state == 0xACE1:
            break
    assert steps == 65535, steps
    print("Graph OK: every cargo reaches its depot; RNG period 65535.")


def run_frames(script, end):
    """Run frames.npk and return (frame count, last work-RAM sample)."""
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
    return count, last


def render(steps):
    return ",".join(f"{f}:{k}" for f, k in steps)


def press(steps, frame, key, dur=3):
    steps.append((frame, key))
    steps.append((frame + dur, ""))
    return frame + dur


def node_pos(n):
    return NODES[n][0] * 8, NODES[n][1] * 8 - 8


def cart_events(mem, now):
    """(arrival frame, junction kind, needed value) for each cart."""
    speed = DAYS[mem[SYM["wDay"]] - 1][1]
    events = []
    base = SYM["wCarts"]
    for i in range(4):
        cart = mem[base + i * 8: base + i * 8 + 8]
        on, x, y, cargo, node, acc = cart[0], cart[1], cart[2], cart[3], cart[4], cart[5]
        if not on:
            continue
        want = {1: 1 if cargo >= 2 else 0, 2: cargo & 1, 3: cargo & 1}
        dist = 0
        px, py = x, y
        cur = node
        guard = 0
        while guard < 16:
            guard += 1
            nx, ny = node_pos(cur)
            dist += abs(nx - px) + abs(ny - py)
            px, py = nx, ny
            kind, n0, n1 = NODES[cur][2], NODES[cur][3], NODES[cur][4]
            frames = now + max(0, (dist * 128 - acc + speed - 1) // speed)
            if kind == 4:
                break
            if kind:
                events.append((frames, kind, want[kind]))
                cur = n1 if want[kind] else n0
            else:
                cur = n0
    events.sort()
    return events


def run_collect(script, end):
    """Like run_frames but keep every work-RAM sample (short runs)."""
    proc = subprocess.Popen(
        ["../../build/frames", script, str(end)],
        cwd=ROMDIR, stdout=subprocess.PIPE)
    mems = []
    while True:
        block = proc.stdout.read(SIZE)
        if not block:
            break
        mems.append(block[LCD:])
    assert proc.wait() == 0
    assert len(mems) == end
    return mems


def run_watch(script, end):
    """Run and summarise: last sample, worst strikes, modes seen."""
    proc = subprocess.Popen(
        ["../../build/frames", script, str(end)],
        cwd=ROMDIR, stdout=subprocess.PIPE)
    last, strikes, modes = None, 0, []
    while True:
        block = proc.stdout.read(SIZE)
        if not block:
            break
        last = block[LCD:]
        strikes = max(strikes, last[SYM["wStrikes"]])
        if not modes or modes[-1] != last[SYM["wMode"]]:
            modes.append(last[SYM["wMode"]])
    assert proc.wait() == 0
    return last, strikes, modes


class Sim:
    """An exact re-run of the play logic in src/main.asm, in Python.

    Iterations are MainLoop iterations (wFrame values). The anchor
    run below pins iteration <-> key-script frame mapping and the
    RNG seed, so the plan can be replayed frame for frame.
    """

    def __init__(self, seed, start_iter):
        self.rng = seed
        self.k = start_iter
        self.day = 1
        self.mode = 2
        self.presses = []          # (iteration, key)
        self.key_free = {}
        self.start_at = None
        self.init_day()

    def init_day(self):
        self.quota, self.speed, self.spawn_int = DAYS[self.day - 1]
        self.delivered = 0
        self.strikes = 0
        self.switches = {1: 0, 2: 0, 3: 0}
        self.spawn_timer = 60
        self.carts = [None] * 4

    def rng_next(self):
        carry = self.rng & 1
        self.rng >>= 1
        if carry:
            self.rng ^= 0xB400
        return ((self.rng >> 8) ^ (self.rng & 0xFF)) & 3

    def plan_flips(self):
        events = []
        for cart in self.carts:
            if not cart:
                continue
            want = {1: 1 if cart["cargo"] >= 2 else 0,
                    2: cart["cargo"] & 1, 3: cart["cargo"] & 1}
            dist, px, py, cur = 0, cart["x"], cart["y"], cart["node"]
            for _ in range(16):
                nx, ny = node_pos(cur)
                dist += abs(nx - px) + abs(ny - py)
                px, py = nx, ny
                kind, n0, n1 = NODES[cur][2], NODES[cur][3], NODES[cur][4]
                if kind == 4:
                    break
                if kind:
                    frames = (dist * 128 - cart["acc"]
                              + self.speed - 1) // self.speed
                    events.append((max(frames, 0), kind, want[kind]))
                    cur = n1 if want[kind] else n0
                else:
                    cur = n0
        first = {}
        for frames, kind, needed in sorted(events):
            first.setdefault(kind, (frames, needed))
        for kind, (frames, needed) in first.items():
            key = JKEY[kind]
            if (frames <= 25 and self.switches[kind] != needed
                    and self.k >= self.key_free.get(key, 0)):
                self.switches[kind] = needed
                self.presses.append((self.k, key))
                self.key_free[key] = self.k + 4

    def spawn(self):
        if self.delivered >= self.quota:
            return
        if any(c and c["node"] == 0 for c in self.carts):
            self.spawn_timer = 20
            return
        for i, cart in enumerate(self.carts):
            if cart is None:
                self.carts[i] = {"x": 0, "y": 64, "cargo": self.rng_next(),
                                 "node": 0, "acc": 0}
                self.spawn_timer = self.spawn_int
                return
        self.spawn_timer = 30

    def step_cart(self, i):
        cart = self.carts[i]
        cart["acc"] += self.speed
        if cart["acc"] < 128:
            return False
        cart["acc"] &= 0x7F
        tx, ty = node_pos(cart["node"])
        if cart["x"] != tx:
            cart["x"] += 1 if tx > cart["x"] else -1
        elif cart["y"] != ty:
            cart["y"] += 1 if ty > cart["y"] else -1
        if (cart["x"], cart["y"]) != (tx, ty):
            return False
        kind, n0, n1 = (NODES[cart["node"]][2], NODES[cart["node"]][3],
                        NODES[cart["node"]][4])
        if kind == 0:
            cart["node"] = n0
        elif kind in (1, 2, 3):
            cart["node"] = n1 if self.switches[kind] else n0
        else:
            depot, cargo = n0, cart["cargo"]
            self.carts[i] = None
            if depot == cargo:
                self.delivered += 1
                if self.delivered == self.quota:
                    if self.day == 5:
                        self.mode = 5
                    else:
                        self.mode = 3
                        self.start_at = self.k + 30
                    return True
            else:
                self.strikes += 1
                if self.strikes == 3:
                    self.mode = 4
                    self.start_at = self.k + 30
                    return True
        return False

    def run(self):
        while self.mode != 5:
            assert self.k < 40000, "simulation ran away"
            if self.mode in (3, 4):
                if self.k == self.start_at:
                    self.presses.append((self.k, "start"))
                    if self.mode == 3:
                        self.day += 1
                    self.init_day()
                    self.mode = 2
                self.k += 1
                continue
            self.plan_flips()
            if self.spawn_timer == 0:
                self.spawn()
            else:
                self.spawn_timer -= 1
            for i in range(4):
                if self.carts[i] and self.step_cart(i):
                    break
            self.k += 1
        return self.k


def solve():
    mems = run_collect("60:start,64:", 300)
    first = next(i for i, m in enumerate(mems) if m[SYM["wMode"]] == 2)
    anchor = mems[first]
    wframe = anchor[SYM["wFrame"]] | anchor[SYM["wFrame"] + 1] << 8
    seed = anchor[SYM["wRng"]] | anchor[SYM["wRng"] + 1] << 8
    sim = Sim(seed, wframe + 1)
    end_iter = sim.run()
    intervals = [(60, "start")]
    for iteration, key in sim.presses:
        intervals.append((60 + (iteration - wframe), key))
    steps, held = [], {}
    points = sorted({p for s, _ in intervals for p in (s, s + 3)})
    spans = [(s, s + 3, k) for s, k in intervals]
    for p in points:
        now = "+".join(sorted({k for s, e, k in spans if s <= p < e},
                              key=lambda k: "right left up down a b select start".split().index(k)))
        steps.append((p, now))
    script = render(steps)
    end = 60 + (end_iter - wframe) + 600
    _, strikes, modes = run_watch(script, end)
    assert modes[-1] == 5, modes
    print(f"Week won by script: {end} frames when stopped, "
          f"worst strikes in a day {strikes}, modes {modes}.")
    return script, end


def lost():
    steps = []
    press(steps, 60, "start")
    end = 3600
    _, mem = run_frames(render(steps), end)
    assert mem[SYM["wMode"]] == 4, mem[SYM["wMode"]]
    assert mem[SYM["wStrikes"]] == 3
    print(f"Unattended yard loses the day (mode 4 by frame {end}).")
    return render(steps)


def check():
    header()
    graph()
    week, _ = solve()
    (ROMDIR / "build/week.txt").write_text(week + "\n")
    (ROMDIR / "build/lost.txt").write_text(lost() + "\n")
    print("Wrote build/week.txt and build/lost.txt.")


if __name__ == "__main__":
    check()
