unit DLT.V220lsps7p.LspEdges;

/// <summary>2.2 LSPS7P (LSP3D slice S7, owner decision 2026-12-21): call edges bound from DelphiLSP type facts --
/// tagged lsp, replaced by a later DL binding, dropped with their fact, hidden by --dl-only, and absent (schema and
/// answers unchanged) on an index without facts.</summary>
/// <remarks>The project: FooDecl declares TFoo.Bar; FxUnit calls F.Bar (the DL resolver binds it) and GetIt.Bar,
/// where Helper's GetIt returns TObject, so the DL resolver cannot bind it. A fact written straight into the sidecar
/// (no DelphiLSP, no stub) says the second site is TFoo.Bar. Changing GetIt to return TFoo lets the DL resolver bind
/// the same site without touching the fact's two files. Category v220lsps7p.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The lsp-edges stage and its readers, end to end through the engine.</summary>
  [TestFixture]
  [Category('v220lsps7p')]
  TDLV220Lsps7pLspEdgesTest = class
  strict private
    FFx: TC4Fx;
    function Index: string;
    procedure PutFact(pLine, pCol: Integer);
    procedure PutHelper(const pResultType: string);
    function Run(const pArgs: array of string): string;
    function CallersJson(const pExtra: array of string): string;
    class function RowAt(const pJson: string; pLine: Integer): string; static;
    function CallEdgesDdl: string;
    class function LineWith(const pText, pNeedle: string): string; static;
  public
    /// <summary>The project and its index (no sidecar).</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A fact binds the DL-unbound site: find-callers --resolved / plain / usages tag it [lsp] and
    /// "resolved_by": "lsp"; the DL-bound site stays untagged (positive control: no row at the site before).</summary>
    [Test] procedure T1_LspEdgeAppearsAndIsTagged;
    /// <summary>The DL resolver later binds the same site (the fact still valid): its dl edge replaces the lsp edge.</summary>
    [Test] procedure T2_DlEdgeReplacesLspEdge;
    /// <summary>--dl-only hides the lsp edge: the answer equals the answer before the fact, byte for byte.</summary>
    [Test] procedure T3_DlOnlyExcludesLspEdge;
    /// <summary>The fact's file changed (stale) or the sidecar is gone: the next index drops the lsp edge.</summary>
    [Test] procedure T4_GoneFactDropsLspEdge;
    /// <summary>No sidecar: the stage is skipped, call_edges keeps today's schema (no resolved_by), and an index that
    /// once held an lsp edge answers byte-identically to one that never did once its sidecar is gone.</summary>
    [Test] procedure T5_IndexWithoutFactsIsUnchanged;
    /// <summary>impact counts the caller reached only through an lsp edge ([lsp: 1], lsp_callers), context tags the lsp site;
    /// --dl-only removes both.</summary>
    [Test] procedure T6_ImpactAndContextTagLsp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  FACTS = '_D-RAG\Fx.typefacts.sqlite';
  LSP_LINE = 13;
  LSP_COL = 9;
  DL_LINE = 12;
  { Run2 calls Bar only through GetIt, so only an lsp edge reaches it (impact counts it as an lsp caller) }
  LSP_ONLY_LINE = 17;
  BAR_DECL_LINE = 6;
  SRC_DECL = 'unit FooDecl;' + LF + 'interface' + LF + 'type' + LF + '  TFoo = class' + LF + '  public' + LF + '    procedure Bar;' + LF +
    '  end;' + LF + 'implementation' + LF + 'procedure TFoo.Bar;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF;
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'procedure Run;' + LF + 'implementation' + LF + 'uses' + LF + '  FooDecl, Helper;' + LF +
    'procedure Run;' + LF + 'var' + LF + '  F: TFoo;' + LF + 'begin' + LF + '  F:= TFoo.Create;' + LF + '  F.Bar;' + LF + '  GetIt.Bar;' + LF +
    'end;' + LF + 'procedure Run2;' + LF + 'begin' + LF + '  GetIt.Bar;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FooDecl in ''FooDecl.pas'',' + LF + '  Helper in ''Helper.pas'',' + LF +
    '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Run;' + LF + 'end.' + LF;

