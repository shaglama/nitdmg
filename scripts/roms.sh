#!/bin/sh
# Run the test ROMs of tests/roms/gates.txt and compare each with what's expected.
#
#   scripts/roms.sh [RUNNER] [WORD]
#
# RUNNER is build/nitdmg unless named. With a WORD, only the lines that have it.
# Exits with 0 only when every ROM did what the list says.
set -eu
. "$(dirname "$0")/common.sh"

# One ROM, run by xargs below: scripts/roms.sh --one RUNNER SET ROM SECONDS EXPECTED
if [ "${1:-}" = --one ]; then
    code=0
    timeout 40 "$2" "tests/vendor/$3/$4" --until "$3" --seconds "$5" > /dev/null 2>&1 || code=$?
    case $code in
        0) got=pass ;;
        1) got=fail ;;
        3) got="no result in $5 seconds" ;;
        124) got="stopped after 40 seconds of ours" ;;
        *) got="exit $code" ;;
    esac
    if [ "$6" = pass ]; then
        if [ "$got" = pass ]; then say "ok $3"; else say "FAILED $3 $4: $got"; fi
    elif [ "$6" = fail ]; then
        if [ "$got" = fail ]; then say "ok-fail $3"; else say "FAILED $3 $4: it's for another model and should fail, but: $got"; fi
    elif [ "$got" = pass ]; then say "FAILED $3 $4: it passes, and the list says it waits for $6"
    elif [ "$code" -gt 3 ]; then say "FAILED $3 $4: $got"
    else say "waits for $6: $3 $4"
    fi
    exit 0
fi

runner=${1:-build/nitdmg}
word=${2:-}
[ -x "$runner" ] || die "$runner isn't built: scripts/build.sh run/nitdmg.npk"
mkdir -p build
grep -E '^(blargg|mooneye) ' tests/roms/gates.txt | grep -F -e "$word" > build/roms.list || die "no ROM has \"$word\""
[ -d tests/vendor/mooneye ] || { grep '^blargg ' build/roms.list > build/roms.some; mv build/roms.some build/roms.list; }
xargs -P "$(nproc)" -L 1 scripts/roms.sh --one "$runner" < build/roms.list > build/roms.txt
grep '^FAILED' build/roms.txt | sort || true
for set in blargg mooneye; do
    all=$(grep -c "^$set .* pass\$" build/roms.list || true)
    [ "$all" = 0 ] || say "$set: $(grep -c "^ok $set" build/roms.txt || true) of $all test ROMs passed"
done
others=$(grep -c '^ok-fail' build/roms.txt || true)
[ "$others" = 0 ] || say "$others made for other models failed, as they should"
waiting=$(grep -c '^waits' build/roms.txt || true)
[ "$waiting" = 0 ] || say "$waiting more wait for a later part, and don't pass yet"
[ "$(wc -l < build/roms.txt)" = "$(wc -l < build/roms.list)" ] && ! grep -q '^FAILED' build/roms.txt
