#!/usr/bin/env bash
# Installs VBoy Color on a Valve Steam Frame as an ordinary Steam library entry.
#
#   ./install-vboycolor.sh                       on the Frame itself (a terminal or SSH)
#   ./install-vboycolor.sh --frame steamos@frame.local
#                                                from a computer that can SSH to the Frame:
#                                                copies this folder over and runs it there
#   ./install-vboycolor.sh --uninstall           takes the library entry and the program files
#                                                away again (your ROMs, saves and settings stay)
#
# Options (they go after --frame <host> too):
#   --dir <folder>     where to put it (default ~/Games/VBoyColor)
#   --title <name>     the name in the library (default "VBoy Color")
#
# What it does on the Frame:
#   - copies the native ARM64 VR app and the window app into the folder
#   - makes a roms folder inside it and leaves anything already there alone
#   - adds the title to the Steam library as a VR app, with its icon and artwork.
#     Steam restarts once for this, so don't run it while you're playing.
#
# Running it again updates the program files and keeps your ROMs, saves, save states
# and settings, which all live in the roms folder. No games are included: put your own
# .vb ROMs, made from cartridges you own, in the roms folder.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
install_dir="$HOME/Games/VBoyColor"
title="VBoy Color"
steam_root="$HOME/.local/share/Steam"

say() { printf '%s\n' "$*"; }
die() { printf 'install-vboycolor: %s\n' "$*" >&2; exit 1; }

frame_target=""
uninstall=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --frame) frame_target="${2:-}"; [[ -n "$frame_target" ]] || die "--frame needs the headset's SSH address, like steamos@frame.local"; shift 2 ;;
        --dir) install_dir="${2:-}"; [[ -n "$install_dir" ]] || die "--dir needs a folder"; shift 2 ;;
        --title) title="${2:-}"; [[ -n "$title" ]] || die "--title needs a name"; shift 2 ;;
        --uninstall) uninstall=1; shift ;;
        -h|--help) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "unknown option $1" ;;
    esac
done

# ---- from a computer: run it on the Frame -------------------------------------
if [[ -n "$frame_target" ]]; then
    tmp="/tmp/vboycolor-install-$$"
    args=()
    [[ "$install_dir" != "$HOME/Games/VBoyColor" ]] && args+=(--dir "$install_dir")
    [[ "$title" != "VBoy Color" ]] && args+=(--title "$title")
    (( uninstall )) && args+=(--uninstall)
    say "Copying the installer to $frame_target ..."
    ssh -n "$frame_target" "mkdir -p $tmp"
    scp -q -r "$here"/. "$frame_target:$tmp/"
    status=0
    ssh -t "$frame_target" "bash $tmp/install-vboycolor.sh $(printf '%q ' "${args[@]}")" || status=$?
    ssh -n "$frame_target" "rm -rf $tmp"
    exit $status
fi

# a --dir given as ~/x or $HOME/x means the Frame's home
install_dir="${install_dir/#\~/$HOME}"
install_dir="${install_dir/#\$HOME/$HOME}"
[[ "$install_dir" == /* ]] || die "--dir needs a full path"

[[ "$(uname -m)" == "aarch64" && -d "$steam_root" ]] \
    || die "run this on the Steam Frame (or use --frame steamos@<headset> from a computer)"

game_running() { pgrep -f '[r]eaper SteamLaunch' >/dev/null 2>&1; }

# ---- uninstall ----------------------------------------------------------------
if (( uninstall )); then
    game_running && die "a game is running; quit it first (Steam restarts to drop the entry)"
    [[ -f "$install_dir/install-to-steam.py" ]] || die "no install found in $install_dir"
    python3 "$install_dir/install-to-steam.py" --uninstall --yes --name "$title"
    # program files only: roms/ keeps your ROMs, saves, states and settings
    find "$install_dir" -mindepth 1 -maxdepth 1 ! -name roms -exec rm -rf {} +
    say "$title is gone from the library. Your ROMs, saves and settings are still in $install_dir/roms."
    exit 0
fi

[[ -f "$here/VBoyColorVR" && -f "$here/install-to-steam.py" ]] || die "VBoyColorVR isn't next to this script"
game_running && die "a game is running; quit it first (Steam restarts once during the install)"

# ---- files --------------------------------------------------------------------
say "Installing to $install_dir ..."
mkdir -p "$install_dir/roms"
for item in "$here"/*; do
    base="$(basename "$item")"
    case "$base" in
        roms|install-vboycolor.sh|SHA256SUMS) continue ;;
    esac
    rm -rf "${install_dir:?}/$base"
    cp -a "$item" "$install_dir/$base"
done
[[ -f "$install_dir/roms/PlaceRomsHere.txt" ]] || cp "$here/roms/PlaceRomsHere.txt" "$install_dir/roms/" 2>/dev/null || true
chmod +x "$install_dir/VBoyColorVR" "$install_dir/VBoyColor" "$install_dir/install-to-steam.py"

# ---- your ROMs ------------------------------------------------------------------
roms=$(find "$install_dir/roms" -maxdepth 1 -type f \( -iname '*.vb' -o -iname '*.vboy' -o -iname '*.zip' \) 2>/dev/null | wc -l)
if (( roms > 0 )); then
    say "Found $roms ROM file(s) in $install_dir/roms."
else
    say "No ROMs yet. Put your own .vb files in $install_dir/roms."
fi

# ---- the library entry ------------------------------------------------------------
say "Adding $title to the Steam library (Steam restarts for a moment) ..."
python3 "$install_dir/install-to-steam.py" --yes --name "$title"

cat <<EOF

Done. Start $title from your Steam library (not from a terminal, or the controllers
won't reach it).

ROMs: put your own .vb files in
  $install_dir/roms
Cart saves, save states and settings go next to them. No games are included.

Refresh rate: set it for $title in SteamVR's per-app settings. 100 Hz or 120 Hz
suits the Virtual Boy best.
EOF
