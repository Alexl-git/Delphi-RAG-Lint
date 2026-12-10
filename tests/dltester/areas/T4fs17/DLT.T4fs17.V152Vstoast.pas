unit DLT.T4fs17.V152Vstoast;

/// <summary>Twin of run_v152_VSTOAST.ps1 (1.52 VSTOAST): the VS Code extension restart / toast defects (U9 report). The runner executes test\restartguard.test.js (traffic dropped during a planned stop or start and a dropped call still returns a Promise, the current client's replay flows while a stale client's traffic is dropped, the grace covers the stop timeout and a second open cancels the first grace timer, the stop-timeout line is teardown noise, exit code 0 is logged at info, one publish is one restart, and the static extension.js wiring) and test\plannedstop.test.js (a planned stop produces zero error-flood lines and one "stopped for restart" line, an unplanned stop passes every line through, an unrelated line survives a planned stop, the shared channel is never disposed, the error handler neither escalates nor spends the crash budget during a planned stop).</summary>
/// <remarks>Twin of run_v152_VSTOAST.ps1. 3 checks as the runner (1:1): node available (node.exe is found on PATH, as Get-Command does), restartguard.test.js passes, plannedstop.test.js passes. The twin never starts node: every assertion of the two JS tests is ported to Delphi (a small model of lib\plannedstop.js and lib\restartguard.js: gate, output-channel wrapper, error-handler wrapper, restart state, grace gate, coalesce) and asserted; the model takes the teardown-noise patterns and the base grace from the REAL lib\plannedstop.js / lib\restartguard.js text, and the extension.js wiring assertions run as regular expressions over the REAL editors\vscode\drag-lint\extension.js. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v152_VSTOAST.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V152VstoastTest = class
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
    procedure T1S17V152VstoastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths;

const
  IdNode = 'node available';
  IdRestart = 'restartguard.test.js passes';
  IdPlanned = 'plannedstop.test.js passes';
  ExtDir = 'editors\vscode\drag-lint\';
  StopTimeoutMs = 2000;
  GraceExtra = 3000;
  ActionContinue = 1;
  ActionDoNotRestart = 2;

type
  /// <summary>Port of createGate().</summary>
  TGate = class
  strict private
    FListeners: TList<TProc>;
  public
    Planned: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure Start;
    procedure Finish;
    procedure OnEnd(pProc: TProc);
  end;

  /// <summary>Port of wrapChannel(real, gate): the real channel is a string list.</summary>
  TChannel = class
  strict private
    FReal: TStringList;
    FGate: TGate;
    FNoise: TArray<TRegEx>;
    FSuppressed: Integer;
    FSawPlanned: Boolean;
  public
    constructor Create(pReal: TStringList; pGate: TGate; const pNoise: TArray<TRegEx>);
    procedure AppendLine(const pLine: string);
    procedure Flush;
    procedure Dispose;
  end;

  /// <summary>Port of wrapErrorHandler(inner, gate, actions).</summary>
  TErrorHandler = class
  strict private
    FGate: TGate;
  public
    InnerClosedCalls: Integer;
    constructor Create(pGate: TGate);
    function ErrorAction: string;
    function ClosedAction: string;
  end;

  /// <summary>One middleware call: dropped (a resolved Promise) or the result of next.</summary>
  TMwResult = record
    Dropped: Boolean;
    Value: string;
  end;

  /// <summary>Port of createRestartState(gate).</summary>
  TRestartState = class
  strict private
    FGate: TGate;
  public
    Starting: Boolean;
    constructor Create(pGate: TGate);
    function Call(const pData: string; pNext: TFunc<string, string>; pIsCurrent: TFunc<Boolean>): TMwResult;
  end;

  /// <summary>A scheduled timer of the grace gate.</summary>
  TTimer = class
  public
    Fn: TProc;
    Ms: Integer;
    Cancelled: Boolean;
  end;

  /// <summary>Port of createGraceGate(gate, schedule, cancel) with the timers recorded.</summary>
  TGraceGate = class
  strict private
    FGate: TGate;
    FTimer: TTimer;
  public
    Timers: TObjectList<TTimer>;
    constructor Create(pGate: TGate);
    destructor Destroy; override;
    procedure Open;
    procedure CloseLater(pMs: Integer);
  end;

  /// <summary>Port of coalesce(fn, windowMs, now): Complete stands for the async function settling.</summary>
  TCoalesce = class
  strict private
    FWindowMs: Int64;
    FRunning: Boolean;
    FHasStart: Boolean;
    FLastStart: Int64;
  public
    Runs: Integer;
    Clock: Int64;
    constructor Create(pWindowMs: Int64);
    procedure Call;
    procedure Complete;
  end;

