unit DLT.V230small23a.Tools;

/// <summary>2.3 SMALL23A: (1) the MCP tool lsp_stats answers the report of `lsp-stats --no-record --json` and writes nothing;
/// (2) `document --library-db` prints one stderr warning that the flag is ignored; (3) `lsp-stats --no-record` reads a WAL index
/// copied without its -shm / -wal, also one with the ReadOnly file attribute, and leaves it byte for byte as it was.</summary>
/// <remarks>The project: FooDecl declares TFoo.Bar; Helper's GetIt returns TObject, so FxUnit's `GetIt.Bar` is unbound in DL (a gap)
/// while `F.Bar` is bound and agrees. The two typefacts are written straight into the sidecar (no DelphiLSP).
/// Category v230small23a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4f.Common,
  DLT.T2c4.Common;

type
  /// <summary>One scratch project with an index and a typefacts sidecar.</summary>
  [TestFixture]
  [Category('v230small23a')]
  TDLV230Small23aTest = class
  strict private
    FFx: TC4Fx;
    procedure PutFact(pLineNo: Integer; const pName: string; pDeclLine: Integer);
    function Serve(const pLines: array of string): TT4fRpcResult;
    function Cli(const pArgs: array of string; out pCode: Integer): string;
  public
    /// <summary>Builds the project, indexes it and writes the two facts.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>tools/list offers lsp_stats with a closed schema (facts, examples, trend, db) and no way to switch recording on.</summary>
    [Test] procedure LspStatsTool_IsListedWithAClosedSchema;
    /// <summary>The tool returns the report of the command line (1 gap, 1 agree, recorded false) and the index file is unchanged,
    /// with no trend row; positive control: the same command line WITHOUT --no-record does record a row.</summary>
    [Test] procedure LspStatsTool_ReportsAndWritesNothing;
    /// <summary>A missing sidecar and an unknown argument are refused with -32602 and the server keeps serving.</summary>
    [Test] procedure LspStatsTool_RefusesWhatItCannotAnswer;
    /// <summary>document with --library-db warns once on stderr; positive control: without the flag, and with `none`, there is no warning.</summary>
    [Test] procedure Document_WarnsThatLibraryDbIsIgnored;
    /// <summary>A WAL index copied alone (no -shm, no -wal) is read by `lsp-stats --no-record`: exit 0, report counts, no sidecar left.</summary>
    [Test] procedure ReadOnlyOpen_WalIndexWithoutShm;
    /// <summary>The same copy with the ReadOnly file attribute: exit 0, bytes unchanged, no -wal / -shm / -journal created.</summary>
    [Test] procedure ReadOnlyOpen_ReadOnlyAttributeIndex;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DLT.Paths;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  FACTS = '_D-RAG\Fx.typefacts.sqlite';
  BAR_LINE = 6;
  AGREE_LINE = 13;
  GAP_LINE = 14;
  INVALID_PARAMS = -32602;
  SERVE_MS = 180000;
  R_INIT = 1;
  R_LIST = 2;
  R_STATS = 3;
  R_NO_SIDECAR = 4;
  R_UNKNOWN = 5;
  R_AFTER = 6;
  SRC_DECL = 'unit FooDecl;' + LF + 'interface' + LF + 'type' + LF + '  TFoo = class' + LF + '  public' + LF + '    procedure Bar;' + LF +
    '  end;' + LF + 'implementation' + LF + 'procedure TFoo.Bar;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF;
  SRC_FX: array[0..16] of string = ('unit FxUnit;', 'interface', 'procedure Run;', 'implementation', 'uses', '  FooDecl, Helper;',
    'procedure Run;', 'var', '  F: TFoo;', '  N: Integer;', 'begin', '  F:= TFoo.Create;', '  F.Bar;', '  GetIt.Bar;', '  Inc(N);', 'end;', 'end.');
  SRC_HELPER = 'unit Helper;' + LF + 'interface' + LF + 'uses' + LF + '  FooDecl;' + LF + 'function GetIt: TObject;' + LF +
    'implementation' + LF + 'function GetIt: TObject;' + LF + 'begin' + LF + '  Result:= nil;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FooDecl in ''FooDecl.pas'',' + LF + '  Helper in ''Helper.pas'',' + LF +
    '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Run;' + LF + 'end.' + LF;

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function Call(pId: Integer; const pTool, pArgs: string): string;
begin
  Result:= Msg(pId, 'tools/call', '{"name":"' + pTool + '","arguments":' + pArgs + '}');
end;

function ToolText(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit('<no result>');
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > 0) then Result:= C.Items[0].GetValue<string>('text', '');
end;

