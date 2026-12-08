<#
  run_v167_EXTCATCH_TYU1.ps1 -- a type_use ref the project does not declare gets its LIBRARY target (1.67 EXT-CATCH row
  TYU-1, docs\INBOX-type-use-no-library-target.md): refs.external_target = the qualified name of the ONE library class /
  interface / record of that name the unit can see, refs.external_kind = 'type'.

  Before the fix every type_use ref kept external_target NULL even with --library-db (member-access refs had one), so a
  rule asking "what class is this field" had no answer when VCL and FMX both declare the name (RC-G4 added a uses-clause
  walker on the rule side).

  Fixtures tests\fixtures\v167\extcatch\tyu: lib\ = LibVcl (TControl, TMemo, TLabel, generic TList<T>), LibFmx (TMemo),
  LibRtti (record TValue, plain TList), indexed as the library; proj\ indexed with --library-db:
    TyuVcl  (uses LibVcl, LibRtti): Memo1 TMemo l12, Label1 TLabel l13, Own1 TOwn l14 (project type), Val1 TValue l15,
            Gen1 TList<Integer> l16, Plain1 TList l17, Lost1 TNotDeclared l18; TBox<TValue>.FItem: TValue l21 (generic param)
    TyuFmx  (uses LibFmx): Memo2 TMemo l10      TyuBoth (uses LibFmx, LibVcl): Memo3 TMemo l10      TyuNone (no uses): Memo4 TMemo l7
  X* = the contract (RED before EXT-CATCH TYU-1).  P* / C* = controls (green before and after).
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v167_extcatch_tyu1_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
foreach ($s in 'lib', 'proj') {
  New-Item -ItemType Directory (Join-Path $WorkDir $s) -Force | Out-Null
  Copy-Item (Join-Path $PSScriptRoot "..\fixtures\v167\extcatch\tyu\$s\*") (Join-Path $WorkDir $s)
}
$LibDb = Join-Path $WorkDir 'lib.sqlite'
$Db    = Join-Path $WorkDir 'proj.sqlite'
function Run([string[]]$CliArgs) { return (& { $ErrorActionPreference = 'Continue'; & $Exe @CliArgs 2>&1 | ForEach-Object { "$_" } }) -join "`n" }
$o = Run @('index', (Join-Path $WorkDir 'lib'), '--db', $LibDb)
Check 'library index built' (Test-Path $LibDb) $o
$o = Run @('index', (Join-Path $WorkDir 'proj'), '--db', $Db, '--library-db', $LibDb)
Check 'project index built with --library-db' (Test-Path $Db) $o

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Q) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  return ,$out.ToArray()
}
$uses = Sql ("SELECT f.path AS path, r.name_text AS name, r.start_line AS line, COALESCE(r.external_target, '') AS xt, " +
             "COALESCE(r.external_kind, '') AS xk, COALESCE(s.qualified_name, '') AS sym " +
             "FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = 'type_use'")
Check 'instrument: type_use refs read back (>= 11)' ($uses.Count -ge 11) "got $($uses.Count)"
function UseAt([string]$Unit, [string]$Name, [int]$Line) {
  $m = @($uses | Where-Object { ([IO.Path]::GetFileNameWithoutExtension([string]$_.path)) -eq $Unit -and $_.name -eq $Name -and [int]$_.line -eq $Line })
  if ($m.Count -eq 1) { return $m[0] } return $null
}
function Show($R) { if ($null -eq $R) { return '<no such ref>' } "external_target='$($R.xt)' external_kind='$($R.xk)' symbol='$($R.sym)'" }
function Want([string]$N, [string]$Unit, [string]$Name, [int]$Line, [string]$Target) {
  $r = UseAt $Unit $Name $Line
  $ok = ($null -ne $r) -and $r.xt -eq $Target -and $r.sym -eq '' -and $(if ($Target) { $r.xk -eq 'type' } else { $r.xk -eq '' })
  Check $N $ok ((Show $r) + " expected external_target '$Target'")
}

# ---- controls (green before and after) ----
$own = UseAt 'TyuVcl' 'TOwn' 14
Check 'P1 a project type binds by symbol_id, no library target (TOwn l14)' (($null -ne $own) -and $own.sym -eq 'TyuVcl.TOwn' -and $own.xt -eq '') (Show $own)
Want 'C1 an undeclared name stays without a target (TNotDeclared l18)' 'TyuVcl' 'TNotDeclared' 18 ''
Want 'C2 a generic parameter is not the library type of its name (TBox<TValue>.FItem l21)' 'TyuVcl' 'TValue' 21 ''
Want 'C3 a unit that uses neither library unit gets no target (TyuNone TMemo l7)' 'TyuNone' 'TMemo' 7 ''

# ---- contract (RED before TYU-1) ----
Want 'X1 TMemo in a unit that uses LibVcl only -> LibVcl.TMemo' 'TyuVcl' 'TMemo' 12 'LibVcl.TMemo'
Want 'X2 TLabel (one library declaration) -> LibVcl.TLabel' 'TyuVcl' 'TLabel' 13 'LibVcl.TLabel'
Want 'X3 a library record -> LibRtti.TValue' 'TyuVcl' 'TValue' 15 'LibRtti.TValue'
Want 'X4 TList<Integer> names the GENERIC declaration -> LibVcl.TList' 'TyuVcl' 'TList' 16 'LibVcl.TList'
Want 'X5 a bare TList names the non-generic declaration -> LibRtti.TList' 'TyuVcl' 'TList' 17 'LibRtti.TList'
Want 'X6 TMemo in a unit that uses LibFmx only -> LibFmx.TMemo' 'TyuFmx' 'TMemo' 10 'LibFmx.TMemo'
Want 'X7 both units used: the one used LAST wins -> LibVcl.TMemo' 'TyuBoth' 'TMemo' 10 'LibVcl.TMemo'

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v167 EXT-CATCH TYU-1: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }