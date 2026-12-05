unit DLT.Hyg.Progress;

/// <summary>Pins DLT.Progress (PLAN-dltester-temp-hygiene-and-progress section 3): the
/// progress JSON and its ETA, the atomic rewrite, the pipe's `status` and `stop`, and the
/// `--status` client reporting nothing for a tester that is not running.</summary>
/// <remarks>Replaces no PowerShell runner (harness self-test, DTEST-HYG 1.66). Category hyg.
/// The pipe tests serve a PRIVATE pipe name, never the tester's own \\.\pipe\dltester-&lt;pid&gt;.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DLT.Progress contract tests.</summary>
  [TestFixture]
  [Category('hyg')]
  THygProgressTests = class
  public
    /// <summary>Every plan field is present; done/pass/fail/skip count; ETA = mean x left.</summary>
    [Test] procedure JsonCountsAndEta;
    /// <summary>Before any test ended the ETA is -1 and current names the running test.</summary>
    [Test] procedure EtaUnknownBeforeFirstTest;
    /// <summary>WriteAtomic leaves the JSON and no .tmp beside it; a second write replaces it.</summary>
    [Test] procedure WriteAtomicReplacesWithoutTmp;
    /// <summary>The pipe answers `status` with the live progress JSON.</summary>
    [Test] procedure PipeAnswersStatus;
    /// <summary>The pipe's `stop` is accepted and sets StopRequested (positive control: not set before).</summary>
    [Test] procedure PipeStopSetsStopRequested;
    /// <summary>--status for a pid no tester holds prints running=0 and exits 1.</summary>
    [Test] procedure StatusForDeadPidReportsNothing;
    /// <summary>--status with no pid over a base holding only a dead run's progress.json reports nothing.</summary>
    [Test] procedure StatusScanSkipsDeadRuns;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Temp,
  DLT.Progress;

const
  TOTAL = 10;
  MS_A = 100;
  MS_B = 300;
  ETA_EXPECTED = 1600; { mean 200 ms x 8 tests left }
  ASK_MS = 3000;
  GONE_ASK_MS = 300;
  HIGH_PID = $7FFFFFF0;
  PID_STEP = 4;
  OUT_FAIL = 1;

function DeadPid: Cardinal;
begin
  Result:= HIGH_PID;
  while TDLTemp.PidAlive(Result) do Dec(Result, PID_STEP);
end;

function Parse(const pJson: string): TJSONObject;
begin
  Result:= TJSONObject.ParseJSONValue(pJson) as TJSONObject;
  Assert.IsNotNull(Result, 'JSON object: ' + pJson);
end;

procedure THygProgressTests.JsonCountsAndEta;
begin
  var P: TDLProgress:= TDLProgress.Create('run1', 'T.exe');
  try
    P.SetTotal(TOTAL);
    P.BeginTest('U.TFix.A');
    P.EndTest(0, MS_A);
    P.BeginTest('U.TFix.B');
    P.EndTest(OUT_FAIL, MS_B);
    P.BeginTest('U.TFix.C');
    var O: TJSONObject:= Parse(P.ToJson);
    try
      for var F: string in ['runId', 'pid', 'exe', 'started', 'state', 'total', 'done', 'pass', 'fail', 'skip',
        'current', 'elapsedMs', 'etaMs'] do
        Assert.IsNotNull(O.Values[F], 'field ' + F);
      Assert.AreEqual(TOTAL, O.GetValue<Integer>('total'));
      Assert.AreEqual(2, O.GetValue<Integer>('done'));
      Assert.AreEqual(1, O.GetValue<Integer>('pass'));
      Assert.AreEqual(1, O.GetValue<Integer>('fail'));
      Assert.AreEqual(0, O.GetValue<Integer>('skip'));
      Assert.AreEqual('U.TFix.C', O.GetValue<string>('current'));
      Assert.AreEqual(ETA_EXPECTED, O.GetValue<Integer>('etaMs'), 'ETA from the mean ms so far');
      Assert.AreEqual(Integer(GetCurrentProcessId), O.GetValue<Integer>('pid'));
    finally
      O.Free;
    end;
  finally
    P.Free;
  end;
end;

