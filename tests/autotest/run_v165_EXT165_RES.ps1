<#
  run_v165_EXT165_RES.ps1 -- 1.65 EXT165-RES X1-X5: library bindings the resolver + library oracle missed or got wrong.

  X1  an `index-access` ref (`L[0]`, name `[]`) on a LIBRARY-typed receiver names the library's default property
      (refs.external_target = RxLib.TRxList.Items); the OWN index of an indexed property (`L.Items[2]`), an array
      member (`Arr[0]`, `Grid[0]`) and a string (`S[1]`) stay unbound. Overloaded default properties share one name.
  X2  a library POINTER type dereferences implicitly: `PRxRec(P).Count`, `PRxRec(P)^.Count`, `Q.Count`, `Q^.Count`
      (Q: PRxRec) -> RxLib.TRxRec.Count (TLibraryOracle.PickTypeOrHelper reads the visible `^T` alias as T).
  X3  a library CAST head followed by subscripts: `TRxList(O)[0].Run`, `TRxList(O).Items[0].Name`,
      `TRxSrc(O).Lst[0].Name`, `TRxSrc(O).Grid[0, 1][2].Name` (TypeCallHead keeps the cast's library type name,
      TypeOfCallChain hands `Lst[0]` to the oracle as `Lst[]`).
  X4  an OVERLOADED default array property whose overloads differ in type (TRxBag.Items[string]: TRxOther,
      Items[Integer]: TRxItem) no longer answers its FIRST overload: `Bag[0].Run` was RxLib.TRxOther.Run (WRONG),
      now unbound -- the oracle cannot tell which overload the index picks.
  X5  a subscript group carries its ARITY to the oracle (`[]`, `[,]`): on `Grid: array [0..1, 0..2] of TRxList`
      `Grid[0][1]` and `Grid[0, 1]` both take the two dimensions (was: the second `[0]` stepped TRxList's default
      property -> `Grid[0][1].Name` bound TRxItem.Name, WRONG); `Nest: array of array` takes `Nest[0, 1]`.

  RED on main 4f026dab0 (1.63.0-alpha). POSITIVE CONTROLS (bound on the base too): `L.Clear`, `Grid[0, 1].Clear`,
  `Nest[0][1].Clear`, `TRxList(O).Clear`. NEGATIVE TWINS: `TRxList(O).Missing`, `Bag['k'].Name`, the unbound `[]`s.
  Hermetic: tests\fixtures\v165-res\lib is indexed as the library store, app as the project. Lines are found by
  their statement text, so the fixture can grow.

  Usage: pwsh -File tests\autotest\run_v165_EXT165_RES.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\drag-lint-v165-res-$PID",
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
$Fx   = Join-Path $Repo 'tests\fixtures\v165-res'
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$LibSrc = Join-Path $WorkDir 'lib'; $AppSrc = Join-Path $WorkDir 'app'
New-Item -ItemType Directory -Force $LibSrc, $AppSrc | Out-Null
Copy-Item "$Fx\lib\*" $LibSrc
Copy-Item "$Fx\app\*" $AppSrc
$Lib = Join-Path $WorkDir 'lib.sqlite'
$Db  = Join-Path $WorkDir 'app.sqlite'
$Src = [IO.File]::ReadAllLines((Join-Path $AppSrc 'RxUse.pas'))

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
function LineOf([string]$Stmt) {
  for ($i = 0; $i -lt $Src.Count; $i++) { if ($Src[$i].Trim() -eq $Stmt) { return $i + 1 } }
  throw "fixture statement not found: $Stmt"
}

