unit DLT.V240lspchains24.OwnerScreen;

/// <summary>2.4 LSPCHAINS24: the lsp-edges stage binds a DelphiLSP fact only when the answered routine belongs to the
/// receiver's type, one of its ancestors, or a helper of one of them (owner-mismatch counts the refused facts).</summary>
/// <remarks>The project (facts written straight into the sidecar, no DelphiLSP): TView.Make calls the array
/// constructor `TRaw.Create(1, 2)` (line 31; TRaw = array of Byte) -- DelphiLSP 13 answers it with the ENCLOSING
/// class's constructor TView.Create, which the screen must refuse. `M.Hx` (line 32; M: TMy, TMy &lt; TMid &lt; TLibBase,
/// TLibBase declared in no indexed unit) is answered by TLibHelper.Hx, a helper for the ancestor -- kept.
/// `Unknown.Make` (line 33) has an untyped receiver: not screened, kept. Category v240lspchains24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The owner screen of ApplyLspEdges, end to end through index.</summary>
  [TestFixture]
  [Category('v240lspchains24')]
  TDLV240LspChainsOwnerScreenTest = class
  strict private
    FFx: TC4Fx;
    function Index: string;
    procedure PutFact(pLine, pCol: Integer; const pName, pOwner: string; pDeclLine: Integer);  // dl:ok primitive-obsession@a8fc -- REVIEWED 2026-12-22 LSPCHAINS24: a test helper that writes one sidecar row; the values are the row's own columns
    function CallersJson(const pName: string): string;
    class function RowAt(const pJson: string; pLine: Integer): string; static;
  public
    /// <summary>The project and its index (no sidecar).</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>TRaw.Create answered with TView.Create: no edge, owner-mismatch=1.</summary>
    [Test] procedure T1_EnclosingCtorAnswerIsRefused;
    /// <summary>Control: the helper-of-an-ancestor answer and the untyped-receiver answer both bind (lsp).</summary>
    [Test] procedure T2_HelperAndUntypedAnswersAreKept;
    /// <summary>A site the DL resolver bound to a library / intrinsic declaration (external target
    /// System.@intrinsic.DynArray.Create, from a library index) is DL-bound: the fact binds nothing (dl-bound=1).</summary>
    [Test] procedure T3_ExternalBoundSiteKeepsItsBinding;
    /// <summary>INTRES24 control of the accepted descendant deviation: `B.Extra` (B: TBase) answered by
    /// TOther.Extra, a class that is neither TBase, an ancestor, a helper nor a DESCENDANT of it, is refused
    /// (bound=0, owner-mismatch=1, no edge).</summary>
    [Test] procedure T4_NonDescendantAnswerIsRefused;
    /// <summary>Positive control for T4 on the same site: the answer TKid.Extra (TKid descends from TBase) binds (lsp).</summary>
    [Test] procedure T5_DescendantAnswerIsKept;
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
  RAW_LINE = 31;
  RAW_COL = 12;
  HX_LINE = 32;
  HX_COL = 5;
  MAKE_LINE = 33;
  MAKE_COL = 11;
  HX_DECL = 12;
  CREATE_DECL = 16;
  MAKE_DECL = 17;
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'uses' + LF + '  LibBase;' + LF + 'type' + LF + '  TRaw = array of Byte;' + LF +
    '  TMid = class(TLibBase)' + LF + '  end;' + LF + '  TMy = class(TMid)' + LF + '  end;' + LF +
    '  TLibHelper = class helper for TLibBase' + LF + '    procedure Hx;' + LF + '  end;' + LF + '  TView = class' + LF + '  public' + LF +
    '    constructor Create;' + LF + '    procedure Make;' + LF + '  end;' + LF + 'implementation' + LF + 'procedure TLibHelper.Hx;' + LF +
    'begin' + LF + 'end;' + LF + 'constructor TView.Create;' + LF + 'begin' + LF + 'end;' + LF + 'procedure TView.Make;' + LF + 'var' + LF +
    '  B: TRaw;' + LF + '  M: TMy;' + LF + 'begin' + LF + '  B:= TRaw.Create(1, 2);' + LF + '  M.Hx;' + LF + '  Unknown.Make;' + LF +
    'end;' + LF + 'end.' + LF;
  { T3: the dyn array type comes from a library index, so the DL resolver binds TLBytes.Create as an intrinsic }
  LIB_LINE = 16;
  LIB_COL = 14;
  LIB_CREATE_DECL = 7;
  SRC_LIB = 'unit LibArr;' + LF + 'interface' + LF + 'type' + LF + '  TLBytes = array of Byte;' + LF + 'implementation' + LF + 'end.' + LF;
  SRC_LIB_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'uses' + LF + '  LibArr;' + LF + 'type' + LF + '  TView = class' + LF + '    constructor Create;' + LF +
    '    procedure Make;' + LF + '  end;' + LF + 'implementation' + LF + 'constructor TView.Create;' + LF + 'begin' + LF + 'end;' + LF +
    'procedure TView.Make;' + LF + 'begin' + LF + '  if TLBytes.Create(1) = nil then;' + LF + 'end;' + LF + 'end.' + LF;
  { T4 / T5: B: TBase calls Extra, declared only in TKid (descends from TBase) and in the unrelated TOther }
  EXTRA_LINE = 26;
  EXTRA_COL = 5;
  KID_EXTRA_DECL = 7;
  OTHER_EXTRA_DECL = 10;
  SRC_DESC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'type' + LF + '  TBase = class' + LF + '  end;' + LF +
    '  TKid = class(TBase)' + LF + '    procedure Extra;' + LF + '  end;' + LF + '  TOther = class' + LF + '    procedure Extra;' + LF +
    '  end;' + LF + '  TView = class' + LF + '    procedure Make;' + LF + '  end;' + LF + 'implementation' + LF +
    'procedure TKid.Extra;' + LF + 'begin' + LF + 'end;' + LF + 'procedure TOther.Extra;' + LF + 'begin' + LF + 'end;' + LF +
    'procedure TView.Make;' + LF + 'var' + LF + '  B: TBase;' + LF + 'begin' + LF + '  B.Extra;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + 'end.' + LF;

