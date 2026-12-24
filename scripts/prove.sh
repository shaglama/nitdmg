#!/bin/sh
# Ask Z3 whether any run-time check in src/ can ever fire, or in the parts of the player
# that only work things out: the keyboard, the pace, and the page of system calls.
#
# Nitpick puts a check behind each `+`, shift, index and contract, and writes
# each one out as a problem for Z3: `unsat` means no input makes it fire. This
# collects them from the player, which uses all of src/.
#
# One kind is left out: what a function demands of its own arguments, by
# `requires` or a parameter's `limit`, seen from inside the function, which
# nothing there can prove. Every call of it is a problem of its own, and those
# are in.
#
# Another can't be asked: an index into a `buffer`, whose length its type doesn't
# say. Those checks stay in the program, and are only counted here.
set -eu
. "$(dirname "$0")/common.sh"

command -v z3 >/dev/null 2>&1 || die "z3 is needed (4.16.0 is the version Nitpick pins)"
[ -x .nitpick/build/npkc ] || scripts/toolchain.sh
dir=build/proofs
rm -rf build/proofs
mkdir -p "$dir"
.nitpick/build/npkc run/play.npk -o "$dir/program.ll" --obligations "$dir"

modules=$(ls src/*.npk run/keyboard.npk run/pace.npk run/linux.npk | sed 's|.*/||; s|\.npk||' | paste -sd'|' -)
grep -E "@\"npk\.($modules)\." "$dir/rows.txt" > "$dir/ours.txt" || die "no obligations found"

# Rows with solver tier `c` were settled by the compiler itself: that every
# `pick` covers its type. The rest go to Z3, a function at a time.
proved=0
open=0
compiler=$(awk -F'\t' '$5 == "c"' "$dir/ours.txt" | wc -l)
for file in $(cut -f1 "$dir/ours.txt" | sort -u); do
    smt=$dir/$file.smt2
    grep -Eo ':named o[0-9]+\)|^\(check-sat\)' "$smt" |
        awk '/named/ { gsub(/[^0-9]/, "", $2); n = $2 } /check-sat/ { print n }' > "$dir/$file.asked"
    [ -s "$dir/$file.asked" ] || continue
    z3 smt.random_seed=0 sat.random_seed=0 rlimit=20000000 lp.dio=false "$smt" > "$dir/$file.said" || true
    [ "$(wc -l < "$dir/$file.asked")" = "$(wc -l < "$dir/$file.said")" ] || die "$smt: unexpected answer from z3"
    paste "$dir/$file.asked" "$dir/$file.said" > "$dir/$file.answers"
    while read -r row answer; do
        what=$(awk -F'\t' -v f="$file" -v r="$row" '$1 == f && $2 == r { print $3, $6, $7 }' "$dir/ours.txt")
        case "$what" in
            "requires "*" 2:"* | "limit "*" 2:"*) continue ;;    # the function's own, as above
        esac
        if [ "$answer" = unsat ]; then proved=$((proved + 1))
        else open=$((open + 1)); say "not proved ($answer): $what"; fi
    done < "$dir/$file.answers"
done
say "$proved run-time checks proved never to fire, $open not proved; $compiler more settled by the compiler"
unasked=$(awk -F'\t' '$5 == "0"' "$dir/ours.txt" | wc -l)
other=$(awk -F'\t' '$5 == "0" && $3 != "bounds"' "$dir/ours.txt" | wc -l)
say "$unasked checks on an index into a buffer can't be asked about, and stay in"
[ "$other" = 0 ] || die "$other checks of another kind weren't asked about: see $dir/ours.txt"
[ "$open" = 0 ] && [ "$proved" -gt 0 ]
