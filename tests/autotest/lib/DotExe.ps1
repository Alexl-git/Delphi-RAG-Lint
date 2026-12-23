<#
  DotExe.ps1 -- 1.67 DOTFIX. Prints the full path of Graphviz dot.exe, or prints NOTHING when none is found.
  ONE lookup order for every runner (the engine walks the same one, minus the developer folder: no developer path ships):
    1. env DRAGLINT_DOT (process, then the user / machine value: a process started before the owner set it does not see it)
    2. settings.json "dot" key ($APPDATA\drag-lint\settings.json)
    3. dot.exe on PATH (process PATH, then the user / machine PATH)
    4. known folders: %ProgramFiles%\Graphviz\bin (and C:\Program Files\Graphviz\bin), then C:\Projects\GraphWiz\*\bin, newest version first
  A step that names a file which is missing falls through to the next step.
  Call as:  $Dot = & "$PSScriptRoot\lib\DotExe.ps1"   ; if (-not $Dot) { SKIP with a reason, exit 0 }
  The parameters exist so a guard can drive every step hermetically (the DOTFIX runner is now the DLTester twin DLT.Ps2509.Dotfix, which drives DLT.DotExe.DotExeWalk; this helper has no caller left and goes with PSLIB26).
#>
param(
  [string]$EnvValue = $null,
  [string]$SettingsPath = $(if ($env:APPDATA) { Join-Path $env:APPDATA 'drag-lint\settings.json' } else { '' }),
  [string]$PathValue = $null,
  [string[]]$KnownDirs = @((Join-Path $env:ProgramFiles 'Graphviz\bin'), 'C:\Program Files\Graphviz\bin'),
  [string[]]$GraphWizRoots = @('C:\Projects\GraphWiz')
)
$ErrorActionPreference = 'Stop'
function Test-Leaf([string]$p) { $p -and (Test-Path -LiteralPath $p -PathType Leaf) }
function Get-Scoped([string]$Name) {
  foreach ($s in 'Process', 'User', 'Machine') { $v = [Environment]::GetEnvironmentVariable($Name, $s); if ($v) { return $v } }
  ''
}

if ($null -eq $EnvValue) { $EnvValue = Get-Scoped 'DRAGLINT_DOT' }
if (Test-Leaf $EnvValue) { $EnvValue; return }

if ($SettingsPath -and (Test-Path -LiteralPath $SettingsPath -PathType Leaf)) {
  $v = try { [string]((Get-Content -LiteralPath $SettingsPath -Raw | ConvertFrom-Json | ForEach-Object { $_ }).dot) } catch { '' }
  if (Test-Leaf $v) { $v; return }
}

if ($null -eq $PathValue) {
  $PathValue = (@('Process', 'User', 'Machine' | ForEach-Object { [Environment]::GetEnvironmentVariable('PATH', $_) }) | Where-Object { $_ }) -join ';'
}
foreach ($d in ($PathValue -split ';')) {
  if (-not $d.Trim()) { continue }
  $c = Join-Path $d.Trim().Trim('"') 'dot.exe'
  if (Test-Leaf $c) { $c; return }
}

foreach ($d in $KnownDirs) {
  $c = Join-Path $d 'dot.exe'
  if (Test-Leaf $c) { $c; return }
}

foreach ($root in $GraphWizRoots) {
  if (-not (Test-Path -LiteralPath $root -PathType Container)) { continue }
  $cands = Get-ChildItem -LiteralPath $root -Directory | ForEach-Object {
    $dot = Join-Path $_.FullName 'bin\dot.exe'
    if (Test-Leaf $dot) {
      $ver = [version]'0.0'
      if ($_.Name -match '(\d+(\.\d+){0,3})') { $s = $Matches[1]; $ver = [version]$(if ($s.Contains('.')) { $s } else { "$s.0" }) }
      [pscustomobject]@{ Ver = $ver; Dot = $dot }
    }
  }
  $best = @($cands | Sort-Object Ver -Descending | Select-Object -First 1)
  if ($best.Count -gt 0) { $best[0].Dot; return }
}
