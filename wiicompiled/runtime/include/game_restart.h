#pragma once

// Starting the game again once the setup screen (game_setup.h) has set up the disc: the game quits the way Quit does,
// and when everything is shut down main() starts it again, the same program, folder and environment, so it reads
// Config.toml and the disc from the start. It ends with exit code 0 like any quit, so whatever started it sees a
// normal exit.
namespace GameRestart {

// False where the game can't start itself again: under RecompLauncher, which follows the process it started, and on
// systems without the code for it. The setup screen then says to quit and start the game again.
bool Supported() noexcept;

// Remembers that this quit is a restart. The caller then closes the game as Quit does.
void Request() noexcept;
bool Requested() noexcept;

// First thing in main(): a game started by StartAgain waits here for the one that started it to end, so its files,
// sound device and screen mode are free.
void WaitForPreviousRun() noexcept;

// Last thing in main(), after a clean shutdown with Requested(). On Linux it doesn't return when it works (the
// process becomes the new game). False when the game couldn't be started.
bool StartAgain() noexcept;

} // namespace GameRestart
