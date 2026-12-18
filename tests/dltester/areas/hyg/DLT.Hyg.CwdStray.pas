unit DLT.Hyg.CwdStray;

/// <summary>DLTester twin of run_cwd_stray_file_guard.ps1: a twin must leave NOTHING behind in the working
/// directory its tester was started from (scratch belongs under the run root). The twins of the retired
/// runners are run by a SPAWNED copy of this tester from a fresh empty directory; any file or folder in
/// that directory afterwards fails the test.</summary>
/// <remarks>POSITIVE CONTROL: the hygplant test PlantedCwdLeak (DLTESTER_PLANT_CWD_LEAK=1) drops a file into
/// its cwd and MUST be flagged; the clean twin run must not be. Category hyg.</remarks>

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
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  CHILD_TIMEOUT_MS = 600000;
  SHOW_CHARS = 600;
  PLANT_VAR = 'DLTESTER_PLANT_CWD_LEAK';
  PLANT_FIXTURE = 'DLT.Hyg.Plant.THygPlantTests';
  TWIN_FIXTURES: array[0..3] of string = (
    'DLT.T4ds6.V1511ResFunctionResultReceiver.TDLT4ds6V1511ResFunctionResultReceiverTest',
    'DLT.T4ds6.V1511ResLibraryReads.TDLT4ds6V1511ResLibraryReadsTest',
    'DLT.T4ds6.V1511ResParenlessLibraryCall.TDLT4ds6V1511ResParenlessLibraryCallTest',
    'DLT.T3s8.V151TxtChars.TDLT3s8V151TxtCharsTest');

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
  SetEnvironmentVariable('DLTESTER_TEMP', PChar(TPath.Combine(pScratch, 'run')));
  SetEnvironmentVariable('DLTESTER_RESULTS', PChar(TPath.Combine(pScratch, 'results.tsv')));
  SetEnvironmentVariable('DLTESTER_ENGINE_EXE', PChar(TDLPaths.EngineExe));
  SetEnvironmentVariable('DLTESTER_ENGINE_MODE', 'exe');
  Result:= TDLProcess.Run(ParamStr(0), Args, pCwd, CHILD_TIMEOUT_MS);
end;

/// <summary>Names of everything in pDir, comma separated ('' = nothing).</summary>
function Strays(const pDir: string): string;
begin
  Result:= '';
  for var P: string in TDirectory.GetFileSystemEntries(pDir) do
    Result:= Result + (if Result = '' then '' else ',') + ExtractFileName(P);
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

initialization
  TDUnitX.RegisterTestFixture(THygCwdStrayTests);

end.
