# FrightWorks: Unmasked: shared notes for agents

Rules and facts every agent working on this repo needs, whichever tool it runs in.
This file is public.
People and agents also keep their own git-ignored `AGENTS.md` at the repo root for anything specific to their machine (see "Your local AGENTS.md").
The rules follow the sister project, FrightWorks-no100f (its `.agents/REPO.md`), adapted to what is true here.

## Using this file

- **Read it before changing anything.**
  Skills, when there are some, live in `.agents/skills/`: read the matching one first.
  Claude Code looks for skills in `.claude/skills/` (git-ignored): run `python tools/setup-agents.py` once per checkout to link it to `.agents/skills/`.
- **Change it in the PR that makes the change true.**
  A new rule or fact ships in the same diff as the work behind it.
  Standalone corrections are fine as their own small PR.
- **Rules and lasting facts only.**
  Who is working on what belongs in GitHub issues and PRs.
  Case histories belong in skills.
- **It's public, and agents act on it.**
  No personal paths, machine details, credentials, logs or game data.
  Review edits to `.agents/` as carefully as code.
- **One sentence per line.**
  Two people editing different sentences of one paragraph then don't conflict.

## Your local AGENTS.md

Keep a root `AGENTS.md` for your own setup.
The repo's `.gitignore` already lists it and `CLAUDE.md`: never commit either.
Put a line in it pointing here, and fill in:

| Item | Value |
| --- | --- |
| You | Your GitHub name. |
| Git identity | The name and email your commits use. Check it before committing. |
| GitHub CLI | The `gh` login you use for this repo. `gh auth setup-git` makes git use it for github.com. |
| Checkout | Where your clone lives. |
| Remotes | `origin` = https://github.com/FrightWorks/FrightWorks-unmasked.git. |
| OS and GPU | Your Windows version and graphics card (it matters for MSAA and test results). |
| Game | Your `Play/` is your own game and settings. Tests don't run from it (see Testing). |

## The project

PC port of Scooby-Doo! Unmasked (GameCube, USA, G5DE78): a static recompilation built on WiiCompiled + Aurora.
GPLv3 (from WiiCompiled), which can't be relicensed.
Based on Scooby-Doo: Re-Masked by JosiahG (v1.0.1); the same author's Refrightened is where FrightWorks-no100f started, so the two share most of `wiicompiled/`.
Windows x64 and Linux x86_64.

