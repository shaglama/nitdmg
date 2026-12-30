#!/usr/bin/env python3
# A sound server that isn't one: it speaks PulseAudio's protocol to one player at a time,
# takes the samples a sound card would at whatever pace it's told, and writes down what a
# listener would have heard.
#
#   server.py SOCKET RECORDING [NAME=NUMBER...]
#
#   pace    how fast its clock is, in millionths: 3000 is three in a thousand too fast (0)
#   chunk   how many samples the card takes at a time (480)
#   hang    stop reading, answering and playing after this many seconds of sound,
#   wake    and go on after this many more
#   move    go to another card after so many seconds, one that wants half as much again in hand
#   die     close the connection after so many seconds of sound
#   refuse  answer the greeting with an error
#   nonsense  answer it with noise
#   torn    keep back the last ten bytes of all there is to say, each time, for 5 ms
#
# and these for the first player that comes, after which it behaves:
#
#   hasty   say nothing more when it has greeted, which is how a connection ends
#   deaf    never answer the greeting
#   garble  after so many seconds, begin a message that says it's a gigabyte long
#   stray   answer the greeting with the number of a question that wasn't asked
#
# At the end it says how the stream went, a line of NAME=NUMBER: the samples that were heard,
# how often the stream ran dry once it had begun, though not in the second before the player left,
# and the fewest and the most in hand just before the card took some, from its third second on.
# The recording is what was heard, 16 bits, stereo.
# Written from PulseAudio's PROTOCOL and its headers, as run/pulse.npk is.
import os, socket, struct, sys, time, random

path, recording = sys.argv[1:3]
o = dict(pace=0, chunk=480, hang=0, wake=0, move=0, die=0, refuse=0, nonsense=0, torn=0, hasty=0, deaf=0, garble=0, stray=0)
for word in sys.argv[3:]:
    name, number = word.split('=')
    if name not in o: sys.exit('server.py: what is ' + name + '?')
    o[name] = float(number)
RATE, SAMPLE, NONE = 48000, 4, 0xFFFFFFFF

if os.path.exists(path): os.unlink(path)
door = socket.socket(socket.AF_UNIX)
door.bind(path)
door.listen()
heard = open(recording, 'wb')

def number(v): return b'L' + struct.pack('>I', v)
def packet(body, channel=NONE): return struct.pack('>5I', len(body), channel, 0, 0, 0) + body

class Reader:
    def __init__(self, body): self.body, self.at = body, 0
    def take(self, n):
        assert self.at + n <= len(self.body), 'a command ends too early'
        self.at += n
        return self.body[self.at - n:self.at]
    def kind(self, letter):
        got = self.take(1)
        assert got == letter, f'{letter} was to come and not {got}'
    def number(self): self.kind(b'L'); return struct.unpack('>I', self.take(4))[0]
    def text(self):
        got = self.take(1)
        if got == b'N': return None
        assert got == b't'
        end = self.body.index(0, self.at)
        return self.take(end + 1 - self.at)[:-1].decode()
    def flag(self): got = self.take(1); assert got in b'01'; return got == b'1'
    def list(self):
        self.kind(b'P')
        found = {}
        while (name := self.text()) is not None:
            n = self.number(); self.kind(b'x')
            assert struct.unpack('>I', self.take(4))[0] == n
            found[name] = self.take(n)[:-1].decode()
        return found
    def over(self): assert self.at == len(self.body), 'a command goes on too long'

class Torn:
    def __init__(self, line): self.line, self.rest, self.when = line, b'', 0
    def __getattr__(self, name): return getattr(self.line, name)
    def sendall(self, said): self.rest += said
    def recv(self, n):
        now = time.monotonic()
        if self.rest and now >= self.when:
            cut = max(len(self.rest) - 10, 0) or len(self.rest)
            self.line.sendall(self.rest[:cut])
            self.rest, self.when = self.rest[cut:], now + 0.005
        return self.line.recv(n)

