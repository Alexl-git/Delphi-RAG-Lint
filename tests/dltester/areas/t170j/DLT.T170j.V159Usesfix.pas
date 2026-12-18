unit DLT.T170j.V159Usesfix;

/// <summary>Twin of run_v159_USESFIX.ps1 (v159 USESFIX): `uses-fix` verifies a move when --project is a RELATIVE path. The verify compile runs dcc after `cd /d
/// &lt;cfg dir&gt;`, so a relative project path used to resolve its search folders against the wrong directory and decline a move that builds (F2613). Case R: AppMain in
/// the interface uses, used only by the implementation: the dry run prints MOVED, --apply writes it, the copy BUILDS with dcc64 and RUNS. Case N (negative control,
/// relative paths too): the interface needs AppMain: the move is skipped with `move did not verify` and the compiler's E2003, Orders.pas byte-identical.</summary>
/// <remarks>All 9 checks of the runner, one test case each (the ids are the runner's messages). Each case works on its own copy of tests\cyclefix\shop in a scratch
/// folder and runs the engine FROM that copy with relative paths. Needs RAD Studio (dcc64 through rsvars.bat). Category t170j.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v159_USESFIX.ps1 twin.</summary>
  [TestFixture]
  [Category('t170j')]
  TDLT170jV159UsesfixTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UsesfixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Hash,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CRsVars = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@ef69 -- REVIEWED 2026-12-18 TESTCONVJ: the installed Delphi rsvars.bat as in the runner (the build is a check of the runner, not a machine probe)

type
  /// <summary>One case folder: the copy of the shop fixture and the unit under repair.</summary>
  TShopCase = record
    /// <summary>The case folder (the engine's cwd).</summary>
    Dir: string;
    /// <summary>Orders.pas in it.</summary>
    UnitPath: string;
  end;

