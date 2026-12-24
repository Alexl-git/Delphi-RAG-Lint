unit DLT.Ps2508.HygProgress;

/// <summary>Twin of run_v166_DTEST_HYG_progress.ps1 (1.66 DTEST-HYG, plan section 4 "Progress"): `--status` during a run of the hygplant category returns done &lt; total and a live current test, after the run it reports nothing running, and the pipe's `stop` ends a run with exit 4, a RUN-END line saying exit=4 and its run root deleted.</summary>
/// <remarks>Same checks as the runner, one test each (8) plus the runner's final PASS line. The run is a CHILD of this very exe, sandboxed (DLT.Ps2508.Sandbox) with DLTESTER_HYG_SLOW_MS (default 1500 ms, the runner's -SlowMs) so it lives long enough to be asked; one bounded wait per step (progress.json with a current test, exit). Positive controls as in the runner: the running-checker over the AFTER-run answer must report a problem, and the run nobody stopped must not exit 4. The child never runs a ps2508 test (own category). Category ps2508.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_DTEST_HYG_progress.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@0460 -- REVIEWED 2026-12-23 PS25-08: the DLTester TC4Rec twin pattern: SetupFixture records every check once, each DUnitX case only asserts its recorded verdict
  [Category('ps2508')]
  TDLPs2508HygProgressTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both sandboxed child runs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2508HygProgressCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Progress,
  DLT.Ps2508.Sandbox;

type
  /// <summary>One `--status` answer: exit code and the non-empty stdout lines.</summary>
  TStatusAnswer = record
    Exit: Integer;
    Lines: TArray<string>;
    function Joined(const pSep: string): string;
  end;

const
  ID_DURING = 'status --pid during the run: done < total, live current test';
  ID_SCAN = 'status (scan, no pid) during the run finds it';
  ID_AFTER = 'status after the run reports nothing running';
  ID_AFTER_SCAN = 'status scan after the run reports nothing running';
  ID_CTRL_CHECKER = 'control: the running-checker over the after-run answer is RED';
  ID_CTRL_EXIT = 'control: the run nobody stopped exits 0, not 4';
  ID_STOP_ANSWER = 'pipe stop answered {"stop":"accepted"}';
  ID_STOP_RUN = 'stop: exit 4, RUN-END exit=4 after fewer than all tests, temp cleaned';
  ID_PASS = 'PASS (8 checks, 2 positive controls RED/GREEN as required)';
  ENV_SLOW_MS = 'DL_PS2508_SLOW_MS';
  DEFAULT_SLOW_MS = 1500;
  TESTER_ARGS: array[0..1] of string = ('--include:hygplant', '--exitbehavior:Continue');
  STATUS_TIMEOUT_MS = 60000;
  RUN_TIMEOUT_MS = 120000;
  STOP_TIMEOUT_MS = 60000;
  PROGRESS_WAIT_MS = 30000;
  POLL_MS = 200;
  PIPE_WAIT_MS = 5000;
  EXIT_STOPPED = 4;
  EXIT_NONE_RUNNING = 1;
  HYGPLANT_TESTS = 5;
  COL_TEST = 4;
  COL_MESSAGE = 7;
  TAB = #9;

function TStatusAnswer.Joined(const pSep: string): string;
begin
  Result:= string.Join(pSep, Lines);
end;

