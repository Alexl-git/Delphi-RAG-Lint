<#
  run_v165_X18_bare_field_mode.ps1 -- 1.65 EXT165-W2 row X18: a field / property of the method's own class
  accessed BARE (`Inc(FCount)`, `FX := 1`) or through Self (`Self.FCount := 3`) carries refs.access_mode like
  a dotted member access (X6-1, run_v163_X61_member_mode.ps1). Values: read | write | readwrite | var | addr.
  RED on 1.63: those 'read' / 'write' refs have access_mode NULL.
  Fixture tests\fixtures\v165\x18-bare-field-mode\uBare.pas (TCounter.Run):
    32 Inc(FCount) readwrite; 33 FX := 1 write; 34 if FFlag read; 36 TakeVar(FTotal) var; 37 @FX addr;
    38 FTotal += 2 readwrite; 39 Self.FCount := 3 write; 40 if Self.FFlag read; 42 Count := 4 (property) write;
    65 FArr[0] := 1 (THolder.Put) ? (like X.Items[i] := v).
  Negative: a local (35 b, 37 p), a parameter that hides a field (47 FX in TCounter.Shadow), a local of a free
  routine named like a field (54 FCount in Free1) and the `Self` read itself stay NULL.
#>[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 'x18'
try {
  $i = V163-Index $Exe (Join-Path $repo 'tests\fixtures\v165\x18-bare-field-mode') $work 'x18'
  $r = V163-Sql $Exe $i.Db ("SELECT start_line AS ln, start_col AS col, kind AS k, name_text AS nm, access_mode AS am FROM refs " +
                            "WHERE kind IN ('read', 'write') AND start_line BETWEEN 30 AND 66")
  V163-Check 'X18 query answers' $script:V163SqlOk ''
  function At([int]$Ln, [string]$Nm) { $x = @($r | Where-Object { ([int]$_.ln -eq $Ln) -and ($_.nm -eq $Nm) }); if ($x.Count -eq 1) { return $x[0] } return $null }
  $want = @(
    @(32, 'FCount', 'readwrite'), @(33, 'FX', 'write'), @(34, 'FFlag', 'read'), @(36, 'FTotal', 'var'),
    @(37, 'FX', 'addr'), @(38, 'FTotal', 'readwrite'), @(39, 'FCount', 'write'), @(40, 'FFlag', 'read'),
    @(42, 'Count', 'write'), @(65, 'FArr', '?'))
  foreach ($w in $want) {
    $x = At $w[0] $w[1]
    V163-Check "X18 line $($w[0]) $($w[1]) = $($w[2])" (($null -ne $x) -and ("$($x.am)" -eq $w[2])) "got=$(if ($x) { $x.am } else { 'no row' })"
  }
  $none = @(@(35, 'b'), @(37, 'p'), @(39, 'Self'), @(47, 'FX'), @(54, 'FCount'))
  foreach ($w in $none) {
    $x = At $w[0] $w[1]
    V163-Check "negative line $($w[0]) $($w[1]) stays NULL" (($null -ne $x) -and ($null -eq $x.am)) "got=$(if ($x) { "$($x.am)" } else { 'no row' })"
  }
}
finally { }
V163-Finish 'run_v165_X18_bare_field_mode' $work -Keep:$KeepScratch