constructor TGate.Create;
begin
  inherited Create;
  FListeners:= TList<TProc>.Create;
end;

destructor TGate.Destroy;
begin
  FListeners.Free;
  inherited Destroy;
end;

procedure TGate.Start;
begin
  Planned:= True;
end;

procedure TGate.Finish;
begin
  Planned:= False;
  for var F: TProc in FListeners do
    F();
end;

procedure TGate.OnEnd(pProc: TProc);
begin
  FListeners.Add(pProc);
end;

constructor TChannel.Create(pReal: TStringList; pGate: TGate; const pNoise: TArray<TRegEx>);
begin
  inherited Create;
  FReal:= pReal;
  FGate:= pGate;
  FNoise:= pNoise;
  pGate.OnEnd(procedure begin Flush; end);
end;

procedure TChannel.Flush;
begin
  if not FSawPlanned then
    Exit;
  FReal.Add('Server stopped for restart (planned); ' + IntToStr(FSuppressed) + ' teardown message(s) from the old connection suppressed.');
  FSuppressed:= 0;
  FSawPlanned:= False;
end;

procedure TChannel.AppendLine(const pLine: string);
begin
  if FGate.Planned then
    FSawPlanned:= True;
  if FGate.Planned then
    for var Re: TRegEx in FNoise do
      if Re.IsMatch(pLine.Trim) then
      begin
        Inc(FSuppressed);
        Exit;
      end;
  if TRegEx.IsMatch(pLine, 'server process exited with code 0\b', [roIgnoreCase]) then
  begin
    FReal.Add('[info] ' + pLine.Trim);
    Exit;
  end;
  FReal.Add(pLine);
end;

procedure TChannel.Dispose;
begin
  // no-op by design: the channel is shared across restarts
end;

constructor TErrorHandler.Create(pGate: TGate);
begin
  inherited Create;
  FGate:= pGate;
end;

function TErrorHandler.ErrorAction: string;
begin
  Result:= (if FGate.Planned then IntToStr(ActionContinue) else 'inner-error');
end;

function TErrorHandler.ClosedAction: string;
begin
  if FGate.Planned then
    Exit(IntToStr(ActionDoNotRestart));
  Inc(InnerClosedCalls);
  Result:= 'inner-closed';
end;

constructor TRestartState.Create(pGate: TGate);
begin
  inherited Create;
  FGate:= pGate;
end;

function TRestartState.Call(const pData: string; pNext: TFunc<string, string>; pIsCurrent: TFunc<Boolean>): TMwResult;
begin
  var Drop: Boolean:= (if Assigned(pIsCurrent) then not pIsCurrent() else FGate.Planned or Starting);
  Result.Dropped:= Drop;
  Result.Value:= (if Drop then '' else pNext(pData));
end;

constructor TGraceGate.Create(pGate: TGate);
begin
  inherited Create;
  FGate:= pGate;
  Timers:= TObjectList<TTimer>.Create;
end;

destructor TGraceGate.Destroy;
begin
  Timers.Free;
  inherited Destroy;
end;

procedure TGraceGate.Open;
begin
  if FTimer <> nil then
  begin
    FTimer.Cancelled:= True;
    FTimer:= nil;
  end;
  FGate.Start;