procedure TDLV220Lsps7pLspEdgesTest.PutHelper(const pResultType: string);
begin
  FFx.Put('Helper.pas', 'unit Helper;' + LF + 'interface' + LF + 'uses' + LF + '  FooDecl;' + LF + 'function GetIt: ' + pResultType + ';' + LF +
    'implementation' + LF + 'function GetIt: ' + pResultType + ';' + LF + 'begin' + LF + '  Result:= nil;' + LF + 'end;' + LF + 'end.' + LF);
end;

procedure TDLV220Lsps7pLspEdgesTest.Setup;
begin
  FFx:= TC4Fx.Create('v220-lsps7p');
  FFx.Put('FooDecl.pas', SRC_DECL);
  PutHelper('TObject');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Fx.dpr', SRC_DPR);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  Index;
end;

procedure TDLV220Lsps7pLspEdgesTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV220Lsps7pLspEdgesTest.Index: string;
begin
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index; ' + R.Out);
  Result:= R.Out;
end;

{ The fact DelphiLSP would give for the site: TFoo.Bar, declared in FooDecl.pas line 6. }
procedure TDLV220Lsps7pLspEdgesTest.PutFact(pLine, pCol: Integer);
begin
  var F: TTypeFact:= Default(TTypeFact);
  F.FilePath:= FFx.P('FxUnit.pas');
  F.FileHash:= FileContentHash(F.FilePath);
  F.Line:= pLine;
  F.Col:= pCol;
  F.Name:= 'Bar';
  F.Signature:= 'procedure TFoo.Bar';
  F.DeclKind:= 'procedure';
  F.OwnerQName:= 'TFoo';
  F.MemberName:= 'Bar';
  F.DeclPath:= FFx.P('FooDecl.pas');
  F.DeclLine:= BAR_DECL_LINE;
  F.DeclHash:= FileContentHash(F.DeclPath);
  F.Outcome:= tfoAnswered;
  var S: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    S.Put(F);
  finally
    S.Free;
  end;
end;

function TDLV220Lsps7pLspEdgesTest.Run(const pArgs: array of string): string;
begin
  FFx.OutOnly:= True;
  try
    var R: TC4Res:= FFx.Run(pArgs);
    Result:= R.Out;
    FFx.OutOnly:= False;
    if R.Code not in [0, 1] then
      Assert.Fail('exit ' + IntToStr(R.Code) + '; ' + FFx.Run(pArgs).Out);   { again, with stderr: the reason }
  finally
    FFx.OutOnly:= False;
  end;
end;

function TDLV220Lsps7pLspEdgesTest.CallersJson(const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['query', 'find-callers', '--name', 'Bar', '--resolved', '--db', FFx.P(DB), '--json'];
  for var X: string in pExtra do A:= A + [X];
  Result:= Run(A);
end;

{ The JSON object of the row at pLine ('' when there is none). }
class function TDLV220Lsps7pLspEdgesTest.RowAt(const pJson: string; pLine: Integer): string;
begin
  Result:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(V is TJSONArray, 'a JSON array: ' + pJson);
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<Integer>('line', 0) = pLine) then Exit(E.ToJSON);
  finally
    V.Free;
  end;
end;

