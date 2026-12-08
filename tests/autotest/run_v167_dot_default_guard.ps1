<#
  run_v167_dot_default_guard.ps1 -- 1.67 TAILS167 row "SHARED_DOT_DEFAULT Graphviz dev path hard-coded".

  The last step of the Graphviz dot.exe walk (DRagLint.Charts.Tools.ResolveGraphvizDot) was a
  developer machine's own unzip folder, baked into every shipped exe. It is now the Graphviz
  installer's default, %ProgramFiles%\Graphviz\bin\dot.exe, expanded from the environment.

    S1  no shipped unit (src\**\*.pas) carries the developer Graphviz path
    B1  with no dot anywhere, `site` fails naming the %ProgramFiles% candidate and not the dev path
        (a machine with Graphviz in %ProgramFiles%\Graphviz instead checks that site found it: no dot error)

  The engine runs with a private APPDATA (no settings.json), DRAGLINT_DOT unset and PATH = System32.
  ProgramFiles cannot be redirected for a child (Windows sets it per process at start), so the
  %NAME% expansion's positive control is in-process: DLTester area tails167, DLT.Tails167.DotDefault.
  Usage: pwsh -File tests\autotest\run_v167_dot_default_guard.ps1 [-Exe <drag-lint.exe>]
  Exit:  0 all checks pass, 1 a check failed, 2 setup error.
#>
[CmdletBinding()]
param(
  [string]$Exe = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Exe) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FATAL: engine not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path

$script:Fail = 0
$script:Pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:Pass++; Write-Host "  [PASS] $Name" -ForegroundColor Green }
  else { $script:Fail++; Write-Host "  [FAIL] $Name  $Detail" -ForegroundColor Red }
}

$devPath = 'C:\Projects\GraphWiz'
$work = Join-Path ([IO.Path]::GetTempPath()) ('v167-dot-default-' + $PID + '-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[void][IO.Directory]::CreateDirectory($work)
try {
  # --- S1: the shipped source --------------------------------------------------
  $hits = @(Get-ChildItem -LiteralPath (Join-Path $repo 'src') -Recurse -File -Filter *.pas |
    Select-String -SimpleMatch -Pattern $devPath)
  Check 'S1 no src\**\*.pas carries the developer Graphviz path' ($hits.Count -eq 0) (($hits | ForEach-Object { "$($_.Path):$($_.LineNumber)" }) -join ', ')

  # --- the isolated engine run --------------------------------------------------
  $appData = Join-Path $work 'appdata'
  $out     = Join-Path $work 'site'
  $db      = Join-Path $work 'empty.sqlite'
  foreach ($d in @($appData, $out)) { [void][IO.Directory]::CreateDirectory($d) }
  [IO.File]::WriteAllBytes($db, [byte[]]@())
  $sys32 = Join-Path $env:SystemRoot 'System32'

  function RunSite {
    $psi = [Diagnostics.ProcessStartInfo]::new($Exe)
    foreach ($a in @('site', '--db', $db, '--output', $out)) { $psi.ArgumentList.Add($a) }
    $psi.WorkingDirectory = $work
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.Environment['DRAGLINT_DOT'] = $null
    $psi.Environment['APPDATA'] = $appData
    $psi.Environment['PATH'] = $sys32
    $p = [Diagnostics.Process]::Start($psi)
    $so = $p.StandardOutput.ReadToEndAsync()
    $se = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit(120000)) { & taskkill.exe /T /F /PID $p.Id | Out-Null; return @{ Code = -1; Text = 'TIMEOUT' } }
    return @{ Code = $p.ExitCode; Text = ($so.Result + "`n" + $se.Result) }
  }

  $want = Join-Path $env:ProgramFiles 'Graphviz\bin\dot.exe'
  # --- B1: nothing to find (or, with Graphviz really installed there, the install is taken) ---
  $r = RunSite
  $needDot = $r.Text.Contains('the charts need Graphviz dot.exe')
  if (Test-Path -LiteralPath $want) {
    Check "B1 Graphviz installed at $want -> site takes it (no dot error)" (($r.Code -ne -1) -and -not $needDot) "exit=$($r.Code) text=$($r.Text.Trim())"
  } else {
    Check 'B1 no dot anywhere -> site refuses with the dot error' (($r.Code -ne 0) -and $needDot) "exit=$($r.Code) text=$($r.Text.Trim())"
    Check "B1 the error names the Graphviz default install $want" ($r.Text.IndexOf($want, [StringComparison]::OrdinalIgnoreCase) -ge 0) $r.Text.Trim()
  }
  Check 'B1 the output does not name the developer Graphviz path' ($r.Text.IndexOf($devPath, [StringComparison]::OrdinalIgnoreCase) -lt 0) $r.Text.Trim()
}
finally {
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "WARN: could not delete $work : $($_.Exception.Message)" -ForegroundColor Yellow }
}

Write-Host ("run_v167_dot_default_guard: {0} pass / {1} fail" -f $script:Pass, $script:Fail)
if ($script:Fail -gt 0) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green
exit 0
