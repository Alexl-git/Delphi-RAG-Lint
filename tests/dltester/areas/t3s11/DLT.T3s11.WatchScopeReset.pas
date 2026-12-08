unit DLT.T3s11.WatchScopeReset;

/// <summary>Twin of run_watch_scope_reset.ps1 (1.31.6 lane E, item 1): every `index --watch` tick resolves against ITS OWN change set, not the first tick's. The resolve-scope state of the store (the whole-database latch a new DB sets in tick 1, the share counters, the scoped file / name sets) used to be initialised once in the constructor, so one store kept across ticks named tick 1's reason forever. Cases: W0 no tick fails a file write with "cannot commit transaction - SQL statements in progress"; W1 tick 1 on a new DB runs the WHOLE-DB pass (the latch is set); W2 the tick that re-parses one changed file of nine runs the SCOPED pass over exactly 1 changed file; W3 and does not repeat tick 1's new-database reason; W4 an idle tick (nothing parsed) skips the calls pass; W5 an idle tick reports its OWN skipped count (9), not a running total; P1 (positive control) the same one-file change through a one-shot run is SCOPED.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). Nine chained units are made in a scratch folder. The watching engine runs as `cmd.exe /c exe index ... --watch --interval 1 > log 2>&1` through TDLProcess.Run on a worker thread (the Job Object kills the tree at the hard limit whatever happens); the test thread reads the log shared, rewrites uU5 after tick 1 and, once the observations are in, stands the engine down with `stop-now --db` (the engine's own control channel; it exits 0 at once), then joins the worker. A watch left running never outlives the test: the stop is in a finally and the hard limit is the net. Every path of the call is free of spaces, so cmd needs no quoting. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_watch_scope_reset.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WatchScopeResetTest = class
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
    procedure T1WatchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.T3s1.Common,
  DLT.T3s11.Common;

const
  ID_FIRST = 'the first tick finished';
  ID_W1 = 'W1 tick 1 (new DB) runs the WHOLE-DB pass';
  ID_W0 = 'W0 no tick fails a file write with "cannot commit transaction - SQL statements in progress"';
  ID_PICKED = 'the edit was picked up by a later tick';
  ID_W2 = 'W2 that tick runs the SCOPED pass over 1 changed file';
  ID_W3 = 'W3 and does not repeat tick 1''s new-database reason';
  ID_W4 = 'W4 an idle tick (nothing parsed) skips the calls pass';
  ID_W5 = 'W5 an idle tick reports its OWN skipped count, not a running total';
  ID_P1 = 'P1 a one-shot run over one changed file is SCOPED';
  WATCH_HARD_LIMIT_MS = 330000;  // the net: the runner waits up to 120 + 120 + 30 s
  FIRST_TICK_WAIT_S = 120;
  HIT_WAIT_S = 120;
  IDLE_WAIT_S = 30;
  POLL_MS = 250;
  MTIME_GAP_MS = 1100;
  STOP_WAIT_S = '10';
  UNITS = 9;
  EDITED = 5;
  ONE_SHOT_EDITED = 6;
  TICK_BANNER = '^\[\d\d:\d\d:\d\d\] Indexing tick';
  DONE_LINE = '^Done\. Files:';