function OrdersText(const pIntfUses: array of string; const pDecl, pEndLine: string): string;
begin
  var L: TArray<string>:= ['unit Orders;', '', 'interface', ''];
  for var U: string in pIntfUses do
    L:= L + [U];
  L:= L + ['', pDecl, '', 'implementation', '', 'uses', '  System.SysUtils;', '', 'procedure TakeOrders;', 'begin', '  Inc(AppMainForm.OrderCount, 3);',
    '  AppMainForm.Note(''orders taken: '' + IntToStr(AppMainForm.OrderCount));', pEndLine, '', 'end.'];
  Result:= string.Join(#10, L) + #10;
end;

function RunIn(const pExe, pCwd: string; const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(pExe, pArgs, pCwd, CTimeoutMs).Both;
end;

function NewCase(const pExe, pWork, pId: string; const pIntfUses: array of string): TShopCase;
begin
  Result.Dir:= TPath.Combine(pWork, pId);
  TDirectory.Copy(TDLPaths.Repo('tests\cyclefix\shop'), Result.Dir);
  Result.UnitPath:= TPath.Combine(Result.Dir, 'Orders.pas');
  TDLWorkDir.WriteAsciiCrlf(Result.UnitPath, OrdersText(pIntfUses, 'procedure TakeOrders;', 'end;'));
  TDirectory.CreateDirectory(TPath.Combine(Result.Dir, '_D-RAG'));
  RunIn(pExe, Result.Dir, ['index', '--project', 'Shop.dproj', '--db', '_D-RAG\Shop.sqlite', '--library-db', 'none']);
end;

function UsesFix(const pExe: string; const pCase: TShopCase; pApply: Boolean): string;
begin
  var A: TArray<string>:= ['uses-fix', 'Orders.pas', '--project', 'Shop.dproj', '--db', '_D-RAG\Shop.sqlite', '--platform', 'win64', '--format', 'text'];
  if pApply then
    A:= A + ['--apply'];
  Result:= RunIn(pExe, pCase.Dir, A);
end;

function Matches(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure BuildAndRun(const pCase: TShopCase; out pBuilt: Boolean; out pRc: Integer; out pRan: string);
begin
  var Outp: string:= TPath.Combine(pCase.Dir, 'out');
  TDirectory.CreateDirectory(Outp);
  var Bat: string:= TPath.Combine(pCase.Dir, '_build.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + CRsVars + '"'#13#10'cd /d "' + pCase.Dir + '"'#13#10'dcc64 -B -Q -NSSystem -E"' + Outp + '" -NU"' + Outp +
    '" Shop.dpr > "' + TPath.Combine(pCase.Dir, 'dcc.log') + '" 2>&1'#13#10, TEncoding.ASCII);
  var B: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], pCase.Dir, CTimeoutMs);
  pRc:= B.ExitCode;
  var ExePath: string:= TPath.Combine(Outp, 'Shop.exe');
  pBuilt:= TFile.Exists(ExePath);
  pRan:= '';
  if (pRc = 0) and pBuilt then
    pRan:= TDLProcess.Run(ExePath, [], pCase.Dir, CTimeoutMs).Both;
end;

function HashOf(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

procedure TDLT170jV159UsesfixTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1UsesfixCheck');
  var Work: string:= TDLWorkDir.New('usesfix');
  try
    var Exe: string:= TT3.Exe;
    // R -- the INBOX shape: relative paths, run from the project folder.
    var C: TShopCase:= NewCase(Exe, Work, 'R', ['uses', '  System.Classes, AppMain;']);
    var Dry: string:= UsesFix(Exe, C, False);
    FRec.Add('R: dry run MOVES AppMain (relative --project)', Matches(Dry, '(?m)^\s+MOVED\s+AppMain\s+interface -> implementation'), 'got: ' + Dry.Trim);
    FRec.Add('R: no F2613 / skip line for AppMain', (not Matches(Dry, '(?m)^\s+skip\s+AppMain')) and (not Matches(Dry, 'F2613')), '');
    var Ap: string:= UsesFix(Exe, C, True);
    FRec.Add('R: --apply reports 1 move', Matches(Ap, 'APPLIED 1 move\(s\)'), 'got: ' + Ap.Trim);
    var Txt: string:= TFile.ReadAllText(C.UnitPath);
    var Impl: string:= Txt.Substring(Txt.IndexOf(#13#10'implementation'));
    FRec.Add('R: AppMain is in the implementation uses', Matches(Impl, '(?m)^\s*AppMain,\s+\{ drag-lint: moved here \}'), '');
    var Built: Boolean;
    var Rc: Integer;
    var Ran: string;
    BuildAndRun(C, Built, Rc, Ran);
    FRec.Add('R: the copy BUILDS with dcc64 (Shop.exe written)', Built and (Rc = 0), 'rc=' + IntToStr(Rc));
    FRec.Add('R: the built Shop.exe runs', Matches(Ran, 'orders taken: 3'), 'got: ' + Ran.Trim);
    // N -- positive control: on the relative path the compiler still has the last word.
    C:= NewCase(Exe, Work, 'N', ['uses', '  AppMain;']);
    TDLWorkDir.WriteAsciiCrlf(C.UnitPath, OrdersText(['uses', '  AppMain;'], 'procedure TakeOrders; function Main: TAppMain;',
      'end; function Main: TAppMain; begin Result:= AppMainForm; end;'));
    var H0: string:= HashOf(C.UnitPath);
    var Neg: string:= UsesFix(Exe, C, True);
    FRec.Add('N: the move is skipped', Matches(Neg, '(?m)^\s+skip\s+AppMain') and not Matches(Neg, 'MOVED'), 'got: ' + Neg.Trim);
    FRec.Add('N: the reason is the verify, with the compiler E2003 (not F2613)', Matches(Neg, 'skip\s+AppMain\s+\(move did not verify: .*E2003'), 'got: ' + Neg.Trim);
    FRec.Add('N: --apply left Orders.pas byte-identical', HashOf(C.UnitPath) = H0, '');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170jV159UsesfixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170jV159UsesfixTest.T1UsesfixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesfixCheck', ['R: dry run MOVES AppMain (relative --project)', 'R: no F2613 / skip line for AppMain', 'R: --apply reports 1 move',
    'R: AppMain is in the implementation uses', 'R: the copy BUILDS with dcc64 (Shop.exe written)', 'R: the built Shop.exe runs', 'N: the move is skipped',
    'N: the reason is the verify, with the compiler E2003 (not F2613)', 'N: --apply left Orders.pas byte-identical']);
  TDUnitX.RegisterTestFixture(TDLT170jV159UsesfixTest);

end.