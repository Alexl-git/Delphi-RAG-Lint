unit DLT.T4e7.MenuTreeTests;

/// <summary>Twin of run_menu_tree_tests.ps1: tests\MenuTreeTests.dpr builds with dcc64 and, run on scratch DBs of the
/// menutree fixture, a renamed-helper copy, the formsmap-v9 fixture and its renamed copy, ends "menutree-tests: N passed,
/// 0 failed" with N at least 182.</summary>
/// <remarks>FIXDCC: the four index runs use the engine on the process route (TT4e7Fx, scratch DBs, copies in the scratch
/// folder); the dcc64 build runs through TT4e7.GatedBat (gated) with the runner's line, exe in the scratch folder.
/// The runner has no SKIP. Each fatal exit of the runner and its final verdict: 8 checks -> 8 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_menu_tree_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7MenuTreeTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes, builds and runs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check / fatal exit of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7MenuTreeTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

const
  TAIL_LINES = 10;
  C_IDX = 'fixture index (exit 0)';
  C_REN = 'rename control changed MT.Builder.pas';
  C_IDXR = 'renamed-copy index (exit 0)';
  C_IDX9 = 'v9 fixture index (exit 0)';
  C_REN9 = 'v9 rename control changed something';
  C_IDX9R = 'v9 renamed index (exit 0)';
  C_BUILD = 'MenuTreeTests.dpr builds';
  C_RUN = 'run exit 0 and last line "menutree-tests: N passed, 0 failed" with N >= MinTests';
  MIN_TESTS = 182;
  V9_UNITS: array[0..1] of string = ('uBarUtils9.pas', 'uMain9.pas');

function Ids: TArray<string>;
begin
  Result:= [C_IDX, C_REN, C_IDXR, C_IDX9, C_REN9, C_IDX9R, C_BUILD, C_RUN];
end;

/// <summary>Records one fatal-exit step; False = the runner stops here.</summary>
function Step(pRec: TC4Rec; const pId: string; pOk: Boolean; const pDetail: string): Boolean;  // dl:ok boolean-flag-parameter@3e3c -- REVIEWED 2026-12-06 DTEST4E t4e7: pOk is the recorded verdict, not a behaviour switch
begin
  pRec.Add(pId, pOk, pDetail);
  Result:= pOk;
  if not pOk then
    TT4e7.NotReached(pRec, Ids, pRec.Count, 'FATAL: the runner exits at ' + pId);
end;

/// <summary>Renames a word in a file (regex, case-sensitive); True when the text changed.</summary>
function RenameIn(const pPath, pFrom, pTo: string): Boolean;
begin
  var A: string:= TFile.ReadAllText(pPath);
  var B: string:= TRegEx.Replace(A, '\b' + pFrom + '\b', pTo);
  Result:= B <> A;
  TFile.WriteAllText(pPath, B, TEncoding.ASCII);
end;

procedure TDLT4e7MenuTreeTestsTest.SetupFixture;  // dl:ok too-many-exit-points@e951 -- REVIEWED 2026-12-06 DTEST4E t4e7: one Exit per fatal exit of the runner, so later checks are recorded as not reached
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7menutree');
  try
    try
      var Fixture: string:= TDLPaths.Repo('tests\fixtures\menutree');
      var Db: string:= Fx.P('fixture.sqlite');
      var R: TC4Res:= Fx.IndexProj(TPath.Combine(Fixture, 'MenuTreeFixture.dproj'), Db, []);
      if not Step(FRec, C_IDX, R.Code = 0, 'exit ' + R.Code.ToString) then
        Exit;
      Fx.CopyFixture('tests\fixtures\menutree', 'renamed');
      var Renamed: string:= Fx.P('renamed');
      if not Step(FRec, C_REN, RenameIn(TPath.Combine(Renamed, 'MT.Builder.pas'), 'AddItem', 'PutItem'), '') then
        Exit;
      var DbRenamed: string:= Fx.P('renamed.sqlite');
      R:= Fx.IndexProj(TPath.Combine(Renamed, 'MenuTreeFixture.dproj'), DbRenamed, []);
      if not Step(FRec, C_IDXR, R.Code = 0, 'exit ' + R.Code.ToString) then
        Exit;

      Fx.CopyFixture('tests\fixtures\formsmap-v9', 'v9');
      var V9: string:= Fx.P('v9');
      var DbV9: string:= Fx.P('v9.sqlite');
      R:= Fx.IndexProj(TPath.Combine(V9, 'Demo9.dproj'), DbV9, []);
      if not Step(FRec, C_IDX9, R.Code = 0, 'exit ' + R.Code.ToString) then
        Exit;
      Fx.CopyFixture('tests\fixtures\formsmap-v9', 'v9renamed');
      var V9r: string:= Fx.P('v9renamed');
      var Any: Boolean:= False;
      for var U: string in V9_UNITS do
        if RenameIn(TPath.Combine(V9r, U), 'AddBarButton', 'PutBarButton') then
          Any:= True;
      if not Step(FRec, C_REN9, Any, '') then
        Exit;
      var DbV9r: string:= Fx.P('v9renamed.sqlite');
      R:= Fx.IndexProj(TPath.Combine(V9r, 'Demo9.dproj'), DbV9r, []);
      if not Step(FRec, C_IDX9R, R.Code = 0, 'exit ' + R.Code.ToString) then
        Exit;

      var OutDir: string:= Fx.P('bin');
      TDirectory.CreateDirectory(OutDir);
      var B: TDLProcResult:= TT4e7.GatedBat(Fx.Work, 'build_tests.bat', ['cd /d "' + TDLPaths.Repo('tests') + '"',
        'dcc64 -CC ' + TT4e7.CliDccArgs + ' -E"' + OutDir + '" -N0"' + OutDir + '" MenuTreeTests.dpr']);
      var TestExe: string:= TPath.Combine(OutDir, 'MenuTreeTests.exe');
      if not Step(FRec, C_BUILD, TT4e7.BuildOk(B) and TFile.Exists(TestExe), TT4e7.Tail(B.StdOut, TAIL_LINES)) then
        Exit;
      TT4e7.CopyTreeSitterDlls(OutDir);
      var P: TDLProcResult:= TDLProcess.Run(TestExe, [Db, Fixture, DbRenamed, DbV9, V9, DbV9r, V9r], OutDir);
      var Last: string:= '';
      for var L: string in TT4e7.Lines(P.Both) do
        if L.StartsWith('menutree-tests:', True) then
          Last:= L;
      var M: TMatch:= TRegEx.Match(Last, '^menutree-tests: (\d+) passed, 0 failed$', [roIgnoreCase]);  // dl:ok duplicate-code@08ad -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      FRec.Add(C_RUN, (P.ExitCode = 0) and M.Success and (StrToInt(M.Groups[1].Value) >= MIN_TESTS),
        Format('exit %d; ''%s''; need >= %d tests', [P.ExitCode, Last, MIN_TESTS]));
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7MenuTreeTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7MenuTreeTestsTest.TT4e7MenuTreeTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7MenuTreeTestsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7MenuTreeTestsTest);

end.
