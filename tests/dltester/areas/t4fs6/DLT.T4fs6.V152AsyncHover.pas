unit DLT.T4fs6.V152AsyncHover;

/// <summary>Twin of run_v152_ASYNC_hover.ps1 (lane v152 ASYNC, ruling B9c): the deferred IDE hover. A client that announces a position
/// (notification draglint/deferHover) gets the hoverBundle there in TWO steps: the fast sections at once with the 'computing...' placeholder, then
/// the whole bundle when it asks the same position again; the second step is cancellable (another announcement or $/cancelRequest ends it with
/// RequestCancelled -32800 and no late result); unannounced requests are answered whole. The slow section is injected by
/// DRAGLINT_TEST_HOVER_SLOW_MS, so the timings do not depend on the machine. P1/P2 are the positive controls; W1-W4 pin the plugin sources.</summary>
/// <remarks>23 tests, 1:1 with the runner's Check lines (W1 is one id per shared constant). One live `lsp --db` session over TT4fPipe with a
/// millisecond clock (TS6Live) on a scratch fixture; the plugin / server source pins read the worktree sources. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_ASYNC_hover.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V152AsyncHoverTest = class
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
    procedure T1V152AsyncHoverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_IDX = 'fixture indexed';
  ID_INIT = 'engine initialized';
  ID_P1A = 'P1 unannounced ask: whole answer (no deferred key, callers listed)';
  ID_P1B = 'P1 unannounced ask took the injected slow time (>= 1400 ms)';
  ID_T1A = 'T1 announced first ask answered < 300 ms';
  ID_T1B = 'T1 result.deferred names the placeholder';
  ID_T1C = 'T1 model.facts carries the placeholder line';
  ID_T1D = 'T1 no caller rows yet';
  ID_T2A = 'T2 second ask: the whole bundle (no deferred key, both callers)';
  ID_T2B = 'T2 no placeholder left in the facts';
  ID_T2C = 'P2/T2 the whole answer came late (>= 1400 ms) and was still caught';
  ID_T3A = 'T3 the new position''s first ask answered < 300 ms during the abandoned step';
  ID_T3B = 'T3 the abandoned second step answered RequestCancelled (-32800)';
  ID_T3C = 'T3 ... within 300 ms of the move';
  ID_T3D = 'T3 no late result for the abandoned request in 2500 ms';
  ID_T4 = 'T4 cancelRequest: -32800 within 300 ms';
  ID_T5A = 'T5 the unannounced ask elsewhere is answered whole';
  ID_T5B = 'T5 the running second step still delivers its whole result';
  ID_W1A = 'W1 DEFER_HOVER_METHOD is the same text in the plugin and the server';
  ID_W1B = 'W1 DEFERRED_PLACEHOLDER is the same text in the plugin and the server';
  ID_W2 = 'W2 the dwell announces before it asks (AnnounceDeferredHover precedes RequestHoverBundleAsync in OnTick)';
  ID_W3 = 'W3 a partial first answer is shown, NOT cached, and the same position asked again';
  ID_W4 = 'W4 every tick drops a second step the user moved on from (DropAbandonedSecondStep -> CancelInflight)';
  SLOW_MS = 1500;
  FAST_MS = 300;
  CANCEL_MS = 300;
  LATE_WAIT_MS = 2500;
  PLACEHOLDER = 'computing...';
  WAIT_MS = 30000;
  INIT_WAIT_MS = 60000;
  SHUTDOWN_WAIT_MS = 15000;
  CANCELLED = -32800;
  MIN_CALLERS = 2;
  PLUGIN = 'src\delphi-plugin\DragLint.Plugin.HoverTracker.pas';
  SERVER = 'src\lsp\DRagLint.LSP.Deferred.pas';
  SRC = 'unit uAsync;'#10#10'interface'#10#10'type'#10'  TWorker = class'#10'  public'#10'    procedure Target;'#10'    procedure Other;'#10'    procedure CallerA;'#10 +
    '    procedure CallerB;'#10'  end;'#10#10'implementation'#10#10'procedure TWorker.Target;'#10'begin'#10'end;'#10#10'procedure TWorker.Other;'#10'begin'#10'end;'#10#10 +
    'procedure TWorker.CallerA;'#10'begin'#10'  Target;'#10'end;'#10#10'procedure TWorker.CallerB;'#10'begin'#10'  Target;'#10'end;'#10#10'end.'#10;
  W2_RX = 'if FInflightAnnounced then AnnounceDeferredHover\(Client, Uri, Cell\.Row0, Cell\.Col0\);\s*FInflightId:= if HoverBundleUnsupported then ' +
    'RequestHoverTextAsync\(.*?else RequestHoverBundleAsync\(';
  W3_RX = 'if WasFirst and \(AStatus = hvsOk\) and IsDeferredFirstAnswer\(AModel\) then\s*begin\s*if not GateAndShowInflight\(AMarkdown, AModel, ACallers\) ' +
    'then.*?FInflightId:= RequestHoverBundleAsync\(FInflightUri, FInflightRow, FInflightCol, OnHoverBundleAnswer\);.*?Exit;\s*end;\s*FInflightClient\s*:= nil;\s*CacheAnswer\(';
  W4A_RX = 'GetCursorPos\(Pos\);\s*\{[^}]*\}\s*DropAbandonedSecondStep;';
  W4B_RX = 'procedure TDragLintHoverHelper\.DropAbandonedSecondStep;.*?CancelInflight;\s*end;';

