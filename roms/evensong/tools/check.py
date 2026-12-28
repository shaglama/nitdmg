"""Play Evensong on nitdmg and see that it does what it should.

First the cartridge's header. Then a whole evening: a careful player, not a perfect
one, sings all eight songs to the last page, and in every frame of every song the
meadow in work RAM must be the one that model.py works out for itself. After it the
power goes off and on, and the stars must still be there. Each song is also played
with buttons at random, pauses too, against the model, and a song that's left alone
must be lost when the moon goes down. These run side by side.

The evening and the song left alone leave their buttons in build/evening.txt and
build/moonset.txt, as nitdmg's --keys takes them.
"""
import os
import random
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROMDIR = HERE.parent
sys.path.insert(0, str(HERE))
import art  # noqa: E402
import model  # noqa: E402
import songs  # noqa: E402
from model import A, B, DOWN, LEFT, RIGHT, SELECT, START, UP  # noqa: E402

STATE = 1024
TITLE, GUIDE, PROGRAMME, PLAY, FINALE = range(1, 6)
NAMES = "right left up down a b select start".split()
POWER = 255


def symbols():
    out = {}
    for line in (ROMDIR / "build/evensong.sym").read_text().splitlines():
        parts = line.split()
        if len(parts) == 2 and ":" in parts[0]:
            address = int(parts[0].split(":")[1], 16)
            if 0xC000 <= address < 0xC000 + STATE:
                out[parts[1]] = address - 0xC000
    return out


def header():
    rom = (ROMDIR / "evensong.gb").read_bytes()
    assert len(rom) == 32768 and not any(rom[0x104:0x134])
    assert rom[0x134:0x13C] == b"EVENSONG"
    assert rom[0x147:0x14A] == b"\x1b\0\2"
    assert not (sum(rom[0x134:0x14E]) + 25) % 256
    assert sum(rom[:0x14E] + rom[0x150:]) % 65536 == int.from_bytes(rom[0x14E:0x150], "big")
    # In the first bytes of the program, and in the words that the title shows.
    assert rom.count(b"Made with Opus") >= 3
    print("Header OK (32 KiB MBC5+RAM+battery, blank logo bytes).")


