unit DLT.T4fs3.LspDocumentSymbolGuard;

/// <summary>Twin of run_lsp_document_symbol_guard.ps1: `textDocument/documentSymbol` advertises its provider and answers the unit's member tree (TThing with its fields / methods / property, TColor, MaxItems, GCounter, Driver; kinds 5 / 10 / 14 / 13 / 12 and 8 / 6 / 7; no unit root, no locals), 0-based lines and name-token selectionRanges computed from the fixture text, range containing selectionRange at every depth, edge declarations (overloads, class procedure, name in a comment, multi-line header), a percent-encoded VS Code URI, the OPEN BUFFER winning over disk, and [] for an unknown file.</summary>
/// <remarks>Same checks as the runner (1:1; the per-kind loop is unrolled). Four scripted sessions (uLens, uEdge, uLens with an open buffer, an unknown URI) against a spawned private engine on a scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_document_symbol_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspDocumentSymbolGuardTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckLens(pFx: TC4Fx);
    procedure CheckEdge(pFx: TC4Fx);
  public
    /// <summary>Runs the sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspDocumentSymbolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  SymSrc =
    'unit uLens;'#10#10'interface'#10#10'type'#10'  TThing = class'#10'  private'#10'    FCount: Integer;'#10'  public'#10'    procedure Thrice;'#10'    procedure Once;'#10 +
    '    procedure Never;'#10'    property Count: Integer read FCount write FCount;'#10'  end;'#10#10'  TColor = (cRed, cGreen);'#10#10'const'#10'  MaxItems = 10;'#10#10 +
    'var'#10'  GCounter: Integer;'#10#10'procedure Driver;'#10#10'implementation'#10#10'procedure TThing.Thrice;'#10'begin'#10'end;'#10#10'procedure TThing.Once;'#10'begin'#10'end;'#10#10 +
    'procedure TThing.Never;'#10'begin'#10'end;'#10#10'procedure Driver;'#10'var'#10'  T: TThing;'#10'begin'#10'  T := TThing.Create;'#10'  T.Thrice;'#10'  T.Thrice;'#10 +
    '  T.Thrice;'#10'  T.Once;'#10'end;'#10#10'end.'#10;
  EdgeSrc =
    'unit uEdge;'#10#10'interface'#10#10'type'#10'  TEdge = class'#10'  public'#10'    procedure Over(A: Integer); overload;'#10 +
    '    procedure Over(const S: string); overload;'#10'    class procedure Make;'#10'  end;'#10#10'{ Spare } procedure Spare;'#10#10'procedure'#10'  Wrapped2;'#10#10 +
    'implementation'#10#10'procedure TEdge.Over(A: Integer);'#10'begin'#10'end;'#10#10'procedure TEdge.Over(const S: string);'#10'begin'#10'end;'#10#10 +
    'class procedure TEdge.Make;'#10'begin'#10'end;'#10#10'procedure Spare;'#10'begin'#10'end;'#10#10'procedure Wrapped2;'#10'begin'#10'end;'#10#10'end.'#10;
  ReqId = 11;

/// <summary>One documentSymbol session on pUri; pOpenText <> '' sends a didOpen first.</summary>
function Session(pFx: TC4Fx; const pUri, pOpenText: string): TT4fRpcResult;
begin
  var Params: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '}}';
  var Reqs: TArray<TT4fLspReq>:= nil;
  if pOpenText <> '' then
    Reqs:= [TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(pOpenText) + '}}')];
  Result:= TT4s1.Lsp(pFx, Reqs + [TT4fLspReq.Req('textDocument/documentSymbol', Params)]);
end;

procedure TDLT4fs3LspDocumentSymbolGuardTest.CheckLens(pFx: TC4Fx);
const
  KindNames: array[0..4] of string = ('TThing', 'TColor', 'MaxItems', 'GCounter', 'Driver');
  KindWant: array[0..4] of string = ('5', '10', '14', '13', '12');