{ The first output line that contains pNeedle ('' when none). }
class function TDLV220Lsps7pLspEdgesTest.LineWith(const pText, pNeedle: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if L.Contains(pNeedle) then Exit(L.Trim);
end;

function TDLV220Lsps7pLspEdgesTest.CallEdgesDdl: string;
begin
  Result:= Run(['sql', '--db', FFx.P(DB), '--query', 'SELECT sql FROM sqlite_master WHERE name = ''call_edges''']);
end;

procedure TDLV220Lsps7pLspEdgesTest.T1_LspEdgeAppearsAndIsTagged;
begin
  Assert.AreEqual('', RowAt(CallersJson([]), LSP_LINE), 'positive control: the DL resolver leaves GetIt.Bar unbound');
  PutFact(LSP_LINE, LSP_COL);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=1 used=1 stale=0 bound=1 dl-bound=0 no-target=0', 'stage counts; ' + Log);
  var J: string:= CallersJson([]);
  Assert.Contains(RowAt(J, LSP_LINE), '"resolved_by":"lsp"', 'the lsp row is tagged in JSON; ' + J);
  Assert.IsFalse(RowAt(J, DL_LINE).Contains('resolved_by'), 'the DL row carries no key; ' + J);
  var T: string:= Run(['query', 'find-callers', '--name', 'Bar', '--resolved', '--db', FFx.P(DB)]);
  Assert.Contains(LineWith(T, Format('FxUnit.pas:%d)', [LSP_LINE])), '[certain] [lsp]', 'resolved text; ' + T);
  Assert.IsFalse(LineWith(T, Format('FxUnit.pas:%d)', [DL_LINE])).Contains('[lsp]'), 'DL row untagged; ' + T);
  var P: string:= Run(['query', 'find-callers', '--name', 'Bar', '--db', FFx.P(DB)]);
  Assert.Contains(LineWith(P, Format('FxUnit.pas:%d:%d', [LSP_LINE, LSP_COL])), '[lsp]', 'plain text; ' + P);
  Assert.IsFalse(LineWith(P, Format('FxUnit.pas:%d:', [DL_LINE])).Contains('[lsp]'), 'plain DL row untagged; ' + P);
  var U: string:= Run(['usages', '--name', 'Bar', '--db', FFx.P(DB), '--width', 'wide']);
  Assert.Contains(LineWith(U, Format('FxUnit.pas:%d:%d', [LSP_LINE, LSP_COL])), '[lsp]', 'usages text; ' + U);
end;

procedure TDLV220Lsps7pLspEdgesTest.T2_DlEdgeReplacesLspEdge;
begin
  PutFact(LSP_LINE, LSP_COL);
  Index;
  Assert.Contains(RowAt(CallersJson([]), LSP_LINE), '"resolved_by":"lsp"', 'precondition: an lsp edge');
  PutHelper('TFoo');   { the fact's files (FxUnit, FooDecl) are untouched: the fact stays valid }
  var Log: string:= Index;
  Assert.Contains(Log, 'bound=0 dl-bound=1', 'the DL resolver bound the site; ' + Log);
  var Row: string:= RowAt(CallersJson([]), LSP_LINE);
  Assert.AreNotEqual('', Row, 'the site still has a caller row');
  Assert.IsFalse(Row.Contains('resolved_by'), 'the dl edge replaced the lsp edge: ' + Row);
end;

procedure TDLV220Lsps7pLspEdgesTest.T3_DlOnlyExcludesLspEdge;
begin
  var Before: string:= CallersJson([]);
  var BeforeText: string:= Run(['query', 'find-callers', '--name', 'Bar', '--db', FFx.P(DB)]);
  PutFact(LSP_LINE, LSP_COL);
  Index;
  Assert.AreNotEqual(Before, CallersJson([]), 'positive control: the lsp edge changes the default answer');
  Assert.AreEqual(Before, CallersJson(['--dl-only']), '--dl-only = the answer without facts');
  Assert.AreEqual(BeforeText, Run(['query', 'find-callers', '--name', 'Bar', '--db', FFx.P(DB), '--dl-only']), 'plain form too');
end;

procedure TDLV220Lsps7pLspEdgesTest.T4_GoneFactDropsLspEdge;
begin
  PutFact(LSP_LINE, LSP_COL);
  Index;
  Assert.Contains(RowAt(CallersJson([]), LSP_LINE), '"resolved_by":"lsp"', 'precondition: an lsp edge');
  FFx.Put('FxUnit.pas', SRC_UNIT + '{ edited }' + LF);   { same positions, another hash: the fact is stale }
  var Log: string:= Index;
  Assert.Contains(Log, 'stale=1', 'stale fact; ' + Log);
  Assert.AreEqual('', RowAt(CallersJson([]), LSP_LINE), 'the stale fact binds nothing');
  PutFact(LSP_LINE, LSP_COL);   { fresh again }
  Index;
  Assert.Contains(RowAt(CallersJson([]), LSP_LINE), '"resolved_by":"lsp"', 'fresh fact binds again');
  System.SysUtils.DeleteFile(FFx.P(FACTS));
  Log:= Index;
  Assert.Contains(Log, 'stage: lsp-edges -- skipped, no typefacts sidecar.', 'no sidecar; ' + Log);
  Assert.AreEqual('', RowAt(CallersJson([]), LSP_LINE), 'a deleted sidecar drops its edges');
end;

procedure TDLV220Lsps7pLspEdgesTest.T5_IndexWithoutFactsIsUnchanged;
begin
  var Log: string:= Index;
  Assert.Contains(Log, 'stage: lsp-edges -- skipped, no typefacts sidecar.', 'skip line; ' + Log);
  var Ddl: string:= CallEdgesDdl;
  Assert.IsFalse(Ddl.Contains('resolved_by'), 'no facts, no column: ' + Ddl);
  var Before: string:= CallersJson([]);
  var BeforeText: string:= Run(['query', 'find-callers', '--name', 'Bar', '--db', FFx.P(DB)]);
  PutFact(LSP_LINE, LSP_COL);
  Index;
  Assert.Contains(CallEdgesDdl, 'resolved_by', 'positive control: the first lsp edge adds the column');
  System.SysUtils.DeleteFile(FFx.P(FACTS));
  Index;
  Assert.AreEqual(Before, CallersJson([]), 'JSON identical to the index that never had facts');
  Assert.AreEqual(BeforeText, Run(['query', 'find-callers', '--name', 'Bar', '--db', FFx.P(DB)]), 'text identical');
end;

procedure TDLV220Lsps7pLspEdgesTest.T6_ImpactAndContextTagLsp;
begin
  PutFact(LSP_LINE, LSP_COL);
  PutFact(LSP_ONLY_LINE, LSP_COL);
  Index;
  var Imp: string:= Run(['impact', '--qname', 'FooDecl.TFoo.Bar', '--db', FFx.P(DB)]);
  Assert.Contains(Imp, '[lsp: 1]', 'impact text: Run2 is reached only through an lsp edge, Run also through a DL one; ' + Imp);
  var ImpJ: string:= Run(['impact', '--qname', 'FooDecl.TFoo.Bar', '--db', FFx.P(DB), '--format', 'json']);
  Assert.Contains(ImpJ, '"lsp_callers"', 'impact JSON; ' + ImpJ);
  var ImpDl: string:= Run(['impact', '--qname', 'FooDecl.TFoo.Bar', '--db', FFx.P(DB), '--dl-only']);
  Assert.IsFalse(ImpDl.Contains('[lsp'), 'impact --dl-only; ' + ImpDl);
  var Ctx: string:= Run(['context', '--task', 'modify FooDecl.TFoo.Bar', '--db', FFx.P(DB), '--format', 'markdown']);
  Assert.Contains(LineWith(Ctx, Format('FxUnit.pas:%d:%d', [LSP_LINE, LSP_COL])), '[lsp]', 'context markdown; ' + Ctx);
  var CtxDl: string:= Run(['context', '--task', 'modify FooDecl.TFoo.Bar', '--db', FFx.P(DB), '--format', 'markdown', '--dl-only']);
  Assert.IsFalse(CtxDl.Contains('[lsp]'), 'context --dl-only; ' + CtxDl);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220Lsps7pLspEdgesTest);

end.
