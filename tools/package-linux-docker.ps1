# Builds the Linux release package (tools/package-linux.sh: dist\FrightWorks-Unmasked-<ver>-Linux-x64.tar.gz) in an
# Ubuntu 22.04 container, from Windows or any host with Docker (Docker Desktop must already be running; this script
# doesn't start it). From FrightWorks-no100f's.
#   powershell -ExecutionPolicy Bypass -File tools\package-linux-docker.ps1 [-Version <v>] [-Out <dir>] [-Jobs <n>]
#                                                                           [-Clean] [-Shell] [-Run '<bash command>']
# The package is built from the COMMITTED state of the current branch (the container clones the repository's .git and
# checks out HEAD), never from the working copy: commit first.
# Where things live:
#  - the Docker volume -Volume (default frightworks-unmasked-linux-build): the clone, the Linux toolchain (CMake, .NET
#    SDK), game\ and the build folders. It is kept between runs, so the second run reuses the toolchain and the compiled
#    code. -Clean removes the volume first (a build from nothing). Remove it by hand when done:
#    docker volume rm frightworks-unmasked-linux-build
#  - a read only mount of the main checkout's Disc\ (the extracted disc).
#  - -Out (default dist\): the finished .tar.gz.
# -Run '<bash command>' runs that in the clone (at the commit, with the toolchain and build folders) instead of
# packaging, for checks such as running the runtime tests. -Jobs caps the parallel compile jobs (default: RAM / 1.5 GB,
# at most 16 and the core count). -Shell opens a shell in the container instead of packaging (the volume is mounted at
# /work, the clone is /work/src).
[CmdletBinding()] param(
    [string]$Version, [string]$Out, [int]$Jobs = 0, [switch]$Clean, [switch]$Shell, [string]$Run,
    [string]$Volume = 'frightworks-unmasked-linux-build'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$image = 'frightworks-unmasked-linux-package:3'  # bump with a change to tools\linux-package\Dockerfile or entry.sh

& docker info --format '{{.ServerVersion}}' *> $null
if ($LASTEXITCODE -ne 0) { throw 'Docker is not running. Start Docker Desktop and run this again.' }

if (-not $Shell -and -not $Run -and (git -C $root status --porcelain --untracked-files=no)) {
    throw 'There are uncommitted changes to tracked files. The package is built from the last commit: commit them first.'
}
$sha = (git -C $root rev-parse HEAD).Trim()
$branch = (git -C $root rev-parse --abbrev-ref HEAD).Trim()
if ($branch -eq 'HEAD') { $branch = '' }
$gitDir = (git -C $root rev-parse --path-format=absolute --git-common-dir).Trim()
$mainRoot = Split-Path -Parent $gitDir

# The disc: a plain clone has Disc\ as an ordinary folder, a git worktree often as a link to the main checkout's (mount
# what the link points at; the main checkout is found from git, not from a fixed path).
function Resolve-Mount([string]$name) {
    foreach ($base in $root, $mainRoot) {
        $item = Get-Item -LiteralPath (Join-Path $base $name) -Force -ErrorAction SilentlyContinue
        if (-not $item) { continue }
        if ($item.LinkType -and $item.Target) { $item = Get-Item -LiteralPath ([string]($item.Target | Select-Object -First 1)) }
        return $item.FullName
    }
    return $null
}
$disc = Resolve-Mount 'Disc'
if (-not $disc -or -not (Test-Path -LiteralPath (Join-Path $disc 'DATA\sys\boot.bin'))) {
    throw 'No extracted disc in Disc\DATA. Build the game on Windows once (tools\build-scooby.ps1 extracts it), or extract it there.'
}

if (-not $Out) { $Out = Join-Path $root 'dist' }
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path

& docker build -q -t $image "$PSScriptRoot\linux-package" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'docker build failed' }
if ($Clean) { & docker volume rm -f $Volume | Out-Null }

$dockerArgs = @('run', '--rm', '-i', '-v', "${Volume}:/work", '-v', "${gitDir}:/host-git:ro", '-v', "${disc}:/ro/Disc:ro",
    '-v', "${Out}:/out", '-e', "HOST_SHA=$sha", '-e', "HOST_BRANCH=$branch")
if ($Jobs -gt 0) { $dockerArgs += @('-e', "FRIGHTWORKS_JOBS=$Jobs") }
if ($Shell) { $dockerArgs += '-t' }
$dockerArgs += $image
$args2 = @()
if ($Shell) { $args2 += '--shell' }
elseif ($Run) { $args2 += @('--run', $Run) }
elseif ($Version) { $args2 += @('--version', $Version) }
& docker @dockerArgs @args2
if ($LASTEXITCODE -ne 0) { throw "the container build failed (exit $LASTEXITCODE)" }
if (-not $Shell -and -not $Run) {
    Get-ChildItem -LiteralPath $Out -Filter '*-Linux-x64.tar.gz' | Sort-Object LastWriteTime |
        ForEach-Object { '  {0}  {1:N0} MB' -f $_.Name, ($_.Length / 1MB) }
}
