<#
  run_v163_X9_two_tfoo.ps1 -- 1.63 EXT163-RES row X9 (REV-161 note): NarrowByExactArgTypes must compare argument
  and parameter types by SYMBOL, not by text, when two units declare the same type name (uA9.TFoo, uB9.TFoo).
  Overloads uC9.DoIt(uA9.TFoo) / DoIt(uB9.TFoo; Tag = 0).
  RED on 1.61: uD9 line 18 `DoIt(F)` (F: uB9.TFoo) and line 26 `DoIt(G)` (G: uA9.TFoo) are both 'ambiguous'.
  Expected: 18 -> the uB9 overload certain, 26 -> the uA9 overload certain.
  Positive control: uE9 line 29 `DoOne(B)` with one TBar is certain today.
  Negative: uD9 line 31 `DoIt(nil)` stays ambiguous.
  Extra (X3 scope, cast argument): uE9 line 34 `DoOne(TBar(P))` -> TBar overload certain (RED on 1.61).
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x9'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x9-two-tfoo') $work 'x9'
  $r = V163-Sql $Exe $i.Db ("SELECT f.path AS p, r.start_line AS ln, ce.confidence AS c, s.signature AS sig FROM refs r JOIN call_edges ce ON ce.ref_id = r.id " +
                            "JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.name_text IN ('DoIt', 'DoOne')")
  function At([string]$U, [int]$Ln) { $x = @($r | Where-Object { ($_.p -like "*\$U") -and ([int]$_.ln -eq $Ln) }); if ($x.Count -eq 1) { return "$($x[0].c) $($x[0].sig)" } return "rows=$($x.Count)" }
  V163-Check 'positive control uE9:29 DoOne(B) certain' ((At 'uE9.pas' 29) -eq 'certain (const X: TBar)') (At 'uE9.pas' 29)
  V163-Check 'X9 uD9:18 DoIt(uB9.TFoo var) -> uB9 overload' ((At 'uD9.pas' 18) -eq 'certain (const X: uB9.TFoo; const Tag: Integer = 0)') (At 'uD9.pas' 18)
  V163-Check 'X9 uD9:26 DoIt(uA9.TFoo var) -> uA9 overload' ((At 'uD9.pas' 26) -eq 'certain (const X: uA9.TFoo)') (At 'uD9.pas' 26)
  V163-Check 'negative uD9:31 DoIt(nil) stays ambiguous' ((At 'uD9.pas' 31) -like 'ambiguous*') (At 'uD9.pas' 31)
  V163-Check 'X3-cast uE9:34 DoOne(TBar(P)) -> TBar overload' ((At 'uE9.pas' 34) -eq 'certain (const X: TBar)') (At 'uE9.pas' 34)
}
finally { }
V163-Finish 'run_v163_X9_two_tfoo' $work -Keep:$KeepScratch
