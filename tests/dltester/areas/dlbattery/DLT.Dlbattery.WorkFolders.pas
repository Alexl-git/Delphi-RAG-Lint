unit DLT.Dlbattery.WorkFolders;

/// <summary>What a run of the tests leaves on the disk: nothing of a green area, the work folders of a red one, and nothing in the user temp folder.</summary>
/// <remarks>Real runs of DLBattery.exe over the planted category hygplant and one short green category, with TEMP and DLTESTER_TEMP in a scratch
/// folder. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Folders after a run.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryWorkFoldersTest = class
  strict private
    FDir: string;
    function Run(const pCategories: string; const pPlants: TArray<string>; const pBase: string): TDLProcResult;
    function Folders(const pBelow, pMask: string): TArray<string>;
  public
    /// <summary>A scratch folder with a TEMP and a base of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>A red and a green area in one run: of the red one the folder of its process and that of the red test stay, without the copy of the
    /// engine; of the green area and of the green tests nothing stays. The run names both places.</summary>
    /// <param name="pBase">The folder of the tester's run roots: base = named by DLTESTER_TEMP; tmp\dltester = the default below TEMP, where a
    /// tester that is started by another one (--own-station) must not work inside the folder of the first.</param>
    [Test]
    [TestCase('Named', 'base')]
    [TestCase('Default', 'tmp\dltester')]
    procedure RedAreaStaysGreenAreaGoes(const pBase: string);
    /// <summary>The folders of a red run, that of the run and that of its test, go with the first run that starts 48 hours later, and that run says so.
    /// CONTROL: a run that starts before leaves them.</summary>
    [Test] procedure RedFoldersGoAfterTwoDays;
    /// <summary>CONTROL: the same run without the planted fault leaves no folder at all.</summary>
    [Test] procedure GreenRunLeavesNothing;
    /// <summary>A green test whose folder cannot be deleted (it is the current folder) stays green, and so does the run.</summary>
    [Test] procedure FailedDeleteIsNoRed;
    /// <summary>With TEMP in the user temp folder and no DLTESTER_TEMP the run and the runners it starts work elsewhere. The log folder a battery
    /// names itself gets the marker by which a later run deletes it.</summary>
    [Test] procedure UserTempIsNotUsed;
    /// <summary>A log folder the caller names is his: it gets no marker, so no run deletes it.</summary>
    [Test] procedure NamedLogFolderIsNotMarked;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  LIMIT_MS = 600_000;
  EXIT_RED = 1;
  NAMED_BASE = 'base';
  RED_CATEGORY = 'hygplant';
  GREEN_CATEGORY = 'v1691reparse';
  PLANT_WORK = 'DLTESTER_PLANT_WORK';
  PLANT_RED = 'DLTESTER_PLANT_RED';
  PLANT_HOLD = 'DLTESTER_PLANT_HOLD';
  RUN_MASK = 'dltester-run-*';

procedure TDLTDlbatteryWorkFoldersTest.Setup;
begin
  FDir:= TDLTemp.NewTestDir('DlbFolders', 'run');
  TDLTemp.EnsureDir(TPath.Combine(FDir, 'tmp'));
  TDLTemp.EnsureDir(TPath.Combine(FDir, 'base'));
end;

{ Runs pWork while the variables have these values; '' = the variable is not set. }
procedure WithEnv(const pNames, pValues: TArray<string>; const pWork: TProc);
begin
  var Saved: TArray<string>:= nil;
  for var I: Integer:= 0 to High(pNames) do
  begin
    Saved:= Saved + [GetEnvironmentVariable(pNames[I])];
    SetEnvironmentVariable(PChar(pNames[I]), if pValues[I] = '' then nil else PChar(pValues[I]));
  end;
  try
    pWork();
  finally
    for var I: Integer:= 0 to High(pNames) do SetEnvironmentVariable(PChar(pNames[I]), if Saved[I] = '' then nil else PChar(Saved[I]));
  end;
end;

function TDLTDlbatteryWorkFoldersTest.Run(const pCategories: string; const pPlants: TArray<string>; const pBase: string): TDLProcResult;
var
  Res: TDLProcResult;