class Console:
    """nitdmg at the other end of a pipe, a frame at a time."""

    SYM = symbols()

    def __init__(self, save="/dev/null"):
        self.process = subprocess.Popen(
            [str(ROMDIR.parent.parent / "build/meadow"), str(save)], cwd=ROMDIR,
            stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.count, self.held, self.script = 0, 0, []
        self.take()

    def take(self):
        self.memory = self.process.stdout.read(STATE)
        assert len(self.memory) == STATE, "the emulator stopped"
        self.count += 1
        assert self["wLate"] == 0, f"frame {self.count} wasn't ready in time"

    def __getitem__(self, name):
        return self.memory[self.SYM[name]]

    def word(self, name):
        at = self.SYM[name]
        return self.memory[at] | self.memory[at + 1] << 8

    def bytes(self, name, n):
        at = self.SYM[name]
        return list(self.memory[at:at + n])

    def frame(self, held=0):
        """Hold these from this VBlank on, and stop at the next."""
        if held != self.held:
            self.script.append((self.count, held))
            self.held = held
        self.process.stdin.write(bytes([held]))
        self.process.stdin.flush()
        self.take()

    def press(self, key, frames=4):
        for _ in range(frames):
            self.frame(key)
        for _ in range(3):
            self.frame()

    def until(self, what, limit=1200):
        for _ in range(limit):
            if what():
                return
            self.frame()
        raise AssertionError(f"nothing came of it by frame {self.count}")

    def page(self, mode, age=20):
        self.until(lambda: self["wMode"] == mode and self["wFade"] == 0
                   and self.word("wAge") >= age)

    def text(self):
        return ",".join(f"{at}:" + "+".join(n for i, n in enumerate(NAMES) if keys >> i & 1)
                        for at, keys in self.script)

    def close(self):
        self.process.stdin.close()
        self.process.stdout.read()
        assert self.process.wait() == 0

    def view(self):
        """What model.Meadow.view gives, out of work RAM."""
        n = self["wFlies"]
        low, high = self.bytes("wPhaseLo", n), self.bytes("wPhase", n)
        frogs = self.bytes("wFrog", 16)
        return {
            "state": self["wState"], "tick": self.word("wTick"),
            "px": self.word("wPX"), "py": self.word("wPY"),
            "phase": [h << 8 | l for h, l in zip(high, low)],
            "at": list(zip(self.bytes("wX", n), self.bytes("wY", n))),
            "near": self.bytes("wNear", n),
            "frogs": [(frogs[i * 8 + 2], frogs[i * 8 + 4], frogs[i * 8 + 5])
                      for i in range(self["wFrogs"])],
            "moon": self["wMoonX"], "beats": self["wBeats"], "together": self["wTogether"],
        }


class Duet:
    """The meadow on the console and the one in the model, side by side."""

    def __init__(self, console, number):
        self.console, self.meadow, self.frames = console, model.Meadow(number), 0
        console.until(lambda: console["wMode"] == PLAY)
        assert console["wSong"] == number
        self.same()

    def same(self):
        ours, theirs = self.meadow.view(), self.console.view()
        for name in ours:
            assert ours[name] == theirs[name], \
                f"{self.meadow.song.name}, tick {ours['tick']}: {name} should be " \
                f"{ours[name]} and is {theirs[name]}"

    def frame(self, held):
        self.console.frame(held)
        assert self.console["wKeys"] == held
        if self.console.word("wTick") != self.meadow.tick:
            self.meadow.frame(held, self.console["wNew"])
            self.frames += 1
        else:
            assert self.console["wPaused"] or self.console["wNew"] & START
        self.same()


# How each song is played in the evening: not on the beat to the frame, and
# with time to look about. Enough to meet the frogs.
HAND = dict(late=2, slip=(0, 3, -4, 5, -2, 1, -5, 4), rest=60)


def evening():
    said = []
    c = Console()
    c.page(TITLE, 90)
    c.press(START)
    compared = 0
    for number, song in enumerate(songs.SONGS):
        c.page(PROGRAMME)
        assert c["wCursor"] == number and c["wUnlocked"] == number
        c.press(A, 2)
        duet = Duet(c, number)
        player = model.Player(duet.meadow, **HAND)
        while duet.meadow.state == 0:
            duet.frame(player.keys())
        assert duet.meadow.state == 1, f"{song.name} was lost"
        assert c["wWon"] == duet.meadow.stars == c.bytes("wBest", 8)[number]
        compared += duet.frames
        said.append(f"  {song.name}: together in {duet.frames / 59.73:.1f} s, "
                    f"{duet.meadow.stars} stars")
        c.until(lambda: c["wNoticeY"] == art.STAFF)
        for _ in range(40):
            c.frame()
        c.press(A)
    c.page(FINALE, 330)
    (ROMDIR / "build/evening.txt").write_text(c.text())
    (ROMDIR / "build/evening.end").write_text(str(c.count))
    said.append(f"All eight sung. {compared} frames of play are the model's.")
    stars = c.bytes("wBest", 8)
    c.frame(POWER)
    c.count = 0
    c.page(TITLE)
    assert c.bytes("wBest", 8) == stars and c["wUnlocked"] == 7, "the stars are gone"
    c.close()
    said.append(f"Power off and on: {sum(stars)} stars kept.")
    return "\n".join(said)


def save_file(name, stars, spoilt=0):
    path = ROMDIR / "build" / name
    path.write_bytes(b"EVE1" + bytes(stars) + bytes([sum(stars) + 0x5A + spoilt & 255]))
    return path


def at_random(number, frames=2400):
    """The song from a save that has all of them, with a restless thumb."""
    chance = random.Random(1989 + number)
    c = Console(save_file(f"all{number}.sav", [1] * 8))
    c.page(TITLE)
    c.press(B)
    c.page(GUIDE)
    c.press(A)
    c.page(GUIDE)
    c.press(A)
    c.page(TITLE)
    c.press(START)
    c.page(PROGRAMME)
    assert c["wCursor"] == c["wUnlocked"] == 7
    while c["wCursor"] != number:
        c.press(UP, 2)
    c.press(START, 2)
    duet = Duet(c, number)
    held = pauses = 0
    for _ in range(frames):
        if duet.meadow.state:
            break
        if chance.random() < 0.12:
            held = chance.choice([0, LEFT, RIGHT, UP, DOWN, LEFT | UP, LEFT | DOWN,
                                  RIGHT | UP, RIGHT | DOWN])
            if chance.random() < 0.5:
                held |= A
            if chance.random() < 0.08:
                held |= START
                pauses += not c["wPaused"]
        duet.frame(held)
    if duet.meadow.state:
        c.until(lambda: c["wNoticeY"] == art.STAFF, 2000)
        c.press(A if duet.meadow.state == 1 else B)
        c.page(PROGRAMME if duet.meadow.state == 2 or number < 7 else FINALE)
    else:
        c.frame()
        if not c["wPaused"]:
            c.press(START)
        c.press(SELECT)
        c.page(PROGRAMME)
    c.close()
    return f"  {duet.meadow.song.name} at random: {duet.frames} frames, {pauses} pauses."


def moonset():
    c = Console()
    c.page(TITLE, 90)
    c.press(START)
    c.page(PROGRAMME)
    c.press(A, 2)
    duet = Duet(c, 0)
    while duet.meadow.state == 0:
        duet.frame(0)
    assert duet.meadow.state == 2, "a song left alone should be lost"
    c.until(lambda: c["wNoticeY"] == art.STAFF)
    for _ in range(30):
        c.frame()
    assert not any(c.bytes("wBest", 8))
    (ROMDIR / "build/moonset.txt").write_text(c.text())
    (ROMDIR / "build/moonset.end").write_text(str(c.count))
    c.close()
    return f"Left alone, the first song is lost at moonset, after {duet.frames / 59.73:.0f} s."


def spoilt_saves():
    """A save that isn't one of ours, or isn't whole, is as good as none."""
    for path, stars in ((save_file("good.sav", [3, 2, 1, 0, 0, 0, 0, 0]), [3, 2, 1] + [0] * 5),
                        (save_file("sum.sav", [3] * 8, spoilt=1), [0] * 8),
                        (save_file("range.sav", [3, 9] + [0] * 6), [0] * 8)):
        c = Console(path)
        c.page(TITLE, 1)
        assert c.bytes("wBest", 8) == stars, path
        assert c["wUnlocked"] == c["wCursor"] == sum(1 for s in stars if s)
        c.close()
    return "A good save is read, and two spoilt ones aren't."


def alone():
    for number, song in enumerate(songs.SONGS):
        meadow = model.Meadow(number)
        while meadow.state == 0:
            meadow.frame(0, 0)
        assert meadow.state == 2, f"{song.name} sings itself"
    return "In the model no song ends well by itself."


def main():
    header()
    # Longest first. Half the processors, so that a desktop stays usable.
    with ProcessPoolExecutor(max(1, min(8, (os.cpu_count() or 2) // 2))) as pool:
        parts = [pool.submit(evening), pool.submit(moonset)]
        parts += [pool.submit(at_random, n) for n in range(len(songs.SONGS))]
        parts += [pool.submit(spoilt_saves), pool.submit(alone)]
        for part in parts:
            print(part.result(), flush=True)


if __name__ == "__main__":
    main()