procedure TDLV240LspChainsOwnerScreenTest.Setup;
begin
  FFx:= TC4Fx.Create('v240-lspchains24-owner');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Fx.dpr', SRC_DPR);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  Index;
end;

procedure TDLV240LspChainsOwnerScreenTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV240LspChainsOwnerScreenTest.Index: string;
begin
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index; ' + R.Out);
  Result:= R.Out;
end;

{ The fact DelphiLSP gives (or would give) for one site: pOwner.pName declared in FxUnit.pas at pDeclLine. }
procedure TDLV240LspChainsOwnerScreenTest.PutFact(pLine, pCol: Integer; const pName, pOwner: string; pDeclLine: Integer);
begin
  var F: TTypeFact:= Default(TTypeFact);
  F.FilePath:= FFx.P('FxUnit.pas');
  F.FileHash:= FileContentHash(F.FilePath);
  F.Line:= pLine;
  F.Col:= pCol;
  F.Name:= pName;
  F.Signature:= 'procedure ' + pOwner + '.' + pName;
  F.DeclKind:= if SameText(pName, 'Create') then 'constructor' else 'procedure';
  F.OwnerQName:= pOwner;
  F.MemberName:= pName;
  F.DeclPath:= F.FilePath;
  F.DeclLine:= pDeclLine;
  F.DeclHash:= F.FileHash;
  F.Outcome:= tfoAnswered;
  var S: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    S.Put(F);
  finally
    S.Free;
  end;
end;

function TDLV240LspChainsOwnerScreenTest.CallersJson(const pName: string): string;
begin
  FFx.OutOnly:= True;
  try
    var R: TC4Res:= FFx.Run(['query', 'find-callers', '--name', pName, '--resolved', '--db', FFx.P(DB), '--json']);
    Assert.IsTrue(R.Code in [0, 1], 'find-callers exit ' + IntToStr(R.Code));
    Result:= R.Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

{ The JSON object of the row at pLine ('' when there is none). }
class function TDLV240LspChainsOwnerScreenTest.RowAt(const pJson: string; pLine: Integer): string;
begin
  Result:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if V is not TJSONArray then Exit;
    for var E: TJSONValue in TJSONArray(V) do
    begin
      if (E is TJSONObject) and (TJSONObject(E).GetValue<Integer>('line', 0) = pLine) then Exit(E.ToJSON);
    end;
  finally
    V.Free;
  end;
