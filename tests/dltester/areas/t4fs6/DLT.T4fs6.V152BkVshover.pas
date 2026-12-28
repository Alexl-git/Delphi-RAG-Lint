unit DLT.T4fs6.V152BkVshover;

/// <summary>Twin of run_v152_BK-VSHOVER.ps1 (lane v152 BK-VSHOVER): B32 deferred hover for VS Code, B43 the drag-lint.disableRule code action and
/// B51 the hover writer list. Server side over LSP textDocument/hover (the request VS Code sends): P1 an unannounced hover is whole and slow (the
/// injected-slow control); V1 after draglint/deferHover the first hover is fast and carries the 'computing...' placeholder; V2 the second is whole;
/// V3 $/cancelRequest and V4 a move abandon a running second step with -32800; S1/S2 the writer list ('Set by:' rows and 'and 2 more', absent in
/// the fast step); A1 codeAction offers disable in this unit / project last, with [rule, scope, file, line]; S3 HoverModel reads the index path
/// through ISymbolStore.DbPath. Client side as static text: W1 the client's method / placeholder equal the server's, W2 extension.js registers the
/// command and announces before asking.</summary>
/// <remarks>23 tests, 1:1 with the twinned Check lines. EDITOR-ONLY (node, never run): R1 (the client's fastPart / remainder over the real replies),
/// N1 (deferredhover.test.js, disablerule.test.js), E1 (lib\disablerule.js argv against `rules disable`). One live `lsp --db` session over TT4fPipe
/// (TS6Live) on a scratch fixture. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-VSHOVER.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V152BkVshoverTest = class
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
    procedure T1V152BkVshoverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_IDX = 'fixture indexed';
  ID_INIT = 'engine initialized';
  ID_P1A = 'P1 unannounced hover: whole markdown (Called from, no placeholder)';
  ID_P1B = 'P1 unannounced hover took the injected slow time (>= 1400 ms)';
  ID_V1A = 'V1 announced first hover answered < 300 ms';
  ID_V1B = 'V1 the markdown carries the placeholder and no facts yet';
  ID_V2A = 'V2 second hover: the whole markdown (Called from, no placeholder)';
  ID_V2B = 'V2 the whole answer took the injected slow time (>= 1400 ms)';
  ID_R1A = 'R1 fast part shown: no placeholder, footer kept';
  ID_R1B = 'R1 companion part: the Called from fact, no footer repeated';
  ID_N1P = 'N1 node on PATH';
  ID_N1D = 'N1 deferredhover.test.js passes';
  ID_N1X = 'N1 disablerule.test.js passes';
  ID_E1L = 'E1 lib\disablerule.js exists';
  ID_E1UA = 'E1 unit scope: the engine accepts the extension''s argv (exit 0) and writes the override';
  ID_E1UB = 'E1 unit scope: describeResult reads the engine''s --json answer as done';
  ID_E1PA = 'E1 project scope: the engine accepts the extension''s argv (exit 0) and writes the override';
  ID_E1PB = 'E1 project scope: describeResult reads the engine''s --json answer as done';
  VS_DIR = 'editors\vscode\drag-lint\';
  ID_V3 = 'V3 cancelRequest: -32800 within 300 ms';
  ID_V4A = 'V4 a move abandons the second step (-32800)';
  ID_V4B = 'V4 the new position gets its fast step';
  ID_S1A = 'S1 whole hover on GCount lists 5 Set by: rows';
  ID_S1B = 'S1 ... and ''Set by: and 2 more''';
  ID_S2 = 'S2 the fast step has no Set by: line';
  ID_A1A = 'A1 code actions offer drag-lint.disableRule for unit and project';
  ID_A1B = 'A1 the disable actions come LAST (Fix finding applies the first quickfix)';
  ID_A1C = 'A1 arguments are [rule, scope, file, line(1-based)]';
  ID_S3A = 'S3 HoverModel no longer reads FConn by RTTI';
  ID_S3B = 'S3 the index path comes from a DbPath accessor declared in Core.Interfaces';
  ID_W1A = 'W1 DEFER_METHOD in lib\deferredhover.js equals the server''s DEFER_HOVER_METHOD';
  ID_W1B = 'W1 PLACEHOLDER in lib\deferredhover.js equals the server''s DEFERRED_PLACEHOLDER';
  ID_W2A = 'W2 extension.js registers drag-lint.disableRule';
  ID_W2B = 'W2 provideHover middleware announces (deferHover) before it asks (next)';
  SLOW_MS = 1500;
  FAST_MS = 300;
  CANCEL_MS = 300;
  PLACEHOLDER = 'computing...';
  WAIT_MS = 30000;
  INIT_WAIT_MS = 60000;
  HOVER_WAIT_MS = 60000;
  CANCELLED = -32800;
  SET_BY_ROWS = 5;
  ARG_COUNT = 4;
  CLIENT_DEFER = 'editors\vscode\drag-lint\lib\deferredhover.js';
  CLIENT_EXT = 'editors\vscode\drag-lint\extension.js';
  SERVER = 'src\lsp\DRagLint.LSP.Deferred.pas';
  HOVER_MODEL = 'src\query\DRagLint.Query.HoverModel.pas';
  CORE_IFACE = 'src\core\DRagLint.Core.Interfaces.pas';
  W2B_RX = 'provideHover:\s*async \(document, position, token, next\) =>.*?sendNotification\(deferredhover\.DEFER_METHOD.*?next\(document, position, token\)';
  SRC = 'unit uVsHover;'#10#10'interface'#10#10'type'#10'  TWorker = class'#10'  public'#10'    procedure Target;'#10'    procedure Other;'#10 +
    '    procedure CallerA;'#10'    procedure CallerB;'#10'  end;'#10#10'var'#10'  GCount: Integer;'#10#10'procedure W1;'#10'procedure W2;'#10'procedure W3;'#10 +
    'procedure W4;'#10'procedure W5;'#10'procedure W6;'#10'procedure W7;'#10#10'implementation'#10#10'procedure TWorker.Target;'#10'begin'#10'end;'#10#10 +
    'procedure TWorker.Other;'#10'begin'#10'end;'#10#10'procedure TWorker.CallerA;'#10'begin'#10'  Target;'#10'end;'#10#10'procedure TWorker.CallerB;'#10'begin'#10 +
    '  Target;'#10'end;'#10#10'procedure W1;'#10'begin'#10'  GCount:= 1;'#10'end;'#10#10'procedure W2;'#10'begin'#10'  GCount:= 2;'#10'end;'#10#10 +
    'procedure W3;'#10'begin'#10'  GCount:= 3;'#10'end;'#10#10'procedure W4;'#10'begin'#10'  GCount:= 4;'#10'end;'#10#10'procedure W5;'#10'begin'#10'  GCount:= 5;'#10 +
    'end;'#10#10'procedure W6;'#10'begin'#10'  GCount:= 6;'#10'end;'#10#10'procedure W7;'#10'begin'#10'  GCount:= 7;'#10'end;'#10#10'end.'#10;

type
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
  pCtx.Live.Send(TT4fRpc.Msg(pId, 'textDocument/hover', ParamsAt(pCtx, pLine, pChar)));
end;

/// <summary>The runners' HoverMd: result.contents.value of the kept reply ('' when none).</summary>
function HoverMd(const pCtx: TCtx; pIndex: Integer): string;
begin
  Result:= '';
  var R: TJSONObject:= pCtx.Live.Res(pIndex);
  if R <> nil then
    Result:= R.GetValue<string>('contents.value', '');
end;

function Whole(const pMd: string): Boolean;
begin
  Result:= pMd.Contains('Called from') and not pMd.Contains(PLACEHOLDER);
end;

function SetByRows(const pMd: string): Integer;
begin
  Result:= 0;
  for var L: string in pMd.Split([#10]) do
    if TS6.Has(L, 'Set by: [A-Za-z]') and not TS6.Has(L, 'and \d+ more') then
      Inc(Result);
end;

procedure DisableChecks(pRec: TC4Rec; const pCtx: TCtx; const pFile: string; pLine: Integer);
begin
  var Diag: string:= Format('{"range":{"start":{"line":%d,"character":0},"end":{"line":%d,"character":5}},"severity":2,"code":"empty-except","source":"drag-lint","message":"x"}',
    [pLine, pLine]);
  pCtx.Live.Send(TT4fRpc.Msg(30, 'textDocument/codeAction', '{"textDocument":' + pCtx.Td + ',"range":{"start":{"line":' + IntToStr(pLine) +
    ',"character":0},"end":{"line":' + IntToStr(pLine) + ',"character":5}},"context":{"diagnostics":[' + Diag + ']}}'));
  var R30: Integer:= pCtx.Live.WaitId(30, WAIT_MS);  // dl:ok magic-literal@ba34 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  var Arr: TJSONValue:= (if R30 >= 0 then pCtx.Live.Item(R30).O.GetValue('result') else nil);
  var Scopes: string:= '';
  var Count: Integer:= 0;
  var FirstDis: Integer:= -1;
  var LastOther: Integer:= -1;
  var A0: TJSONArray:= nil;
  var Titles: string:= '';
  if Arr is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(Arr).Count - 1 do
    begin
      var E: TJSONValue:= TJSONArray(Arr).Items[I];
      Titles:= Titles + E.GetValue<string>('title', '') + ' | ';
      if E.GetValue<string>('command.command', '') = 'drag-lint.disableRule' then
      begin
        var Args: TJSONArray:= E.GetValue<TJSONArray>('command.arguments', nil);
        Inc(Count);
        if FirstDis < 0 then
        begin
          FirstDis:= I;
          A0:= Args;
        end;
        if (Args <> nil) and (Args.Count > 1) then
          Scopes:= Scopes + Args.Items[1].Value + ',';
      end
      else
        LastOther:= I;
    end;
  pRec.Add(ID_A1A, (Count = 2) and Scopes.Contains('unit,') and Scopes.Contains('project,'), pCtx.Live.RawAt(R30));
  pRec.Add(ID_A1B, (FirstDis >= 0) and (LastOther >= 0) and (FirstDis > LastOther), 'order=' + Titles);
  pRec.Add(ID_A1C, (A0 <> nil) and (A0.Count = ARG_COUNT) and (A0.Items[0].Value = 'empty-except') and SameText(A0.Items[2].Value, pFile) and
    (StrToIntDef(A0.Items[3].Value, -1) = pLine + 1), 'args=' + (if A0 = nil then '' else A0.ToJSON));
end;

procedure SourcePins(pRec: TC4Rec);
begin
  var Hm: string:= TS6.Repo(HOVER_MODEL);
  var Ci: string:= TS6.Repo(CORE_IFACE);
  pRec.Add(ID_S3A, not Hm.Contains('GetField(''FConn'')') and not Hm.Contains('System.Rtti'));
  pRec.Add(ID_S3B, TS6.Has(Ci, '(?m)^\s*function DbPath: string;') and Hm.Contains('.DbPath'));
  var Df: string:= TS6.Repo(SERVER);
  var Dh: string:= TS6.Repo(CLIENT_DEFER);
  var B1: string:= TS6.ConstText(Df, 'DEFER_HOVER_METHOD');
  var A1: string:= (if TS6.Has(Dh, '(?m)^const DEFER_METHOD = ''([^'']*)'';') then TRegEx.Match(Dh, '(?m)^const DEFER_METHOD = ''([^'']*)'';').Groups[1].Value else '');
  pRec.Add(ID_W1A, (A1 <> '') and (A1 = B1), 'client=' + A1 + ' server=' + B1);
  var B2: string:= TS6.ConstText(Df, 'DEFERRED_PLACEHOLDER');
  var A2: string:= (if TS6.Has(Dh, '(?m)^const PLACEHOLDER = ''([^'']*)'';') then TRegEx.Match(Dh, '(?m)^const PLACEHOLDER = ''([^'']*)'';').Groups[1].Value else '');
  pRec.Add(ID_W1B, (A2 <> '') and (A2 = B2), 'client=' + A2 + ' server=' + B2);
  var Ext: string:= TS6.Repo(CLIENT_EXT);
  pRec.Add(ID_W2A, TS6.Has(Ext, 'registerCommand\(disablerule\.COMMAND'));
  pRec.Add(ID_W2B, TRegEx.IsMatch(Ext, W2B_RX, [roSingleLine]));
end;

/// <summary>R1: lib\deferredhover.js fastPart / remainder over the first (fast) and second (whole) hover markdown, run by node.</summary>
procedure FastSplit(pRec: TC4Rec; pFx: TC4Fx; const pFirst, pSecond: string);
begin
  var Lib: string:= TDLPaths.Repo(VS_DIR + 'lib\deferredhover.js');
  var Shown, Rest, Raw: string;
  if TFile.Exists(Lib) and TS6.NodeFound then
  begin
    var FA: string:= pFx.P('v1.md');
    var FB: string:= pFx.P('v2.md');
    TFile.WriteAllText(FA, pFirst, TEncoding.UTF8);
    TFile.WriteAllText(FB, pSecond, TEncoding.UTF8);
    var Js: string:= 'const d=require(''' + Lib.Replace('\', '/') + ''');const fs=require(''fs'');const a=fs.readFileSync(process.argv[1],''utf8''),' +
      'b=fs.readFileSync(process.argv[2],''utf8'');const s=d.fastPart(a);process.stdout.write(JSON.stringify({shown:s,rest:d.remainder(s,b)}));';
    var R: TDLProcResult:= TS6.NodeRun(['-e', Js, FA, FB]);
    Raw:= Trim(R.Both);
    var O: TJSONObject:= TS6.ObjIn(R.StdOut);
    try
      if O <> nil then
      begin
        Shown:= O.GetValue<string>('shown', '');
        Rest:= O.GetValue<string>('rest', '');
      end;
    finally
      O.Free;
    end;
  end;
  pRec.Add(ID_R1A, (Shown <> '') and not Shown.Contains(PLACEHOLDER) and TS6.Has(Shown, 'context:'), 'shown=' + Shown + ' ' + Raw);
  pRec.Add(ID_R1B, TS6.Has(Rest, 'Called from') and not TS6.Has(Rest, 'context:'), 'rest=' + Rest + ' ' + Raw);
end;

/// <summary>N1 and E1: the extension's two node tests, and the argv lib\disablerule.js builds against the real engine's `rules disable`.</summary>
procedure NodeChecks(pRec: TC4Rec; pFx: TC4Fx; const pFile: string);
begin
  var Node: Boolean:= TS6.NodeFound;
  pRec.Add(ID_N1P, Node, 'node not found');
  if not Node then
    Exit;
  var Names: TArray<string>:= ['deferredhover', 'disablerule'];
  var Ids: TArray<string>:= [ID_N1D, ID_N1X];
  for var K: Integer:= 0 to High(Names) do
  begin
    var Tf: string:= TDLPaths.Repo(VS_DIR + 'test\' + Names[K] + '.test.js');
    var R: TDLProcResult:= (if TFile.Exists(Tf) then TS6.NodeRun([Tf]) else Default(TDLProcResult));
    pRec.Add(Ids[K], TFile.Exists(Tf) and (R.ExitCode = 0) and R.Both.Contains('all assertions passed'), Trim(R.Both));
  end;
  var Lib: string:= TDLPaths.Repo(VS_DIR + 'lib\disablerule.js');
  pRec.Add(ID_E1L, TFile.Exists(Lib));
  if not TFile.Exists(Lib) then
    Exit;
  var Cfg: string:= pFx.P('drag-lint-lint.json');
  TFile.WriteAllText(Cfg, '{'#10'}'#10, TEncoding.ASCII);
  var LibJs: string:= Lib.Replace('\', '/');
  var Scopes: TArray<string>:= ['unit', 'project'];
  var IdA: TArray<string>:= [ID_E1UA, ID_E1PA];
  var IdB: TArray<string>:= [ID_E1UB, ID_E1PB];
  for var K: Integer:= 0 to High(Scopes) do
  begin
    var Js: string:= 'const d=require(''' + LibJs + ''');process.stdout.write(JSON.stringify(d.buildArgs({rule:''empty-except'',scope:''' + Scopes[K] +
      ''',file:process.argv[1],line:5,reason:''lane test''})));';
    var A: TDLProcResult:= TS6.NodeRun(['-e', Js, pFile]);
    var Argv: TArray<string>:= nil;
    var Arr: TJSONValue:= TJSONObject.ParseJSONValue(A.StdOut);
    try
      if Arr is TJSONArray then
        for var E: TJSONValue in TJSONArray(Arr) do
          Argv:= Argv + [E.Value];
    finally
      Arr.Free;
    end;
    var Eng: TDLProcResult:= TDLProcess.Run(TS2.Exe, Argv, pFx.Work);
    var CfgText: string:= TFile.ReadAllText(Cfg, TEncoding.ASCII);
    var Want: string:= (if Scopes[K] = 'unit' then '"exclude_units"\s*:\s*\[\s*"uVsHover"' else '"enabled"\s*:\s*false');
    pRec.Add(IdA[K], (Length(Argv) > 0) and (Eng.ExitCode = 0) and TS6.Has(CfgText, Want),
      'argv=' + string.Join(' ', Argv) + ' exit=' + IntToStr(Eng.ExitCode) + ' out=' + Eng.Both + ' cfg=' + CfgText);
    var D: TDLProcResult:= TS6.NodeRun(['-e', 'const d=require(''' + LibJs + ''');const r=d.describeResult(process.argv[1], 0);process.stdout.write(JSON.stringify(r));', Eng.Both]);
    var Parsed: TJSONObject:= TS6.ObjIn(D.StdOut);
    try
      pRec.Add(IdB[K], (Parsed <> nil) and (Parsed.GetValue<TJSONValue>('ok', nil) is TJSONTrue) and (Parsed.GetValue<string>('message', '') <> ''), D.Both);
    finally
      Parsed.Free;
    end;
  end;
end;

procedure Session(pRec: TC4Rec; pFx: TC4Fx; const pDb, pFile: string);
begin
  var Text: string:= TFile.ReadAllText(pFile, TEncoding.ASCII);
  var Ctx: TCtx;
  Ctx.Td:= '{"uri":' + TT4fRpc.JStr(TS4.Uri(pFile)) + '}';
  var LT, CT, LO, CO, LC, CC, LG, CG, LE, CE: Integer;
  TS6.PosOf(Text, '^procedure TWorker\.Target;', 'Target', LT, CT);
  TS6.PosOf(Text, '^procedure TWorker\.Other;', 'Other', LO, CO);
  TS6.PosOf(Text, '^procedure TWorker\.CallerA;', 'CallerA', LC, CC);
  TS6.PosOf(Text, '^  GCount: Integer;', 'GCount', LG, CG);
  TS6.PosOf(Text, '^procedure W1;', 'W1', LE, CE);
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
    Ask(Ctx, 5, LC, CC);  // warm-up (unannounced, elsewhere)  // dl:ok magic-literal@9e15 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.WaitId(5, WAIT_MS);  // dl:ok magic-literal@fbab -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    // P1 positive control: unannounced = whole and slow
    var TP: Int64:= Ask(Ctx, 6, LT, CT);  // dl:ok magic-literal@dc6c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var RP: Integer:= L.WaitId(6, WAIT_MS);  // dl:ok magic-literal@830a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pRec.Add(ID_P1A, Whole(HoverMd(Ctx, RP)), L.RawAt(RP));
    pRec.Add(ID_P1B, L.MsSince(RP, TP) >= SLOW_MS - 100, 'ms=' + IntToStr(L.MsSince(RP, TP)));  // dl:ok magic-literal@2836 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    // V1 announced first ask: fast + placeholder
    Defer(Ctx, LT, CT);
    var T1: Int64:= Ask(Ctx, 10, LT, CT);  // dl:ok magic-literal@a0e7 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R1: Integer:= L.WaitId(10, WAIT_MS);  // dl:ok magic-literal@a8b6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pRec.Add(ID_V1A, (L.MsSince(R1, T1) >= 0) and (L.MsSince(R1, T1) < FAST_MS), 'ms=' + IntToStr(L.MsSince(R1, T1)));
    pRec.Add(ID_V1B, HoverMd(Ctx, R1).Contains(PLACEHOLDER) and not HoverMd(Ctx, R1).Contains('Called from'), L.RawAt(R1));
    // V2 second ask at the same position: whole and slow
    var T2: Int64:= Ask(Ctx, 11, LT, CT);  // dl:ok magic-literal@8a77 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R2: Integer:= L.WaitId(11, WAIT_MS);  // dl:ok magic-literal@a88c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pRec.Add(ID_V2A, Whole(HoverMd(Ctx, R2)), L.RawAt(R2));
    pRec.Add(ID_V2B, L.MsSince(R2, T2) >= SLOW_MS - 100, 'ms=' + IntToStr(L.MsSince(R2, T2)));  // dl:ok magic-literal@96fb -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    // R1 the client's split over these real replies (node): the companion part is the facts, not the footer
    FastSplit(pRec, pFx, HoverMd(Ctx, R1), HoverMd(Ctx, R2));
    // V3 $/cancelRequest of a running second step
    Defer(Ctx, LT, CT);
    Ask(Ctx, 12, LT, CT);  // dl:ok magic-literal@035c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.WaitId(12, WAIT_MS);  // dl:ok magic-literal@e68f -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    Ask(Ctx, 13, LT, CT);  // dl:ok magic-literal@0f6d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.Pump(200);  // dl:ok large-magic-number@b6de, magic-literal@b6de -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var T13: Int64:= L.Now;
    L.Send(TT4fRpc.Msg(0, '$/cancelRequest', '{"id":13}'));
    var R13: Integer:= L.WaitId(13, WAIT_MS);  // dl:ok magic-literal@9cb7 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pRec.Add(ID_V3, (L.ErrCode(R13) = CANCELLED) and (L.MsSince(R13, T13) < CANCEL_MS), 'ms=' + IntToStr(L.MsSince(R13, T13)) + ' ' + L.RawAt(R13));
    // V4 an announcement elsewhere abandons a running second step
    Defer(Ctx, LT, CT);
    Ask(Ctx, 14, LT, CT);  // dl:ok magic-literal@aa5b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.WaitId(14, WAIT_MS);  // dl:ok magic-literal@e0b3 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    Ask(Ctx, 15, LT, CT);  // dl:ok magic-literal@f397 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    L.Pump(200);  // dl:ok large-magic-number@b6de, magic-literal@b6de -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    Defer(Ctx, LO, CO);
    Ask(Ctx, 16, LO, CO);  // dl:ok magic-literal@478f -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R15: Integer:= L.WaitId(15, WAIT_MS);  // dl:ok magic-literal@fd5d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R16: Integer:= L.WaitId(16, WAIT_MS);  // dl:ok magic-literal@0c4b -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pRec.Add(ID_V4A, L.ErrCode(R15) = CANCELLED, L.RawAt(R15));
    pRec.Add(ID_V4B, HoverMd(Ctx, R16).Contains(PLACEHOLDER), L.RawAt(R16));
    // S1/S2 the writer list in the markdown hover
    Ask(Ctx, 20, LG, CG);  // dl:ok magic-literal@0c5d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R20: Integer:= L.WaitId(20, HOVER_WAIT_MS);  // dl:ok magic-literal@41af -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Md20: string:= HoverMd(Ctx, R20);
    pRec.Add(ID_S1A, SetByRows(Md20) = SET_BY_ROWS, 'rows=' + IntToStr(SetByRows(Md20)) + ' ' + L.RawAt(R20));
    pRec.Add(ID_S1B, TS6.Has(Md20, 'Set by: and 2 more'), L.RawAt(R20));
    Defer(Ctx, LG, CG);
    Ask(Ctx, 21, LG, CG);  // dl:ok large-magic-number@7dec, magic-literal@7dec -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var R21: Integer:= L.WaitId(21, WAIT_MS);  // dl:ok large-magic-number@c371, magic-literal@c371 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pRec.Add(ID_S2, HoverMd(Ctx, R21).Contains(PLACEHOLDER) and not TS6.Has(HoverMd(Ctx, R21), 'Set by:'), L.RawAt(R21));
    // A1 the disable-rule code actions
    DisableChecks(pRec, Ctx, pFile, LE);
    L.Send(TT4fRpc.Msg(2, 'shutdown', '{}'));
    L.WaitId(2, WAIT_MS);
    L.Send(TT4fRpc.Msg(0, 'exit', '{}'));
  finally
    Ctx.Live.Free;
  end;
end;

procedure TDLT4fs6V152BkVshoverTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6vh');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uVsHover.pas', SRC);
    var Db: string:= TT4fDb.Guard(Fx.P('vshover.sqlite'));
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add(ID_IDX, FileExists(Db));
    FRec.Timed('hover session',
      procedure(pRec: TC4Rec)
      begin
        Session(pRec, Fx, Db, Fx.P('src\uVsHover.pas'));
      end);
    SourcePins(FRec);
    NodeChecks(FRec, Fx, Fx.P('src\uVsHover.pas'));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6V152BkVshoverTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V152BkVshoverTest.T1V152BkVshoverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V152BkVshoverCheck', [ID_IDX, ID_INIT, ID_P1A, ID_P1B, ID_V1A, ID_V1B, ID_V2A, ID_V2B, ID_R1A, ID_R1B, ID_V3, ID_V4A, ID_V4B, ID_S1A, ID_S1B, ID_S2, ID_A1A,
    ID_A1B, ID_A1C, ID_S3A, ID_S3B, ID_W1A, ID_W1B, ID_W2A, ID_W2B, ID_N1P, ID_N1D, ID_N1X, ID_E1L, ID_E1UA, ID_E1UB, ID_E1PA, ID_E1PB]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V152BkVshoverTest);

end.
