#!/bin/sh
# Get the test ROMs and their reference pictures into tests/vendor/, at the
# versions scripts/common.sh pins, and check each one against
# tests/roms/SHA256SUMS. They're never committed.
#
# All but Blargg's are built from source, with two assemblers: WLA DX for
# mooneye's and RGBDS for the rest. Each is looked for in the folder that WLA or
# RGBDS names, then on the PATH, and otherwise fetched with nix if there is one.
# gambatte's bring an assembler of their own, which takes Python 3.
# Without them the rest is still fetched, and this exits with 3.
set -eu
. "$(dirname "$0")/common.sh"

vendor=tests/vendor
sums=tests/roms/SHA256SUMS
if sha256sum -c --quiet $sums >/dev/null 2>&1; then exit 0; fi

# check WORD: the files of SHA256SUMS that have it in their path.
check() { grep "/$1[/-]" $sums | sha256sum -c --quiet; }

# find_tools FOLDER COMMAND NIXPKGS PACKAGE -- sets `tools` to the start of their path,
# or to nothing when they're on the PATH. Fails when there are none.
find_tools() {
    tools=
    if [ -n "$1" ]; then tools=$(cd "$1" && pwd)/
    elif command -v "$2" >/dev/null 2>&1; then :
    elif command -v nix >/dev/null 2>&1; then
        say "fetching $4 with nix"
        nix --extra-experimental-features 'nix-command flakes' build "nixpkgs/$3#$4" -o "$vendor/$4"
        tools=$PWD/$vendor/$4/bin/
    else return 1
    fi
}

say "fetching Blargg's test ROMs"
fetch_commit "$BLARGG_REPO" "$BLARGG_COMMIT" "$vendor/blargg"
check blargg || die "Blargg's ROMs aren't the pinned ones"

missing=0
if check mooneye >/dev/null 2>&1; then :
elif find_tools "${WLA:-}" wla-gb "$WLA_NIXPKGS" wla-dx; then
    say "fetching and building mooneye's test ROMs"
    fetch_commit "$MOONEYE_REPO" "$MOONEYE_COMMIT" "$vendor/mooneye-source"
    make -s -C "$vendor/mooneye-source" -j "$(nproc)" WLA="${tools}wla-gb" WLALINK="${tools}wlalink" \
        BUILD_PATH="$PWD/$vendor/mooneye" > "$vendor/mooneye.log" 2>&1 ||
        die "mooneye's ROMs didn't build; see $vendor/mooneye.log"
    check mooneye || die "mooneye's ROMs aren't the ones the results in PLAN.md are for. Was it another version of WLA DX?"
else
    say "WLA DX isn't here, so mooneye's test ROMs can't be built. Its home is"
    say "https://github.com/vhelin/wla-dx; WLA=/its/folder names one off the PATH."
    missing=1
fi

if find_tools "${RGBDS:-}" rgbasm "$RGBDS_NIXPKGS" rgbds; then
    say "fetching and building dmg-acid2, the Mealybug Tearoom tests and rtc3test"
    fetch_commit "$ACID2_REPO" "$ACID2_COMMIT" "$vendor/acid2"
    fetch_commit "$MGBLIB_REPO" "$ACID2_MGBLIB_COMMIT" "$vendor/acid2/mgblib"
    fetch_commit "$MEALYBUG_REPO" "$MEALYBUG_COMMIT" "$vendor/mealybug"
    fetch_commit "$MGBLIB_REPO" "$MEALYBUG_MGBLIB_COMMIT" "$vendor/mealybug/mgblib"
    fetch_commit "$RTC3TEST_REPO" "$RTC3TEST_COMMIT" "$vendor/rtc3test"
    for set in acid2 mealybug rtc3test; do
        PATH="$tools:$PATH" make -s -C "$vendor/$set" > "$vendor/$set.log" 2>&1 ||
            die "$set didn't build; see $vendor/$set.log"
        check $set || die "$set isn't what the results in PLAN.md are for. Was it another version of RGBDS?"
    done
else
    say "RGBDS isn't here, so the picture tests can't be built. Its home is"
    say "https://rgbds.gbdev.io, and these need version 0.4.1; RGBDS=/its/folder names one off the PATH."
    missing=1
fi

if check gambatte >/dev/null 2>&1; then :
elif command -v python3 >/dev/null 2>&1; then
    say "fetching and building gambatte's sound tests"
    if [ ! -d "$vendor/gambatte/.git" ]; then
        # Just the folder with the tests, and the assembler.
        mkdir -p "$vendor/gambatte"
        git -C "$vendor/gambatte" init -q
        git -C "$vendor/gambatte" remote add origin "$GAMBATTE_REPO"
        git -C "$vendor/gambatte" config remote.origin.promisor true
        git -C "$vendor/gambatte" config remote.origin.partialclonefilter blob:none
        git -C "$vendor/gambatte" sparse-checkout set --no-cone /test/qdgbas.py '/test/hwtests/sound/*'
    fi
    fetch_commit "$GAMBATTE_REPO" "$GAMBATTE_COMMIT" "$vendor/gambatte"
    (cd "$vendor/gambatte/test" && python3 -W ignore qdgbas.py hwtests/sound/*dmg08*.asm) > "$vendor/gambatte.log" 2>&1 ||
        die "gambatte's tests didn't build; see $vendor/gambatte.log"
    check gambatte || die "gambatte's sound tests aren't the ones the results in PLAN.md are for"
else
    say "Python 3 isn't here, so gambatte's sound tests can't be built"
    missing=1
fi
[ "$missing" = 0 ] || exit 3