begin
  var Uri: string:= TT4s3.VsCodeUri(pFx.P('src\uLens.pas'));
  var R: TT4fRpcResult:= Session(pFx, Uri, '');
  try
    FRec.Add('initialize advertises documentSymbolProvider', TT4s1.Str(R.ResultOf(1), 'capabilities.documentSymbolProvider') = 'true');
    FRec.Add('the method answered (not -32601)', R.ResultOf(ReqId) is TJSONArray, 'error=' + TT4s3.ErrText(R, ReqId));
    if R.ResultOf(ReqId) is not TJSONArray then
      Exit;
    var Top: TArray<TJSONValue>:= TT4s3.Elems(R.ResultOf(ReqId));
    FRec.Add('top level = unit members in source order', TT4s3.Join(Top, 'name') = 'TThing,TColor,MaxItems,GCounter,Driver', 'got=' + TT4s3.Join(Top, 'name'));
    FRec.Add('the unit symbol is not a root', TT4s3.SymFind(Top, 'uLens') = nil);
    for var I: Integer:= 0 to High(KindNames) do
      FRec.Add('kind of ' + KindNames[I] + ' is ' + KindWant[I], TT4s1.Str(TT4s3.SymFind(Top, KindNames[I]), 'kind') = KindWant[I],
        'got=' + TT4s1.Str(TT4s3.SymFind(Top, KindNames[I]), 'kind'));
    var Thing: TJSONValue:= TT4s3.SymFind(Top, 'TThing');
    var Ch: TArray<TJSONValue>:= TT4s3.Elems(TT4s3.Path(Thing, 'children'));
    FRec.Add('TThing.children names', TT4s3.Join(Ch, 'name') = 'FCount,Thrice,Once,Never,Count', 'got=' + TT4s3.Join(Ch, 'name'));
    FRec.Add('TThing.children kinds 8,6,6,6,7', TT4s3.Join(Ch, 'kind') = '8,6,6,6,7', 'got=' + TT4s3.Join(Ch, 'kind'));
    var DeclThing: Integer:= TT4s3.LineRx(SymSrc, '^\s*TThing = class');
    FRec.Add('TThing range.start.line is the declaration line (0-based)', TT4s1.Str(Thing, 'range.start.line') = IntToStr(DeclThing),
      'want=' + IntToStr(DeclThing) + ' got=' + TT4s1.Str(Thing, 'range.start.line'));
    FRec.Add('TThing range ends after it starts', StrToIntDef(TT4s1.Str(Thing, 'range.end.line'), -1) > StrToIntDef(TT4s1.Str(Thing, 'range.start.line'), 0));
    FRec.Add('TThing selectionRange line', TT4s1.Str(Thing, 'selectionRange.start.line') = IntToStr(DeclThing));
    var Col: Integer:= TT4s1.LineAt(SymSrc, DeclThing).IndexOf('TThing');
    FRec.Add('TThing selectionRange is the name token', (TT4s1.Str(Thing, 'selectionRange.start.character') = IntToStr(Col)) and
      (TT4s1.Str(Thing, 'selectionRange.end.character') = IntToStr(Col + 6)), 'want=' + IntToStr(Col) + ' got=' + TT4s1.Str(Thing, 'selectionRange.start.character'));  // dl:ok magic-literal@01ad -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var Thr: TJSONValue:= TT4s3.SymFind(Ch, 'Thrice');
    var DeclThr: Integer:= TT4s3.LineRx(SymSrc, '^\s*procedure Thrice;');
    FRec.Add('Thrice line is its interface declaration line', TT4s1.Str(Thr, 'range.start.line') = IntToStr(DeclThr), 'got=' + TT4s1.Str(Thr, 'range.start.line'));
    var ColThr: Integer:= TT4s1.LineAt(SymSrc, DeclThr).IndexOf('Thrice');
    FRec.Add('Thrice selectionRange is the name token (not the keyword)', (TT4s1.Str(Thr, 'selectionRange.start.character') = IntToStr(ColThr)) and
      (TT4s1.Str(Thr, 'selectionRange.end.character') = IntToStr(ColThr + 6)), 'want=' + IntToStr(ColThr) + ' got=' + TT4s1.Str(Thr, 'selectionRange.start.character'));  // dl:ok magic-literal@7441 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    FRec.Add('Count line', TT4s1.Str(TT4s3.SymFind(Ch, 'Count'), 'range.start.line') = IntToStr(TT4s3.LineRx(SymSrc, '^\s*property Count')));
    var Drv: TJSONValue:= TT4s3.SymFind(Top, 'Driver');
    FRec.Add('Driver line is its interface declaration line', TT4s1.Str(Drv, 'range.start.line') = IntToStr(TT4s3.LineRx(SymSrc, '^procedure Driver;')));
    var All: string:= ',' + TT4s3.AllNames(Top) + ',';
    FRec.Add('no local variable T anywhere', not All.Contains(',T,'), 'all=' + All);
    FRec.Add('CONTROL: the routine Driver does appear', All.Contains(',Driver,'));
    FRec.Add('Driver has no children', (Drv <> nil) and (TT4s3.Path(Drv, 'children') = nil));
    FRec.Add('range contains selectionRange for every symbol (uLens)', TT4s3.ContainmentBad(Top) = '', 'bad=' + TT4s3.ContainmentBad(Top));
  finally
    R.Free;
  end;
  // S6: the OPEN BUFFER wins over the file on disk (the Thrice declaration indented 6 more columns).
  var Buf: string:= '';
  for var L: string in SymSrc.Replace(#13#10, #10).TrimRight([#10]).Split([#10]) do
    Buf:= Buf + (if TT4s3.LineRx(L, '^\s*procedure Thrice;') = 0 then '      ' else '') + L + #13#10;
  var Rb: TT4fRpcResult:= Session(pFx, Uri, Buf);
  try
    var BThr: TJSONValue:= TT4s3.SymFind(TT4s3.Elems(TT4s3.Path(TT4s3.SymFind(TT4s3.Elems(Rb.ResultOf(ReqId)), 'TThing'), 'children')), 'Thrice');
    var Want: Integer:= TT4s1.LineAt(SymSrc, TT4s3.LineRx(SymSrc, '^\s*procedure Thrice;')).IndexOf('Thrice') + 6;  // dl:ok magic-literal@d0b3 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    FRec.Add('S6: selectionRange follows the OPEN BUFFER, not the disk file', TT4s1.Str(BThr, 'selectionRange.start.character') = IntToStr(Want),
      'want=' + IntToStr(Want) + ' got=' + TT4s1.Str(BThr, 'selectionRange.start.character'));
  finally
    Rb.Free;
  end;
