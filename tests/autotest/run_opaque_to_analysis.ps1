# Guard: opaque-to-analysis (1.42 lane opaque, project-wide, OFF by default; INBOX-new-rules-from-graph-and-converter-facts C2).
#
# Fixture tests\lint-project\opaque-to-analysis:
#   lib\System.SysUtils.pas, lib\System.Classes.pas   stand-in platform library
#   proj\uOpaque.pas  TWorker.HitOpaque            -> FIRES (6 of 7: procedural values; the library Format is left out)
#                     TWorker.HitAtThreshold       -> FIRES (3 of 5 = exactly 60 percent, exactly 3 calls)
#                     TWorker.QuietJustBelowShare  -> silent (3 of 6 = 50 percent)
#                     TWorker.QuietLibraryOnly     -> silent (typed library receiver, project type inheriting a library member,
#                                                     inherited bare member, library head, casts, library routine, intrinsic)
#                     TWorker.QuietMostlyResolved  -> silent (3 of 11: not predominantly)
#                     TWorker.QuietTooFew          -> silent (2 of 2: below the minimum count)
#                     TWorker.QuietAllResolved     -> silent (nothing opaque)
#                     FP-F2 (1.67): QuietWithMembers / QuietLocalTyped / QuietQualifiedCast / QuietStringHelper /
#                     QuietLowerCase / QuietForIn -> silent (with-members, library-typed locals, unit-qualified casts,
#                     intrinsic-type helpers, case-mismatched library names, for-in enumerator calls);
#                     TWorker.HitLocalInWith -> FIRES (a project-typed local whose type declares the members)
# Runs: --rule (fires), default lint-all (OFF), --enable (ON), no library index (SILENT: every library call would read as opaque),
# and a project indexed WITH --library-db (stored external_target: the same two findings).
# Positive control: an engine without the rule reports 0 findings and fails the "fires" checks.
# Usage: pwsh -File tests/autotest/run_opaque_to_analysis.ps1 [-Exe <path>]
[CmdletBinding()]
param([string]$Exe = '',
      [string]$WorkDir = "$env:TEMP\drag-lint-opaque-$PID")
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
$ErrorActionPreference = 'Stop'
$Rule = 'opaque-to-analysis'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok) {
  if ($Ok) { Write-Host "  [PASS] $Name" -ForegroundColor Green } else { Write-Host "  [FAIL] $Name" -ForegroundColor Red; $script:Failed = $true }
}
function Lint([string[]]$LintArgs) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe lint-all @LintArgs --format json 2>$null }
  $txt = ($raw -join "`n"); $b = $txt.IndexOf('[')
  $f = @(); if ($b -ge 0) { try { $f = @(($txt.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) } catch { $f = @() } }
  return ,@($f | Where-Object { $_.rule -eq $Rule })
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$src = Join-Path $PSScriptRoot '..\lint-project\opaque-to-analysis'
New-Item -ItemType Directory -Force $WorkDir | Out-Null
try {
  foreach ($d in 'proj', 'lib') {
    New-Item -ItemType Directory -Force (Join-Path $WorkDir $d) | Out-Null
    Get-ChildItem (Join-Path $src $d) -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $WorkDir $d) -Force }
  }
  $db  = Join-Path $WorkDir 'fx.sqlite'
  $lib = Join-Path $WorkDir 'lib.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index (Join-Path $WorkDir 'lib') --db $lib 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'library index exits 0' ($LASTEXITCODE -eq 0)
  & { $ErrorActionPreference = 'Continue'; & $Exe index (Join-Path $WorkDir 'proj') --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'project index exits 0' ($LASTEXITCODE -eq 0)
  $pas = Get-Content (Join-Path $WorkDir 'proj\uOpaque.pas')
  $line = 0
  for ($i = 0; $i -lt $pas.Count; $i++) { if ($pas[$i] -match '^procedure TWorker\.HitOpaque') { $line = $i + 1 } }

  # positive-control: opaque-to-analysis
  $f = Lint @('--db', $db, '--db', $lib, '--rule', $Rule)
  $f | ForEach-Object { Write-Host ("    {0}:{1} {2}" -f (Split-Path $_.file_path -Leaf), $_.start_line, $_.message) -ForegroundColor DarkGray }
  Check 'positive: TWorker.HitOpaque fires' (@($f | Where-Object { $_.message -match 'HitOpaque' }).Count -eq 1)
  Check 'positive: TWorker.HitAtThreshold fires (3 of 5)' (@($f | Where-Object { $_.message -match 'HitAtThreshold: 3 of 5\b' }).Count -eq 1)
  Check 'finding sits on the implementation line' (@($f | Where-Object { [int]$_.start_line -eq $line }).Count -eq 1)
  Check 'negative: every Quiet* routine silent' (@($f | Where-Object { $_.message -match 'Quiet' }).Count -eq 0)
  Check 'positive: HitLocalInWith fires (project-typed local in a with, FP-F2)' (@($f | Where-Object { $_.message -match 'HitLocalInWith: 3 of 3\b' }).Count -eq 1)
Check 'exactly three findings' ($f.Count -eq 3)
  Check 'message states the numbers (6 of 7)' (@($f | Where-Object { $_.message -match 'HitOpaque: 6 of 7\b' }).Count -eq 1)
  Check 'message names the opaque calls' (@($f | Where-Object { $_.message -match 'ACb, FCb' }).Count -eq 1)
  Check 'message states what is blind' (@($f | Where-Object { $_.message -match 'impact' -and $_.message -match 'call tree' -and $_.message -match 'dead-code' }).Count -eq 3)
  Check 'severity is info' (($f.Count -gt 0) -and (@($f | Where-Object { $_.severity -ne 'info' }).Count -eq 0))

  $off = Lint @('--db', $db, '--db', $lib)
  Check 'negative: OFF by default in a plain lint-all' ($off.Count -eq 0)
  $on = Lint @('--db', $db, '--db', $lib, '--enable', $Rule)
  Check 'positive: --enable turns it on' ($on.Count -eq 3)

  $nolib = Lint @('--db', $db, '--library-db', 'none', '--rule', $Rule)
  Check 'negative: no library index -> silent' ($nolib.Count -eq 0)

  $one = & { $ErrorActionPreference = 'Continue'; & $Exe lint (Join-Path $WorkDir 'proj\uOpaque.pas') --db $db --library-db $lib --rule $Rule --json 2>$null }
  $oneF = @((($one -join "`n") | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ }) | Where-Object { $_.rule -eq $Rule }
  Check 'lint <file> --library-db: the same three findings' (@($oneF).Count -eq 3)

  $dbx = Join-Path $WorkDir 'fxlib.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index (Join-Path $WorkDir 'proj') --db $dbx --library-db $lib 2>&1 | ForEach-Object { "$_" } } | Out-Null
  $ext = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query "select count(*) from refs where external_target is not null" --db $dbx 2>$null } | Select-Object -Skip 2 -First 1
  Check 'control: the --library-db index stored external_target rows' ([int]$ext -gt 0)
  $st = Lint @('--db', $dbx, '--db', $lib, '--rule', $Rule)
  Check 'stored external_target: HitOpaque + HitAtThreshold (a library-aware index types and resolves HitLocalInWith)' (($st.Count -eq 2) -and (@($st | Where-Object { $_.message -match 'HitLocalInWith' }).Count -eq 0))
} finally { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }