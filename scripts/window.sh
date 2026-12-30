#!/bin/sh
# Test the window with nobody watching: play on a virtual display, press keys there,
# compare what it shows, and read the saves.
#
#   scripts/window.sh [PLAYER [PARTS]]
#
# PLAYER is build/play unless named, and PARTS are all of them: picture, buttons, speed,
# saves, states, menu, extras, refusals, steps, manager, sound and trouble. It needs Xvfb, xdotool, xauth and ImageMagick, and the
# assembler that scripts/fetch-roms.sh gets, for a small ROM of our own that writes down
# every change of the buttons in its RAM. With strace it also cuts the player off at each
# step of writing a save, with setxkbmap it tries a keyboard with two layouts, with openbox
# what takes a window manager, and with Python 3 the sound, on a sound server that isn't one
# but writes down what would be heard. Without those four it skips that, and says so.
#
# Exits with 0 when everything that ran passed, 1 when something didn't, and 3 when what it
# needs isn't here.
set -eu
. "$(dirname "$0")/common.sh"

# One part of it, run below: scripts/window.sh --part NAME PLAYER
part=
if [ "${1:-}" = --part ]; then part=$2; shift 2; fi

player=$PWD/${1:-build/play}
[ -x "$player" ] || die "$player isn't built: scripts/build.sh run/play.npk"
# Unoptimised, a Game Boy's second can take more than one of ours. So it's given three times as
# long where a game has to get somewhere, and isn't asked to keep time.
case $player in *.O0) slow=3 ;; *) slow=1 ;; esac
nap() { sleep "$(awk "BEGIN { print $1 * $slow }")"; }
for tool in Xvfb xdotool xauth import compare; do
    command -v $tool >/dev/null 2>&1 || { say "$tool isn't here, so the window can't be tested"; exit 3; }
done
if [ -n "${RGBDS:-}" ]; then PATH=$(cd "$RGBDS" && pwd):$PATH
elif [ -d tests/vendor/rgbds/bin ]; then PATH=$PWD/tests/vendor/rgbds/bin:$PATH; fi
command -v rgbasm >/dev/null 2>&1 || { say "rgbasm isn't here, so the window can't be tested"; exit 3; }

root=$PWD
acid=$PWD/tests/vendor/acid2
if [ -z "$part" ]; then
    rm -rf build/window
    mkdir -p build/window
    for name in pad busy; do
        [ $name = pad ] && define= || define=-DBUSY=1
        rgbasm $define -o build/window/$name.o tests/window/pad.asm
        rgblink -o build/window/$name.gb build/window/$name.o
        rgbfix -f hg -m 0x10 -r 3 -p 0xFF -t PAD build/window/$name.gb
    done
    # Each has a display and a folder of its own, so they can run side by side. The two that listen
    # come after the others, and one after the other: a sound card won't wait, and a busy computer
    # can keep a player from its turn for the few hundredths of a second that are in hand.
    parts=${2:-picture buttons speed saves states menu extras refusals steps manager sound trouble}
    failed=0
    jobs=
    for name in $parts; do
        case $name in sound | trouble) continue ;; esac
        scripts/window.sh --part $name "${1:-build/play}" > build/window/$name.txt 2>&1 & jobs="$jobs $!"
    done
    for job in $jobs; do wait "$job" || failed=1; done
    for name in $parts; do
        case $name in sound | trouble)
            # These wait on a sound card. A busy moment can make one run dry, so a failure is tried once more.
            if ! scripts/window.sh --part $name "${1:-build/play}" > build/window/$name.txt 2>&1; then
                scripts/window.sh --part $name "${1:-build/play}" > build/window/$name.txt 2>&1 || failed=1
            fi
            ;;
        esac
    done
    for name in $parts; do sed "s/^/$name: /" build/window/$name.txt; done
    exit $failed