end;

procedure TDLT4fs3LspDocumentSymbolGuardTest.CheckEdge(pFx: TC4Fx);
const
  EdgeKids: array[0..2] of string = ('Over', 'Over', 'Make');
begin
  var R: TT4fRpcResult:= Session(pFx, TT4s3.VsCodeUri(pFx.P('src\uEdge.pas')), '');
  try
    FRec.Add('edge file answered', R.ResultOf(ReqId) is TJSONArray);
    var Top: TArray<TJSONValue>:= TT4s3.Elems(R.ResultOf(ReqId));
    FRec.Add('edge control: top level = TEdge,Spare,Wrapped2', TT4s3.Join(Top, 'name') = 'TEdge,Spare,Wrapped2', 'got=' + TT4s3.Join(Top, 'name'));
    FRec.Add('range contains selectionRange for every symbol (uEdge)', TT4s3.ContainmentBad(Top) = '', 'bad=' + TT4s3.ContainmentBad(Top));
    var Ech: TArray<TJSONValue>:= TT4s3.Elems(TT4s3.Path(TT4s3.SymFind(Top, 'TEdge'), 'children'));
    FRec.Add('overload pair: two Over children plus Make', TT4s3.Join(Ech, 'name') = 'Over,Over,Make', 'got=' + TT4s3.Join(Ech, 'name'));
    while Length(Ech) < Length(EdgeKids) do  // too few children (the pair check above already failed): pad with nil, the nil-safe reads below then fail their checks
      Ech:= Ech + [nil];
    var O1: Integer:= TT4s3.LineRx(EdgeSrc, '^\s*procedure Over\(A');
    var O2: Integer:= TT4s3.LineRx(EdgeSrc, '^\s*procedure Over\(const');
    FRec.Add('overload 1 on its own declaration line', TT4s1.Str(Ech[0], 'range.start.line') = IntToStr(O1), 'want=' + IntToStr(O1));
    FRec.Add('overload 2 on its own declaration line', TT4s1.Str(Ech[1], 'range.start.line') = IntToStr(O2), 'want=' + IntToStr(O2));
    var Oc: Integer:= TT4s1.LineAt(EdgeSrc, O2).IndexOf('Over');
    FRec.Add('overload 2 selectionRange is the name token', (TT4s1.Str(Ech[1], 'selectionRange.start.character') = IntToStr(Oc)) and
      (TT4s1.Str(Ech[1], 'selectionRange.end.character') = IntToStr(Oc + 4)), 'want=' + IntToStr(Oc));  // dl:ok magic-literal@ce24 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var Mc: Integer:= TT4s1.LineAt(EdgeSrc, TT4s3.LineRx(EdgeSrc, '^\s*class procedure Make')).IndexOf('Make');
    FRec.Add('class procedure: kind 6, selectionRange is Make (not the keyword)', (TT4s1.Str(Ech[2], 'kind') = '6') and
      (TT4s1.Str(Ech[2], 'selectionRange.start.character') = IntToStr(Mc)) and (TT4s1.Str(Ech[2], 'selectionRange.end.character') = IntToStr(Mc + 4)), 'want=' + IntToStr(Mc));  // dl:ok magic-literal@12a0 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var Sp: TJSONValue:= TT4s3.SymFind(Top, 'Spare');
    var Sl: Integer:= TT4s3.LineRx(EdgeSrc, '^\{ Spare \} procedure Spare;');
    var Sc: Integer:= TT4s1.LineAt(EdgeSrc, Sl).LastIndexOf('Spare');
    FRec.Add('name in a comment before the declaration: selectionRange is the declared name', (TT4s1.Str(Sp, 'selectionRange.start.line') = IntToStr(Sl)) and
      (TT4s1.Str(Sp, 'selectionRange.start.character') = IntToStr(Sc)), 'want=' + IntToStr(Sc));
    var W: TJSONValue:= TT4s3.SymFind(Top, 'Wrapped2');
    var Wl: Integer:= TT4s3.LineRx(EdgeSrc, '^procedure$');
    FRec.Add('multi-line declaration: selectionRange stays on the declaration line (keyword-column fallback)',
      (TT4s1.Str(W, 'selectionRange.start.line') = TT4s1.Str(W, 'range.start.line')) and (TT4s1.Str(W, 'range.start.line') = IntToStr(Wl)), 'want=' + IntToStr(Wl));
  finally
    R.Free;
  end;