procedure TDLV230Small23aTest.PutFact(pLineNo: Integer; const pName: string; pDeclLine: Integer);
begin
  var F: TTypeFact:= Default(TTypeFact);
  F.FilePath:= FFx.P('FxUnit.pas');
  F.FileHash:= FileContentHash(F.FilePath);
  F.Line:= pLineNo;
  F.Col:= SRC_FX[pLineNo - 1].LastIndexOf(pName) + 1;
  F.Name:= pName;
  F.Signature:= 'procedure TFoo.Bar';
  F.DeclKind:= 'procedure';
  F.OwnerQName:= 'TFoo';
  F.MemberName:= 'Bar';
  F.DeclPath:= FFx.P('FooDecl.pas');
  F.DeclLine:= pDeclLine;
  F.DeclHash:= FileContentHash(F.DeclPath);
  F.Outcome:= tfoAnswered;
  var S: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    S.Put(F);
  finally
    S.Free;
  end;
end;

procedure TDLV230Small23aTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v230-small23a');
  FFx.Put('FooDecl.pas', SRC_DECL);
  FFx.Put('Helper.pas', SRC_HELPER);
  FFx.Put('FxUnit.pas', string.Join(LF, SRC_FX) + LF);
  FFx.Put('Fx.dpr', SRC_DPR);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index; ' + R.Out);
  PutFact(AGREE_LINE, 'Bar', BAR_LINE);
  PutFact(GAP_LINE, 'Bar', BAR_LINE);
end;

procedure TDLV230Small23aTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ The spawned engine's own answer: stdout and stderr apart is not needed, both are returned. }
function TDLV230Small23aTest.Cli(const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TC4Res:= FFx.Run(pArgs);
  pCode:= R.Code;
  Result:= R.Out;
end;

function TDLV230Small23aTest.Serve(const pLines: array of string): TT4fRpcResult;
begin
  Result:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.P(DB), pLines, [], SERVE_MS);
end;

procedure TDLV230Small23aTest.LspStatsTool_IsListedWithAClosedSchema;
begin
  var R: TT4fRpcResult:= Serve([Msg(R_INIT, 'initialize', '{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}'),
    Msg(R_LIST, 'tools/list', '{}')]);
  try
    var Found: TJSONValue:= nil;
    var L: TJSONValue:= R.ResultOf(R_LIST);
    Assert.IsNotNull(L, 'tools/list answered');
    for var T: TJSONValue in L.GetValue<TJSONArray>('tools') do
      if T.GetValue<string>('name', '') = 'lsp_stats' then Found:= T;
    Assert.IsNotNull(Found, 'tools/list carries lsp_stats');
    var Props: TJSONObject:= Found.GetValue<TJSONObject>('inputSchema.properties');
    for var P: string in ['facts', 'examples', 'trend', 'db'] do
      Assert.IsNotNull(Props.GetValue(P), 'schema names ' + P);
    Assert.IsNull(Props.GetValue('no_record'), 'recording cannot be switched on');
    Assert.IsNull(Props.GetValue('dl_version'), 'no label to record under');
    Assert.IsFalse(Found.GetValue<Boolean>('inputSchema.additionalProperties', True), 'closed schema');
  finally
    R.Free;
  end;
end;

procedure TDLV230Small23aTest.LspStatsTool_ReportsAndWritesNothing;
const
  INIT = '{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}';
begin
  var Before: string:= THashSHA2.GetHashStringFromFile(FFx.P(DB));
  var R: TT4fRpcResult:= Serve([Msg(R_INIT, 'initialize', INIT), Call(R_STATS, 'lsp_stats', '{}')]);
  try
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(ToolText(R, R_STATS));
    try
      Assert.IsTrue(Doc is TJSONObject, 'the tool answers a JSON object: ' + ToolText(R, R_STATS));
      Assert.AreEqual(1, Doc.GetValue<Integer>('gaps'), 'gaps');
      Assert.AreEqual(1, Doc.GetValue<Integer>('agree'), 'agree');
      Assert.AreEqual(0, Doc.GetValue<Integer>('conflicts'), 'conflicts');
      Assert.IsFalse(Doc.GetValue<Boolean>('recorded', True), 'nothing recorded');
    finally
      Doc.Free;
    end;
  finally
    R.Free;
  end;
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(FFx.P(DB)), 'the index file is byte for byte as it was');
  var Code: Integer;
  var Trend: string:= Cli(['lsp-stats', '--db', FFx.P(DB), '--trend', '--json'], Code);
  Assert.IsTrue(Trend.Contains('"runs":[]'), 'no trend row after the tool call: ' + Trend);
  { Positive control: the same report WITHOUT --no-record records, and the check above would see it. }
  Cli(['lsp-stats', '--db', FFx.P(DB), '--json'], Code);
  Assert.AreEqual(0, Code, 'recording run');
  Trend:= Cli(['lsp-stats', '--db', FFx.P(DB), '--trend', '--json'], Code);
  Assert.IsFalse(Trend.Contains('"runs":[]'), 'control: a recording run leaves a trend row: ' + Trend);
end;