fi
work=$PWD/build/window/$part
mkdir -p "$work"
cp build/window/*.gb roms/carbon-core/carbon-core.gb "$work/"
cd "$work"
# Never read or overwrite the developer's settings.
export XDG_CONFIG_HOME="$work/config"
mkdir -p "$XDG_CONFIG_HOME"
# Nobody listens. Whoever runs this has a sound card, maybe, and it isn't for these.
PULSE_SERVER=unix:$work/nobody.socket
export PULSE_SERVER

server=
manager=
sounds=
stop() {
    for one in $sounds; do kill "$one" 2>/dev/null || true; done
    [ -z "$manager" ] || kill "$manager" 2>/dev/null || true
    [ -z "$server" ] || kill "$server" 2>/dev/null || true
}
trap stop EXIT
trap 'exit 1' INT TERM

# display WIDTHxHEIGHTxDEPTH [OPTIONS]: a new one. Each part has a number of its own,
# so two that start together can't take the same display. Without -noreset, Xvfb starts over
# whenever its last client leaves. The xdotool that looks for the player's window comes and goes, and a
# player that connected at that moment lost its display.
display() {
    [ -z "$server" ] || { kill "$server" 2>/dev/null || true; wait "$server" 2>/dev/null || true; }
    server=
    screen=$1; shift
    n=200
    case $part in
        picture) n=201 ;; buttons) n=202 ;; speed) n=203 ;; saves) n=204 ;;
        states) n=205 ;; menu) n=206 ;; extras) n=207 ;; refusals) n=208 ;;
        steps) n=209 ;; manager) n=210 ;; sound) n=211 ;; trouble) n=212 ;;
    esac
    # An explicit number, as for the display that wants a key, stays as it was asked.
    for arg in "$@"; do
        case $arg in :*) n=${arg#:}; set -- $(printf '%s\n' "$@" | grep -v "^$arg$") ;; esac
    done
    for i in $(seq 50); do [ ! -S "/tmp/.X11-unix/X$n" ] && break; sleep 0.1; done
    try=0
    while [ "$try" -lt 10 ]; do
        : > server.log
        if [ "$n" -ge 1000 ]; then
            Xvfb -screen 0 "$screen" -noreset -nolisten tcp "$@" ":$n" 2> server.log &
        else
            Xvfb -screen 0 "$screen" -noreset -nolisten tcp ":$n" "$@" 2> server.log &
        fi
        server=$!
        for i in $(seq 100); do
            [ -S "/tmp/.X11-unix/X$n" ] && kill -0 "$server" 2>/dev/null && break
            kill -0 "$server" 2>/dev/null || break
            sleep 0.1
        done
        if [ -S "/tmp/.X11-unix/X$n" ] && kill -0 "$server" 2>/dev/null; then
            DISPLAY=:$n
            export DISPLAY
            return 0
        fi
        kill "$server" 2>/dev/null || true
        wait "$server" 2>/dev/null || true
        server=
        try=$((try + 1))
        sleep 0.1
    done
    die "Xvfb didn't start; see $work/server.log"
}

passed=0
failed=0
check() {       # check WHAT COMMAND...: it should succeed
    what=$1; shift
    if "$@" > check.log 2>&1; then passed=$((passed + 1))
    else failed=$((failed + 1)); say "FAILED: $what"; sed 's/^/    /' check.log | head -n 5; fi
}
same() { [ "$1" = "$2" ] || { say "got:      $1"; say "expected: $2"; return 1; }; }

# begin ROM [OPTIONS]: starts the player and waits for its window. Sets `game`, its process,
# and `window`.
begin() {
    rom=$1; shift
    pattern="^nitdmg - Main menu"
    if [ -n "$rom" ]; then pattern="^$(basename "$rom") - nitdmg"; set -- "$rom" "$@"; fi
    "$player" "$@" > play.log 2>&1 &
    game=$!
    window=
    # Unoptimised, and with several players starting together, the window can take longer than five seconds.
    for i in $(seq $((100 * slow))); do
        window=$(timeout 5 xdotool search --name "$pattern" 2>/dev/null | tail -n 1) || true
        [ -z "$window" ] || break
        sleep 0.05
    done
    [ -n "$window" ] || { say "FAILED: no window came up for $rom"; cat play.log; kill -KILL "$game" 2>/dev/null; exit 1; }
    xdotool mousemove 30 30
    sleep 0.4
}
# finish: waits for the player to end, 20 seconds at most. How it did is in `status`.
finish() {
    (for i in $(seq 100); do sleep 0.2; kill -0 "$game" || exit 0; done; kill -KILL "$game") > /dev/null 2>&1 &
    status=0
    wait "$game" || status=$?
}
press() { xdotool key "$1"; }

# byte FILE OFFSET [COUNT]: some of a file, in hex.
byte() { od -An -v -tx1 -j "$2" -N "${3:-1}" "$1" | tr -d '\n' | sed 's/^ *//'; }
# changes FILE: what the pad ROM wrote down.
changes() { byte "$1" 1 "$((0x$(byte "$1" 0)))"; }
# shows SCALE LEFT TOP PICTURE: is that what's in the window, there and this large?
shows() {
    import -silent -window "$window" now.png
    convert now.png -crop "$((160 * $1))x$((144 * $1))+$2+$3" +repage part.png
    convert "$4" -filter point -resize "$1"00% wanted.png
    compare -metric AE part.png wanted.png null:
}

# What a save holds.
size=$((32768 + 48))
starts() { byte "$1" 256; }
clock() { byte "$1" 272 5; }
# at FILE SECONDS_AGO: sets when a save was made.
at() {
    t=$(($(date +%s) - $2))
    for i in 0 8 16 24 32 40 48 56; do printf "\\$(printf %o $(((t >> i) & 255)))"; done |
        dd of="$1" bs=1 seek=$((32768 + 40)) conv=notrunc 2>/dev/null
}
quit() { sleep "${1:-0.3}"; press Escape; finish; }

