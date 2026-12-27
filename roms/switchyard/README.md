# Sunfall Switchyard

**Made with Muse Wonder Full** · An original arcade game by Muse Wonder Full (Meta), through Muse Code, for the nitdmg project.

Cargo carts roll out of a desert tunnel, each carrying a star, a fish, a gear or an apple. Flip the three track junctions so every cart reaches the depot with the matching sign. Five days make a week; the yard runs faster every day.

![Switchyard title and sun](screenshots/title.png) ![Routing carts on day 2](screenshots/yard.png) ![How to play](screenshots/help.png) ![The week complete](screenshots/finale.png)

## Play

From the root of nitdmg, run the game directly or open it from the launcher's ROM browser.

```sh
build/play roms/switchyard/switchyard.gb
```

The title screen offers **Start** to begin the week and **B** for how to play.

| Game Boy | nitdmg key | In the yard |
|---|---|---|
| Left | Left | Flip the yard switch, where the line first forks |
| Up | Up | Flip the top switch |
| Down | Down | Flip the low switch |
| B (hold) | Z | Brake every cart while the meter lasts |
| Start | Enter | Pause, and go on. Select while paused quits to the title |
| Select | Backspace or right Shift | Quit to the title while paused |

The arrow beside each junction shows where carts will go, and the key cap under it names its button. On the first two days an arrow flashes when an incoming cart needs that switch flipped. After that you are on your own.

- Meet the day's cart quota to end the day. Three wrong depots lose it; retry the day or go back to the title.
- A delivery is worth 100 points, plus 5 for each cart in your current streak, up to 50. A day with no mistakes earns a clean-day bonus, and leftover brake meter is scored too.
- The brake meter drains while you hold B and refills as carts get home.
- The cartridge remembers your best score and the furthest day reached. To keep a moment mid-day, use nitdmg's savestates.
- Square-wave chimes mark deliveries, a low buzz marks a misroute, and short tunes play on the title and end screens.

## Build

Use Python 3, Make and RGBDS 0.4.1 — by default the vendored copy nitdmg fetches for its test ROMs (`tests/vendor/rgbds/bin`), or set `RGBDS_DIR`. From this folder:

```sh
make check
```

The output is [switchyard.gb](switchyard.gb), a 32 KiB MBC5 cartridge with 8 KiB of battery RAM. The header has valid checksums and leaves $0104 through $0133 blank, as required for the project's ROMs. The original hardware's boot check would reject it; nitdmg starts after that check.

[The graphics](tools/art.py) are drawn directly in four shades: an original 5x7 font placed at its ASCII codes, track tiles generated for every connection mask, depot signs and cart crates that share one set of cargo glyphs, and a title backdrop composited as pixels, then sliced into deduped tiles. The same file lays out the yard map and exports the track node graph the carts follow, so the picture and the paths cannot drift apart. [The game](src/main.asm) is one assembly file: a frame loop that writes VRAM at VBlank, waypoint-following carts, and a one-channel note sequencer.

## Replay and verify

`make check` audits the cartridge header, proves every cargo can reach its depot through the node graph, checks the random generator's full 65,535-step period, then plays the whole week on nitdmg. The autoplayer re-runs the game's own logic in Python, anchored to the seed and frame counter it reads from work RAM, and writes the winning key script to `build/week.txt` — then confirms on the emulator that the week is won with no strikes. A second, unattended run must lose the day, and is written to `build/lost.txt`. Both scripts are among the gates as [week](../../tests/roms/keys/switchyard-week.txt) and [lost](../../tests/roms/keys/switchyard-lost.txt). From the root of nitdmg:

```sh
build/nitdmg roms/switchyard/switchyard.gb --seconds 200 --shot ending.png \
    --keys "$(cat tests/roms/keys/switchyard-week.txt)"
```

For a comparison against SameBoy 1.0.5, build `make lib` in a SameBoy checkout first. In this folder, with nitdmg's build dependencies available, run:

```sh
make compare SAMEBOY=/path/to/SameBoy
```

The two emulators are aligned at the first title frame and then fed the same buttons each VBlank. The full week matched for 12,731 frames, the lost day for 3,596 more. There is a longer note on how the game was directed and play-tested in [direction.md](direction.md) and [playtest.md](playtest.md).

## License

The ROM, source, artwork, sound effects and tools are under the [MIT license](LICENSE).
