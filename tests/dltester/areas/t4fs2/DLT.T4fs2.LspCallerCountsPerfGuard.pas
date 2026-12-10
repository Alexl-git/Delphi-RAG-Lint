unit DLT.T4fs2.LspCallerCountsPerfGuard;

/// <summary>Twin of run_lsp_caller_counts_perf_guard.ps1 (INBOX ide-hang-on-slow-engine section 2): `draglint/callerCounts` on a big file is
/// bounded and a hover sent behind it is NOT queued behind it. Fixture: 150 routines sharing one name (Run), 800 call sites of it and 100
/// distinct routines. BOUNDED: callerCounts + hover cost under 3000 ms over a no-request control session; STILL RIGHT: R1 reports 1, R2
/// reports 0, Run at least 800, and every routine is reported; HOVER NOT QUEUED: the hover (id 3) is answered BEFORE callerCounts (id 2) while
/// initialize stays first and shutdown last.</summary>
/// <remarks>One test per Check line of the runner (10). The timing budget is the runner's default (3000 ms delta over its own control session).
/// Two scripted lsp sessions (stdin from a file, ids 1 / 2 / 3 / 4) on a scratch DB in a TC4Fx folder. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_caller_counts_perf_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2LspCallerCountsPerfGuardTest = class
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
    procedure T1LspCallerCountsPerfGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  CLASSES = 150;
  CALLS = 800;
  DISTINCT = 100;
  BUDGET_MS = 3000;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  ID_CB = 'callerCounts answered';
  ID_BOUND = 'callerCounts + hover cost under 3000 ms over the control session';
  ID_RUN = 'Run reports at least its 800 call sites';
  HOVER_COL = 4;

type
  /// <summary>One lsp session: the replies (messages with an id) in arrival order, the wall time.</summary>
  TSess = class
  public
    Res: TT4fRpcResult;
    Ms: Int64;
    function Order: TArray<Integer>;
    destructor Destroy; override;
  end;

function TSess.Order: TArray<Integer>;
begin
  Result:= nil;
  for var M: TJSONObject in Res.Messages do
    if M.GetValue('id') <> nil then
      Result:= Result + [M.GetValue<Integer>('id', -1)];
end;

destructor TSess.Destroy;
begin
  Res.Free;
  inherited Destroy;
end;

