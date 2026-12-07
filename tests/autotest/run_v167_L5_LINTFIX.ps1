<#
  run_v167_L5_LINTFIX.ps1 -- lane L5-LINTFIX (1.67): three lint-rule INBOX items.

  A  property-accessor-name (INBOX orm3-server-153): a property whose Get<Prop>/Set<Prop> is a virtual of a
     LIBRARY ancestor (TComponent.SetName) was reported -- the project store stops at the first library class.
     Fixture: lib\LibComp.pas (TLibComp, virtual SetName) indexed as the --library-db; prj\UAcc.pas has TDirect
     (direct library parent) and TViaMid (project parent TMid -> TLibComp), both `property Name read GetZName
     write SetZName`. RED before the fix: A1, A2, A5. Positive control A3 (GetCapX of Caption still fires);
     A4 pins that the exemption needs the library (no --library-db: the finding stays).
  B  discarded-effect-free-result (INBOX lint-ifexpr-else-eol-discarded-result): the else-value of a Delphi 13
     if-EXPRESSION whose `else` ends the line was read as a fresh statement and its used result reported.
     RED before the fix: B1. Positive controls B3/B4 (a real discarded call after an if-STATEMENT `then`, and a
     plain one); B2 (else at line start) stayed silent before and after.
  C  review-marker-unused under a narrowed --rule list (INBOX review-marker-unused-shared-db-and-rule-filter G2):
     a list that names a review-marker rule runs every checker (LintNarrowRule), so a live marker of a rule
     outside the list is accounted, not called unused. NOT reproduced on 1.66 / 1.67 (the ORM3 markers are
     unused in a full run too); this section pins the behaviour. Positive control C4: a stale marker of a rule
     outside the list IS reported by the narrowed run.
  Run from a neutral cwd, pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Scratch = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