/// <summary>The runner's Emit-Unit: nine units in a chain, uU&lt;i&gt; calls uU&lt;i-1&gt;.P&lt;i-1&gt;. One edited file is 1 of 9, under the one-in-three share latch.</summary>
procedure EmitUnit(pFx: TC4Fx; pI: Integer; const pExtra: string);
begin
  var N: string:= IntToStr(pI);
  var Uses_: string:= (if pI > 1 then 'uses uU' + IntToStr(pI - 1) + ';' else '');
  var Call: string:= (if pI > 1 then '  P' + IntToStr(pI - 1) + ';' else '');
  pFx.Put('src\uU' + N + '.pas', 'unit uU' + N + ';'#13#10'interface'#13#10 + Uses_ + #13#10'procedure P' + N + ';'#13#10'implementation'#13#10'procedure P' + N + ';'#13#10'begin'#13#10 +
    Call + #13#10 + pExtra + #13#10'end;'#13#10'end.'#13#10);
end;

/// <summary>The runner's Count-Done: how many "Done. Files:" lines the log holds.</summary>
function CountDone(const pLog: string): Integer;
begin
  Result:= TRegEx.Matches(pLog, DONE_LINE, [roMultiLine]).Count;
end;

/// <summary>The runner's Wait-Done: waits until the log holds at least pN "Done." lines (reads the log shared).</summary>
function WaitDone(const pLogPath: string; pN, pSeconds: Integer): Boolean;
begin
  var Deadline: TDateTime:= Now + pSeconds / SecsPerDay;
  while (CountDone(TDLWorkDir.ReadShared(pLogPath)) < pN) and (Now < Deadline) do
    TThread.Sleep(POLL_MS);
  Result:= CountDone(TDLWorkDir.ReadShared(pLogPath)) >= pN;
end;

/// <summary>The runner's Get-Ticks: one block per tick, split on the tick banner (the text before the first banner is dropped).</summary>
function GetTicks(const pLog: string): TArray<string>;
begin
  Result:= nil;
  var Parts: TArray<string>:= TRegEx.Split(pLog, TICK_BANNER, [roMultiLine]);
  for var I: Integer:= 1 to High(Parts) do
    Result:= Result + [Parts[I]];
end;

/// <summary>The first later tick (not tick 1) that re-parsed uU5 and finished.</summary>
function HitTick(const pLog: string): string;
begin
  Result:= '';
  var Ticks: TArray<string>:= GetTicks(pLog);
  for var I: Integer:= 1 to High(Ticks) do
    if C4Rx(Ticks[I], 'uU5\.pas ->') and TRegEx.IsMatch(Ticks[I], DONE_LINE, [roMultiLine, roIgnoreCase]) then
      Exit(Ticks[I]);
end;

/// <summary>The "resolve: calls ..." announcement lines of a tick, joined (the runner's $ann).</summary>
function AnnounceOf(const pTick: string): string;
begin
  Result:= '';
  for var L: string in pTick.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, 'resolve: calls\s+(starting|\.\.\. whole database because)') then
      Result:= Result + (if Result = '' then '' else ' / ') + L;
end;

