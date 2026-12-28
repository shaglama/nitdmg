"""The rules of the meadow again, in Python, and a player that wins by them.

`Meadow` does each frame what play.asm does, in the same order, on the same
whole numbers. check.py runs the two side by side. `plan` plays a song in the
model as a careful person would and returns the buttons it held.
"""
import art
import songs

RIGHT, LEFT, UP, DOWN, A, B, SELECT, START = (1 << i for i in range(8))
SETTLE = TOGETHER = 24
LEAD = 10
HEARD, NEEDED, COOL, GLOW = 0x20, 4, 10, 14
SPEED, SLANT, EASE = 24, 17, 3
WEST, EAST, NORTH, SOUTH = 8, 152, 32, 104
PUFFING, CROAKING, HUSHED = 28, 10, 24
IDLE, PUFF, CROAK, HUSH = range(4)

PATHS = songs.paths()
LAMP, HEARING = art.widths(art.REACH), art.widths(art.CROAK_REACH)


def within(widths, ax, ay, bx, by):
    dy = abs(ay - by)
    return dy < len(widths) and abs(ax - bx) <= widths[dy]


class Fly:
    def __init__(self, x, y, phase, note, way, where):
        self.base, self.x, self.y = (x, y), x, y
        self.phase, self.way, self.where = phase << 8, way, where
        self.near = False

    @property
    def high(self):
        return self.phase >> 8

    @high.setter
    def high(self, value):
        self.phase = (value & 255) << 8 | self.phase & 255


class Frog:
    def __init__(self, col, row, first, every):
        self.x, self.y = col * 8 + 8, row * 8 + 8
        self.time, self.every = first // 4, every // 4
        self.pose, self.hold = IDLE, 0


class Meadow:
    def __init__(self, number):
        self.song = s = songs.SONGS[number]
        self.flies = [Fly(*f) for f in s.flies]
        self.frogs = [Frog(*f) for f in s.frogs]
        self.tick = self.state = 0
        self.px, self.py, self.vx, self.vy = 80 << 8, 76 << 8, 0, 0
        self.cool = 0
        self.moon, self.moon_wait = art.MOON_FROM, s.moon
        self.since = self.beats = self.stars = 0
        self.together = False
        self.gap = round(s.beat * 3 / 4)

    # what both sides can be asked for
    def view(self):
        return {
            "state": self.state, "tick": self.tick & 0xFFFF, "px": self.px, "py": self.py,
            "phase": [f.phase for f in self.flies],
            "at": [(f.x, f.y) for f in self.flies],
            "near": [int(f.near) for f in self.flies],
            "frogs": [(f.time, f.pose, f.hold) for f in self.frogs],
            "moon": self.moon, "beats": self.beats, "together": int(self.together),
        }

    @staticmethod
    def ease(v, target):
        return min(v + EASE, target) if v < target else max(v - EASE, target)

    @staticmethod
    def drift(at, v, low, high):
        at += v * 16
        if at >> 8 < low:
            return low << 8, 0
        if at >> 8 >= high:
            return high << 8, 0
        return at, v

    def frame(self, held, new):
        self.tick += 1
        slant = held & (LEFT | RIGHT) and held & (UP | DOWN)
        speed = SLANT if slant else SPEED
        aim = -speed if held & LEFT else speed if held & RIGHT else 0
        self.px, self.vx = self.drift(self.px, self.ease(self.vx, aim), WEST, EAST)
        aim = -speed if held & UP else speed if held & DOWN else 0
        self.py, self.vy = self.drift(self.py, self.ease(self.vy, aim), NORTH, SOUTH)

        for f in self.flies:
            if f.way:
                dx, dy = PATHS[f.way][((self.tick >> 2) + f.where) & 127]
                f.x, f.y = f.base[0] + dx, f.base[1] + dy
            f.near = within(LAMP, self.px >> 8, self.py >> 8, f.x, f.y)

        if self.cool:
            self.cool -= 1
        elif new & A:
            self.flash()

        for f in self.flies:
            f.phase += self.song.tempo
            if f.phase > 0xFFFF:
                f.phase &= 0xFFFF
                self.pull(g for g in self.flies if g is not f)

        if self.tick & 3 == 0:
            for frog in self.frogs:
                self.croak(frog)
        self.judge()
        if self.state == 0:
            self.moon_wait -= 1
            if self.moon_wait == 0:
                self.moon_wait = self.song.moon
                self.moon += 1
                if self.moon >= art.MOON_TO:
                    self.state = 2

    def flash(self):
        self.cool = COOL
        for f in self.flies:
            if f.near:
                f.phase = LEAD << 8
        if any(f.near for f in self.flies):
            self.pull(f for f in self.flies if not f.near)
        for frog in self.frogs:
            if within(LAMP, self.px >> 8, self.py >> 8, frog.x, frog.y):
                frog.time, frog.pose, frog.hold = frog.every, HUSH, HUSHED

    @staticmethod
    def pull(flies):
        for f in flies:
            if f.high <= SETTLE:
                f.high -= f.high >> 1
            elif f.high >= 256 - SETTLE:
                f.high += (256 - f.high) >> 1

    def croak(self, frog):
        if frog.hold:
            frog.hold -= 1
            if frog.hold == 0:
                frog.pose = IDLE
        frog.time -= 1
        if frog.time == 0:
            frog.time, frog.pose, frog.hold = frog.every, CROAK, CROAKING
            for i, f in enumerate(self.flies):
                if within(HEARING, frog.x, frog.y, f.x, f.y):
                    f.high += 0x48 + 16 * i
        elif frog.time < PUFFING and not frog.hold:
            frog.pose = frog.time >> 1 & 1

    def judge(self):
        self.since = min(255, self.since + 1)
        first = self.flies[0].high
        apart = [(f.high - first ^ 0x80) & 255 for f in self.flies]
        self.together = max(apart) - min(apart) <= TOGETHER
        if HEARD <= first < 2 * HEARD and self.since >= self.gap:
            self.since = 0
            self.beats = self.beats + 1 if self.together else 0
            if self.beats == NEEDED:
                self.state = 1
                three, two = (art.MOON_FROM + n for n in self.song.stars)
                self.stars = 3 if self.moon <= three else 2 if self.moon <= two else 1