function SplitLines(const pText: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var S: string in pText.Split([#10]) do
    begin
      var T: string:= S.TrimRight([#13]);
      if T <> '' then
        L.Add(T);
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>The runner's Invoke-Status: `--status [--pid N]` with the sandbox's DLTESTER_TEMP.</summary>
/// <param name="pSb">The sandbox.</param>
/// <param name="pPid">Tester pid; 0 = scan without --pid.</param>
/// <returns>Exit code and stdout lines.</returns>
function InvokeStatus(pSb: TPs2508Sandbox; pPid: Cardinal): TStatusAnswer;
begin
  var R: TDLProcResult;
  if pPid <> 0 then
    R:= pSb.Run(['--status', '--pid', IntToStr(pPid)], [], STATUS_TIMEOUT_MS)
  else
    R:= pSb.Run(['--status'], [], STATUS_TIMEOUT_MS);
  Result.Exit:= R.ExitCode;
  Result.Lines:= SplitLines(R.StdOut);
end;

/// <summary>The runner's Test-Running: problems with a status answer that should describe a LIVE run of pid pPid.</summary>
/// <param name="pStatus">The answer.</param>
/// <param name="pPid">The tester pid.</param>
/// <returns>The problems; empty = the answer describes a live run.</returns>
function TestRunning(const pStatus: TStatusAnswer; pPid: Cardinal): TArray<string>;
begin
  var Pr: TList<string>:= TList<string>.Create;
  try
    if pStatus.Exit <> 0 then
      Pr.Add(Format('--status exit %d (want 0)', [pStatus.Exit]));
    var J: TJSONObject:= nil;
    var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
    try
      for var Line: string in pStatus.Lines do
      begin
        var V: TJSONValue:= TJSONObject.ParseJSONValue(Line);
        if not Assigned(V) then
          Continue;
        Keep.Add(V);
        if (V is TJSONObject) and (TJSONObject(V).GetValue<Int64>('pid', -1) = pPid) then
          J:= TJSONObject(V);
      end;
      if Assigned(J) then
      begin
        var Done: Int64:= J.GetValue<Int64>('done', 0);
        var Total: Int64:= J.GetValue<Int64>('total', 0);
        if not (Done < Total) then
          Pr.Add(Format('done=%d not < total=%d', [Done, Total]));
        if J.GetValue<string>('current', '') = '' then
          Pr.Add('current test empty');
        if J.GetValue<string>('state', '') <> 'running' then
          Pr.Add('state=' + J.GetValue<string>('state', ''));
      end
      else
        Pr.Add(Format('no JSON line for pid %d in: %s', [pPid, pStatus.Joined(' | ')]));
    finally
      Keep.Free;
    end;
    Result:= Pr.ToArray;
  finally
    Pr.Free;
  end;
end;

/// <summary>The current test named by one progress.json.</summary>
/// <param name="pFile">The progress.json path.</param>
/// <returns>The current test; '' when there is none, the file is not JSON, or the read lost the race with the child's atomic rewrite (open / not found / IO error: the caller polls again, as the runner's -ErrorAction SilentlyContinue).</returns>
function CurrentOf(const pFile: string): string;
begin
  Result:= '';
  try
    var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pFile));
    if Assigned(V) then
      try
        Result:= V.GetValue<string>('current', '');
      finally
        V.Free;
      end;
  except
    on EFOpenError do
      Result:= '';
    on EFileNotFoundException do
      Result:= '';
    on EInOutError do
      Result:= '';
  end;
end;

/// <summary>The runner's Wait-ProgressFile: waits for the child's progress.json to name a current test.</summary>
/// <param name="pSb">The sandbox.</param>
/// <param name="pPid">The tester pid.</param>
/// <returns>True when it appeared within the bound.</returns>
function WaitProgressFile(pSb: TPs2508Sandbox; pPid: Cardinal): Boolean;
begin
  var Deadline: TDateTime:= Now + PROGRESS_WAIT_MS / MSecsPerDay;
  while Now < Deadline do
  begin
    if TDirectory.Exists(pSb.Dlt) then
      for var D: string in TDirectory.GetDirectories(pSb.Dlt, '*-' + IntToStr(pPid)) do
      begin
        var F: string:= TPath.Combine(D, 'progress.json');
        if CurrentOf(F) <> '' then
          Exit(True);
      end;
    Sleep(POLL_MS);
  end;
  Result:= False;
end;

procedure Report(pRec: TC4Rec; const pId: string; const pProblems: TArray<string>; pWantRed: Boolean);  // dl:ok boolean-flag-parameter@d19d -- REVIEWED 2026-12-23 PS25-08: the runner's Report -WantRed: a check and its positive control share one verdict line
begin
  var Red: Boolean:= Length(pProblems) > 0;
  var Detail: string:= '';
  if Red then
    Detail:= string.Join('; ', pProblems);
  if Red = pWantRed then
    pRec.Add(pId, True, if Red then 'RED as expected -- ' + pProblems[0] else '')
  else
    pRec.Add(pId, False, if Red then Detail else 'stayed GREEN');
end;

procedure RunStatusPart(pRec: TC4Rec; const pSlowMs: string);
begin
  var Sb: TPs2508Sandbox:= TPs2508Sandbox.Create('ps2508prog');
  try
    var Run: TDLAsyncProcess:= Sb.Start(TESTER_ARGS, ['DLTESTER_HYG_SLOW_MS=' + pSlowMs]);
    try
      var Pid: Cardinal:= Run.ProcessId;
      if not WaitProgressFile(Sb, Pid) then
        pRec.Add('progress.json appears', False, 'progress.json with a current test never appeared');
      var During: TStatusAnswer:= InvokeStatus(Sb, Pid);
      Report(pRec, ID_DURING, TestRunning(During, Pid), False);
      Report(pRec, ID_SCAN, TestRunning(InvokeStatus(Sb, 0), Pid), False);
      if not Run.WaitOrKill(RUN_TIMEOUT_MS) then
        raise EInvalidOperation.Create('tester did not end');
      var Code: Integer:= Run.ExitCode;
      var After: TStatusAnswer:= InvokeStatus(Sb, Pid);
      var Pr: TArray<string>:= [];
      if (After.Exit <> EXIT_NONE_RUNNING) or not After.Joined(TAB).Contains('running=0') then
        Pr:= [Format('after-run status exit %d: %s', [After.Exit, After.Joined(' | ')])];
      Report(pRec, ID_AFTER, Pr, False);
      Pr:= [];
      if InvokeStatus(Sb, 0).Exit <> EXIT_NONE_RUNNING then
        Pr:= ['scan after the run: exit is not 1'];
      Report(pRec, ID_AFTER_SCAN, Pr, False);
      Report(pRec, ID_CTRL_CHECKER, TestRunning(After, Pid), True);
      Pr:= [];
      if Code = EXIT_STOPPED then
        Pr:= Pr + ['exit 4'];
      if Code <> 0 then
        Pr:= Pr + [Format('exit %d', [Code])];
      Report(pRec, ID_CTRL_EXIT, Pr, False);
    finally
      Run.Free;
    end;
  finally
    Sb.Free;
  end;
end;

procedure RunStopPart(pRec: TC4Rec; const pSlowMs: string);
begin
  var Sb: TPs2508Sandbox:= TPs2508Sandbox.Create('ps2508stop');
  try
    var Run: TDLAsyncProcess:= Sb.Start(TESTER_ARGS, ['DLTESTER_HYG_SLOW_MS=' + pSlowMs]);
    try
      var Pid: Cardinal:= Run.ProcessId;
      if not WaitProgressFile(Sb, Pid) then
        pRec.Add('progress.json appears (stop run)', False, 'progress.json never appeared (stop run)');
      var Ans: string:= '';
      var Pr: TArray<string>:= [];
      if not TDLStatusClient.Ask(TDLStatusClient.PipeNameOf(Pid), 'stop', PIPE_WAIT_MS, Ans) or (Ans <> '{"stop":"accepted"}') then
        Pr:= ['answer: ' + Ans];
      Report(pRec, ID_STOP_ANSWER, Pr, False);
      if not Run.WaitOrKill(STOP_TIMEOUT_MS) then
        raise EInvalidOperation.Create('stopped tester did not end');
      Pr:= [];
      if Run.ExitCode <> EXIT_STOPPED then
        Pr:= Pr + [Format('exit %d (want 4)', [Run.ExitCode])];
      var Last: string:= '';
      for var Line: string in TFile.ReadAllLines(Sb.Results, TEncoding.UTF8) do
        if Line <> '' then
          Last:= Line;
      var Cols: TArray<string>:= Last.Split([TAB]);
      if not ((Length(Cols) > COL_TEST) and (Cols[COL_TEST] = 'RUN-END') and Last.Contains('exit=4')) then
        Pr:= Pr + ['last results line: ' + Last];
      var TM: TMatch:= TRegEx.Match(Last, 'total=(\d+)');
      var Total: Integer:= if TM.Success then StrToIntDef(TM.Groups[1].Value, HYGPLANT_TESTS) else HYGPLANT_TESTS;
      if not TM.Success or (Total >= HYGPLANT_TESTS) then
        Pr:= Pr + ['stopped run should not have run all 5 tests: ' + Last];
      var Left: TArray<string>:= TDirectory.GetDirectories(Sb.Dlt);
      if Length(Left) > 0 then
        Pr:= Pr + ['run root left: ' + string.Join(',', Left)];
      var Gained: TArray<string>:= TPs2508Sandbox.TopNames(Sb.Temp);
      if Length(Gained) > 0 then
        Pr:= Pr + ['TEMP gained: ' + string.Join(',', Gained)];
      Report(pRec, ID_STOP_RUN, Pr, False);
    finally
      Run.Free;
    end;
  finally
    Sb.Free;
  end;
end;

procedure TDLPs2508HygProgressTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Slow: string:= GetEnvironmentVariable(ENV_SLOW_MS);
  if Slow = '' then
    Slow:= IntToStr(DEFAULT_SLOW_MS);
  RunStatusPart(FRec, Slow);
  RunStopPart(FRec, Slow);
  var Failed: string;
  var N: Integer:= FRec.Failures(Failed);
  FRec.Add(ID_PASS, N = 0, if N = 0 then '' else 'failed: ' + Failed);
end;

procedure TDLPs2508HygProgressTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2508HygProgressTest.TPs2508HygProgressCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2508HygProgressCheck', [ID_DURING, ID_SCAN, ID_AFTER, ID_AFTER_SCAN, ID_CTRL_CHECKER, ID_CTRL_EXIT, ID_STOP_ANSWER, ID_STOP_RUN, ID_PASS]);
  TDUnitX.RegisterTestFixture(TDLPs2508HygProgressTest);

end.
