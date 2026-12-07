#!/usr/bin/env bash
# Linux counterpart of tools/build-helper.ps1: the game's helper (launcher/helper/, from the FrightWorks-launcher
# submodule, with this repo's launcher-game/game.json and version.props) as one self-contained file,
# launcher/helper/publish/FrightWorks-Unmasked (no .NET install needed to run it). It starts the game
# (data/FrightWorks-Unmasked-Game) and runs the launcher's file jobs (--prepare, --packs, --mods, --extract).
# Uses the portable .NET 10 SDK in toolchain/dotnet (tools/get-dotnet.py installs it; tools/build-scooby-linux.sh runs that).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
project="$root/launcher/helper/FrightWorks.Helper.csproj"
if [[ ! -f "$project" ]]; then
    # A clone without --recurse-submodules: fetch the launcher at the commit this checkout names.
    git -C "$root" submodule update --init launcher
    [[ -f "$project" ]] || { echo "No launcher/helper/: run git submodule update --init launcher" >&2; exit 1; }
fi
dotnet="$(python3 "$root/tools/get-dotnet.py" | tail -n 1)"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_ROOT="$(dirname "$dotnet")"

publish="$root/launcher/helper/publish"
rm -rf "$publish"
"$dotnet" publish "$project" -c Release -r linux-x64 --self-contained true -p:PublishSingleFile=true -p:GameRepo="$root" \
    -o "$publish"
echo "DONE: $publish/FrightWorks-Unmasked"