begin
  var Names: TArray<string>:= ['TEMP', 'TMP', 'DLTESTER_TEMP', 'DLTESTER_RESULTS', 'DLTESTER_KEEP_TEMP', 'DL_KEEP_WORKDIR'];
  var Values: TArray<string>:= [TPath.Combine(FDir, 'tmp'), TPath.Combine(FDir, 'tmp'), pBase, TPath.Combine(FDir, 'results.tsv'), '', ''];
  for var P: string in pPlants do
  begin
    Names:= Names + [P];
    Values:= Values + ['1'];
  end;
  WithEnv(Names, Values,
    procedure
    begin
      Res:= RunDLBattery(['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)), '--exe', TDLPaths.EngineExe,
        '--categories', pCategories, '--own-station', 'all', '--shard-jobs', '2'], '', LIMIT_MS);
    end);
  Result:= Res;
end;

function TDLTDlbatteryWorkFoldersTest.Folders(const pBelow, pMask: string): TArray<string>;
begin
  Result:= TDirectory.GetDirectories(TPath.Combine(FDir, pBelow), pMask, TSearchOption.soAllDirectories);
end;

procedure TDLTDlbatteryWorkFoldersTest.RedAreaStaysGreenAreaGoes(const pBase: string);
begin
  var R: TDLProcResult:= Run(RED_CATEGORY + ',' + GREEN_CATEGORY, [PLANT_WORK, PLANT_RED], if pBase = NAMED_BASE then TPath.Combine(FDir, pBase) else '');
  Assert.AreEqual(EXIT_RED, R.ExitCode, R.Both);
  Assert.IsMatch('shard=' + GREEN_CATEGORY + ' tests=[1-9]\d* pass=[1-9]\d* fail=0 ', R.StdOut, 'premise: one area is green; ' + R.Both);
  var Runs: TArray<string>:= TDirectory.GetDirectories(TPath.Combine(FDir, 'tmp'), RUN_MASK);
  Assert.AreEqual(1, Integer(Length(Runs)), 'the folder of the red run stays; ' + R.Both);
  Assert.Contains(R.StdOut, Runs[0], 'the run names it');
  var Areas: TArray<string>:= TDirectory.GetDirectories(Runs[0]);
  Assert.AreEqual(1, Integer(Length(Areas)), 'only the folder of the red area, no green one and no copy of the engine: ' + string.Join(' ', Areas));
  Assert.Contains(TFile.ReadAllText(TPath.Combine(Areas[0], 'results.xml')), 'planted', 'it is the one of the red area');
  var Reds: TArray<string>:= Folders(pBase, 'plant-red-*');
  Assert.AreEqual(1, Integer(Length(Reds)), 'the work folder of the red test, although the test dropped it; ' + R.Both);
  Assert.IsTrue(TFile.Exists(TPath.Combine(Reds[0], 'evidence.txt')), 'with its files');
  Assert.Contains(R.StdOut, ExtractFileDir(ExtractFileDir(Reds[0])), 'the run names it');
  Assert.AreEqual(0, Integer(Length(Folders(pBase, 'plant-green-*'))), 'nothing of a green test');
end;

procedure TDLTDlbatteryWorkFoldersTest.RedFoldersGoAfterTwoDays;
const
  A_DAY = 1.0;
  TWO_DAYS = 2.1;
begin
  var Base: string:= TPath.Combine(FDir, NAMED_BASE);
  var R: TDLProcResult:= Run(RED_CATEGORY, [PLANT_WORK, PLANT_RED], Base);
  Assert.AreEqual(EXIT_RED, R.ExitCode, R.Both);
  var Roots: TArray<string>:= TDirectory.GetDirectories(TPath.Combine(FDir, 'tmp'), RUN_MASK) + TDirectory.GetDirectories(Base);
  Assert.AreEqual(2, Integer(Length(Roots)), 'premise: the folder of the run and the one of its tester; ' + string.Join(' ', Roots));
  for var Age: Double in [A_DAY, TWO_DAYS] do
  begin
    for var D: string in Roots do
    begin
      Assert.IsTrue(TFile.Exists(TPath.Combine(D, DLT_KEPT_MARKER)), 'the marker of a red run: ' + D);
      TFile.SetLastWriteTime(TPath.Combine(D, DLT_KEPT_MARKER), Now - Age);
    end;
    R:= Run(RED_CATEGORY, [PLANT_WORK], Base);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    for var D: string in Roots do Assert.AreEqual(Age < TWO_DAYS, TDirectory.Exists(D), Format('%.1f days later: %s; %s', [Age, D, R.Both]));
  end;
  Assert.Contains(R.StdOut, 'deleted 2 folder(s) of red runs', 'the run says so');
end;

