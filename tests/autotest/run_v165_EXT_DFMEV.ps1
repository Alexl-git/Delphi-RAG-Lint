<#
  run_v165_EXT_DFMEV.ps1 -- symbol_facts.dfm_event binds to the DFM ROOT class (and its ancestors), never by bare
  method name across classes (docs\INBOX-dfm-event-by-method-name.md, lane EXT-DFMEV, 1.65).

  Fixture tests\fixtures\v165\extdfmev (four form units, each with its sibling .dfm):
    FocusForm  object frmFocus: TfrmFocus, OnCreate = FormCreate; TOther.FormCreate is unrelated.
    InhForm    inherited frmInh: TfrmInh; OnCreate = FormCreate lives on the same-unit ancestor TBaseLocal;
               OnShow = FormShow is redeclared on TfrmInh (most-derived wins, so TBaseLocal.FormShow is NOT bound).
    DataMod    object DM: TDM (data module) with a child TTimer; THelper repeats both handler names.
    FrameU     object Frame1: TFrame1 (frame) with a child button; TOtherFrame repeats the handler name.
    NoHerForm  object frmNoHer: TfrmNoHer whose class has NO heritage list (EXTFIX-165: ERangeError dropped the unit).

  N* (negative, RED on the lane/v164-int build): the unrelated same-named methods carry NO dfm_event.
  P* (positive controls, green before and after): the root-class / ancestor handlers keep their wiring.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "C:\TEMP\draglint_v165_extdfmev_$PID"
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Continue'
$script:fail = $false
function Check($n,$ok,$d=''){
  Write-Host ("[{0}] {1}" -f (@('FAIL','PASS')[[int][bool]$ok]),$n) -ForegroundColor (@('Red','Green')[[int][bool]$ok])
  if(-not $ok){ if($d){ Write-Host "      $d" -ForegroundColor DarkGray }; $script:fail=$true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v165\extdfmev\*') $Work
$Db = Join-Path $WorkDir 'fx.sqlite'
$ixLog = (& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
Check 'index built' (Test-Path $Db)
Check 'I1 no file FAILED to index (EXTFIX-165)' ($ixLog -notmatch 'FAILED to index|ERROR indexing') (($ixLog -split "`n" | Where-Object { $_ -match 'ERROR indexing|FAILED to index' }) -join ' | ')

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
$q = 'SELECT s.qualified_name, COALESCE(f.dfm_event, '''') FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id'
$raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $q --db $Db --json --limit 0 2>$null }) -join "`n"
$facts = @{}
try { $j = $raw | ConvertFrom-Json | ForEach-Object { $_ }; foreach ($r in $j.rows) { $facts[[string]$r[0]] = [string]$r[1] } } catch { }
Check 'facts read back (instrument: >= 10 routine rows)' ($facts.Count -ge 10) ("got " + $facts.Count + " rows; raw: " + $raw.Substring(0, [Math]::Min(300, $raw.Length)))

function Ev([string]$QName) { if ($facts.ContainsKey($QName)) { return $facts[$QName] } return '<no row>' }
function Want([string]$Name, [string]$QName, [string]$Expected) {
  $got = Ev $QName
  Check $Name ($got -eq $Expected) ("$QName dfm_event='$got', expected '$Expected'")
}

Want 'P1 root-class handler keeps its wiring'               'FocusForm.TfrmFocus.FormCreate'  'frmFocus.OnCreate'
Want 'N1 unrelated class, same method name: no wiring'      'FocusForm.TOther.FormCreate'     ''
Want 'P2 inherited DFM: same-unit ancestor handler bound'   'InhForm.TBaseLocal.FormCreate'   'frmInh.OnCreate'
Want 'P3 inherited DFM: root redeclaration bound'           'InhForm.TfrmInh.FormShow'        'frmInh.OnShow'
Want 'N2 inherited DFM: hidden ancestor method not bound'   'InhForm.TBaseLocal.FormShow'     ''
Want 'N3 inherited DFM: unrelated class not bound'          'InhForm.TUnrelated.FormCreate'   ''
Want 'P4 data module root handler'                          'DataMod.TDM.DataModuleCreate'    'DM.OnCreate'
Want 'P5 data module child-component handler'               'DataMod.TDM.Timer1Timer'         'Timer1.OnTimer'
Want 'N4 data module: unrelated class (root event)'         'DataMod.THelper.DataModuleCreate' ''
Want 'N5 data module: unrelated class (child event)'        'DataMod.THelper.Timer1Timer'     ''
Want 'P6 frame root: child-component handler'               'FrameU.TFrame1.Button1Click'     'Button1.OnClick'
Want 'N6 frame: second frame class not bound'               'FrameU.TOtherFrame.Button1Click' ''
Want 'P7 root class without heritage list: handler bound'   'NoHerForm.TfrmNoHer.FormCreate'  'frmNoHer.OnCreate'
Want 'N7 heritage-less unrelated class not bound'           'NoHerForm.TPlainNoHer.FormCreate' ''

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:fail) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