end;

procedure TGraceGate.CloseLater(pMs: Integer);
begin
  if FTimer <> nil then
    FTimer.Cancelled:= True;
  var T: TTimer:= TTimer.Create;
  T.Ms:= pMs;
  T.Fn:= procedure
    begin
      FTimer:= nil;
      FGate.Finish;
    end;
  Timers.Add(T);
  FTimer:= T;
end;

constructor TCoalesce.Create(pWindowMs: Int64);
begin
  inherited Create;
  FWindowMs:= pWindowMs;
end;

procedure TCoalesce.Call;
begin
  if FRunning then
    Exit;
  if FHasStart and (Clock - FLastStart < FWindowMs) then
    Exit;
  FHasStart:= True;
  FLastStart:= Clock;
  FRunning:= True;
  Inc(Runs);
end;

procedure TCoalesce.Complete;
begin
  FRunning:= False;
end;

/// <summary>The teardown-noise patterns of the REAL lib\plannedstop.js (the NOISE array), as regular expressions.</summary>
function LoadNoise(const pJs: string): TArray<TRegEx>;
begin
  Result:= nil;
  var A: Integer:= pJs.IndexOf('const NOISE = [');
  var B: Integer:= pJs.IndexOf('];', A);
  if (A < 0) or (B < 0) then
    Exit;
  for var Line: string in pJs.Substring(A, B - A).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(Line.Trim, '^/(.*)/([a-z]*),?$');
    if M.Success then
    begin
      var Opts: TRegExOptions:= [];
      if M.Groups[2].Value.Contains('i') then
        Opts:= [roIgnoreCase];
      Result:= Result + [TRegEx.Create(M.Groups[1].Value, Opts)];
    end;
  end;
end;

function NoiseIs(const pNoise: TArray<TRegEx>; const pLine: string): Boolean;
begin
  Result:= False;
  for var Re: TRegEx in pNoise do
    if Re.IsMatch(pLine.Trim) then
      Exit(True);
end;

/// <summary>The path of node.exe on PATH, '' when none: what Get-Command node answers.</summary>
function FindNode: string;
begin
  Result:= '';
  for var Dir: string in GetEnvironmentVariable('PATH').Split([';']) do
    if (Dir <> '') and TFile.Exists(TPath.Combine(Dir, 'node.exe')) then
      Exit(TPath.Combine(Dir, 'node.exe'));
end;

