unit DLT.T4fs2.ImplementorsGuard;

/// <summary>Twin of run_implementors_guard.ps1 (the interface report, `implementors` verb, 1.40): on fixture tests\fixtures\ifrpt\IfFix.pas the
/// verb answers interface -> implementing classes (plain, via a derived interface, inherited, delegated), interface method -> answering
/// methods (resolution clause, override, inheritance), call / property sites (--uses), class -> interfaces, the empty-answer JSON shape,
/// the usage errors and text / dot / mermaid formats; the LSP textDocument/implementation, codeLens and draglint/callerCounts read the
/// same rows; `ask implementors` charts them; the MCP get_implementors tool and the corrected get_wiring text; T8 reads the worktree's own
/// src\cli index through a scratch copy and is SKIP-only when it is absent (as the runner).</summary>
/// <remarks>One test per Check line of the runner (48). Every engine call is spawned on a scratch DB in a TC4Fx folder; the lsp session and
/// the MCP session are scripted stdin-from-file (DLT.T4f.Common). Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_implementors_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2ImplementorsGuardTest = class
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
    procedure T1ImplementorsGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  REAL_CLI_DB = 'src\cli\_D-RAG\drag-lint.sqlite';
  ID_T8 = 'T8 src\cli: IParser.Parse -> the five parsers (TMarkdownParser since 1.47, TTextDocParser since 1.69)';
  ID_IMPL = 11;
  ID_LENS = 12;
  ID_COUNTS = 13;
  EXPECT_SEVEN = 'TDelegatingJob,TInheritedJob,TOverJob,TPlainJob,TRenamedJob,TSubJob,TVirtJob';
  SEVEN = 7;
  FIVE = 5;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';

type
  /// <summary>One `implementors ... --json` run (Ifr / IfrJson of the runner).</summary>
  TIfr = record
    Code: Integer;
    Text: string;
    J: TJSONObject;
  end;

  /// <summary>The script.</summary>
  TRun = class  // dl:ok high-response@faac -- REVIEWED 2026-12-08 DTEST4F: one script transcribed check for check from the runner; the checks share the scratch state
  strict private
    FFx: TC4Fx;
    FDb: string;
    FRec: TC4Rec;
  public
    constructor Create(pFx: TC4Fx; const pDb: string; pRec: TC4Rec);
    function Ifr(const pArgs: array of string): TIfr;
    function IfrJson(const pArgs: array of string): TIfr;
    procedure Go;
    procedure GoLsp;
    procedure GoAskAndMcp;
    procedure GoRealDb;
  end;

function Arr(pJ: TJSONObject; const pKey: string): TArray<TJSONObject>;
begin
  Result:= nil;
  if pJ = nil then
    Exit;
  var A: TJSONArray:= pJ.GetValue<TJSONArray>(pKey, nil);
  if A = nil then
    Exit;
  for var V: TJSONValue in A do
    if V is TJSONObject then
      Result:= Result + [TJSONObject(V)];
end;

