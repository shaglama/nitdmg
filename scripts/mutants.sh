#!/bin/sh
# Test the tests: break the emulator in each of the ways a list names, one at a
# time, and see that a gate fails. A mutant that passes them all is a hole in the
# tests. Run scripts/test.sh first; it fetches what this needs.
#
#   scripts/mutants.sh [cpu|machine|sound|window [WORD]]
#
# tests/cpu/mutants.txt goes against the CPU's gates, tests/machine/mutants.txt
# against the machine's own tests and the test ROMs, tests/sound/mutants.txt against
# the sound's, and tests/window/mutants.txt against those of the window. All four,
# unless one is named.
# With a WORD, only the lines that have it. JOBS says how many go at once, all cores unless it's
# set. Those that open the player's window go one at a time, whatever it says: each of the window's
# tests has a display with a number of its own, so two runs of them take each other's displays, and
# then a mutant looks caught when nothing has looked at it.
set -eu
. "$(dirname "$0")/common.sh"

work=build/mutants

# One mutant, run by xargs below: scripts/mutants.sh --one LIST LINE_NUMBER
if [ "${1:-}" = --one ]; then
    list=tests/$2/mutants.txt
    dir=$work/$2-$3
    mkdir -p "$dir/tests"
    cp -R src run scripts "$dir/"
    cp -R tests/cpu tests/machine tests/roms tests/sound tests/window tests/tally.npk "$dir/tests/"
    ln -s "$PWD/tests/vendor" "$dir/tests/vendor"
    ln -s "$(cd .nitpick && pwd)" "$dir/.nitpick"
    ln -s "$PWD/roms" "$dir/roms"
    line=$(sed -n "$3p" "$list")
    file=${line%% :: *}
    LINE=$line awk '
        BEGIN {
            line = ENVIRON["LINE"]
            line = substr(line, index(line, " :: ") + 4)
            cut = index(line, " ==> ")
            old = substr(line, 1, cut - 1); new = substr(line, cut + 5)
        }
        { rest = $0; done = ""
          while (cut && (at = index(rest, old))) {
              done = done substr(rest, 1, at - 1) new
              rest = substr(rest, at + length(old)); found++ }
          print done rest }
        END { exit !(cut && found == 1) }' "$file" > "$dir/$file" ||
        { say "BAD LINE: $line"; exit 0; }
    by=
    # try PROGRAM NAME COMMAND...: the gates go from quick to slow, and what one has
    # caught isn't tried on the next.
    try() {
        [ -z "$by" ] || return 0
        [ -x "$dir/build/$(basename "$1")" ] || "$dir/scripts/build.sh" "$1.npk" >> "$dir/log" 2>&1 ||
            { say "DOESN'T BUILD $line"; exit 0; }
        name=$2; shift 2
        timeout 150 "$@" > "$dir/out.txt" 2>&1 || by=$name
    }
    if [ "$2" = cpu ]; then
        try tests/cpu/control "the CPU's own tests" "$dir/build/control"
        try tests/cpu/sst "the test set" "$dir/build/sst" tests/vendor/sm83/v1
    elif [ "$2" = window ]; then
        try run/play "the window's tests" "$dir/scripts/window.sh" build/play \
            "picture buttons speed saves refusals steps manager"
    elif [ "$2" = sound ]; then
        try tests/sound/sounds "the sound's own tests" "$dir/build/sounds"
        case $file in
            src/*)
                for set in gambatte dmg_sound boot_hwio-dmgABCmgb; do
                    try run/nitdmg "$set" "$dir/scripts/roms.sh" build/nitdmg "$set"
                done ;;
            *) try run/play "the window's tests of it" "$dir/scripts/window.sh" build/play "sound trouble" ;;
        esac
    else
        try tests/machine/parts "the machine's own tests" "$dir/build/parts"
        for set in mealybug mooneye blargg rtc3test acid2; do
            try run/nitdmg "$set" "$dir/scripts/roms.sh" build/nitdmg "$set"
        done
        try tests/cpu/control "the CPU's own tests" "$dir/build/control"
    fi
    if [ -n "$by" ]; then say "caught by $by: $line"; else say "MISSED: $line"; fi
    rm -rf "${dir:?}/build" "${dir:?}/src"
    exit 0
fi

[ -d tests/vendor/sm83/v1 ] && [ -d tests/vendor/mooneye ] || die "run scripts/test.sh first"
rm -rf build/mutants
mkdir -p "$work"
: > "$work/beside"
: > "$work/alone"
for list in ${1:-cpu machine sound window}; do
    case $list in window) opens=. ;; sound) opens='^[0-9]*:run/' ;; *) opens='^$' ;; esac
    grep -n ' :: ' "tests/$list/mutants.txt" | grep -v '^[0-9]*:#' | grep -F -e "${2:-}" > "$work/$list" || true
    grep -v "$opens" "$work/$list" | cut -d: -f1 | sed "s/^/$list /" >> "$work/beside" || true
    grep "$opens" "$work/$list" | cut -d: -f1 | sed "s/^/$list /" >> "$work/alone" || true
done
{
    xargs -r -P "${JOBS:-$(nproc)}" -n 2 scripts/mutants.sh --one < "$work/beside"
    xargs -r -n 2 scripts/mutants.sh --one < "$work/alone"
} | tee "$work/results.txt"
all=$(cat "$work/beside" "$work/alone" | wc -l)
caught=$(grep -c '^caught' "$work/results.txt" || true)
say "$caught of $all mutants caught"
[ "$caught" = "$all" ]
