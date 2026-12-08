<#
  run_v168_EXT_GH22DFMEV.ps1 -- DFM event bindings whose property name does not start with 'On' (BeforeOpen,
  AfterScroll, AfterLoaded), a dotted name (Properties.OnChange) and a custom name whose value is a method of the DFM
  root class (Tick = tmrTick) are stored as dfm_event + event-binding refs (GitHub #22; 1.68 extraction row
  EXT168-GH22DFMEV; spec C:\TEMP\claude\lanes\v166\GH166-B\SPEC-1.68-GH22.md).
  Contract: C:\TEMP\claude\lanes\v168\EXT168-PREP\CONTRACT.txt row 3.

  Fixture tests\fixtures\v168\gh22dfmev\Unit1.pas + Unit1.dfm.
  P* = positive controls, green on 1.65 and after.  X* = the extraction contract, RED until EXT168-PARSE lands.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_v168_ext_gh22dfmev_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v168\gh22dfmev\*') $Work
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

$props = Sql 'SELECT COUNT(*) AS n FROM dfm_properties'
Check 'instrument: dfm_properties parsed (>= 9 rows)' (($props.Count -eq 1) -and [int]$props[0].n -ge 9) "got $(if ($props.Count) { $props[0].n } else { '<none>' })"
$facts = @{}
foreach ($r in (Sql "SELECT s.qualified_name AS q, COALESCE(f.dfm_event, '') AS ev FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id")) { $facts[[string]$r.q] = [string]$r.ev }
Check 'instrument: routine facts read back (>= 6)' ($facts.Count -ge 6) "got $($facts.Count)"
# Sql returns ONE array object (return ,$arr): unroll it with ( ) before the pipeline, or ForEach-Object sees the
# whole array once and [string]$_.name joins every name into one string (passed by luck with 1 row on 1.65).
$bind = @((Sql "SELECT name_text AS name FROM refs WHERE kind = 'event-binding'") | ForEach-Object { [string]$_.name })

function Ev([string]$Q) { if ($facts.ContainsKey($Q)) { return $facts[$Q] } return '<no row>' }
function WantEv([string]$N, [string]$Q, [string]$Exp) { $g = Ev $Q; Check $N ($g -eq $Exp) "$Q dfm_event='$g', expected '$Exp'" }
function WantBind([string]$N, [string]$Name) { Check $N ($bind -contains $Name) ("event-binding refs: " + ($bind -join ',')) }

# ---- positive controls (green today) ----
WantEv   'P1 Form1.OnCreate keeps its dfm_event'           'Unit1.TForm1.FormCreate' 'Form1.OnCreate'
WantBind 'P2 event-binding ref for FormCreate'             'FormCreate'
Check    'P3 DataSource = ds1 / DataSet = cds / Color = clBtnFace are NOT bindings' (-not ($bind -contains 'ds1' -or $bind -contains 'cds' -or $bind -contains 'clBtnFace')) ("event-binding refs: " + ($bind -join ','))

# ---- contract (RED until 1.68 extraction) ----
WantEv   'X1 BeforeOpen (no On prefix)'                    'Unit1.TForm1.cdsBeforeOpen'   'cds.BeforeOpen'
WantEv   'X2 AfterScroll (no On prefix)'                   'Unit1.TForm1.cdsAfterScroll'  'cds.AfterScroll'
WantEv   'X3 dotted Properties.OnChange'                   'Unit1.TForm1.ed1Change'       'ed1.Properties.OnChange'
WantEv   'X4 After* on a class outside the index'          'Unit1.TForm1.compAfterLoaded' 'comp.AfterLoaded'
WantEv   'X5 custom name whose value is a root-class method' 'Unit1.TForm1.tmrTick'       'tmr.Tick'
WantBind 'X6 event-binding ref cdsBeforeOpen'              'cdsBeforeOpen'
WantBind 'X7 event-binding ref cdsAfterScroll'             'cdsAfterScroll'
WantBind 'X8 event-binding ref ed1Change'                  'ed1Change'
WantBind 'X9 event-binding ref compAfterLoaded'            'compAfterLoaded'
WantBind 'X10 event-binding ref tmrTick'                   'tmrTick'

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
Write-Host ("v168 EXT GH22DFMEV: {0} passed, {1} failed" -f $script:nPass, $script:nFail)
if ($script:nFail) { exit 1 }
exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
