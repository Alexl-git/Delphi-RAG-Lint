unit DLT.T4fs3.LspImplDeclGuard;

/// <summary>Twin of run_lsp_impl_decl_guard.ps1: `textDocument/implementation` and `textDocument/declaration` are advertised and answered: implementation of a virtual method = its own body plus every descendant's same-named method (ordered by line), one body for a lone routine, declaration from a body header = the class-declaration line, [] (never an error) on whitespace; plus the T4 cases: abstract with a bodied descendant, a bodiless abstract descendant, an interface method, a forward-declared class and routine.</summary>
/// <remarks>Same 18 checks as the runner (1:1; the runner's three conditional checks on the two Locations are always asserted). Two scripted LSP sessions (uImpl: ids 11..15; uImpl2: ids 11..17; stdin from a file, spawned private engine) against one scratch fixture DB. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_impl_decl_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspImplDeclGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspImplDeclCheck(const pId: string);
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
  Src =
    'unit uImpl;'#10#10'interface'#10#10'type'#10'  TBase = class'#10'  public'#10'    procedure Foo; virtual;'#10'  end;'#10#10'  TDerived = class(TBase)'#10'  public'#10 +
    '    procedure Foo; override;'#10'  end;'#10#10'procedure Solo;'#10#10'implementation'#10#10'procedure TBase.Foo;'#10'begin'#10'end;'#10#10'procedure TDerived.Foo;'#10'begin'#10 +
    '  inherited;'#10'end;'#10#10'procedure Solo;'#10'begin'#10'end;'#10#10'end.'#10;
  Src2 =
    'unit uImpl2;'#10#10'interface'#10#10'type'#10'  TFwdCls = class;'#10#10'  IShape = interface'#10'    procedure Draw;'#10'  end;'#10#10'  TShapeBase = class(TObject, IShape)'#10 +
    '  public'#10'    procedure Draw; virtual; abstract;'#10'  end;'#10#10'  TCircle = class(TShapeBase)'#10'  public'#10'    procedure Draw; override;'#10'  end;'#10#10 +
    '  TAbs = class'#10'  public'#10'    procedure Foo; virtual; abstract;'#10'  end;'#10#10'  TAbsDer = class(TAbs)'#10'  public'#10'    procedure Foo; override; abstract;'#10'  end;'#10#10 +
    '  TFwdCls = class'#10'  public'#10'    procedure Zed;'#10'  end;'#10#10'procedure Other;'#10#10'implementation'#10#10'procedure Fwd; forward;'#10#10'procedure TCircle.Draw;'#10'begin'#10'end;'#10#10 +
    'procedure Other;'#10'begin'#10'  Fwd;'#10'end;'#10#10'procedure Fwd;'#10'begin'#10'end;'#10#10'end.'#10;
  Impl = 'textDocument/implementation';
  Decl = 'textDocument/declaration';

/// <summary>A request at pLine whose character is the index of pWord in that line of pText + 1.</summary>
function ReqAt(const pMethod, pUri, pText: string; pLine: Integer; const pWord: string): TT4fLspReq;
begin
  Result:= TT4fLspReq.Req(pMethod, TT4fRpc.PosParams(pUri, pLine, TT4s1.LineAt(pText, pLine).IndexOf(pWord) + 1));
end;

