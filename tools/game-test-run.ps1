# Runs the game for a test without touching the desktop: no focus taken, no key presses, real pads ignored.
#   game-test-run.ps1 -Play <test Play folder> -OutDir <dir> [-Script <input script>] [-Shots <name@seconds,...>]
#                     [-Seconds 60] [-Family xbox|playstation|nintendo]
# -Script drives GameCube pad 1 (NO100F_INPUT_SCRIPT, read by pad.cpp): "time:BUTTONS[:hold]" entries, comma-separated,
#   time in ms after the game first reads input, hold in ms (default 150), buttons joined with + (A, B, PLUS = Start,
#   ONE = X, TWO = Y, MINUS = Z, UP, DOWN, LEFT, RIGHT). Example, the English main menu's Controls page with the intro
#   left to play: '20000:PLUS,23000:PLUS,28000:PLUS:250,32000:DOWN,32800:DOWN,33600:DOWN,34400:A'.
# -Shots saves the game window as <OutDir>\<name>.png at <seconds> after launch (shot-pid.ps1, PrintWindow: the window
#   may sit behind others). -Family forces a button-prompt family (BUTTON_ICONS). The game's output goes to
#   <OutDir>\stdout.log and stderr.log. The game is closed after -Seconds.
# Refuses the main checkout's Play (someone's game), a Config.toml that isn't muted with rumble off, and a running game.
param(
  [Parameter(Mandatory = $true)][string]$Play,
  [Parameter(Mandatory = $true)][string]$OutDir,
  [string]$Script = '',
  [string]$Shots = '',
  [double]$Seconds = 60,
  [ValidateSet('', 'xbox', 'playstation', 'nintendo')][string]$Family = ''
)
$ErrorActionPreference = 'Stop'
$exeName = 'FrightWorks-Unmasked-Game'
$Play = (Resolve-Path $Play).Path.TrimEnd('\')
$exe = Join-Path $Play "$exeName.exe"
if (-not (Test-Path $exe)) { throw "no $exeName.exe in $Play" }

# The main checkout is the first worktree git lists; its Play is the human's game.
$main = (& git -C $PSScriptRoot worktree list --porcelain | Select-Object -First 1) -replace '^worktree ', ''
if ($main -and ((Join-Path ($main -replace '/', '\') 'Play') -ieq $Play)) {
  throw "$Play is the main checkout's Play: test from a worktree or a copy"
}
$config = Join-Path $Play 'UserData\Config.toml'
$text = if (Test-Path $config) { Get-Content -Raw $config } else { '' }
if ($text -notmatch '(?m)^\s*muted\s*=\s*true' -or $text -notmatch '(?m)^\s*rumble\s*=\s*false') {
  throw "$config must have [audio] muted = true and [controller] rumble = false"
}
if (Get-Process $exeName -ErrorAction SilentlyContinue) { throw 'a game is already running' }

$plan = @()
foreach ($s in $Shots.Split(',', [StringSplitOptions]::RemoveEmptyEntries)) {
  $name, $at = $s.Trim().Split('@')
  if (-not $at) { throw "shot '$s' needs name@seconds" }
  $plan += [pscustomobject]@{ Name = $name; At = [double]$at }
}
New-Item -ItemType Directory -Force $OutDir | Out-Null
$shotPid = Join-Path $PSScriptRoot 'shot-pid.ps1'

$vars = @{
  NO100F_INPUT_SCRIPT = $Script                               # pad 1, nothing pressed when empty
  SDL_WINDOW_ACTIVATE_WHEN_SHOWN = '0'                         # shown without taking focus
  SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT = '0xDEAD/0xBEEF'   # an ID no controller has: real pads don't reach it
  BUTTON_ICONS = $Family
}
$saved = @{}
foreach ($k in $vars.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k, 'Process') }
try {
  foreach ($k in $vars.Keys) {
    $v = if ($vars[$k]) { $vars[$k] } else { $null }
    if ($k -eq 'NO100F_INPUT_SCRIPT' -and -not $v) { $v = ' ' }  # set but empty still claims pad 1
    [Environment]::SetEnvironmentVariable($k, $v, 'Process')
  }
  $g = Start-Process $exe -WorkingDirectory $Play -PassThru -RedirectStandardOutput (Join-Path $OutDir 'stdout.log') `
    -RedirectStandardError (Join-Path $OutDir 'stderr.log')
} finally {
  foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k], 'Process') }
}
$t0 = Get-Date
foreach ($p in ($plan | Sort-Object At)) {
  $wait = $p.At - ((Get-Date) - $t0).TotalSeconds
  if ($wait -gt 0) { Start-Sleep -Milliseconds ([int]($wait * 1000)) }
  if ($g.HasExited) { "the game exited (code $($g.ExitCode)) before shot $($p.Name)"; break }
  $out = Join-Path $OutDir "$($p.Name).png"
  $result = & powershell -NoProfile -ExecutionPolicy Bypass -File $shotPid -ProcessId $g.Id -Out $out
  if (Test-Path $out) { "shot $($p.Name) at {0:N1} s" -f ((Get-Date) - $t0).TotalSeconds } else { "no shot $($p.Name): $result" }
}
$wait = $Seconds - ((Get-Date) - $t0).TotalSeconds
if ($wait -gt 0 -and -not $g.HasExited) { Start-Sleep -Milliseconds ([int]($wait * 1000)) }
if ($g.HasExited) { "the game exited (code $($g.ExitCode))" }
else {
  $g.CloseMainWindow() | Out-Null
  if ($g.WaitForExit(10000)) { 'closed' } else { Stop-Process -Id $g.Id -Force; 'killed (no exit within 10 s)' }
}