type
  /// <summary>The fixture session state shared by the helpers.</summary>
  TCtx = record
    Live: TS6Live;
    Td: string;
  end;

function ParamsAt(const pCtx: TCtx; pLine, pChar: Integer): string;
begin
  Result:= '{"textDocument":' + pCtx.Td + ',"position":' + TS6.PosJson(pLine, pChar) + '}';
end;

procedure Defer(const pCtx: TCtx; pLine, pChar: Integer);
begin
  pCtx.Live.Send(TT4fRpc.Msg(0, 'draglint/deferHover', ParamsAt(pCtx, pLine, pChar)));
end;

function Ask(const pCtx: TCtx; pId, pLine, pChar: Integer): Int64;
begin
  Result:= pCtx.Live.Now;
  pCtx.Live.Send(TT4fRpc.Msg(pId, 'draglint/hoverBundle', ParamsAt(pCtx, pLine, pChar)));
end;

function Facts(const pCtx: TCtx; pIndex: Integer): string;
begin
  Result:= '';
  var R: TJSONObject:= pCtx.Live.Res(pIndex);
  var A: TJSONValue:= (if R = nil then nil else R.GetValue<TJSONValue>('model.facts', nil));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      Result:= Result + (if Result = '' then '' else ' | ') + E.Value;
end;

function HasFact(const pCtx: TCtx; pIndex: Integer; const pText: string): Boolean;
begin
  Result:= False;
  var R: TJSONObject:= pCtx.Live.Res(pIndex);
  var A: TJSONValue:= (if R = nil then nil else R.GetValue<TJSONValue>('model.facts', nil));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if E.Value = pText then
        Exit(True);
end;

procedure SourcePins(pRec: TC4Rec);
begin
  var Ht: string:= TS6.Repo(PLUGIN);
  var Df: string:= TS6.Repo(SERVER);
  var Ids: TArray<string>:= [ID_W1A, ID_W1B];
  var Names: TArray<string>:= ['DEFER_HOVER_METHOD', 'DEFERRED_PLACEHOLDER'];
  for var I: Integer:= 0 to 1 do
  begin
    var A: string:= TS6.ConstText(Ht, Names[I]);
    var B: string:= TS6.ConstText(Df, Names[I]);
    pRec.Add(Ids[I], (A <> '') and (A = B), 'plugin=' + A + ' server=' + B);
  end;
  pRec.Add(ID_W2, TRegEx.IsMatch(Ht, W2_RX, [roSingleLine]));
  pRec.Add(ID_W3, TRegEx.IsMatch(Ht, W3_RX, [roSingleLine]));
  pRec.Add(ID_W4, TRegEx.IsMatch(Ht, W4A_RX, [roSingleLine]) and TRegEx.IsMatch(Ht, W4B_RX, [roSingleLine]));
end;