/// <summary>The Location start lines of request pId, joined by ','.</summary>
function Lines(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  for var V: TJSONValue in TT4s3.Elems(pR.ResultOf(pId)) do
    Result:= Result + (if Result = '' then '' else ',') + TT4s1.Str(V, 'range.start.line');
end;

/// <summary>The number of Locations of request pId.</summary>
function Cnt(pR: TT4fRpcResult; pId: Integer): Integer;
begin
  Result:= Length(TT4s3.Elems(pR.ResultOf(pId)));
end;

/// <summary>True when request pId answered an empty array and no error.</summary>
function EmptyOk(pR: TT4fRpcResult; pId: Integer): Boolean;
begin
  Result:= (pR.ResultOf(pId) is TJSONArray) and (Cnt(pR, pId) = 0) and (pR.ErrorOf(pId) = nil);
end;

procedure TDLT4fs3LspImplDeclGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-impl');
  try
    Fx.Put('src\uImpl.pas', Src);
    Fx.Put('src\uImpl2.pas', Src2);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uImpl.pas'));
    var LFooBase: Integer:= TT4s3.LineRx(Src, '^\s*procedure Foo; virtual;');
    var LFooDer: Integer:= TT4s3.LineRx(Src, '^\s*procedure Foo; override;');
    var LSoloDecl: Integer:= TT4s3.LineRx(Src, '^procedure Solo;');
    var BBase: Integer:= TT4s3.LineRx(Src, '^procedure TBase\.Foo;');
    var BDer: Integer:= TT4s3.LineRx(Src, '^procedure TDerived\.Foo;');
    var BSolo: Integer:= TT4s3.LineRx(Src, '^procedure Solo;', LSoloDecl + 1);
    var LBlank: Integer:= TT4s3.LineRx(Src, '^$', 1);
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      ReqAt(Impl, Uri, Src, LFooBase, 'Foo'), ReqAt(Impl, Uri, Src, LSoloDecl, 'Solo'), ReqAt(Decl, Uri, Src, BDer, 'Foo'),
      TT4fLspReq.Req(Impl, TT4fRpc.PosParams(Uri, LBlank, 0)), TT4fLspReq.Req(Decl, TT4fRpc.PosParams(Uri, LBlank, 0))]);
    try
      FRec.Add('initialize advertises implementationProvider', TT4s1.Str(R.ResultOf(1), 'capabilities.implementationProvider') = 'true');
      FRec.Add('initialize advertises declarationProvider', TT4s1.Str(R.ResultOf(1), 'capabilities.declarationProvider') = 'true');
      FRec.Add('the methods answered (not -32601)', (R.ResultOf(11) <> nil) and (R.ResultOf(13) <> nil));  // dl:ok magic-literal@ee25 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      var Imp: TArray<TJSONValue>:= TT4s3.Elems(R.ResultOf(11));  // dl:ok magic-literal@9001 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('implementation of TBase.Foo: exactly 2 Locations', Length(Imp) = 2, 'got=' + IntToStr(Length(Imp)));
      FRec.Add('first is the TBase.Foo body line, character 0', (Length(Imp) = 2) and (TT4s1.Str(Imp[0], 'range.start.line') = IntToStr(BBase)) and
        (TT4s1.Str(Imp[0], 'range.start.character') = '0'), 'want=' + IntToStr(BBase));
      FRec.Add('second is the TDerived.Foo body line (ordered by line)', (Length(Imp) = 2) and (TT4s1.Str(Imp[1], 'range.start.line') = IntToStr(BDer)), 'want=' + IntToStr(BDer));
      FRec.Add('uri is the fixture file', (Length(Imp) = 2) and TT4s1.Str(Imp[0], 'uri').StartsWith('file:') and TT4s1.Str(Imp[0], 'uri').EndsWith('uImpl.pas'));
      FRec.Add('implementation of Solo: exactly 1 Location at its body line', (Cnt(R, 12) = 1) and (Lines(R, 12) = IntToStr(BSolo)), 'got=' + Lines(R, 12) + ' want=' + IntToStr(BSolo));  // dl:ok magic-literal@9d98 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('declaration from TDerived.Foo body header: 1 Location at the class-declaration line', (Cnt(R, 13) = 1) and (Lines(R, 13) = IntToStr(LFooDer)),  // dl:ok magic-literal@4003 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        'got=' + Lines(R, 13) + ' want=' + IntToStr(LFooDer));  // dl:ok magic-literal@d9e9 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('implementation on whitespace answers [] (not an error)', EmptyOk(R, 14));  // dl:ok magic-literal@cc2d -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('declaration on whitespace answers [] (not an error)', EmptyOk(R, 15));  // dl:ok magic-literal@86a2 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    finally
      R.Free;
    end;
    // T4: interface descendant, bodiless (abstract) descendant, forward declarations.
    var Uri2: string:= TT4fRpc.FileUri(Fx.P('src\uImpl2.pas'));
    var LIShapeDraw: Integer:= TT4s3.LineRx(Src2, '^\s*procedure Draw;$');
    var LBaseDraw: Integer:= TT4s3.LineRx(Src2, '^\s*procedure Draw; virtual; abstract;');
    var LAbsFoo: Integer:= TT4s3.LineRx(Src2, '^\s*procedure Foo; virtual; abstract;');
    var LAbsDerFoo: Integer:= TT4s3.LineRx(Src2, '^\s*procedure Foo; override; abstract;');
    var LFwdClsFwd: Integer:= TT4s3.LineRx(Src2, '^\s*TFwdCls = class;');
    var LFwdClsDef: Integer:= TT4s3.LineRx(Src2, '^\s*TFwdCls = class$');
    var BCircle: Integer:= TT4s3.LineRx(Src2, '^procedure TCircle\.Draw;');
    var LFwd: Integer:= TT4s3.LineRx(Src2, '^procedure Fwd; forward;');
    var BFwd: Integer:= TT4s3.LineRx(Src2, '^procedure Fwd;$', LFwd + 1);
    var R2: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      ReqAt(Impl, Uri2, Src2, LBaseDraw, 'Draw'), ReqAt(Impl, Uri2, Src2, LAbsFoo, 'Foo'), ReqAt(Impl, Uri2, Src2, LIShapeDraw, 'Draw'),
      ReqAt(Decl, Uri2, Src2, BFwd, 'Fwd'), ReqAt(Impl, Uri2, Src2, LFwd, 'Fwd'), ReqAt(Decl, Uri2, Src2, BCircle, 'Draw'), ReqAt(Decl, Uri2, Src2, LFwdClsDef, 'TFwdCls')]);
    try
      FRec.Add('T4 abstract method with a bodied descendant: implementation = the descendant body (1 Location)', (Cnt(R2, 11) = 1) and (Lines(R2, 11) = IntToStr(BCircle)),  // dl:ok magic-literal@4615 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        'got=' + Lines(R2, 11) + ' want=' + IntToStr(BCircle));  // dl:ok magic-literal@ba3a -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('T4 bodiless (abstract) descendant: implementation = the descendant DECLARATION line (1 Location)', (Cnt(R2, 12) = 1) and (Lines(R2, 12) = IntToStr(LAbsDerFoo)),  // dl:ok magic-literal@a301 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        'got=' + Lines(R2, 12) + ' want=' + IntToStr(LAbsDerFoo));  // dl:ok magic-literal@9ed9 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('T4 interface method: implementation includes the implementing class method (TShapeBase.Draw declaration)', (',' + Lines(R2, 13) + ',').Contains(',' + IntToStr(LBaseDraw) + ','),  // dl:ok magic-literal@e2ee -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        'got=' + Lines(R2, 13) + ' want-includes=' + IntToStr(LBaseDraw));  // dl:ok magic-literal@50a5 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('T4 forward-declared CLASS: declaration from the full definition = the forward line (ForwardLine branch)', (Cnt(R2, 17) = 1) and (Lines(R2, 17) = IntToStr(LFwdClsFwd)),  // dl:ok large-magic-number@320e, magic-literal@320e -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        'got=' + Lines(R2, 17) + ' want=' + IntToStr(LFwdClsFwd));  // dl:ok large-magic-number@e58c, magic-literal@e58c -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('T4 forward-declared routine: declaration = the forward line, not the body header', (Cnt(R2, 14) = 1) and (Lines(R2, 14) = IntToStr(LFwd)),  // dl:ok magic-literal@7dae -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        'got=' + Lines(R2, 14) + ' want=' + IntToStr(LFwd));  // dl:ok magic-literal@e3cb -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
      FRec.Add('T4 forward-declared routine: implementation = the real body, not the forward line', (Cnt(R2, 15) = 1) and (Lines(R2, 15) = IntToStr(BFwd)),  // dl:ok magic-literal@307c -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
        'got=' + Lines(R2, 15) + ' want=' + IntToStr(BFwd));  // dl:ok magic-literal@9285 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    finally
      R2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspImplDeclGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspImplDeclGuardTest.T1LspImplDeclCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspImplDeclCheck', ['fixture indexed', 'initialize advertises implementationProvider', 'initialize advertises declarationProvider',
    'the methods answered (not -32601)', 'implementation of TBase.Foo: exactly 2 Locations', 'first is the TBase.Foo body line, character 0',
    'second is the TDerived.Foo body line (ordered by line)', 'uri is the fixture file', 'implementation of Solo: exactly 1 Location at its body line',
    'declaration from TDerived.Foo body header: 1 Location at the class-declaration line', 'implementation on whitespace answers [] (not an error)',
    'declaration on whitespace answers [] (not an error)',
    'T4 abstract method with a bodied descendant: implementation = the descendant body (1 Location)',
    'T4 bodiless (abstract) descendant: implementation = the descendant DECLARATION line (1 Location)',
    'T4 interface method: implementation includes the implementing class method (TShapeBase.Draw declaration)',
    'T4 forward-declared CLASS: declaration from the full definition = the forward line (ForwardLine branch)',
    'T4 forward-declared routine: declaration = the forward line, not the body header', 'T4 forward-declared routine: implementation = the real body, not the forward line']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspImplDeclGuardTest);

end.
