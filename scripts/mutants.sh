#!/bin/sh
# Test the tests: break the CPU in each of the ways tests/cpu/mutants.txt lists,
# one at a time, and see that a gate fails. A mutant that passes them all is a
# hole in the tests. Run scripts/test.sh first; it fetches what this needs.
set -eu
. "$(dirname "$0")/common.sh"

list=tests/cpu/mutants.txt
vendor=$PWD/tests/vendor/sm83/v1
work=build/mutants

# One mutant, run by xargs below: scripts/mutants.sh --one LINE_NUMBER
if [ "${1:-}" = --one ]; then
    dir=$work/$2
    mkdir -p "$dir/tests"
    cp -R src scripts "$dir/"
    cp -R tests/cpu "$dir/tests/"
    ln -s "$(cd .nitpick && pwd)" "$dir/.nitpick"
    line=$(sed -n "$2p" "$list")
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
        { say "BAD LINE $2: $line"; exit 0; }
    if ! "$dir/scripts/build.sh" tests/cpu/sst.npk > "$dir/log" 2>&1 ||
       ! "$dir/scripts/build.sh" tests/cpu/control.npk >> "$dir/log" 2>&1; then
        say "DOESN'T BUILD $2: $line"
        exit 0
    fi
    by=
    "$dir/build/sst" "$vendor" > "$dir/sst.txt" 2>&1 || by="the test set"
    "$dir/build/control" > "$dir/control.txt" 2>&1 || by="${by:+$by and }the control tests"
    if [ -n "$by" ]; then say "caught by $by: $line"; else say "MISSED $2: $line"; fi
    rm -rf "$dir"
    exit 0
fi

[ -d "$vendor" ] || die "run scripts/test.sh first"
rm -rf build/mutants
mkdir -p "$work"
grep -n ' :: ' "$list" | cut -d: -f1 | sort -n |
    grep -v "^$(grep -n '^#   FILE' "$list" | cut -d: -f1)\$" > "$work/lines"
xargs -P "$(nproc)" -n 1 scripts/mutants.sh --one < "$work/lines" | tee "$work/results.txt"
all=$(wc -l < "$work/lines")
caught=$(grep -c '^caught' "$work/results.txt" || true)
say "$caught of $all mutants caught"
[ "$caught" = "$all" ]
