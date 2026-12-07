#pragma once

#include <string>

// The setup screen: the F10 board with one page, shown before the game loads anything, when the game started with no
// usable disc (game_folder.h). It asks for the player's disc, for a zip copy and for an installed one alike.
// A disc image is set up by the game's helper with no window (launcher/Prepare.cs, `--prepare --game=<image>`); a
// folder Dolphin extracted is checked and saved here. Then the game starts again (game_restart.h).
namespace GameSetup {

struct State {
    bool helperFound = false;  // the helper is beside the game: images can be set up
    bool choosing = false;     // a file or folder dialog (or the controller browser) is open
    bool working = false;      // the helper is setting up an image
    float fraction = 0.0f;     // of the work, while it runs
    std::string progress;      // what it is doing, while it runs
    std::string problem;       // what was wrong with the game folder at start ("" when none was set up)
    std::string error;         // why the last choice didn't work
    bool ready = false;        // the disc is set up: the game starts again
};

State Get();

// A disc image (.iso, .gcm, .ciso), then the helper sets it up. `pad`: the choice came from a controller, so the
// overlay's browser (file_browser.h) opens instead of the system's file dialog, which a pad can't drive.
void ChooseImage(bool pad);
// A folder Dolphin extracted the disc to; `pad` as for ChooseImage.
void ChooseFolder(bool pad);

// Shows the setup screen until the disc is set up, after aurora_initialize and before the game's code is loaded.
// `problem`: GameFolder::Check's. True when the game should start again (GameRestart). Where the game can't restart
// itself the screen stays, saying to start it again. Quitting (F10's Quit, closing the window) leaves as it does in
// game.
bool Run(const std::string& problem);

} // namespace GameSetup