| Path | What |
| --- | --- |
| `wiicompiled/translator` | C#: the game's PowerPC code to C++ |
| `wiicompiled/runtime` | Native runtime, GameCube SDK HLE and game overrides (C++) |
| `wiicompiled/aurora-main` | Graphics, window, input (SDL3, WebGPU through Dawn) |
| `wiicompiled/projects/scooby` | This game's project: symbols, function map, address remaps, logic-module tools |
| `launcher/` | The [FrightWorks-launcher](https://github.com/FrightWorks/FrightWorks-launcher) submodule (.NET 10), shared with FrightWorks-no100f: the FrightWorks Launcher (released from its own repo, one launcher for every FrightWorks game) and, in `helper/`, the sources of this game's helper |
| `launcher-game/game.json` | This game's profile for the FrightWorks Launcher and its helper: names, folders, disc, package id, credits (`launcher/docs/game-profile.md`). Releases ship it as `data/game.json`: the launcher reads it from the installed game |
| `tools/` | Build, package and test scripts; `check-assets.py` (before every PR), `setup-agents.py` (skills link) |
| `Disc/`, `game/`, `Play/`, `dist/`, `toolchain/`, `autotest/`, `build-logs/` | Git-ignored: disc files, build output, downloaded tools, work data |

A release has the helper `FrightWorks-Unmasked.exe` on top and the game `FrightWorks-Unmasked-Game.exe` in `data\`, named like FrightWorks-no100f's.
The helper has no window: with no arguments it starts the game, and it runs the launcher's file jobs (`--prepare`, `--packs`, `--mods`, `--extract`) and the installer's steps.
The exe names are wired through the build, package and test scripts, `launcher-game/game.json` (`exePrefix`), `Play/Run with log.cmd` and the runtime's helper lookup (`launcher_helper.cpp`): change them together.
`exePrefix` and `installer.packId` must also match this game's entry in the launcher's `games/catalog.json`.

Without a disc set up the game opens on its setup screen instead (ported from FrightWorks-no100f): `GameFolder::Check` in `main.cpp` decides, before anything reads the disc.
`game_setup.cpp` runs the screen: a disc image goes to the helper's `--prepare` (`launcher_helper.cpp` finds the helper), a folder Dolphin extracted goes to `GameFolder::Use`, and the page is drawn by `settings_overlay.cpp` (`ShowSetupScreen`).
Once the disc is set up the game shuts down as for Quit and starts itself again (`game_restart.cpp`, `UNMASKED_RESTART_AFTER`).
A choice made with a controller opens the overlay's own file browser (`file_browser.cpp`, drawn by `settings_overlay.cpp`), modelled on the launcher's `ControllerDialogs.cs`: drives are tabs (LB / RB), A opens or chooses, X goes up, B backs out; the mouse and keyboard keep the system's dialog, which a pad can't drive.
Folders are read on a thread of their own, so a network drive that's gone doesn't stall the screen.
To test it with scripted keys, send real scan codes (SendInput with the extended-key flag for the arrows): .NET's `SendKeys` arrows don't reach the menu.

## Rules

**Git and pull requests**
- Maintainers push topic branches to `origin` and open the PR from them.
  Contributors without write access work in their own fork.
- Everything reaches `main` through a PR, small docs changes too.
  Never push to `main`.
  Never force-push.
  Rulesets enforce this with no bypass, even for admins: `main` takes changes only through a PR and can't be deleted or force-pushed.
  GitHub deletes a PR's branch when it merges.
- After a rebase or any history rewrite, check that the branch's diff against `origin/main` contains only your own changes.
  Resetting onto a `main` that moved, while your files still match the old one, silently undoes the new commits.
- Fix-only PRs branch off `main` with minimal diffs and no heuristics that hide symptoms.
  Diagnostics don't go in a fix PR.
- Before opening a PR, run `python tools/check-assets.py`: it fails if the branch or the staged files add anything under "Never commit" below (by path, file type, size and header).
  It is run by hand, not a hook.
- Open PRs as drafts.
  Say plainly what was and wasn't tested.
- Write "fixes #N" or "closes #N" in a PR only when merging it should close that issue: GitHub matches the words even in "doesn't fix #N".
- PR bodies mention other PRs only if they were tested together, with conflict status.
  No tool-generated footer, and no tool attribution in commits (no `Co-Authored-By` trailer for an AI tool).
- Only @-mention someone who needs to act.
- There is no CI: never check or report CI status.
- Before editing a PR or issue body, fetch the current one and edit that: someone may have added media.
- `gh` cannot upload attachments.
  Screenshots: no personal paths, names or addresses on screen, screenshots only (never disc or game files), and agents look at each picture before it goes up.
  Readable at GitHub's display size: zoomed crops or a few large panels, not grids of small screenshots.
- Keep contributors as commit authors when moving their work.
- Issue labels: at most one per category (`type:`, `area:`, `priority:`, `status:`).

**Never commit**
- A disc image, `Disc/`, `game/`, or anything extracted or dumped from the game: `main.dol`, `main_logic.dol`, the logic modules, textures, sounds, movies.
- The build's disc-derived files: `wiicompiled/projects/scooby/MAP_all.txt` and `MAP_logic.txt` (`.gitignore` covers both).
- Any picture made from the game's textures (the button-prompt art in `tools/button-art/` is Kenney's, not the game's).
- Saves, local builds, `Play/` contents beyond `portable.txt` and `Run with log.cmd`.
- Root `AGENTS.md` or `CLAUDE.md`, logs, recordings, or personal paths.
- One-off scripts and their output: they stay in the git-ignored `autotest/` folder.

**Docs**
- README is for players and builders only.
- Implementation notes go in code comments and PR bodies; lasting facts agents need go here.
- Player-visible fixes go in release notes.
- A new F10 video setting with a lasting effect belongs on the launcher's Settings page too (a FrightWorks-launcher PR).

**Licences of bundled art:** the Scooby picture the HUD portrait is made from (`tools/hud-portrait/scooby.png`) came with JosiahG's original launcher.
The launcher's own art, fonts and packages are FrightWorks-launcher's, listed in that repo's `THIRD-PARTY-NOTICES.md`.
The helper's packages (Velopack, the .NET runtime) are listed in `wiicompiled/THIRD-PARTY-NOTICES.md`, which changes with a submodule move that adds one to the helper.
Check the licence of anything added to the launcher or the release, and keep the credits that a licence asks for.

**No bypassing security warnings:** do not bypass antivirus or OS warnings, add exclusions or restore quarantined files.

**No telemetry anywhere:** builds, tools, launcher, game, dependencies.
Check new dependencies for it.
Set `DOTNET_CLI_TELEMETRY_OPTOUT=1` when running `dotnet` by hand (PowerShell: `$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'; dotnet ...`); `build-helper.ps1` and `package-scooby.ps1 -Installer` set it themselves.

**New downloads:** when adding a download to the build or tools, or changing its source, check what it fetches and from where.
Pin a version and hash where the source allows it, and say so in the PR.
A new download that runs an installer or changes security settings needs a maintainer's OK.

**Credits:** maintainers BitsofBitsofBits and LoneRanger419; original port by JosiahG; WiiCompiled by patchzyy and contributors.
They are in the README, `launcher-game/game.json` (the launcher's About page), `tools/package-README.txt` and `wiicompiled/runtime/include/no100f_credits.h` (the game's F10 About).
A credit change goes in all four.

## Testing

Keep game launches short and critical.
Test code without launching the game where that can work.

| Change | Run |
| --- | --- |
| Docs | Nothing |
| Helper or packaging (a submodule move, `launcher-game/`, `package-scooby.ps1`) | `build-helper.ps1`, then `package-scooby.ps1` (and `-Zip` or `-Installer -NoDownload -Feed <test dir>` when those change); check the package's files; start `dist\FrightWorks-Unmasked\FrightWorks-Unmasked.exe` once, which starts the game (a game launch: see Test runs). The launcher's own tests live in its repo |
| Linux build or package (`build-scooby-linux.sh`, `package-linux.sh`, `tools/linux-package/`) | `package-linux-docker.ps1` (commit first); check the `.tar.gz`'s files and the glibc versions it reports |
| Disc extraction (`launcher/GcDisc.cs`) | The helper's `--extract <image> <outdir>` on a real disc image (exit 0 ok, 2 holes, 3 wrong disc; `<outdir>\extract.log`); the output is disc data, keep it local |
| Translator | Translator tests (`wiicompiled/translator/tests/Translator.Tests`, xUnit) + a short game run |
| Game runtime or overrides | Runtime tests (CTest, `wiicompiled/runtime/tests`) + a short game run; a person checks it only if behaviour changes |
| Graphics (Aurora) | A short game run + a person checks it |
| Audio | A short game run + a person listens |

There is no smoke test, test kit or dev menu here yet (no100f has them); anything beyond the table needs a stated reason.

**Habits**
- A build passing, tests passing and a real game run are different evidence.
  Say which one you have, and do not claim more.
- A test program that is missing, not built, not registered with CTest, or that could not load is not a pass.
  Report it as not run.
- Show a bug on unmodified `main` first, then show it gone with your change.
- Renderer changes must preserve colour space, transparency, depth and capture behaviour.
- Wait on log lines or files, not fixed sleeps, where you can.
- Close only the test game, and check afterwards that only it closed.

**Test runs**
- Never test from your own `Play/`, which holds your game and settings.
  Use a worktree (it has its own `Play/`) or a separate test folder with a copy of the freshly built game and its own `UserData/Config.toml` (windowed, muted, rumble off).
  `tools/level-sweep.py` runs each window from its own copy of `Play/`; `tools/level-sweep.ps1` runs from `Play/` itself and adds a mod to its `UserData`, so don't use it on a `Play/` that someone plays from.
- Give automated game runs a time limit.
- Don't take the desktop's focus: run the game with `tools/game-test-run.ps1` (usage at its top).
  It drives pad 1 with `NO100F_INPUT_SCRIPT` (`pad.cpp`), shows the window without activating it (`SDL_WINDOW_ACTIVATE_WHEN_SHOWN=0`), keeps real pads out (`SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0xDEAD/0xBEEF`) and takes screenshots with `shot-pid.ps1` (`PrintWindow`, the window may sit behind others).
  It refuses the main checkout's `Play/`, a `Config.toml` that isn't muted with rumble off, and a game already running.
  SendInput only reaches the window in front, so keyboard-driven runs keep pulling focus to the game.
- Leave the user's setup as found: put back any `Config.toml` or controller setting a test changed.
- Rumble off (`[controller] rumble = false`), always.
  The game's default is on, so check before any launch.
- Sound muted (`[audio] muted = true`), unless a person is testing or playing it or the task is audio: then on at 5% (`[audio] volume = 0.05`).
- Don't use the level sweep or several windows for visual bugs: one window, looked at by a person.
- Check that nobody's game is running before a run on a shared desktop: a test game can act on a pad someone is using.

## Building

```powershell
git clone --recurse-submodules https://github.com/FrightWorks/FrightWorks-unmasked.git   # or, in a clone: git submodule update --init
powershell -ExecutionPolicy Bypass -File tools\build-helper.ps1        # launcher\helper\publish\FrightWorks-Unmasked.exe
# Extract your disc to Disc\DATA (the translation reads the game's code from it):
& "launcher\helper\publish\FrightWorks-Unmasked.exe" --extract "C:\path\to\game.iso" Disc\DATA
powershell -ExecutionPolicy Bypass -File tools\build-scooby.ps1        # full build -> Play\
powershell -ExecutionPolicy Bypass -File tools\package-scooby.ps1 -Zip # dist\FrightWorks-Unmasked\ and the zip
powershell -ExecutionPolicy Bypass -File tools\package-scooby.ps1 -Installer   # dist\installer\ (Velopack)
powershell -ExecutionPolicy Bypass -File tools\package-linux-docker.ps1        # dist\FrightWorks-Unmasked-<ver>-Linux-x64.tar.gz (Docker)

# Linux (x86_64): clang 16 or newer, ninja, python3 with Pillow, ImageMagick, curl and SDL3's X11 and ALSA headers
tools/build-scooby-linux.sh [path/to/game.iso]   # full build -> Play/
tools/build-helper.sh                            # launcher/helper/publish/FrightWorks-Unmasked
tools/package-linux.sh [--build]                 # dist/FrightWorks-Unmasked-<ver>-Linux-x64.tar.gz
```

- The first build downloads LLVM-MinGW, CMake, Ninja, SDL3, Dawn and a portable .NET 10 SDK into `toolchain\` and `wiicompiled\Dependencies\`; nothing is installed system-wide.
- `build-scooby.ps1` options: `-SkipTools`, `-SkipTranslate`, `-ConfigureOnly`, `-Jobs N`, `-LogicLevels` (default `all`).
  `-LogicLevels MAINMENU` or a list such as `MAINMENU,W1L1` translates only those levels' logic modules: a faster build that can't play the other levels.
- A build needs the extracted `Disc\DATA`, not the ISO.
- `build-helper.ps1` runs `git submodule update --init launcher` itself when `launcher\helper\` is missing.
  In a checkout from before the launcher became a submodule, the old launcher's ignored `launcher\bin`, `obj` and `publish` block that: delete those three folders first.
- After a pull or a branch switch that moves the launcher, `git submodule update` (git doesn't move it by itself); in a git worktree the submodule is checked out per worktree.
- Build logs go to `build-logs\`.
- The release `.tar.gz` is built in an Ubuntu 22.04 container (`package-linux-docker.ps1`, `tools/linux-package/`), so it runs on glibc 2.35 and newer.
  It builds from the committed state of the current branch, in the Docker volume `frightworks-unmasked-linux-build` (the clone, the toolchain and the build folders, kept between runs; `-Clean` starts over), with the main checkout's `Disc\` mounted read only.
  `-Shell` opens a shell there and `-Run '<command>'` runs one, for checks.

## Facts worth knowing

**Game code**
- The disc ships an unstripped release ELF whose sections match `main.dol`, so all 6221 functions and 15887 data symbols have real names (`wiicompiled/projects/scooby/elf_symbols.txt`, `elf_data_symbols.txt`, `MAP.txt`).
  Disassembler: `python wiicompiled/projects/scooby/tools/scooby_dis.py <symbol|addr> [count]` (needs capstone).
- The levels' game logic is compiled PowerPC in relocatable ELF objects inside each `.ghr` (about 1557 unique modules), which the game loads and relocates at run time (`EFLogicCode::LoadFile`, `0x800E799C`).
  `projects/scooby/tools/build_logic_overlay.py` (run by the build) places every unique module at a fixed address in an overlay above MEM1 (`0x81800000`..`0x83000000`), relocates it like the game, and writes `game/main_logic.dol`, `MAP_logic.txt` and `runtime/src/hle/scooby_logic_table.inc`.
  `runtime/src/hle/scooby_logic.cpp` hashes each module the game loads and hands back its fixed address, so it runs the translated code; `[logic] UNKNOWN` in the log means a module the build never saw (it would run untranslated).
- No game code or data is in the exe: `runtime/src/hle/scooby_dol_loader.cpp` rebuilds `main_logic.dol` from the player's disc at startup (a C++ mirror of `build_logic_overlay.py`: change both together) and checks it against the SHA-256 in `hle/scooby_logic_dol_sha256.inc`, which `build-scooby.ps1` writes.
- `generated\build_shards\base_common_shard_map.json` freezes shard boundaries: after the function set grows a lot (a `-LogicLevels` change), delete it, or every new function lands in one giant shard.
- Adding or removing overrides, or switching between branches that differ in them, needs a full translate (no `-SkipTranslate`).

**Code scanning**
- CodeQL runs as the org's default setup and scans C/C++ without building it, so it sees none of CMake's defines (such as `TARGET_PC`).
  A header that only works with a CMake define gives it wrong types and false alerts.
- `.github/codeql/codeql-config.yml` skips vendored libraries: put a new one under `wiicompiled/runtime/third_party/`.
  Default setup reads it through the repository property `github-codeql-config-file`.

**GameCube HLE**
- GameCube FST offsets are bytes (the Wii's are words shifted by 2): `dvd.cpp` converts.
- Memory card: the 19 CARD calls go to Aurora's GCI-folder card in `UserData\Saves\MemoryCard` (`hle/storage/card_gc.cpp`); `[card]` log lines show every result.
- ARAM is 16 MB on the host (`hle/os/gc_hw.cpp`); voice-line streams depend on `ARQPostRequest_Gc` filling the request's owner.
- GameCube AX audio is ported from Dolphin (`ax_mix.cpp` `ExecuteGcCommandList`, selected by `kGameCubeAx`), mixed on the guest thread at the game's 32 kHz.
  A 48 kHz render was tried and removed: keep 32 kHz.
- Wii-only paths (NAND, IOS, WPAD) are still compiled in with their hooks disabled.

**Launcher and packaging**
- FrightWorks-launcher is pinned as the submodule `launcher/` (`branch = main`).
  A launcher or helper change is a PR in FrightWorks-launcher, then one here moving the pin.
- The FrightWorks Launcher is one program for every FrightWorks game, released from its own repo; no release of this game ships it.
  It installs this game from the release assets `FrightWorks-Unmasked-win-Setup.exe` and `releases.win.json` (Velopack, with deltas), finds it at `%LOCALAPPDATA%\FrightWorks-Unmasked\current` and reads its profile from `current\data\game.json` (and `data\achievements.inc` when `game.json` names an achievement list).
  On Linux it unpacks the release's `FrightWorks-Unmasked-<ver>-Linux-x64.tar.gz` (`package-linux.sh`) into its own games folder and removes the portable marker.
  It reads the version from the first `-<digit>` in that name: no other `-<digit>` may come before the version.
- The helper (`launcher/helper/FrightWorks.Helper.csproj`) builds against this checkout: `version.props`, `launcher-game/game.json` and `wiicompiled/runtime/cmake/build_info.cmake` (the build ID).
  It looks for the game in `data\` beside itself (release) or in a `Play\` above it (dev tree: `launcher\helper\publish`), so in the dev tree its jobs work on the dev `Play\UserData` and `Disc\DATA`.
  On the first start of an installed copy (Velopack) with no FrightWorks Launcher installed, it offers to install the launcher once.
- `package-scooby.ps1` updates `dist\FrightWorks-Unmasked` in place: it replaces program files only and keeps `data\Disc` and `data\UserData`, because a person may play from `dist`.
  `-Zip` stages a clean copy in a temp folder; `-Installer` stages one without the portable marker and packs it with Velopack (`vpk`, pinned, kept in `dist\.vpk`).
- The `.tar.gz` has the zip's layout with Linux names (no `.exe`): the helper on top, `README.txt`, and `data/` with the game, `game.json`, the shipped files, the portable marker and an empty `UserData/mods`.
  It also has the game's own `libpng` and `zlib` beside it (an `$ORIGIN` runpath) and `libSDL3.so.0`, which the launcher's controller detection loads (the game has SDL built in).
- Files the game ships (`button_icons`, the HUD portrait in `texture_replacements\Unmasked`) go in `data\` beside the game, where Aurora reads them (`resourcesPath` in `texture_replacement.cpp`), never in `UserData`, which an installed copy doesn't ship.
  `package-scooby.ps1` makes both fresh on every run; for the dev tree, `build-scooby.ps1` (and `build-scooby-linux.sh`) runs `make-button-icons.py` into `Play\button_icons` when Pillow and ImageMagick are there, and skips it with a status line when not (the prompts then show GameCube buttons).
- Button prompts: the game's GameCube buttons sit in its font sheets, between letters, so Unmasked's `button_icons/layout.txt` uses "original" atlases (an Aurora addition; no100f's transparent atlas still works).
  Aurora enlarges each sheet 4x as it loads, clears each button's pixels (flood fill from a seed in `layout.txt`) and draws the controller's icon in its box: nothing of the game's ships.
  The game packs one font sheet per language (the glyphs it needs, buttons in between), so each language has its own layout and texture name.
  The seeds are in `SHEETS` in `make-button-icons.py`, measured from dumps: English (`38d3…`, the title, menus, game and pause menu) and French (`fc14…`).
  JosiahG's `1eb582c7…` never loaded with the USA disc; it stays in case another disc or setting packs it.
  Redrawn: A, B, X, Y, the R trigger (as the right trigger: RT, R2, ZR) and the D-pad; the sheets have no L, Z, Start or stick pictures (no text uses them).
  R is one picture cut in two, each half in its own cell, so its `layout.txt` line names a pixel in each (`R x y x y`); the icon is centred across both. The D-pad is only in the clue screen's "Exit / Select / Solve Mystery" line.
  The game leaves a thin gap between R's halves, with its own picture too.
  To check a sheet, turn on `texture_dumps`: Aurora also writes each atlas it composes (`button_atlas_<family>_<sheet>.dds` in `Cache\texture_dumps`), and logs a seed that misses its button.
  With no controller connected the prompts stay GameCube's; `BUTTON_ICONS=xbox|playstation|nintendo` forces a family for tests.
  ImageMagick shows Aurora's DDS dumps with red and blue swapped (`-channel-fx 'red<=>blue'` puts them back).
- Portable layout (`data\portable.txt`): settings, saves, logs and mods in `data\UserData`, disc in `data\Disc\DATA`.
- Without the marker the runtime uses installed-game folders (`runtime_config.h`; `folders` in `launcher-game/game.json` must match): `%LOCALAPPDATA%\FrightWorks-Unmasked-Data`, `Saved Games\FrightWorks-Unmasked`, `Pictures` and `Videos\FrightWorks-Unmasked`; on Linux `~/.local/share/FrightWorks-Unmasked`.
  FrightWorks-no100f's installed game uses `FrightWorks-Data`, `FrightWorks` and `WiiCompiled`: never share them, and keep the installer's package ID (`installer.packId`, `FrightWorks-Unmasked`) apart from no100f's `FrightWorks` for the same reason.

**Diagnostics** (environment variables and log tags left in from the port)
- `SCOOBY_TRACE_IO=1` (`[io]` completions, `[aram]` transfers), `[band]`, `[gpuvp]`, `[vpmap]`, `[mode]` and `[card]` lines (each capped per run).
- `RUNTIME_NO_POPUP=1` logs a crash instead of showing a popup; stdout and stderr carry the log, so redirect them.

## Releases

A maintainer runs releases and publishes them.

1. Version PR: `<Version>` in `version.props` at the root (the one place it is set: the helper, the build ID, the installer and the zip's name, `FrightWorks-Unmasked-<ver>-Windows-x64.zip`, read it) and the version in `tools/package-README.txt` if it names one.
2. After the merge, on a clean `main`: `tools/package-scooby.ps1 -Build -Zip`, then `-Installer` as a second call, then `tools/package-linux-docker.ps1`.
3. Check the zip and the `.tar.gz` have no game data, saves or settings, and have `data/game.json` beside the game and the helper (`FrightWorks-Unmasked.exe`, `FrightWorks-Unmasked`) on top.
4. `gh release create v<ver> --draft --target <full SHA>` with the zip, every `dist\installer\*` file, the `.tar.gz` and the notes.
   The FrightWorks Launcher lists this game as "coming soon" until its catalog entry (`games/catalog.json` there) is switched to available: a FrightWorks-launcher PR after the first release with an installer.
   A maintainer publishes.
