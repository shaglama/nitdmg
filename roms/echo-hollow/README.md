# Echo Hollow

**Made with Grok** · An original cave-survey game by Grok (xAI), for the nitdmg project.

The singing caves under a quiet hill answer a brass horn. Sound it to see the stone, gather every crystal that lights in the echo, and leave by the mouth once the hollow is mapped. Bats hunt a fresh echo. Five hollows make a survey.

![Echo Hollow title](screenshots/title.png) ![Sounding the first hollow](screenshots/cave.png) ![How to survey](screenshots/help.png) ![The survey is done](screenshots/finale.png)

## Play

From the root of nitdmg, run the game directly or open it from the launcher's ROM browser.

```sh
build/play roms/echo-hollow/echo-hollow.gb
```

The title screen offers **Start** to begin the survey and **B** for how to survey.

| Game Boy | nitdmg key | In a hollow |
|---|---|---|
| Cross | arrows | Walk one tile at a time |
| A | X | Sound the horn. The echo lights nearby stone, then fades |
| Start | Enter | Pause, and go on. Select while paused quits to the title |
| Select | Backspace or right Shift | Quit to the title while paused |

A small lantern always shows the tiles beside you. The horn costs lamp oil; oil also drains as you walk. If the oil is gone and the dark stays, the hollow is lost.

- Gather every crystal to open the cave mouth. Walking into the open mouth maps the hollow.
- A crystal is worth 50 points. Mapping a hollow is worth 200, plus 20 for each remaining heart. Clearing a hollow also restores one heart, up to three.
- The cartridge remembers your best score and the furthest hollow reached. To keep a moment mid-survey, use nitdmg's savestates.
- The horn, a crystal chime, a hurt buzz and short title and ending tunes use the pulse and noise channels.

## Build

Use Python 3, Make and RGBDS 0.4.1 — by default the vendored copy nitdmg fetches for its test ROMs (`tests/vendor/rgbds/bin`), or set `RGBDS_DIR`. From this folder:

```sh
make check
```

The output is [echo-hollow.gb](echo-hollow.gb), a 32 KiB MBC5 cartridge with 8 KiB of battery RAM. The header has valid checksums and leaves $0104 through $0133 blank, as required for the project's ROMs. The original hardware's boot check would reject it; nitdmg starts after that check.

[The graphics](tools/art.py) are drawn directly in four shades: an original 5x7 font placed at its ASCII codes, cave walls and floors at three lights, crystals, the surveyor and the bats, and a title backdrop composited as pixels, then sliced into tiles. The five hollows are written as text maps in the same file. [The game](src/main.asm) is one assembly file: a frame loop that rebuilds and blits the cave a couple of rows at a time, tile-step walking, fading echoes, and a one-channel note sequencer.

## Replay and verify

`make check` audits the cartridge header, proves every hollow has a path from its start through each crystal to the mouth, then plays the whole survey on nitdmg. The planner writes the winning key script to `build/survey.txt` and confirms the survey is finished. A second run starts the first hollow and leaves it alone until the oil is gone; that script is written to `build/lost.txt`. Both scripts are among the gates as [survey](../../tests/roms/keys/echo-hollow-survey.txt) and [lost](../../tests/roms/keys/echo-hollow-lost.txt). From the root of nitdmg:

```sh
build/nitdmg roms/echo-hollow/echo-hollow.gb --seconds 62 --shot ending.png \
    --keys "$(cat tests/roms/keys/echo-hollow-survey.txt)"
```

For a comparison against SameBoy 1.0.5, build `make lib` in a SameBoy checkout first. In this folder, with nitdmg's build dependencies available, run:

```sh
make compare SAMEBOY=/path/to/SameBoy
```

The two emulators are aligned at the first title frame and then fed the same buttons each VBlank. The full survey matched for 3,587 frames, the lost hollow for 3,596 more.

## License

The ROM, source, artwork, sound effects and tools are under the [MIT license](LICENSE).
