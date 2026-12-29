#!/bin/sh
# Run the test ROMs of tests/roms/gates.txt and compare each with what's expected.
#
#   scripts/roms.sh [RUNNER] [WORD]
#
# RUNNER is build/nitdmg unless named. With a WORD, only the lines that have it.
# Exits with 0 only when every ROM did what the list says. A screen that isn't what
# it should be stays in build/shots/ to look at.
#
# Comparing pictures takes ImageMagick's `compare`.
set -eu
. "$(dirname "$0")/common.sh"

# One ROM, run by xargs below: scripts/roms.sh --one RUNNER SET ROM SECONDS EXPECTED [KEYS]
if [ "${1:-}" = --one ]; then
    runner=$2 set=$3 rom=$4 seconds=$5 expected=$6 keys=${7:-}
    from=tests/vendor/$set
    [ "$set" != ours ] || from=roms
    shot=build/shots/$(printf '%s' "$set-$rom$keys" | tr -c 'A-Za-z0-9-' _).png
    code=0
    case $keys in @*) keys=$(cat "tests/roms/keys/${keys#@}.txt") ;; esac
    # Unoptimised, a Game Boy's second can take more than three of ours, and a long
    # ROM run in parallel with the others can take longer still. The limit is only for
    # a runner that hangs: one that works stops by itself after so many of its seconds.
    limit=$((seconds * 8 + 60))
    [ "$limit" -ge 300 ] || limit=300
    run() { said=$(timeout "$limit" "$runner" "$from/$rom" --seconds "$seconds" "$@" 2>/dev/null) || code=$?; }
    case $expected in
        *.png)
            run --until breakpoint --shot "$shot"
            if [ "$code" = 0 ]; then
                wrong=$(compare -metric AE "$shot" "tests/vendor/$expected" null: 2>&1) || code=1
                # ImageMagick 6 prints 0 and version 7 prints 0 (0).
                [ "${wrong%% *}" = 0 ] || code=1
            fi
            [ "$code" != 1 ] || got="$wrong pixels are wrong"
            ;;
        screen:*)
            run --keys "$keys" --shot "$shot"
            if [ "$code" = 0 ] && [ "screen:$(sha256sum "$shot" | cut -d' ' -f1)" != "$expected" ]; then code=1; fi
            [ "$code" != 1 ] || got="the screen isn't the one on the list"
            ;;
        says:*)
            run --until gambatte
            case " $said" in *" ${expected#says:}"*) ;; *) code=1 ;; esac
            [ "$code" != 1 ] || got="it says $said"
            ;;
        *) run --until "$set" ;;
    esac
    case $code in
        0) got=pass; rm -f "$shot" ;;
        1) got=${got:-fail} ;;
        3) got="no result in $seconds seconds" ;;
        124) got="stopped after $limit seconds of our time" ;;
        *) got="exit $code" ;;
    esac
    case $expected in
        fail)
            if [ "$got" = fail ]; then say "ok-fail $set"
            else say "FAILED $set $rom: it's for another model and should fail, but: $got"; fi ;;
        unfinished)
            if [ "$code" = 3 ]; then say "ok-cut $set"
            else say "FAILED $set $rom: it can't be done in $seconds seconds, but: $got"; fi ;;
        *)
            if [ "$got" = pass ]; then say "ok $set"; else say "FAILED $set $rom: $got"; fi ;;
    esac
    exit 0
fi

sets="ours blargg mooneye gambatte acid2 mealybug rtc3test"
runner=${1:-build/nitdmg}
word=${2:-}
[ -x "$runner" ] || die "$runner isn't built: scripts/build.sh run/nitdmg.npk"
command -v compare >/dev/null 2>&1 || die "ImageMagick is needed, to compare pictures"
mkdir -p build/shots
: > build/roms.list
for set in $sets; do
    [ $set != ours ] && [ ! -d "tests/vendor/$set" ] || grep "^$set " tests/roms/gates.txt | grep -F -e "$word" >> build/roms.list || true
done
[ -s build/roms.list ] || die "no ROM has \"$word\""
xargs -P "$(nproc)" -L 1 scripts/roms.sh --one "$runner" < build/roms.list > build/roms.txt
grep '^FAILED' build/roms.txt | sort || true
for set in $sets; do
    all=$(grep "^$set " build/roms.list | awk '$4 != "fail" && $4 != "unfinished"' | wc -l)
    [ "$all" = 0 ] || say "$set: $(grep -c "^ok $set\$" build/roms.txt || true) of $all passed"
done
others=$(grep -c '^ok-fail' build/roms.txt || true)
[ "$others" = 0 ] || say "$others made for other models failed, as they should"
cut=$(grep -c '^ok-cut' build/roms.txt || true)
[ "$cut" = 0 ] || say "$cut cut short, and seen to be"
[ "$(wc -l < build/roms.txt)" = "$(wc -l < build/roms.list)" ] && ! grep -q '^FAILED' build/roms.txt