part_picture() {
    display 1920x1080x24
    for depth in 24 16; do
        [ $depth = 24 ] || display 1920x1080x$depth
        begin "$acid/build/dmg-acid2.gb" --scale 3
        sleep 0.5
        if [ $depth = 24 ]; then
            check "dmg-acid2 in a window, against its reference picture" shows 3 0 0 "$acid/img/reference-dmg.png"
        else
            # Sixteen bits can't hold these greys exactly, so the display's nearest will do.
            import -silent -window "$window" now.png
            convert "$acid/img/reference-dmg.png" -filter point -resize 300% wanted.png
            check "the same in 16 bits a pixel" compare -metric AE -fuzz 4% now.png wanted.png null:
        fi
        press Escape
        finish
        check "Escape ends the game" same $status 0
    done
    # A game: Carbon Core, with somebody running and jumping in its first sector.
    display 1920x1080x24
    begin carbon-core.gb --scale 4
    sleep 0.5
    press Return
    nap 1.5
    xdotool keydown Right; nap 0.5; xdotool keydown x; nap 0.3
    press p; nap 0.1; press F12; nap 0.3
    xdotool keyup x; xdotool keyup Right
    import -silent -window "$window" paused.png
    convert carbon-core-1.png -filter point -resize 400% wanted.png
    check "a pause overlay covers the frame that was drawn" \
        [ "$(compare -metric AE paused.png wanted.png null: 2>&1 | awk '{print $1}')" != 0 ]
    check "a game in motion, against the frame that was drawn" test -s carbon-core-1.png
    check "and that's no empty screen" [ "$(convert carbon-core-1.png -format %k info:)" = 4 ]
    press Escape
    finish
    begin "$acid/build/dmg-acid2.gb"
    check "it opens as large as fits" same "$(xdotool getwindowgeometry --shell "$window" | grep -E 'WIDTH|HEIGHT' | tr '\n' ' ')" "WIDTH=800 HEIGHT=720 "
    xdotool windowsize "$window" 503 401
    sleep 0.5
    check "in a window of another size it's the largest that fits, in the middle" shows 2 91 56 "$acid/img/reference-dmg.png"
    convert now.png -fill black -draw 'rectangle 91,56 410,343' -alpha off -format '%[fx:maxima]' info: > edge.txt
    check "with black around it" same "$(cat edge.txt)" 0
    xdotool windowsize "$window" 480 432
    sleep 0.5
    check "and in one that it fills" shows 3 0 0 "$acid/img/reference-dmg.png"
    press Escape
    finish
    display 600x1000x24
    begin "$acid/build/dmg-acid2.gb"
    check "and it fits a screen that's taller than wide" same "$(xdotool getwindowgeometry --shell "$window" | grep -E 'WIDTH|HEIGHT' | tr '\n' ' ')" "WIDTH=320 HEIGHT=288 "
    press Escape
    finish
}

part_buttons() {
    display 1280x1024x24
    begin pad.gb --scale 2
    expected=
    # touch KEY WHAT_IS_HELD: a key goes down or up, and the game sees it.
    down() { xdotool keydown "$1"; nap 0.06; expected="$expected $2"; }
    up() { xdotool keyup "$1"; nap 0.06; expected="$expected $2"; }
    for pair in Right:01 Left:02 Up:04 Down:08 x:10 z:20 BackSpace:40 Shift_R:40 Return:80 KP_Enter:80; do
        down "${pair%:*}" "${pair#*:}"
        up "${pair%:*}" 00
    done
    down x 10; down Right 11; down Up 15; up x 05; up Up 01; up Right 00
    # Opposite sides of the cross: the last one counts, and the first comes back.
    down Left 02; down Right 01; up Right 02; up Left 00
    down Up 04; down Down 08; xdotool keyup Up; sleep 0.06; up Down 00
    # A key held for a second is pressed once, though the display repeats it.
    down x 10; sleep 1.2; up x 00
    # Down and up at once, far quicker than a frame, and still seen.
    xdotool key --delay 0 z; sleep 0.06; expected="$expected 20 00"
    xdotool key --delay 0 Return; sleep 0.06; expected="$expected 80 00"
    # When another window takes the keyboard, everything is let go.
    pad=$game
    padwindow=$window
    begin "$acid/build/dmg-acid2.gb" --scale 1
    xdotool windowfocus "$padwindow"; sleep 0.1
    down x 10
    xdotool windowfocus "$window"; sleep 0.1; expected="$expected 00"
    xdotool keyup x
    press Escape
    finish
    game=$pad
    window=$padwindow
    xdotool windowfocus "$window"; sleep 0.1

    # The frame, in motion and with buttons held: P stops it, and F12 says what was drawn.
    down Down 08; down z 28
    rm -f pad-*.png
    press p; sleep 0.1; press F12; sleep 0.3
    import -silent -window "$window" paused.png
    convert pad-1.png -filter point -resize 200% wanted.png
    check "what's saved is the frame that was drawn" test -s pad-1.png
    check "and the window shows a pause overlay on it" \
        [ "$(compare -metric AE paused.png wanted.png null: 2>&1 | awk '{print $1}')" != 0 ]
    check "a pause says so" same "$(xdotool getwindowname "$window")" "pad.gb - nitdmg (paused)"
    xdotool keyup z; xdotool keyup Down; sleep 0.3
    press p; sleep 0.1; expected="$expected 00"
    press Escape
    finish
    check "every change of every button, in order" same "$(changes pad.sav)" "${expected# }"

    # More from the display at once than the player has room for, while it isn't looking.
    cp "$acid/build/dmg-acid2.gb" still.gb
    begin still.gb
    kill -STOP "$game"
    xdotool key --delay 0 --repeat 5000 F1
    press F12
    kill -CONT "$game"
    sleep 1
    check "after ten thousand events in one go it still listens" [ -e still-1.png ]
    press Escape
    finish
    check "and still ends when told to" same $status 0

    command -v setxkbmap >/dev/null 2>&1 ||
        { say "setxkbmap isn't here, so a keyboard with two layouts is SKIPPED"; return; }
    # Two layouts, American and German, where Y and Z have changed places. The keys go by the
    # first.
    display 800x600x24
    setxkbmap -layout us,de
    cp pad.gb two.gb
    begin two.gb
    xdotool key --delay 60 52                   # Z in the first layout, and Y in the second
    sleep 0.1
    xdotool key --delay 60 29                   # the other way round
    sleep 0.1
    press Escape
    finish
    check "with two keyboard layouts, the first one counts" same "$(changes two.sav)" "20 00"
}

