<#
  run_encoding_guard_barecr_control.ps1 -- positive control for run_encoding_guard.ps1's
  "no bare CR" clause (v164 TESTINFRA5 item 2).

  The guard counted lone LF, BOMs, high bytes and C0 controls other than TAB/CR/LF -- and
  excluded CR from the C0 clause, so a CR NOT followed by LF (a scripted edit that leaves a
  stray #13 inside a line) passed everything. This control builds a scratch repo, runs the
  REAL guard against it with -Repo, and asserts:
    A  a clean CRLF .pas  -> the 'no bare CR' check exists and PASSES
    B  the same tree plus a .pas holding a bare CR mid-line -> that check FAILS, exit 1
    C  a bare CR as the LAST byte of a file -> that check FAILS too
  If the guard has no such check the lookup in A fails (RED), so the control cannot pass
  against a guard that lacks the clause.
  Usage: pwsh -File tests\autotest\run_encoding_guard_barecr_control.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$Repo  = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Guard = Join-Path $PSScriptRoot 'run_encoding_guard.ps1'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) { 'PASS' } else { 'FAIL' }), $Name, $Detail)
  if (-not $Ok) { $script:Failed = $true }
}
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('draglint-barecr-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory((Join-Path $tmp 'tests'))
try {
  [IO.File]::Copy((Join-Path $Repo '.gitattributes'), (Join-Path $tmp '.gitattributes'))
  # the guard asserts its deliberate-violation fixtures exist: mirror them into the scratch repo
  $gsrc = [IO.File]::ReadAllText($Guard)
  foreach ($m in [regex]::Matches($gsrc, "(?m)^\s+'(tests/[^']+)'\s*=\s*\r?$")) {
    $rel = $m.Groups[1].Value -replace '/', '\'
    $dst = Join-Path $tmp $rel
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
    [IO.File]::Copy((Join-Path $Repo $rel), $dst)
  }
  $ascii = [Text.Encoding]::ASCII
  $good  = Join-Path $tmp 'tests\Good.pas'
  [IO.File]::WriteAllBytes($good, $ascii.GetBytes("unit Good;`r`ninterface`r`nimplementation`r`nend.`r`n"))

  function Invoke-Guard([string]$Root = $tmp) {
    $out = & { $ErrorActionPreference = 'Continue'; & pwsh -NoProfile -File $Guard -Repo $Root 2>&1 } | ForEach-Object { "$_" }
    return [pscustomobject]@{ Out = $out; Rc = $LASTEXITCODE }
  }
  $needle = '\[(PASS|FAIL)\] no bare CR'

  $a = Invoke-Guard
  $la = @($a.Out | Where-Object { $_ -match $needle })
  Check 'A: clean CRLF tree has a bare-CR check' ($la.Count -eq 1)
  Check 'A: ... and it PASSES' ($la.Count -eq 1 -and $la[0] -match '\[PASS\]')
  Check 'A: guard exit 0 on the clean tree' ($a.Rc -eq 0) "(rc=$($a.Rc))"

  $bad = Join-Path $tmp 'tests\Bad.pas'
  [IO.File]::WriteAllBytes($bad, $ascii.GetBytes("unit Bad;`r`nvar a: Integer;`rvar b: Integer;`r`nend.`r`n"))
  $b = Invoke-Guard
  $lb = @($b.Out | Where-Object { $_ -match $needle })
  Check 'B: bare CR mid-line -> the check FAILS' ($lb.Count -eq 1 -and $lb[0] -match '\[FAIL\]')
  Check 'B: guard exit 1' ($b.Rc -eq 1) "(rc=$($b.Rc))"
  Check 'B: the offender is named' (($b.Out -join "`n") -match 'Bad\.pas')

  [IO.File]::WriteAllBytes($bad, $ascii.GetBytes("unit Bad;`r`nend.`r`n`r"))
  $c = Invoke-Guard
  $lc = @($c.Out | Where-Object { $_ -match $needle })
  Check 'C: trailing bare CR (last byte) -> the check FAILS' ($lc.Count -eq 1 -and $lc[0] -match '\[FAIL\]')

  # 1.69 RULES-TAIL: a -Repo with a trailing backslash cut one character too many off every relative path, so no
  # file matched git's list, every violation became an "untracked" WARN and the guard passed on a bad tree.
  & git -C $tmp init -q 2>&1 | Out-Null
  & git -C $tmp -c core.autocrlf=false -c core.safecrlf=false add -A 2>&1 | Out-Null
  $d = Invoke-Guard
  $ld = @($d.Out | Where-Object { $_ -match $needle })
  Check 'D: tracked offender, -Repo without a trailing backslash -> FAILS' ($ld.Count -eq 1 -and $ld[0] -match '\[FAIL\]')
  $e = Invoke-Guard ($tmp + '\')
  $le = @($e.Out | Where-Object { $_ -match $needle })
  Check 'E: the same tree given WITH a trailing backslash -> FAILS too' ($le.Count -eq 1 -and $le[0] -match '\[FAIL\]')
  foreach ($gf in [IO.Directory]::GetFiles((Join-Path $tmp '.git'), '*', 'AllDirectories')) { [IO.File]::SetAttributes($gf, 'Normal') }
} finally {
  [IO.Directory]::Delete($tmp, $true)
}
if ($script:Failed) { Write-Host 'BARE-CR CONTROL: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'BARE-CR CONTROL: PASS' -ForegroundColor Green
exit 0
