#!/bin/sh
# Get the test ROMs into tests/vendor/, at the versions scripts/common.sh pins,
# and check each one against tests/roms/SHA256SUMS. They're never committed.
#
# Mooneye's are built from source with WLA DX. It's looked for on the PATH, or in
# the folder that WLA names, and otherwise fetched with nix if there is one.
# Without it Blargg's are still fetched, and this exits with 3.
set -eu
. "$(dirname "$0")/common.sh"

vendor=tests/vendor
if sha256sum -c --quiet tests/roms/SHA256SUMS >/dev/null 2>&1; then exit 0; fi

say "fetching Blargg's test ROMs"
fetch_commit "$BLARGG_REPO" "$BLARGG_COMMIT" "$vendor/blargg"
grep '/blargg/' tests/roms/SHA256SUMS | sha256sum -c --quiet || die "Blargg's ROMs aren't the pinned ones"

wla=
if [ -n "${WLA:-}" ]; then wla=$WLA/
elif command -v wla-gb >/dev/null 2>&1 && command -v wlalink >/dev/null 2>&1; then :
elif command -v nix >/dev/null 2>&1; then
    say "fetching WLA DX with nix"
    nix --extra-experimental-features 'nix-command flakes' \
        build "nixpkgs/$NIXPKGS_COMMIT#wla-dx" -o "$vendor/wla-dx"
    wla=$PWD/$vendor/wla-dx/bin/
else
    say "WLA DX isn't here, so mooneye's test ROMs can't be built. Its home is"
    say "https://github.com/vhelin/wla-dx; WLA=/its/folder names one off the PATH."
    exit 3
fi

say "fetching and building mooneye's test ROMs"
fetch_commit "$MOONEYE_REPO" "$MOONEYE_COMMIT" "$vendor/mooneye-source"
make -s -C "$vendor/mooneye-source" -j "$(nproc)" WLA="${wla}wla-gb" WLALINK="${wla}wlalink" \
    BUILD_PATH="$PWD/$vendor/mooneye" > "$vendor/mooneye.log" 2>&1 ||
    die "mooneye's ROMs didn't build; see $vendor/mooneye.log"
sha256sum -c --quiet tests/roms/SHA256SUMS ||
    die "these ROMs aren't the ones the results in PLAN.md are for. Was it another version of WLA DX?"
