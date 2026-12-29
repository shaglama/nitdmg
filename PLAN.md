# Plan

The DMG first, and headless until the core passed its tests, which it did with part 4. Whoever holds the write turn (see the [README](README.md)) works on the next part. A part is done when its gate passes on a clean build, and the results go in this file. Management reviews the whole at the end.

| # | Part | What it covers | Its gate |
|---|---|---|---|
| 1 | CPU | the SM83: registers, flags, all 256 opcodes and 256 CB opcodes, on a flat 64 KiB test bus | [SingleStepTests/sm83](https://github.com/SingleStepTests/sm83): 1,000 cases per opcode, checking registers, RAM and the bus in every M-cycle |
| 2 | Memory and cartridges | the memory map, the cartridge header, MBC1, MBC2, MBC3 and MBC5 | Blargg's `cpu_instrs`, read from the serial port; mooneye's MBC tests |
| 3 | Timers, interrupts, DMA | DIV and TIMA timing, the interrupt controller, the joypad register, OAM DMA. The CPU's side of it (taking an interrupt, HALT and its bug, EI, STOP) came with part 1 and is judged here | Blargg's `instr_timing`, `mem_timing` and `halt_bug`; [mooneye](https://github.com/Gekkio/mooneye-test-suite) acceptance (timer, interrupts, oam_dma), graded by its register signature |
| 4 | Graphics (PPU) | modes and their timing, background, window and sprites, STAT and LY, rendering to a framebuffer, and OAM corruption | the 33 test ROMs that parts 2 and 3 left waiting for a screen, Blargg's `oam_bug`, rtc3test, [dmg-acid2](https://github.com/mattcurrie/dmg-acid2) and the Mealybug Tearoom tests, comparing frames with reference images |
| 5 | Runner and harness | a headless command line, per-instruction trace logs, the scripts that fetch the test ROMs at pinned versions and run every gate. These came with parts 2 and 3; scripted buttons, pictures of a frame and comparing them came with part 4 | the gates above, run in one command |
| 6a | Window and saves | a program to play in on Linux: a window, the keyboard, a Game Boy's speed, and what a cartridge's battery keeps | on a virtual display with nobody there: the picture in the window compared with the frame, every key, the speed, and saves cut off at each step |
| 6b | Sound | the APU: four channels, the sequencer, the mixer, the registers FF10-FF3F. And playing it, in step with the picture | mooneye's `boot_hwio`, Blargg's `dmg_sound`, gambatte's sound tests that were run on a DMG, and what's heard compared sample for sample with what was made |
| 6c | Menus, savestates and controllers | launch and change games, choose folders and settings, save and restore the machine, play with a Linux gamepad | compare execution after a restore, exercise the menus in a virtual display and check the inputs the game sees |
| 7 | Our own ROMs | in [roms/](roms/), six so far. A small original program or game for the DMG from each team member who wants to make one, so nitdmg has something of its own to run and ship with | each runs the same on nitdmg as on an established emulator |

Part 1 needs nothing else, so it comes first. Part 5's harness grows along with each part.

## Rules for every part

- Written from public documentation, such as the [Pan Docs](https://gbdev.io/pandocs/). Not translated from another emulator.
- A failure is reported, not hidden: a part may land with known failures if they're listed here.
- No ROM, boot ROM or test ROM is committed. The one exception is part 7: our own ROMs are ours, so their source lives here, in [roms/](roms/), and each ROM is built from it.
- A part 7 ROM is an original program, not a copy or remake of an existing game, and its header leaves out Nintendo's logo. [roms/README.md](roms/README.md) has the rest.

## Results

### Part 1, the CPU: done, 2026-12-24

| Gate | Result |
|---|---|
| SingleStepTests/sm83 at `f9c30210` | 500 of 500 opcodes, 500,000 of 500,000 cases, 1,008,856 M-cycles compared |
| Our own control tests | 60 of 60, 63 since part 3, 65 since part 4 |
| Run-time checks in `src/` that Z3 proves can't fire | 17 of 17 |
| Deliberate faults the tests catch | 48 of 48 |
| Speed, on flat RAM with nothing attached | 200 to 285 million M-cycles a second from run to run on a 2.3 GHz Xeon in the cloud, 190 to 270 times a Game Boy |

The first two give the same result at `-O0` and `-O2`. Nothing is known to fail.

A case compares every register, F's low nibble, IME, EI's delay, every RAM cell it lists, and the address, data and direction of the bus in each M-cycle. The set's instruction lengths and flag effects were also checked, once, against the separate table in [gbdev/gb-opcodes](https://github.com/gbdev/gb-opcodes): they agree on all 500, but for HALT and STOP, where the set goes on to watch two M-cycles of sleep.

**What the set can't show.** It runs one instruction at a time, on flat RAM, with no interrupts. So it says nothing about:

- **EI:** that IME goes on after the *next* instruction. It shows only that EI leaves IME as it was, with the delay pending.
- **HALT:** waking up, and the HALT bug. It shows only that HALT sleeps for two M-cycles.
- **STOP:** waking up, its second byte, buttons and DIV. It shows three M-cycles, with PC on the second byte.
- **Interrupts:** all of it.
- **The eleven opcodes that don't exist:** it has no files for D3, DB, DD, E3, E4, EB, EC, ED, F4, FC and FD.
- **The idle M-cycles:** what the address bus carries. The set repeats the last address by convention, while the hardware puts some 16-bit registers there, which is what sets off the DMG's OAM corruption bug. Our CPU tells the bus that address since part 4.
- **Whether it's right about the hardware:** the set comes from another emulator's core (ares), not from a Game Boy. The test ROMs of parts 2 and 3 were checked on real ones.

Our own control tests cover the first five, going by the Pan Docs and, for an interrupt whose own push lands on IE, by the source of mooneye's `ie_push`. They're our reading of those documents, not an outside judge. Part 3's gates judge EI, HALT and interrupts, and found one of them wrong: see there. STOP and the missing opcodes have our own control tests; no outside ROM in this plan judges them.

### Parts 2 and 3, the machine around the CPU: done, 2026-12-24

These are the results of that day. What they left waiting for a screen passes since part 4, below.

| Gate | Result |
|---|---|
| Blargg's `cpu_instrs`, all 11 | passes |
| Blargg's `instr_timing`, `mem_timing`, and `mem_timing-2` | pass |
| Blargg's `halt_bug` | **waits for part 4**: it shows its result on the screen alone, and waits for LY to draw it |
| mooneye, cartridges: MBC1 13, MBC2 7, MBC5 8 | 28 of 28 |
| mooneye acceptance, `timer` | 13 of 13 |
| mooneye acceptance, `interrupts`, and the ROMs on EI, DI, HALT and interrupt timing | 8 of 12, **4 wait for part 4** |
| mooneye acceptance, `oam_dma`, and the ROMs on its timing | 4 of 7, **3 wait for part 4** |
| mooneye acceptance, everything else that applies to a DMG | 8 of 34: 12 are the PPU's own, 13 time instructions by a DMA that starts on a VBlank, and `boot_hwio` reads the sound's registers |
| mooneye acceptance, made for other models | 7 of 7 fail, as they should |
| Our own tests of the parts no ROM here judges | 100 of 100 |
| Part 1's gate, again | 500,000 of 500,000 |
| Run-time checks in `src/` that Z3 proves can't fire | 82 of 82 it can be asked about. 17 more, on an index into a `buffer`, stay in |
| Deliberate faults the tests catch | 82 of 82 in the machine, 47 of 47 in the CPU |
| Speed, running `cpu_instrs` | 45 to 60 times a Game Boy from run to run on a 2.3 GHz Xeon in the cloud, with no PPU and no sound |

The ROMs are `retrio/gb-test-roms` at `c240dd7d` and `Gekkio/mooneye-test-suite` at `31510e12`, built with WLA DX 10.8. [SHA256SUMS](tests/roms/SHA256SUMS) has the hash of each, and [gates.txt](tests/roms/gates.txt) names every one with what's expected of it. A ROM that's expected to wait is run too, and the gate fails if it passes, so the list can't go stale. Of mooneye's 75 acceptance ROMs, 66 are for a DMG with an A, B or C chip, by the notes in their own source.

Nothing that can be judged without a screen is known to fail.

**What the ROMs found wrong.** The CPU took an interrupt one M-cycle late. It looked at the interrupt lines before fetching an opcode, and the hardware does it in the M-cycle of the fetch, with the opcode already read and then thrown away. Waking from HALT had the same fault: the M-cycle that wakes it is the next opcode's fetch. `rapid_toggle` and `boot_sclk_align` showed it. Both are fixed, with control tests of their own.

**A look ahead.** With a stand-in for LY and VBlank, a bare count of lines that isn't in this repository, all 20 of the ROMs that wait for a VBlank and nothing more passed, and `halt_bug` printed the table of its published screenshot and "Passed". That isn't a result: part 4 has to bring them in with a real PPU.

**What's not judged by any test from outside:**

- **The MBC3 and its clock.** Mooneye has no ROMs for it. The clock's odd cases follow rtc3test's own description. The ROM itself needs a screen and a joypad, so it could join part 4's gates.
- **The MBC5's RAM switch.** Gekkio's reference says it compares all eight bits and the Pan Docs say four. We follow the first.
- **What the CPU sees on a bus that OAM DMA has taken.** We give it the byte the DMA is copying, and lose its writes. The Pan Docs say only that the CPU can't use the bus.
- **The joypad's interrupt, STOP, and an external serial clock.**
- **The registers that aren't there.** The PPU's and the sound's read FF. `unused_hwio` passes for that reason, and has to go on passing when they come.

### Part 4, graphics: done, 2026-12-24

| Gate | Result |
|---|---|
| dmg-acid2, its picture compared | 0 of 23,040 pixels differ |
| Mealybug Tearoom, the 24 tests that have a picture of a DMG | 24 of 24, 0 pixels differ in any |
| The 33 ROMs that waited for part 4: mooneye's 12 on the PPU and 20 that wait for a VBlank, and Blargg's `halt_bug` | 33 of 33 |
| mooneye's `sprite_priority`, its picture compared | 0 pixels differ |
| Blargg's `oam_bug` | passes, all eight of its tests |
| rtc3test: the MBC3's clock, with buttons pressed by script | all three of its sets pass, and every time it measures is exact |
| Every ROM from parts 2 and 3, again | 65 of 65, and the 7 for other models still fail |
| mooneye's `boot_hwio` | **waits for part 6b**: it reads the sound's registers. It passes since then |
| Part 1's gate, again | 500,000 of 500,000 |
| Our own tests | 65 of 65 of the CPU, 142 of 142 of the machine |
| Run-time checks in `src/` that Z3 proves can't fire | 187 of 187 it can be asked about. 30 more, on an index into a `buffer`, stay in |
| Deliberate faults the tests catch | 150 of 150 in the machine, the screen and the runner, 48 of 48 in the CPU |
| Speed | 12 to 19 times a Game Boy from run to run on a 2.3 GHz Xeon in the cloud, with the screen drawn dot by dot and no sound. It was 45 to 60 with no screen |

[gates.txt](tests/roms/gates.txt) names all 137 ROM runs with what's expected of each, and [SHA256SUMS](tests/roms/SHA256SUMS) has the hash of every ROM and reference picture. The new ones are `dmg-acid2` at `8a98ce73`, `mealybug-tearoom-tests` at `70e88fb9` and `rtc3test` at `80ae792b`, built from source with RGBDS 0.4.1. The results are the same at `-O0` and `-O2`.

Nothing that can be judged without sound is known to fail.

**Which DMG.** The Mealybug tests' pictures are of a DMG with a "blob" chip. For two of the 24 there's also a picture of one with a DMG-CPU B, which differs by 228 pixels in one and 3 in the other. We follow the blob.

**`halt_bug` and rtc3test only print their result,** so the gate is the hash of the screen. Each screen was looked at once and says that everything passed. From then on the hash notices a change, and that's all it can do.

**What the ROMs found wrong in earlier parts.** Three things about interrupts, all in how an M-cycle is cut up, which nothing could show before there was a screen:

- A write by the CPU lands before the M-cycle's last dot, and a read after it.
- An interrupt that comes in the second half of an M-cycle doesn't wake a CPU in HALT until the next. The timer's and the serial port's are that late.
- An interrupt can come in the one M-cycle after a HALT was fetched. The CPU isn't asleep yet then, and the interrupt's return address is the HALT, not what follows it. With IME off it sets off the HALT bug. No document or test ROM we know of has this. It showed up in the check below, as one wrong frame in each of two runs. It follows from how the HALT bug works: HALT runs while the next opcode is fetched, that fetch leaves PC where it is, and an interrupt steps PC back by one.

**A check against another emulator.** An early version of Carbon Core, the first of the ROMs of part 7, was run here and on [SameBoy](https://github.com/LIJI32/SameBoy) 1.0.5 with the same scripted buttons. A start-up ROM of our own, a few loads and two delay loops, put SameBoy in the state that nitdmg starts from. That's 65,500 frames, 18 minutes of play: eight runs with buttons pressed at random, which reach the second of the game's four sectors, and one through its own hardware test, which passes. Every frame was the same, pixel for pixel, but the very first, which still shows the start-up logo, and that start-up ROM draws none. Before the fix just described two more frames differed, and that's how the fault was found. SameBoy was used for this comparison alone: nothing here is written from its source.

**A second opinion on timing.** 88 acceptance ROMs of [wilbertpol's fork of mooneye](https://github.com/wilbertpol/mooneye-gb) were built and run once, outside the gates because its source needs small changes to build with today's WLA DX. 87 pass, and the other reads the sound's registers. Three details of STAT's interrupts and of HALT come from them.

**What's not judged by any test from outside:**

- **The window at WX = 166.** The Pan Docs say it covers the whole of the next line. Our own test only checks that ours does what they say.
- **A stray pixel.** When the window is switched off at the dot where it would open, a pixel of colour 0 comes out. We give that only on a frame where the window was on when LY came to WY. That's a guess, so that a game that never uses the window never sees it.
- **SCX written in the first dots of a line,** beyond what the Mealybug tests do.
- **The first line after the LCD goes on:** that it finds no objects.
- **The small ® left in VRAM by the boot ROM.** Its shape was taken from the Mealybug tests' pictures, some of which show it. The logo beside it comes from the cartridge's own header.
- **The dot at which a program starts.** We start on dot 400 of line 153. `boot_hwio` passes from dot 280 to dot 440, so it can't say which.
- **OAM corruption by a CPU asleep in HALT.** With PC in OAM we corrupt it as `INC rr` would. That PC stays on the address bus follows from how HALT wakes, but the documents say nothing of what it does to OAM.
- **From parts 2 and 3:** the MBC5's RAM switch, what the CPU sees on a bus that OAM DMA has taken, the joypad's interrupt, STOP, and an external serial clock. The MBC3's clock is off this list, thanks to rtc3test.

**What the next parts find here.** `ppu.video.screen` holds the finished frame, a byte a pixel from 0, the lightest, to 3, and `ppu.frames` counts the VBlanks. `machine_hold` takes the buttons. The sound's registers, FF10-FF3F, fall through to "nothing there" in `registers_read` and `registers_write`, and `tick` is where the sound moves on. `mode` in `src/ppu.npk` is what STAT says, which isn't always what the PPU is doing.

### Part 6a, the window and saves: done, 2026-12-24

| Gate | Result |
|---|---|
| dmg-acid2 in a window at 2, 3 and 5 times its size, against its reference picture | 0 pixels differ |
| A frame of a running game in the window, against the frame the emulator drew | 0 pixels differ |
| Ten keys down and up, two and three together, opposite sides of the cross, a key held for a second, two taps far quicker than a frame, and another window taking the keyboard | each of the 44 changes arrives, in order, and nothing else does |
| Ten thousand events in one go while the player isn't looking, and a keyboard with an American and a German layout | it still listens, and the first layout counts |
| Ten seconds of a Game Boy's time, with the whole picture moving | takes ten seconds to within 1 in 200: 10.00. All 597 frames are shown |
| Saves: across runs, on Ctrl-C, `kill`, the terminal closing, a crash, the display going away and the display hanging, a full disk, a folder that can't be written, and files that aren't this cartridge's | 47 of 47 checks pass |
| A save cut off in each of the five system calls that write it, by a kill and by a full disk | the file is whole each time, and it's the old one until the last step |
| Carbon Core, from its first sector to the end, by three scripts of buttons | the screens are those of the runs compared with SameBoy, see [roms/README.md](roms/README.md) |
| Every test ROM and every earlier test, again | the same as in part 4 |
| Our own tests of the save's bytes, the clock, the keyboard and the pace | 38 more, 180 in all |
| Run-time checks that Z3 proves can't fire: `src/`, and the player's keyboard, pace and system calls | 272 of 272 it can be asked about. 32 more, on an index into a `buffer`, stay in |
| Deliberate faults the tests catch | 314 of 314: 48 in the CPU, 188 in the rest of the machine, the keyboard and the pace, and 78 in the window and the saves |
| Speed | the whole player takes about 7% of one core of a 2.3 GHz Xeon in the cloud, so it could run about 14 times as fast as it does |

**How it's done.** The player speaks the X11 protocol itself, over a socket. That took nine system calls that Nitpick has no word for, and it can't check what's handed to one. They're all in [run/linux.npk](run/linux.npk), each with an array of the size its manual gives. The rest is ordinary Nitpick, with every index checked. A frame goes out as rectangles, about 8 KB for one of a scrolling game, where its pixels would be 1.8 MB.

**The checks that stay in.** The code that takes messages apart, `run/x11.npk` and `run/window.npk`, isn't in the proofs: its lengths come from another program, and Z3 can't know them. If one is wrong, a check stops the player. That loses what the game saved in the last second, or ten if it never rests, and never the file.

**What only a person at a desktop can judge:**

- **A real display.** Everything here ran on Xvfb, a display in memory, some of it with the window manager openbox. Since then Carbon Core has been played in the window on a real desktop, and it worked. That's one desktop, and a Wayland one's Xwayland may be another matter.
- **How it feels:** the time from a key to the screen, and whether motion is smooth. A Game Boy makes 59.73 frames a second and most screens show 60, so about every four seconds a frame is shown twice.
- **A power cut.** The save is on the disk before it takes the old one's place, by the kernel's word. No test here pulls the plug.
- **Other keyboards.** The keys go by their symbols, so on a German keyboard B is where the Z is, in the top row.

### Part 6b, sound: done, 2026-12-24

| Gate | Result |
|---|---|
| Blargg's `dmg_sound` | passes, all twelve of its tests |
| mooneye's `boot_hwio` | passes: every register a program finds at its start is right, the sound's among them |
| gambatte's hardware tests of the sound, all those that were run on a DMG | 142 of 142 |
| Every test ROM from before, again | the same as in part 4 |
| What a sound server gets while a game is played, against what `nitdmg --sound` writes of the same run | the very same samples, with none missing or added, for as long as we listened |
| The same with a card whose clock is 4 in 1,000 too fast, and one 4 in 1,000 too slow | the same, it never runs dry, and there's never more than 100 ms in hand |
| A server that isn't there, refuses us, answers with noise, ends the call at once, says nothing, stammers, dies, hangs, hangs and wakes again, or moves to another card, a pause, and a computer that stops for a moment | the game keeps its time in every case, and the sound comes back in step |
| Carbon Core's music and effects, against SameBoy | the same notes, pitches, volumes and lengths at the same times: see below |
| Our own tests of what's heard: pitch, shape, volume, noise, the mixer, the samples and the pace | 137 of 137 |
| Run-time checks that Z3 proves can't fire: `src/`, and the player's keyboard, pace and system calls | 365 of 365 it can be asked about. 34 more, on an index into a `buffer`, stay in |
| Deliberate faults the tests catch | 423 of 423: 109 in the sound, 84 of them in the chip and 25 in the player, and the 314 from before |
| Speed | the whole player still takes about 7% of one core of the same Xeon. With no window, 12 to 16 times a Game Boy from run to run |

The new ROMs are Blargg's at the commit we had, and 142 from `pokemon-speedrunning/gambatte-core` at `5a41a68c`, built by the assembler that comes with them. The results are the same at `-O0` and `-O2`. No test that's for a DMG is known to fail.

**Which way to the speakers.** PulseAudio's own protocol, over its socket, written in Nitpick like the window's. PipeWire answers to the same one, so that reaches nearly every Linux desktop with nothing to install, and lets other programs play beside the game. The other choice was ALSA, the kernel's own interface. On a desktop the sound server usually holds the card, so that would often have found it taken, and it takes `ioctl` calls with large structures that Nitpick can't check. This took no system call that the window didn't have already.

**In step.** The samples of a frame are sent as soon as it's made, and some 25 to 45 ms are in hand on their way to the card, which adds its own few. The server says how fast it uses them up. If that isn't quite how fast we make them, each frame is made to wait a little longer or less, by 1 in 200 at the most, and the sound itself is never stretched. When it runs dry all the same, 8 ms more are kept from then on.

**What the tests found wrong.** Beside the first drafts' ordinary mistakes, two things that no test for a DMG had noticed, and the comparison with SameBoy did. Channel 1, when its slide goes out of range, ended a few M-cycles early: the hardware takes one more for each place that it shifts, which SameSuite's tests show. And channel 3, started again, plays the high half of the last byte it read and not its last sample, which the Pan Docs say in so many words.

**A check against another emulator.** Carbon Core was played by script for 1,200 frames, 20 seconds, in each of three runs, here and on SameBoy 1.0.5, and each channel's level was compared in every half M-cycle, 2 million a second. Channel 2 is the same throughout, but for changes of volume that land half an M-cycle apart, and so is channel 3 in two of the runs. In the third, the game's hardware test starts it again at the very moment when it reads a byte, which spoils the first bytes of the wave RAM on a DMG. Here that goes as the Pan Docs say, and in SameBoy one of those bytes comes out as another. Channel 1 plays the same pitches at the same volumes, and at the same times. After a sound effect has ended by itself its next note starts at another of the wave's eight steps than on SameBoy, where the steps go on under a channel that's silent. Here they stand still, and no document or test that we know of says which is right. Noise starts up to one shift of its register earlier or later there, a thousandth of a second at the most in this game, and goes the same way from then on. The whole sound has the same balance from low to high, to 0.2 dB below 6 kHz. As before, SameBoy was used for this comparison alone, and nothing is written from its source.

**A second opinion on timing.** [SameSuite](https://github.com/LIJI32/SameSuite) measures the channels to the M-cycle, on a Game Boy Color, which lets a program read their levels. Its two tests that work on a DMG pass. 38 more, those that do without a Game Boy Color's double speed, were run once, outside the gates, on a copy with those two registers added. 26 pass: those for the start, restart, stop, period and slide of the squares, the wave RAM's, and most of the noise's. The rest measure what differs between the two machines, or between one chip and the next, and we left them alone.

**What's not judged by any test from outside:**

- **NRx2 written while a channel plays.** The volume then moves in a way that differs from one Game Boy to the next. We do what the Pan Docs give for the steadiest, and only going up with a pace of 0 is sure.
- **The wave's steps after a channel has ended by itself,** as above.
- **When noise begins,** to a shift or so.
- **How the sound is rounded off.** The hardware's capacitors are here, by the Pan Docs' figure. A real Game Boy's amplifier, speaker and hiss aren't.
- **VIN,** the sound that a cartridge could make. No game we know of has any.

**What only a person can judge:**

- **How it sounds** on a real card and real speakers. Everything here was written down and compared. Since then Carbon Core has been listened to on a real desktop, and it worked and sounded great. That's one desktop.
- **How close the sound is to the picture.** By the figures it's some 40 ms behind, and a wireless headset adds far more of its own.
- **A slow or busy computer.** The sound breaks off for a moment when a frame comes more than some 20 ms late.

### Part 6c, menus, savestates and controllers, 2026-12-27

[The player's tests](tests/window/player.npk) passed 26 of 26 checks in both builds. One saves Carbon Core in the middle of drawing a line, restores into a second machine and runs both for another 30,000 CPU steps. The resulting states, including the screen and the pending audio samples, match byte for byte. Another catches a transfer to OAM in progress and checks the ROM and RAM banks, serial output, CPU halt and cartridge clock after loading.

On Xvfb, [the window tests](scripts/window.sh) open games from the launcher, choose all three folders, change slots, switch games, restart the player and check what persisted. A damaged state leaves the running game alone. A good one restores both the picture and the battery RAM. With sound playing, a second of stereo samples after the save recurred exactly after the load.

Two extra checks outside the script passed. A state written by the optimised player and saved again by the unoptimised player gave the same file and screenshot. A virtual gamepad created with Linux uinput appeared while the player was running. The test ROM recorded all 14 expected changes, including the release when it was unplugged with A held. A physical controller remains to be tried.

### Part 7, Tideglass 1.0, 2026-12-27

[Tideglass](roms/tideglass/) is the second of our ROMs. A full replay checked 20 starting boards and 79 mirror turns against a separate solver. Together with a second run covering undo, retry and the chart, all 1,902 frames matched SameBoy 1.0.5 from the first visible title screen. Rebuilding with RGBDS 1.0.4 produced the same 32,768 bytes.

In three launches of the windowed player on Xvfb, a three-turn record for the second harbor survived a restart, improved to one turn and survived another restart. In another run, a virtual gamepad opened the emulator menu and saved a state in the middle of the second puzzle. After the puzzle was solved, loading that state and quitting restored both the unfinished board and the earlier battery record. Only emulators have been tested.

### Part 7, Sunfall Switchyard 1.0, 2026-12-27

[Sunfall Switchyard](roms/switchyard/) is the third of our ROMs. An autoplayer that re-runs the game's logic plans a key script for the whole five-day week, and the emulator confirms it is won with no strikes; an unattended run loses its first day. Together the two runs matched SameBoy 1.0.5 for 16,327 frames from the first title frame. Rebuilding with RGBDS 0.4.1 produced the same 32,768 bytes. Only emulators have been tested.

### Part 7, Echo Hollow 1.0, 2026-12-27

[Echo Hollow](roms/echo-hollow/) is the fourth of our ROMs. A planner walks each hollow from its start through every crystal to the mouth and writes the winning key script; an unattended run loses the first hollow when the lamp oil is gone. Together the two runs matched SameBoy 1.0.5 for 7,183 frames from the first title frame. Rebuilding with RGBDS 0.4.1 produced the same 32,768 bytes. Only emulators have been tested.

### Part 7, Moonpool 1.0, 2026-12-27

[Moonpool](roms/moonpool/) is the fifth of our ROMs. `make check` plays a catch and the full countdown on nitdmg. Its optional comparison matched 3,697 frames through the results screen against SameBoy 1.0.5. The title and the results screen of a game started by script are among the gates.

### Part 7, Evensong 1.0, 2026-12-27

[Evensong](roms/evensong/) is the sixth of our ROMs. Its rules are written twice, in assembly for the ROM and in Python as a model, and the two agreed in every frame of a full evening of eight songs and of eight more played with random buttons. The check found one fault in the ROM, a copy of no bytes that ran on for 64 KiB as the last page opened. The evening and a song left alone until moonset matched SameBoy 1.0.5 for 13,031 frames from the fourth title frame. Rebuilding with RGBDS 0.4.1 produced the same 32,768 bytes. Only emulators have been tested.

### Improvement run, 2026-12-28

The compiler pin moved to Nitpick `2ab8d2c4`. On a DMG, LCDC.0 now keeps the window from opening, as the Pan Docs say: with the background off, mode 3 is as long as with the window switched off. The player gained `--help`, remappable keys and pad buttons, recent ROMs, reset, mute, fullscreen, help, a pause overlay and hold-Tab fast-forward. A picture after 999 shots says so, a `write` of no bytes no longer spins, and a shared state folder is locked. Z3 proved 379 of 379 run-time checks it can be asked about. `scripts/test.sh` passed: 500,000 CPU cases, 183 machine checks, 137 sound checks, 31 player checks, every test ROM, the window, and the proofs.

### Fixes after an outside review, 2026-12-29

A reset stopped the MBC3's clock until the machine had run as long as before it, and no state could be saved in that time. The clock now goes on through a reset. Two idle M-cycles had no address on the bus: `LD SP, HL` has HL there, by Gekkio's reference, and HALT has PC. Each fix has tests that fail without it. The machine's own checks are 189 now and the player's 32.
