<#
  smoke-engine.ps1 -EngineDir <dir>[,<dir>...] -- does a packed engine work on a clean machine? (1.69.1)

  WHY: every Win32 archive up to 1.68.3 held an x86 sqlite3.dll of 2015 (no FTS5): `index` ended with exit 3.
  The pack copied the file, nobody ran it. This script runs EVERY engine it is given.

  WHAT, per engine folder: copies drag-lint.exe, its *.dll and rules\ into a private work folder and runs them there
  with a private TEMP / LOCALAPPDATA and a PATH of System32 only (a DLL missing from the archive is not found by
  luck), on a copy of docs\examples\circular-uses-demo: --version, index, query --name, query --text,
  query --text --substring, cycles, lint, lint-all, and font-replace on a form it writes (2.13: only the Win32 engine crashed there). Each step has a time limit; a hang is a failure.
  Checked: exit codes, "FTS5 unavailable" never printed, 2 files indexed, at least one hit for every question,
  exactly 1 circular unit group. With two or more folders every count (and the version) must be EQUAL to the first.
  The engine folders themselves are only read.

  Usage: & build\smoke-engine.ps1 -EngineDir C:\x\win64,C:\x\win32 [-WorkDir <new folder>] [-TimeoutSec 120]
  Exit 0 = all engines work and agree; 1 = not (one SMOKE FAIL line per problem); 2 = missing input.
  Called by build\pack-lint-release.ps1 and build\stage-installer-engine.ps1. Test: DLTester area v1691win32sql.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string[]] $EngineDir,
  [string] $WorkDir    = '',
  [int]    $TimeoutSec = 120
)
$ErrorActionPreference = 'Stop'
$null = & (Join-Path $PSScriptRoot '..\tools\lib\WorkTemp.ps1') # TEMP is never the user temp folder
$demo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\docs\examples\circular-uses-demo'))
if ($WorkDir -eq '') { $WorkDir = Join-Path ([IO.Path]::GetTempPath()) ('dl-smoke-' + $PID + '-' + [guid]::NewGuid().ToString('N').Substring(0, 8)) }
foreach ($p in @($demo) + @($EngineDir | ForEach-Object { Join-Path $_ 'drag-lint.exe' })) {
  if (-not (Test-Path -LiteralPath $p)) { Write-Host "SMOKE: missing input: $p" -ForegroundColor Red; exit 2 }
}
if (Test-Path -LiteralPath $WorkDir) { Write-Host "SMOKE: -WorkDir exists already: $WorkDir" -ForegroundColor Red; exit 2 }

$script:problems = New-Object System.Collections.Generic.List[string]

function Invoke-Step([string]$Root, [string]$Label, [string[]]$Arguments, [int[]]$OkExit) {
  $si = New-Object System.Diagnostics.ProcessStartInfo (Join-Path $Root 'engine\drag-lint.exe')
  foreach ($a in $Arguments) { $si.ArgumentList.Add($a) }
  $si.UseShellExecute = $false; $si.CreateNoWindow = $true
  $si.RedirectStandardOutput = $true; $si.RedirectStandardError = $true
  $si.WorkingDirectory = $Root
  $si.Environment['TEMP'] = "$Root\tmp"; $si.Environment['TMP'] = "$Root\tmp"; $si.Environment['LOCALAPPDATA'] = "$Root\local"
  $si.Environment['PATH'] = "$env:SystemRoot\System32;$env:SystemRoot"
  $p = [System.Diagnostics.Process]::Start($si)
  try {
    $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
      $p.Kill($true); $p.WaitForExit()
      $script:problems.Add("${Label}: no answer within $TimeoutSec s (stopped)")
      return $null
    }
    $p.WaitForExit()
    $all = $so.Result + "`n" + $se.Result
    if ($all -match 'FTS5 unavailable') { $script:problems.Add("${Label}: FTS5 unavailable in sqlite3.dll") }
    if ($OkExit -notcontains $p.ExitCode) {
      $last = @($all -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -Last 1
      $script:problems.Add("${Label}: exit $($p.ExitCode): $last")
      return $null
    }
    return $so.Result
  } finally { $p.Dispose() }
}

# The number of rows of a --json array answer; -1 = the step failed or the answer is no JSON (reported once).
function Get-RowCount([string]$Label, $Text) {
  if ($null -eq $Text) { return -1 }
  try { return @(ConvertFrom-Json -InputObject $Text).Count }
  catch { $script:problems.Add("${Label}: the answer is not JSON"); return -1 }
}