procedure TDLV230Small23aTest.LspStatsTool_RefusesWhatItCannotAnswer;
const
  INIT = '{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}';
begin
  var R: TT4fRpcResult:= Serve([Msg(R_INIT, 'initialize', INIT),
    Call(R_NO_SIDECAR, 'lsp_stats', '{"facts":' + TT4fRpc.JStr(FFx.P('_D-RAG\none.typefacts.sqlite')) + '}'),
    Call(R_UNKNOWN, 'lsp_stats', '{"no_record":false}'),
    Call(R_AFTER, 'lsp_stats', '{"examples":1}')]);
  try
    var E: TJSONObject:= R.ErrorOf(R_NO_SIDECAR);
    Assert.IsNotNull(E, 'a missing sidecar is refused');
    Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
    Assert.IsTrue(E.GetValue<string>('message', '').Contains('typefacts'), 'the message names the sidecar: ' + E.ToJSON);
    E:= R.ErrorOf(R_UNKNOWN);
    Assert.IsNotNull(E, 'an unknown argument is refused');
    Assert.IsTrue(E.GetValue<string>('message', '').Contains('unknown argument'), E.ToJSON);
    Assert.IsTrue(ToolText(R, R_AFTER).Contains('"gaps"'), 'control: the server keeps serving a valid call: ' + ToolText(R, R_AFTER));
  finally
    R.Free;
  end;
end;

procedure TDLV230Small23aTest.Document_WarnsThatLibraryDbIsIgnored;
const
  WARN = 'document: WARNING: --library-db is ignored';
begin
  TFile.Copy(FFx.P(DB), FFx.P('_D-RAG\lib.sqlite'), True);
  var Code: Integer;
  var T: string:= Cli(['document', '--qname', 'FooDecl.TFoo.Bar', '--db', FFx.P(DB), '--library-db', FFx.P('_D-RAG\lib.sqlite')], Code);
  Assert.Contains(T, WARN, 'the flag is reported as ignored: ' + T);
  Assert.AreEqual(2, Integer(Length(T.Split([WARN]))), 'the warning appears exactly once: ' + T);
  T:= Cli(['document', '--qname', 'FooDecl.TFoo.Bar', '--db', FFx.P(DB)], Code);
  Assert.DoesNotContain(T, WARN, 'control: no flag, no warning: ' + T);
  T:= Cli(['document', '--qname', 'FooDecl.TFoo.Bar', '--db', FFx.P(DB), '--library-db', 'none'], Code);
  Assert.DoesNotContain(T, WARN, 'control: `none` asks for no library, no warning: ' + T);
end;

procedure TDLV230Small23aTest.ReadOnlyOpen_WalIndexWithoutShm;
begin
  var Copy: string:= FFx.P('_D-RAG\copy-wal.sqlite');
  TFile.Copy(FFx.P(DB), Copy, True);
  TFile.Copy(FFx.P(FACTS), FFx.P('_D-RAG\copy-wal.typefacts.sqlite'), True);
  var Head: TBytes:= TFile.ReadAllBytes(Copy);
  Assert.AreEqual(2, Integer(Head[18]), 'control: the copy is a WAL index (header byte 18)');
  Assert.IsFalse(TFile.Exists(Copy + '-shm') or TFile.Exists(Copy + '-wal'), 'control: no -shm / -wal beside the copy');
  var Code: Integer;
  var T: string:= Cli(['lsp-stats', '--db', Copy, '--no-record', '--json'], Code);
  Assert.AreEqual(0, Code, 'the report is read; ' + T);
  Assert.Contains(T, '"gaps":1', T);
  Assert.IsFalse(TFile.Exists(Copy + '-shm') or TFile.Exists(Copy + '-wal'), 'no sidecar left beside the copy');
end;

procedure TDLV230Small23aTest.ReadOnlyOpen_ReadOnlyAttributeIndex;
begin
  var Copy: string:= FFx.P('_D-RAG\copy-ro.sqlite');
  TFile.Copy(FFx.P(DB), Copy, True);
  TFile.Copy(FFx.P(FACTS), FFx.P('_D-RAG\copy-ro.typefacts.sqlite'), True);
  TFile.SetAttributes(Copy, [TFileAttribute.faReadOnly]);
  try
    var Before: string:= THashSHA2.GetHashStringFromFile(Copy);
    var Code: Integer;
    var T: string:= Cli(['lsp-stats', '--db', Copy, '--no-record', '--json'], Code);
    Assert.AreEqual(0, Code, 'a ReadOnly-attribute index is read; ' + T);
    Assert.Contains(T, '"gaps":1', T);
    Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(Copy), 'bytes unchanged');
    for var Suffix: string in ['-wal', '-shm', '-journal'] do
      Assert.IsFalse(TFile.Exists(Copy + Suffix), 'no ' + Suffix + ' created beside a ReadOnly index');
  finally
    TFile.SetAttributes(Copy, []);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Small23aTest);

end.
