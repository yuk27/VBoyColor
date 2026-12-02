#!/usr/bin/env bash
# Builds the Steam Frame install ZIP from a finished ARM64 build:
#   ./tools/frame-release/make-release.sh [version]     (default 0.1.0)
# Run tools/steam_frame/build-linux-arm64.sh first; this packs
# build-frame/VBoyColorVR-linux-arm64/ with the installer into
# build-frame/release/VBoyColor-v<version>-SteamFrame-install.zip and SHA256SUMS.
set -euo pipefail
cd "$(dirname "$0")/../.."

version="${1:-0.1.0}"
pkg=build-frame/VBoyColorVR-linux-arm64
[[ -x $pkg/VBoyColorVR ]] || { echo "make-release: $pkg isn't built (run tools/steam_frame/build-linux-arm64.sh)" >&2; exit 1; }
file "$pkg/VBoyColorVR" | grep -q aarch64 || { echo "make-release: VBoyColorVR isn't an AArch64 binary" >&2; exit 1; }

name="VBoyColor-v$version-SteamFrame"
out=build-frame/release
stage="$out/$name"
rm -rf "$out"
mkdir -p "$stage"
cp -a "$pkg"/. "$stage/"
cp tools/frame-release/install-vboycolor.sh "$stage/"
chmod +x "$stage/install-vboycolor.sh"
cat > "$stage/README.txt" <<TXT
VBoy Color $version for the Steam Frame

Run ./install-vboycolor.sh on the Frame (terminal or SSH), or from a computer:
  ./install-vboycolor.sh --frame steamos@frame.local

Put your own .vb ROMs in ~/Games/VBoyColor/roms (the installer says so again at the end).
Source and docs: https://github.com/astromaddie/VBoyColor/tree/steam-frame
TXT

# content check: nothing but the app, its art and its licences
if find "$stage" -type f \( -iname '*.vb' -o -iname '*.vboy' -o -iname '*.rom' \) | grep -q .; then
    echo "make-release: a ROM ended up in the package" >&2; exit 1
fi

( cd "$out" && zip -q -r -X "$name-install.zip" "$name" && shasum -a 256 "$name-install.zip" > SHA256SUMS )
rm -rf "$stage"
ls -la "$out"
cat "$out/SHA256SUMS"
