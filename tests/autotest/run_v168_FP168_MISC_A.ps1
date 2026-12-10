<#
  run_v168_FP168_MISC_A.ps1 -- lane FP168-MISC-A (1.68): the AstChecks / flow / decl-parity / shared-scope half of
  plan row FP168-MISC. Each section has a RED case (fails on the 1.68 int base 8e6d5b835) and a positive control.

  A  used-before-assignment, ORM3S-12 (owner ruling OQ10: hint). A `case` with no else whose every arm assigns the
     local or leaves (raise / Exit) precedes the read: the only unassigned path is an unmatched selector -> hint.
     The enum lives in ANOTHER unit (UUbaTypes), the ORM3 shape: an enum this unit declares is FP168-FLOW's to judge
     (full coverage silent, a missing member a warning -- tests\dltester\areas\fp168).
     RED: A1 (was warning), A7 (the arm writes the local through an out argument of its if-condition). Controls: A2 (an arm that does not assign -> warning), A3 (the case sits inside an if,
     so it does not lie on every path -> warning), A4 (case with an else -> silent), A5 (integer labels, not an
     enum: ItemIndex = -1 is a real value -> warning), A6 (an enum this unit declares with a member missing ->
     FP168-FLOW's warning stays).
  B  mutable-global-variable, FP151-3 (ruling: exempt the form var, the lazy singleton stays as a hint). RED: B1
     (interface var written only by its accessor -> hint naming the accessor). Controls: B2 (two writers -> info),
     B3 (IDE form variable with its .dfm -> silent, the 1.51.1 exemption pinned).
  C  redundant-cast, W2-6: `T(AParam)` on a var parameter of exactly that type fires (verify-and-close pin; the
     ORM3 OperatorList.pas:380 site fires on the 1.68 base too). C1-C3 are the shapes of that site.
  D  try-except-swallowed, ORM3S-16. RED: D1 (the captured local is read in an anonymous method after the try --
     uJobList2.pas:322 -> silent), D3 / D4 (empty handler around best-effort teardown -> hint). Controls: D2 (the
     captured local is never read -> warning), D5 (empty handler around real work -> warning), D6 (ruling R22: a
     FIELD capture still fires).
  E  hides-ancestor-virtual, ORM3S-17: an ancestor outside the project index (platform library) is read. RED: E1
     (Loaded without override hides the library TLibComp.Loaded -> warning). Controls: E2 (override -> silent),
     E3 (no library -> the rule cannot see it, silent: refusal pinned), E4 (project ancestor, unchanged), E5 (lint-all).
  F  unused-global, NOISE-2: a unit that a project with no index LISTS (found by scanning the repository) is not
     judged: its findings are withheld and one summary note says so. RED: F1. Controls: F2 (a unit nobody else
     lists still fires), F3 (a project under a `_backup` folder is not scanned), F4 (the summary note), F5 (a
     project whose folder holds an index under ANOTHER name -- run_v158_RC_worktree_peers' pa.dpr / a.sqlite shape --
     is not a scanned peer).
  Run from a neutral cwd, pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [string]$Scratch = '')