procedure TDLTDlbatteryWorkFoldersTest.GreenRunLeavesNothing;
begin
  var R: TDLProcResult:= Run(RED_CATEGORY + ',' + GREEN_CATEGORY, [PLANT_WORK], TPath.Combine(FDir, NAMED_BASE));
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual('', string.Join(' ', Folders('tmp', '*') + Folders('base', '*')), R.Both);
end;

procedure TDLTDlbatteryWorkFoldersTest.FailedDeleteIsNoRed;
begin
  var R: TDLProcResult:= Run(RED_CATEGORY, [PLANT_WORK, PLANT_HOLD], TPath.Combine(FDir, NAMED_BASE));
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsMatch('Slow2.*undeleted: .*plant-green-', TFile.ReadAllText(TPath.Combine(FDir, 'results.tsv')), 'control: the delete did fail, and the result line says so');
end;

{ The folder Windows gives this user for temporary files, whatever TEMP says. }
function UserTemp: string;
begin
  Result:= TPath.Combine(TPath.GetCachePath, 'Temp');
end;

procedure TDLTDlbatteryWorkFoldersTest.UserTempIsNotUsed;
const
  LOGS = '  logs: ';
var
  Res: TDLProcResult;
begin
  var Tree: string:= TPath.Combine(FDir, 'tree');
  TDLTemp.EnsureDir(TPath.Combine(Tree, 'tests\alpha'));
  TFile.WriteAllText(TPath.Combine(Tree, 'tests\alpha\run_temp.ps1'), 'Write-Output "TEMP=$env:TEMP TMP=$env:TMP"'#13#10'exit 0'#13#10, TEncoding.ASCII);
  Assert.IsTrue(TDirectory.Exists(UserTemp), 'premise: ' + UserTemp);
  WithEnv(['TEMP', 'TMP', 'DLTESTER_TEMP', 'DLTESTER_RESULTS'], [UserTemp, UserTemp, '', TPath.Combine(FDir, 'results.tsv')],
    procedure
    begin
      Res:= RunDLBattery(['--repo', Tree, '--tier', 'all', '--skip-prepare', '--heartbeat-min', '0'], Tree, LIMIT_MS);
    end);
  var Logs_: string:= '';
  for var L: string in Res.StdOut.Replace(#13, '').Split([#10]) do
    if L.StartsWith(LOGS) then Logs_:= L.Substring(Length(LOGS)).Trim;
  Assert.IsTrue((Logs_ <> '') and TDirectory.Exists(Logs_), 'premise: the run names its log folder; ' + Res.Both);
  try
    Assert.IsFalse(Logs_.StartsWith(UserTemp, True), 'the log folder is in the user temp folder: ' + Logs_);
    var Runners: TArray<string>:= TDirectory.GetFiles(Logs_, '*run_temp.ps1.log');
    Assert.AreEqual(1, Integer(Length(Runners)), 'premise: one log of the runner');
    var Text: string:= TFile.ReadAllText(Runners[0]);
    Assert.Contains(Text, 'TEMP=', 'premise: the runner ran');
    Assert.DoesNotContain(Text, UserTemp, 'a runner gets another TEMP too');
    Assert.IsTrue(TFile.Exists(TPath.Combine(Logs_, DLT_KEPT_MARKER)), 'the run has ended: a later one may delete its logs; ' + Res.Both);
  finally
    TDLTemp.DeleteTree(Logs_);
  end;
end;

procedure TDLTDlbatteryWorkFoldersTest.NamedLogFolderIsNotMarked;
begin
  var Tree: string:= TPath.Combine(FDir, 'tree');
  TDLTemp.EnsureDir(TPath.Combine(Tree, 'tests\alpha'));
  TFile.WriteAllText(TPath.Combine(Tree, 'tests\alpha\run_ok.ps1'), 'exit 0'#13#10, TEncoding.ASCII);
  var Logs: string:= TPath.Combine(FDir, 'draglint_battery_mine');
  var R: TDLProcResult:= RunDLBattery(['--repo', Tree, '--tier', 'all', '--skip-prepare', '--heartbeat-min', '0', '--log-dir', Logs], Tree, LIMIT_MS);
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(Logs, '*run_ok.ps1.log'))), 'premise: the logs are there; ' + R.Both);
  Assert.IsFalse(TFile.Exists(TPath.Combine(Logs, DLT_KEPT_MARKER)), 'no marker');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryWorkFoldersTest);

end.