try {
$ErrorActionPreference = 'Stop'; $fail = $false
function Check($n,$ok,$detail=''){ Write-Host ("[{0}] {1}{2}" -f (@('FAIL','PASS')[[int][bool]$ok]),$n,$(if($detail){" -- $detail"}else{''})) -ForegroundColor (@('Red','Green')[[int][bool]$ok]); if(-not $ok){$script:fail=$true} }
$exePath = (Resolve-Path $Exe).Path
if (-not $Scratch) { $Scratch = "C:\TEMP\draglint_v167_l5lintfix_$PID" }
$scratch = $Scratch
if (Test-Path $scratch) { [IO.Directory]::Delete($scratch, $true) }
foreach ($d in 'lib','prj','ife','mk','out') { New-Item -ItemType Directory -Path (Join-Path $scratch $d) | Out-Null }
function WriteAscii([string]$Path, [string]$Text) {
  $t = $Text -replace "`r`n","`n" -replace "`n","`r`n"
  [System.IO.File]::WriteAllText($Path, $t, (New-Object System.Text.ASCIIEncoding))
}
function Run([string[]]$ArgList) { & { $ErrorActionPreference = 'Continue'; & $exePath @ArgList 2>&1 | ForEach-Object { "$_" } } | Out-String }
function Has([string]$Out, [string]$Re) { $Out -match $Re }

Push-Location C:\TEMP
try {
  # ---------------------------------------------------------------- A property-accessor-name
  WriteAscii (Join-Path $scratch 'lib\LibComp.pas') "unit LibComp;`n`ninterface`n`ntype`n  TLibComp = class`n  private`n    FName: string;`n  protected`n    procedure SetName(const pValue: string); virtual;`n  public`n    property Name: string read FName write SetName;`n  end;`n`nimplementation`n`nprocedure TLibComp.SetName(const pValue: string);`nbegin`n  FName:= pValue;`nend;`n`nend.`n"
  WriteAscii (Join-Path $scratch 'lib\LibPkg.dpr') "program LibPkg;`n`nuses`n  LibComp in 'LibComp.pas';`n`nbegin`nend.`n"
  WriteAscii (Join-Path $scratch 'prj\UMid.pas') "unit UMid;`n`ninterface`n`nuses LibComp;`n`ntype`n  TMid = class(TLibComp)`n  end;`n`nimplementation`n`nend.`n"
  WriteAscii (Join-Path $scratch 'prj\UAcc.pas') "unit UAcc;`n`ninterface`n`nuses LibComp, UMid;`n`ntype`n  TDirect = class(TLibComp)`n  private`n    function GetZName: string;`n    procedure SetZName(const pValue: string);`n    function GetCapX: string;`n  public`n    property Name: string read GetZName write SetZName;`n    property Caption: string read GetCapX;`n  end;`n`n  TViaMid = class(TMid)`n  private`n    function GetZName: string;`n    procedure SetZName(const pValue: string);`n  public`n    property Name: string read GetZName write SetZName;`n  end;`n`nimplementation`n`nfunction TDirect.GetZName: string;`nbegin`n  Result:= '';`nend;`n`nprocedure TDirect.SetZName(const pValue: string);`nbegin`n  inherited SetName(pValue);`nend;`n`nfunction TDirect.GetCapX: string;`nbegin`n  Result:= '';`nend;`n`nfunction TViaMid.GetZName: string;`nbegin`n  Result:= '';`nend;`n`nprocedure TViaMid.SetZName(const pValue: string);`nbegin`n  inherited SetName(pValue);`nend;`n`nend.`n"
  WriteAscii (Join-Path $scratch 'prj\Prj.dpr') "program Prj;`n`nuses`n  UMid in 'UMid.pas',`n  UAcc in 'UAcc.pas';`n`nbegin`nend.`n"
  $libDb = Join-Path $scratch 'out\lib.sqlite'; $prjDb = Join-Path $scratch 'out\prj.sqlite'
  Run @('index','--project',(Join-Path $scratch 'lib\LibPkg.dpr'),'--db',$libDb) | Out-Null
  Run @('index','--project',(Join-Path $scratch 'prj\Prj.dpr'),'--db',$prjDb) | Out-Null
  $uacc = Join-Path $scratch 'prj\UAcc.pas'
  $a = Run @('lint',$uacc,'--db',$prjDb,'--library-db',$libDb,'--rule','property-accessor-name')
  Check 'A1. TDirect(TLibComp): Name read GetZName / write SetZName silent (SetName is a library virtual)' (-not (Has $a 'UAcc\.pas:14:')) ($a -split "`n" | Select-String 'UAcc' | Select-Object -First 3)
  Check 'A2. TViaMid(TMid(TLibComp)): same property silent through the project parent' (-not (Has $a 'UAcc\.pas:23:'))
  Check 'A3. positive control: GetCapX of Caption still fires' (Has $a 'UAcc\.pas:15:\d+\s+\[info\] property-accessor-name')
  $a4 = Run @('lint',$uacc,'--db',$prjDb,'--library-db','none','--rule','property-accessor-name')
  Check 'A4. no library: the exemption cannot be proven, the finding stays (refusal pinned)' (Has $a4 'UAcc\.pas:14:\d+\s+\[info\] property-accessor-name')
  $a5 = Run @('lint-all','--db',$prjDb,'--library-db',$libDb,'--rule','property-accessor-name','--output',(Join-Path $scratch 'out\a5.txt'))
  Check 'A5. lint-all agrees: only GetCapX' ((-not (Has $a5 'UAcc\.pas:(14|23):')) -and (Has $a5 'UAcc\.pas:15:'))

  # ---------------------------------------------------------------- B discarded-effect-free-result
  WriteAscii (Join-Path $scratch 'ife\UIfe.pas') "unit UIfe;`n`ninterface`n`nfunction Twice(pA: Integer): Integer;`nfunction PickEol(pB: Boolean): Integer;`nfunction PickBol(pB: Boolean): Integer;`nfunction PickArg(pB: Boolean): Integer;`nprocedure Discard;`n`nimplementation`n`nfunction Twice(pA: Integer): Integer;`nbegin`n  Result:= pA * 2;`nend;`n`nfunction PickEol(pB: Boolean): Integer;`nbegin`n  Result:= if pB then 1 else`n    Twice(3);`nend;`n`nfunction PickBol(pB: Boolean): Integer;`nbegin`n  Result:= if pB then 1`n    else Twice(4);`nend;`n`nfunction PickArg(pB: Boolean): Integer;`nbegin`n  Result:= Twice(`n    if pB then 1 else`n    Twice(5));`nend;`n`nprocedure Discard;`nbegin`n  if PickEol(True) > 0 then`n    Twice(6);`n  Twice(7);`nend;`n`nend.`n"
  WriteAscii (Join-Path $scratch 'ife\Ife.dpr') "program Ife;`n`nuses`n  UIfe in 'UIfe.pas';`n`nbegin`n  Discard;`nend.`n"
  $ifeDb = Join-Path $scratch 'out\ife.sqlite'
  Run @('index','--project',(Join-Path $scratch 'ife\Ife.dpr'),'--db',$ifeDb) | Out-Null
  $b = Run @('lint',(Join-Path $scratch 'ife\UIfe.pas'),'--db',$ifeDb,'--library-db','none','--rule','discarded-effect-free-result')
  Check 'B1. else at end of line: the else-value of `Result:= if .. else` is not "discarded"' (-not (Has $b 'UIfe\.pas:21:')) ($b -split "`n" | Select-String 'UIfe' | Select-Object -First 4)
  Check 'B2. else at line start: silent' (-not (Has $b 'UIfe\.pas:2[67]:'))
  Check 'B3. positive control: Twice(6) after an if-STATEMENT `then` fires' (Has $b 'UIfe\.pas:40:\d+\s+\[info\] discarded-effect-free-result')
  Check 'B4. positive control: plain Twice(7); fires' (Has $b 'UIfe\.pas:41:\d+\s+\[info\] discarded-effect-free-result')

  # ---------------------------------------------------------------- C narrowed --rule list and marker judgement
  $mk = Join-Path $scratch 'mk'
  WriteAscii (Join-Path $mk 'U1.pas') "unit U1;`n`ninterface`n`nprocedure P1(pA: Integer);`n`nimplementation`n`nuses U2;`n`nprocedure P1(pA: Integer);`nvar`n  LUnused: Integer;`nbegin`n  try`n    P1(1);`n  except`n  end;`nend;`n`nend.`n"
  WriteAscii (Join-Path $mk 'U2.pas') "unit U2;`n`ninterface`n`nprocedure P2;`n`nimplementation`n`nprocedure P2;`nbegin`nend;`n`nend.`n"
  WriteAscii (Join-Path $mk 'Fx.dpr') "program Fx;`n`nuses`n  U1 in 'U1.pas',`n  U2 in 'U2.pas';`n`nbegin`n  P1(0);`nend.`n"
  $mkDb = Join-Path $scratch 'out\mk.sqlite'; $u1 = Join-Path $mk 'U1.pas'
  Run @('index','--project',(Join-Path $mk 'Fx.dpr'),'--db',$mkDb) | Out-Null
  foreach ($p in @(@(9,'unused-unit-in-uses'),@(11,'unused-parameter'),@(13,'unused-local'))) {
    Run @('allow',$u1,'--fix-line',"$($p[0])",'--fix-rule',$p[1],'--apply','--reason','REVIEWED 2026-12-07 fixture','--db',$mkDb,'--library-db','none') | Out-Null
  }
  # a STALE marker of a rule outside the list: P2 has no unused parameter
  $u2 = (Get-Content (Join-Path $mk 'U2.pas') -Raw) -replace 'procedure P2;\r?\nbegin', "procedure P2;  // dl:ok unused-parameter@0001 -- REVIEWED 2026-12-07 stale on purpose`nbegin"
  WriteAscii (Join-Path $mk 'U2.pas') $u2
  Run @('index','--project',(Join-Path $mk 'Fx.dpr'),'--db',$mkDb) | Out-Null
  Check 'C0. sanity: three markers written' (((Get-Content $u1 -Raw) -split 'dl:ok').Count -eq 4)
  $c1 = Run @('lint-all','--db',$mkDb,'--library-db','none','--rule','review-marker-unused,unit-used-by-no-unit','--output',(Join-Path $scratch 'out\c1.txt'))
  Check 'C1. lint-all --rule list: live markers of unlisted rules are not called unused' (-not (Has $c1 'U1\.pas:\d+:\d+\s+\[hint\] review-marker-unused')) ($c1 -split "`n" | Select-String 'review-marker' | Select-Object -First 3)
  $c2 = Run @('lint-all','--db',$mkDb,'--library-db','none','--rule','review-marker-unused','--output',(Join-Path $scratch 'out\c2.txt'))
  Check 'C2. lint-all --rule review-marker-unused alone: same' (-not (Has $c2 'U1\.pas:\d+:\d+\s+\[hint\] review-marker-unused'))
  $c3 = Run @('lint',$u1,'--db',$mkDb,'--library-db','none','--rule','review-marker-unused,unit-used-by-no-unit')
  Check 'C3. lint <file> --rule list: same' (-not (Has $c3 'U1\.pas:\d+:\d+\s+\[hint\] review-marker-unused'))
  Check 'C4. positive control: the stale unused-parameter marker in U2 IS reported by the narrowed run' (Has $c1 'U2\.pas:\d+:\d+\s+\[hint\] review-marker-(unused|placeholder-hash)')
} finally { Pop-Location; if (-not $PSBoundParameters.ContainsKey('Scratch')) { [IO.Directory]::Delete($scratch, $true) } }
if($fail){ Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} catch { Write-Host "ERROR: $_" -ForegroundColor Red; exit 2 }