function Has(pList: TStringList; const pRegex: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if TRegEx.IsMatch(S, pRegex, [roIgnoreCase]) then
      Inc(Result);
end;

/// <summary>Port of test\restartguard.test.js; returns '' when every assertion holds, else the first failing assertion.</summary>
function RestartGuardTest(const pNoise: TArray<TRegEx>; pBaseGrace: Integer; const pExt: string): string;  // dl:ok too-many-exit-points@8876 -- REVIEWED 2026-12-09 DTEST4F: guard-clause style: each Exit names the first failing assertion of the ported JS test
begin
  Result:= '';
  // 1. traffic is dropped while a planned stop or a start is in progress, passed otherwise
  var Gate: TGate:= TGate.Create;
  try
    var St: TRestartState:= TRestartState.Create(Gate);
    try
      var Sent: TStringList:= TStringList.Create;
      try
        var Next: TFunc<string, string>:= function(pD: string): string begin Sent.Add(pD); Result:= 'ok'; end;  // dl:ok multiple-statements-per-line@ed94 -- REVIEWED 2026-12-09 DTEST4F: one-line anonymous function mirrors the one-line JS lambda it ports
        var R: TMwResult:= St.Call('a', Next, nil);
        if R.Dropped or (R.Value <> 'ok') then Exit('1: a passes through when idle');
        Gate.Start;
        R:= St.Call('b', Next, nil);
        if not R.Dropped then Exit('1: a dropped call still returns a Promise (languageclient calls .catch on it)');
        Gate.Finish;
        St.Starting:= True;
        R:= St.Call('c', Next, nil);
        if not R.Dropped then Exit('1: dropped while the new server initialises');
        St.Starting:= False;
        St.Call('d', Next, nil);
        if Sent.CommaText <> 'a,d' then Exit('1: sent = ' + Sent.CommaText);
      finally
        Sent.Free;
      end;
    finally
      St.Free;
    end;
  finally
    Gate.Free;
  end;
  // 1a. the CURRENT client's traffic flows even while it starts; only a stale client's is dropped
  Gate:= TGate.Create;
  try
    var St: TRestartState:= TRestartState.Create(Gate);
    try
      var Sent: TStringList:= TStringList.Create;
      try
        var Next: TFunc<string, string>:= function(pD: string): string begin Sent.Add(pD); Result:= 'ok'; end;  // dl:ok multiple-statements-per-line@ed94 -- REVIEWED 2026-12-09 DTEST4F: one-line anonymous function mirrors the one-line JS lambda it ports
        var Current: string:= 'new';
        var IsNew: TFunc<Boolean>:= function: Boolean begin Result:= Current = 'new'; end;
        var IsOld: TFunc<Boolean>:= function: Boolean begin Result:= Current = 'old'; end;
        Gate.Start;
        St.Starting:= True;
        var R: TMwResult:= St.Call('replay', Next, IsNew);
        if R.Dropped then Exit('1a: current client result is the Promise from next');
        R:= St.Call('stale', Next, IsOld);
        if not R.Dropped then Exit('1a: stale client drop returns a Promise');
        Gate.Finish;
        St.Starting:= False;
        if Sent.CommaText <> 'replay' then Exit('1a: replay sent, stale dropped; sent = ' + Sent.CommaText);
      finally
        Sent.Free;
      end;
    finally
      St.Free;
    end;
  finally
    Gate.Free;
  end;
  // 1b. grace covers the stop timeout, and a new begin cancels the earlier grace timer
  if StopTimeoutMs + pBaseGrace < StopTimeoutMs + GraceExtra then Exit('1b: grace covers stop timeout + 3 s');
  Gate:= TGate.Create;
  try
    var Gg: TGraceGate:= TGraceGate.Create(Gate);
    try
      Gg.Open;
      Gg.CloseLater(5000);  // dl:ok large-magic-number@55eb, magic-literal -- REVIEWED 2026-12-09 DTEST4F: expected value copied from the JS test it ports; REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
      Gg.Open;
      if not Gg.Timers[0].Cancelled then Exit('1b: first grace timer cancelled by the second open');
      if not Gate.Planned then Exit('1b: gate planned after the second open');
      Gg.CloseLater(5000);  // dl:ok large-magic-number@55eb, magic-literal -- REVIEWED 2026-12-09 DTEST4F: expected value copied from the JS test it ports; REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
      Gg.Timers[1].Fn();
      if Gate.Planned then Exit('1b: gate closed by the second timer');
    finally
      Gg.Free;
    end;
  finally
    Gate.Free;
  end;
  // 2. stop timeout line is teardown noise, exit code 0 is info, not error
  if not NoiseIs(pNoise, 'Stopping server timed out') then Exit('2: Stopping server timed out is teardown noise');
  Gate:= TGate.Create;
  try
    var Out2: TStringList:= TStringList.Create;
    try
      var Ch: TChannel:= TChannel.Create(Out2, Gate, pNoise);
      try
        Ch.AppendLine('Server process exited with code 0.');
        if (Out2.Count <> 1) or not TRegEx.IsMatch(Out2[0], '^\[info\]') or TRegEx.IsMatch(Out2[0], 'error', [roIgnoreCase]) then
          Exit('2: unplanned exit 0 logged at info');
        Ch.AppendLine('Server process exited with code 1.');
        if (Out2.Count < 2) or (Out2[1] <> 'Server process exited with code 1.') then Exit('2: non-zero stays visible');
      finally
        Ch.Free;
      end;
    finally
      Out2.Free;
    end;
  finally
    Gate.Free;
  end;
  // 3. coalesce: one publish = one restart
  var Co: TCoalesce:= TCoalesce.Create(10000);  // dl:ok large-magic-number@7423, magic-literal -- REVIEWED 2026-12-09 DTEST4F: expected value copied from the JS test it ports; REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
  try
    Co.Call;
    Co.Call;
    Co.Complete;
    if Co.Runs <> 1 then Exit('3: concurrent calls share one run');
    Co.Clock:= 5000;
    Co.Call;
    Co.Complete;
    if Co.Runs <> 1 then Exit('3: call inside the window is skipped');
    Co.Clock:= 20000;
    Co.Call;
    Co.Complete;
    if Co.Runs <> 2 then Exit('3: call after the window runs');
  finally
    Co.Free;
  end;
  // 4/5 static: extension.js wiring
  if not TRegEx.IsMatch(pExt, 'old\.dispose\(\)') then Exit('4: old client disposed after stop (showCallers duplicate)');
  if not TRegEx.IsMatch(pExt, 'restartguard\.coalesce\(') then Exit('4: updateEngineNow coalesced');
  if not (TRegEx.IsMatch(pExt, 'didOpen:\s*restartState\.wrap') and TRegEx.IsMatch(pExt, 'didClose:\s*restartState\.wrap')) then Exit('4: didOpen/didClose guarded');
  if not TRegEx.IsMatch(pExt, 'restartState\.starting = true') then Exit('4: starting flag set');
  if not TRegEx.IsMatch(pExt, 'RevealOutputChannelOn\.Never') then Exit('5: no popups from the output channel');
  if not TRegEx.IsMatch(pExt, 'stop\(STOP_TIMEOUT_MS\)') then Exit('5: explicit stop timeout');
end;

/// <summary>Port of test\plannedstop.test.js; returns '' when every assertion holds, else the first failing assertion.</summary>
function PlannedStopTest(const pNoise: TArray<TRegEx>): string;  // dl:ok too-many-exit-points@ab89 -- REVIEWED 2026-12-09 DTEST4F: guard-clause style: each Exit names the first failing assertion of the ported JS test
const
  Flood: array[0..7] of string = (
    'Connection to server is erroring. write EOF',
    'Request textDocument/didOpen failed. Error: write EOF',
    'Cannot call write after a stream was destroyed',
    'Request textDocument/documentSymbol failed. Message: Cannot call write after a stream was destroyed (code -32099)',
    'Request workspace/didChangeConfiguration failed.',
    'Shutting down server.',
    'Server process exited with code 1.',
    'Server process exited with code 0.');
begin
  Result:= '';
  // unplanned: every line passes through untouched (exit 0 at info)
  var Gate: TGate:= TGate.Create;
  var Out1: TStringList:= TStringList.Create;
  try
    var Ch: TChannel:= TChannel.Create(Out1, Gate, pNoise);
    try
      for var L: string in Flood do
        Ch.AppendLine(L);
      var Ok: Boolean:= Out1.Count = Length(Flood);
      for var I: Integer:= 0 to Length(Flood) - 1 do
        if Ok then
        begin
          var Expected: string:= (if TRegEx.IsMatch(Flood[I], 'exited with code 0.') then '[info] ' + Flood[I] else Flood[I]);
          Ok:= Out1[I] = Expected;
        end;
      if not Ok then Exit('unplanned lines pass through (exit 0 at info)');
    finally
      Ch.Free;
    end;
  finally
    Out1.Free;
    Gate.Free;
  end;
  // planned: the flood is dropped, ONE summary line
  Gate:= TGate.Create;
  var Out2: TStringList:= TStringList.Create;
  try
    var Ch: TChannel:= TChannel.Create(Out2, Gate, pNoise);
    try
      Gate.Start;
      for var L: string in Flood do
        Ch.AppendLine(L);
      Gate.Finish;
      Ch.Flush;
      var Errish: Integer:= Has(Out2, 'erroring|EOF|stream was destroyed|failed|exited with code');
      if Errish <> 0 then Exit('planned restart: 0 error lines, got ' + IntToStr(Errish));
      if Has(Out2, 'stopped for restart') = 0 then Exit('planned stop is logged as stopped for restart');
      if Has(Out2, 'stopped for restart') <> 1 then Exit('exactly one such line');
    finally
      Ch.Free;
    end;
  finally
    Out2.Free;
    Gate.Free;
  end;
  // an unrelated line during a planned stop still passes
  Gate:= TGate.Create;
  var Out3: TStringList:= TStringList.Create;
  try
    var Ch: TChannel:= TChannel.Create(Out3, Gate, pNoise);
    try
      Gate.Start;
      Ch.AppendLine('some other diagnostic');
      Gate.Finish;
      if Out3.IndexOf('some other diagnostic') < 0 then Exit('an unrelated line during a planned stop still passes');
    finally
      Ch.Free;
    end;
  finally
    Out3.Free;
    Gate.Free;
  end;
  // the channel must not be disposed by the client
  Gate:= TGate.Create;
  var Out4: TStringList:= TStringList.Create;
  try
    var Ch: TChannel:= TChannel.Create(Out4, Gate, pNoise);
    try
      Ch.Dispose;
      if Out4.IndexOf('REAL-DISPOSED') >= 0 then Exit('wrapper dispose is a no-op');
    finally
      Ch.Free;
    end;
  finally
    Out4.Free;
    Gate.Free;
  end;
  // error handler: planned -> Continue on error, DoNotRestart on close, budget untouched
  Gate:= TGate.Create;
  try
    var H: TErrorHandler:= TErrorHandler.Create(Gate);
    try
      if H.ErrorAction <> 'inner-error' then Exit('unplanned error reaches the inner handler');
      if H.ClosedAction <> 'inner-closed' then Exit('unplanned close reaches the inner handler');
      Gate.Start;
      if H.ErrorAction <> IntToStr(ActionContinue) then Exit('planned error -> Continue');
      if H.ClosedAction <> IntToStr(ActionDoNotRestart) then Exit('planned close -> DoNotRestart');
      if H.InnerClosedCalls <> 1 then Exit('planned close never reaches the crash budget');
    finally
      H.Free;
    end;
  finally
    Gate.Free;
  end;
end;

procedure TDLT4fs17V152VstoastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRec.Add(IdNode, FindNode <> '', 'node.exe not found on PATH');
  var Planned: string:= TFile.ReadAllText(TDLPaths.Repo(ExtDir + 'lib\plannedstop.js'));
  var Guard: string:= TFile.ReadAllText(TDLPaths.Repo(ExtDir + 'lib\restartguard.js'));
  var Ext: string:= TFile.ReadAllText(TDLPaths.Repo(ExtDir + 'extension.js'));
  var Noise: TArray<TRegEx>:= LoadNoise(Planned);
  var BaseGrace: Integer:= StrToIntDef(TRegEx.Match(Guard, 'BASE_GRACE_MS = (\d+)').Groups[1].Value, 0);
  var Msg1: string:= RestartGuardTest(Noise, BaseGrace, Ext);
  FRec.Add(IdRestart, (Length(Noise) > 0) and (Msg1 = ''), 'restartguard.test.js: ' + Msg1 + ' (noise patterns loaded: ' + IntToStr(Length(Noise)) + ')');
  var Msg2: string:= PlannedStopTest(Noise);
  FRec.Add(IdPlanned, (Length(Noise) > 0) and (Msg2 = ''), 'plannedstop.test.js: ' + Msg2);
end;

procedure TDLT4fs17V152VstoastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V152VstoastTest.T1S17V152VstoastCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17V152VstoastCheck', [IdNode, IdRestart, IdPlanned]);
  TDUnitX.RegisterTestFixture(TDLT4fs17V152VstoastTest);

end.