# --- a player -------------------------------------------------------------------
def signed(v):
    return (v + 128) % 256 - 128


class Player:
    """Goes to whoever is out of time, nearest first, and glows on the beat.

    LATE is how many frames after the beat it means to press, and SLIP how
    unsteady it is: a list of frames to add, one press after another.
    """

    def __init__(self, meadow, late=0, slip=(0,), rest=0):
        self.m, self.late, self.slip, self.rest = meadow, late, slip, rest
        self.held, self.presses, self.wait, self.seen = 0, 0, 0, None

    def choir(self):
        """The beat that most of them keep, as a phase, and who's on it."""
        best = None
        for f in self.m.flies:
            on = [g for g in self.m.flies if abs(signed(g.high - f.high)) <= SETTLE - 4]
            if best is None or len(on) > len(best):
                best = on
        first = best[0].high
        mean = first + sum(signed(g.high - first) for g in best) / len(best)
        return mean % 256, best

    def goal(self, on):
        m = self.m
        px, py = m.px / 256, m.py / 256
        away = [f for f in m.flies if f not in on]
        for frog in m.frogs:                    # a frog about to croak comes first
            if frog.time < 70 and not away:
                return frog
            if frog.time < 45 and abs(frog.x - px) + abs(frog.y - py) < 70:
                return frog
        if not away:
            return None
        return min(away, key=lambda f: (f.x - px) ** 2 + (f.y - py) ** 2)

    def keys(self):
        m = self.m
        phase, on = self.choir()
        goal = self.goal(on)
        held = 0
        if self.wait:
            self.wait -= 1
        if goal is None:
            self.held = 0
            return 0
        px, py = m.px / 256, m.py / 256
        dx, dy = goal.x - px, goal.y - py
        close = art.REACH - 8
        if dx * dx + dy * dy > close * close:
            if abs(dx) > 5:
                held |= RIGHT if dx > 0 else LEFT
            if abs(dy) > 5:
                held |= DOWN if dy > 0 else UP
        if within(LAMP, int(px), int(py), goal.x, goal.y) and not self.wait:
            slip = self.slip[self.presses % len(self.slip)]
            aim = self.late + slip              # frames from the beat
            step = m.song.tempo / 256
            now = signed(phase) / step
            if aim - 0.5 <= now + 1 < aim + 1.5 and not self.held & A:
                held |= A
                self.presses += 1
                self.wait = 20 + self.rest
        self.held = held
        return held


def plan(number, frames=9000, **how):
    """The buttons held in each frame until the song ends, and the meadow then."""
    meadow = Meadow(number)
    player = Player(meadow, **how)
    held, before = [], 0
    while meadow.state == 0 and len(held) < frames:
        keys = player.keys()
        meadow.frame(keys, keys & ~before)
        before = keys
        held.append(keys)
    return held, meadow


if __name__ == "__main__":
    for i, s in enumerate(songs.SONGS):
        for name, how in (("steady", {}),
                          ("human", dict(late=3, slip=(0, 3, -4, 5, -2, 1, -5, 4), rest=100)),
                          ("poor", dict(late=5, slip=(0, 9, -7, 12, -3, 8, -11, 5), rest=160))):
            held, m = plan(i, **how)
            print(f"{s.name:8} {name:7} state {m.state} in {len(held) / 59.7:5.1f} s, "
                  f"moon {m.moon - art.MOON_FROM:3}, stars {m.stars}")
        idle = Meadow(i)
        while idle.state == 0:
            idle.frame(0, 0)
        print(f"{s.name:8} alone   state {idle.state} at {idle.tick / 59.7:.1f} s")