function Get-EngineCounts([string]$Dir, [string]$Root) {
  foreach ($d in 'engine', 'demo', 'tmp', 'local') { [void][IO.Directory]::CreateDirectory("$Root\$d") }
  Copy-Item -LiteralPath (Join-Path $Dir 'drag-lint.exe') -Destination "$Root\engine"
  Copy-Item -Path (Join-Path $Dir '*.dll') -Destination "$Root\engine"
  if (Test-Path -LiteralPath (Join-Path $Dir 'rules')) { Copy-Item -LiteralPath (Join-Path $Dir 'rules') -Destination "$Root\engine" -Recurse }
  Copy-Item -Path (Join-Path $demo '*.pas') -Destination "$Root\demo"
  $db = "$Root\demo.sqlite"
  $c = [ordered]@{}
  $c['version'] = "$(Invoke-Step $Root "$Dir --version" @('--version') 0)".Trim()
  $t = Invoke-Step $Root "$Dir index" @('index', "$Root\demo", '--db', $db) 0
  if ($null -eq $t) { return $c }   # every other question needs the index
  $m = [regex]::Match($t, 'Files: (\d+), Symbols: (\d+), Refs: (\d+)')
  if (-not $m.Success) { $script:problems.Add("$Dir index: no 'Files: n, Symbols: n, Refs: n' line"); return $c }
  $c['files'] = [int]$m.Groups[1].Value; $c['symbols'] = [int]$m.Groups[2].Value; $c['refs'] = [int]$m.Groups[3].Value
  $c['query --name']             = Get-RowCount "$Dir query --name" (Invoke-Step $Root "$Dir query --name" @('query', '--name', 'TOrder', '--db', $db, '--json') 0)
  $c['query --text']             = Get-RowCount "$Dir query --text" (Invoke-Step $Root "$Dir query --text" @('query', '--text', 'order', '--db', $db, '--json') 0)
  $c['query --text --substring'] = Get-RowCount "$Dir query --substring" (Invoke-Step $Root "$Dir query --substring" @('query', '--text', 'rder', '--substring', '--db', $db, '--json') 0)
  $t = Invoke-Step $Root "$Dir cycles" @('cycles', '--db', $db) 0, 1
  $m = [regex]::Match("$t", '(?m)^(\d+) circular unit group')
  $c['cycles']   = if ($m.Success) { [int]$m.Groups[1].Value } else { -1 }
  $c['lint']     = Get-RowCount "$Dir lint" (Invoke-Step $Root "$Dir lint" @('lint', "$Root\demo\Orders.pas", '--json') 0, 1)
  $c['lint-all'] = Get-RowCount "$Dir lint-all" (Invoke-Step $Root "$Dir lint-all" @('lint-all', '--db', $db, '--enable', 'circular-uses', '--json') 0, 1)
  [void][IO.Directory]::CreateDirectory("$Root\fonts")
  [IO.File]::WriteAllText("$Root\fonts\uFont.pas", "unit uFont;`r`ninterface`r`nuses Vcl.Forms, Vcl.StdCtrls;`r`ntype`r`n  TFontForm = class(TForm)`r`n    Name1: TLabel;`r`n    procedure Paint2;`r`n  end;`r`nimplementation`r`n{`$R *.dfm}`r`nprocedure TFontForm.Paint2;`r`nbegin`r`n  Name1.Font.Name:= 'Tahoma';`r`n  Hint:= 'Tahoma';`r`nend;`r`nend.`r`n")
  [IO.File]::WriteAllText("$Root\fonts\uFont.dfm", "object FontForm: TFontForm`r`n  Font.Name = 'Tahoma'`r`n  object Name1: TLabel`r`n    Caption = 'Tahoma'`r`n  end`r`nend`r`n")
  $t = Invoke-Step $Root "$Dir font-replace" @('font-replace', '--root', "$Root\fonts", '--from', 'Tahoma', '--to', 'Arial', '--json') 0
  $c['font-replace'] = try { [int](ConvertFrom-Json -InputObject "$t").chosen } catch { -1 }
  if ($c['files'] -ne 2)  { $script:problems.Add("$Dir index: $($c['files']) files, expected 2") }
  if ($c['cycles'] -ne 1) { $script:problems.Add("$Dir cycles: $($c['cycles']) circular groups, expected 1") }
  foreach ($k in 'symbols', 'refs', 'query --name', 'query --text', 'query --text --substring', 'lint-all', 'font-replace') {
    if ($c[$k] -lt 1) { $script:problems.Add("$Dir ${k}: nothing found") }
  }
  if ($c['lint'] -lt 0) { $script:problems.Add("$Dir lint: no answer") }
  return $c
}

$first = $null
try {
  $n = 0
  foreach ($dir in $EngineDir) {
    $n++
    $before = $script:problems.Count
    $counts = Get-EngineCounts $dir (Join-Path $WorkDir "e$n")
    Write-Host ("  smoke {0}: {1}" -f $dir, (@($counts.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ', '))
    if ($null -eq $first) { $first = $counts; continue }
    if ($script:problems.Count -gt $before) { continue }
    foreach ($k in $first.Keys) {
      if ("$($first[$k])" -ne "$($counts[$k])") { $script:problems.Add("${dir}: $k is $($counts[$k]), $($EngineDir[0]) says $($first[$k])") }
    }
  }
} finally {
  if (Test-Path -LiteralPath $WorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "  smoke: left behind $WorkDir ($($_.Exception.Message))" } }
}
if ($script:problems.Count) {
  foreach ($p in $script:problems) { Write-Host "SMOKE FAIL $p" -ForegroundColor Red }
  exit 1
}
Write-Host ("SMOKE OK: {0} engine(s)" -f $EngineDir.Count)
exit 0
