unit DLT.V320tests.Partial;

/// <summary>A run of a few areas: what its tests start is found in their sources and built, and the check P4 is skipped there, not red.</summary>
/// <remarks>Category v320tests. The build of the LSP stub runs the real compiler on a copy of its source.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>DLB.Prepare.NeededBy, the run verb and P4.</summary>
  [TestFixture]
  [Category('v320tests')]
  TDLTV320PartialRunTest = class
  strict private
    FDir: string;
    function Plan(const pArgs: TArray<string>): string;
    function RunP4(const pEvidence: string): TDLProcResult;
  public
    /// <summary>A scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Hands it back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Of a planted tree: the program a folder names is found, also when a common unit beside the tests names it. CONTROL: an area that names none,
    /// and a folder that does not run, add nothing.</summary>
    [Test] procedure HelpersAreFoundInTheSources;
    /// <summary>The areas that were red for want of a program in the wide runs of 2.19 get that program.</summary>
    /// <param name="pCategory">Area.</param>
    /// <param name="pWanted">The step or file.</param>
    [Test]
    [TestCase('LSP stub', 'v220lsps01,stub')]
    [TestCase('LSP stub through a common unit', 'v250tfquad25,stub')]
    [TestCase('settings program', 'v316threads,drag-lint-config.exe')]
    [TestCase('rule editor', 'v316threads,ConvRulesEditor.exe')]
    [TestCase('data module', 'v240fieldimp24,dl-data-fake.exe')]
    [TestCase('repository tests', 't170l,V164RepoFactsTests.exe')]
    [TestCase('engine of the worktree', 'v290pszero29,deployed')]
    procedure RealAreaGetsItsProgram(const pCategory, pWanted: string);
    /// <summary>The run verb names the programs for --categories, --include and --run. CONTROL: with --skip-prepare, and for an area that starts none, it names nothing.</summary>
    [Test] procedure RunVerbNamesTheHelpers;
    /// <summary>A file that only is compiled for its name: the LSP stub is built from a copy of its source, and a second call builds nothing.</summary>
    [Test] procedure StubIsBuiltOnce;
    /// <summary>P4 in a run of one test: skipped with a reason, although the common results file holds exe-mode lines of other runs. CONTROL: with evidence named
    /// for it P4 judges, and that evidence makes it red.</summary>
    [Test] procedure P4IsSkippedInAPartialRun;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLB.Prepare,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.Temp,
  DLT.WorkDir;

const
  LIMIT_MS = 600_000;
  EXIT_RED = 1;
  EXIT_SKIP = 77;
  P4_TEST = 'DLT.Parity.P4P5Gate.TParityP4P5Tests.P4RepoExeRowsHaveEvidence';
  { a run of one test in exe mode, in the form of DLT.Results }
  RUN_COLS = '2027-01-01T00:00:00'#9'20270101-000000-4242'#9'DLTester1.exe'#9;
  EVIDENCE = RUN_COLS + '-'#9'RUN-START'#9'-'#9'0'#9'total=1 pid=4242 engine=exe'#9'0'#9'0'#13#10 + RUN_COLS + 'x'#9'DLT.X.TFix.TestA'#9'PASS'#9'1'#9#9'1'#9'0'#13#10;

procedure TDLTV320PartialRunTest.Setup;
begin
  FDir:= TDLWorkDir.New('v320partial');
end;

procedure TDLTV320PartialRunTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLTV320PartialRunTest.HelpersAreFoundInTheSources;

  procedure Put(const pFile, pText: string);
  begin
    TDLTemp.EnsureDir(TPath.Combine(FDir, ExtractFileDir(pFile)));
    TFile.WriteAllText(TPath.Combine(FDir, pFile), pText, TEncoding.ASCII);
  end;

  function Needed(const pCategories: TArray<string>; const pRun: string = ''): string;
  begin
    Result:= string.Join(',', TDLBPrepare.NeededBy(FDir, pCategories, pRun));
  end;

