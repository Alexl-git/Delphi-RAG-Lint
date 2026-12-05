<#
  run_v166_GH27.ps1 -- GitHub #27 (`hover`).
  1. An overloaded qname (Ov.Put, decls on lines 3 and 4) says on stderr that it has 2 overloads and how to
     pick one; RED on 1.65: silent, first overload only.
  2. --line 4 picks the second overload (def_line 4, signature with TObject); --line 10 (its implementation
     line) picks the same; --line 99 exits 1 and names the declaration lines.
  3. Plain format of a routine with no doc comment (Ov.Twice) prints its signature `(X: Integer): Integer`;
     RED on 1.65: the qname alone.
  Controls: a non-overloaded qname prints no overload note; Ov.Put json still answers the first overload
  (def_line 3) when no --line is given; the md card still lists the parameters.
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
}$work = V163-NewWork 'gh27'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v166\gh27-hover-overload') $work 'gh27'
  V163-Check 'fixture indexed' ($i.Rc -eq 0) $i.Summary
  $r = Run @('hover', '--qname', 'Ov.Put', '--format', 'json', '--db', $i.Db)
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  V163-Check 'control: Put json without --line = first overload (def_line 3)' (($r.Rc -eq 0) -and $j -and ($j.def_line -eq 3)) "rc=$($r.Rc) def_line=$($j.def_line)"
  V163-Check 'Put names its 2 overloads on stderr' ($r.Err -match '2 overloads' -and $r.Err -match '--line') "stderr=[$($r.Err)]"
  V163-Check 'Put stderr lists both declaration lines' ($r.Err -match '\b3\b' -and $r.Err -match '\b4\b') "stderr=[$($r.Err)]"
  $r = Run @('hover', '--qname', 'Ov.Put', '--line', '4', '--format', 'json', '--db', $i.Db)
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  V163-Check '--line 4 picks the second overload' (($r.Rc -eq 0) -and $j -and ($j.def_line -eq 4) -and ($j.signature -match 'TObject')) "rc=$($r.Rc) out=$($r.Out)"
  V163-Check '--line 4 prints no overload note' ($r.Err -notmatch 'overloads') "stderr=[$($r.Err)]"
  $r = Run @('hover', '--qname', 'Ov.Put', '--line', '10', '--format', 'json', '--db', $i.Db)
  $j = $null; try { $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  V163-Check '--line 10 (implementation line) picks the second overload' (($r.Rc -eq 0) -and $j -and ($j.def_line -eq 4)) "rc=$($r.Rc) out=$($r.Out)"
  $r = Run @('hover', '--qname', 'Ov.Put', '--line', '99', '--db', $i.Db)
  V163-Check '--line 99 exits 1 and names the lines' (($r.Rc -eq 1) -and (($r.Out + $r.Err) -match '3') -and (($r.Out + $r.Err) -match '4')) "rc=$($r.Rc) out=[$($r.Out)] err=[$($r.Err)]"
  $r = Run @('hover', '--qname', 'Ov.Twice', '--db', $i.Db)
  V163-Check 'plain Twice prints its signature' (($r.Rc -eq 0) -and ($r.Out -match [regex]::Escape('(X: Integer): Integer'))) "out=[$($r.Out)]"
  V163-Check 'control: plain Twice keeps the qname header' ($r.Out -match '(?m)^Ov\.Twice\s*$') "out=[$($r.Out)]"
  V163-Check 'control: Twice prints no overload note' ($r.Err -notmatch 'overload') "stderr=[$($r.Err)]"
  $r = Run @('hover', '--qname', 'Ov.Twice', '--format', 'md', '--db', $i.Db)
  V163-Check 'control: md Twice lists the parameters' ($r.Out -match '\*\*Parameters:\*\*') "out=[$($r.Out)]"
}
finally { }
V163-Finish 'run_v166_GH27' $work -Keep:$KeepScratch