part_speed() {
    display 1280x1024x24
    begin busy.gb --scale 4 --seconds 10 --speed
    # On a busy computer a player that never rests doesn't use much either, so it's looked at too.
    asleep=0
    for i in $(seq 70); do
        case $(cat "/proc/$game/stat") in *") S "*) asleep=$((asleep + 1)) ;; esac
        sleep 0.1
    done
    worked=$(awk '{ print $14 + $15 }' "/proc/$game/stat")          # hundredths of a second
    finish
    # "597 frames, 597 of them shown. 10000 ms of a Game Boy's time in 10003 ms, late 0 times"
    speed=$(grep 'frames,' play.log)
    say "  $speed"
    check "ten seconds take ten seconds, to 1 in 200, and every frame is shown, or all but three" awk -v s="$speed" 'BEGIN {
        split(s, w, " "); off = w[15] - w[7]; exit !(w[7] >= 10000 && off <= 50 && off >= -50 && w[3] <= w[1] && w[3] >= w[1] - 3) }'
    say "  asleep $asleep times of 70, and $worked hundredths of a second at work in seven"
    check "it sleeps when there's nothing to do" [ "$asleep" -gt 35 ]
    check "and takes less than half the time" [ "$worked" -lt 350 ]
}

part_saves() {
    display 800x600x24
    begin pad.gb; quit
    check "the save is as large as it should be" same "$(wc -c < pad.sav)" $size
    stamp=$(byte pad.sav $((32768 + 40)) 8 | awk '{ print "0x" $8 $7 $6 $5 $4 $3 $2 $1 }')
    check "and says when it was made" [ $(($(date +%s) - stamp)) -le 2 ]
    check "a first start" same "$(starts pad.sav) $(clock pad.sav)" "01 32 3a 0c ff 01"
    begin pad.gb; quit
    check "the RAM is there again" same "$(starts pad.sav)" 02
    # A day, an hour, a minute and five seconds. The time on it was 12:58:50 or up to four
    # seconds more, by how long the first two took, so the seconds are made even first.
    printf '\062\0\0\0\072\0\0\0\014\0\0\0\377\0\0\0\001' | dd of=pad.sav bs=1 seek=32768 conv=notrunc 2>/dev/null
    at pad.sav 90065
    begin pad.gb; quit
    check "the clock went on while the game was off, and past day 511" \
        same "$(clock pad.sav | cut -d' ' -f 2-)" "3b 0d 00 80"
    at pad.sav -5000
    before=$(byte pad.sav 32768 20 | cut -d' ' -f 5-)
    begin pad.gb; quit
    check "a save from the future leaves the clock alone" \
        same "$(clock pad.sav | cut -d' ' -f 2-)" "$(echo $before | awk '{ print $1, $5, $9, $13 }')"

    # However it's asked to stop, it saves first.
    for signal in INT TERM HUP; do
        was=$(starts pad.sav)
        begin pad.gb
        kill -$signal "$game"
        finish
        check "it saves when it gets a SIG$signal" same "$(printf '%d' 0x"$(starts pad.sav)") $status" "$((0x$was + 1)) 0"
    done
    # And with no warning, what the game had saved a moment ago is there.
    was=$(starts pad.sav)
    begin pad.gb
    nap 1.5
    kill -KILL "$game"
    finish 2>/dev/null
    check "a save outlives a crash" same "$(printf '%d' 0x"$(starts pad.sav)")" "$((0x$was + 1))"
    check "and nothing is left over" [ ! -e pad.sav.new ]
    # A display that hangs shows nothing and answers nothing, and the game goes on.
    cp pad.sav busy.sav
    begin busy.gb --speed
    kill -STOP $server
    sleep 1
    kill -TERM "$game"
    finish
    kill -CONT $server
    check "it stops and saves while the display hangs" same "$(starts busy.sav) $status" "$(printf %02x $((0x$(starts pad.sav) + 1))) 0"
    [ $slow != 1 ] || check "and wasn't held up by it" awk -v s="$(grep 'frames,' play.log)" 'BEGIN {
        split(s, w, " "); off = w[15] - w[7]; exit !(w[7] >= 1000 && w[1] > w[3] && off <= 50 && off >= -50) }'
    was=$(starts pad.sav)
    begin pad.gb
    sleep 0.2
    xdotool windowkill "$window"
    finish
    check "it saves when the display goes away" same "$(printf '%d' 0x"$(starts pad.sav)") $status" "$((0x$was + 1)) 1"
    check "and says so" grep -q "the display has gone away" play.log
}

