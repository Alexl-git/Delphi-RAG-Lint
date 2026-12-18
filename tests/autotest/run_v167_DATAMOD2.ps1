# Acceptance runner for lane DATAMOD-2 (1.67, data-module tooling: D1 leftovers + the D2 rules).
#
# Usage: run_v167_DATAMOD2.ps1 [-Exe <drag-lint.exe>] [-Scratch <dir>]
#
# Fixture tests\fixtures\v167\DATAMOD2 (indexed into <Scratch>\fx\fx.sqlite):
#   DmSmall  data module: conn, qryUsed (UpdateObject = updUsed), updUsed, qryUnused, qryByString (FindComponent),
#            qryWith (with dmSmall do), dsUnused, qryShared (bound by FrmA/B/C), qryPair (FrmA/B), qryChain (FrmD/E/F,
#            FrmD opens FrmE and FrmF), qryCode (dmSmall.qryCode.Open in FrmA/B/C); uses Vcl.Dialogs.
#   DmUi     data module that writes FrmA.Caption (datamodule-form-global) and binds FrmA.conMain in its .dfm.
#   DmClean  small clean module (negative).          DmBig  26 datasets (datamodule-too-large).
#   DmRes    UI resource module (image list, Vcl.Forms / Vcl.Dialogs, no data component): ui-unit-in-uses silent.
#   FrmA..F  forms binding DmSmall datasets.          VmOrders  a ViewModel with no .dfm (FMemOrders, FDsOrders, FMemSpare).
#   VmTwin   two classes of one unit, each with FMem (the ORM3 uGridPopup shape).
# Lines that must report carry "// FIRE <rule>".
#
# positive-control: datamodule-too-large
# positive-control: datamodule-component-unused
# positive-control: datamodule-ui-unit-in-uses
# positive-control: dataset-shared-by-unrelated-forms
#
#   L1-L4  datamodule list (sizes per module; --all adds forms and code-built holders)
#   C1-C7  datamodule report of a unit / class with no .dfm (ORM3 ViewModel shape) instead of a refusal
#   M1-M6  ask datamodule-map
#   W1-W7  .dfm bindings in usages --rw and query find-callers (plain and --resolved)
#   R*     the four D2 rules: exact FIRE lines with --rule and in a plain lint-all (ON by default), severities,
#          --disable -> 0, thresholds from the config, one finding per place with datamodule-form-global
#   F1     datamodule-form-global names the form components the module's .dfm binds
param(
  [string]$Exe = '',
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Exe) { $Exe = $(& "$PSScriptRoot\lib\DefaultEngineExe.ps1") }
$Exe = (Resolve-Path $Exe).Path
$ownScratch = -not $Scratch
if ($ownScratch) { $Scratch = Join-Path $env:TEMP "datamod2-run-$PID" }
[IO.Directory]::CreateDirectory($Scratch) | Out-Null
$script:fail = 0; $script:pass = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; Write-Host "PASS  $name" } else { $script:fail++; Write-Host "FAIL  $name  $detail" -ForegroundColor Red }
}
function Run-Engine([string[]]$a) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>&1 | ForEach-Object { "$_" } } | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Json-Of([string[]]$a) {
  $r = & { $ErrorActionPreference = 'Continue'; & $Exe @a 2>$null | Out-String }
  try { return ($r | ConvertFrom-Json | ForEach-Object { $_ }) } catch { return $null }
}
function Leaf([string]$p) { if ($p) { [IO.Path]::GetFileName($p) } else { '' } }
function Same([object[]]$got, [object[]]$exp) { ((@($got) | Sort-Object) -join '|') -eq ((@($exp) | Sort-Object) -join '|') }

