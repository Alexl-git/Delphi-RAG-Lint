unit DLT.T4fs2.LintLibraryUnitProjectRulesGuard;

/// <summary>Twin of run_lint_library_unit_project_rules_guard.ps1 (E29, 2026-10-26): linting a unit that lives in a LIBRARY store must not run
/// the whole-store project-rules phase (it never finished on the 7,000-file platform library). On an ENGINE COPY whose own drag-lint.json names
/// library-Fixture.sqlite as a manifest library section: a library-named store still serves the per-file checkers (store=True, fid&gt;0) but
/// runs no project-rules phase and reports no circular-uses (A1, A1b); CONTROL: the same fixture in a project-named store runs the phase and
/// reports circular-uses (A2, A2b).</summary>
/// <remarks>All 8 Check lines of the runner (1:1), A3 included: the runner's opt-in arm (-LibraryDb / -LibraryUnit) runs here against a SCRATCH
/// COPY of the 3.6 GB platform library (TT4fDb.ScratchCopy, never the real file) with System.IOUtils.pas, the unit of the E29 report, on an engine copy whose manifest names the copy as a library SECTION (the runner's A3 passes the copy to an engine WITHOUT a manifest, where it is a project store: the runner's A3 is RED on 1.67, > 270 CPU-s, a runner defect since 150 CQ); it SKIPs, as the
/// runner's INFO line does, when the library or the unit is absent. The engine copy and its manifest live in a TC4Fx scratch folder (the lane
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
  DLT.T4fs4.Common,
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
  ID_A3 = 'A3  real library unit finishes within 30 CPU-s';
  LIB_SRC = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@8d70 -- REVIEWED 2026-12-08 TA: the runner -LibraryDb source (library-Win64-D13.sqlite); TT4fDb.ScratchCopy only READS it, no engine ever gets this path
  LIB_UNIT = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\source\rtl\common\System.IOUtils.pas';  // dl:ok hardcoded-absolute-path@d6f4 -- REVIEWED 2026-12-08 TA: the runner -LibraryUnit (System.IOUtils.pas, the unit of the E29 report); the engine only reads it
  CPU_BUDGET_MS = 30000;
  A3_TIMEOUT_MS = 300000;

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

/// <summary>A3: lint pUnit against a scratch copy of the library DB; the process CPU time must stay under the budget (the runner's check).</summary>
procedure CheckA3(pRec: TC4Rec; pFx: TC4Fx; const pRules: string);
begin
  if not (TFile.Exists(LIB_SRC) and TFile.Exists(LIB_UNIT)) then
  begin
    pRec.Add(ID_A3, True, 'SKIP: library DB or unit absent');
    Exit;
  end;
  // the library copy must be a manifest library SECTION of the engine (150 CQ: a library is a section's db, not a file-name prefix); the runner's own
  // A3 runs the hermetic engine without a manifest, where the copy is a project store and the lint never finishes (see TWINNED.txt, runner defect)
  var PlainDir: string:= pFx.P('eng-a3');
  TDirectory.CreateDirectory(PlainDir);
  for var F: string in TDirectory.GetFiles(ExtractFileDir(TS2.Exe)) do
    if SameText(ExtractFileName(F), 'drag-lint.exe') or SameText(ExtractFileExt(F), '.dll') or SameText(ExtractFileExt(F), '.castlib') then
      TFile.Copy(F, TPath.Combine(PlainDir, ExtractFileName(F)), True);
  var Plain: string:= TPath.Combine(PlainDir, 'drag-lint.exe');
  var Copy: string:= TT4fDb.ScratchCopy(LIB_SRC, pFx.Work);
  pFx.Put('eng-a3\drag-lint.json', '{"settings":{"defaultPlatform":"Win64","maxJobs":1},"indexes":{"outDir":"' + pFx.Work.Replace('\', '/') +
    '","sections":[{"name":"Lib","db":"' + ExtractFileName(Copy) + '","source":"registry-libraries","platforms":["Win64"]}]}}');
  var Stdin: string:= pFx.P('a3.in');
  TFile.WriteAllText(Stdin, '', TEncoding.ASCII);
  var Killed: Boolean;
  var Out1: string;
  var Cpu: Int64:= TS4.RunCpu(Plain, ['lint', LIB_UNIT, '--db', TT4fDb.Guard(Copy), '--json', '--rules-dir', pRules], Stdin, pFx.Work, A3_TIMEOUT_MS, Out1, Killed);
  pRec.Add(ID_A3, (not Killed) and (Cpu < CPU_BUDGET_MS), Format('cpu=%d ms killed=%s', [Cpu, BoolToStr(Killed, True)]));
  TFile.Delete(Copy);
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
    CheckA3(FRec, Fx, Rules);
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
    'A2  CONTROL: a project-named store runs the phase', 'A2b CONTROL: a project-named store reports circular-uses', ID_A3]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LintLibraryUnitProjectRulesGuardTest);

end.