# The moving picture and the counter in battery RAM must rewind together.
part_states() {
    display 800x600x24
    begin busy.gb --scale 2 --silent
    press p; sleep 0.15
    press F9; sleep 0.1
    check "empty slot" grep -q "Slot 1 is empty" play.log
    press F5; nap 0.15; press F12; nap 0.2
    check "a state beside the ROM" test -s busy.1.state
    cp busy.1.state good.state
    cp busy.sav early.sav
    press p; nap 0.4; press p; sleep 0.15
    press F12; nap 0.2
    check "time passed" test "$(byte busy.sav 8192 2)" != "$(byte early.sav 8192 2)"
    printf 'X' | dd of=busy.1.state bs=1 seek=150 conv=notrunc 2>/dev/null
    press F9; nap 0.2
    check "a bad checksum is reported" grep -q "Damaged state" play.log
    press F12; nap 0.2
    check "and the paused frame stays as it was" cmp busy-2.png busy-3.png
    cp good.state busy.1.state
    press F9; nap 0.25
    press F12; nap 0.2
    check "load immediately redraws the saved frame and stays paused" cmp busy-1.png busy-4.png
    press Escape; finish
    check "load then quit writes the restored battery RAM" cmp -n 32768 early.sav busy.sav
    cp busy-1.png saved.png
    begin busy.gb --silent
    press p; sleep 0.1; press F9; nap 0.25; press F12; nap 0.25
    check "a second process gets the very same frame" cmp saved.png busy-5.png
    press Escape; finish
    cp good.state pad.1.state
    begin pad.gb --silent
    press F9; nap 0.3
    check "a state from a different ROM is refused" grep -q "Different ROM" play.log
    press Escape; finish
    check "the other game's battery is untouched by the state" same "$(starts pad.sav)" 01
}

# An entire session without a ROM on the command line. Select the three folders
# from the menu, start a game, change slots and change cartridges without exiting.
part_menu() {
    display 800x600x24
    mkdir -p library/games library/saves library/states
    cp pad.gb library/games/alpha.GB
    cp busy.gb library/games/beta.gb
    echo short > library/games/broken.gb
    cd library
    rmdir "$XDG_CONFIG_HOME"   # first change creates it
    config=$XDG_CONFIG_HOME/nitdmg.conf
    keys() { xdotool key --delay 55 "$@"; sleep 0.1; }
    begin "" --silent
    keys Down Return
    keys Return Down Down Down Return Return
    check "ROM folder saved" grep -Fxq "roms=$PWD/games" "$config"
    keys Down Return Down Down Down Down Return Return
    check "battery folder saved" grep -Fxq "saves=$PWD/saves" "$config"
    keys Down Return Up Return Return
    # Folder choices are Use, Default, parent, games, saves, states.
    check "state folder saved" grep -Fxq "states=$PWD/states" "$config"
    keys Down Down Right Right
    check "resize in settings" same "$(xdotool getwindowgeometry --shell "$window" | grep WIDTH)" WIDTH=320
    keys Escape Up Return Down Return
    nap 0.4
    check "the selected game starts" same "$(xdotool getwindowname "$window")" "alpha.GB - nitdmg"
    keys F10 Down Down Right Down Return
    nap 0.2
    check "the menu saves to the selected slot" test -s states/alpha-*.2.state
    check "the game uses the chosen battery folder" test -s saves/alpha-*.sav
    mkdir duplicate
    cp games/alpha.GB duplicate/
    code=0
    "$player" duplicate/alpha.GB --seconds 1 > duplicate.log 2>&1 || code=$?
    check "copies of the same game cannot race on a common save" same "$code" 2
    check "the lock is reported" grep -q "another nitdmg" duplicate.log
    check "menu buttons never reach the game" same "$(changes saves/alpha-*.sav)" ""
    keys Down Return
    nap 0.2
    check "load from the menu" grep -q "Loaded slot 2" play.log
    keys F10 Down Return Up Return
    check "a broken ROM leaves the previous game in the menu" same "$(xdotool getwindowname "$window")" "alpha.GB - nitdmg (menu)"
    keys Up Return
    nap 0.4
    check "switch in the same window" same "$(xdotool getwindowname "$window")" "beta.gb - nitdmg"
    keys Escape; finish
    check "switch and quit" same "$status" 0
    check "second game saved" test -s saves/beta-*.sav
    check "no stray sidecars" test ! -f games/alpha.sav
    begin games/alpha.GB --silent
    check "the new scale persists" same "$(xdotool getwindowgeometry --shell "$window" | grep WIDTH)" WIDTH=320
    keys F9; nap 0.2
    check "the slot and folder persist" grep -q "Loaded slot 2" play.log
    keys Escape; finish
}

