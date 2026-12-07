# Assembles dist\FrightWorks-Unmasked: one exe on top (the game's helper, FrightWorks-Unmasked.exe: it starts the game
# and runs its file jobs; tools\build-helper.ps1), README.txt, and data\ with the game (FrightWorks-Unmasked-Game.exe),
# its runtime files, the files it ships (button_icons, the HUD portrait in texture_replacements\Unmasked) and its
# profile for the FrightWorks Launcher (game.json, and achievements.inc when game.json names an achievement list;
# launcher\GameProfile.cs). No disc data. The FrightWorks Launcher is released from its own repo; it installs, updates
# and starts this game through the installer below.
#   powershell -ExecutionPolicy Bypass -File tools\package-scooby.ps1 [-Build] [-Zip]
#   powershell -ExecutionPolicy Bypass -File tools\package-scooby.ps1 -Installer [-Version <v>] [-Feed <dir>] [-NoDownload]
# -Build first rebuilds the game (build-scooby.ps1 -SkipTools -LogicLevels all) and the helper.
# -Zip also writes dist\FrightWorks-Unmasked-<ver>-Windows-x64.zip from a clean copy (never the player's disc, saves or
# settings).
# Updating dist in place only replaces program files: data\Disc and data\UserData (saves, Config.toml, mods) are kept,
# so a disc set up there survives a repackage. An old Play\ layout is moved into data\ first, a dist\ScoobyDooReMasked
# from before the rename becomes dist\FrightWorks-Unmasked, and the old launcher exe (FrightWorks-Unmasked-Launcher.exe,
# before the helper) and the shipped files' old copies in data\UserData are removed.
# -Installer packs the same program files, without the portable marker, with Velopack (vpk, fetched into dist\.vpk) into
# -Feed (default dist\installer): FrightWorks-Unmasked-win-Setup.exe, the full package, a delta from the previous
# release, and releases.win.json, which the FrightWorks Launcher reads from GitHub Releases to install and update the
# game. The package id is installer.packId in launcher-game\game.json, which the launcher's catalog
# (games/catalog.json there) must match. It first downloads the latest GitHub release's package into the feed so the
# delta can be made (-NoDownload: use what the feed holds, for a local test feed).
# -Version (the zip's name and the installer's version) defaults to <Version> in version.props.
[CmdletBinding()] param([switch]$Build, [switch]$Zip, [switch]$Installer, [string]$Version, [string]$Feed, [switch]$NoDownload)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$helperName = 'FrightWorks-Unmasked.exe'
$gameName = 'FrightWorks-Unmasked-Game.exe'
$helper = "$root\launcher\helper\publish\$helperName"
$VpkVersion = '1.2.161'  # keep in step with the Velopack PackageReference in launcher\helper\FrightWorks.Helper.csproj
$RepoUrl = 'https://github.com/FrightWorks/FrightWorks-unmasked'
if (-not $Version) {
    $Version = ([xml](Get-Content -Raw -LiteralPath "$root\version.props")).Project.PropertyGroup.Version | Where-Object { $_ } | Select-Object -First 1
    if (-not $Version) { throw "no <Version> in version.props" }
}
if ($Build) { & "$PSScriptRoot\build-scooby.ps1" -SkipTools -LogicLevels all; & "$PSScriptRoot\build-helper.ps1" }
elseif (-not (Test-Path -LiteralPath $helper)) { & "$PSScriptRoot\build-helper.ps1" }
# The game's profile for the FrightWorks Launcher: game.json and the achievement list it names (none yet).
$gameProfile = Get-Content -Raw -LiteralPath "$root\launcher-game\game.json" | ConvertFrom-Json
$achievements = if ($gameProfile.achievements) { Join-Path $root $gameProfile.achievements } else { $null }
$packId = $gameProfile.installer.packId
if (-not $packId) { throw "launcher-game\game.json has no installer.packId" }

