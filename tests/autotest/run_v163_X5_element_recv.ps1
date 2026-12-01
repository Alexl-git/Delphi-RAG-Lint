<#
  run_v163_X5_element_recv.ps1 -- 1.63 EXT163-RES row X5: a member access whose receiver is an ELEMENT
  (`A[i].X`). T0 on 1.61 (fixture x5-element-recv): array / open array / class with a default indexed property /
  `B.Items[i]` already bind to uElem.TFoo.X -- these are the PINS. The gap is the GENERIC default property:
  RED on 1.61: `L[i].X` with L: TGList<TFoo> (line 48) has no target (T not substituted).
  Library-typed element receivers (PROBE3 (e): CmdNextID.Define.Rows[0], QRYSave.Params[n]) need the platform
  library DB and are measured by EXT163-RES on DB copies, not here.
  Positive control: `F := A[i]; F.X` (line 53) binds today.  Negative: `V[i].X` with V: Variant (51) stays unbound.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x5'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v163\x5-element-recv') $work 'x5'
  $r = V163-Sql $Exe $i.Db "SELECT r.start_line AS ln, s.qualified_name AS qn FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.name_text = 'X' AND r.kind = 'member-access' AND r.start_line > 45"
  function At([int]$Ln) { $x = @($r | Where-Object { [int]$_.ln -eq $Ln }); if ($x.Count -eq 1) { return "$($x[0].qn)" } return "rows=$($x.Count)" }
  V163-Check 'positive control 53 F.X' ((At 53) -eq 'uElem.TFoo.X') (At 53)
  foreach ($ln in 46, 47, 49, 50) { V163-Check "pin $ln element receiver binds" ((At $ln) -eq 'uElem.TFoo.X') (At $ln) }
  V163-Check 'X5 48 L[i].X (TGList<TFoo> default property) binds' ((At 48) -eq 'uElem.TFoo.X') (At 48)
  V163-Check 'negative 51 V[i].X (Variant) stays unbound' ((At 51) -eq '') (At 51)
}
finally { }
V163-Finish 'run_v163_X5_element_recv' $work -Keep:$KeepScratch
