#!/usr/bin/env bash
# Runs inside the container (tools/package-linux-docker.ps1 starts it). The source is a clone, kept in the /work volume
# with the toolchain and build folders, of the repository mounted read-only at /host-git, checked out at exactly the
# commit the caller names: the package is built from committed state, never from a working copy.
#   entry.sh [--shell | --run '<command>'] [package-linux.sh arguments]
# Environment: HOST_SHA (commit), HOST_BRANCH (its branch name, or empty when detached), FRIGHTWORKS_JOBS (optional).
# Mounts: /host-git (the repository's .git, read only), /ro/Disc (the extracted disc, read only), /out (the package).
set -euo pipefail

src=/work/src
mkdir -p /work
[[ -n "${HOST_SHA:-}" ]] || { echo "HOST_SHA is not set." >&2; exit 2; }

if [[ ! -d "$src/.git" ]]; then
    git clone --quiet --no-checkout --no-hardlinks /host-git "$src"
fi
cd "$src"
git tag -l | xargs -r git tag -d >/dev/null  # tags come from the host only (a test tag there must not outlive it here)
git fetch --quiet --force --no-tags /host-git '+refs/heads/*:refs/remotes/host/*' '+refs/tags/*:refs/tags/*'
if [[ -n "${HOST_BRANCH:-}" ]]; then
    git checkout --quiet --force -B "$HOST_BRANCH" "$HOST_SHA"
else
    git checkout --quiet --force --detach "$HOST_SHA"
fi
# launcher/ is a submodule (FrightWorks-launcher): its commit comes from the host's own copy of it, read only, so a
# launcher commit not pushed yet builds too: /host-git/modules/launcher in the main checkout,
# /host-git/worktrees/<name>/modules/launcher in a git worktree. GitHub (.gitmodules) only when no host copy has it.
if git ls-tree HEAD launcher | grep -q '^160000 '; then
    want="$(git rev-parse HEAD:launcher)"
    hosts=()
    for d in /host-git/modules/launcher /host-git/worktrees/*/modules/launcher; do [[ -d "$d" ]] && hosts+=("$d"); done
    if [[ ! -e launcher/.git ]]; then
        rm -rf launcher
        [[ ${#hosts[@]} -gt 0 ]] && git config submodule.launcher.url "${hosts[0]}"
        git -c protocol.file.allow=always submodule update --quiet --init launcher 2>/dev/null || true
    fi
    [[ -e launcher/.git ]] || git submodule update --quiet --init launcher  # GitHub
    for d in "${hosts[@]}"; do
        git -C launcher cat-file -e "$want^{commit}" 2>/dev/null && break
        git -C launcher fetch --quiet --force "$d" '+refs/heads/*:refs/remotes/host/*' '+refs/remotes/*:refs/remotes/host-remotes/*' HEAD || true
    done
    git -C launcher cat-file -e "$want^{commit}" 2>/dev/null || git -C launcher fetch --quiet origin || true
    git -C launcher checkout --quiet --force --detach "$want" ||
        { echo "The launcher commit $want isn't in the host's launcher/ submodule or on GitHub." >&2; exit 2; }
fi
echo "Building commit $(git rev-parse --short=12 HEAD) ($(git log -1 --format=%s)), branch ${HOST_BRANCH:-detached}"
echo "Tags on it: $(git tag --points-at HEAD | tr '\n' ' ')"

# The user's disc comes from the main checkout, mounted read only. game/ (main.dol from the disc, and the
# main_logic.dol the build writes) and the other folders the build writes (toolchain, Play, wiicompiled/generated and
# native-build-linux, dist) are this volume's own.
[[ -e /ro/Disc/DATA/sys/boot.bin ]] || { echo "/ro/Disc/DATA is not mounted." >&2; exit 2; }
ln -sfn /ro/Disc "$src/Disc"
mkdir -p "$src/game"

if [[ -z "${FRIGHTWORKS_JOBS:-}" ]]; then
    # About 1.5 GB of RAM per job for the compiler, at most one per core, at most 16.
    mem_gb=$(awk '/MemTotal/ {printf "%d", $2 / 1048576}' /proc/meminfo)
    jobs=$(( mem_gb * 2 / 3 )); (( jobs < 1 )) && jobs=1
    cores=$(nproc); (( jobs > cores )) && jobs=$cores
    (( jobs > 16 )) && jobs=16
    export FRIGHTWORKS_JOBS=$jobs
fi
echo "Jobs: $FRIGHTWORKS_JOBS"

if [[ "${1:-}" == "--shell" ]]; then
    shift
    exec bash "$@"
fi
if [[ "${1:-}" == "--run" ]]; then  # --run '<command>': a command in the clone, for checks (package-linux-docker.ps1 -Run)
    exec bash -c "${2:?--run needs a command}"
fi
exec tools/package-linux.sh --build --out /out "$@"