# Program files only: what a new download replaces. -Installed: no portable marker (the game then keeps the player's
# files in %LOCALAPPDATA%\FrightWorks-Unmasked-Data and Saved Games\FrightWorks-Unmasked), no UserData, no README.
function Stage([string]$to, [switch]$Installed) {
    New-Item -ItemType Directory -Force "$to\data" | Out-Null
    if (-not $Installed) {
        New-Item -ItemType Directory -Force "$to\data\UserData\mods" | Out-Null
        Copy-Item -LiteralPath "$PSScriptRoot\package-README.txt" -Destination "$to\README.txt" -Force
    }
    Copy-Item -LiteralPath $helper -Destination "$to\$helperName" -Force
    Copy-Item -LiteralPath "$root\launcher-game\game.json" -Destination "$to\data\game.json" -Force
    if ($achievements) { Copy-Item -LiteralPath $achievements -Destination "$to\data\achievements.inc" -Force }
    $files = $gameName, '*.dll', 'dsp_coef.bin', 'initial_pipeline_cache.db'
    if (-not $Installed) { $files += 'portable.txt' }
    foreach ($f in $files) {
        if (Test-Path "$root\Play\$f") { Copy-Item "$root\Play\$f" "$to\data" -Force }
    }
    # Button prompts per controller (tools\make-button-icons.py, made from a texture dump into Play) and the HUD
    # portrait (tools\make-hud-portrait.py): replaced whole on every update. They go beside the game, where Aurora
    # reads the game's own files (texture_replacement.cpp), not in UserData, which an installed copy doesn't ship.
    if (-not (Test-Path "$root\Play\UserData\button_icons")) { throw "Play\UserData\button_icons is missing (tools\make-button-icons.py)" }
    Remove-Item -Recurse -Force "$to\data\button_icons", "$to\data\texture_replacements\Unmasked" -ErrorAction SilentlyContinue
    Copy-Item -Recurse "$root\Play\UserData\button_icons" "$to\data\button_icons"
    python "$PSScriptRoot\make-hud-portrait.py" --out "$to\data\texture_replacements\Unmasked"
    if ($LASTEXITCODE -ne 0) { throw "make-hud-portrait.py failed" }
}

$dist = "$root\dist\FrightWorks-Unmasked"
# The names before the rename: the folder, and both exes (the launcher on top and the game in data\ were both
# "Scooby-Doo Re-Masked.exe").
$oldDist = "$root\dist\ScoobyDooReMasked"
if ((Test-Path -LiteralPath $oldDist) -and -not (Test-Path -LiteralPath $dist)) { Move-Item -LiteralPath $oldDist $dist }
Remove-Item -Force "$dist\Scooby-Doo Re-Masked.exe", "$dist\data\Scooby-Doo Re-Masked.exe" -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $dist | Out-Null
# Old layout (Play\ + Disc\ + "...Launcher.exe"): keep the player's UserData and disc, drop the rest.
if (Test-Path "$dist\Play") {
    New-Item -ItemType Directory -Force "$dist\data" | Out-Null
    if ((Test-Path "$dist\Play\UserData") -and -not (Test-Path "$dist\data\UserData")) { Move-Item "$dist\Play\UserData" "$dist\data\UserData" }
    if ((Test-Path "$dist\Disc\DATA") -and -not (Test-Path "$dist\data\Disc\DATA")) {
        New-Item -ItemType Directory -Force "$dist\data\Disc" | Out-Null; Move-Item "$dist\Disc\DATA" "$dist\data\Disc\DATA"
    }
    # The launcher wrote dvd_root relative to Play\UserData; data\Disc sits one level closer.
    $cfg = "$dist\data\UserData\Config.toml"
    if (Test-Path $cfg) { (Get-Content $cfg) -replace "^dvd_root = '../../Disc/DATA'", "dvd_root = '../Disc/DATA'" | Set-Content $cfg }
    Remove-Item -Recurse -Force "$dist\Play", "$dist\Disc" -ErrorAction SilentlyContinue
    Remove-Item -Force "$dist\Scooby-Doo Re-Masked Launcher.exe" -ErrorAction SilentlyContinue
}
# Before the helper: the game's own launcher on top, and the shipped files in data\UserData (texture_replacements\ReMasked
# is the portrait's folder before the rename).
Remove-Item -Force "$dist\FrightWorks-Unmasked-Launcher.exe" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force "$dist\data\UserData\button_icons", "$dist\data\UserData\texture_replacements\Unmasked",
    "$dist\data\UserData\texture_replacements\ReMasked" -ErrorAction SilentlyContinue
