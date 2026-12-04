<#
  run_classref_type_use.ps1 -- FOLD-PROBE (1.63, F9 follow-up): a `type_use` ref that names a
  `class of X` declaration (symbols.kind = 'classref') binds to that classref symbol.

  BEFORE: the type_use candidate universe (Storage.SQLite ResolveTypeUseRefs TYPE_UNIVERSE), the
  resolver's type-name map (GetTypeCandidates) and LookupTypeName's TYPE_LIKE set all listed
  class / interface / record / type / enum but not classref, so `C: TItemClass` stayed
  symbol_id NULL -- same-unit and cross-unit alike.

  WHAT THIS GUARD PINS (fixture tests\fixtures\classref-type-use)
    TU-CROSS  CrUser uses CrBase: the 3 type_use refs of TItemClass (field, const, local var)
              bind to CrBase.TItemClass (kind classref)
    TU-LOCAL  TLocalClass (declared in CrUser itself) binds to CrUser.TLocalClass
    NEG-SCOPE TOtherClass is a classref of CrOther, which CrUser does NOT use: stays NULL
    POS-CLASS TItemA type_use binds to the class (positive control: unchanged path)
    POS-CTOR  `TItemA.Create` member-access has a certain edge to TItemA.Create (control)
    CTOR-VAR  `C.Create` (C: TItemClass) member-access binds to TItemA.Create
    CTOR-IDX  `ItemClasses[I].Create` (const array of TItemClass) binds to TItemA.Create

  Usage: pwsh -File tests\autotest\run_classref_type_use.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Exe = '')
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }   # 1.66: DRAGLINT_EXE, this tree's dll-win64, else its own Debug build
try {
$ErrorActionPreference = 'Stop'
$script:fail = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $tag = if ($Ok) { 'PASS' } else { 'FAIL' }
  Write-Host ("[{0}] {1}{2}" -f $tag, $Name, $(if ($Detail) { "  ($Detail)" } else { '' }))
  if (-not $Ok) { $script:fail = $true }
}
$exePath = (Resolve-Path $Exe).Path
$fixDir  = (Resolve-Path (Join-Path $PSScriptRoot '..\fixtures\classref-type-use')).Path
$scratch = Join-Path C:\TEMP "draglint_classref_type_use_$PID"
if (Test-Path $scratch) { [System.IO.Directory]::Delete($scratch, $true) }
New-Item -ItemType Directory -Path $scratch | Out-Null
Copy-Item (Join-Path $fixDir '*') $scratch
$db = Join-Path $scratch 'classref_tu.sqlite'

function Sql([string]$Query) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $exePath sql --db $db --json --limit 1000 --query $Query 2>$null }) -join "`n"
  $b = $raw.IndexOf('{')
  if ($b -lt 0) { throw "sql returned no JSON for: $Query" }
  $o = $raw.Substring($b) | ConvertFrom-Json | ForEach-Object { $_ }
  $names = @($o.columns | ForEach-Object { $_.name })
  $out = @()
  foreach ($r in @($o.rows)) {
    $h = @{}
    for ($i = 0; $i -lt $names.Count; $i++) { $h[$names[$i]] = $r[$i] }
    $out += $h
  }
  return ,@($out)
}

& { $ErrorActionPreference = 'Continue'; & $exePath index $scratch --db $db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'index exits 0' ($LASTEXITCODE -eq 0) "exit=$LASTEXITCODE"

function RefsOf([string]$Kind, [string]$Name) {
  return (Sql ("SELECT r.id, r.start_line AS ln, r.symbol_id AS sid, s.kind AS sk, s.qualified_name AS q " +
    "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id " +
    "WHERE f.path LIKE '%CrUser.pas' AND r.kind = '$Kind' AND r.name_text = '$Name' ORDER BY r.start_line"))
}
function Bound([object[]]$Rows, [string]$Q, [string]$K) {
  return @($Rows | Where-Object { ($_.q -eq $Q) -and ($_.sk -eq $K) }).Count
}

$cross = @(RefsOf 'type_use' 'TItemClass')
Check 'TU-CROSS 3 type_use refs of TItemClass' ($cross.Count -eq 3) "rows=$($cross.Count)"
Check 'TU-CROSS all bind to CrBase.TItemClass (classref)' ((Bound $cross 'CrBase.TItemClass' 'classref') -eq 3) `
  ("bound=" + (($cross | ForEach-Object { "$($_.ln):$($_.q)" }) -join ','))
$local = @(RefsOf 'type_use' 'TLocalClass')
Check 'TU-LOCAL TLocalClass binds to CrUser.TLocalClass' (($local.Count -eq 1) -and ((Bound $local 'CrUser.TLocalClass' 'classref') -eq 1)) `
  ("rows=$($local.Count) q=" + (($local | ForEach-Object { $_.q }) -join ','))
$neg = @(RefsOf 'type_use' 'TOtherClass')
Check 'NEG-SCOPE TOtherClass (unit not used) stays unresolved' (($neg.Count -eq 1) -and ($null -eq $neg[0].sid)) `
  ("rows=$($neg.Count) sid=" + (($neg | ForEach-Object { $_.sid }) -join ','))
$pos = @(RefsOf 'type_use' 'TItemA')
Check 'POS-CLASS TItemA type_use binds to CrBase.TItemA' (($pos.Count -ge 1) -and ((Bound $pos 'CrBase.TItemA' 'class') -eq $pos.Count)) `
  "rows=$($pos.Count)"

$ctor = (Sql ("SELECT r.start_line AS ln, r.start_col AS col, s.qualified_name AS q, " +
  "(SELECT count(*) FROM call_edges e WHERE e.ref_id = r.id AND e.target_symbol_id = r.symbol_id) AS ne " +
  "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id " +
  "WHERE f.path LIKE '%CrUser.pas' AND r.kind = 'member-access' AND r.name_text = 'Create' ORDER BY r.start_line"))
$byLine = @{}
foreach ($c in $ctor) { $byLine[[int]$c.ln] = $c }
$p = $byLine[33]
Check 'POS-CTOR TItemA.Create binds with an edge' (($null -ne $p) -and ($p.q -eq 'CrBase.TItemA.Create') -and ([int]$p.ne -eq 1)) `
  $(if ($p) { "q=$($p.q) edges=$($p.ne)" } else { 'no ref' })
$v = $byLine[35]
Check 'CTOR-VAR C.Create (C: TItemClass) binds to TItemA.Create' (($null -ne $v) -and ($v.q -eq 'CrBase.TItemA.Create') -and ([int]$v.ne -eq 1)) `
  $(if ($v) { "q=$($v.q) edges=$($v.ne)" } else { 'no ref' })

$x = $byLine[39]
Check 'CTOR-IDX ItemClasses[I].Create (array of TItemClass) binds to TItemA.Create' (($null -ne $x) -and ($x.q -eq 'CrBase.TItemA.Create') -and ([int]$x.ne -eq 1)) `
  $(if ($x) { "q=$($x.q) edges=$($x.ne)" } else { 'no ref' })

if ($script:fail) { Write-Host 'run_classref_type_use: FAIL'; exit 1 }
Write-Host 'run_classref_type_use: PASS'
exit 0
} catch {
  Write-Host "FATAL: $_"
  exit 2
}
} finally { Remove-WorkDir $scratch -Keep:($env:DL_KEEP_WORKDIR -eq '1') }