begin
  Put('one\DLT.One.pas', '  [Category(''alpha'')]'#13#10'  TAlphaTest = class'#13#10);
  Put('one\DLT.One.Common.pas', 'const STUB = ''LspStubServer.exe''; CFG = ''drag-lint-config.exe'';');
  Put('two\DLT.Two.pas', '  [Category(''beta'')]'#13#10'  TBetaTest = class'#13#10'const M = ''dl-data-fake.exe'';');
  Put('three\DLT.Three.pas', '  [Category(''gamma'')]'#13#10'  TGammaTest = class'#13#10);
  Assert.AreEqual('drag-lint-config.exe,stub', Needed(['alpha']), 'a common unit of the area names them');
  Assert.AreEqual('dl-data-fake.exe,drag-lint-config.exe,stub', Needed(['alpha', 'beta', 'gamma']), 'two areas');
  Assert.AreEqual('dl-data-fake.exe', Needed(nil, 'DLT.Two.TBetaTest.Works'), 'a named test');
  Assert.AreEqual('', Needed(['gamma']), 'control: this area starts no program');
  Assert.AreEqual('', Needed(nil), 'control: nothing runs');
end;

procedure TDLTV320PartialRunTest.RealAreaGetsItsProgram(const pCategory, pWanted: string);
begin
  var Got: TArray<string>:= TDLBPrepare.NeededBy(TDLPaths.Repo('tests\dltester\areas'), [pCategory], '');
  Assert.IsTrue(MatchText(pWanted, Got), pCategory + ' gets: ' + string.Join(', ', Got));
  Assert.IsTrue(MatchText(pWanted, DLB_PREPARE_STEPS) or MatchText(pWanted, DLB_PREPARE_FILES), 'prepare knows it');
end;

{ The line of --plan-only that names the helper programs; nothing is built and no test runs. }
function TDLTV320PartialRunTest.Plan(const pArgs: TArray<string>): string;
const
  MARK = 'PLAN helpers: ';
begin
  var Args: TArray<string>:= ['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--plan-only'];
  var Saved: string:= GetEnvironmentVariable(PREPARED_ENV);
  SetEnvironmentVariable(PREPARED_ENV, nil); { set in a battery }
  var R: TDLProcResult;
  try
    R:= RunDLBattery(Args + pArgs, FDir, LIMIT_MS);
  finally
    SetEnvironmentVariable(PREPARED_ENV, if Saved = '' then nil else PChar(Saved));
  end;
  Assert.AreEqual(0, R.ExitCode, R.Both);
  for var L: string in R.StdOut.Replace(#13, '').Split([#10]) do
    if L.StartsWith(MARK) then Exit(L.Substring(Length(MARK)));
  Assert.Fail('no line of the helper programs; ' + R.Both);
end;

procedure TDLTV320PartialRunTest.RunVerbNamesTheHelpers;
begin
  Assert.Contains(Plan(['--categories', 'v220lsps01']), 'stub');
  Assert.Contains(Plan(['--include', 'v316threads']), 'ConvRulesEditor.exe');
  Assert.Contains(Plan(['--run', 'DLT.V220lsps01.Verb.TDLV220Lsps01VerbTest.T2_RerunIsCached']), 'stub');
  Assert.AreEqual('', Plan(['--categories', 'v220lsps01', '--skip-prepare']), 'control: switched off');
  Assert.AreEqual('', Plan(['--categories', 'v1691reparse']), 'control: this area starts none');
end;

procedure TDLTV320PartialRunTest.StubIsBuiltOnce;
const
  STUB_DIR = 'tests\autotest\fixtures\lspproxy';
begin
  var Src: string:= TDLPaths.Repo(STUB_DIR);
  TDLTemp.EnsureDir(TPath.Combine(FDir, STUB_DIR));
  for var F: string in TDirectory.GetFiles(Src) do TFile.Copy(F, TPath.Combine(FDir, STUB_DIR + '\' + ExtractFileName(F)));
  for var Call: Integer:= 1 to 2 do
  begin
    var R: TDLProcResult:= RunDLBattery(['prepare', '--repo', FDir, '--exe', TDLPaths.EngineExe, '--only', 'stub'], FDir, LIMIT_MS);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.AreEqual(Call = 1, R.Both.Contains('building ' + STUB_DIR), 'built by the first call only; ' + R.Both);
    Assert.IsTrue(TFile.Exists(TPath.Combine(FDir, STUB_DIR + '\Win64\Debug\LspStubServer.exe')), R.Both);
  end;
end;

{ Not RunDLBattery, which clears the name of the evidence file. }
function TDLTV320PartialRunTest.RunP4(const pEvidence: string): TDLProcResult;
const
  NAMES: array[0..2] of string = ('DLTESTER_TEMP', 'DLTESTER_P4_RESULTS', 'DLTESTER_RESULTS');
begin
  var Values: TArray<string>:= [FDir, pEvidence, ''];
  var Saved: TArray<string>:= nil;
  for var I: Integer:= 0 to High(NAMES) do
  begin
    Saved:= Saved + [GetEnvironmentVariable(NAMES[I])];
    SetEnvironmentVariable(PChar(NAMES[I]), if Values[I] = '' then nil else PChar(Values[I]));
  end;
  try
    Result:= TDLProcess.Run(DLBatteryExe, ['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)), '--exe', TDLPaths.EngineExe,
      '--run', P4_TEST], FDir, LIMIT_MS);
  finally
    for var I: Integer:= 0 to High(NAMES) do SetEnvironmentVariable(PChar(NAMES[I]), if Saved[I] = '' then nil else PChar(Saved[I]));
  end;
end;

procedure TDLTV320PartialRunTest.P4IsSkippedInAPartialRun;
begin
  TFile.WriteAllText(TPath.Combine(FDir, 'results.tsv'), EVIDENCE, TEncoding.ASCII); { where every run without a name of its own writes }
  var R: TDLProcResult:= RunP4('');
  Assert.AreEqual(EXIT_SKIP, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'SKIP: P4 judges a whole battery', 'the reason');
  var Named: string:= TPath.Combine(FDir, 'evidence.tsv');
  TFile.WriteAllText(Named, EVIDENCE, TEncoding.ASCII);
  R:= RunP4(Named);
  Assert.AreEqual(EXIT_RED, R.ExitCode, 'control: evidence that somebody names is judged; ' + R.Both);
  Assert.Contains(R.StdOut, 'P4 violation(s)', 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV320PartialRunTest);

end.
