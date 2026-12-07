# FrightWorks: Unmasked

A statically recompiled PC port of **Scooby-Doo! Unmasked** (GameCube, 2005). The game's PowerPC code is translated
ahead of time to C++ with [WiiCompiled](https://github.com/patchzyy/Wiicompiled) and compiled into a Windows and Linux program,
so there is no CPU emulator; the console's graphics, audio and system calls are reimplemented underneath, drawn by a
modern renderer.

![The aquarium level in widescreen](docs/screenshots/aquarium.jpg)

<p>
  <img src="docs/screenshots/chinatown.jpg" width="24%" alt="Chinatown docks">
  <img src="docs/screenshots/swamp.jpg" width="24%" alt="Foggy swamp">
  <img src="docs/screenshots/daphne.jpg" width="24%" alt="Daphne cutscene">
  <img src="docs/screenshots/pause.jpg" width="24%" alt="Pause menu with Xbox button prompts">
</p>

*Screenshots from this port, rendered in widescreen.*

## Features

- **Up to 4K** (720p, 1080p, 4K or your screen's size)
- **Widescreen**: original 4:3, 16:9, fill the screen, or cinematic 2.39:1
- **120 or 180 fps** with frame interpolation (the game itself runs at its original 60)
- **HDR** output (scRGB) on HDR displays, with brightness and highlight controls
- Tear-free presentation, borderless or exclusive fullscreen, or a window
- **Gamepads** (Xbox, PlayStation, Switch Pro, GameCube adapter) and keyboard, remappable in game; button prompts
  match your controller
- GameCube memory-card saves, and mods that replace game files or textures
- Plays from your own disc image: the [FrightWorks Launcher](https://github.com/FrightWorks/FrightWorks-launcher)
  installs and updates it, or the game sets the disc up itself the first time it starts

**No game data is included**: the game's data and its original code are read from your own disc at startup.

## Playing

You need **Windows 10 or 11 (64-bit)** or **Linux** (x86_64, glibc 2.35 or newer: Ubuntu 22.04, Debian 12, Fedora,
Arch, SteamOS) and your own dump of **Scooby-Doo! Unmasked for the GameCube, USA
(G5DE78)** as a `.iso`, `.gcm` or `.ciso` file (for example dumped with CleanRip on a Wii).

![The launcher](image.png)

**There is no release yet:** until the first one, [build it from source](#building-from-source). From then on:

With the [FrightWorks Launcher](https://github.com/FrightWorks/FrightWorks-launcher): select **FrightWorks:
Unmasked**, install it, choose your disc image and press **Play**. The launcher keeps it up to date.

Without it, from the release zip:

1. Download the latest release zip and unzip it anywhere (Linux: the `-Linux-x64.tar.gz`, unpacked anywhere).
2. Open **`FrightWorks-Unmasked.exe`** (Linux: **`FrightWorks-Unmasked`**).
3. The first time, the game asks for your disc image (or a folder Dolphin extracted the disc to). The game files
   are copied into the `data` folder once; the image file isn't needed afterwards.

In game, **F10** opens the settings menu (resolution, picture shape, frame rate, controls, audio) and **F11**
switches between fullscreen and a window.

| Keyboard | GameCube |
|---|---|
| W A S D | Control stick |
| Arrow keys | C-stick (camera) |
| Space | A |
| Left Shift | B |
| R / F | X / Y |
| C | Z |
| Q / E | L / R |
| Enter | Start |
| I J K L | D-pad |

Saves and settings live in `data\UserData`. Mods go in `data\UserData\mods\<name>\` with a `files\` folder that
mirrors the disc (replacing game files) and/or a `textures\` folder of texture replacements; the FrightWorks
Launcher's **Mods** page switches them on and off. To update the zip, unzip a new release over the old folder: your
disc, saves and settings are kept.

## Building from source

Windows 10/11 x64 with **Python 3** and **Git** on PATH. Everything else (LLVM-MinGW, CMake, Ninja, SDL3, Dawn, the
.NET 10 SDK) is downloaded into the repository's `toolchain\` and `wiicompiled\Dependencies\` folders on the first
build; nothing is installed system-wide. The controller button icons need Python's Pillow and ImageMagick (`magick`):
`package-scooby.ps1` requires them, and without them `build-scooby.ps1` leaves the game's GameCube buttons in `Play\`.

```powershell
git clone --recurse-submodules https://github.com/FrightWorks/FrightWorks-unmasked
cd FrightWorks-unmasked
powershell -ExecutionPolicy Bypass -File tools\build-helper.ps1
# Extract your disc image to Disc\DATA (the translation reads the game's code from it):
& "launcher\helper\publish\FrightWorks-Unmasked.exe" --extract "C:\path\to\Scooby-Doo Unmasked.iso" Disc\DATA
powershell -ExecutionPolicy Bypass -File tools\build-scooby.ps1
powershell -ExecutionPolicy Bypass -File tools\package-scooby.ps1 -Zip
```

`build-scooby.ps1` translates the game (about 28,000 functions) and compiles it; the first build takes a while.
The game lands in `Play\`, and `package-scooby.ps1` assembles `dist\FrightWorks-Unmasked\` (and `-Zip` the release
zip). Build logs are in `build-logs\`. [`.agents/REPO.md`](.agents/REPO.md) has the rules for contributors and
the technical notes: how the logic modules, the GameCube DVD, card and audio paths, and packaging work.

On Linux (x86_64), `tools/build-scooby-linux.sh` builds the game (it needs clang 16 or newer, Ninja,
Python 3 with Pillow, ImageMagick, curl and SDL3's X11 and ALSA headers) and `tools/package-linux.sh` packs the
release `.tar.gz`; from Windows, `tools\package-linux-docker.ps1` builds that in an Ubuntu 22.04 container.

### Layout

| Path | What |
|---|---|
| `wiicompiled/translator` | PowerPC to C++ static recompiler (C#) |
| `wiicompiled/runtime` | Runtime and GameCube SDK HLE (OS, DVD, card, PAD, AX audio, VI, GX) |
| `wiicompiled/aurora-main` | Aurora: GameCube GX on WebGPU (Dawn / Direct3D 12) |
| `wiicompiled/projects/scooby` | This game's project: symbols, function map, address remaps, logic-module tools |
| `launcher` | [FrightWorks-launcher](https://github.com/FrightWorks/FrightWorks-launcher), a submodule: the FrightWorks Launcher's sources, and the game's helper (`FrightWorks-Unmasked.exe`, which starts the game and runs its file jobs) |
| `launcher-game` | This game's profile for the FrightWorks Launcher: names, folders, disc, package id, credits |
| `tools` | Build, package and test scripts |

## Credits

- **Maintainers**: BitsofBitsofBits, LoneRanger419
- **[Original Port](https://github.com/josiahg2502-glitch/Scooby-Doo-ReMasked):** JosiahG
- **[WiiCompiled](https://github.com/patchzyy/Wiicompiled)** (the recompiler and runtime) by patchzyy and
  contributors, GPLv3
- **Aurora** by Luke Street, MIT; Dawn, SDL3 and the other components listed in
  [`wiicompiled/THIRD-PARTY-NOTICES.md`](wiicompiled/THIRD-PARTY-NOTICES.md)
- Button prompts from [Kenney's Input Prompts](https://kenney.nl/assets/input-prompts) (CC0)

## License

GPLv3, see [`LICENSE`](LICENSE). Bundled third-party components keep their own licenses.

Scooby-Doo and all related characters and elements are trademarks of and © Hanna-Barbera / Warner Bros.
Entertainment Inc. Scooby-Doo! Unmasked is © THQ / Warner Bros. Interactive. This is an unofficial fan project, not
affiliated with or endorsed by them. This repository contains no game code, data or assets; the release contains
the recompiled program but none of the game's data, which is read from your own copy of the game.

# Other FrightWorks Projects
[FrightWorks: NO100F](https://github.com/FrightWorks/FrightWorks-no100f) - Rebuild of Scooby Doo!: Night of 100 Frights