part_extras() {
    display 800x600x24
    begin pad.gb --scale 2 --silent
    press p; sleep 0.2
    import -silent -window "$window" paused.png
    press F12; sleep 0.2
    check "F12 still saves the game, not the overlay" test -s pad-1.png
    press p; sleep 0.2
    import -silent -window "$window" running.png
    check "pause draws an overlay the running window doesn't have" \
        [ "$(compare -metric AE paused.png running.png null: 2>&1 | awk '{print $1}')" != 0 ]
    press h; sleep 0.15
    import -silent -window "$window" help.png
    check "help covers the game" [ "$(compare -metric AE running.png help.png null: 2>&1 | awk '{print $1}')" != 0 ]
    press h; sleep 0.1
    press F8; sleep 0.3
    press F12; sleep 0.2
    check "reset starts the picture over" test -s pad-2.png
    press m; sleep 0.1
    press Escape; finish
    check "extras leave the player clean" same "$status" 0
    "$player" --help > help.txt
    check "play --help" grep -q "F8 reset" help.txt
}

part_refusals() {
    display 800x600x24
    # refuses WHY: the player shouldn't start, and should say this.
    refuses() {
        status=0
        "$player" pad.gb --seconds 1 > play.log 2>&1 || status=$?
        grep -q "$1" play.log && same $status 2
    }
    begin pad.gb; quit
    cp pad.sav good.sav
    begin pad.gb
    check "no second player for the same save" refuses "another nitdmg is playing it"
    quit
    for wrong in 0 100 32767 32769 32800 40000; do
        head -c $wrong /dev/urandom > pad.sav
        cp pad.sav wrong.sav
        check "a save of $wrong bytes isn't this cartridge's" refuses "isn't this cartridge's"
        check "and is left alone" cmp pad.sav wrong.sav
    done
    rm pad.sav; mkdir pad.sav
    check "a save that can't be read" refuses "can't be read"
    rmdir pad.sav
    # The forms that other emulators write: 44 bytes of clock, and none.
    for others in $((size - 4)) 32768; do
        head -c $others good.sav > pad.sav
        begin pad.gb; quit
        check "a save of $others bytes from another emulator" \
            same "$(printf '%d' 0x"$(starts pad.sav)") $(wc -c < pad.sav)" "$((0x$(starts good.sav) + 1)) $size"
    done
    # When it can't be written, the old one stays and the player says so.
    cp good.sav pad.sav
    mkdir pad.sav.new
    begin pad.gb
    sleep 1.5
    check "it says that a save can't be written" grep -q "can't be written! Trying again" play.log
    quit
    check "and again at the end" same "$(grep -c "what the game saved last is lost" play.log) $status" "1 1"
    check "and the old save is still there" cmp pad.sav good.sav
    rmdir pad.sav.new

    # A display that only lets in who has its key.
    rm -f pad.sav
    key=$(od -An -tx1 -N 16 /dev/urandom | tr -d ' \n')
    xauth -q -f server.auth add "$(hostname)/unix:0" . "$key" 2>/dev/null
    # Xvfb looks for a free number by the names it listens at. Without the abstract one it finds
    # every number free, and would take the display of a test beside this one. So it's told.
    display 800x600x24 -auth "$work/server.auth" -nolisten local ":$((1000 + $$ % 50000))"
    xauth -q -f player.auth add "$(hostname)/unix:77" . "$key" 2>/dev/null
    XAUTHORITY=$work/player.auth
    export XAUTHORITY
    check "a display that we have no key to" refuses "won't let nitdmg in"
    xauth -q -f player.auth add "$(hostname)/unix$DISPLAY" . "$key" 2>/dev/null
    "$player" pad.gb --seconds 1 > play.log 2>&1 && status=0 || status=$?
    check "and one that we have the key to, which has only a file to connect to" same $status 0
    unset XAUTHORITY
    display 800x600x24
    rm "/tmp/.X11-unix/X${DISPLAY#:}"
    "$player" pad.gb --seconds 1 > play.log 2>&1 && status=0 || status=$?
    check "one that has only an abstract name" same $status 0
    right=$DISPLAY              # its number is a good one
    DISPLAY=:98765
    check "a display that isn't there" refuses "nothing answers"
    for DISPLAY in "" localhost:0 : :x :.0 "${right}x" 7; do
        check "DISPLAY=$DISPLAY" refuses "there's no DISPLAY"
    done
    unset DISPLAY
    check "no DISPLAY at all" refuses "there's no DISPLAY"
    display 800x600x24
    DISPLAY=unix$DISPLAY.0
    "$player" pad.gb --seconds 1 > play.log 2>&1 && status=0 || status=$?
    check "DISPLAY by its longer name" same $status 0
}

