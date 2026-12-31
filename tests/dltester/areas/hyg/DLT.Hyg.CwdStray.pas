unit DLT.Hyg.CwdStray;

/// <summary>DLTester twin of run_cwd_stray_file_guard.ps1: a twin must leave NOTHING behind in the working
/// directory its tester was started from (scratch belongs under the run root). The twins of the retired
/// runners are run by a SPAWNED copy of this tester from a fresh empty directory; any file or folder in
/// that directory afterwards fails the test.</summary>
/// <remarks>POSITIVE CONTROL: the hygplant test PlantedCwdLeak (DLTESTER_PLANT_CWD_LEAK=1) drops a file into
/// its cwd and MUST be flagged; the clean twin run must not be. Since 2.6 this unit also holds the per-guard checks of
/// run_guard_cwd_hygiene.ps1 (its two PowerShell subjects were retired in 2.1, so the script judged files that no longer
/// existed): their twins run from an empty directory, and the repo root is watched for lint-report-*.txt and a file named
/// 1, the strays a guard that changes to the repo root leaves there. Category hyg.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Stray-file guard for the DLTester twins.</summary>
  [TestFixture]
  [Category('hyg')]
  THygCwdStrayTests = class
  public
    /// <summary>A spawned tester running the planted cwd leak from an empty directory leaves that file behind; the
    /// guard's lister reports it (control: without the plant the same run leaves nothing).</summary>
    [Test] procedure PlantedCwdLeakIsFlagged;
    /// <summary>The twins of run_v1511_RES_function_result_receiver, run_v1511_RES_library_reads,
    /// run_v1511_RES_parenless_library_call and run_v151_TXT_chars, run by a spawned tester from an empty directory,
    /// pass and leave nothing in that directory.</summary>
    [Test] procedure RetiredRunnerTwinsLeaveNoStray;
    /// <summary>The twins of run_lintfix_compilegate and ergonomics\run_pipeline_tests (the subjects of run_guard_cwd_hygiene.ps1),
    /// run by a spawned tester from an empty directory, pass, leave nothing in that directory and no lint-report-*.txt / 1 in the
    /// repo root.</summary>
    [Test] procedure CwdHygieneSubjectsLeaveNoStray;
    /// <summary>Control of the repo-root watch: a new lint-report-*.txt and a new file named 1 are reported, another file and a
    /// lint-report older than the start are not.</summary>
    [Test] procedure RootWatchFlagsPlantedStrays;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  CHILD_TIMEOUT_MS = 600000;
  SHOW_CHARS = 600;
  CHILD_VARS: array[0..3] of string = ('DLTESTER_TEMP', 'DLTESTER_RESULTS', 'DLTESTER_ENGINE_EXE', 'DLTESTER_ENGINE_MODE');
  PLANT_VAR = 'DLTESTER_PLANT_CWD_LEAK';
  PLANT_FIXTURE = 'DLT.Hyg.Plant.THygPlantTests';
  TWIN_FIXTURES: array[0..3] of string = (
    'DLT.T4ds6.V1511ResFunctionResultReceiver.TDLT4ds6V1511ResFunctionResultReceiverTest',
    'DLT.T4ds6.V1511ResLibraryReads.TDLT4ds6V1511ResLibraryReadsTest',
    'DLT.T4ds6.V1511ResParenlessLibraryCall.TDLT4ds6V1511ResParenlessLibraryCallTest',
    'DLT.T3s8.V151TxtChars.TDLT3s8V151TxtCharsTest');
  CWD_HYGIENE_FIXTURES: array[0..1] of string = (
    'DLT.T4e7.LintfixCompilegate.TDLT4e7LintfixCompilegateTest',
    'DLT.T5bs1.PipelineTests.TDLT5bs1PipelineTestsTest');

/// <summary>Runs this tester again for the given fixtures with pCwd as its current directory; its run root,
/// results file and XML go to a separate scratch folder so only a real stray can appear in pCwd.</summary>
/// <param name="pFixtures">DUnitX fixture names for --run.</param>
/// <param name="pCwd">Existing empty directory.</param>
/// <param name="pScratch">Existing directory for the child's own files.</param>
function RunChild(const pFixtures: array of string; const pCwd, pScratch: string): TDLProcResult;
begin
  var Args: TArray<string>:= ['--exitbehavior:Continue', '--xml:' + TPath.Combine(pScratch, 'child.xml')];
  for var F: string in pFixtures do
    Args:= Args + ['--run:' + F];
  var Values: TArray<string>:= [TPath.Combine(pScratch, 'run'), TPath.Combine(pScratch, 'results.tsv'), TDLPaths.EngineExe, 'exe'];
  var Saved: TArray<string>:= nil;
  for var Name: string in CHILD_VARS do Saved:= Saved + [GetEnvironmentVariable(Name)];
  try
    for var I: Integer:= 0 to High(CHILD_VARS) do SetEnvironmentVariable(PChar(CHILD_VARS[I]), PChar(Values[I]));
    Result:= TDLProcess.Run(ParamStr(0), Args, pCwd, CHILD_TIMEOUT_MS);
  finally
    for var I: Integer:= 0 to High(CHILD_VARS) do SetEnvironmentVariable(PChar(CHILD_VARS[I]), if Saved[I] = '' then nil else PChar(Saved[I]));
  end;