procedure TDLT3s11WatchScopeResetTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11watch');
  try
    for var I: Integer:= 1 to UNITS do
      EmitUnit(Fx, I, '');
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('watch.sqlite');
    var LogPath: string:= Fx.P('watch.out');
    TFile.WriteAllText(LogPath, '');
    var Run: TBgRun:= TBgRun.Create('cmd.exe', ['/c', TT3.Exe, 'index', Src, '--db', Db, '--watch', '--interval', '1', '>', LogPath, '2>&1'], Fx.Work, WATCH_HARD_LIMIT_MS);
    var Hit: string:= '';
    var Ok1: Boolean:= False;  // dl:ok overwrite-before-read@9f5f -- REVIEWED 2026-12-06 DTEST3: the False start value is the result when the launch raises before the first wait; the check must then fail, never read an unset value
    var RunError: string:= '';
    try
      Run.Start;
      try
        Ok1:= WaitDone(LogPath, 1, FIRST_TICK_WAIT_S);
        TThread.Sleep(MTIME_GAP_MS);
        EmitUnit(Fx, EDITED, '  ;');
        // wait until a tick has re-parsed uU5 AND finished
        var Deadline: TDateTime:= Now + HIT_WAIT_S / SecsPerDay;
        while (Hit = '') and (Now < Deadline) do
        begin
          TThread.Sleep(2 * POLL_MS);
          Hit:= HitTick(TDLWorkDir.ReadShared(LogPath));
        end;
        // W4 / W5 need idle ticks: let two more ticks run after the hit
        if Hit <> '' then
          WaitDone(LogPath, CountDone(TDLWorkDir.ReadShared(LogPath)) + 2, IDLE_WAIT_S);
      finally
        TT3.Go(Fx, ['stop-now', '--db', Db, '--wait', STOP_WAIT_S]);
      end;
    finally
      Run.WaitFor;
      RunError:= Run.Error;
      Run.Free;
    end;
    FRec.Add(ID_FIRST, Ok1, RunError);

    var Log: string:= TDLWorkDir.ReadShared(LogPath);
    var Ticks: TArray<string>:= GetTicks(Log);
    var T1: string:= (if Length(Ticks) > 0 then Ticks[0] else '');
    FRec.Add(ID_W1, C4Rx(T1, 'starting WHOLE-DB pass'), '');
    var CommitErr: string:= '';
    for var L: string in Log.Replace(#13#10, #10).Split([#10]) do
      if C4Rx(L, 'cannot commit transaction') then
      begin
        CommitErr:= L;
        Break;
      end;
    FRec.Add(ID_W0, CommitErr = '', CommitErr);
    FRec.Add(ID_PICKED, Hit <> '', 'ticks seen: ' + IntToStr(Length(Ticks)));
    var Ann: string:= (if Hit <> '' then AnnounceOf(Hit) else '');
    FRec.Add(ID_W2, (Hit <> '') and C4Rx(Hit, 'starting SCOPED pass over 1 changed file'), Ann);
    FRec.Add(ID_W3, (Hit <> '') and not C4Rx(Hit, 'held no files before this run'), Ann);
    var IdleCount: Integer:= 0;
    var IdleRan: Integer:= 0;
    var Skips: TArray<Integer>:= nil;
    for var I: Integer:= 1 to High(Ticks) do
      if TRegEx.IsMatch(Ticks[I], DONE_LINE, [roMultiLine, roIgnoreCase]) and not C4Rx(Ticks[I], '\.pas ->') then
      begin
        Inc(IdleCount);
        if C4Rx(Ticks[I], 'starting (WHOLE-DB|SCOPED) pass') then
          Inc(IdleRan);
        var M: TMatch:= TRegEx.Match(Ticks[I], '^Done\..*skipped (\d+) up-to-date', [roMultiLine, roIgnoreCase]);
        Skips:= Skips + [(if M.Success then StrToInt(M.Groups[1].Value) else -1)];
      end;
    FRec.Add(ID_W4, (IdleCount > 0) and (IdleRan = 0), 'idle ticks: ' + IntToStr(IdleCount) + ', of which ran the calls pass: ' + IntToStr(IdleRan));
    // W5: 'skipped N up-to-date' is PER TICK (Indexer.SkippedUpToDate is cumulative; an unreported delta printed 9, 18, 27 ...)
    var SkipsText: string:= '';
    var Distinct: Boolean:= True;
    for var I: Integer:= 0 to High(Skips) do
    begin
      SkipsText:= SkipsText + (if I = 0 then '' else ',') + IntToStr(Skips[I]);
      if Skips[I] <> Skips[0] then
        Distinct:= False;
    end;
    FRec.Add(ID_W5, (Length(Skips) >= 2) and Distinct and (Skips[0] = UNITS), 'idle skipped counts: ' + SkipsText);

    // CONTROL -- the same one-file change through a one-shot run
    TThread.Sleep(MTIME_GAP_MS);
    EmitUnit(Fx, ONE_SHOT_EDITED, '  ;');
    var P: string:= TT3.Go(Fx, ['index', Src, '--db', Db]).Both;
    FRec.Add(ID_P1, C4Rx(P, 'starting SCOPED pass over 1 changed file'), AnnounceOf(P));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WatchScopeResetTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WatchScopeResetTest.T1WatchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WatchCheck', [ID_FIRST, ID_W1, ID_W0, ID_PICKED, ID_W2, ID_W3, ID_W4, ID_W5, ID_P1]);
  TDUnitX.RegisterTestFixture(TDLT3s11WatchScopeResetTest);

end.