Stage $dist
$size = [math]::Round((Get-ChildItem -LiteralPath $dist -Recurse -File | ? FullName -notmatch '\\data\\(Disc|UserData)\\' | Measure-Object Length -Sum).Sum / 1MB)
Write-Host "DONE: $dist ($size MB of program files; data\Disc and the player's files in data\UserData kept)"
if ($Zip) {
    $clean = Join-Path $env:TEMP "FrightWorks-Unmasked-zip\FrightWorks-Unmasked"
    Remove-Item -Recurse -Force (Split-Path $clean) -ErrorAction SilentlyContinue
    Stage $clean
    # Entries with forward slashes (Compress-Archive in Windows PowerShell 5.1 writes backslashes, which some
    # unzip tools reject).
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $zipPath = "$root\dist\FrightWorks-Unmasked-$Version-Windows-x64.zip"
    Remove-Item -LiteralPath $zipPath -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath "$root\dist\ScoobyDooReMasked.zip" -ErrorAction SilentlyContinue  # the name before the rename
    $archive = [IO.Compression.ZipFile]::Open($zipPath, 'Create')
    try {
        $base = Split-Path $clean
        foreach ($f in Get-ChildItem -LiteralPath $clean -Recurse -File) {
            $name = $f.FullName.Substring($base.Length + 1).Replace('\', '/')
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $f.FullName, $name, 'Optimal') | Out-Null
        }
        $archive.CreateEntry('FrightWorks-Unmasked/data/UserData/mods/') | Out-Null  # keep the empty mods folder
    } finally { $archive.Dispose() }
    Remove-Item -Recurse -Force (Split-Path $clean)
    Write-Host "DONE: $zipPath"
}
if ($Installer) {
    if (-not $Feed) { $Feed = "$root\dist\installer" }
    New-Item -ItemType Directory -Force $Feed | Out-Null
    # vpk (Velopack's packer), a .NET tool, pinned and kept in dist\.vpk; it runs on the .NET 10 SDK in toolchain\dotnet.
    $dotnet = & "$PSScriptRoot\get-dotnet.ps1" | Select-Object -Last 1
    $env:DOTNET_ROOT = Split-Path $dotnet; $env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'; $env:DOTNET_NOLOGO = '1'
    $vpkDir = "$root\dist\.vpk\$VpkVersion"
    $vpk = "$vpkDir\vpk.exe"
    if (-not (Test-Path -LiteralPath $vpk)) {
        & $dotnet tool install vpk --version $VpkVersion --tool-path $vpkDir
        if ($LASTEXITCODE -ne 0) { throw "installing vpk $VpkVersion failed" }
    }
    $clean = Join-Path $env:TEMP "FrightWorks-Unmasked-installer\FrightWorks-Unmasked"
    Remove-Item -Recurse -Force (Split-Path $clean) -ErrorAction SilentlyContinue
    Stage $clean -Installed
    if (-not $NoDownload) {
        # The latest release's full package, for the delta (none yet before the first installer release: fine).
        & $vpk download github --repoUrl $RepoUrl --outputDir $Feed
        if ($LASTEXITCODE -ne 0) { throw "vpk download github failed" }
    }
    # The title names the shortcuts and the uninstall entry: no ':' (on NTFS "A: B.lnk" becomes a stream of a file "A").
    $icon = if (Test-Path "$root\launcher-game\icon.ico") { "$root\launcher-game\icon.ico" } else { "$root\launcher\frightworks.ico" }
    & $vpk pack --packId $packId --packVersion $Version --packDir $clean --mainExe $helperName --runtime win-x64 `
        --packTitle 'FrightWorks Unmasked' --packAuthors Loneranger419 --icon $icon --noPortable --outputDir $Feed
    if ($LASTEXITCODE -ne 0) { throw "vpk pack failed" }
    Remove-Item -Recurse -Force (Split-Path $clean)
    Write-Host "DONE: $Feed ($packId $Version)"
    Get-ChildItem -LiteralPath $Feed -File | Sort-Object LastWriteTime | ForEach-Object { "  {0}  {1:N0} MB" -f $_.Name, ($_.Length / 1MB) }
}