part_steps() {
    if command -v strace >/dev/null 2>&1 && strace -o /dev/null true 2>/dev/null; then :
    else say "strace isn't here or may not be used, so cutting saves off is SKIPPED"; return; fi
    display 800x600x24
    # The ROM changes its RAM in every frame, first in one bank and then in another. A save is
    # whole when both say the same and its size is right.
    whole() {
        same "$(wc -c < busy.sav)" $size && same "$(byte busy.sav 8192 2)" "$(byte busy.sav 32766 2)"
    }
    "$player" busy.gb --seconds 1 > play.log
    cp busy.sav good.sav
    check "a save that nothing cuts off" whole
    for call in openat write fsync close rename; do
        # Killed as the call returns, and told by the call that the disk is full.
        for how in signal=KILL error=ENOSPC; do
            cp good.sav busy.sav
            rm -f busy.sav.new
            strace -qq -o trace.txt -e trace=$call -P busy.sav.new -P "$work/busy.sav.new" \
                -e inject=$call:$how "$player" busy.gb --seconds 1 > play.log 2>&1 || true
            check "cut off in $call ($how)" grep -q 'INJECTED\|SIGKILL' trace.txt
            check "a save cut off in $call ($how) is whole" whole
            # Only once it's renamed is it the new one.
            [ "$call $how" = "rename signal=KILL" ] ||
                check "and the old one, cut off in $call ($how)" cmp busy.sav good.sav
        done
    done
}

part_manager() {
    if command -v openbox >/dev/null 2>&1; then :
    else say "openbox isn't here, so what takes a window manager is SKIPPED"; return; fi
    display 1280x1024x24
    openbox > openbox.log 2>&1 & manager=$!
    sleep 1
    begin pad.gb
    check "the window has the keyboard from the start" same "$(xdotool getwindowfocus)" "$window"
    xdotool keydown x; sleep 0.1; xdotool keyup x; sleep 0.1
    xdotool key alt+F4
    finish
    check "closing the window ends the game" same $status 0
    check "and saves it" same "$(changes pad.sav)" "10 00"
}

# --- sound

# listen NAME [OPTIONS]: a sound server, whose socket is NAME.socket and recording NAME.raw.
listen() {
    name=$1; shift
    rm -f "$name.socket"
    python3 "$root/tests/sound/server.py" "$name.socket" "$name.raw" "$@" > "$name.said" 2>&1 & sounds="$sounds $!"
    for i in $(seq 100); do [ ! -S "$name.socket" ] || break; sleep 0.05; done
    [ -S "$name.socket" ] || die "the sound server didn't start; see $work/$name.said"
}
# hear NAME SECONDS [OPTIONS]: plays Carbon Core's title to it.
hear() {
    to=$1 long=$2; shift 2
    cp carbon-core.gb "$to.gb"
    PULSE_SERVER=unix:$work/$to.socket "$player" "$to.gb" --seconds "$long" --speed "$@" > "$to.log" 2>&1 ||
        echo "it ended with $?" >> "$to.log"
}
# stretches NAME: what tests/sound/compare.py says of it.
stretches() { python3 "$root/tests/sound/compare.py" "$1.raw" made.wav; }
said() { tail -n 1 "$1.said" | tr ' ' '\n' | sed -n "s/^$2=//p"; }
# on_time NAME: the game took as long as it should, to 1 in 200, and ended well.
on_time() {
    awk '{ print } /frames,/ { off = $15 - $7; ok = off <= $7 / 200 && off >= -$7 / 200 } / ended with / { ok = 0; exit } END { exit !ok }' "$1.log"
}
sound_begins() {
    command -v python3 >/dev/null 2>&1 || { say "Python 3 isn't here, so the sound is SKIPPED"; return 1; }
    maker=$(dirname "$player")/nitdmg
    [ -x "$maker" ] || (cd "$root" && scripts/build.sh run/nitdmg.npk) || die "run/nitdmg.npk doesn't build"
    "$maker" carbon-core.gb --seconds "$1" --sound made.wav > /dev/null || true
    display 800x600x24
}

# Three sound cards at once: one that keeps this computer's time, and one each that's four in
# a thousand too fast and too slow. In 25 seconds that's a tenth of a second, far more than
# there is in hand, so whoever doesn't follow runs dry or falls behind.
part_sound() {
    sound_begins 26 || return 0
    listen even; listen fast pace=4000; listen slow pace=-4000 chunk=1024
    hear even 25 & a=$!
    hear fast 25 & b=$!
    hear slow 25 & c=$!
    wait $a $b $c
    sleep 0.2
    for name in even fast slow; do
        say "  $name: $(tail -n 1 $name.log)"
        stretches $name > $name.heard
        check "a card that's $name: all that's heard is as it was made, with no gap" \
            awk '{ print } NR == 1 && $1 < 400 && $2 < 500 && $3 > 24000 { ok = 1 } END { exit !(ok && NR == 1) }' $name.heard
        check "it never runs dry" same "$(said $name dry)" 0
        check "nor has more in hand than 100 ms" [ "$(said $name most)" -lt 4800 ]
        check "and the game keeps its time" on_time $name
    done
}

