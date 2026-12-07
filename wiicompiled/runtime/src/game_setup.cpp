#include "game_setup.h"

#include "aurora_events.h"
#include "file_browser.h"
#include "game_folder.h"
#include "game_restart.h"
#include "hle_stubs.h"
#include "launcher_helper.h"
#include "runtime_config.h"
#include "runtime_log.h"
#include "settings_overlay.h"

#include <aurora/window_owner.hpp>

#include <SDL3/SDL_dialog.h>
#include <SDL3/SDL_process.h>
#include <SDL3/SDL_timer.h>
#include <SDL3/SDL_video.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdlib>
#include <mutex>
#include <optional>
#include <thread>
#include <utility>
#include <vector>

extern std::atomic_bool g_auroraFrameActive;  // hle/vi.cpp

namespace GameSetup {
namespace {

// Which dialog answered (its userdata).
enum class Pick { Image, Folder };
constexpr Pick kPicks[] = {Pick::Image, Pick::Folder};

struct Shared {
    std::mutex mutex;
    State state;
    std::optional<std::pair<Pick, std::string>> picked;  // from the dialog's thread, taken by Run
    SDL_Process* job = nullptr;                           // the helper at work
};

// Never freed: a job's thread may still be finishing while the game exits.
Shared& S() {
    static Shared* shared = new Shared;
    return *shared;
}

// The dialog's answer, on whichever thread the system gives it.
void SDLCALL Picked(void* userdata, const char* const* files, int) {
    const Pick pick = *static_cast<const Pick*>(userdata);
    std::lock_guard lock(S().mutex);
    S().state.choosing = false;
    if (files == nullptr) {
        S().state.error = std::string("The ") + (pick == Pick::Folder ? "folder" : "file") + " dialog couldn't open: " +
                          SDL_GetError();
        return;
    }
    if (files[0] == nullptr) return;  // cancelled
    S().picked.emplace(pick, std::string(files[0]));
}

// A pick started from a controller: the overlay's own browser (file_browser.h), which a pad can drive.
void ShowBrowser(Pick pick) {
    const bool folder = pick == Pick::Folder;
    FileBrowser::Open(folder ? FileBrowser::Mode::Folder : FileBrowser::Mode::File,
                      folder ? "Choose the folder Dolphin extracted" : "Choose your disc image",
                      folder ? std::vector<std::string>{} : std::vector<std::string>{".iso", ".gcm", ".ciso"},
                      [pick](std::optional<std::string> chosen) {
                          std::lock_guard lock(S().mutex);
                          S().state.choosing = false;
                          if (chosen) S().picked.emplace(pick, std::move(*chosen));
                      });
}

// The system's file dialog for the mouse and keyboard, the overlay's browser for a controller. SDL's dialogs belong to
// the thread that owns the window (aurora's window owner on Windows).
void ShowDialog(Pick pick, bool pad) {
    {
        std::lock_guard lock(S().mutex);
        if (S().state.choosing || S().state.working || S().state.ready) return;
        S().state.choosing = true;
    }
    if (pad) {
        ShowBrowser(pick);
        return;
    }
    aurora::window_owner::submit([pick] {
        SDL_Window* window = SDL_GetKeyboardFocus();
        if (window == nullptr) {
            int count = 0;
            if (SDL_Window** windows = SDL_GetWindows(&count)) {
                if (count > 0) window = windows[0];
                SDL_free(windows);
            }
        }
        static const SDL_DialogFileFilter kGameCube[] = {{"GameCube disc images (*.iso, *.gcm, *.ciso)", "iso;gcm;ciso"},
                                                         {"All files", "*"}};
        void* tag = const_cast<Pick*>(&kPicks[static_cast<int>(pick)]);
        if (pick == Pick::Folder) {
            SDL_ShowOpenFolderDialog(&Picked, tag, window, nullptr, false);
        } else {
            SDL_ShowOpenFileDialog(&Picked, tag, window, kGameCube, 2, nullptr, false);
        }
    });
}

// The helper copies the game out of the image (launcher/Prepare.cs): "progress <0..1> <text>" lines, then exit code 0,
// or a line saying what went wrong and 1 (an error), 2 (the image is incomplete) or 3 (not the right disc).
void PrepareDisc(const std::string& image) {
    RT_LOGF(RT_TAG_RUNTIME, "setup: preparing %s\n", image.c_str());
    std::string said;
    const auto process = [](SDL_Process* running) {
        std::lock_guard lock(S().mutex);
        S().job = running;
    };
    const int code = LauncherHelper::Run({"--prepare", "--game=" + image}, false, process, [&](const std::string& text) {
        if (text.rfind("progress ", 0) == 0) {
            const size_t space = text.find(' ', 9);
            std::lock_guard lock(S().mutex);
            S().state.fraction = std::clamp(static_cast<float>(std::atof(text.substr(9, space - 9).c_str())), 0.0f, 1.0f);
            S().state.progress = space == std::string::npos ? std::string() : text.substr(space + 1);
        } else if (!text.empty()) {
            said = text.rfind("error ", 0) == 0 ? text.substr(6) : text;
        }
    });
    RT_LOGF(RT_TAG_RUNTIME, "setup: the helper ended with %d%s%s\n", code, said.empty() ? "" : ": ", said.c_str());
    std::lock_guard lock(S().mutex);
    State& state = S().state;
    state.working = false;
    state.progress.clear();
    state.fraction = 0.0f;
    if (code == 0) {
        state.ready = true;
    } else {
        state.error = code == -1         ? "The game's helper (FrightWorks-Unmasked) couldn't be started."
                      : !said.empty()    ? said
                                         : "Setting up the disc failed.";
    }
}

// Leaving the screen while a job runs (the window closed): the job stops too. Its half-copied folders are thrown away
// the next time.
struct StopJobOnExit {
    ~StopJobOnExit() {
        std::lock_guard lock(S().mutex);
        if (S().job != nullptr) SDL_KillProcess(S().job, true);
    }
};

// Starts what the player chose since the last frame: a folder is checked here, an image goes to the helper on a
// thread of its own.
void StartPicked() {
    std::optional<std::pair<Pick, std::string>> picked;
    {
        std::lock_guard lock(S().mutex);
        if (S().state.working) return;
        picked.swap(S().picked);
    }
    if (!picked) return;
    if (picked->first == Pick::Folder) {
        const std::string why = GameFolder::Use(RuntimeConfigFile::PathFromUtf8(picked->second));
        std::lock_guard lock(S().mutex);
        S().state.error = why;
        S().state.ready = why.empty();
        return;
    }
    std::lock_guard lock(S().mutex);
    State& state = S().state;
    state.error.clear();
    state.progress = "Starting";
    state.fraction = 0.0f;
    state.working = true;
    std::thread(PrepareDisc, picked->second).detach();
}

} // namespace

State Get() {
    std::lock_guard lock(S().mutex);
    return S().state;
}

void ChooseImage(bool pad) { ShowDialog(Pick::Image, pad); }
void ChooseFolder(bool pad) { ShowDialog(Pick::Folder, pad); }

bool Run(const std::string& problem) {
    {
        std::lock_guard lock(S().mutex);
        S().state.problem = problem;
        S().state.helperFound = !LauncherHelper::Path().empty();
    }
    RT_LOGF(RT_TAG_RUNTIME, "setup: no usable disc, showing the setup screen (helper: %s)\n",
            LauncherHelper::Path().empty() ? "not found" : RuntimeConfigFile::PathToUtf8(LauncherHelper::Path()).c_str());
    settings_overlay::ShowSetupScreen();
    StopJobOnExit stop;
    using Clock = std::chrono::steady_clock;
    Clock::time_point readyAt{};
    Clock::time_point next = Clock::now();
    for (;;) {
        StartPicked();

        UpdateAuroraAndProcessEvents();
        if (!g_auroraFrameActive.load(std::memory_order_acquire) && BeginAuroraFrame()) {
            g_auroraFrameActive.store(true, std::memory_order_release);
        }
        if (g_auroraFrameActive.load(std::memory_order_acquire)) {
            settings_overlay::Draw();
            VI_HLE_PresentFrame(/*presentedXfb=*/false, /*paceToRetrace=*/false);
        }

        // The disc is set up: a moment to read it, then the game starts again with it.
        if (Get().ready && GameRestart::Supported()) {
            if (readyAt == Clock::time_point{}) readyAt = Clock::now();
            if (Clock::now() - readyAt > std::chrono::milliseconds(1200)) {
                RT_LOGF(RT_TAG_RUNTIME, "setup: the disc is ready, starting again\n");
                return true;
            }
        }
        // About 60 frames a second: nothing here needs more.
        next += std::chrono::microseconds(16667);
        const Clock::time_point now = Clock::now();
        if (next > now) SDL_DelayPrecise(static_cast<Uint64>(std::chrono::duration_cast<std::chrono::nanoseconds>(next - now).count()));
        else next = now;
    }
}

} // namespace GameSetup
