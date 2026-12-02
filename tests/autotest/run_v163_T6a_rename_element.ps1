<#
  run_v163_T6a_rename_element.ps1 -- 1.63 EXT-READERS T6 (a): rename's proof accepts `A[i].X` once the resolver
  (X5, EXT163-RES) binds an element receiver of an OWN generic class's default indexed property (L: TGList<TFoo>).
  INBOX-2026-11-06-144 "rename": `A[i].X` was YADF's main refusal (receiver-untyped). No RenameProof change: the
  proof takes a BOUND ref as an edit; this runner pins the consumer end to end (rename --plan --json).
  Fixture tests\fixtures\v163\t6-rename-element: uT6Types (TFoo.X, TBar.X, TGList<T>), uT6Use (the sites).
  A1  17 `L[i].X` (L: TGList<TFoo>) is an EDIT of uT6Types.TFoo.X and no refusal.   RED on 1.62: receiver-untyped.
  N1  18 `M[i].X` (M: TGList<TBar>) is neither an edit nor a refusal of TFoo.X (it is TBar.X: T is substituted
      per site, not taken from the first instantiation).
  N2  18 is an EDIT of uT6Types.TBar.X, 17 is not (the same check from the other side).
  N3  19 `V[i].X` (V: Variant) stays refused receiver-untyped (a Variant element has no static type).
  PC  21 `F.X` (F: TFoo) is an edit on every engine: the plan reader itself works.
  Usage: pwsh -File tests\autotest\run_v163_T6a_rename_element.ps1 [-Exe <drag-lint.exe>] [-KeepScratch]
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
. (Join-Path $repo 'tests\fixtures\v163\_lib\V163Lib.ps1')
$Exe = V163-Engine $repo $Exe
if (-not (Test-Path $Exe)) { Write-Host "no engine at $Exe" -ForegroundColor Red; exit 2 }
$work = V163-NewWork 't6a'
function Plan-Rename([string]$Db, [string]$QName) {
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe rename --kind symbol --name $QName --to Renamed --db $Db --library-db none --plan --json 2>$null }
  try { $j = ($o -join "`n") | ConvertFrom-Json -NoEnumerate } catch { return $null }
  return @{
    Edits   = @($j.edits | Where-Object { "$($_.file)" -like '*uT6Use.pas' } | ForEach-Object { [int]$_.line })
    Refused = @($j.refusals | Where-Object { "$($_.file)" -like '*uT6Use.pas' } | ForEach-Object { '{0}:{1}' -f $_.line, $_.kind })
  }
}
try {
  $dir = Join-Path $work 'p'
  Copy-Item -Recurse (Join-Path $repo 'tests\fixtures\v163\t6-rename-element') $dir
  $db = Join-Path $work 'p.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $dir --db $db --library-db none *> (Join-Path $work 'p.log') }
  V163-Check 'I1 the fixture indexes' ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
  $foo = Plan-Rename $db 'uT6Types.TFoo.X'
  $bar = Plan-Rename $db 'uT6Types.TBar.X'
  V163-Check 'J1 both plans parse as JSON' (($null -ne $foo) -and ($null -ne $bar)) ''
  if (($null -ne $foo) -and ($null -ne $bar)) {
    $fd = "edits=$($foo.Edits -join ',') refused=$($foo.Refused -join ',')"
    $bd = "edits=$($bar.Edits -join ',') refused=$($bar.Refused -join ',')"
    V163-Check 'PC 21 F.X is an edit of TFoo.X' ($foo.Edits -contains 21) $fd
    V163-Check 'A1 17 L[i].X is an edit of TFoo.X' ($foo.Edits -contains 17) $fd
    V163-Check 'A1 17 L[i].X is not refused' (-not ($foo.Refused -like '17:*')) $fd
    V163-Check 'N1 18 M[i].X is neither edit nor refusal of TFoo.X' (-not ($foo.Edits -contains 18) -and -not ($foo.Refused -like '18:*')) $fd
    V163-Check 'N2 18 M[i].X is an edit of TBar.X, 17 is not' (($bar.Edits -contains 18) -and -not ($bar.Edits -contains 17)) $bd
    V163-Check 'N3 19 V[i].X (Variant) stays refused receiver-untyped' ($foo.Refused -contains '19:receiver-untyped') $fd
  }
}
finally { }
V163-Finish 'run_v163_T6a_rename_element' $work -Keep:$KeepScratch