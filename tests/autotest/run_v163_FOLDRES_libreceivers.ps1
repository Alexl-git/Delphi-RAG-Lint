<#
  run_v163_FOLDRES_libreceivers.ps1 -- 1.63 FOLD-RES F5 (G-79, Q163-5 = B): a member on a SUBSCRIPTED library-typed
  receiver binds to the library: `DS.Fields[0].AsString`, `AParams[0].AsString`, `Params.Items[1].Name`,
  `Comp.Components[0].Name`, `DS.Arr[0].AsString`, and a chain that subscripts twice.

  CONTRACT. No new table or column. The resolver hands the library oracle a pending path whose segments may carry one
  `[]` per subscript group (TypeOfSelectorChain.StopAt / StopAtSelector); the oracle steps an indexed property's own
  `[]` by the property type, any further `[]` by `array of X` / `TArray<X>` or the type's `indexed default` property
  (TLibraryOracle.StepPending / DefaultProperty). Written: refs.external_target = the library member's qualified name,
  as every library binding; a local (project) answer still wins. NEW decline: a member type that is a generic parameter
  of the library type declaring it (`TLrGList<T>.Items: T`) -- the library cannot say what T is at the site, and the
  library's own global type named `T` must not be picked.
  Hermetic: tests\fixtures\v163-foldres\libreceivers\lib is indexed as the library store, app as the project.
  POSITIVE CONTROL: `DS.FieldByName('A').AsString` (line 33, a call receiver) binds on the base engine already.
  NEGATIVE TWINS: `H.GL[0].Name` (generic default property, line 31) and `DS.Fields[0].Missing` (no such member, line 32) stay unbound.
  RED on lane/v163-ext-int ae9b5d56c: lines 25-30 unbound. Twins 34-36 pin the generic guard: a type ARGUMENT steps, the parameter itself declines.

  Usage: pwsh -File tests\autotest\run_v163_FOLDRES_libreceivers.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-foldres-librcv-$PID",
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
$Fx   = Join-Path $Repo 'tests\fixtures\v163-foldres\libreceivers'
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$LibSrc = Join-Path $WorkDir 'lib'; $AppSrc = Join-Path $WorkDir 'app'
New-Item -ItemType Directory -Force $LibSrc, $AppSrc | Out-Null
Copy-Item "$Fx\lib\*" $LibSrc
Copy-Item "$Fx\app\*" $AppSrc
$Lib = Join-Path $WorkDir 'lib.sqlite'
$Db  = Join-Path $WorkDir 'app.sqlite'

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
  & { $ErrorActionPreference = 'Continue'; & $Exe index $LibSrc --db $Lib --library-db none *> "$Lib.log" }
  Check 'library stub indexes' ($LASTEXITCODE -eq 0) "see $Lib.log"
  & { $ErrorActionPreference = 'Continue'; & $Exe index $AppSrc --db $Db --library-db $Lib *> "$Db.log" }
  Check 'project indexes against the stub library' ($LASTEXITCODE -eq 0) "see $Db.log"

  $rows = Sql ("SELECT r.start_line AS l, r.start_col AS c, r.name_text AS n, r.external_target AS x FROM refs r " +
               "JOIN files f ON f.id = r.file_id WHERE f.path LIKE '%LrUse.pas' AND r.kind IN ('member-access', 'call') " +
               "AND r.start_line BETWEEN 25 AND 36 ORDER BY r.start_line, r.start_col")
  function LastAt([int]$Line) { @($rows | Where-Object { [int]$_.l -eq $Line }) | Select-Object -Last 1 }
  $want = [ordered]@{
    '25' = @('AsString', 'LrLib.TLrField.AsString', 'DS.Fields[0].AsString (member of a library type, then its default property)')
    '26' = @('AsString', 'LrLib.TLrParam.AsString', 'AParams[0].AsString (a library-typed parameter, default property)')
    '27' = @('Name', 'LrLib.TLrParam.Name', 'AParams.Items[1].Name (indexed default property by name)')
    '28' = @('Name', 'LrLib.TLrComponent.Name', 'Comp.Components[0].Name (indexed, not default)')
    '29' = @('AsString', 'LrLib.TLrField.AsString', 'DS.Arr[0].AsString (TArray<TLrField> member)')
    '30' = @('AsString', 'LrLib.TLrField.AsString', 'DS.Fields[0].DataSet.Fields[1].AsString (two subscripts)')
    '33' = @('AsString', 'LrLib.TLrField.AsString', 'POSITIVE CONTROL: DS.FieldByName(..).AsString')
  }
  foreach ($k in $want.Keys) {
    $r = LastAt ([int]$k)
    Check ("line {0}: {1} -> {2}" -f $k, $want[$k][2], $want[$k][1]) (($null -ne $r) -and ($r.n -eq $want[$k][0]) -and ($r.x -eq $want[$k][1])) ("got: " + ($r | ConvertTo-Json -Compress))
  }
  $mid = @($rows | Where-Object { [int]$_.l -eq 30 -and $_.n -eq 'DataSet' })
  Check 'line 30: the middle step DataSet binds to LrLib.TLrField.DataSet' (($mid.Count -eq 1) -and ($mid[0].x -eq 'LrLib.TLrField.DataSet')) ("got: " + ($mid | ConvertTo-Json -Compress))
  $g = LastAt 31
  Check 'NEGATIVE TWIN line 31: H.GL[0].Name (generic default property) stays unbound -- never LrLib.T.Name' (($null -ne $g) -and ($g.n -eq 'Name') -and ($null -eq $g.x)) ("got: " + ($g | ConvertTo-Json -Compress))
  $m = LastAt 32
  Check 'NEGATIVE TWIN line 32: DS.Fields[0].Missing (no such member) stays unbound' (($null -ne $m) -and ($m.n -eq 'Missing') -and ($null -eq $m.x)) ("got: " + ($m | ConvertTo-Json -Compress))
  $en = LastAt 34
  Check 'line 34: GL.GetEnumerator.Index -> LrLib.TLrEnum.Index (a generic ARGUMENT does not block the step)' (($null -ne $en) -and ($en.n -eq 'Index') -and ($en.x -eq 'LrLib.TLrEnum.Index')) ("got: " + ($en | ConvertTo-Json -Compress))
  $cu = LastAt 35
  Check 'NEGATIVE TWIN line 35: GL.GetEnumerator.Current.Name (Current: T) stays unbound' (($null -ne $cu) -and ($cu.n -eq 'Name') -and ($null -eq $cu.x)) ("got: " + ($cu | ConvertTo-Json -Compress))
  $ar = LastAt 36
  Check 'NEGATIVE TWIN line 36: GL.Arr[0].Name (Arr: TArray<T>) stays unbound' (($null -ne $ar) -and ($ar.n -eq 'Name') -and ($null -eq $ar.x)) ("got: " + ($ar | ConvertTo-Json -Compress))
}
finally { Pop-Location }
if (-not $KeepWorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
Write-Host ("run_v163_FOLDRES_libreceivers: {0} passed, {1} failed" -f $script:Passed, $script:FailCount)
if ($script:Failed) { exit 1 } else { exit 0 }