def serve(line):
    if o['hasty']:
        o['hasty'] = 0
        line.recv(65536)
        line.shutdown(socket.SHUT_WR)       # closed altogether, a write or a reset could tell it too
        while line.recv(65536): pass
        return
    if o['deaf']:
        o['deaf'] = 0
        while line.recv(65536): pass
        return
    line.setblocking(False)
    came, held, playing = b'', bytearray(), False
    full = owed = before = portion = 0
    heard_now = dry = dried = 0
    fewest, most = 1 << 30, 0
    begun = None        # when the card took its first samples,
    taken = 0           # and how many times it has taken some
    clock = 1 + o['pace'] / 1e6
    while True:
        seconds = heard_now / RATE
        if o['die'] and seconds >= o['die']: break
        if o['hang'] and seconds >= o['hang']:
            time.sleep(o['wake'] or 3600)
            o['hang'] = 0
            begun, taken = time.monotonic(), 0
        if o['garble'] and seconds >= o['garble']:
            o['garble'] = 0
            line.sendall(struct.pack('>5I', 1 << 30, NONE, 0, 0, 0))
        if o['move'] and seconds >= o['move']:
            o['move'] = 0
            full += full // 2
            line.sendall(packet(number(78) + number(NONE) + number(7) + number(4) + b'tanother card\0' + b'0'
                + number(1 << 22) + number(full) + number(before) + number(portion) + b'U' + struct.pack('>Q', 10000)))
        try:
            got = line.recv(65536)
            if not got: break
            came += got
        except BlockingIOError: pass
        except ConnectionError: break
        while len(came) >= 20 and len(came) >= 20 + struct.unpack('>I', came[:4])[0]:
            n, channel, high, low, flags = struct.unpack('>5I', came[:20])
            body, came = came[20:20 + n], came[20 + n:]
            if channel != NONE:
                assert channel == 7 and n % SAMPLE == 0 and (high, low, flags) == (0, 0, 0)
                held += body
                owed -= n
                continue
            r = Reader(body)
            command, tag = r.number(), r.number()
            yes = number(2) + number(tag)
            if command == 8:
                assert r.number() == 14
                r.kind(b'x'); assert struct.unpack('>I', r.take(4))[0] == 256; r.take(256); r.over()
                if o['refuse']: line.sendall(packet(number(0) + number(tag) + number(1))); continue
                if o['nonsense']: line.sendall(random.Random(1).randbytes(4000)); continue
                if o['stray']: o['stray'] = 0; yes = number(2) + number(tag + 1)
                line.sendall(packet(yes + number(35)))
            elif command == 9:
                assert r.list()['application.name'] == 'nitdmg'; r.over()
                line.sendall(packet(yes + number(1)))
            elif command == 3:
                r.kind(b'a'); assert r.take(6) == struct.pack('>BBI', 3, 2, RATE)
                r.kind(b'm'); assert r.take(3) == bytes([2, 1, 2])
                assert r.number() == NONE and r.text() is None and r.number() == NONE
                assert not r.flag()
                full, before, portion = r.number(), r.number(), r.number()
                portion = max(portion, int(o['chunk']) * SAMPLE)
                assert r.number() == 0
                r.kind(b'v'); assert r.take(9) == struct.pack('>BII', 2, 0x10000, 0x10000)
                assert [r.flag() for _ in range(9)] == [False] * 9
                assert r.list() == {'media.name': 'Game Boy'}
                assert [r.flag() for _ in range(2)] == [False, True]; r.over()
                owed = full
                line.sendall(packet(yes + number(7) + number(3) + number(full) + number(1 << 22) + number(full)
                    + number(before) + number(portion) + b'a' + struct.pack('>BBI', 3, 2, RATE) + b'm\2\1\2'
                    + number(0) + b'tcard\0' + b'0' + b'U' + struct.pack('>Q', 10000)))
            else: raise AssertionError(f'a command {command}')
        now = time.monotonic()
        if begun is None and full: begun = now
        while full and begun + (taken + 1) * o['chunk'] / RATE / clock <= now:
            taken += 1
            if not playing and len(held) >= before: playing = True; line.sendall(packet(number(86) + number(NONE) + number(7)))
            if not playing: continue
            have = len(held) // SAMPLE
            if heard_now > 3 * RATE: fewest, most = min(fewest, have), max(most, have)
            n = int(o['chunk']) * SAMPLE
            part = bytes(held[:n]); del held[:n]
            heard.write(part + bytes(n - len(part)))
            heard_now += n // SAMPLE
            if len(part) < n:
                playing = False
                dry += 1
                dried = now
                line.sendall(packet(number(63) + number(NONE) + number(7)))
            missing = full - len(held) - owed
            if missing >= portion:
                owed += missing
                line.sendall(packet(number(61) + number(NONE) + number(7) + number(missing)))
        time.sleep(0.001)
    # A player that leaves has files to write first, and what's in hand can end before it's gone.
    if dry and not playing and time.monotonic() - dried < 1: dry -= 1
    print(f'heard={heard_now} dry={dry} fewest={fewest if fewest < 1 << 30 else 0} most={most}', flush=True)
    heard.flush()

while True:
    line, _ = door.accept()
    try: serve(Torn(line) if o['torn'] else line)
    except (ConnectionError, BrokenPipeError): print('gone', flush=True)
    line.close()
