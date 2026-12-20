unit DLT.T2a1.AskNoGraphviz;

/// <summary>`ask who-writes` with DRAGLINT_DOT naming a missing Graphviz `dot.exe` exits 2, names DRAGLINT_DOT and the
/// file on stderr, prints no answer and writes no bundle; with a real dot.exe it answers (positive control).</summary>
/// <remarks>Twin of tests\autotest\run_ask_no_graphviz.ps1 (6 checks -> 6 tests, same expectations; fixture
/// tests\fixtures\compare-verb). Both the index run and the ask runs SPAWN the engine (as the runner does; a stub engine leaves no DB, so FixtureIndexed is red there as in the runner), the ask runs with DRAGLINT_ASK_REPORT / DRAGLINT_DOT set in this process.
/// Without Graphviz (DLT.DotExe lookup) the positive-control test passes with a
/// 'SKIP' message (named in TWINNED.txt, SKIP-ONLY); the old runner FAILED in that case. Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_ask_no_graphviz.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AskNoGraphvizTest = class
  strict private
    FWork: string;
    FProj: string;
    FDb: string;
    FIndexed: Boolean;
    FDotOk: Boolean;
    FOkExit: Integer;
    FOkOut, FOkErr: string;
    FBadExit: Integer;
    FBadOut, FBadErr: string;
    FBadFiles: Integer;
    procedure RunAsk(const pDotEnv, pOutRoot: string; out pExit: Integer; out pOut, pErr: string);
  public
    /// <summary>Stages the compare-verb fixture, indexes it and runs ask twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>POSITIVE CONTROL a real dot.exe answers, exit 0.</summary>
    [Test] procedure PositiveControlRealDotAnswers;
    /// <summary>missing dot: exit 2 (setup).</summary>
    [Test] procedure MissingDotExit2;
    /// <summary>missing dot: stderr names DRAGLINT_DOT and the file.</summary>
    [Test] procedure MissingDotStderrNamesVariable;
    /// <summary>missing dot: no answer on stdout.</summary>
    [Test] procedure MissingDotNoAnswer;
    /// <summary>missing dot: no bundle written.</summary>
    [Test] procedure MissingDotNoBundle;
  end;

implementation

uses
  System.SysUtils,
  DLT.DotExe,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir;

const
  ASK_TIMEOUT_MS = 180000;

procedure TDLT2a1AskNoGraphvizTest.RunAsk(const pDotEnv, pOutRoot: string; out pExit: Integer; out pOut, pErr: string);
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE)');
  var OldReport: string:= GetEnvironmentVariable('DRAGLINT_ASK_REPORT');
  var OldDot: string:= GetEnvironmentVariable('DRAGLINT_DOT');
  SetEnvironmentVariable('DRAGLINT_ASK_REPORT', PChar(TPath.Combine(FWork, 'no-such-Ask-Report.ps1')));  // no PowerShell fallback may answer
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(pDotEnv));
  try
    var R: TDLProcResult:= TDLProcess.Run(Exe, ['ask', 'who-writes', '--target', 'Unit1.TFoo.FName', '--project', FProj, '--db', FDb, '--plain',
      '--out-root', pOutRoot], FWork, ASK_TIMEOUT_MS);
    pExit:= R.ExitCode;
    pOut:= R.StdOut;
    pErr:= R.StdErr;
  finally
    SetEnvironmentVariable('DRAGLINT_ASK_REPORT', (if OldReport = '' then nil else PChar(OldReport)));
    SetEnvironmentVariable('DRAGLINT_DOT', (if OldDot = '' then nil else PChar(OldDot)));
  end;
end;

procedure TDLT2a1AskNoGraphvizTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1asknodot');
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\compare-verb')) do
    TDLWorkDir.CopyInto(F, FWork);
  FProj:= TPath.Combine(FWork, 'Cmp.dproj');
  FDb:= TPath.Combine(FWork, 'cmp.sqlite');
  if TDLPaths.EngineExe <> '' then  // the runner indexes with the SAME spawned engine, so a stub engine leaves no DB (red there, red here)
    TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', FProj, '--db', FDb], FWork, ASK_TIMEOUT_MS);
  FIndexed:= TFile.Exists(FDb);
  FDotOk:= DotExe <> '';
  FOkExit:= -1;
  if FDotOk then
    RunAsk(DotExe, TPath.Combine(FWork, 'ok'), FOkExit, FOkOut, FOkErr);
  RunAsk(TPath.Combine(FWork, 'nope\dot.exe'), TPath.Combine(FWork, 'bad'), FBadExit, FBadOut, FBadErr);
  FBadFiles:= 0;
  if TDirectory.Exists(TPath.Combine(FWork, 'bad')) then
    FBadFiles:= Length(TDirectory.GetFiles(TPath.Combine(FWork, 'bad'), '*', TSearchOption.soAllDirectories));
end;

procedure TDLT2a1AskNoGraphvizTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AskNoGraphvizTest.FixtureIndexed;
begin
  Assert.IsTrue(FIndexed, 'fixture indexed');
end;

procedure TDLT2a1AskNoGraphvizTest.PositiveControlRealDotAnswers;
begin
  if not FDotOk then
    Assert.Pass('SKIP ' + DotSkipReason + ' : positive control cannot run');
  Assert.IsTrue((FOkExit = 0) and TRegEx.IsMatch(FOkOut, '(?m)^COMMAND who-writes '), 'POSITIVE CONTROL: a real dot.exe answers, exit 0; exit=' + IntToStr(FOkExit) + ' err=' + FOkErr);
end;

procedure TDLT2a1AskNoGraphvizTest.MissingDotExit2;
begin
  Assert.AreEqual(2, FBadExit, 'missing dot: exit 2 (setup)');
end;

procedure TDLT2a1AskNoGraphvizTest.MissingDotStderrNamesVariable;
begin
  Assert.IsTrue(FBadErr.Contains('Graphviz dot not found') and FBadErr.Contains('DRAGLINT_DOT') and FBadErr.Contains('nope'), 'missing dot: stderr names DRAGLINT_DOT and the file: ' + FBadErr);
end;

procedure TDLT2a1AskNoGraphvizTest.MissingDotNoAnswer;
begin
  Assert.IsFalse(FBadOut.Contains('COMMAND who-writes'), 'missing dot: no answer on stdout');
end;

procedure TDLT2a1AskNoGraphvizTest.MissingDotNoBundle;
begin
  Assert.AreEqual<Integer>(0, FBadFiles, 'missing dot: no bundle written (an empty --out-root folder is tolerated)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AskNoGraphvizTest);

end.
