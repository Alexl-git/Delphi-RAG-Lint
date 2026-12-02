<#
  run_v163_FOLDRES_subscript.ps1 -- 1.63 FOLD-RES F6: the element type of a bare subscript `A[i]`.

  CONTRACT. New derived table ref_subscript_types(ref_id PK -> refs, type_symbol_id NULL -> symbols, type_qname NOT NULL),
  written by ResolveRefTypes (resolve pass) from TCallResolver.RefSubscriptType. One row per ref whose own name is
  followed, on the same line, by one or more subscript groups (`A[i]`, `Box[i]` through a default property,
  `Obj.List[i]` on the ref `List`, `M[i][j]`): the static type of that WHOLE subscripted designator, typed by the same
  selector chain that types `A[i]` in `A[i].X` (ref_element_types). type_symbol_id NULL = a type the project does not
  declare (text only). No row: no subscript after the name, an unreadable / stale line, a subscript that does not close
  on its line or holds a string literal, `inherited` receivers, or a chain the resolver cannot type.
  ref_element_types is unchanged (its row types the RECEIVER of a member ref). An index without the table (older than
  1.63): readers see no fact and stay silent, exactly as before.
  READER: lint rule redundant-cast (Lint.RefTypeRules.StaticType) types a subscript operand from this table.

  Fixture tests\fixtures\v163-foldres\subscript (no library): own dynamic array, own default property, member chain.
  POSITIVE CONTROL: line 24 `TFoo(ABox.Head)` fires on the 1.62 engine already (ref_types path) and must still fire.
  NEGATIVE TWINS: `TBar(AArr[I])` (a downcast) and `TFoo(AObjs[I])` (element TObject) stay silent.
  RED on lane/v163-ext-int ae9b5d56c: no table, no finding on lines 18-21.

  Usage: pwsh -File tests\autotest\run_v163_FOLDRES_subscript.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-foldres-subscript-$PID",
  [switch]$KeepWorkDir
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false; $script:Passed = 0; $script:FailCount = 0
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }; $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $n) -ForegroundColor $c
  if ($ok) { $script:Passed++ } else { $script:FailCount++; if ($d) { Write-Host "      $d" -ForegroundColor DarkGray }; $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe  = (Resolve-Path $Exe).Path
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Fx   = Join-Path $Repo 'tests\fixtures\v163-foldres\subscript'
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$Src = Join-Path $WorkDir 'src'
New-Item -ItemType Directory -Force $Src | Out-Null
Copy-Item "$Fx\*" $Src
$Db = Join-Path $WorkDir 'fs.sqlite'

# sql --json rows are positional: map them onto the column names.
function Sql([string]$Query) {
  $o = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --db $Db --query $Query --json 2>$null } | Out-String)
  $j = $null; try { $j = $o | ConvertFrom-Json | ForEach-Object { $_ } } catch { }
  if (-not $j) { return , @() }
  $names = @($j.columns | ForEach-Object { $_.name })
  $out = foreach ($r in @($j.rows)) {
    $h = [ordered]@{}
    for ($i = 0; $i -lt $names.Count; $i++) { $h[$names[$i]] = $r[$i] }
    [pscustomobject]$h
  }
  return , @($out)
}

Push-Location $WorkDir
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $Src --db $Db --library-db none *> "$Db.log" }
  Check 'index exits 0' ($LASTEXITCODE -eq 0) "see $Db.log"

  $tab = Sql "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'ref_subscript_types'"
  Check 'table ref_subscript_types exists' ($tab.Count -eq 1)

  $rows = Sql ("SELECT r.name_text AS n, r.start_line AS l, s.type_qname AS q, s.type_symbol_id AS t " +
               "FROM ref_subscript_types s JOIN refs r ON r.id = s.ref_id JOIN files f ON f.id = r.file_id " +
               "WHERE f.path LIKE '%FsUse.pas' ORDER BY r.start_line")
  function RowAt([string]$Name, [int]$Line) { @($rows | Where-Object { $_.n -eq $Name -and [int]$_.l -eq $Line }) }
  foreach ($c in @(@('AArr', 18), @('ABox', 19), @('List', 20), @('Items', 21), @('AArr', 22))) {
    $r = RowAt $c[0] $c[1]
    Check ("{0}[I] at line {1} typed FsTypes.TFoo, with its id" -f $c[0], $c[1]) (($r.Count -eq 1) -and ($r[0].q -eq 'FsTypes.TFoo') -and ([int64]$r[0].t -gt 0)) ("got: " + ($r | ConvertTo-Json -Compress))
  }
  $o = RowAt 'AObjs' 23
  Check 'AObjs[I] at line 23 typed TObject by text (library type, no id)' (($o.Count -eq 1) -and ($o[0].q -match 'TObject$') -and ($null -eq $o[0].t)) ("got: " + ($o | ConvertTo-Json -Compress))
  $none = @($rows | Where-Object { $_.n -in @('F', 'I', 'Head', 'ABox') -and [int]$_.l -in @(17, 24, 25) })
  Check 'no row for a ref without a subscript (I, F, ABox.Head)' ($none.Count -eq 0) ("got: " + ($none | ConvertTo-Json -Compress))
  $ret = @($rows | Where-Object { [int]$_.l -lt 17 })
  Check 'no row outside the subscript sites of FsUse' ($ret.Count -eq 0)

  $lo = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $Db --enable redundant-cast --json 2>$null } | Out-String)
  $fs = @()
  try { $fs = @($lo | ConvertFrom-Json | ForEach-Object { $_ }) } catch { }
  $rc = @($fs | Where-Object { $_.rule -eq 'redundant-cast' -and $_.file_path -like '*FsUse.pas' } | ForEach-Object { [int]$_.start_line })
  Check 'POSITIVE CONTROL: TFoo(ABox.Head) at line 24 fires (ref_types path)' ($rc -contains 24) ("lines: " + ($rc -join ','))
  foreach ($ln in 18, 19, 20, 21) { Check "redundant-cast fires on the subscript operand at line $ln" ($rc -contains $ln) ("lines: " + ($rc -join ',')) }
  Check 'NEGATIVE TWIN: TBar(AArr[I]) at line 22 is silent (a downcast)' (-not ($rc -contains 22))
  Check 'NEGATIVE TWIN: TFoo(AObjs[I]) at line 23 is silent (element TObject)' (-not ($rc -contains 23))
}
finally { Pop-Location }

if (-not $KeepWorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
Write-Host ("run_v163_FOLDRES_subscript: {0} passed, {1} failed" -f $script:Passed, $script:FailCount)
if ($script:Failed) { exit 1 } else { exit 0 }
