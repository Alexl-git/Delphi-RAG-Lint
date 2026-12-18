unit DLT.V170t.PluginLibraryTimeoutGuard;

/// <summary>Twin of run_plugin_library_timeout_guard.ps1 (LSP C13): ONE lint-child budget for the LSP and the IDE plugin. The plugin cannot run headless,
/// so this tests at the seam: H builds tests\autotest\fixtures\lintbudget\LintBudgetHarness.dpr with dcc64 and runs it (LintChildTimeoutMs: a platform
/// library index gets 16000 ms, a project index and '' 8000 ms as positive control, case and folder-name edge cases, library = twice project); S1 / S1b the
/// plugin's live runner passes LintChildTimeoutMs(...) to its lint run and declares no CLiveLintTimeoutMs of its own; S2 / S2b the LSP server asks
/// LintChildTimeoutMs and declares no LSP_FULL_RULES_(LIBRARY_)TIMEOUT_MS literal; S3 / S3b both packages list DRagLint.Core.LintBudget.</summary>
/// <remarks>16 checks of the runner (H build, 7 harness cases, all-cases-ran, exit code, S1, S1b, S2, S2b, S3, S3b) -> 16 tests, conditions as the runner's:
/// the build is BUILD_EXITCODE=0 without an 'Error:' in the log of the same bat (dcc64 -CC, output and dcu in a scratch folder), the harness lines
/// `PASS &lt;case&gt;` / `FAIL &lt;case&gt;` become one check each (a case that never printed never ran -> that test fails). No engine is run. Not thread-safe.
/// Category v170btestconvt.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_library_timeout_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170btestconvt')]
  TDLV170tPluginLibraryTimeoutGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds and runs the harness, reads the sources, records every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V170tTimeoutCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  CASE_PREFIX_LEN = 5;   // length of 'PASS ' / 'FAIL '
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';   // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-18 TESTCONVT: the runner's own default (-Rsvars) and the same constant as TC4Fx; the RAD Studio 37.0 install is fixed on the battery machine
  EXPECTED = 7;
  ID_BUILD = 'H   LintBudgetHarness.dpr builds (Win64)';
  ID_ALL = 'H   all 7 cases ran and passed';
  ID_EXIT = 'H   harness exit code 0';
  CASES: array[0..6] of string = ('project index -> 8000 ms', 'no owning index -> 8000 ms', 'platform library index -> 16000 ms',
    'library test is case-insensitive -> 16000 ms', 'only the FILE name counts, not a library-* folder -> 8000 ms',
    'a name merely containing library- -> 8000 ms', 'library budget is twice the project budget');
  ID_S1 = 'S1  live runner: the lint run is given LintChildTimeoutMs(...)';
  ID_S1B = 'S1b live runner: no private CLiveLintTimeoutMs budget left';
  ID_S2 = 'S2  LSP server: the --full-rules budget comes from LintChildTimeoutMs';
  ID_S2B = 'S2b LSP server: no budget literal of its own';
  ID_S3 = 'S3  drag-lint.dpr lists DRagLint.Core.LintBudget';
  ID_S3B = 'S3b dclDragLintWizard.dpk contains DRagLint.Core.LintBudget';

/// <summary>A source file of the repo as text.</summary>
function Src(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel));
end;

procedure TDLV170tPluginLibraryTimeoutGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('v170t-libtimeout');
  try
    var Bat: string:= TPath.Combine(Work, 'build_harness.bat');
    TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + TDLPaths.Repo('tests\autotest\fixtures\lintbudget') + '"'#13#10 +
      'dcc64 -CC -E"' + Work + '" -N0"' + Work + '" LintBudgetHarness.dpr'#13#10'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
    var Log: string:= TDLProcess.Run('cmd.exe', ['/c', Bat], Work).StdOut;
    var BuildOk: Boolean:= C4Rx(Log, 'BUILD_EXITCODE=0') and not C4Rx(Log, 'Error:');
    FRec.Add(ID_BUILD, BuildOk, Log);
    var ExeH: string:= TPath.Combine(Work, 'LintBudgetHarness.exe');
    if BuildOk and TFile.Exists(ExeH) then
    begin
      var R: TDLProcResult:= TDLProcess.Run(ExeH, [], Work);
      var Lines: TArray<string>:= R.Both.Replace(#13#10, #10).Split([#10]);
      var Pass: Integer:= 0;
      for var L: string in Lines do
        if L.StartsWith('PASS ', True) then
        begin
          Inc(Pass);
          FRec.Add('H   ' + L.Substring(CASE_PREFIX_LEN), True);
        end
        else if L.StartsWith('FAIL ', True) then
          FRec.Add('H   ' + L.Substring(CASE_PREFIX_LEN), False, L);
      FRec.Add(ID_ALL, Pass = EXPECTED, 'got ' + IntToStr(Pass));
      FRec.Add(ID_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
  var Live: string:= Src('src\delphi-plugin\DragLint.Plugin.LiveDiagnostics.pas');
  var Srv: string:= Src('src\lsp\DRagLint.LSP.Server.pas');
  var Dpr: string:= Src('src\cli\drag-lint.dpr');
  var Dpk: string:= Src('src\delphi-plugin\dclDragLintWizard.dpk');
  FRec.Add(ID_S1, C4Rx(Live, 'RunCaptureStdoutCancellable\(Cmd, Output, LintChildTimeoutMs\('));
  FRec.Add(ID_S1B, not C4Rx(Live, 'CLiveLintTimeoutMs\s*='));
  FRec.Add(ID_S2, C4Rx(Srv, 'LintChildTimeoutMs\('));
  FRec.Add(ID_S2B, not C4Rx(Srv, 'LSP_FULL_RULES_(LIBRARY_)?TIMEOUT_MS\s*='));
  FRec.Add(ID_S3, C4Rx(Dpr, 'DRagLint\.Core\.LintBudget in'));
  FRec.Add(ID_S3B, C4Rx(Dpk, 'DRagLint\.Core\.LintBudget in'));
end;

procedure TDLV170tPluginLibraryTimeoutGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tPluginLibraryTimeoutGuardTest.T1V170tTimeoutCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>All ids of the runner, in its order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [ID_BUILD];
  for var C: string in CASES do
    Result:= Result + ['H   ' + C];
  Result:= Result + [ID_ALL, ID_EXIT, ID_S1, ID_S1B, ID_S2, ID_S2B, ID_S3, ID_S3B];
end;

initialization
  TC4Registry.Add('T1V170tTimeoutCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLV170tPluginLibraryTimeoutGuardTest);

end.