end;

/// <summary>Names of everything in pDir, comma separated ('' = nothing).</summary>
function Strays(const pDir: string): string;
begin
  Result:= '';
  for var P: string in TDirectory.GetFileSystemEntries(pDir) do
    Result:= Result + (if Result = '' then '' else ',') + ExtractFileName(P);
end;

/// <summary>Names of the lint-report-*.txt files and of a file named 1 in pDir written at or after pSinceUtc, comma separated.</summary>
/// <param name="pDir">The folder to watch (not its subfolders).</param>
/// <param name="pSinceUtc">Start of the watched run, UTC.</param>
/// <returns>The names; '' when there is no stray.</returns>
function RootStrays(const pDir: string; pSinceUtc: TDateTime): string;
begin
  var Names: TArray<string>:= [];
  for var P: string in TDirectory.GetFiles(pDir) do
  begin
    var Name: string:= ExtractFileName(P);
    if ((Name = '1') or TPath.MatchesPattern(Name, 'lint-report-*.txt', False)) and (TFile.GetLastWriteTimeUtc(P) >= pSinceUtc) then
      Names:= Names + [Name];
  end;
  Result:= string.Join(',', Names);
end;

procedure THygCwdStrayTests.PlantedCwdLeakIsFlagged;
begin
  var Saved: string:= GetEnvironmentVariable(PLANT_VAR);
  try
    var Cwd: string:= TDLTemp.NewTestDir('HygCwd', 'ctl-dirty');
    SetEnvironmentVariable(PLANT_VAR, '1');
    var R: TDLProcResult:= RunChild([PLANT_FIXTURE + '.PlantedCwdLeak'], Cwd, TDLTemp.NewTestDir('HygCwd', 'ctl-dirty-s'));
    Assert.IsTrue(Strays(Cwd).Contains('dltester-plant-cwd-leak'), 'CONTROL: the planted file is flagged; ' + R.Both);
    Cwd:= TDLTemp.NewTestDir('HygCwd', 'ctl-clean');
    SetEnvironmentVariable(PLANT_VAR, nil);
    R:= RunChild([PLANT_FIXTURE + '.PlantedCwdLeak'], Cwd, TDLTemp.NewTestDir('HygCwd', 'ctl-clean-s'));
    Assert.AreEqual('', Strays(Cwd), 'CONTROL: the plant switched off leaves nothing; ' + R.Both);
  finally
    SetEnvironmentVariable(PLANT_VAR, if Saved = '' then nil else PChar(Saved));
  end;
end;

procedure THygCwdStrayTests.RetiredRunnerTwinsLeaveNoStray;
begin
  var Cwd: string:= TDLTemp.NewTestDir('HygCwd', 'twins');
  var R: TDLProcResult:= RunChild(TWIN_FIXTURES, Cwd, TDLTemp.NewTestDir('HygCwd', 'twins-s'));
  Assert.AreEqual(0, R.ExitCode, 'the twins pass in the child; ' + Copy(R.Both, 1, SHOW_CHARS));
  Assert.AreEqual('', Strays(Cwd), 'a twin left files in its start directory (scratch belongs under the run root)');
end;

procedure THygCwdStrayTests.CwdHygieneSubjectsLeaveNoStray;
begin
  var Cwd: string:= TDLTemp.NewTestDir('HygCwd', 'subjects');
  var Start: TDateTime:= TTimeZone.Local.ToUniversalTime(Now);
  var R: TDLProcResult:= RunChild(CWD_HYGIENE_FIXTURES, Cwd, TDLTemp.NewTestDir('HygCwd', 'subjects-s'));
  Assert.AreEqual(0, R.ExitCode, 'the twins pass in the child; ' + Copy(R.Both, 1, SHOW_CHARS));
  Assert.AreEqual('', Strays(Cwd), 'a twin left files in its start directory (scratch belongs under the run root)');
  Assert.AreEqual('', RootStrays(TDLPaths.RepoRoot, Start), 'a stray was written into the repo root during the run');
end;

procedure THygCwdStrayTests.RootWatchFlagsPlantedStrays;
begin
  var Dir: string:= TDLTemp.NewTestDir('HygCwd', 'root-watch');
  var Start: TDateTime:= IncMinute(TTimeZone.Local.ToUniversalTime(Now), -1);
  for var Name: string in ['1', 'lint-report-20260102.txt', 'lint-report-20260101.txt', 'notes.txt'] do
    TFile.WriteAllText(TPath.Combine(Dir, Name), 'planted');
  TFile.SetLastWriteTimeUtc(TPath.Combine(Dir, 'lint-report-20260101.txt'), IncHour(Start, -1));
  Assert.AreEqual('1,lint-report-20260102.txt', RootStrays(Dir, Start));
end;

initialization
  TDUnitX.RegisterTestFixture(THygCwdStrayTests);

end.