procedure Session(pRec: TC4Rec; pFx: TC4Fx; const pDb: string);
begin
  var File_: string:= pFx.P('src\uAsync.pas');
  var Text: string:= TFile.ReadAllText(File_, TEncoding.ASCII);
  var Ctx: TCtx;
  Ctx.Td:= '{"uri":' + TT4fRpc.JStr(TS4.Uri(File_)) + '}';
  var LT, CT, LO, CO, LC, CC: Integer;
  TS6.PosOf(Text, '^procedure TWorker\.Target;', 'Target', LT, CT);
  TS6.PosOf(Text, '^procedure TWorker\.Other;', 'Other', LO, CO);
  TS6.PosOf(Text, '^procedure TWorker\.CallerA;', 'CallerA', LC, CC);
  TS4.SetEnv('DRAGLINT_TEST_HOVER_SLOW_MS', IntToStr(SLOW_MS));
  try
    Ctx.Live:= TS6Live.Create(TS2.Exe, ['lsp', '--db', pDb], pFx.Work);
  finally
    TS4.SetEnv('DRAGLINT_TEST_HOVER_SLOW_MS', '');
  end;
  try
    var L: TS6Live:= Ctx.Live;
    L.Send(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'));
    pRec.Add(ID_INIT, L.WaitId(1, INIT_WAIT_MS) >= 0);
    L.Send(TT4fRpc.Msg(0, 'initialized', '{}'));
    // warm-up (unannounced, elsewhere)
    Ask(Ctx, 5, LC, CC);  // dl:ok magic-literal@9e15 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.WaitId(5, WAIT_MS);  // dl:ok magic-literal@fbab -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    // P1 positive control: unannounced = whole and slow
    var TP: Int64:= Ask(Ctx, 6, LT, CT);  // dl:ok magic-literal@dc6c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var RP: Integer:= L.WaitId(6, WAIT_MS);  // dl:ok magic-literal@830a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Rp1: TJSONObject:= Ctx.Live.Res(RP);
    pRec.Add(ID_P1A, (Rp1 <> nil) and TS6.Absent(Rp1.GetValue('deferred')) and (TS6.ArrCount(Rp1, 'resolvedCallers') >= MIN_CALLERS), Ctx.Live.RawAt(RP));
    pRec.Add(ID_P1B, Ctx.Live.MsSince(RP, TP) >= SLOW_MS - 100, 'ms=' + IntToStr(Ctx.Live.MsSince(RP, TP)));  // dl:ok magic-literal@6a7f -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    // T1 announced first ask: fast + placeholder
    Defer(Ctx, LT, CT);
    var T1: Int64:= Ask(Ctx, 10, LT, CT);  // dl:ok magic-literal@a0e7 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R1: Integer:= L.WaitId(10, WAIT_MS);  // dl:ok magic-literal@a8b6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Res1: TJSONObject:= Ctx.Live.Res(R1);
    var Ms1: Int64:= Ctx.Live.MsSince(R1, T1);
    pRec.Add(ID_T1A, (Ms1 >= 0) and (Ms1 < FAST_MS), 'ms=' + IntToStr(Ms1));
    pRec.Add(ID_T1B, (Res1 <> nil) and (Res1.GetValue<string>('deferred.placeholder', '') = PLACEHOLDER), Ctx.Live.RawAt(R1));
    pRec.Add(ID_T1C, HasFact(Ctx, R1, PLACEHOLDER), 'facts=' + Facts(Ctx, R1));
    pRec.Add(ID_T1D, (Res1 <> nil) and (TS6.ArrCount(Res1, 'resolvedCallers') = 0) and (TS6.ArrCount(Res1, 'nameCallers') = 0));
    // T2 second ask, same position: whole and slow
    var T2: Int64:= Ask(Ctx, 11, LT, CT);  // dl:ok magic-literal@8a77 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R2: Integer:= L.WaitId(11, WAIT_MS);  // dl:ok magic-literal@a88c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Res2: TJSONObject:= Ctx.Live.Res(R2);
    pRec.Add(ID_T2A, (Res2 <> nil) and TS6.Absent(Res2.GetValue('deferred')) and (TS6.ArrCount(Res2, 'resolvedCallers') >= MIN_CALLERS), Ctx.Live.RawAt(R2));
    pRec.Add(ID_T2B, not HasFact(Ctx, R2, PLACEHOLDER), 'facts=' + Facts(Ctx, R2));
    pRec.Add(ID_T2C, Ctx.Live.MsSince(R2, T2) >= SLOW_MS - 100, 'ms=' + IntToStr(Ctx.Live.MsSince(R2, T2)));  // dl:ok magic-literal@1dce -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    // T3 a move during a second step
    Defer(Ctx, LT, CT);
    Ask(Ctx, 12, LT, CT);  // dl:ok magic-literal@035c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.WaitId(12, WAIT_MS);  // dl:ok magic-literal@e68f -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    Ask(Ctx, 13, LT, CT);  // dl:ok magic-literal@0f6d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.Pump(CANCEL_MS);
    Defer(Ctx, LO, CO);
    var T14: Int64:= Ask(Ctx, 14, LO, CO);  // dl:ok magic-literal@276d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R14: Integer:= L.WaitId(14, WAIT_MS);  // dl:ok magic-literal@40f5 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R13: Integer:= L.WaitId(13, WAIT_MS);  // dl:ok magic-literal@9cb7 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Ms14: Int64:= Ctx.Live.MsSince(R14, T14);
    var Ms13: Int64:= Ctx.Live.MsSince(R13, T14);
    var Res14: TJSONObject:= Ctx.Live.Res(R14);
    pRec.Add(ID_T3A, (Ms14 >= 0) and (Ms14 < FAST_MS) and (Res14 <> nil) and not TS6.Absent(Res14.GetValue('deferred')), 'ms=' + IntToStr(Ms14) + ' ' + Ctx.Live.RawAt(R14));
    pRec.Add(ID_T3B, Ctx.Live.ErrCode(R13) = CANCELLED, Ctx.Live.RawAt(R13));
    pRec.Add(ID_T3C, (Ms13 >= 0) and (Ms13 < CANCEL_MS), 'ms=' + IntToStr(Ms13));
    L.Pump(LATE_WAIT_MS);
    pRec.Add(ID_T3D, (L.CountId(13) = 1) and (L.Item(L.WaitId(13, 0)).O.GetValue('result') = nil), 'replies=' + IntToStr(L.CountId(13)));  // dl:ok magic-literal@7a17 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    // T4 $/cancelRequest of a running second step (Other is armed by T3)
    Ask(Ctx, 15, LO, CO);  // dl:ok magic-literal@5fe9 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.Pump(200);  // dl:ok large-magic-number@b6de, magic-literal@b6de -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var T15: Int64:= L.Now;
    L.Send(TT4fRpc.Msg(0, '$/cancelRequest', '{"id":15}'));
    var R15: Integer:= L.WaitId(15, WAIT_MS);  // dl:ok magic-literal@fd5d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pRec.Add(ID_T4, (Ctx.Live.ErrCode(R15) = CANCELLED) and (Ctx.Live.MsSince(R15, T15) < CANCEL_MS), 'ms=' + IntToStr(Ctx.Live.MsSince(R15, T15)) + ' ' + Ctx.Live.RawAt(R15));
    // T5 an unannounced ask elsewhere does not abandon a second step
    Defer(Ctx, LT, CT);
    Ask(Ctx, 16, LT, CT);  // dl:ok magic-literal@edb2 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.WaitId(16, WAIT_MS);  // dl:ok magic-literal@08b3 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    Ask(Ctx, 17, LT, CT);  // dl:ok large-magic-number@b432, magic-literal@b432 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.Pump(200);  // dl:ok large-magic-number@b6de, magic-literal@b6de -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    Ask(Ctx, 18, LO, CO);  // dl:ok large-magic-number@5324, magic-literal@5324 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R18: Integer:= L.WaitId(18, WAIT_MS);  // dl:ok large-magic-number@6e87, magic-literal@6e87 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R17: Integer:= L.WaitId(17, WAIT_MS);  // dl:ok large-magic-number@30aa, magic-literal@30aa -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Res18: TJSONObject:= Ctx.Live.Res(R18);
    var Res17: TJSONObject:= Ctx.Live.Res(R17);
    pRec.Add(ID_T5A, (Res18 <> nil) and TS6.Absent(Res18.GetValue('deferred')), Ctx.Live.RawAt(R18));
    pRec.Add(ID_T5B, (Res17 <> nil) and (TS6.ArrCount(Res17, 'resolvedCallers') >= MIN_CALLERS), Ctx.Live.RawAt(R17));
    L.Send(TT4fRpc.Msg(2, 'shutdown', '{}'));
    L.WaitId(2, SHUTDOWN_WAIT_MS);
    L.Send(TT4fRpc.Msg(0, 'exit', '{}'));
  finally
    Ctx.Live.Free;
  end;
end;

procedure TDLT4fs6V152AsyncHoverTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6ah');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uAsync.pas', SRC);
    var Db: string:= TT4fDb.Guard(Fx.P('async.sqlite'));
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add(ID_IDX, FileExists(Db));
    FRec.Timed('async hover',
      procedure(pRec: TC4Rec)
      begin
        Session(pRec, Fx, Db);
      end);
    SourcePins(FRec);
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6V152AsyncHoverTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V152AsyncHoverTest.T1V152AsyncHoverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V152AsyncHoverCheck', [ID_IDX, ID_INIT, ID_P1A, ID_P1B, ID_T1A, ID_T1B, ID_T1C, ID_T1D, ID_T2A, ID_T2B, ID_T2C, ID_T3A, ID_T3B, ID_T3C,
    ID_T3D, ID_T4, ID_T5A, ID_T5B, ID_W1A, ID_W1B, ID_W2, ID_W3, ID_W4]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V152AsyncHoverTest);

end.
