# Evensong

**Made with Opus** · A song for fireflies: an original game by Claude Opus 5.6 (Anthropic), through Claude Code, for the nitdmg project.

Each firefly in the meadow glows to a beat of its own, and sings one note as it does. Fly among them with a lamp. One that sees your flash starts its count again from there, so if you glow beside it just as the others do, it joins them. Bring the whole meadow together for four beats before the moon goes down.

![Evensong title over a moonlit lake](screenshots/title.png) ![Seven fireflies out of step, and two frogs](screenshots/meadow.png) ![The meadow lit by a beat in unison](screenshots/unison.png) ![All in one voice](screenshots/finale.png)

## Play

From the root of nitdmg, run the game directly or open it from the launcher's ROM browser.

```sh
build/play roms/evensong/evensong.gb
```

It's played by ear as much as by eye, so have the sound on. The title screen offers **Start** for the songs and **B** for how to sing.

| Game Boy | nitdmg key | In the meadow |
|---|---|---|
| Cross | arrows | Fly, eight ways |
| A | X | Glow. Every firefly within reach starts its count again |
| Start | Enter | Rest, and go on |
| Select | Backspace or right Shift | Leave the song, while resting |

- **The staff** at the foot of the screen shows the beat. Each firefly's note runs along it and sounds at the bar. The filled notes are those that your lamp reaches from where you are. When they all stand in one column, the meadow is in unison.
- **Nearly is enough.** Fireflies that glow within about a tenth of a beat of each other pull together by themselves.
- **A frog's croak** puts everyone near it out of time. Its throat swells for two seconds first. Glow at a frog to hush it, but on the beat, since your light reaches the fireflies there too.
- **The moon** is the clock. It takes about a minute and a half to cross, and the sky darkens when it's nearly down.
- Eight songs go from a duet to eight voices, with frogs, fireflies that won't sit still, and a quicker beat at the end. Each earns one to three stars for the time it took. The cartridge remembers them.

The idea is a real one. Some fireflies do flash in unison, whole trees of them, with no leader: each shifts its own rhythm a little when it sees another's flash. On the title screen they fall into step with the tune, if you leave them to it for a while.

## Build

Use Python 3, Make and RGBDS 0.4.1 — by default the vendored copy nitdmg fetches for its test ROMs (`tests/vendor/rgbds/bin`), or set `RGBDS_DIR`. From this folder:

```sh
make check
```

The output is [evensong.gb](evensong.gb), a 32 KiB MBC5 cartridge with 8 KiB of battery RAM. The header has valid checksums and leaves $0104 through $0133 blank, as required for the project's ROMs. The original hardware's boot check would reject it; nitdmg starts after that check.

- [src/main.asm](src/main.asm) has the start, the interrupts and the pages around the game. The LCD stays on from the first page to the last: scenes change in the dark, a byte at a time between the PPU's own reads. LYC interrupts give the sky, the meadow and the staff a palette each, and shift every line of the title's lake.
- [src/play.asm](src/play.asm) is the meadow and its rules, and [src/sound.asm](src/sound.asm) all that's heard. The lowest voice has the wave channel and the rest take turns on the two squares, each from the side where it sits. Notes that come together are rolled like a harp's.
- [tools/songs.py](tools/songs.py) has the songs, the words and the tune, which is an original one in G. [tools/art.py](tools/art.py) draws every picture, by rule or as text, and [tools/font.py](tools/font.py) the letters.

## Replay and verify

[tools/model.py](tools/model.py) has the meadow's rules a second time, in Python, and a player that goes by them. `make check` audits the header, then:

- plays all eight songs to the last page on nitdmg, and in each of 4,899 frames of play compares every firefly's phase and place, the player, the frogs, the moon and the count of beats with the model's;
- turns the power off and on, and sees that the stars are kept, and that a damaged save is taken for none;
- plays each song again with buttons at random, with pauses, against the model;
- leaves the first song alone, and sees that it's lost at moonset. In the model no song ends well by itself;
- sees that no frame of all this took longer to make than there was time for.

The buttons of the full evening and of the song left alone are among the gates as [evening](../../tests/roms/keys/evensong-evening.txt) and [moonset](../../tests/roms/keys/evensong-moonset.txt). From the root of nitdmg:

```sh
build/nitdmg roms/evensong/evensong.gb --seconds 121 --shot ending.png \
    --keys "$(cat tests/roms/keys/evensong-evening.txt)"
```

For a comparison against SameBoy 1.0.5, build `make lib` in a SameBoy checkout first. In this folder, with nitdmg's build dependencies available, run:

```sh
make compare SAMEBOY=/path/to/SameBoy
```

The two emulators are aligned at the fourth frame of the title and then given the same buttons at each VBlank. The evening matched for 7,185 frames and the moonset for 5,846, pixel for pixel. SameBoy's button bounce is off for this: the game reads the buttons once a frame, soon after the VBlank, and a bouncing one may count a frame later. Only the pictures are compared with SameBoy, not the sound.

It has run only on emulators, and nobody has yet played it by hand. How hard the songs are was judged with players simulated in the model, some steady and some not.

## License

The ROM, source, artwork, music and tools are under the [MIT license](LICENSE).
