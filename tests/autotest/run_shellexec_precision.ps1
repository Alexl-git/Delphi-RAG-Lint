<#
  run_shellexec_precision.ps1 -- `unsafe-shellexecute` must separate a benign
  Explorer open from actual command injection.

  WHY THIS EXISTS
  ---------------
  The rule fired `error` on real user code:

      ShellExecute(Handle, 'open', PChar(FConfigService.DataFolder), nil, nil, SW_SHOWNORMAL);

  which opens a config-derived folder in Explorer. It was flagged because lpFile
  is not a string literal -- but with lpParameters nil and lpOperation the
  literal 'open' there is no command line at all, so CWE-78 cannot occur. An
  `error` on a pervasive benign idiom is worse than no rule: it teaches people
  to ignore the rule, and the owner's standard is that a large finding count IS
  the defect, to be fixed in the rule rather than suppressed per site.

  THE PAIRING IS THE WHOLE POINT
  ------------------------------
  Every SAFE_ case and every UNSAFE_ case lives in ONE fixture file and is
  asserted in ONE run. A change that silenced the false positives by weakening
  the rule into uselessness would turn the SAFE_ assertions green -- and only
  the UNSAFE_ assertions, checked at the same time, say whether the rule still
  does its job. Neither half means anything alone.

  IT ALSO PINS A FALSE NEGATIVE THE FIXTURE FOUND
  -----------------------------------------------
  While building this, the probe showed the rule NEVER flagged

      ShellExecute(0, 'open', 'cmd.exe', PChar(pArgs), nil, SW_SHOWNORMAL);

  -- command injection in its purest form -- because the rule only ever
  inspected lpFile, and 'cmd.exe' is a literal. The one call that most deserved
  an error got none. Check 3 exists so narrowing the rule cannot quietly trade
  a false positive for a false negative.

  Exit code: 0 on full pass, 1 on any failure.

  Usage: pwsh -File tests\autotest\run_shellexec_precision.ps1
#>
[CmdletBinding()]
param(
  [string] $Exe = ''
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build

$ErrorActionPreference = 'Stop'
$script:Failed = $false

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $status = if ($Ok) { 'PASS' } else { 'FAIL' }
  $color  = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $status, $Name, $Detail) -ForegroundColor $color
  if (-not $Ok) { $script:Failed = $true }
}

Write-Host '== unsafe-shellexecute: precision ==' -ForegroundColor Cyan

if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: engine not found at $Exe" -ForegroundColor Red; exit 1 }
$Exe     = (Resolve-Path $Exe).Path
$Fixture = (Resolve-Path "$PSScriptRoot\fixtures\shellexec\uShellExec.pas").Path

$errFile = Join-Path ([IO.Path]::GetTempPath()) ("draglint-shellexec-" + [Guid]::NewGuid().ToString('N') + ".txt")
$out = & { $ErrorActionPreference = 'Continue'; $dlErrFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($errFile); [IO.File]::WriteAllText($dlErrFile, ''); & $Exe lint $Fixture --rule unsafe-shellexecute 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { [IO.File]::AppendAllText($dlErrFile, "$_" + [Environment]::NewLine) } else { $_ } } }
$rc  = $LASTEXITCODE
$text = ($out -join "`n")
Remove-Item -LiteralPath $errFile -Force -ErrorAction SilentlyContinue

# The lint prints "<file>(<line>): [severity] <rule>: <message>" or
# "<file>:<line>:<col>  [severity] <rule>: <message>" depending on formatter;
# match the line number either way.
function FlaggedLineOf([string]$RoutineName) {
  $src = Get-Content -LiteralPath $Fixture
  $idx = [Array]::FindIndex([string[]]$src, [Predicate[string]]{
    param($l) $l -match ('^procedure TShellExecProbe\.' + $RoutineName + '\b') })
  if ($idx -lt 0) { return -1 }
  # the call is the line after 'begin', i.e. two lines below the header
  for ($i = $idx; $i -lt [Math]::Min($idx + 6, $src.Count); $i++) {
    if ($src[$i] -match '(ShellExecute|WinExec)\s*\(') { return $i + 1 }
  }
  return -1
}

