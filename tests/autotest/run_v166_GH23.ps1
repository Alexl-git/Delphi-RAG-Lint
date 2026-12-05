<#
  run_v166_GH23.ps1 -- GitHub #23: `impact --qname` on a PROPERTY (or field) fell back to the by-name walk and
  counted a write through an unresolved type (UUseUnknown.SetUnknown, E: TExternal from a unit outside the index)
  as a caller. find-callers --resolved and callgraph see 1 caller. RED on 1.65: "2 callers in 2 units".
  1. impact UTarget.TTarget.UserPassword depth 1 = 1 caller in 1 unit; --format json levels[0].callers = 1.
  2. the same for the public field UTarget.TTarget.Pwd.
  3. positive control: depth 2 still walks (UCaller.Outer calls SetKnown).
  4. positive control: a type target (UTarget.TTarget) keeps its by-name answer (at least 1 caller).
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
function Run([string[]]$CliArgs) {
  $errF = Join-Path $work ('err-' + [Guid]::NewGuid().ToString('N').Substring(0, 6) + '.txt')
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe @CliArgs 2> $errF }
  $rc = $LASTEXITCODE
  $e = @(Get-Content $errF -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch '^\(loaded defaults' })
  return @{ Out = (@($o) -join "`n"); Err = ($e -join "`n"); Rc = $rc }
}$work = V163-NewWork 'gh23'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v166\gh23-impact-property') $work 'gh23'
  V163-Check 'fixture indexed' ($i.Rc -eq 0) $i.Summary
  foreach ($q in 'UTarget.TTarget.UserPassword', 'UTarget.TTarget.Pwd') {
    $r = Run @('impact', '--qname', $q, '--depth', '1', '--db', $i.Db)
    V163-Check "$q depth 1 = 1 caller in 1 unit" ($r.Out -match 'Depth 1:\s+1 callers in 1 units') "out=[$($r.Out)]"
    $r = Run @('impact', '--qname', $q, '--depth', '1', '--format', 'json', '--db', $i.Db)
    $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
    V163-Check "$q json depth-1 callers = 1" ($j -and (@($j.levels).Count -ge 1) -and ($j.levels[0].callers -eq 1)) "out=[$($r.Out)]"
  }
  $r = Run @('callgraph', '--qname', 'UTarget.TTarget.UserPassword', '--direction', 'callers', '--depth', '1', '--db', $i.Db)
  V163-Check 'control: callgraph agrees (SetKnown only)' (($r.Out -match 'SetKnown') -and ($r.Out -notmatch 'SetUnknown')) "out=[$($r.Out)]"
  $r = Run @('impact', '--qname', 'UTarget.TTarget.UserPassword', '--depth', '2', '--db', $i.Db)
  V163-Check 'control: depth 2 walks on to UCaller.Outer' ($r.Out -match 'Depth 2:\s+1 callers in 1 units') "out=[$($r.Out)]"
  $r = Run @('impact', '--qname', 'UTarget.TTarget', '--depth', '1', '--db', $i.Db)
  V163-Check 'control: a type keeps its by-name answer' (($r.Rc -eq 0) -and ($r.Out -match 'Depth 1:\s+[1-9]')) "rc=$($r.Rc) out=[$($r.Out)]"
}
finally { }
V163-Finish 'run_v166_GH23' $work -Keep:$KeepScratch