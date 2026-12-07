#!/usr/bin/env bash
# Linux release package: dist/FrightWorks-Unmasked-<ver>-Linux-x64.tar.gz, the Linux counterpart of
# `package-scooby.ps1 -Zip`. The FrightWorks Launcher installs and updates the game on Linux from this file (it unpacks
# it into its games folder without the portable marker: launcher/GameInstall.cs); unpacked by hand it is a portable copy.
#   tools/package-linux.sh [--build] [--version <v>] [--out <dir>]
# Needs the same things as tools/build-scooby-linux.sh (clang 18, Ninja, Python 3 with Pillow, ImageMagick, curl, the
# X11 and ALSA headers) plus patchelf and objdump. tools/package-linux-docker.ps1 runs this in an Ubuntu 22.04 container
# (from Windows, or anywhere with Docker), which is how the release package is made: the build machine's glibc sets the
# oldest Linux the package runs on.
#
# --build first builds the game (tools/build-scooby-linux.sh) and the helper (tools/build-helper.sh); without it the
#   Play/ and launcher/helper/publish/ already there are packed.
# The package is one folder, FrightWorks-Unmasked/, with the same program files as the Windows zip: the helper on top
# (FrightWorks-Unmasked: it starts the game and runs its file jobs), README.txt, and data/ with the game
# (FrightWorks-Unmasked-Game), its runtime files and libraries, the files it ships (button_icons, the HUD portrait in
# texture_replacements/Unmasked), its profile for the FrightWorks Launcher (game.json, and achievements.inc when game.json
# names an achievement list), the portable marker and an empty UserData/mods. No disc data.
# The name: <name>-<version>-Linux-x64.tar.gz, with no other "-<digit>" before the version (the launcher reads the
# version from the first one). --version defaults to <Version> in version.props; --out to dist/.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build=0 version="" out=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --build) build=1 ;;
        --version) version="${2:?--version needs a value}"; shift ;;
        --out) out="${2:?--out needs a folder}"; shift ;;
        -h|--help) sed -n '2,/^set -euo/p' "${BASH_SOURCE[0]}" | sed '$d;s/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown argument: $1 (see --help)" >&2; exit 2 ;;
    esac
    shift
done
if [[ -z "$version" ]]; then
    version="$(sed -n 's|.*<Version>\([^<]*\)</Version>.*|\1|p' "$root/version.props" | head -n 1)"
fi
[[ -n "$version" ]] || { echo "No <Version> in version.props." >&2; exit 1; }
out="${out:-$root/dist}"

if [[ $build -eq 1 ]]; then
    "$root/tools/build-scooby-linux.sh"
    "$root/tools/build-helper.sh"
