#!/bin/sh
# Make the files of a release, from what's committed: scripts/release.sh VERSION
#
# They go to build/release/: an archive with both programs, the team's ROMs and the
# licences, and SHA256SUMS.txt. The programs are the same, byte for byte, wherever they're
# built with LLVM 20.1.8, and so is the archive, except where another gzip packs it differently.
set -eu
. "$(dirname "$0")/common.sh"

[ $# = 1 ] || die "usage: scripts/release.sh VERSION"
version=$1
git diff --quiet HEAD || die "there are changes that aren't committed"

# A program built before may be of other source.
for program in play nitdmg; do scripts/build.sh run/$program.npk; done

out=build/release
name=nitdmg-$version-linux-x86_64
[ ! -e "$out" ] || die "$out is there already; remove it first"
mkdir -p "$out/files/$name"
into=$out/files/$name
cp build/play build/nitdmg LICENSE "$into/"
cp .nitpick/LICENSE "$into/LICENSE-nitpick"
for rom in $(git ls-files 'roms/*.gb'); do
    mkdir -p "$into/$(dirname "$rom")"
    cp "$rom" "$(dirname "$rom")/LICENSE" "$into/$(dirname "$rom")/"
done
cat > "$into/README.txt" <<EOF
nitdmg $version: an emulator for the original Game Boy, written in Nitpick.
https://github.com/shaglama/nitdmg


Run ./play to browse for a ROM and set your folders, or start a game directly.

    ./play roms/carbon-core/carbon-core.gb
    ./play roms/tideglass/tideglass.gb
    ./play roms/switchyard/switchyard.gb
    ./play roms/echo-hollow/echo-hollow.gb
    ./play roms/moonpool/moonpool.gb
    ./play roms/evensong/evensong.gb

Carbon Core by Gemini 4 Carbon is a jetpack platformer with four sectors and a boss.
In Tideglass by GPT-6.3 Astra, turn mirrors to light every buoy in 20 harbors.
Press B (Z) on its title screen for the guide. A turns a mirror and B undoes a
turn. Select opens the sea chart. Best scores are saved automatically.
In Sunfall Switchyard by Muse Wonder Full, flip track junctions with Left, Up
and Down so every cargo cart reaches its matching depot. Hold B (Z) to brake.
Press B on its title screen for how to play. The best score is saved.
In Echo Hollow by Grok, sound the horn with A (X) to see the cave, gather
every crystal, and walk into the open mouth. Press B on its title screen
for how to survey. The best score is saved.
In Moonpool by Copilot, move between five fishing spots and reel in the fish
when they bite. Catch as many as you can before the tide turns.
In Evensong by Claude Opus 5.6, fly among the fireflies and glow with A (X) beside
each one just as the others do, until the whole meadow glows as one. Press B on its
title screen for how to sing. The stars you win are saved.

  arrows                       the cross
  X                            A
  Z                            B
  Enter                        START
  Backspace, or right Shift    SELECT
  P                            pause, and go on
  F10                          menu
  F5 / F9                      save / load the selected state slot
  F12                          save a picture beside the ROM
  Escape                       back in a menu, quit during play

  --scale N    start with the picture N times a Game Boy's
  --silent     no sound


It needs 64-bit x86 Linux and an X11 display on the same computer. Desktops with Wayland
nearly all have one, called Xwayland. The sound goes to PulseAudio or PipeWire. There's
nothing else to install.

Choose with Enter or A, go back with Escape or B. Use Left and Right on State slot
to pick one of nine slots. Loading a state also rewinds the cartridge RAM that goes
into the battery save. Saves default to game.sav and game.1.state beside game.gb.

Settings remembers folders, sound, scale and pad buttons in nitdmg.conf in your
XDG configuration directory. A new battery folder applies when opening a game.

On a Linux joydev gamepad, use the D-pad or left stick, south and east for A and B,
Start and Select, Guide or left shoulder for the menu and right shoulder for pause.

./nitdmg runs a ROM with no window, as fast as it goes:

    ./nitdmg roms/carbon-core/carbon-core.gb --seconds 10 --shot screen.png


nitdmg is under the MIT licence, in LICENSE. Both programs also hold parts of Nitpick's
runtime and library, compiled from their unchanged source, under the Apache License 2.0,
in LICENSE-nitpick. That source is https://github.com/alternative-intelligence-cp/nitpick
at commit $NITPICK_COMMIT.
Each ROM has its own licence beside it.

Game Boy is a trademark of Nintendo. This project is not affiliated with or endorsed by
Nintendo.
EOF
chmod 755 "$into/play" "$into/nitdmg"
find "$into" -type f ! -name play ! -name nitdmg -exec chmod 644 {} +
find "$into" -type d -exec chmod 755 {} +

tar --format=ustar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$(git log -1 --format=%ct)" \
    -C "$out/files" -cf - "$name" | gzip -9n > "$out/$name.tar.gz"
rm -r "$out/files"
(cd "$out" && sha256sum "$name.tar.gz" > SHA256SUMS.txt && cat SHA256SUMS.txt)