function SeverityAt([int]$Line) {
  if ($Line -lt 1) { return '' }
  foreach ($l in ($text -split "`n")) {
    if ($l -match ("[\(:]" + $Line + "[\):]") -and $l -match '\[(error|warning|info)\]') { return $Matches[1] }
  }
  return ''
}
function IsFlagged([int]$Line) { return (SeverityAt $Line) -ne '' }

Write-Host ''
Write-Host "-- lint output ($rc finding pass) --" -ForegroundColor DarkGray
$text -split "`n" | Where-Object { $_ -match 'unsafe-shellexecute|finding' } | ForEach-Object { "     $_" }

# ---------------------------------------------------------------------------
# CHECK 1 -- the benign idiom is SILENT
# ---------------------------------------------------------------------------
Write-Host ''
Write-Host '-- check 1: an Explorer open with no parameters is not injection' -ForegroundColor Cyan

# SILENT. Owner ruling 2026-08-27: with nil (or literal) lpParameters and a
# plain literal verb there is no command line, so CWE-78 cannot occur and the
# finding was noise on the commonest ShellExecute idiom there is.
#
# This overturned the earlier decision in run_shellexec_fixed_scheme.ps1, whose
# three "must fire" cases were rewritten to expect silence in the same change.
# What is given up -- a runtime path can still name an executable (CWE-73) -- is
# recorded there and in the rule itself, not buried here.
foreach ($safe in 'SafeOpenFolder', 'SafeOpenFolderExplore', 'SafeOpenWithLiteralParams') {
  $ln = FlaggedLineOf $safe
  Check "$safe is SILENT" (-not (IsFlagged $ln)) "line $ln -> '$(SeverityAt $ln)'"
}

# ---------------------------------------------------------------------------
# CHECK 2 -- POSITIVE CONTROL: the rule still fires on real injection
# ---------------------------------------------------------------------------
Write-Host ''
Write-Host '-- check 2: the dangerous shapes still error' -ForegroundColor Cyan

foreach ($bad in 'UnsafeRuntimeParameters', 'UnsafeRunAsVerb', 'UnsafeVariableVerb', 'UnsafeWinExecConcat') {
  $ln = FlaggedLineOf $bad
  Check "$bad is an ERROR" ((SeverityAt $ln) -eq 'error') "line $ln -> '$(SeverityAt $ln)'"
}

# ---------------------------------------------------------------------------
# CHECK 3 -- the false negative the fixture exposed
# ---------------------------------------------------------------------------
Write-Host ''
Write-Host '-- check 3: an interpreter with runtime args (was NEVER flagged)' -ForegroundColor Cyan

$ln = FlaggedLineOf 'UnsafeInterpreter'
Check 'UnsafeInterpreter is an ERROR' ((SeverityAt $ln) -eq 'error') `
  "line $ln -- literal lpFile meant the old rule could not see this at all"
Check 'and it says WHY, not the generic non-literal message' `
  ($text -match 'launches a command interpreter') $text

# ---------------------------------------------------------------------------
# CHECK 4 -- the totals, so a silent drift in either direction shows up
# ---------------------------------------------------------------------------
Write-Host ''
Write-Host '-- check 4: exact finding count' -ForegroundColor Cyan

$n    = ([regex]::Matches($text, 'unsafe-shellexecute')).Count
$nErr = ([regex]::Matches($text, '\[error\] unsafe-shellexecute')).Count
$nWarn= ([regex]::Matches($text, '\[warning\] unsafe-shellexecute')).Count
Check 'exactly 5 findings -- 3 benign opens silent' ($n -eq 5) "got $n"
Check 'all 5 are errors' ($nErr -eq 5) "got $nErr"
Check 'and nothing is downgraded to a warning' ($nWarn -eq 0) "got $nWarn"

Write-Host ''
if ($script:Failed) { Write-Host 'SHELLEXEC PRECISION: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'SHELLEXEC PRECISION: PASS' -ForegroundColor Green
exit 0