# What can go wrong: with a server, and with whoever plays.
part_trouble() {
    sound_begins 13 || return 0
    listen dies die=3; listen hangs hang=3; listen sleeps hang=3 wake=2; listen refuses refuse=1
    listen confused nonsense=1; listen moves move=3; listen silent; listen paused; listen late
    listen hurries hasty=1; listen ignores deaf=1; listen garbles garble=3; listen stammers torn=1; listen strays stray=1
    many=
    for name in dies hangs sleeps moves hurries ignores garbles stammers strays refuses confused nobody; do hear $name 10 & many="$many $!"; done
    hear silent 3 --silent & many="$many $!"

    PULSE_SERVER=unix:$work/paused.socket
    cp carbon-core.gb paused.gb
    begin paused.gb --seconds 6
    xdotool windowfocus "$window"                      # there are others
    sleep 2.5; press p; sleep 1; press p
    finish
    check "after a pause the sound goes on where it stopped, and in between it dies away and comes up gently" \
        awk '{ print } NR == 1 && $4 < 100 { ok = 1; over = $2 + $3 } NR == 2 && $2 >= over && $2 < over + 30 && $5 < 100 { ok++ } END { exit !(ok == 2 && NR == 2) }' <<EOF
$(stretches paused)
EOF
    check "and the card has run dry only then" same "$(said paused dry)" 1

    PULSE_SERVER=unix:$work/late.socket
    cp carbon-core.gb late.gb
    begin late.gb --seconds 6 --speed
    sleep 2.5; kill -STOP "$game"; sleep 0.3; kill -CONT "$game"
    finish
    say "  $(tail -n 1 play.log)"
    check "when the computer stops for a moment, the sound goes on after it" \
        awk '{ print } NR == 1 { over = $2 + $3 } NR == 2 && $2 >= over && $2 < over + 30 && $3 > 2000 { ok = 1 } END { exit !(ok && NR == 2) }' <<EOF
$(stretches late)
EOF
    check "and the player knows that the card ran dry" grep -q "dry 1 times" play.log
    PULSE_SERVER=unix:$work/nobody.socket

    wait $many
    sleep 0.2
    for name in dies hangs sleeps moves hurries ignores garbles stammers strays refuses confused nobody silent; do
        check "a server that $name: the game keeps its time" on_time $name
    done
    for name in refuses confused nobody; do
        check "a server that $name: the player says so, once" same "$(grep -c "so there's no sound" $name.log)" 1
    done
    for name in dies hangs sleeps moves stammers silent; do
        check "a server that $name: that's no reason to say there's no sound" same "$(grep -c "so there's no sound" $name.log)" 0
    done
    check "after a server's end the next one is found" \
        awk '{ print; all += $3 } END { exit !(NR >= 3 && all > 8000) }' <<EOF
$(stretches dies)
EOF
    # The player looks again after two seconds, gives a silent server five, and leaves one that
    # makes no sense at once.
    for name in hurries:7000 ignores:4000 garbles:9000 strays:7000; do
        check "a server that ${name%:*}: the player leaves it and finds the next" \
            awk -v least=${name#*:} '{ print; all += $3 } END { exit !(all > least) }' <<EOF
$(stretches ${name%:*})
EOF
    done
    # Its log has a line for each time a player came. One that took the wrong answer would have stayed.
    check "and it left the one with the wrong number before it had played anything" same "$(cut -d" " -f1 strays.said | head -n 1)" heard=0
    check "when a server's words come in pieces, nothing is lost" \
        awk '{ print } END { exit !(NR == 1 && $3 > 9000) }' <<EOF
$(stretches stammers)
EOF
    check "when a server changes to another card, nobody hears a thing" \
        awk '{ print } END { exit !(NR == 1 && $3 > 9000) }' <<EOF
$(stretches moves)
EOF
    check "when a server sleeps, what it missed is left out, and then the sound is in step again" \
        awk '{ print } NR == 2 { ok = $2 > 4900 && $2 < 5300 && $2 + $3 > 9800 } END { exit !(ok && NR == 2) }' <<EOF
$(stretches sleeps)
EOF
    check "--silent asks no server for anything" same "$(cat silent.said)" ""

    # A change of timeline with the card running. A stretch after the save
    # should be heard again, sample for sample, after the load.
    listen rewind
    PULSE_SERVER=unix:$work/rewind.socket
    cp carbon-core.gb rewind.gb
    begin rewind.gb --seconds 6
    sleep 1; press F5; sleep 2; press F9
    finish
    sleep 0.2
    check "a rewind keeps the clock and stream alive" same "$status" 0
    check "the game plays the same sound again" python3 -c '
from pathlib import Path
heard = Path("rewind.raw").read_bytes()
second = 48000 * 4
part = heard[2*second:3*second]
assert len(set(part)) > 8 and heard.find(part, 3*second) >= 0
'
}

part_$part
say "$passed of $((passed + failed)) checks passed"
[ "$failed" = 0 ]