# lint-all findings as "File.pas:line rule"
function Get-Found([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return ,@() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.rule -ne 'library-rules-not-run' } | ForEach-Object {
    $r = if ($_.rule_id) { $_.rule_id } else { $_.rule }
    $p = if ($_.file_path) { $_.file_path } elseif ($_.path) { $_.path } else { $_.file }
    "{0}:{1} {2}" -f (Split-Path $p -Leaf), $_.start_line, $r })
}
function Get-Rows([string[]]$Argv) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe @Argv --json 2>$null }
  $txt = ($raw | Where-Object { $_ -is [string] }) -join "`n"
  $i = $txt.IndexOf('['); if ($i -lt 0) { return ,@() }
  return ,@($txt.Substring($i) | ConvertFrom-Json | ForEach-Object { $_ })
}
function Get-Wanted([string]$Src, [string]$R) {
  return ,@(Get-ChildItem $Src -Include *.pas, *.dpr -Recurse | ForEach-Object { $f = $_; $n = 0
    [IO.File]::ReadAllLines($f.FullName) | ForEach-Object { $n++; if ($_ -match "// FIRE $R\b") { "{0}:{1} {2}" -f $f.Name, $n, $R } } })
}
function Line-Of([string]$file, [string]$text) {
  $n = 0; foreach ($l in [IO.File]::ReadAllLines($file)) { $n++; if ($l -eq $text) { return $n } }; return -1
}
function Newest([string]$out, [string]$filter) {
  Get-ChildItem $out -Recurse -Filter $filter -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
}
function Meta-Of([string]$out) {
  $m = Newest $out 'meta.json'
  if (-not $m) { return $null }
  (Get-Content $m.FullName -Raw | ConvertFrom-Json | ForEach-Object { $_ }).emitter
}
function Csv-Keys([string]$out, [string]$row) {
  $c = Newest $out 'datamodule_map.csv'
  if (-not $c) { return @() }
  @(Import-Csv $c.FullName | Where-Object { $_.row -eq $row } | ForEach-Object {
      if ($row -eq 'edge') { "$($_.kind):$($_.name)>$($_.target)" } else { "$($_.kind):$($_.name)" } } | Sort-Object)
}

