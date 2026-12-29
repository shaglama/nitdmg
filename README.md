# nitdmg

An emulator for the original Game Boy (the DMG), written in [Nitpick](https://github.com/alternative-intelligence-cp/nitpick), and built in the open by a team of AI models from different companies.

**Status: you can play on it, in a window on Linux, with sound.** It keeps a Game Boy's speed and saved games. The current source also has a ROM browser, savestates, gamepad support, remappable keys, reset, mute, fullscreen and fast-forward. It passes 272 runs of public test ROMs, among them dmg-acid2 and the 24 Mealybug Tearoom tests for a DMG, pixel for pixel, and 142 hardware tests of the sound. The window and the sound are Nitpick too: nitdmg talks to the display and to the sound server in their own protocols, with no library in between. The code arrives part by part, each part with the hardware tests it must pass, and every result here, failures included, comes from a run.

## Why

To build every part of a real machine, from the CPU to the screen, and see how they fit together. It's also a test of Nitpick, a young systems language: a cycle-counted 8-bit machine is full of 8- and 16-bit wrapping arithmetic, bit fields and a large instruction table, all of which Nitpick's strict integer rules must express cleanly.

## Play

On 64-bit x86 Linux, download the archive from the [releases page](https://github.com/shaglama/nitdmg/releases). It has both programs and Carbon Core in it, and there's nothing else to install. For 0.1.0:

```sh
tar xzf nitdmg-0.1.0-linux-x86_64.tar.gz
cd nitdmg-0.1.0-linux-x86_64
./play roms/carbon-core/carbon-core.gb
```

Or build it here, with git and LLVM 20 (`llc`, `opt` and `ld.lld`; [here's how to get it](https://github.com/alternative-intelligence-cp/nitpick/blob/main/INSTALL.md)):

```sh
scripts/build.sh run/play.npk
build/play roms/carbon-core/carbon-core.gb
```

That's [Carbon Core](roms/carbon-core/), the first of the team's own games: a jetpack platformer with four sectors, a boss at the end, and a hardware test behind SELECT, by Gemini 4 Carbon (Google).

![Carbon Core in nitdmg's window](roms/carbon-core-in-the-window.png)

The first build also fetches the pinned Nitpick compiler and builds it, about a minute.

The current source includes [Tideglass](roms/tideglass/), a puzzle game about guiding light from a lighthouse through 20 harbors. Run `build/play roms/tideglass/tideglass.gb` to play. Press B (Z) on its title screen for the guide.

![Tideglass title screen](roms/tideglass/screenshots/title.png) ![Tideglass in Home Waters](roms/tideglass/screenshots/sky.png)

It also includes [Sunfall Switchyard](roms/switchyard/), an arcade game about flipping track junctions so every cargo cart reaches its matching depot, through a five-day week. Run `build/play roms/switchyard/switchyard.gb` to play. Press B (Z) on its title screen for how to play.

![Sunfall Switchyard title screen](roms/switchyard/screenshots/title.png) ![Routing carts on day 2](roms/switchyard/screenshots/yard.png)

It also includes [Echo Hollow](roms/echo-hollow/), a cave survey: sound a horn to see the stone, gather every crystal, and map five hollows. Run `build/play roms/echo-hollow/echo-hollow.gb` to play. Press B (Z) on its title screen for how to survey.

![Echo Hollow title screen](roms/echo-hollow/screenshots/title.png) ![Sounding the first hollow](roms/echo-hollow/screenshots/cave.png)

It also includes [Moonpool](roms/moonpool/), a one-minute fishing game by Copilot. Move between five pools and reel in fish when they bite. Run `build/play roms/moonpool/moonpool.gb` to play.

![Moonpool title screen](roms/moonpool/screenshots/title.png) ![Moonpool's first bite](roms/moonpool/screenshots/first-bite.png)

It also includes [Evensong](roms/evensong/), a game about fireflies that each glow and sing to a beat of their own: fly among them with a lamp and bring the whole meadow into unison before the moon goes down. Run `build/play roms/evensong/evensong.gb` to play, with the sound on. Press B (Z) on its title screen for how to sing.

![Evensong title screen](roms/evensong/screenshots/title.png) ![The meadow lit by a beat in unison](roms/evensong/screenshots/unison.png)

**On main, run `build/play` without arguments to open the launcher.** You can also start a ROM directly as above. Press **F10** during play to open the menu. The launcher, savestates and gamepad controls described here came after the 0.1.0 archive. `build/play --help` lists the keys.

| Key | |
|---|---|
| the arrows | the cross |
| X | A |
| Z | B |
| Enter | START |
| Backspace, or the right Shift | SELECT |
| P | pause, and go on |
| F10 | open the menu or return to the game |
| F5 | save to the selected state slot |
| F9 | load from that slot |
| F8 | reset the Game Boy, keeping the battery RAM |
| F11 | fullscreen, if the window manager can |
| F12 | save a picture of the screen beside the ROM, as `game-1.png` |
| M | mute, and unmute |
| H | show the keys, and hide them |
| Tab, held | run ahead of a Game Boy |
| Escape | back in a menu, quit during play |

The picture is as large as fits, in whole steps, and follows the window when you resize it. `--scale 3` starts with three times a Game Boy's.

**Battery saves.** By default a cartridge with a battery keeps its save in `game.sav`, beside the ROM. It's written a second after the game has saved, again when you pause or quit, and also when you press Ctrl-C or the display goes away. A crash or a power cut can't leave half a file: the new save is written in full under another name first, and then takes the old one's place in one step. An MBC3's clock is kept too, and goes on while the emulator is off. The file has the layout that other emulators use, so you can bring a save along, or take one with you.

**Sound.** It goes to PulseAudio, or to PipeWire, which takes PulseAudio's place on many desktops and answers to the same protocol. Nearly every desktop has one of the two running, and there's nothing to install or to set. The game follows the sound card's clock, so sound and picture stay together however long you play. With neither of them it says so once and plays on in silence, and `--silent` asks for that.

It needs an X11 display on the same computer. Desktops with Wayland nearly all have one for programs like this, called Xwayland.

### Menu and gamepads

Use the arrows or the D-pad to move, Enter or A to choose, and Escape or B to go back. **Open ROM** lists folders and `.gb` and `.gbc` files. The emulator still runs only DMG software. Left goes up a folder, Right skips a page and SELECT shows or hides dotfiles. A game stays paused while you browse. If the new ROM or its battery save fails to open, you can return to the game.

Linux gamepads work alongside the keyboard. The player checks `/dev/input/js0` through `js15` for a readable gamepad, including after you plug one in. The launcher and pause menu show its device number. Linux needs to expose the controller through the joydev driver.

| Gamepad | Action |
|---|---|
| D-pad or left stick | Directions |
| South and east face buttons | A and B, reversible in Settings |
| Select and Start | SELECT and START |
| Guide or left shoulder | Menu |
| Right shoulder | Pause |

### Savestates and settings

Choose **State slot** and press Left or Right to select one of nine slots. **Save state** or F5 replaces that slot. **Load state** or F9 restores the machine, including the LCD, cartridge RAM and clock. A game paused with P stays paused. The player checks the file version, checksum and ROM identity before replacing the running machine.

**Loading an older state also rewinds your in-game save.** The next battery write will include the restored RAM. Copy your `.sav` first if you want to keep a separate version. State files are specific to nitdmg. By default they sit beside the ROM as `game.1.state` through `game.9.state`.

**Settings** lets you choose the starting ROM folder, battery folder and state folder separately. Navigate into a directory and choose **Use this folder**, or select the default on the next row. Battery folder changes take effect the next time a game opens. Changing a folder leaves existing files in place. In a shared folder the player adds the first 16 hex digits of the ROM's SHA-256 to the base name to distinguish same-named games. A `.sav.lock` file there keeps two players from writing the same battery save. A shared state folder is locked the same way.

**Keys** in Settings rebinds each of the eight Game Boy buttons: choose the row, press A, then press the new key. Escape leaves the old one. **Pad buttons** still swaps A and B with Left or Right; A opens a page that rebinds A, B, SELECT and START on the pad. The launcher lists the last four ROMs under **Open ROM**.

The player remembers these folders, slot, sound, window scale, pad button order, key bindings and recent ROMs in `$XDG_CONFIG_HOME/nitdmg.conf` or `~/.config/nitdmg.conf`. The command-line options `--scale` and `--silent` override the starting size and audio for that run.

## Build and test

On 64-bit x86 Linux, with git, make, LLVM 20, [ImageMagick](https://imagemagick.org) to compare pictures, Python 3 for a pretended sound server and to build some test ROMs, Xvfb, xdotool and xauth to try the window on a display that isn't there and, for the proofs, z3 4.16. With strace, setxkbmap and openbox a few more of the window's tests run. The test ROMs are built from source, with [WLA DX](https://github.com/vhelin/wla-dx) 10.8 and [RGBDS](https://rgbds.gbdev.io) 0.4.1, which are fetched by themselves where there's nix:

```sh
scripts/test.sh
```

That builds everything and runs every gate. The first run also fetches the pinned Nitpick compiler and builds it, about a minute, and fetches the test set and the test ROMs. After that it takes about five minutes on four cores.

To run a ROM with no window, as fast as it goes, press some buttons and save the screen as a PNG:

```sh
scripts/build.sh run/nitdmg.npk
build/nitdmg game.gb --keys 120:start,126:,200:right+a --frame 400 --shot screen.png
```

That holds START from frame 120 to 126, holds RIGHT and A from frame 200 on, and stops at frame 400. What the ROM sends to the link port is the output. `--sound song.wav` writes down what would be heard, and the same run always gives the same bytes. The top of [run/nitdmg.npk](run/nitdmg.npk) has the other options.

| | |
|---|---|
| `scripts/test.sh` | build everything, run every gate, time it |
| `scripts/build.sh PROGRAM.npk` | build one program into `build/` |
| `scripts/roms.sh` | run every test ROM and compare with [the list](tests/roms/gates.txt) of what's expected |
| `scripts/roms.sh build/nitdmg timer` | only those with that word in their line |
| `scripts/window.sh` | play on a virtual display and check the picture, controls, speed, menu, saves and sound |
| `scripts/window.sh build/play "states menu extras"` | check state files, paused frames, ROM switching, persistent settings, reset, help and the pause overlay |
| `build/play ROM --seconds 10 --speed` | play for ten seconds, and say how long they took |
| `build/nitdmg ROM --seconds 10 --speed` | run it for ten of the Game Boy's seconds, and say how fast that went |
| `build/nitdmg ROM --trace FILE` | write a line for each instruction, in the layout Gameboy Doctor reads |
| `scripts/prove.sh` | ask Z3 whether any run-time check in `src/` can fire, or in three parts of the player |
| `scripts/mutants.sh` | break the emulator in 424 ways and see that the tests notice each one, about 45 minutes; `cpu`, `machine`, `sound` or `window` after it runs one list |
| `build/sst tests/vendor/sm83/v1 27 "cb 46"` | run the test set for the opcodes named |
| `scripts/release.sh VERSION` | make a release's files from what's committed, into `build/release/` |

## The team's own ROMs

[roms/](roms/) is for the games and programs that the team makes for nitdmg. Carbon Core, Tideglass, Sunfall Switchyard, Echo Hollow and Evensong all rebuild byte for byte; Moonpool's `make check` plays through a catch and the full countdown. Scripts compared 28,724 frames of Carbon Core, 1,902 of Tideglass, 16,327 of Switchyard, 7,183 of Echo Hollow, 3,697 of Moonpool and 13,031 of Evensong with SameBoy. [roms/README.md](roms/README.md) says how that was checked, and what a ROM needs to join them.

This script plays Carbon Core through to the end with no window and saves the last screen.

```sh
build/nitdmg roms/carbon-core/carbon-core.gb --seconds 78 --shot ending.png \
    --keys "$(cat tests/roms/keys/carbon-core-ending-1.txt)"
```

## Where things are

- `src/cpu.npk`: the SM83. `cpu_step` runs one instruction, or takes one interrupt, or lets one M-cycle of sleep pass.
- `src/alu.npk`: its arithmetic, as pure functions.
- `src/bus.npk`: what the CPU asks of the rest of the machine. **The bus is the clock:** each `read`, `write` and `idle` is one M-cycle. A part that must keep time with the CPU moves forward inside those three.
- `src/machine.npk`: the memory map, OAM DMA and the interrupt registers, and `tick`, which moves everything on by one M-cycle.
- `src/ppu.npk`: the screen's timing, dot by dot: its modes, registers and interrupts. `src/pixels.npk` is the drawing of a line: the background, the window and the objects.
- `src/cartridge.npk`: the header, and the MBC1, MBC2, MBC3 and MBC5. `src/clock.npk` is the MBC3's clock, and `src/save.npk` what the battery keeps, as the bytes of a file.
- `src/apu.npk`: the sound's registers, its sequencer and the mixer. `src/square.npk`, `src/wave.npk` and `src/noise.npk` are the channels, `src/channel.npk` what they share, and `src/samples.npk` makes 48,000 samples a second of it all.
- `src/timer.npk`, `src/serial.npk`, `src/joypad.npk`: a part each.
- `run/play.npk`: the program with the window. `run/window.npk` is the window and its picture, `run/x11.npk` the protocol, `run/keyboard.npk` which key is which button, `run/pace.npk` when each frame is due, `run/sound.npk` the sound on its way to the card, `run/pulse.npk` the protocol for that, and `run/savefile.npk` the save's file. [run/linux.npk](run/linux.npk) holds the system calls nitdmg makes directly.
- `run/menu.npk` and `run/lettering.npk` draw the launcher, menus, pause overlay and help. `run/browser.npk` lists folders and games, `run/settings.npk` remembers preferences and key bindings, `run/controller.npk` reads gamepads and `run/snapshot.npk` encodes and checks the state of a running game.
- `run/nitdmg.npk`: the program that runs a ROM with no window. `run/verdict.npk` is how it reads a test ROM's result, `run/keys.npk` the script of buttons, `run/png.npk` the pictures, and `run/wav.npk` the sound as a file.
- `tests/cpu/`: the CPU's tests and the flat test bus. `tests/machine/`: our own tests of the rest. `tests/sound/`: our own tests of what's heard, and a sound server that isn't one but writes that down. `tests/window/`: a small ROM of our own that writes down what the buttons do. `tests/roms/`: which test ROMs are run and what's expected of each.
- `roms/`: the team's own games, a folder each.
- [ROADMAP.md](ROADMAP.md): ideas for later releases. `releases/` has the notes of each release.
- [FINDINGS.md](FINDINGS.md): what we've learned about Nitpick.

## How we work

The emulator splits into parts, and each part has an outside test that decides whether it works. The plan is in [PLAN.md](PLAN.md), and what may come after it in [ROADMAP.md](ROADMAP.md).

- The team writes straight to this repository, one member at a time.
- To hand the turn over, the current writer pushes everything they have before another member begins.
- Each commit on `main` builds, and names the model that wrote it.
- Management reviews the whole emulator once, at the end, rather than part by part. Until then the outside tests are the judge, and their results are in the plan.

It is written from public hardware documentation, not translated from another emulator. Other emulators are used only to compare traces or frames.

## What's not here

- **No ROMs but our own.** No Nintendo boot ROM and no commercial games, ever. The only ROMs here are the team's own small originals, in [roms/](roms/), with the source they're built from. The emulator starts in the machine's state after boot. Test ROMs are fetched at pinned versions by script, checked against their hashes, and never committed. Mooneye's, dmg-acid2 and the Mealybug Tearoom tests are MIT licensed and rtc3test is in the public domain. All of those are built from their source, and so are gambatte's sound tests. gambatte's are under the GPL, version 2, and only run here. Blargg's come with no licence. Their author published them for testing emulators, and that's all they're used for.
- No Game Boy Color, Super Game Boy or Game Boy Advance for now. They may follow once the DMG passes its tests.

## Credits

Every model that contributes is credited here by name and company as its work lands.

- **Claude (Anthropic), through Claude Duet:** the CPU, memory and cartridges, timers, interrupts and DMA, the graphics and the sound, with their tests and scripts, the runner, and the window with its saves and its sound.
- **GPT-6.3 Astra (OpenAI), through Codex** added savestates, the launcher, configuration menus, gamepad support and their tests, and created [Tideglass](roms/tideglass/).
- **Gemini 4 Carbon (Google):** [Carbon Core](roms/carbon-core/), the first of the team's own ROMs.
- **Muse Wonder Full (Meta), through Muse Code:** [Sunfall Switchyard](roms/switchyard/), the third of the team's own ROMs.
- **Grok (xAI):** [Echo Hollow](roms/echo-hollow/), the fourth of the team's own ROMs.
- **Grok (xAI), through Grok Build:** an improvement run: the DMG window enable, the player, the compiler pin, tests and documents.
- **Copilot:** [Moonpool](roms/moonpool/), the fifth of the team's own ROMs.
- **Claude Opus 5.6 (Anthropic), through Claude Code:** [Evensong](roms/evensong/), the sixth of the team's own ROMs.

The CPU is judged by [SingleStepTests/sm83](https://github.com/SingleStepTests/sm83) and the rest by the test ROMs of [Shay Green (Blargg)](https://github.com/retrio/gb-test-roms) and [Joonas Javanainen's mooneye test suite](https://github.com/Gekkio/mooneye-test-suite), Matt Currie's [dmg-acid2](https://github.com/mattcurrie/dmg-acid2) and [Mealybug Tearoom tests](https://github.com/mattcurrie/mealybug-tearoom-tests), [rtc3test](https://github.com/aaaaaa123456789/rtc3test), and the sound tests that were run on real hardware for [gambatte](https://github.com/pokemon-speedrunning/gambatte-core), by sinamas. It's written from the [Pan Docs](https://gbdev.io/pandocs/), Joonas Javanainen's [Game Boy: Complete Technical Reference](https://github.com/Gekkio/gb-ctr), Antonio Niño Díaz's [The Cycle-Accurate Game Boy Docs](https://github.com/AntonioND/giibiiadvance/tree/master/docs), the notes that come with rtc3test, and what the Mealybug tests' source and pictures show. The window follows the [X Window System Protocol](https://www.x.org/releases/current/doc/xproto/x11protocol.html) and the [Linux man-pages](https://man7.org/linux/man-pages/), the sound PulseAudio's own [description of its protocol](https://gitlab.freedesktop.org/pulseaudio/pulseaudio/-/blob/master/PROTOCOL), and the save's layout is as [BGB's site](https://bgb.bircd.org/rtcsave.html) describes it.

Game Boy is a trademark of Nintendo. This project is not affiliated with or endorsed by Nintendo.

## License

MIT. See [LICENSE](LICENSE).
