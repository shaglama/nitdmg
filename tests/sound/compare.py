#!/usr/bin/env python3
# Compares what was heard with what the game made, sample for sample.
#
#   compare.py RECORDING WAV
#
# RECORDING is server.py's, and WAV is what `nitdmg --sound` writes of the same run. It
# says which stretches of a tenth of a second and more are the very same samples, a line each:
# where it was heard, where it was made, and how long it is, in milliseconds. Then how suddenly
# it ended, by the largest step in the 10 ms after it, and how suddenly it began, by the first
# sample after the silence before it.
import struct, sys, wave
SAMPLE, RATE, PROBE = 4, 48000, 240

heard = open(sys.argv[1], 'rb').read()
with wave.open(sys.argv[2]) as file:
    assert (file.getnchannels(), file.getsampwidth(), file.getframerate()) == (2, 2, RATE)
    made = file.readframes(file.getnframes())
    assert len(made) == file.getnframes() * SAMPLE

def place(probe, start):        # where it was made, from here on
    at = made.find(probe, start)
    while at >= 0 and at % SAMPLE: at = made.find(probe, at + 1)
    return at

def values(start, end):         # the left side's samples
    start, end = max(start, 0), min(end, len(heard) // SAMPLE)
    return [v[0] for v in struct.iter_unpack('<hh', heard[start * SAMPLE:end * SAMPLE])]
def ending(at):
    v = values(at - 1, at + RATE // 100)
    return max([abs(b - a) for a, b in zip(v, v[1:])], default=0)
def beginning(at):
    before = values(at - RATE // 20, at + PROBE)
    while len(before) > 1 and not (before[-1] and not any(before[-9:-1])): before.pop()
    return abs(before[-1])

at = past = 0
while at + PROBE * SAMPLE <= len(heard):
    probe = heard[at:at + PROBE * SAMPLE]
    start = place(probe, past) if len(set(probe)) > 8 else -1
    if start < 0: at += PROBE * SAMPLE; continue
    n, step = 0, 1 << 16
    while step >= SAMPLE:       # how far they go on alike
        if at + n + step <= len(heard) and start + n + step <= len(made) and \
           heard[at + n:at + n + step] == made[start + n:start + n + step]: n += step
        else: step //= 2
    if n >= RATE // 10 * SAMPLE:
        print(*(round(v / SAMPLE / RATE * 1000) for v in (at, start, n)),
            ending((at + n) // SAMPLE), beginning(at // SAMPLE))
        past = start + n
    at += max(n, PROBE * SAMPLE)
