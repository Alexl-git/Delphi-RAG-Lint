<#
  run_v168_EXT_PROCVAR.ps1 -- the call ref of a call THROUGH a procedure-typed variable / field / parameter /
  global is bound (refs.symbol_id) to that slot symbol (1.68 extraction row EXT168-PROCVAR; PROBE4-EXT R12,
  EXT165-GAPS item 3). Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 1.
  The slot -> routine link is NOT part of this row: indirect_edges already carries it when the binding is visible
  (vF := Twice; vF(1) -> Twice, kind method-pointer), and call_edges stays routine-targeted (no edge to a variable).

  Fixture tests\fixtures\v168\procvar\PvUnit.pas:
    UseField  Result := pT[0].GetVal(1);   record field of type TGetVal (line 39)
    UseLocal  vF := Twice; Result := vF(1); local var (line 47)
    UseParam  Result := pF(2);              parameter (line 52)
    UseGlobal Result := GVal(3);            unit global (line 57)
    THolder.Fire  FOnPing(Self);            class field of a method-pointer type (line 68)
    UseDirect Result := Twice(4);           plain call (line 62) -- positive control
  Fixture PvMore.pas (EXT168-RES): Self.FOnPm(Self) (line 20); OnPm(Self) through a property (line 25).

  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-RES lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_procvar_$PID"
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
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\procvar\*') $Work
$Db = Join-Path $WorkDir 'fx.sqlite'
$ixLog = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
Check 'index built' (Test-Path $Db) $ixLog

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
function Sql([string]$Q) {
  $raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Q --db $Db --json --limit 0 2>$null }) -join "`n"
  $out = New-Object System.Collections.Generic.List[object]
  try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ } } catch { return ,@() }
  $cols = @($j.columns | ForEach-Object { $_.name })
  foreach ($r in $j.rows) { $h = @{}; for ($i = 0; $i -lt $cols.Count; $i++) { $h[$cols[$i]] = $r[$i] }; $out.Add($h) }
  return ,$out.ToArray()
}

$rows = Sql ("SELECT r.id AS id, r.kind AS kind, r.name_text AS name, r.start_line AS line, " +
             "COALESCE(s.qualified_name, '') AS sym, COALESCE(t.qualified_name, '') AS tgt, COALESCE(t.kind, '') AS tkind, " +
             "CASE WHEN ce.ref_id IS NULL THEN 0 ELSE 1 END AS has_edge " +
             "FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id " +
             "LEFT JOIN symbols t ON t.id = ce.target_symbol_id")
Check 'instrument: refs read back (>= 30 rows)' ($rows.Count -ge 30) "got $($rows.Count)"

function RefAt([string]$Kind, [string]$Name, [int]$Line) {
  $m = @($rows | Where-Object { $_.kind -eq $Kind -and $_.name -eq $Name -and [int]$_.line -eq $Line })
  if ($m.Count -eq 1) { return $m[0] } return $null
}
function Show($R) { if ($null -eq $R) { return '<no such ref>' } "sym='$($R.sym)' edge=$($R.has_edge) tgt='$($R.tgt)'" }

# ---- positive controls (green today and after) ----
$d = RefAt 'call' 'Twice' 62
Check 'P1 plain call Twice(4) bound + edge to PvUnit.Twice' (($null -ne $d) -and $d.sym -eq 'PvUnit.Twice' -and $d.has_edge -eq 1 -and $d.tgt -eq 'PvUnit.Twice') (Show $d)
$m = RefAt 'member-access' 'GetVal' 39
Check 'P2 member-access pT[0].GetVal bound to PvUnit.TRec.GetVal' (($null -ne $m) -and $m.sym -eq 'PvUnit.TRec.GetVal') (Show $m)
$rd = RefAt 'read' 'FOnPing' 67
Check 'P3 Assigned(FOnPing) read stays a read with no call edge' (($null -ne $rd) -and $rd.has_edge -eq 0) (Show $rd)
$bad = @($rows | Where-Object { $_.has_edge -eq 1 -and @('function', 'procedure', 'method', 'constructor', 'destructor') -notcontains $_.tkind })
Check 'P4 call_edges stay routine-targeted (no edge to a variable / field / param)' ($bad.Count -eq 0) (($bad | ForEach-Object { "$($_.name)@$($_.line)->$($_.tgt)[$($_.tkind)]" }) -join ', ')
$ie = Sql ("SELECT r.name_text AS via, r.start_line AS line, t.qualified_name AS tgt, ie.kind AS kind " +
           "FROM indirect_edges ie JOIN refs r ON r.id = ie.ref_id JOIN symbols t ON t.id = ie.target_symbol_id")
Check 'P5 indirect_edges already link vF(1) (line 47) -> PvUnit.Twice (method-pointer)' (@($ie | Where-Object { $_.via -eq 'vF' -and [int]$_.line -eq 47 -and $_.tgt -eq 'PvUnit.Twice' -and $_.kind -eq 'method-pointer' }).Count -eq 1) (($ie | ForEach-Object { "$($_.via)@$($_.line)->$($_.tgt)[$($_.kind)]" }) -join ', ')

# ---- contract (RED until 1.68 extraction) ----
$sites = @(
  @{ n = 'X1 record field pT[0].GetVal(1)'; name = 'GetVal';  line = 39; want = 'PvUnit.TRec.GetVal' },
  @{ n = 'X2 local vF(1)';                  name = 'vF';      line = 47; want = 'PvUnit.UseLocal.vF' },
  @{ n = 'X3 parameter pF(2)';              name = 'pF';      line = 52; want = 'PvUnit.UseParam.pF' },
  @{ n = 'X4 global GVal(3)';               name = 'GVal';    line = 57; want = 'PvUnit.GVal' },
  @{ n = 'X5 method-pointer field FOnPing(Self)'; name = 'FOnPing'; line = 68; want = 'PvUnit.THolder.FOnPing' },
  # EXT168-RES (lane additions, fixture PvMore.pas): the Self-qualified field and a bare PROPERTY of a procedural type.
  @{ n = 'X6 Self.FOnPm(Self)';             name = 'FOnPm';   line = 20; want = 'PvMore.TPmHolder.FOnPm' },
  @{ n = 'X7 property OnPm(Self)';          name = 'OnPm';    line = 25; want = 'PvMore.TPmHolder.OnPm' }
)
foreach ($s in $sites) {
  $r = RefAt 'call' $s.name $s.line
  Check ("$($s.n): call ref bound to $($s.want)") (($null -ne $r) -and $r.sym -eq $s.want) (Show $r)
}

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT PROCVAR: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