end;

procedure TDLT4fs3LspDocumentSymbolGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-dsym');
  try
    Fx.Put('src\uLens.pas', SymSrc);
    Fx.Put('src\uEdge.pas', EdgeSrc);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    CheckLens(Fx);
    CheckEdge(Fx);
    var R2: TT4fRpcResult:= Session(Fx, 'file:///c%3A/no/such/dir/Nope.pas', '');
    try
      FRec.Add('unknown URI answers [] (not an error)', (R2.ResultOf(ReqId) is TJSONArray) and (TJSONArray(R2.ResultOf(ReqId)).Count = 0) and
        (R2.ErrorOf(ReqId) = nil));
    finally
      R2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspDocumentSymbolGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspDocumentSymbolGuardTest.T1LspDocumentSymbolCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspDocumentSymbolCheck', ['fixture indexed', 'initialize advertises documentSymbolProvider', 'the method answered (not -32601)',
    'top level = unit members in source order', 'the unit symbol is not a root', 'kind of TThing is 5', 'kind of TColor is 10', 'kind of MaxItems is 14',
    'kind of GCounter is 13', 'kind of Driver is 12', 'TThing.children names', 'TThing.children kinds 8,6,6,6,7',
    'TThing range.start.line is the declaration line (0-based)', 'TThing range ends after it starts', 'TThing selectionRange line',
    'TThing selectionRange is the name token', 'Thrice line is its interface declaration line', 'Thrice selectionRange is the name token (not the keyword)',
    'Count line', 'Driver line is its interface declaration line', 'no local variable T anywhere', 'CONTROL: the routine Driver does appear', 'Driver has no children',
    'range contains selectionRange for every symbol (uLens)', 'S6: selectionRange follows the OPEN BUFFER, not the disk file', 'edge file answered',
    'edge control: top level = TEdge,Spare,Wrapped2', 'range contains selectionRange for every symbol (uEdge)', 'overload pair: two Over children plus Make',
    'overload 1 on its own declaration line', 'overload 2 on its own declaration line', 'overload 2 selectionRange is the name token',
    'class procedure: kind 6, selectionRange is Make (not the keyword)', 'name in a comment before the declaration: selectionRange is the declared name',
    'multi-line declaration: selectionRange stays on the declaration line (keyword-column fallback)', 'unknown URI answers [] (not an error)']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspDocumentSymbolGuardTest);

end.
