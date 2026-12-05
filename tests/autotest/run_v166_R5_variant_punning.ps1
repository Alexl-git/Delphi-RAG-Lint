<#
  run_v166_R5_variant_punning.ps1 -- 1.66 lane R5: rule variant-record-punning (C14, COMPETITOR-GAPS
  G-39) on the variant-part field fact (symbol_extras.variant_path, 1.56 EXT-A1 + 1.63 FOLD-VREC).

  The rule: a field of a variant part is READ through a receiver (a local, parameter, Result, field
  chain or the implicit Self of a record method) after a WRITE through the same receiver put another
  branch of that variant part in place, on at least one path of the routine's control-flow graph,
  with no whole-variable use, method call or other write of that receiver in between.

  Fixtures tests\fixtures\v166-r5-vrp:
    uVrpPos.pas  every line marked "// FIRE" must carry exactly one finding, no other line any
    uVrpNeg.pas  silent: same field, same branch, read first, two variables, rewritten, whole
                 assignment, var argument, method call, exclusive if/case arms, Exit after the
                 write, tag and fixed fields, subscript and pointer-cast receivers, plain record,
                 `with` body, raise after the write, a call between on a field receiver.
    An element access `T.B[I]` (index access mode '?') writes on the left of an assignment (Swap) and
    reads anywhere else (ElementRead: the element read fires, the read of the first branch after it does not).
  Checks:
    P1..Pn  one finding per FIRE line (n read from the markers, at least 11)
    P-extra no finding on a line without a marker
    P-msg   the Bits finding names the field read, the receiver and the field written
    N1      uVrpNeg.pas: zero findings
    D1      plain lint (no --rule / --enable): zero findings (the rule ships OFF)
    D2      rules --json: variant-record-punning present, default_enabled false, bug-patterns
    A1      lint-all --rule: the same number of findings as the per-file runs
  Positive control: P* fail on an engine without the rule (RED), N1/D1 cannot pass vacuously
  because P* fire on the same build.

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.  Usage: pwsh -File run_v166_R5_variant_punning.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'run_v166_R5_variant_punning: needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Exe -eq '') {
  $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $Exe)) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
}
if (-not (Test-Path $Exe)) { Write-Host "run_v166_R5_variant_punning: no engine at $Exe" -ForegroundColor Red; exit 2 }
$Rule  = 'variant-record-punning'
$fxSrc = Join-Path $repo 'tests\fixtures\v166-r5-vrp'
$work  = Join-Path $env:TEMP ('dl-v166-vrp-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null

$script:fail = 0
$script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}

# lint --json is a bare ARRAY of findings with start_line (never `line`).
function Lint-Findings([string[]]$LintArgs) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe @LintArgs 2>$null }) -join "`n"
  if (-not $raw) { return ,@() }
  try { $j = @($raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return ,@() }
  return ,@($j | Where-Object { $_.rule -eq $Rule })
}

try {
  $fx = Join-Path $work 'fx'
  Copy-Item -Recurse $fxSrc $fx
  $db = Join-Path $work 'vrp.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $db *> (Join-Path $work 'index.log') }
  Check 'index exit 0' ($LASTEXITCODE -eq 0)
  $pos = Join-Path $fx 'uVrpPos.pas'
  $neg = Join-Path $fx 'uVrpNeg.pas'

  $want = @()
  $lines = [IO.File]::ReadAllLines($pos)
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '//\s*FIRE\b') { $want += ($i + 1) } }
  Check 'markers read (>= 11)' ($want.Count -ge 11) "n=$($want.Count)"

  Write-Host 'P positive fixture'
  # positive-control: variant-record-punning
  $p = Lint-Findings @('lint', $pos, '--db', $db, '--rule', $Rule, '--json')
  foreach ($ln in $want) {
    $at = @($p | Where-Object { [int]$_.start_line -eq $ln })
    Check "P line $ln fires once" ($at.Count -eq 1) "n=$($at.Count)"
  }
  $extra = @($p | Where-Object { $want -notcontains [int]$_.start_line })
  Check 'P-extra no unmarked line' ($extra.Count -eq 0) (($extra | ForEach-Object { $_.start_line }) -join ',')
  $bits = @($p | Where-Object { [int]$_.start_line -eq $want[0] })
  $msg = if ($bits.Count -gt 0) { [string]$bits[0].message } else { '' }
  Check 'P-msg names read field, receiver and written field' (($msg -match '"I"') -and ($msg -match '"N"') -and ($msg -match '"S"')) $msg

  Write-Host 'N negative fixture'
  $n = Lint-Findings @('lint', $neg, '--db', $db, '--rule', $Rule, '--json')
  Check 'N1 uVrpNeg.pas silent' ($n.Count -eq 0) (($n | ForEach-Object { "$($_.start_line)" }) -join ',')

  Write-Host 'D default OFF'
  $d = Lint-Findings @('lint', $pos, '--db', $db, '--json')
  Check 'D1 plain lint reports nothing' ($d.Count -eq 0) "n=$($d.Count)"
  $cat = (& { $ErrorActionPreference = 'Continue'; & $Exe rules --json 2>$null }) -join "`n" | ConvertFrom-Json | ForEach-Object { $_ }
  $row = @($cat.rules | Where-Object { $_.id -eq $Rule })
  Check 'D2 rules --json: OFF, bug-patterns' (($row.Count -eq 1) -and ($row[0].default_enabled -eq $false) -and ($row[0].category -eq 'bug-patterns')) "rows=$($row.Count)"

  Write-Host 'A lint-all'
  $a = Lint-Findings @('lint-all', '--db', $db, '--rule', $Rule, '--json')
  Check 'A1 lint-all = per-file total' (($a.Count -eq ($p.Count + $n.Count)) -and ($a.Count -gt 0)) "lint-all=$($a.Count) per-file=$($p.Count + $n.Count)"
}
finally {
  if (-not $KeepScratch) { try { [IO.Directory]::Delete($work, $true) } catch { } }
  else { Write-Host "scratch kept: $work" }
}

Write-Host "run_v166_R5_variant_punning: $($script:pass) pass, $($script:fail) fail"
if ($script:fail -gt 0) { exit 1 }
exit 0