end;

procedure TDLV240LspChainsOwnerScreenTest.T1_EnclosingCtorAnswerIsRefused;
begin
  PutFact(RAW_LINE, RAW_COL, 'Create', 'TView', CREATE_DECL);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=1 used=1 stale=0 bound=0 dl-bound=0 no-target=0 owner-mismatch=1', 'stage counts; ' + Log);
  Assert.AreEqual('', RowAt(CallersJson('Create'), RAW_LINE), 'no edge from TRaw.Create to TView.Create');
end;

procedure TDLV240LspChainsOwnerScreenTest.T2_HelperAndUntypedAnswersAreKept;
begin
  PutFact(HX_LINE, HX_COL, 'Hx', 'TLibHelper', HX_DECL);
  PutFact(MAKE_LINE, MAKE_COL, 'Make', 'TView', MAKE_DECL);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=2 used=2 stale=0 bound=2 dl-bound=0 no-target=0', 'stage counts; ' + Log);
  Assert.Contains(RowAt(CallersJson('Hx'), HX_LINE), '"resolved_by":"lsp"', 'helper of an ancestor: kept');
  Assert.Contains(RowAt(CallersJson('Make'), MAKE_LINE), '"resolved_by":"lsp"', 'untyped receiver: not screened, kept');
end;

procedure TDLV240LspChainsOwnerScreenTest.T3_ExternalBoundSiteKeepsItsBinding;
begin
  TDirectory.CreateDirectory(FFx.P('lib'));
  FFx.Put('lib\LibArr.pas', SRC_LIB);
  var R: TC4Res:= FFx.Run(['index', FFx.P('lib'), '--db', FFx.P('lib.sqlite')]);
  Assert.AreEqual(0, R.Code, 'library index; ' + R.Out);
  FFx.Put('FxUnit.pas', SRC_LIB_UNIT);
  var Idx: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', FFx.P('lib.sqlite')]);
  Assert.AreEqual(0, Idx.Code, 'index; ' + Idx.Out);
  var Ext: string:= FFx.Run(['sql', '--db', FFx.P(DB), '--query', 'SELECT external_target FROM refs WHERE kind = ''call'' AND name_text = ''Create''']).Out;
  Assert.Contains(Ext, 'DynArray.Create', 'precondition: the DL resolver bound the site as an intrinsic; ' + Ext);
  PutFact(LIB_LINE, LIB_COL, 'Create', 'TView', LIB_CREATE_DECL);
  var Again: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', FFx.P('lib.sqlite')]);
  Assert.AreEqual(0, Again.Code, 'index; ' + Again.Out);
  Assert.Contains(Again.Out, 'lsp-edges: facts=1 used=1 stale=0 bound=0 dl-bound=1 no-target=0', 'stage counts; ' + Again.Out);
  Assert.AreEqual('', RowAt(CallersJson('Create'), LIB_LINE), 'no edge from TLBytes.Create to TView.Create');
end;

procedure TDLV240LspChainsOwnerScreenTest.T4_NonDescendantAnswerIsRefused;
begin
  FFx.Put('FxUnit.pas', SRC_DESC_UNIT);
  PutFact(EXTRA_LINE, EXTRA_COL, 'Extra', 'TOther', OTHER_EXTRA_DECL);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=1 used=1 stale=0 bound=0 dl-bound=0 no-target=0 owner-mismatch=1', 'stage counts; ' + Log);
  Assert.AreEqual('', RowAt(CallersJson('Extra'), EXTRA_LINE), 'no edge from B.Extra (B: TBase) to TOther.Extra');
end;

procedure TDLV240LspChainsOwnerScreenTest.T5_DescendantAnswerIsKept;
begin
  FFx.Put('FxUnit.pas', SRC_DESC_UNIT);
  PutFact(EXTRA_LINE, EXTRA_COL, 'Extra', 'TKid', KID_EXTRA_DECL);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=1 used=1 stale=0 bound=1 dl-bound=0 no-target=0', 'stage counts; ' + Log);
  Assert.Contains(RowAt(CallersJson('Extra'), EXTRA_LINE), '"resolved_by":"lsp"', 'descendant of the receiver type: kept');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240LspChainsOwnerScreenTest);

end.