function Session(pFx: TC4Fx; const pDb, pUri: string; pRunCall: Integer; pWithWork: Boolean): TSess;
begin
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'));
  if pWithWork then
    Stdin:= Stdin + TT4fRpc.Frame(TT4fRpc.Msg(2, 'draglint/callerCounts', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(3, 'textDocument/hover', TT4fRpc.PosParams(pUri, pRunCall, HOVER_COL)));
  Stdin:= Stdin + TT4fRpc.Frame(TT4fRpc.Msg(4, 'shutdown', '{}'));
  Result:= TSess.Create;
  Result.Res:= TT4fRpc.Script(TS2.Exe, ['lsp', '--db', TT4fDb.Guard(pDb)], Stdin, pFx.Work, True);
  Result.Ms:= Result.Res.Proc.ElapsedMs;
end;

function CountAt(const pLines: TArray<string>; const pCounts: TJSONArray; const pDeclPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TS2.Rx(pLines[I], pDeclPattern) then
    begin
      var Hits: Integer:= 0;
      var N: Integer:= -1;
      if pCounts <> nil then
        for var E: TJSONValue in pCounts do
          if E.GetValue<Integer>('line', -1) = I then
          begin
            Inc(Hits);
            N:= E.GetValue<Integer>('count', -1);
          end;
      if Hits = 1 then
        Exit(N);
    end;
end;

procedure TDLT4fs2LspCallerCountsPerfGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2ccp');
  try
    var Sb: TStringBuilder:= TStringBuilder.Create;
    try
      Sb.Append('unit uPerf;'#10#10'interface'#10#10'type'#10);
      for var I: Integer:= 1 to CLASSES do
        Sb.Append('  TC').Append(I).Append(' = class'#10'  public'#10'    procedure Run;'#10'  end;'#10);
      Sb.Append('  TMany = class'#10'  public'#10);
      for var I: Integer:= 1 to DISTINCT do
        Sb.Append('    procedure R').Append(I).Append(';'#10);
      Sb.Append('  end;'#10#10'procedure Driver;'#10#10'implementation'#10#10);
      for var I: Integer:= 1 to CLASSES do
        Sb.Append('procedure TC').Append(I).Append('.Run;'#10'begin'#10'end;'#10#10);
      for var I: Integer:= 1 to DISTINCT do
        Sb.Append('procedure TMany.R').Append(I).Append(';'#10'begin'#10'end;'#10#10);
      Sb.Append('procedure Driver;'#10'var'#10'  C: TC1;'#10'  M: TMany;'#10'begin'#10'  M.R1;'#10);
      for var I: Integer:= 1 to CALLS do
        Sb.Append('  C.Run;'#10);
      Sb.Append('end;'#10#10'end.'#10);
      Fx.Put('src\uPerf.pas', Sb.ToString);
    finally
      Sb.Free;
    end;
    var Db: string:= Fx.P('perf.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('fixture indexed', FileExists(Db));
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uPerf.pas'));
    var Lines: TArray<string>:= Fx.Text('src\uPerf.pas').Replace(#13#10, #10).Split([#10]);
    var RunCall: Integer:= -1;
    for var I: Integer:= 0 to High(Lines) do
      if TS2.Rx(Lines[I], '^\s*C\.Run;') then
      begin
        RunCall:= I;
        Break;
      end;
    var Control: TSess:= Session(Fx, Db, Uri, RunCall, False);
    var Work: TSess:= Session(Fx, Db, Uri, RunCall, True);
    try
      var CcV: TJSONValue:= Work.Res.ResultOf(2);
      var Counts: TJSONArray:= nil;
      if CcV is TJSONObject then
        Counts:= TJSONObject(CcV).GetValue<TJSONArray>('counts', nil);
      var Delta: Int64:= Work.Ms - Control.Ms;
      FRec.Add(ID_CB, CcV is TJSONObject, 'cc result missing');
      FRec.Add(ID_BOUND, Delta < BUDGET_MS, Format('session=%d ms control=%d ms delta=%d ms', [Work.Ms, Control.Ms, Delta]));
      FRec.Add('R1 (called once) reports 1', CountAt(Lines, Counts, '^\s*procedure R1;') = 1, 'got=' + IntToStr(CountAt(Lines, Counts, '^\s*procedure R1;')));
      FRec.Add('R2 (never called) reports 0', CountAt(Lines, Counts, '^\s*procedure R2;') = 0, 'got=' + IntToStr(CountAt(Lines, Counts, '^\s*procedure R2;')));
      var RunCount: Integer:= CountAt(Lines, Counts, '^\s*procedure Run;');
      FRec.Add(ID_RUN, RunCount >= CALLS, 'got=' + IntToStr(RunCount));
      FRec.Add('CONTROL: every distinct routine is reported (more than one batch)', (Counts <> nil) and (Counts.Count >= CLASSES + DISTINCT),
        'entries=' + (if Counts = nil then '0' else IntToStr(Counts.Count)));
      var Order: TArray<Integer>:= Work.Order;
      var OrderS: string:= '';
      for var O: Integer in Order do
        OrderS:= OrderS + (if OrderS = '' then '' else ',') + IntToStr(O);
      FRec.Add('hover answered', Work.Res.Response(3) <> nil, 'order=' + OrderS);  // dl:ok magic-literal@5887 -- REVIEWED 2026-12-08 DTEST4F: JSON-RPC request id copied from the scripted session
      var I2, I3: Integer;
      I2:= -1;
      I3:= -1;
      for var K: Integer:= 0 to High(Order) do
      begin
        if Order[K] = 2 then
          I2:= K;
        if Order[K] = 3 then  // dl:ok magic-literal@a200 -- REVIEWED 2026-12-08 DTEST4F: JSON-RPC request id copied from the scripted session
          I3:= K;
      end;
      FRec.Add('hover (sent after callerCounts) is answered BEFORE it', (I3 >= 0) and (I2 >= 0) and (I3 < I2), 'reply order=' + OrderS);
      FRec.Add('CONTROL: initialize first and shutdown last (non-hover requests keep their order)',
        (Length(Order) >= 1) and (Order[0] = 1) and (Order[High(Order)] = 4), 'reply order=' + OrderS);  // dl:ok magic-literal@fd58 -- REVIEWED 2026-12-08 DTEST4F: JSON-RPC request ids copied from the scripted session
    finally
      Work.Free;
      Control.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2LspCallerCountsPerfGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2LspCallerCountsPerfGuardTest.T1LspCallerCountsPerfGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspCallerCountsPerfGuardCheck', [
    'fixture indexed', ID_CB, ID_BOUND, 'R1 (called once) reports 1', 'R2 (never called) reports 0', ID_RUN,
    'CONTROL: every distinct routine is reported (more than one batch)', 'hover answered', 'hover (sent after callerCounts) is answered BEFORE it',
    'CONTROL: initialize first and shutdown last (non-hover requests keep their order)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LspCallerCountsPerfGuardTest);

end.