procedure THygProgressTests.EtaUnknownBeforeFirstTest;
begin
  var P: TDLProgress:= TDLProgress.Create('run1', 'T.exe');
  try
    P.SetTotal(TOTAL);
    P.BeginTest('U.TFix.First');
    var O: TJSONObject:= Parse(P.ToJson);
    try
      Assert.AreEqual(-1, O.GetValue<Integer>('etaMs'));
      Assert.AreEqual('U.TFix.First', O.GetValue<string>('current'));
      Assert.AreEqual('running', O.GetValue<string>('state'));
    finally
      O.Free;
    end;
  finally
    P.Free;
  end;
end;

procedure THygProgressTests.WriteAtomicReplacesWithoutTmp;
begin
  var Path: string:= TPath.Combine(TDLTemp.NewTestDir('HygProgress', 'atomic'), 'progress.json');
  var P: TDLProgress:= TDLProgress.Create('run1', 'T.exe');
  try
    P.SetTotal(TOTAL);
    P.WriteAtomic(Path);
    P.EndTest(0, MS_A);
    P.WriteAtomic(Path);
    Assert.IsFalse(TFile.Exists(Path + '.tmp'), 'no .tmp left');
    var O: TJSONObject:= Parse(TFile.ReadAllText(Path));
    try
      Assert.AreEqual(1, O.GetValue<Integer>('done'), 'the second write replaced the first');
    finally
      O.Free;
    end;
  finally
    P.Free;
  end;
end;

procedure THygProgressTests.PipeAnswersStatus;
var
  Answer: string;
begin
  var P: TDLProgress:= TDLProgress.Create('run-pipe', 'T.exe');
  try
    P.SetTotal(TOTAL);
    P.BeginTest('U.TFix.Live');
    var S: TDLStatusServer:= TDLStatusServer.Create(P, '\\.\pipe\dltester-hyg-' + TGUID.NewGuid.ToString);
    try
      Assert.IsTrue(TDLStatusClient.Ask(S.PipeName, 'status', ASK_MS, Answer), 'server answered');
      var O: TJSONObject:= Parse(Answer);
      try
        Assert.AreEqual('run-pipe', O.GetValue<string>('runId'));
        Assert.AreEqual('U.TFix.Live', O.GetValue<string>('current'));
        Assert.AreEqual(TOTAL, O.GetValue<Integer>('total'));
      finally
        O.Free;
      end;
    finally
      S.Free;
    end;
    Assert.IsFalse(TDLStatusClient.Ask(S.PipeName, 'status', GONE_ASK_MS, Answer), 'no answer once freed');
  finally
    P.Free;
  end;
end;

procedure THygProgressTests.PipeStopSetsStopRequested;
var
  Answer: string;
begin
  var P: TDLProgress:= TDLProgress.Create('run-stop', 'T.exe');
  try
    var S: TDLStatusServer:= TDLStatusServer.Create(P, '\\.\pipe\dltester-hyg-' + TGUID.NewGuid.ToString);
    try
      Assert.IsFalse(P.StopRequested, 'positive control: no stop before the request');
      Assert.IsTrue(TDLStatusClient.Ask(S.PipeName, 'stop', ASK_MS, Answer), 'server answered');
      Assert.AreEqual('{"stop":"accepted"}', Answer);
      Assert.IsTrue(P.StopRequested, 'stop flag set');
      Assert.Contains(P.ToJson, '"state":"stopping"', 'state says stopping');
    finally
      S.Free;
    end;
  finally
    P.Free;
  end;
end;

procedure THygProgressTests.StatusForDeadPidReportsNothing;
begin
  Assert.AreEqual(1, TDLStatusClient.RunStatusCli(TDLTemp.NewTestDir('HygProgress', 'deadpid'), DeadPid), 'exit 1 = nothing running');
end;

procedure THygProgressTests.StatusScanSkipsDeadRuns;
begin
  var Base: string:= TDLTemp.NewTestDir('HygProgress', 'scan');
  var Dead: string:= TPath.Combine(Base, '20261201-000000-' + IntToStr(DeadPid));
  TDirectory.CreateDirectory(Dead);
  TFile.WriteAllText(TPath.Combine(Dead, 'progress.json'), '{"state":"running"}');
  Assert.AreEqual(1, TDLStatusClient.RunStatusCli(Base, 0), 'a dead run is not running');
end;

initialization
  TDUnitX.RegisterTestFixture(THygProgressTests);

end.
