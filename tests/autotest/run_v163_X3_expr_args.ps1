<#
  run_v163_X3_expr_args.ps1 -- 1.63 EXT163-RES row X3 (G-79 residual, Q163-5 = A): the overload pick of a call
  whose argument is an EXPRESSION with a knowable type. Overloads TWriter.WriteB(Byte / Integer / string).
  RED on 1.61: `W.WriteB(fX.ToByte)` (line 57) and `W.WriteB(S.Trim)` (line 59) are 'ambiguous'.
  Expected: 57 -> WriteB(const A: Byte) certain; 59 -> WriteB(const A: string) certain.
  Positive control: `W.WriteB(GetB)` (58) and `W.WriteB(bVar)` (61) are certain -> Byte today.
  Negative: `W.WriteB(a + b)` (60) stays ambiguous (operator result type is not a fact; doubt).
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x3'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x3-expr-args') $work 'x3'
  $r = V163-Sql $Exe $i.Db ("SELECT r.start_line AS ln, ce.confidence AS c, s.signature AS sig FROM refs r JOIN call_edges ce ON ce.ref_id = r.id " +
                            "LEFT JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.name_text = 'WriteB' AND r.start_line BETWEEN 57 AND 61 ORDER BY r.start_line")
  function At([int]$Ln) { $x = @($r | Where-Object { [int]$_.ln -eq $Ln }); if ($x.Count -eq 1) { return "$($x[0].c) $($x[0].sig)" } return "rows=$($x.Count)" }
  V163-Check 'positive control 58 WriteB(GetB) -> Byte certain' ((At 58) -eq 'certain (const A: Byte)') (At 58)
  V163-Check 'positive control 61 WriteB(bVar) -> Byte certain' ((At 61) -eq 'certain (const A: Byte)') (At 61)
  V163-Check 'X3 57 WriteB(fX.ToByte) -> Byte certain' ((At 57) -eq 'certain (const A: Byte)') (At 57)
  V163-Check 'X3 59 WriteB(S.Trim) -> string certain' ((At 59) -eq 'certain (const A: string)') (At 59)
  V163-Check 'negative 60 WriteB(a + b) stays ambiguous' ((At 60) -like 'ambiguous*') (At 60)
}
finally { }
V163-Finish 'run_v163_X3_expr_args' $work -Keep:$KeepScratch
