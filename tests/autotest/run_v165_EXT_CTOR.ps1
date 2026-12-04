<#
  run_v165_EXT_CTOR.ps1 -- an attributed routine keeps its kind and class-ness, and an overloaded
  routine's implementation binds by parameter list (docs\INBOX-2026-12-02-attributed-ctor-kind-overload-impl.md,
  lane EXT-CTOR, 1.65).

  Fixture tests\fixtures\v165\extctor\CtorUnit.pas:
    TPick    [Inject] constructor Create(A) overload + Create(A, B) overload; implementations in REVERSE order.
    TGreedy  constructor Create; overload + Create(B); overload; implementations in DECLARED order.
    TPlain   plain constructor, [Inject] procedure Setup, Run(A)/Run(B) (reverse impl order),
             Go/Go(A) (declared impl order).
    TSolo    [Inject] constructor Make, [Inject] class function Build, [Inject] class constructor Boot.

  N* (negative, RED on the lane/v165-ext-dfmev build): attributed constructors stored as 'method', attributed
     class routines lost is_class_method, a parameterless overload's body went to the LAST same-name overload.
  P* (positive controls, green before and after).
  S1 pins the declaration span: start_line of an attributed routine is its first attribute line (the
     declProc node, which is what doc-comment attribution reads) -- deliberately unchanged by this lane.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "C:\TEMP\draglint_v165_extctor_$PID"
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
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\v165\extctor\*') $Work
$Db = Join-Path $WorkDir 'fx.sqlite'
& { $ErrorActionPreference = 'Continue'; & $Exe index $Work --db $Db 2>&1 | ForEach-Object { "$_" } } | Out-Null
Check 'index built' (Test-Path $Db)

# sql --json rows are POSITIONAL arrays: map them onto columns[].name.
$q = 'SELECT s.qualified_name || ''|'' || COALESCE(s.signature, ''''), s.kind, s.start_line, s.impl_start_line, s.is_class_method, ' +
     '(SELECT COUNT(*) FROM symbol_docs d WHERE d.symbol_id = s.id), (SELECT COUNT(*) FROM attributes a WHERE a.symbol_id = s.id) ' +
     'FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE p.name IN (''TPick'', ''TGreedy'', ''TPlain'', ''TSolo'', ''TParen'')'
$raw = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query $q --db $Db --json --limit 0 2>$null }) -join "`n"
$rows = @{}
try {
  $j = $raw | ConvertFrom-Json | ForEach-Object { $_ }
  foreach ($r in $j.rows) {
    $rows[[string]$r[0]] = [pscustomobject]@{ Kind = [string]$r[1]; Start = [int]$r[2]; Impl = [int]$r[3]; Cls = [int]$r[4]; Docs = [int]$r[5]; Attrs = [int]$r[6] }
  }
} catch { }
Check 'rows read back (instrument: 15 member routines)' ($rows.Count -eq 15) ("got " + $rows.Count + " rows; raw: " + $raw.Substring(0, [Math]::Min(300, $raw.Length)))

function Want([string]$Name, [string]$Key, [string]$Field, $Expected) {
  $got = if ($rows.ContainsKey($Key)) { $rows[$Key].$Field } else { '<no row>' }
  Check $Name ("$got" -eq "$Expected") ("$Key $Field='$got', expected '$Expected'")
}

$PickA  = 'CtorUnit.TPick.Create|(const pA: Integer)'
$PickAB = 'CtorUnit.TPick.Create|(const pA: Integer; const pB: string)'
$GrNone = 'CtorUnit.TGreedy.Create|'
$GrB    = 'CtorUnit.TGreedy.Create|(const pB: string)'
$GoNone = 'CtorUnit.TPlain.Go|'
$GoA    = 'CtorUnit.TPlain.Go|(const pA: Integer)'
$PrNone = 'ParenUnit.TParen.Create|()'
$PrB    = 'ParenUnit.TParen.Create|(const pB: string)'

Want 'N1 [Inject] overloaded constructor is a constructor'      $PickA  'Kind' 'constructor'
Want 'N2 [Inject] single constructor is a constructor'          'CtorUnit.TSolo.Make|(const pA: Integer)' 'Kind' 'constructor'
Want 'N3 [Inject] class constructor is a constructor'           'CtorUnit.TSolo.Boot|' 'Kind' 'constructor'
Want 'N4 [Inject] class constructor keeps is_class_method'      'CtorUnit.TSolo.Boot|' 'Cls' 1
Want 'N5 [Inject] class function keeps is_class_method'         'CtorUnit.TSolo.Build|: TSolo' 'Cls' 1
Want 'N6 parameterless overload ctor binds its own body'        $GrNone 'Impl' 55
Want 'N7 parameter overload ctor binds its own body'            $GrB    'Impl' 60
Want 'N8 parameterless overload method binds its own body'      $GoNone 'Impl' 96
Want 'N9 parameter overload method binds its own body'          $GoA    'Impl' 100

Want 'N10 empty-parens overload ctor Create() binds its own body'  $PrNone 'Impl' 16
Want 'N11 string overload next to Create() binds its own body'    $PrB    'Impl' 21

Want 'P1 plain constructor stays a constructor'                 'CtorUnit.TPlain.Create|(const pA: Integer)' 'Kind' 'constructor'
Want 'P2 plain constructor impl line'                           'CtorUnit.TPlain.Create|(const pA: Integer)' 'Impl' 65
Want 'P3 non-attributed overload ctor stays a constructor'      $GrNone 'Kind' 'constructor'
Want 'P4 [Inject] procedure stays a method'                     'CtorUnit.TPlain.Setup|(const pA: Integer)' 'Kind' 'method'
Want 'P5 [Inject] procedure is not a class method'              'CtorUnit.TPlain.Setup|(const pA: Integer)' 'Cls' 0
Want 'P6 [Inject] class function stays a method'                'CtorUnit.TSolo.Build|: TSolo' 'Kind' 'method'
Want 'P7 reverse-order overloads: Run(A) body'                  'CtorUnit.TPlain.Run|(const pA: Integer)' 'Impl' 78
Want 'P8 reverse-order overloads: Run(B) body'                  'CtorUnit.TPlain.Run|(const pB: string)' 'Impl' 74
Want 'P9 reverse-order attributed overloads: Create(A) body'    $PickA  'Impl' 50
Want 'P10 reverse-order attributed overloads: Create(A,B) body' $PickAB 'Impl' 45
Want 'P11 doc above the attribute still documents the ctor'     $PickA  'Docs' 1
Want 'P12 attribute row still targets the ctor'                 $PickA  'Attrs' 1
Want 'S1 declaration span: start_line = attribute line'         $PickA  'Start' 14

if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
if ($script:fail) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'PASS' -ForegroundColor Green; exit 0
} catch { Write-Host "FATAL: $_" -ForegroundColor Red; exit 2 }