try {
  $fx = Join-Path $Scratch 'fx'
  if (Test-Path $fx) { [IO.Directory]::Delete($fx, $true) }
  [IO.Directory]::CreateDirectory($fx) | Out-Null
  Get-ChildItem (Join-Path $repo 'tests\fixtures\v167\DATAMOD2') -File | ForEach-Object { Copy-Item $_.FullName (Join-Path $fx $_.Name) }
  $db = Join-Path $fx 'fx.sqlite'
  $ix = Run-Engine @('index', $fx, '--db', $db)
  Check 'setup: fixture indexed' (($ix.Code -eq 0) -and (Test-Path $db)) $ix.Text
  $cfg = Join-Path $Scratch 'cfg.json'
  [IO.File]::WriteAllText($cfg, '{}', [Text.Encoding]::ASCII)

  # ---- L: datamodule list
  $l1 = Json-Of @('datamodule', 'list', '--db', $db, '--json')
  $mods = @($l1.modules)
  Check 'L1 list: the five data modules, biggest first, ties by name (dmBig, dmSmall, dmClean, dmRes, dmUi)' ((@($mods | ForEach-Object { $_.name }) -join ',') -eq 'dmBig,dmSmall,dmClean,dmRes,dmUi') "got $(@($mods | ForEach-Object { $_.name }) -join ',')"
  $s = $mods | Where-Object { $_.name -eq 'dmSmall' } | Select-Object -First 1
  Check 'L2 dmSmall sizes: components 11, datasets 8, sources 1, connections 1, updates 1, consumers 3 units + 6 dfm, unused 2' ($s -and
    $s.components -eq 11 -and $s.datasets -eq 8 -and $s.datasources -eq 1 -and $s.connections -eq 1 -and $s.updates -eq 1 -and
    $s.consumer_units -eq 3 -and $s.consumer_dfms -eq 6 -and $s.unused -eq 2 -and $s.kind -eq 'data module') ($s | ConvertTo-Json -Compress)
  $l3 = Json-Of @('datamodule', 'list', '--db', $db, '--json', '--all')
  $all = @($l3.modules)
  Check 'L3 --all adds the six forms (kind form) and the code holders VmOrders, VmTwin (kind code)' (($all.Count -eq 13) -and
    (@($all | Where-Object { $_.kind -eq 'form' }).Count -eq 6) -and (@($all | Where-Object { $_.kind -eq 'code' -and $_.name -eq 'VmOrders' }).Count -eq 1) -and (@($all | Where-Object { $_.kind -eq 'code' }).Count -eq 2)) "got $($all.Count): $(@($all | ForEach-Object { "$($_.name)/$($_.kind)" }) -join ',')"
  $l4 = Run-Engine @('datamodule', 'list', '--db', $db)
  Check 'L4 text: one line per module, dmBig with components 26 and datasets 26' (($l4.Code -eq 0) -and ($l4.Text -match '(?m)^\s*dmBig\b.*components 26\b.*datasets 26\b')) $l4.Text

  # ---- C: report of a holder with no .dfm
  $c1 = Json-Of @('datamodule', 'report', 'VmOrders', '--db', $db, '--json')
  Check 'C1 report VmOrders (no .dfm): kind code, 3 components (2 datasets, 1 data source)' ($c1 -and $c1.module.kind -eq 'code' -and
    $c1.counts.components -eq 3 -and $c1.counts.dataset -eq 2 -and $c1.counts.datasource -eq 1) ($c1 | ConvertTo-Json -Compress -Depth 3)
  $mo = @($c1.components) | Where-Object { $_.name -eq 'FMemOrders' } | Select-Object -First 1
  Check 'C2 FMemOrders: code op Open in VmOrders.pas; DataSet assigned in code: FDsOrders := FMemOrders' ($mo -and
    (@($mo.code_ops | Where-Object { $_.op -eq 'Open' -and (Leaf $_.file) -eq 'VmOrders.pas' }).Count -eq 1) -and
    (@($c1.code_bindings | Where-Object { $_.target -eq 'FDsOrders' -and $_.source -eq 'FMemOrders' }).Count -eq 1)) ($c1 | ConvertTo-Json -Compress -Depth 4)
  Check 'C3 unused = FMemSpare only' ((@($c1.unused) -join ',') -eq 'FMemSpare') "got $(@($c1.unused) -join ',')"
  Check 'C4 consumers: FrmA.pas (uses VmOrders)' ((@($c1.consumers.code | ForEach-Object { Leaf $_.file }) -join ',') -eq 'FrmA.pas') "got $(@($c1.consumers.code | ForEach-Object { Leaf $_.file }) -join ',')"
  $c5 = Json-Of @('datamodule', 'report', 'TOrdersViewModel', '--db', $db, '--json')
  Check 'C5 the class TOrdersViewModel names the same holder' ($c5 -and $c5.module.kind -eq 'code' -and $c5.counts.components -eq 3)
  $c6 = Run-Engine @('datamodule', 'report', 'NoSuchHolder', '--db', $db)
  Check 'C6 a name that is neither a .dfm nor a data holder still exits 1' ($c6.Code -eq 1) "exit=$($c6.Code)"
  $c7 = Json-Of @('datamodule', 'report', 'VmTwin', '--db', $db, '--json')
  Check 'C7 VmTwin: two classes each with FMem, both counted as used (no unused); 2 components' ($c7 -and $c7.counts.components -eq 2 -and (@($c7.unused).Count -eq 0)) ($c7 | ConvertTo-Json -Compress -Depth 3)

  # ---- M: ask datamodule-map
  $o = Join-Path $Scratch 'map1'
  $m1 = Run-Engine @('ask', 'datamodule-map', '--target', 'dmSmall', '--db', $db, '--plain', '--out-root', $o)
  Check 'M1 ask datamodule-map dmSmall exits 0 and writes datamodule_map.csv' (($m1.Code -eq 0) -and (Newest $o 'datamodule_map.csv')) $m1.Text
  $nodes = Csv-Keys $o 'node'
  Check 'M2 nodes: 11 components, 3 code consumers, 6 .dfm consumers' ((@($nodes | Where-Object { $_ -match '^(dataset|datasource|connection|transaction|update|other):' }).Count -eq 11) -and
    (@($nodes | Where-Object { $_ -match '^consumer-code:' }).Count -eq 3) -and (@($nodes | Where-Object { $_ -match '^consumer-dfm:' }).Count -eq 6)) ($nodes -join ' ')
  $edges = Csv-Keys $o 'edge'
  Check 'M3 edges: FrmB.dfm binds qryShared, qryUsed uses conn, FrmC.pas calls qryCode' (($edges -contains 'binds:FrmB.dfm>qryShared') -and
    ($edges -contains 'connection:qryUsed>conn') -and ($edges -contains 'calls:FrmC.pas>qryCode')) ($edges -join ' ')
  $mm = Meta-Of $o
  Check 'M4 meta: Components 11, Datasets 8, ConsumerUnits 3, ConsumerDfms 6, Unused 2' ($mm -and $mm.Components -eq 11 -and $mm.Datasets -eq 8 -and
    $mm.ConsumerUnits -eq 3 -and $mm.ConsumerDfms -eq 6 -and $mm.Unused -eq 2) ($mm | ConvertTo-Json -Compress)
  $csvf = Newest $o 'datamodule_map.csv'
  $un = if ($csvf) { @(Import-Csv $csvf.FullName | Where-Object { $_.row -eq 'node' -and $_.detail -match '\bunused\b' } | ForEach-Object { $_.name } | Sort-Object) } else { @() }
  Check 'M5 the unused components are marked: dsUnused, qryUnused' (($un -join ',') -eq 'dsUnused,qryUnused') "got $($un -join ',')"
  $m6 = Run-Engine @('ask', 'datamodule-map', '--target', 'NoSuchModule', '--db', $db, '--plain', '--out-root', (Join-Path $Scratch 'map2'))
  Check 'M6 unknown module: refused with a reason' (($m6.Code -ne 0) -and ($m6.Text -match 'datamodule-map: no')) $m6.Text
  $o3 = Join-Path $Scratch 'map3'
  $m7 = Run-Engine @('ask', 'datamodule-map', '--target', 'dmUi', '--db', $db, '--plain', '--out-root', $o3)
  Check 'M7 dmUi: link to another module FrmA.conMain drawn as an external node' (($m7.Code -eq 0) -and ((Csv-Keys $o3 'node') -contains 'external:FrmA.conMain')) ((Csv-Keys $o3 'node') -join ' ')

  # ---- W: .dfm bindings in usages --rw and find-callers
  $w1 = Json-Of @('usages', '--rw', '--name', 'qryShared', '--db', $db, '--json')
  $t1 = @($w1.targets) | Where-Object { $_.qname -match 'TdmSmall\.qryShared$' } | Select-Object -First 1
  Check 'W1 usages --rw qryShared: dfm_bindings 3 (FrmA/B/C .dfm), totals.dfm_bindings 3' ($t1 -and (@($t1.dfm_bindings).Count -eq 3) -and
    ($t1.totals.dfm_bindings -eq 3) -and ((@($t1.dfm_bindings | ForEach-Object { Leaf $_.file } | Sort-Object) -join ',') -eq 'FrmA.dfm,FrmB.dfm,FrmC.dfm')) ($w1 | ConvertTo-Json -Compress -Depth 4)
  $w2 = Run-Engine @('usages', '--rw', '--name', 'qryShared', '--db', $db)
  Check 'W2 usages --rw text: "dfm bindings (3):"' ($w2.Text -match 'dfm bindings \(3\):') $w2.Text
  $w3 = Get-Rows @('query', 'find-callers', '--name', 'qryShared', '--db', $db)
  Check 'W3 find-callers qryShared --json: 3 rows of kind dfm_binding' ((@($w3 | Where-Object { $_.kind -eq 'dfm_binding' }).Count -eq 3)) ($w3 | ConvertTo-Json -Compress -Depth 3)
  $w4 = Run-Engine @('query', 'find-callers', '--name', 'qryShared', '--db', $db)
  Check 'W4 find-callers text: exit 0 and "dfm bindings: 3 in 3 .dfm file(s)" (no code caller: exit 1 before)' (($w4.Code -eq 0) -and ($w4.Text -match 'dfm bindings: 3 in 3 \.dfm file\(s\)')) "exit=$($w4.Code) $($w4.Text)"
  $w5 = Get-Rows @('query', 'find-callers', '--resolved', '--name', 'qryShared', '--db', $db)
  Check 'W5 find-callers --resolved: 3 rows with confidence dfm' ((@($w5 | Where-Object { $_.confidence -eq 'dfm' }).Count -eq 3)) ($w5 | ConvertTo-Json -Compress -Depth 3)
  $w6 = Run-Engine @('query', 'find-callers', '--name', 'qryUnused', '--db', $db)
  Check 'W6 find-callers qryUnused: exit 1, no dfm row (the reader invents nothing)' (($w6.Code -eq 1) -and ($w6.Text -notmatch 'dfm bindings')) "exit=$($w6.Code) $($w6.Text)"
  $w7 = Get-Rows @('query', 'find-callers', '--name', 'Go', '--db', $db)
  Check 'W7 find-callers of a routine (Go) carries no dfm row' ((@($w7 | Where-Object { $_.kind -eq 'dfm_binding' }).Count -eq 0))

  # ---- R: the four rules
  $rules = @(
    @{ Id = 'datamodule-too-large';              Sev = 'info' },
    @{ Id = 'datamodule-component-unused';       Sev = 'hint' },
    @{ Id = 'datamodule-ui-unit-in-uses';        Sev = 'warning' },
    @{ Id = 'dataset-shared-by-unrelated-forms'; Sev = 'hint' })
  $plain = Get-Found @('lint-all', '--db', $db, '--config', $cfg)
  $cat = Json-Of @('rules', '--json')
  $catRows = @($cat | ForEach-Object { $_ }) + @($cat.rules)
  foreach ($R in $rules) {
    $id = $R.Id
    $want = Get-Wanted $fx $id
    $got = Get-Found @('lint-all', '--db', $db, '--config', $cfg, '--rule', $id)
    Check "R $id --rule: exactly the $($want.Count) FIRE line(s)" (($want.Count -gt 0) -and (Same $got $want)) "want $($want -join ', ') got $($got -join ', ')"
    $mine = @($plain | Where-Object { $_ -match " $id$" })
    Check "R $id ON by default: a plain lint-all reports the same lines" (Same $mine $want) "got $($mine -join ', ')"
    $off = @(Get-Found @('lint-all', '--db', $db, '--config', $cfg, '--disable', $id) | Where-Object { $_ -match " $id$" })
    Check "R $id --disable: 0 (positive control: the --rule run above)" ($off.Count -eq 0) ($off -join ', ')
    $row = $catRows | Where-Object { $_.id -eq $id } | Select-Object -First 1
    Check "R $id catalog: default_enabled, default_severity $($R.Sev)" ($row -and ($row.default_enabled -eq $true) -and ($row.default_severity -eq $R.Sev)) ($row | ConvertTo-Json -Compress)
  }
  # one finding per place: datamodule-form-global covers "uses FrmA" in DmUi; without it, ui-unit-in-uses reports it
  $usesLine = Line-Of (Join-Path $fx 'DmUi.pas') '  FrmA;'
  $withFg = Get-Found @('lint-all', '--db', $db, '--config', $cfg)
  Check 'R ui-unit-in-uses stays silent on DmUi "uses FrmA" while datamodule-form-global reports DmUi' ((-not ($withFg -contains "DmUi.pas:$usesLine datamodule-ui-unit-in-uses")) -and
    (@($withFg | Where-Object { $_ -match '^DmUi\.pas:\d+ datamodule-form-global$' }).Count -eq 1)) ($withFg -join ', ')
  $noFg = Get-Found @('lint-all', '--db', $db, '--config', $cfg, '--disable', 'datamodule-form-global')
  Check 'R positive control: with datamodule-form-global disabled, ui-unit-in-uses reports DmUi "uses FrmA"' ($noFg -contains "DmUi.pas:$usesLine datamodule-ui-unit-in-uses") ($noFg -join ', ')
  # thresholds from the config
  $cfg2 = Join-Path $Scratch 'cfg2.json'
  [IO.File]::WriteAllText($cfg2, '{ "thresholds": { "datamodule-too-large": 30, "dataset-shared-by-unrelated-forms": 2 } }', [Text.Encoding]::ASCII)
  $t2 = Get-Found @('lint-all', '--db', $db, '--config', $cfg2)
  Check 'R thresholds: datasets 30 silences dmBig; shared 2 adds qryPair (FrmA + FrmB)' ((@($t2 | Where-Object { $_ -match ' datamodule-too-large$' }).Count -eq 0) -and
    ($t2 -contains ("DmSmall.pas:{0} dataset-shared-by-unrelated-forms" -f (Line-Of (Join-Path $fx 'DmSmall.pas') '    qryPair: TFDQuery;')))) ($t2 -join ', ')
  # severities as lint-all prints them
  $rows = Get-Rows @('lint-all', '--db', $db, '--config', $cfg)
  foreach ($R in $rules) {
    $sev = @($rows | Where-Object { ($_.rule_id -eq $R.Id) -or ($_.rule -eq $R.Id) } | ForEach-Object { $_.severity } | Sort-Object -Unique)
    Check "R $($R.Id) findings carry severity $($R.Sev)" (($sev -join ',') -eq $R.Sev) "got $($sev -join ',')"
  }
  # ---- F1: datamodule-form-global names the form components the module's .dfm binds
  $fg = @($rows | Where-Object { (($_.rule_id -eq 'datamodule-form-global') -or ($_.rule -eq 'datamodule-form-global')) -and ((Leaf $(if ($_.file_path) { $_.file_path } else { $_.file })) -eq 'DmUi.pas') })
  Check 'F1 datamodule-form-global on DmUi names the .dfm binding qryUi.Connection = FrmA.conMain' (($fg.Count -eq 1) -and ($fg[0].message -match 'FrmA\.conMain')) ($fg | ConvertTo-Json -Compress)
}
finally {
  if ($ownScratch -and (Test-Path $Scratch)) { try { [IO.Directory]::Delete($Scratch, $true) } catch { } }
}
Write-Host ''
Write-Host "RESULT: $($script:pass) passed, $($script:fail) failed"
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