if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }
try {
$ErrorActionPreference = 'Stop'; $fail = $false
function Check($n,$ok,$detail=''){ Write-Host ("[{0}] {1}{2}" -f (@('FAIL','PASS')[[int][bool]$ok]),$n,$(if($detail){" -- $detail"}else{''})) -ForegroundColor (@('Red','Green')[[int][bool]$ok]); if(-not $ok){$script:fail=$true} }
$exePath = (Resolve-Path $Exe).Path
if (-not $Scratch) { $Scratch = "C:\TEMP\draglint_v168_fp168misca_$PID" }
$scratch = $Scratch
if (Test-Path $scratch) { [IO.Directory]::Delete($scratch, $true) }
foreach ($d in 'uba','mgv','rc','tes','lib','hav','repo','out') { New-Item -ItemType Directory -Path (Join-Path $scratch $d) | Out-Null }
function WriteAscii([string]$Path, [string]$Text) {
  New-Item -ItemType Directory -Force -Path (Split-Path $Path) | Out-Null
  $t = $Text -replace "`r`n","`n" -replace "`n","`r`n"
  [System.IO.File]::WriteAllText($Path, $t, (New-Object System.Text.ASCIIEncoding))
}
function Run([string[]]$ArgList) { & { $ErrorActionPreference = 'Continue'; & $exePath @ArgList 2>&1 | ForEach-Object { "$_" } } | Out-String }
function Has([string]$Out, [string]$Re) { $Out -match $Re }
# 1-based line of the first line of $Path matching $Re (fixture line numbers are looked up, never hard-coded)
function LineOf([string]$Path, [string]$Re) { $i = 0; foreach ($l in [IO.File]::ReadAllLines($Path)) { $i++; if ($l -match $Re) { return $i } }; throw "no line matches $Re in $Path" }
function Prog([string]$Dir, [string]$Name, [string[]]$Units) {
  $u = ($Units | ForEach-Object { "  $_ in '$_.pas'" }) -join ",`n"
  WriteAscii (Join-Path $Dir "$Name.dpr") "program $Name;`n`nuses`n$u;`n`nbegin`nend.`n"
}

Push-Location C:\TEMP
try {
  # ---------------------------------------------------------------- A used-before-assignment
  $ubaPas = Join-Path $scratch 'uba\UUba.pas'
  WriteAscii $ubaPas @'
unit UUba;

interface

uses UUbaTypes;

type
  TLocal = (lA, lB, lC);

function LocalMissing(pK: TLocal): Integer;
function FillVal(out pV: Integer): Boolean;
function ViaCall(pS: TSpec): Integer;
function Covered(pS: TSpec): Integer;
function OneArmOpen(pS: TSpec): Integer;
function InsideIf(pS: TSpec; pB: Boolean): Integer;
function WithElse(pS: TSpec): Integer;
function IntCase(pIx: Integer): Integer;

implementation

uses System.SysUtils;

function Covered(pS: TSpec): Integer;
var
  LCov: Integer;
begin
  case pS of
    spUpper: raise Exception.Create('upper');
    spLower: Exit(0);
    spDouble: LCov:= 2;
  end;
  Result:= LCov + 1; // A1
end;

function OneArmOpen(pS: TSpec): Integer;
var
  LOpen: Integer;
begin
  Result:= 0;
  case pS of
    spUpper: LOpen:= 1;
    spLower: Result:= 5;
    spDouble: LOpen:= 2;
  end;
  Result:= LOpen + 1; // A2
end;

function InsideIf(pS: TSpec; pB: Boolean): Integer;
var
  LIf: Integer;
begin
  if pB then
    case pS of
      spUpper: LIf:= 1;
      spLower: LIf:= 3;
      spDouble: LIf:= 2;
    end;
  Result:= LIf + 1; // A3
end;

function WithElse(pS: TSpec): Integer;
var
  LElse: Integer;
begin
  case pS of
    spUpper: LElse:= 1;
  else
    LElse:= 4;
  end;
  Result:= LElse + 1; // A4
end;

function FillVal(out pV: Integer): Boolean;
begin
  pV:= 3;
  Result:= True;
end;

function ViaCall(pS: TSpec): Integer;
var
  LCall: Integer;
begin
  case pS of
    spUpper:
    begin
      if not FillVal(LCall) then Exit(0);
    end;
    spLower:
    begin
      if not FillVal(LCall) then Exit(1);
    end;
    spDouble: Exit(2);
  end;
  Result:= LCall + 1; // A7
end;

function LocalMissing(pK: TLocal): Integer;
var
  LLoc: Integer;
begin
  case pK of
    lA: LLoc:= 1;
    lB: LLoc:= 2;
  end;
  Result:= LLoc + 1; // A6
end;

function IntCase(pIx: Integer): Integer;
var
  LInt: Integer;
begin
  case pIx of
    0: LInt:= 1;
    1, 2: LInt:= 2;
  end;
  Result:= LInt + 1; // A5
end;

end.
'@
  WriteAscii (Join-Path $scratch 'uba\UUbaTypes.pas') "unit UUbaTypes;`n`ninterface`n`ntype`n  TSpec = (spUpper, spLower, spDouble);`n`nimplementation`n`nend.`n"
  Prog (Join-Path $scratch 'uba') 'Uba' @('UUbaTypes','UUba')
  $ubaDb = Join-Path $scratch 'out\uba.sqlite'
  Run @('index','--project',(Join-Path $scratch 'uba\Uba.dpr'),'--db',$ubaDb) | Out-Null
  $a = Run @('lint',$ubaPas,'--db',$ubaDb,'--library-db','none','--rule','used-before-assignment')
  $la1 = LineOf $ubaPas '// A1'; $la2 = LineOf $ubaPas '// A2'; $la3 = LineOf $ubaPas '// A3'; $la4 = LineOf $ubaPas '// A4'
  Check 'A1. case without else, every arm assigns or leaves: hint naming the case' (Has $a "UUba\.pas:$($la1):\d+\s+\[hint\] used-before-assignment: .*only when the case at line \d+ matches none of its arms") ($a -split "`n" | Select-String 'UUba' | Select-Object -First 4)
  Check 'A2. control: an arm that does not assign keeps the warning' (Has $a "UUba\.pas:$($la2):\d+\s+\[warning\] used-before-assignment")
  Check 'A3. control: a case inside an if does not lie on every path -- warning' (Has $a "UUba\.pas:$($la3):\d+\s+\[warning\] used-before-assignment")
  Check 'A4. control: case with an else assigning -- silent' (-not (Has $a "UUba\.pas:$($la4):"))
  Check 'A7. the arm fills the local through an out argument of its if-condition (uPLANLIST.PAS:2756 shape): hint' (Has $a "UUba\.pas:$(LineOf $ubaPas '// A7'):\d+\s+\[hint\] used-before-assignment")
  Check 'A6. control: an enum THIS unit declares, a member missing -- FP168-FLOW''s warning, not this hint' (Has $a "UUba\.pas:$(LineOf $ubaPas '// A6'):\d+\s+\[warning\] used-before-assignment")
  Check 'A5. control: a case over INTEGER labels (ItemIndex: -1 is a real value) keeps the warning' (Has $a "UUba\.pas:$(LineOf $ubaPas '// A5'):\d+\s+\[warning\] used-before-assignment")

  # ---------------------------------------------------------------- B mutable-global-variable
  $mgvPas = Join-Path $scratch 'mgv\UMgv.pas'
  WriteAscii $mgvPas @'
unit UMgv;

interface

type
  TCache = class
  end;

var
  GCache: TCache = nil; // B1
  GShared: Integer; // B2

function Cache: TCache;
procedure SetShared(pV: Integer);
procedure ResetShared;

implementation

function Cache: TCache;
begin
  if GCache = nil then GCache:= TCache.Create;
  Result:= GCache;
end;

procedure SetShared(pV: Integer);
begin
  GShared:= pV;
end;

procedure ResetShared;
begin
  GShared:= 0;
end;

initialization

finalization
  GCache.Free;
  GCache:= nil;
end.
'@
  $formPas = Join-Path $scratch 'mgv\UFrm.pas'
  WriteAscii $formPas "unit UFrm;`n`ninterface`n`nuses Vcl.Forms;`n`ntype`n  TfrmMain = class(TForm)`n  end;`n`nvar`n  frmMain: TfrmMain; // B3`n`nimplementation`n`n{`$R *.dfm}`n`nend.`n"
  WriteAscii (Join-Path $scratch 'mgv\UFrm.dfm') "object frmMain: TfrmMain`n  Left = 0`n  Top = 0`nend`n"
  WriteAscii (Join-Path $scratch 'mgv\Mgv.dpr') "program Mgv;`n`nuses`n  UMgv in 'UMgv.pas',`n  UFrm in 'UFrm.pas';`n`nbegin`n  Cache;`n  SetShared(1);`n  ResetShared;`n  frmMain:= nil;`nend.`n"
  $mgvDb = Join-Path $scratch 'out\mgv.sqlite'
  Run @('index','--project',(Join-Path $scratch 'mgv\Mgv.dpr'),'--db',$mgvDb) | Out-Null
  $b = Run @('lint',$mgvPas,'--db',$mgvDb,'--library-db','none','--rule','mutable-global-variable')
  $lb1 = LineOf $mgvPas '// B1'; $lb2 = LineOf $mgvPas '// B2'
  Check 'B1. interface var written only by its accessor (lazy singleton): hint naming Cache' (Has $b "UMgv\.pas:$($lb1):\d+\s+\[hint\] mutable-global-variable: .*Only (\w+\.)?Cache writes it") ($b -split "`n" | Select-String 'UMgv' | Select-Object -First 3)
  Check 'B2. control: written by two routines -- info, no singleton text' ((Has $b "UMgv\.pas:$($lb2):\d+\s+\[info\] mutable-global-variable") -and -not (Has $b "UMgv\.pas:$($lb2):.*Only "))
  $b3 = Run @('lint',$formPas,'--db',$mgvDb,'--library-db','none','--rule','mutable-global-variable')
  Check 'B3. pin: the IDE form variable of a form unit is not reported (1.51.1 R8)' (-not (Has $b3 'UFrm\.pas:\d+:\d+\s+\[\w+\] mutable-global-variable')) ($b3 -split "`n" | Select-String 'UFrm' | Select-Object -First 2)

  # ---------------------------------------------------------------- C redundant-cast on a var parameter (W2-6)
  $rcPas = Join-Path $scratch 'rc\URc.pas'
  WriteAscii $rcPas @'
unit URc;

interface

type
  TProps = class
  public
    ReadOnly: Boolean;
  end;
  TDlg = class
    procedure GetProps(Sender: TObject; var AProperties: TProps);
    procedure GetProps2(var AProperties: TProps);
  end;

implementation

procedure TDlg.GetProps( Sender: TObject; var AProperties: TProps);
begin
  if AProperties is TProps then TProps(AProperties).ReadOnly:= True; // C1
end;

procedure TDlg.GetProps2(var AProperties: TProps);
begin
  TProps(AProperties).ReadOnly:= False; // C2
end;

end.
'@
  Prog (Join-Path $scratch 'rc') 'Rc' @('URc')
  $rcDb = Join-Path $scratch 'out\rc.sqlite'
  Run @('index','--project',(Join-Path $scratch 'rc\Rc.dpr'),'--db',$rcDb) | Out-Null
  $c = Run @('lint',$rcPas,'--db',$rcDb,'--library-db','none','--rule','redundant-cast')
  Check 'C1. `if X is T then T(X).P:= ..` on a var parameter of type T fires' (Has $c "URc\.pas:$(LineOf $rcPas '// C1'):\d+\s+\[hint\] redundant-cast") ($c -split "`n" | Select-String 'URc' | Select-Object -First 3)
  Check 'C2. `T(X).P:= ..` on a var parameter fires' (Has $c "URc\.pas:$(LineOf $rcPas '// C2'):\d+\s+\[hint\] redundant-cast")

  # ---------------------------------------------------------------- D try-except-swallowed
  $tesPas = Join-Path $scratch 'tes\UTes.pas'
  WriteAscii $tesPas @'
unit UTes;

interface

uses System.SysUtils, System.Classes;

type
  THolder = class
  private
    FLastError: string;
    FBuf: TStringList;
  public
    procedure FieldCapture;
    procedure Teardown;
  end;

procedure LambdaRead;
procedure NeverRead;
procedure CloseInFinally(pList: TStringList);
procedure RealWork;
procedure Apply(const pErr: string);
procedure DoWork;

implementation

procedure Apply(const pErr: string);
begin
  Writeln(pErr);
end;

procedure DoWork;
begin
  Writeln('w');
end;

procedure LambdaRead;
begin
  TThread.CreateAnonymousThread(procedure
    var
      LErr: string;
    begin
      try
        DoWork;
      except // D1
        on E: Exception do
        begin
          LErr:= E.Message;
        end;
      end;
      TThread.Queue(nil, procedure
        begin
          Apply(LErr);
        end);
    end).Start;
end;

procedure NeverRead;
var
  LErr: string;
begin
  try
    DoWork;
  except // D2
    on E: Exception do
      LErr:= E.Message;
  end;
end;

procedure CloseInFinally(pList: TStringList);
begin
  try
    DoWork;
  finally
    try pList.Free; except end; // D3
  end;
end;

procedure THolder.Teardown;
begin
  try
    if FBuf <> nil then
      FBuf.Free;
    FBuf:= nil; // D4 (the except is the next line: a comment in an empty handler documents it)
  except
  end;
end;

procedure RealWork;
begin
  try
    DoWork; // D5 (the except is the next line)
  except
  end;
end;

procedure THolder.FieldCapture;
begin
  try
    DoWork;
  except // D6
    on E: Exception do
      FLastError:= E.Message;
  end;
  if FLastError <> '' then Writeln('failed');
end;

end.
'@
  Prog (Join-Path $scratch 'tes') 'Tes' @('UTes')
  $tesDb = Join-Path $scratch 'out\tes.sqlite'
  Run @('index','--project',(Join-Path $scratch 'tes\Tes.dpr'),'--db',$tesDb) | Out-Null
  $d = Run @('lint',$tesPas,'--db',$tesDb,'--library-db','none','--rule','try-except-swallowed')
  $ld = @{}; foreach ($k in 'D1','D2','D3','D4','D5','D6') { $ld[$k] = LineOf $tesPas "// $k\b" }
  $ld.D4++; $ld.D5++
  Check 'D1. captured local read in an anonymous method after the try (uJobList2 shape): silent' (-not (Has $d "UTes\.pas:$($ld.D1):")) ($d -split "`n" | Select-String 'UTes' | Select-Object -First 8)
  Check 'D2. control: captured local never read -- warning' (Has $d "UTes\.pas:$($ld.D2):\d+\s+\[warning\] try-except-swallowed")
  # D3: the handler's `except` is on the same line as the try
  Check 'D3. `try pList.Free; except end;` in a finally: hint (best-effort cleanup)' (Has $d "UTes\.pas:$($ld.D3):\d+\s+\[hint\] try-except-swallowed: .*best-effort cleanup")
  Check 'D4. empty handler around if/Free/nil teardown: hint' (Has $d "UTes\.pas:$($ld.D4):\d+\s+\[hint\] try-except-swallowed")
  Check 'D5. control: empty handler around real work -- warning' (Has $d "UTes\.pas:$($ld.D5):\d+\s+\[warning\] try-except-swallowed")
  Check 'D6. control (ruling R22): a FIELD capture still fires' (Has $d "UTes\.pas:$($ld.D6):\d+\s+\[warning\] try-except-swallowed")

  # ---------------------------------------------------------------- E hides-ancestor-virtual through the library
  WriteAscii (Join-Path $scratch 'lib\LibComp.pas') "unit LibComp;`n`ninterface`n`ntype`n  TLibComp = class`n  protected`n    procedure Loaded; virtual;`n  end;`n`nimplementation`n`nprocedure TLibComp.Loaded;`nbegin`nend;`n`nend.`n"
  WriteAscii (Join-Path $scratch 'lib\LibPkg.dpr') "program LibPkg;`n`nuses`n  LibComp in 'LibComp.pas';`n`nbegin`nend.`n"
  $havPas = Join-Path $scratch 'hav\UHav.pas'
  WriteAscii $havPas @'
unit UHav;

interface

uses LibComp;

type
  THides = class(TLibComp)
  protected
    procedure Loaded; // E1
  end;

  TOverrides = class(TLibComp)
  protected
    procedure Loaded; override; // E2
  end;

  TPrjBase = class
  protected
    procedure Paint; virtual;
  end;

  TPrjChild = class(TPrjBase)
  protected
    procedure Paint; // E4
  end;

implementation

procedure THides.Loaded;
begin
end;

procedure TOverrides.Loaded;
begin
  inherited;
end;

procedure TPrjBase.Paint;
begin
end;

procedure TPrjChild.Paint;
begin
end;

end.
'@
  Prog (Join-Path $scratch 'hav') 'Hav' @('UHav')
  $libDb = Join-Path $scratch 'out\lib.sqlite'; $havDb = Join-Path $scratch 'out\hav.sqlite'
  Run @('index','--project',(Join-Path $scratch 'lib\LibPkg.dpr'),'--db',$libDb) | Out-Null
  Run @('index','--project',(Join-Path $scratch 'hav\Hav.dpr'),'--db',$havDb) | Out-Null
  $e = Run @('lint',$havPas,'--db',$havDb,'--library-db',$libDb,'--rule','hides-ancestor-virtual')
  Check 'E1. Loaded without override hides the LIBRARY ancestor''s virtual: warning' (Has $e "UHav\.pas:$(LineOf $havPas '// E1'):\d+\s+\[warning\] hides-ancestor-virtual") ($e -split "`n" | Select-String 'UHav' | Select-Object -First 4)
  Check 'E2. control: override -- silent' (-not (Has $e "UHav\.pas:$(LineOf $havPas '// E2'):"))
  $e3 = Run @('lint',$havPas,'--db',$havDb,'--library-db','none','--rule','hides-ancestor-virtual')
  Check 'E3. no library: the library ancestor cannot be read -- silent (refusal pinned)' (-not (Has $e3 "UHav\.pas:$(LineOf $havPas '// E1'):"))
  Check 'E4. control: a project ancestor still fires without the library' (Has $e3 "UHav\.pas:$(LineOf $havPas '// E4'):\d+\s+\[warning\] hides-ancestor-virtual")
  $e5 = Run @('lint-all','--db',$havDb,'--library-db',$libDb,'--rule','hides-ancestor-virtual','--output',(Join-Path $scratch 'out\e5.txt'))
  $e5 = $e5 + "`n" + (Get-Content (Join-Path $scratch 'out\e5.txt') -Raw -ErrorAction SilentlyContinue)
  Check 'E5. lint-all agrees: the library hide (E1) and the project hide (E4), not the override (E2)' ((Has $e5 "UHav\.pas:$(LineOf $havPas '// E1'):") -and (Has $e5 "UHav\.pas:$(LineOf $havPas '// E4'):") -and -not (Has $e5 "UHav\.pas:$(LineOf $havPas '// E2'):"))

  # ---------------------------------------------------------------- F unused-global, cross-project (NOISE-2)
  $repo = Join-Path $scratch 'repo'
  New-Item -ItemType Directory -Path (Join-Path $repo '.git') | Out-Null
  WriteAscii (Join-Path $repo 'app\UShared.pas') "unit UShared;`n`ninterface`n`nconst`n  CToolOnly = 7; // F1`n`nimplementation`n`nend.`n"
  WriteAscii (Join-Path $repo 'app\UOwn.pas') "unit UOwn;`n`ninterface`n`nconst`n  COwnUnused = 8; // F2`n`nimplementation`n`nend.`n"
  WriteAscii (Join-Path $repo 'app\App.dpr') "program App;`n`nuses`n  UShared in 'UShared.pas',`n  UOwn in 'UOwn.pas';`n`nbegin`nend.`n"
  WriteAscii (Join-Path $repo 'tools\Tool.dpr') "program Tool;`n`nuses`n  UShared in '..\app\UShared.pas';`n`nbegin`n  Writeln(CToolOnly);`nend.`n"
  WriteAscii (Join-Path $repo 'lib2\Lib2.dpr') "program Lib2;`n`nuses`n  UOwn in '..\app\UOwn.pas';`n`nbegin`nend.`n"
  New-Item -ItemType Directory -Force -Path (Join-Path $repo 'lib2\_D-RAG') | Out-Null
  WriteAscii (Join-Path $repo 'lib2\_D-RAG\other.sqlite') 'x'
  WriteAscii (Join-Path $repo '_backup\Old.dpr') "program Old;`n`nuses`n  UOwn in '..\app\UOwn.pas';`n`nbegin`nend.`n"
  $appDb = Join-Path $repo 'app\_D-RAG\App.sqlite'
  New-Item -ItemType Directory -Force -Path (Split-Path $appDb) | Out-Null
  Run @('index','--project',(Join-Path $repo 'app\App.dpr'),'--db',$appDb) | Out-Null
  $f = Run @('lint-all','--db',$appDb,'--library-db','none','--rule','unused-global','--output',(Join-Path $scratch 'out\f.txt'))
  $ft = if (Test-Path (Join-Path $scratch 'out\f.txt')) { Get-Content (Join-Path $scratch 'out\f.txt') -Raw } else { '' }
  $fa = $f + "`n" + $ft
  Check 'F1. a const of a unit another (unindexed) project lists is not reported' (-not (Has $fa 'UShared\.pas:\d+:\d+\s+\[\w+\] unused-global')) ($fa -split "`n" | Select-String 'unused-global|cross-project' | Select-Object -First 4)
  Check 'F2. control: a unit nobody else lists still fires' (Has $fa 'UOwn\.pas:\d+:\d+\s+\[\w+\] unused-global')
  Check 'F3. control: a project under _backup is not scanned (UOwn above still fires)' (Has $fa 'UOwn\.pas:\d+:\d+\s+\[\w+\] unused-global')
  Check 'F5. control: a project whose folder holds an index (named otherwise) is not a scanned peer (UOwn still fires)' (Has $fa 'UOwn\.pas:\d+:\d+\s+\[\w+\] unused-global')
  Check 'F4. one summary note names the withheld checks and the scanned project' (Has $fa 'cross-project: \d+ check\(s\) on units that 1 other project\(s\) with no index list .*Tool')
}
finally { Pop-Location }
if (-not $fail) { [IO.Directory]::Delete($scratch, $true) }
if ($fail) { Write-Host 'run_v168_FP168_MISC_A: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_v168_FP168_MISC_A: PASS' -ForegroundColor Green; exit 0
} catch { Write-Host "run_v168_FP168_MISC_A: ERROR $($_.Exception.Message)" -ForegroundColor Red; exit 2 }
