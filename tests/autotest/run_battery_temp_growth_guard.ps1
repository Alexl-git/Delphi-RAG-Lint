<#
  run_battery_temp_growth_guard.ps1 -- v1511 HYG H01: the battery must not leave work dirs behind.

  Every engine-copying guard used to leave a ~100 MB dir per run (INBOX-test-battery-leaks-engine-copies:
  ~12 GB found on one disk). This is the battery-level net.

  Modes
    (no argument)        self-test: positive control (a planted dir IS reported as growth) and negative
                         control (no new dir = no growth). This is what the battery enumerates.
    -Snapshot <file>     write the names of the watched dirs to <file>   (run_battery.ps1 calls this at start)
    -Compare  <file>     list watched dirs not in <file>; exit 1 on any (run_battery.ps1 calls this at the end)
  Watched: C:\TEMP and %TEMP% children named drag-lint-*, draglint_*, draglint-*, drag_lint_*, reparse_guard_*, dl-*
  (dl-*: 1.69 INBOX3, INBOX-test-temp-dl-folder-leak -- 592 test folders had piled up in %TEMP%),
  excluding drag-lint-hermetic (a bounded cache: Get-HermeticEngine keeps the newest 3), drag-lint-cache*, and the
  build caches draglint_firedacload / draglint_glyphdecode (lib\FireDacLoad.ps1, lib\GlyphDecodeCheck.ps1: one helper
  exe per source hash, reused across runs on purpose; v152 DDFIX5), and the two fixed-name compiler folders
  draglint_checkunit (the engine's check-unit: one cfg + dcu folder, overwritten by every run) and draglint_fixture_dcu
  (fixtures\build_fixture_exe.bat): one folder each whatever the number of runs, so they cannot grow. Both counted as new
  on a battery with a fresh TEMP (1.69 rehearsal). The names are matched whole: draglint_checkunit_x still counts.
  Another session writing to C:\TEMP during the run counts as growth; the message names the dirs so it can be judged.
#>
[CmdletBinding()]
param([string]$Snapshot = '', [string]$Compare = '')
$ErrorActionPreference = 'Stop'
$Roots = @('C:\TEMP', [IO.Path]::GetTempPath().TrimEnd('\')) | Select-Object -Unique
function Get-Watched {
  @(foreach ($r in $Roots) {
      if (Test-Path -LiteralPath $r) {
        Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue |
          Where-Object { $_.Name -match '^(drag-lint-|draglint_|draglint-|drag_lint_|reparse_guard_|dl-)' -and $_.Name -notmatch '^(drag-lint-(hermetic|cache)|draglint_(firedacload|glyphdecode|checkunit|fixture_dcu)$)' } |
          ForEach-Object { $_.FullName }
      }
    }) | Sort-Object -Unique
}
function Get-Growth([string]$File) {
  $before = @(Get-Content -LiteralPath $File -ErrorAction Stop | Where-Object { $_ })
  @(Get-Watched | Where-Object { $before -notcontains $_ })
}
if ($Snapshot) { [IO.File]::WriteAllLines($Snapshot, [string[]]@(Get-Watched)); Write-Host "snapshot: $((Get-Watched).Count) watched dir(s) -> $Snapshot"; exit 0 }
if ($Compare) {
  $g = Get-Growth $Compare
  if ($g.Count -eq 0) { Write-Host 'TEMP GROWTH GUARD: PASS (no new work dirs)' -ForegroundColor Green; exit 0 }
  Write-Host "TEMP GROWTH GUARD: FAIL -- $($g.Count) new work dir(s) left behind:" -ForegroundColor Red
  $g | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
  exit 1
}
$script:fail = $false
function Check($n, $ok) { Write-Host ("[{0}] {1}" -f @('FAIL','PASS')[[int][bool]$ok], $n) -ForegroundColor @('Red','Green')[[int][bool]$ok]; if (-not $ok) { $script:fail = $true } }
$snap = Join-Path ([IO.Path]::GetTempPath()) ("growth-guard-snap-$PID.txt")
$plant = Join-Path ([IO.Path]::GetTempPath()) ("drag-lint-growthprobe-$PID")
$plantDl = Join-Path ([IO.Path]::GetTempPath()) ("dl-growthprobe-$PID")
$plantCu = Join-Path ([IO.Path]::GetTempPath()) ("draglint_checkunit_probe-$PID")
try {
  [IO.File]::WriteAllLines($snap, [string[]]@(Get-Watched))
  Check 'N1 negative control: nothing planted -> no growth (other sessions may add dirs; re-run if this names a foreign dir)' ((Get-Growth $snap | Where-Object { ($_ -ne $plant) -and ($_ -ne $plantDl) -and ($_ -ne $plantCu) }).Count -eq 0)
  [void][IO.Directory]::CreateDirectory($plant)
  Check 'P1 positive control: a planted drag-lint-* dir IS reported as growth' ((Get-Growth $snap) -contains $plant)
  [void][IO.Directory]::CreateDirectory($plantDl)
  Check 'P2 positive control: a planted dl-* dir IS reported as growth' ((Get-Growth $snap) -contains $plantDl)
  [void][IO.Directory]::CreateDirectory($plantCu)
  Check 'P3 positive control: draglint_checkunit_* (not the one fixed folder) IS reported as growth' ((Get-Growth $snap) -contains $plantCu)
} finally {
  if (Test-Path -LiteralPath $plant) { [IO.Directory]::Delete($plant, $true) }
  if (Test-Path -LiteralPath $plantDl) { [IO.Directory]::Delete($plantDl, $true) }
  if (Test-Path -LiteralPath $plantCu) { [IO.Directory]::Delete($plantCu, $true) }
  if (Test-Path -LiteralPath $snap) { [IO.File]::Delete($snap) }
}
if ($script:fail) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0