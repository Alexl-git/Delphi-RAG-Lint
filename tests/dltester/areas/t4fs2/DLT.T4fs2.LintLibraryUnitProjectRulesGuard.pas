unit DLT.T4fs2.LintLibraryUnitProjectRulesGuard;

/// <summary>Twin of run_lint_library_unit_project_rules_guard.ps1 (E29, 2026-10-26): linting a unit that lives in a LIBRARY store must not run
/// the whole-store project-rules phase (it never finished on the 7,000-file platform library). On an ENGINE COPY whose own drag-lint.json names
/// library-Fixture.sqlite as a manifest library section: a library-named store still serves the per-file checkers (store=True, fid&gt;0) but
/// runs no project-rules phase and reports no circular-uses (A1, A1b); CONTROL: the same fixture in a project-named store runs the phase and
/// reports circular-uses (A2, A2b).</summary>
/// <remarks>PARTIAL: 7 of the runner's 8 Check lines (1:1). NOT twinned: A3 -- the runner's opt-in arm (-LibraryDb / -LibraryUnit, a COPY of the
/// 3.3 GB platform library; "not run" by default, an INFO line). The engine copy and its manifest live in a TC4Fx scratch folder (the lane
/// engine dir is never written); DRAGLINT_DEBUG=1 is set only around the two lint children. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_library_unit_project_rules_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2LintLibraryUnitProjectRulesGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintLibraryUnitProjectRulesGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  CYC_A = '''
    unit uCycA;
    interface
    uses
      uCycB;
    /// <summary>Fixture routine.</summary>
    function A1: Integer;
    implementation
    function A1: Integer;
    begin
      Result:= B1;
    end;
    end.
    ''';
  CYC_B = '''
    unit uCycB;
    interface
    uses
      uCycA;
    /// <summary>Fixture routine.</summary>
    function B1: Integer;
    implementation
    function B1: Integer;
    begin
      Result:= 1;
    end;
    end.
    ''';
  ID_SERVES = 'SANITY: the library-named store still serves the per-file checkers (store=True, fid>0)';

/// <summary>The runner's LintDbg: `lint pFile --db pDb --rules-dir pRules` with DRAGLINT_DEBUG=1, stdout + stderr.</summary>
function LintDbg(pFx: TC4Fx; const pEngine, pFile, pDb, pRules: string): string;
begin
  SetEnvironmentVariable('DRAGLINT_DEBUG', '1');
  try
    Result:= TDLProcess.Run(pEngine, ['lint', pFile, '--db', TT4fDb.Guard(pDb), '--rules-dir', pRules], pFx.Work).Both;
  finally
    SetEnvironmentVariable('DRAGLINT_DEBUG', nil);
  end;
end;

procedure TDLT4fs2LintLibraryUnitProjectRulesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2libu');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    var ExeDir: string:= ExtractFileDir(TS2.Exe);
    var EngDir: string:= Fx.P('eng');
    TDirectory.CreateDirectory(EngDir);
    TFile.Copy(TS2.Exe, TPath.Combine(EngDir, 'drag-lint.exe'), True);
    for var F: string in TDirectory.GetFiles(ExeDir) do
      if SameText(ExtractFileExt(F), '.dll') or SameText(ExtractFileExt(F), '.castlib') then
        TFile.Copy(F, TPath.Combine(EngDir, ExtractFileName(F)), True);
    var Engine: string:= TPath.Combine(EngDir, 'drag-lint.exe');
    Fx.Put('eng\drag-lint.json', '{"settings":{"defaultPlatform":"Win32","maxJobs":1},"indexes":{"outDir":"' + Fx.Work.Replace('\', '/') +
      '","sections":[{"name":"Lib","db":"library-Fixture.sqlite","source":"registry-libraries","platforms":["Win32"]}]}}');
    Fx.Put('src\uCycA.pas', CYC_A);
    Fx.Put('src\uCycB.pas', CYC_B);
    var FileA: string:= Fx.P('src\uCycA.pas');
    var LibDb: string:= Fx.P('library-Fixture.sqlite');
    var ProjDb: string:= Fx.P('Fixture.sqlite');
    for var D: string in [LibDb, ProjDb] do
    begin
      var Idx: TDLProcResult:= TDLProcess.Run(Engine, ['index', Fx.P('src'), '--db', TT4fDb.Guard(D)], Fx.Work);
      FRec.Add('SANITY: fixture indexed into ' + ExtractFileName(D), Idx.ExitCode = 0, Idx.Both);
    end;
    var Lib: string:= LintDbg(Fx, Engine, FileA, LibDb, Rules);
    var Proj: string:= LintDbg(Fx, Engine, FileA, ProjDb, Rules);
    FRec.Add(ID_SERVES, TS2.RxC(Lib, 'store=True') and not TS2.Rx(Lib, 'fid=0\b'), TS2.Lines(Lib, '\[flowdb\]'));
    FRec.Add('A1  library-named store: the project-rules phase does not run', not TS2.Rx(Lib, '\[lint-checker\] project-rules'));
    FRec.Add('A1b library-named store: no circular-uses finding for a library unit', not TS2.Rx(Lib, '\] circular-uses:'), TS2.Lines(Lib, '\] circular-uses:'));
    FRec.Add('A2  CONTROL: a project-named store runs the phase', TS2.Rx(Proj, '\[lint-checker\] project-rules'));
    FRec.Add('A2b CONTROL: a project-named store reports circular-uses', TS2.Rx(Proj, '\] circular-uses:'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2LintLibraryUnitProjectRulesGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2LintLibraryUnitProjectRulesGuardTest.T1LintLibraryUnitProjectRulesGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LintLibraryUnitProjectRulesGuardCheck', [
    'SANITY: fixture indexed into library-Fixture.sqlite', 'SANITY: fixture indexed into Fixture.sqlite', ID_SERVES,
    'A1  library-named store: the project-rules phase does not run', 'A1b library-named store: no circular-uses finding for a library unit',
    'A2  CONTROL: a project-named store runs the phase', 'A2b CONTROL: a project-named store reports circular-uses']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LintLibraryUnitProjectRulesGuardTest);

end.