function S(pO: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if pO <> nil then
    Result:= pO.GetValue<string>(pKey, '');
end;

function N(pO: TJSONObject; const pKey: string): Integer;
begin
  Result:= -1;
  if pO <> nil then
    Result:= pO.GetValue<Integer>(pKey, -1);
end;

function Last(const pDotted: string; pCount: Integer): string;
begin
  var P: TArray<string>:= pDotted.Split(['.']);
  Result:= '';
  for var I: Integer:= Length(P) - pCount to High(P) do
    if I >= 0 then
      Result:= Result + (if Result = '' then '' else '.') + P[I];
end;

function Names(const pRows: TArray<TJSONObject>; const pField: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var R: TJSONObject in pRows do
      L.Add(Last(S(R, pField), 1));
    L.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

function EndsDot(const pText, pTail: string): Boolean;
begin
  Result:= pText.ToLower.EndsWith('.' + pTail.ToLower);
end;

function Has(const pText, pPart: string): Boolean;
begin
  Result:= pText.ToLower.Contains(pPart.ToLower);
end;

function Pick(const pRows: TArray<TJSONObject>; const pTail: string): TJSONObject;
begin
  Result:= nil;
  for var R: TJSONObject in pRows do
    if EndsDot(S(R, 'class'), pTail) then
      Exit(R);
end;

constructor TRun.Create(pFx: TC4Fx; const pDb: string; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FDb:= TT4fDb.Guard(pDb);
  FRec:= pRec;
end;

function TRun.Ifr(const pArgs: array of string): TIfr;
begin
  var A: TArray<string>:= ['implementors'];
  for var X: string in pArgs do
    A:= A + [X];
  A:= A + ['--db', FDb];
  var R: TDLProcResult:= TS2.Go(FFx, A);
  Result.Code:= R.ExitCode;
  Result.Text:= R.Both;
  Result.J:= nil;
end;

function TRun.IfrJson(const pArgs: array of string): TIfr;
begin
  var A: TArray<string>:= nil;
  for var X: string in pArgs do
    A:= A + [X];
  A:= A + ['--json'];
  Result:= Ifr(A);
  Result.J:= TS2.Obj(Result.Text);
end;

procedure TRun.Go;
begin
  var Names7: string;
  // ---- T1
  var R: TIfr:= IfrJson(['--target', 'IJob']);
  try
    FRec.Add('T1 exit 0', R.Code = 0, R.Text);
    var Impl: TArray<TJSONObject>:= Arr(R.J, 'implementors');
    Names7:= Names(Impl, 'class');
    FRec.Add('T1 exactly the seven implementors', Names7 = EXPECT_SEVEN, Names7);
    FRec.Add('T1 control: TBaseJob / TNotAJob absent', not Names7.Contains('TBaseJob') and not Names7.Contains('TNotAJob'), Names7);
    var Inh: TJSONObject:= Pick(Impl, 'TInheritedJob');
    FRec.Add('T1 TInheritedJob how=via IJobEx', (S(Inh, 'how') = 'via') and EndsDot(S(Inh, 'via'), 'IJobEx'), S(Inh, 'how') + ' ' + S(Inh, 'via'));
    var Sub: TJSONObject:= Pick(Impl, 'TSubJob');
    FRec.Add('T1 TSubJob how=inherited from TPlainJob', (S(Sub, 'how') = 'inherited') and EndsDot(S(Sub, 'via'), 'TPlainJob'), S(Sub, 'how') + ' ' + S(Sub, 'via'));
    var Del: TJSONObject:= Pick(Impl, 'TDelegatingJob');
    FRec.Add('T1 TDelegatingJob how=delegated by Inner', (S(Del, 'how') = 'delegated') and EndsDot(S(Del, 'via'), 'Inner'), S(Del, 'how') + ' ' + S(Del, 'via'));
  finally
    R.J.Free;
  end;
  // ---- T2 / T3
  R:= IfrJson(['--target', 'IJob.Execute']);
  try
    FRec.Add('T2 exit 0', R.Code = 0, R.Text);
    var Impl: TArray<TJSONObject>:= Arr(R.J, 'implementors');
    FRec.Add('T2 seven answered', Length(Impl) = SEVEN, Names(Impl, 'class'));
    var Inh: TJSONObject:= Pick(Impl, 'TInheritedJob');
    FRec.Add('T2 TInheritedJob answered by TBaseJob.Execute', EndsDot(S(Inh, 'method'), 'TBaseJob.Execute') and EndsDot(S(Inh, 'declared_in'), 'TBaseJob'), S(Inh, 'method'));
    FRec.Add('T2 TSubJob answered by TPlainJob.Execute', EndsDot(S(Pick(Impl, 'TSubJob'), 'method'), 'TPlainJob.Execute'), S(Pick(Impl, 'TSubJob'), 'method'));
    FRec.Add('T2 TOverJob answered by its own override', EndsDot(S(Pick(Impl, 'TOverJob'), 'method'), 'TOverJob.Execute'), S(Pick(Impl, 'TOverJob'), 'method'));
    FRec.Add('T2 control: TVirtJob answered by TVirtJob.Execute', EndsDot(S(Pick(Impl, 'TVirtJob'), 'method'), 'TVirtJob.Execute'), S(Pick(Impl, 'TVirtJob'), 'method'));
    FRec.Add('T2 control: TBaseJob not an implementor', Pick(Impl, 'TBaseJob') = nil);
    var Del: TJSONObject:= Pick(Impl, 'TDelegatingJob');
    FRec.Add('T2 TDelegatingJob answered by delegation (property Inner), nothing unanswered',
      (Length(Arr(R.J, 'unanswered')) = 0) and (S(Del, 'how') = 'delegated') and EndsDot(S(Del, 'via'), 'TDelegatingJob.Inner'), R.Text);
    var RJ: TJSONObject:= Pick(Impl, 'TRenamedJob');
    FRec.Add('T3 resolution clause names RunJob', EndsDot(S(RJ, 'method'), 'TRenamedJob.RunJob'), S(RJ, 'method'));
    FRec.Add('T3 clause edge certain, labelled Execute = RunJob', (S(RJ, 'confidence') = 'certain') and Has(S(RJ, 'note'), 'Execute = RunJob'),
      S(RJ, 'confidence') + ' ' + S(RJ, 'note'));
    FRec.Add('T3 control: phantom TRenamedJob.Execute never printed', not TS2.Rx(R.Text, 'TRenamedJob\.Execute'));
    var Sites: TArray<TJSONObject>:= Arr(R.J, 'sites');
    FRec.Add('T4 IJob.Execute: 1 call site in UseIt', (N(R.J, 'sites_total') = 1) and (Length(Sites) > 0) and (S(Sites[0], 'mode') = 'call') and
      EndsDot(S(Sites[0], 'enclosing'), 'UseIt'), R.Text);
  finally
    R.J.Free;
  end;
  // ---- T4: property and implementor sites
  R:= IfrJson(['--target', 'IJob.Name']);
  try
    var Sites: TArray<TJSONObject>:= Arr(R.J, 'sites');
    FRec.Add('T4 IJob.Name: 1 read', (R.Code = 0) and (N(R.J, 'sites_total') = 1) and (Length(Sites) > 0) and (S(Sites[0], 'mode') = 'read'), R.Text);
  finally
    R.J.Free;
  end;
  R:= IfrJson(['--target', 'TPlainJob.Execute']);
  try
    var Impl: TArray<TJSONObject>:= Arr(R.J, 'implementors');
    FRec.Add('T4 implementor answers IJob.Execute', (R.Code = 0) and (Length(Impl) = 1) and EndsDot(S(Impl[0], 'member'), 'IJob.Execute'), R.Text);
    FRec.Add('T4 control: no sites without --uses', N(R.J, 'sites_total') = 0);
  finally
    R.J.Free;
  end;
  R:= IfrJson(['--target', 'TPlainJob.Execute', '--uses']);
  try
    var Sites: TArray<TJSONObject>:= Arr(R.J, 'sites');
    FRec.Add('T4 --uses: the interface site, via IJob.Execute', (N(R.J, 'sites_total') = 1) and (Length(Sites) > 0) and EndsDot(S(Sites[0], 'via'), 'IJob.Execute'), R.Text);
  finally
    R.J.Free;
  end;
  // ---- T5
  R:= IfrJson(['--target', 'TInheritedJob']);
  try
    var M: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var X: TJSONObject in Arr(R.J, 'implementors') do
        M.AddOrSetValue(Last(S(X, 'member'), 2), Last(S(X, 'method'), 2));
      var V1, V2: string;
      M.TryGetValue('IJobEx.Cancel', V1);
      M.TryGetValue('IJob.Execute', V2);
      FRec.Add('T5 IJobEx.Cancel -> TInheritedJob.Cancel', SameText(V1, 'TInheritedJob.Cancel'), V1);
      FRec.Add('T5 IJob.Execute -> TBaseJob.Execute (inherited)', SameText(V2, 'TBaseJob.Execute'), V2);
      FRec.Add('T5 three members, none unanswered', (M.Count = 3) and (Length(Arr(R.J, 'unanswered')) = 0));  // dl:ok magic-literal@1b40 -- REVIEWED 2026-12-08 DTEST4F: expected fixture count copied from the runner check
    finally
      M.Free;
    end;
  finally
    R.J.Free;
  end;
  R:= IfrJson(['--target', 'TDelegatingJob']);
  try
    var Cnt: Integer:= 0;
    for var X: TJSONObject in Arr(R.J, 'implementors') do
      if (S(X, 'how') = 'delegated') and EndsDot(S(X, 'via'), 'Inner') then
        Inc(Cnt);
    FRec.Add('T5 TDelegatingJob: both members delegated to Inner', (Length(Arr(R.J, 'unanswered')) = 0) and (Cnt = 2), R.Text);
  finally
    R.J.Free;
  end;
  // ---- T7
  R:= IfrJson(['--target', 'TNotAJob']);
  try
    FRec.Add('T7 empty answer: exit 0, schema, every array present', (R.Code = 0) and (S(R.J, 'schema') = 'implementors/1') and
      TS2.Rx(R.Text, '"implementors":\[\]') and TS2.Rx(R.Text, '"unanswered":\[\]') and TS2.Rx(R.Text, '"sites":\[\]') and TS2.Rx(R.Text, '"notes":\[\]'), R.Text);
  finally
    R.J.Free;
  end;
  // ---- usage / errors / formats
  var Xr: TIfr:= Ifr(['--target', 'INoSuchThing']);
  FRec.Add('E1 unknown target: exit 1', Xr.Code = 1, Xr.Text);
  Xr:= Ifr(['--target', 'Execute']);
  FRec.Add('E2 ambiguous bare name: exit 2, candidates listed', (Xr.Code = 2) and TS2.Rx(Xr.Text, 'TPlainJob\.Execute'), Xr.Text);
  Xr:= Ifr(['--target', 'IJob', '--format', 'xml']);
  FRec.Add('E3 bad --format: exit 2', Xr.Code = 2, Xr.Text);
  Xr:= Ifr(['--target', 'IJob.Execute']);
  FRec.Add('F1 text: heading and clause label', TS2.Rx(Xr.Text, 'implementors \(7\):') and TS2.Rx(Xr.Text, 'resolution clause \(Execute = RunJob\)') and
    not TS2.Rx(Xr.Text, 'not answered'), Xr.Text);
  Xr:= Ifr(['--target', 'IJob', '--format', 'dot']);
  FRec.Add('F2 dot chart', (Xr.Code = 0) and TS2.Rx(Xr.Text, '(?m)^digraph implementors') and TS2.Rx(Xr.Text, 'TSubJob'), Xr.Text);
  Xr:= Ifr(['--target', 'IJob', '--format', 'mermaid']);
  FRec.Add('F3 mermaid chart', (Xr.Code = 0) and TS2.Rx(Xr.Text, '(?m)^flowchart LR'), Xr.Text);
end;

procedure TRun.GoLsp;
begin
  var Fx: string:= FFx.P('src\IfFix.pas');
  var FL: TArray<string>:= FFx.Text('src\IfFix.pas').Replace(#13#10, #10).Split([#10]);
  var LineOf: TFunc<string, Integer>:=
    function(pPat: string): Integer
    begin
      Result:= -1;
      for var I: Integer:= 0 to High(FL) do
        if TS2.Rx(FL[I], pPat) then
          Exit(I);
    end;
  var LDecl: Integer:= LineOf('^\s+procedure Execute;$');
  var Want: TList<Integer>:= TList<Integer>.Create;
  try
    for var P: string in ['^procedure TPlainJob\.Execute;', '^procedure TRenamedJob\.RunJob;', '^procedure TBaseJob\.Execute;',
      '^procedure TVirtJob\.Execute;', '^procedure TOverJob\.Execute;'] do
      Want.Add(LineOf(P));
    Want.Sort;
    var Uri: string:= 'file:///' + Fx.Replace('\', '/');
    var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_IMPL, 'textDocument/implementation', TT4fRpc.PosParams(Uri, LDecl, FL[LDecl].IndexOf('Execute') + 1))) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_LENS, 'textDocument/codeLens', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(ID_COUNTS, 'draglint/callerCounts', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}'));
    var R: TT4fRpcResult:= TT4fRpc.Script(TS2.Exe, ['lsp', '--db', FDb], Stdin, FFx.Work, True);
    try
      var Got: TList<Integer>:= TList<Integer>.Create;
      try
        var Res: TJSONValue:= R.ResultOf(ID_IMPL);
        if Res is TJSONArray then
          for var V: TJSONValue in TJSONArray(Res) do
            Got.Add(V.GetValue<Integer>('range.start.line', -1));
        Got.Sort;
        var GotS, WantS: string;
        GotS:= '';
        WantS:= '';
        for var G: Integer in Got do
          GotS:= GotS + (if GotS = '' then '' else ',') + IntToStr(G);
        for var G: Integer in Want do
          WantS:= WantS + (if WantS = '' then '' else ',') + IntToStr(G);
        FRec.Add('T6 LSP implementation of IJob.Execute = the five answering bodies', GotS = WantS, 'got=' + GotS + ' want=' + WantS);
        FRec.Add('T6 control: not the phantom clause line, not TNotAJob', not Got.Contains(LineOf('IJob\.Execute = RunJob')) and
          not Got.Contains(LineOf('^procedure TNotAJob\.Execute;')));
      finally
        Got.Free;
      end;
      var LIJob: Integer:= LineOf('^\s+IJob = interface');
      var OnIJob, OnExec, OnClass: Integer;
      var TitleIJob, TitleExec: string;
      OnIJob:= 0;
      OnExec:= 0;
      OnClass:= 0;
      var LClass: Integer:= LineOf('^\s+TNotAJob = class');
      var Lens: TJSONValue:= R.ResultOf(ID_LENS);
      if Lens is TJSONArray then
        for var V: TJSONValue in TJSONArray(Lens) do
          if V.GetValue<string>('command.command', '') = 'draglint.showImplementors' then
          begin
            var Ln: Integer:= V.GetValue<Integer>('range.start.line', -1);
            if Ln = LIJob then
            begin
              Inc(OnIJob);
              TitleIJob:= V.GetValue<string>('command.title', '');
            end;
            if Ln = LDecl then
            begin
              Inc(OnExec);
              TitleExec:= V.GetValue<string>('command.title', '');
            end;
            if Ln = LClass then
              Inc(OnClass);
          end;
      FRec.Add('L1 codeLens: "7 implementors" above IJob', (OnIJob = 1) and (TitleIJob = '7 implementors'), TitleIJob);
      FRec.Add('L1 codeLens: "5 implementors" above IJob.Execute (distinct answering methods)', (OnExec = 1) and (TitleExec = '5 implementors'), TitleExec);
      FRec.Add('L1 control: no implementors lens on a class line', OnClass = 0);
      var CC: TJSONValue:= R.ResultOf(ID_COUNTS);
      var CcCount, CcHits: Integer;
      CcCount:= -1;
      CcHits:= 0;
      if CC is TJSONObject then
      begin
        var Imp: TJSONValue:= TJSONObject(CC).GetValue('implementors');
        if Imp is TJSONArray then
          for var V: TJSONValue in TJSONArray(Imp) do
            if V.GetValue<Integer>('line', -1) = LIJob then
            begin
              Inc(CcHits);
              CcCount:= V.GetValue<Integer>('count', -1);
            end;
        FRec.Add('L2 draglint/callerCounts carries implementors (plugin lens)', (CcHits = 1) and (CcCount = SEVEN) and (TJSONObject(CC).GetValue('counts') <> nil),
          TS2.Cut(CC.ToJSON));
      end
      else
        FRec.Add('L2 draglint/callerCounts carries implementors (plugin lens)', False, 'no result object');
    finally
      R.Free;
    end;
  finally
    Want.Free;
  end;
end;

procedure TRun.GoAskAndMcp;
begin
  var AskOut: string:= FFx.P('ask');
  var AR: TDLProcResult:= TS2.Go(FFx, ['ask', 'implementors', '--target', 'IJob.Execute', '--db', FDb, '--plain', '--out-root', AskOut, '--allow-stale']);
  var A: string:= AR.Both;
  var AExit: Integer:= AR.ExitCode;
  // The runner fails A1 on a machine without Graphviz (ask needs dot); the twin SKIPs by data there, so the area gate is host-independent.
  FRec.Add('A1 ask implementors: exit 0, 7 implementors, rows anchored (RunJob, TOverJob.Execute)', (A.Contains('Graphviz dot not found')) or ((AExit = 0) and
    TS2.Rx(A, 'CHART implementors IJob\.Execute -- 7 implementors') and TS2.Rx(A, 'TRenamedJob\.RunJob @IfFix\.pas:\d+') and
    TS2.Rx(A, 'TOverJob\.Execute @IfFix\.pas:\d+')), TS2.Cut(A));
  var B: TDLProcResult:= TS2.Go(FFx, ['ask', 'implementors', '--target', 'INoSuchThing', '--db', FDb, '--plain', '--out-root', AskOut, '--allow-stale']);
  FRec.Add('A1 control: an unknown target is refused (exit 1)', B.ExitCode = 1, B.Both);
  // ---- M1 / M2
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TS2.Exe, FFx.Work, FDb, [
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
    '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}',
    '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"get_implementors","arguments":{"qname":"IJob.Execute"}}}',
    '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"get_implementors","arguments":{"qname":"INoSuchThing"}}}'], []);
  try
    var GiCount, GwCount: Integer;
    var GiReq: Boolean;
    var GwDesc: string;
    GiCount:= 0;
    GwCount:= 0;
    GiReq:= False;
    GwDesc:= '';
    var Res2: TJSONValue:= R.ResultOf(2);
    if Res2 is TJSONObject then
    begin
      var Tools: TJSONValue:= TJSONObject(Res2).GetValue('tools');
      if Tools is TJSONArray then
        for var T: TJSONValue in TJSONArray(Tools) do
        begin
          if T.GetValue<string>('name', '') = 'get_implementors' then
          begin
            Inc(GiCount);
            var Req: TJSONValue:= T.FindValue('inputSchema.required');
            if Req is TJSONArray then
              for var Q: TJSONValue in TJSONArray(Req) do
                if Q.Value = 'qname' then
                  GiReq:= True;
          end;
          if T.GetValue<string>('name', '') = 'get_wiring' then
          begin
            Inc(GwCount);
            GwDesc:= T.GetValue<string>('description', '');
          end;
        end;
    end;
    FRec.Add('M1 tools/list carries get_implementors', (GiCount = 1) and GiReq);
    FRec.Add('M1 get_wiring no longer claims "who implements IFoo"; points at get_implementors',
      (GwCount = 1) and not TS2.Rx(GwDesc, 'who implements') and TS2.Rx(GwDesc, 'get_implementors'), GwDesc);
    var Txt: string:= '';
    var Res3: TJSONValue:= R.ResultOf(3);  // dl:ok magic-literal@79a6 -- REVIEWED 2026-12-08 DTEST4F: JSON-RPC request id copied from the scripted session
    if Res3 is TJSONObject then
      Txt:= Res3.GetValue<string>('content[0].text', '');
    FRec.Add('M2 get_implementors IJob.Execute: implementors/1 naming RunJob', TS2.Rx(Txt, 'implementors/1') and TS2.Rx(Txt, 'TRenamedJob\.RunJob'), TS2.Cut(Txt));
    var Rep4: TJSONObject:= R.Response(4);  // dl:ok magic-literal@68e5 -- REVIEWED 2026-12-08 DTEST4F: JSON-RPC request id copied from the scripted session
    var IsErr: Boolean:= False;
    if Rep4 <> nil then
      IsErr:= (Rep4.GetValue('error') <> nil) or (Rep4.FindValue('result.isError') is TJSONTrue);
    FRec.Add('M2 control: unknown target is an error, not an empty answer', IsErr);
  finally
    R.Free;
  end;
end;

procedure TRun.GoRealDb;
begin
  var Real: string:= TDLPaths.Repo(REAL_CLI_DB);
  if not FileExists(Real) then
  begin
    FRec.Add(ID_T8, True, 'SKIP no src\cli index');
    Exit;
  end;
  var Copy: string:= TT4fDb.ScratchCopy(Real, FFx.P('realcopy'));
  var Outp: string:= TS2.Txt(FFx, ['implementors', '--target', 'DRagLint.Core.Interfaces.IParser.Parse', '--db', TT4fDb.Guard(Copy), '--json']);
  var J: TJSONObject:= TS2.Obj(Outp);
  try
    var Nm: string:= Names(Arr(J, 'implementors'), 'class');
    FRec.Add(ID_T8, Nm = 'TDelphi13Parser,TDFMParser,TFirebirdSqlParser,TMarkdownParser,TTextDocParser', Nm);
  finally
    J.Free;
  end;
end;

procedure TDLT4fs2ImplementorsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2impl');
  try
    TTwinKit.CopyOne(Fx, 'tests\fixtures\ifrpt\IfFix.pas', 'src');
    var Db: string:= Fx.P('fx.sqlite');
    var Code: Integer:= TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('fixture indexed', (Code = 0) and FileExists(Db), 'exit ' + IntToStr(Code));
    var Run: TRun:= TRun.Create(Fx, Db, FRec);
    try
      Run.Go;
      Run.GoLsp;
      Run.GoAskAndMcp;
      Run.GoRealDb;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2ImplementorsGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2ImplementorsGuardTest.T1ImplementorsGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ImplementorsGuardCheck', [
    'fixture indexed', 'T1 exit 0', 'T1 exactly the seven implementors', 'T1 control: TBaseJob / TNotAJob absent', 'T1 TInheritedJob how=via IJobEx',
    'T1 TSubJob how=inherited from TPlainJob', 'T1 TDelegatingJob how=delegated by Inner', 'T2 exit 0', 'T2 seven answered',
    'T2 TInheritedJob answered by TBaseJob.Execute', 'T2 TSubJob answered by TPlainJob.Execute', 'T2 TOverJob answered by its own override',
    'T2 control: TVirtJob answered by TVirtJob.Execute', 'T2 control: TBaseJob not an implementor',
    'T2 TDelegatingJob answered by delegation (property Inner), nothing unanswered', 'T3 resolution clause names RunJob',
    'T3 clause edge certain, labelled Execute = RunJob', 'T3 control: phantom TRenamedJob.Execute never printed', 'T4 IJob.Execute: 1 call site in UseIt',
    'T4 IJob.Name: 1 read', 'T4 implementor answers IJob.Execute', 'T4 control: no sites without --uses', 'T4 --uses: the interface site, via IJob.Execute',
    'T5 IJobEx.Cancel -> TInheritedJob.Cancel', 'T5 IJob.Execute -> TBaseJob.Execute (inherited)', 'T5 three members, none unanswered',
    'T5 TDelegatingJob: both members delegated to Inner', 'T7 empty answer: exit 0, schema, every array present', 'E1 unknown target: exit 1',
    'E2 ambiguous bare name: exit 2, candidates listed', 'E3 bad --format: exit 2', 'F1 text: heading and clause label', 'F2 dot chart', 'F3 mermaid chart',
    'T6 LSP implementation of IJob.Execute = the five answering bodies', 'T6 control: not the phantom clause line, not TNotAJob',
    'L1 codeLens: "7 implementors" above IJob', 'L1 codeLens: "5 implementors" above IJob.Execute (distinct answering methods)',
    'L1 control: no implementors lens on a class line', 'L2 draglint/callerCounts carries implementors (plugin lens)',
    'A1 ask implementors: exit 0, 7 implementors, rows anchored (RunJob, TOverJob.Execute)', 'A1 control: an unknown target is refused (exit 1)',
    'M1 tools/list carries get_implementors', 'M1 get_wiring no longer claims "who implements IFoo"; points at get_implementors',
    'M2 get_implementors IJob.Execute: implementors/1 naming RunJob', 'M2 control: unknown target is an error, not an empty answer', ID_T8]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2ImplementorsGuardTest);

end.