fi
helper="$root/launcher/helper/publish/FrightWorks-Unmasked"
play="$root/Play"
game_name=FrightWorks-Unmasked-Game
[[ -x "$helper" ]] || { echo "No $helper: run with --build (or tools/build-helper.sh)." >&2; exit 1; }
[[ -x "$play/$game_name" ]] || { echo "No $play/$game_name: run with --build." >&2; exit 1; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
stage="$work/FrightWorks-Unmasked"
mkdir -p "$stage/data/UserData/mods"

install -m 755 "$helper" "$stage/FrightWorks-Unmasked"
install -m 755 "$play/$game_name" "$stage/data/"
install -m 644 "$play/portable.txt" "$stage/data/portable.txt"
# The game's profile for the FrightWorks Launcher: game.json and the achievement list it names (none yet).
install -m 644 "$root/launcher-game/game.json" "$stage/data/game.json"
achievements="$(sed -n 's|^ *"achievements": *"\([^"]*\)".*|\1|p' "$root/launcher-game/game.json")"
[[ -z "$achievements" ]] || install -m 644 "$root/$achievements" "$stage/data/achievements.inc"
for f in dsp_coef.bin cacert.pem initial_pipeline_cache.db; do
    [[ -f "$play/$f" ]] && install -m 644 "$play/$f" "$stage/data/"
done

# The zip's README, with the Linux names: the helper has no .exe, the archive is a .tar.gz, paths use "/".
sed -e 's/"FrightWorks-Unmasked\.exe"/"FrightWorks-Unmasked"/' -e 's/FrightWorks-Unmasked\.exe/FrightWorks-Unmasked/g' \
    -e 's/This is the zip:/This is the .tar.gz:/' -e 's/unzip a/unpack a/' -e 's|data\\UserData|data/UserData|g' \
    "$root/tools/package-README.txt" >"$stage/README.txt"
if grep -n -E '\.exe|\bzip\b|\\' "$stage/README.txt"; then
    echo "tools/package-README.txt has Windows wording this script doesn't change (above): update the sed here." >&2
    exit 1
fi

# The game's own libraries: the build links libpng and zlib as shared libraries from its build folder (a RUNPATH there,
# so a source build runs from Play/). A player's system may not have them or may have another version, so the ones the
# game was built with go beside it and the game and they look there first ($ORIGIN). SDL3 and Dawn are linked statically.
game="$stage/data/$game_name"
runpath="$(patchelf --print-rpath "$game")"
for lib in $(patchelf --print-needed "$game"); do
    IFS=: read -r -a dirs <<<"$runpath"
    for dir in "${dirs[@]}"; do
        if [[ -n "$dir" && -e "$dir/$lib" ]]; then
            install -m 755 "$(readlink -f "$dir/$lib")" "$stage/data/$lib"
            patchelf --set-rpath '$ORIGIN' "$stage/data/$lib"
            echo "Bundled $lib (from the build folder)"
            break
        fi
    done
done
patchelf --set-rpath '$ORIGIN' "$game"

# libSDL3.so.0 for the FrightWorks Launcher's controller detection (launcher/Gamepads.cs loads the one beside the game,
# else the system's, and most distributions don't have SDL3 yet; the Windows package ships SDL3.dll for the same reason).
# The game has SDL built in, so this is the same vendored SDL source built as a shared library, with the same compiler.
sdl_src="$root/wiicompiled/native-build-linux/_deps/sdl-src"
sdl_build="$root/wiicompiled/native-build-linux/sdl-shared"
cmake="$root/toolchain/CMake/bin/cmake"
[[ -d "$sdl_src" ]] || { echo "No $sdl_src: run with --build." >&2; exit 1; }
"$cmake" -S "$sdl_src" -B "$sdl_build" -G Ninja -DCMAKE_C_COMPILER=clang -DCMAKE_BUILD_TYPE=Release \
    -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF -DSDL_INSTALL=OFF >"$work/sdl-configure.log" 2>&1 ||
    { cat "$work/sdl-configure.log"; exit 1; }
"$cmake" --build "$sdl_build" --parallel "${FRIGHTWORKS_JOBS:-$(nproc)}" >"$work/sdl-build.log" 2>&1 ||
    { tail -n 40 "$work/sdl-build.log"; exit 1; }
install -m 755 "$(readlink -f "$sdl_build/libSDL3.so.0")" "$stage/data/libSDL3.so.0"
echo "Bundled libSDL3.so.0 (SDL built from the vendored source)"

# Button prompt icons per controller (tools/make-button-icons.py) and the HUD portrait (tools/make-hud-portrait.py):
# beside the game, where Aurora reads the game's own files (texture_replacement.cpp), as in the Windows package.
python3 "$root/tools/make-button-icons.py" --out "$stage/data/button_icons"
[[ -f "$stage/data/button_icons/layout.txt" ]] || { echo "make-button-icons.py wrote no layout.txt" >&2; exit 1; }
python3 "$root/tools/make-hud-portrait.py" --out "$stage/data/texture_replacements/Unmasked"

# What the game and the helper load at run time must be on the system or beside the game: list anything ldd can't find
# (the GPU stack, libvulkan and the drivers, is dlopen'd and never listed). Also say what glibc they need.
missing=0
for exe in "$game" "$stage/FrightWorks-Unmasked"; do
    if ldd "$exe" 2>&1 | grep -q 'not found'; then
        echo "Not found by ldd for $(basename "$exe"):" >&2; ldd "$exe" 2>&1 | grep 'not found' >&2; missing=1
    fi
done
[[ $missing -eq 0 ]] || { echo "The package needs libraries that are not on this machine." >&2; exit 1; }
for f in "$game" "$stage/data/"*.so* "$stage/FrightWorks-Unmasked"; do
    [[ -f "$f" ]] && echo "glibc needed by $(basename "$f"): $(objdump -T "$f" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -n 1)"
done

mkdir -p "$out"
tarball="$out/FrightWorks-Unmasked-$version-Linux-x64.tar.gz"
tar -C "$work" -czf "$tarball" FrightWorks-Unmasked
echo "DONE: $tarball ($(du -m "$tarball" | cut -f1) MB)"