Push-Location $WorkDir
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $LibSrc --db $Lib --library-db none *> "$Lib.log" }
  Check 'library stub indexes' ($LASTEXITCODE -eq 0) "see $Lib.log"
  & { $ErrorActionPreference = 'Continue'; & $Exe index $AppSrc --db $Db --library-db $Lib *> "$Db.log" }
  Check 'project indexes against the stub library' ($LASTEXITCODE -eq 0) "see $Db.log"

  $rows = Sql ("SELECT r.start_line AS l, r.start_col AS c, r.kind AS k, r.name_text AS n, r.receiver_text AS rcv, " +
               "r.external_target AS x FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE '%RxUse.pas' " +
               "AND r.kind IN ('member-access', 'index-access') ORDER BY r.start_line, r.start_col")
  Check 'refs were read' ($rows.Count -gt 0)

  # statement, ref kind, name (member) or receiver ([]), expected external_target ('' = unbound), label
  $want = @(
    @('L.Clear;',                            'member-access', 'Clear',  'RxLib.TRxList.Clear',  'CONTROL member on a library-typed parameter'),
    @('L[0].Run;',                           'index-access',  'L',      'RxLib.TRxList.Items',  'X1 L[0] -> default property'),
    @('L[0].Run;',                           'member-access', 'Run',    'RxLib.TRxItem.Run',    'CONTROL L[0].Run'),
    @('H.Src.Lst[1].Run;',                   'index-access',  'H.Src.Lst', 'RxLib.TRxList.Items', 'X1 member chain then [1]'),
    @('S := L.Items[2].Name;',               'index-access',  'L.Items', '',                    'X1 TWIN own index of an indexed property'),
    @('H.Src.Arr[0].Run;',                   'index-access',  'H.Src.Arr', '',                  'X1 TWIN TArray member'),
    @('H.Src.Bag[0].Run;',                   'index-access',  'H.Src.Bag', 'RxLib.TRxBag.Items', 'X1 overloaded default property: one name'),
    @('H.Src.Bag[0].Run;',                   'member-access', 'Run',    '',                     'X4 overloads of different types: no first-overload guess (was TRxOther.Run)'),
    @("S := H.Src.Bag['k'].Name;",           'member-access', 'Name',   '',                     'X4 TWIN'),
    @('H.Src.Grid[0, 1].Clear;',             'member-access', 'Clear',  'RxLib.TRxList.Clear',  'CONTROL Grid[0, 1] (2-dim array, one group)'),
    @('H.Src.Grid[0, 1].Clear;',             'index-access',  'H.Src.Grid', '',                 'X1 TWIN static array member'),
    @('H.Src.Grid[0][1].Clear;',             'member-access', 'Clear',  'RxLib.TRxList.Clear',  'X5 Grid[0][1] takes both dimensions'),
    @('H.Src.Grid[0][1].Clear;',             'index-access',  'H.Src.Grid[0]', '',              'X1 TWIN half-indexed array'),
    @('S := H.Src.Grid[0][1].Name;',         'member-access', 'Name',   '',                     'X5 Grid[0][1].Name unbound (was TRxItem.Name, WRONG)'),
    @('S := H.Src.Grid[0][1][2].Name;',      'member-access', 'Name',   'RxLib.TRxItem.Name',   'X5 third group steps TRxList default property'),
    @('S := H.Src.Grid[0][1][2].Name;',      'index-access',  'H.Src.Grid[0][1]', 'RxLib.TRxList.Items', 'X1 subscript on an array element of a library type'),
    @('H.Src.Nest[0, 1].Clear;',             'member-access', 'Clear',  'RxLib.TRxList.Clear',  'X5 Nest[0, 1] on array of array'),
    @('H.Src.Nest[0][1].Clear;',             'member-access', 'Clear',  'RxLib.TRxList.Clear',  'CONTROL Nest[0][1]'),
    @('TRxList(O).Clear;',                   'member-access', 'Clear',  'RxLib.TRxList.Clear',  'CONTROL library cast'),
    @('N := PRxRec(P).Count;',               'member-access', 'Count',  'RxLib.TRxRec.Count',   'X2 pointer cast, implicit dereference'),
    @('N := PRxRec(P)^.Count;',              'member-access', 'Count',  'RxLib.TRxRec.Count',   'X2 pointer cast, explicit ^'),
    @('PRxRec(P).Item.Run;',                 'member-access', 'Run',    'RxLib.TRxItem.Run',    'X2 pointer cast, then a member'),
    @('S := TRxList(O).Missing;',            'member-access', 'Missing', '',                    'TWIN no such member'),
    @('TRxList(O)[0].Run;',                  'member-access', 'Run',    'RxLib.TRxItem.Run',    'X3 TRxList(O)[0].Run'),
    @('TRxList(O)[0].Run;',                  'index-access',  'TRxList(O)', 'RxLib.TRxList.Items', 'X1 + X3 TRxList(O)[0]'),
    @('S := TRxList(O).Items[0].Name;',      'member-access', 'Name',   'RxLib.TRxItem.Name',   'X3 TRxList(O).Items[0].Name'),
    @('S := TRxList(O).Items[0].Name;',      'index-access',  'TRxList(O).Items', '',           'X1 TWIN own index after a cast'),
    @('S := TRxSrc(O).Lst[0].Name;',         'member-access', 'Name',   'RxLib.TRxItem.Name',   'X3 TRxSrc(O).Lst[0].Name'),
    @('S := TRxSrc(O).Lst[0].Name;',         'index-access',  'TRxSrc(O).Lst', 'RxLib.TRxList.Items', 'X1 + X3 TRxSrc(O).Lst[0]'),
    @('S := TRxSrc(O).Grid[0, 1][2].Name;',  'member-access', 'Name',   'RxLib.TRxItem.Name',   'X3 + X5 TRxSrc(O).Grid[0, 1][2].Name'),
    @('N := Q^.Count;',                      'member-access', 'Count',  'RxLib.TRxRec.Count',   'X2 Q^ (Q: PRxRec)'),
    @('N := Q.Count;',                       'member-access', 'Count',  'RxLib.TRxRec.Count',   'X2 Q (Q: PRxRec), implicit dereference'),
    @('C := S[1];',                          'index-access',  'S',      '',                     'X1 TWIN string subscript')
  )
  foreach ($w in $want) {
    $line = LineOf $w[0]
    $hit = @($rows | Where-Object { [int]$_.l -eq $line -and $_.k -eq $w[1] -and
             $(if ($w[1] -eq 'index-access') { $_.rcv -replace ' ', '' -eq ($w[2] -replace ' ', '') } else { $_.n -eq $w[2] }) })
    $exp = if ($w[3] -eq '') { $null } else { $w[3] }
    $ok  = ($hit.Count -eq 1) -and ($hit[0].x -eq $exp)
    Check ("line {0}: {1} -> {2}" -f $line, $w[4], $(if ($exp) { $exp } else { 'unbound' })) $ok ("got: " + ($hit | ConvertTo-Json -Compress))
  }

  # X12 (REQUESTS FACTS.1b; a PIN, no code change): refs.access_mode '?' (a subscripted LHS, `B.Slots[0] := 1`) and
  # 'addr' (`@B.Count`) are undecided, so the resolver's member_accesses.mode (from the line: write / read) decides
  # the `usages` bucket. A reader that took '?' / 'addr' literally would put these sites in `calls`.
  $ModeSrc = Join-Path $Repo 'tests\fixtures\v165-res\modes'
  $ModeDir = Join-Path $WorkDir 'modes'
  New-Item -ItemType Directory -Force $ModeDir | Out-Null
  Copy-Item "$ModeSrc\*" $ModeDir
  $Db = Join-Path $WorkDir 'modes.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $ModeDir --db $Db --library-db none *> "$Db.log" }
  Check 'X12 modes fixture indexes' ($LASTEXITCODE -eq 0) "see $Db.log"
  $m = Sql ("SELECT r.start_line AS l, r.name_text AS n, r.access_mode AS am, ma.mode AS mm FROM refs r " +
            "JOIN member_accesses ma ON ma.ref_id = r.id WHERE r.kind = 'member-access' ORDER BY r.start_line")
  $Src = [IO.File]::ReadAllLines((Join-Path $ModeDir 'uModeQ.pas'))
  foreach ($p in @(@('B.Slots[0] := 1;', 'Slots', '?/write'), @('P := @B.Count;', 'Count', 'addr/read'),
                   @('B.Cells[1] := 2;', 'Cells', '?/write'), @('P := @B.Slots;', 'Slots', 'addr/read'),
                   @('if B.Count > 0 then', 'Count', 'read/read'), @('B.Count := 0;', 'Count', 'write/write'))) {
    $line = LineOf $p[0]
    $hit  = @($m | Where-Object { [int]$_.l -eq $line -and $_.n -eq $p[1] })
    $got  = if ($hit.Count -eq 1) { "$($hit[0].am)/$($hit[0].mm)" } else { "rows=$($hit.Count)" }
    Check ("X12 line {0} {1}: access_mode/mode = {2}" -f $line, $p[1], $p[2]) ($got -eq $p[2]) "got $got"
  }
  $want = [ordered]@{
    Slots = "reads=$(LineOf 'P := @B.Slots;'),$(LineOf 'if B.Slots[1] > 0 then') writes=$(LineOf 'B.Slots[0] := 1;') calls="
    Count = "reads=$(LineOf 'P := @B.Count;'),$(LineOf 'if B.Count > 0 then') writes=$(LineOf 'B.Count := 0;') calls="
    Cells = "reads= writes=$(LineOf 'B.Cells[1] := 2;') calls="
  }
  foreach ($n in $want.Keys) {
    $raw = & { $ErrorActionPreference = 'Continue'; & $Exe usages --name $n --db $Db --json 2>$null }
    $got = 'no answer'
    try {
      $j = ($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ }
      $got = ('reads=' + ((@($j.reads | ForEach-Object { [int]$_.line }) | Sort-Object) -join ',') +
              ' writes=' + ((@($j.writes | ForEach-Object { [int]$_.line }) | Sort-Object) -join ',') +
              ' calls=' + ((@($j.calls | ForEach-Object { [int]$_.line }) | Sort-Object) -join ','))
    } catch { }
    Check ("X12 usages {0}: '?' and 'addr' fall back to member_accesses.mode ({1})" -f $n, $want[$n]) ($got -eq $want[$n]) "got $got"
  }
}
finally { Pop-Location }
if (-not $KeepWorkDir) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { } }
Write-Host ("run_v165_EXT165_RES: {0} passed, {1} failed" -f $script:Passed, $script:FailCount)
if ($script:Failed) { exit 1 } else { exit 0 }
