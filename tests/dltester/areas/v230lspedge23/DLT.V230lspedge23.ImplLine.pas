unit DLT.V230lspedge23.ImplLine;

/// <summary>2.3 LSPEDGE23 (docs\INBOX-lsp-edges-impl-line.md): DelphiLSP answers a method's declaration location as
/// the line of its IMPLEMENTATION (`procedure TFoo.Bar;` below `implementation`), not the interface line the index
/// symbol starts at. The lsp-edges stage must bind such a fact to the one routine whose implementation starts there.</summary>
/// <remarks>The project: FooDecl declares TFoo.Bar (interface line 6, body line 11) and two overloads TFoo.Baz whose
/// bodies share line 14. FxUnit calls GetIt.Bar five times and GetIt.Baz once; Helper's GetIt returns TObject, so the
/// DL resolver binds none of them. Facts are written straight into the sidecar (no DelphiLSP). Category v230lspedge23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>lsp-edges binding by the implementation line, end to end through the engine.</summary>
  [TestFixture]
  [Category('v230lspedge23')]
  TDLV230Lspedge23ImplLineTest = class
  strict private
    FFx: TC4Fx;
    function Index: string;
    procedure PutFact(pLine: Integer; const pName: string; pDeclLine: Integer);
    function Run(const pArgs: array of string): string;
  public
    /// <summary>The project and its index (no sidecar).</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Five name-only sites whose facts name the implementation line of TFoo.Bar all bind as lsp edges
    /// (2.2.0: bound=0 no-target=5).</summary>
    [Test] procedure T1_ImplLineFactBinds;
    /// <summary>Positive control: a fact naming the interface line still binds, as in 2.2.</summary>
    [Test] procedure T2_InterfaceLineFactStillBinds;
    /// <summary>Negative control: two same-name routines whose bodies start on the fact's line bind nothing
    /// (no-target); a fact at the interface line of one of them binds, so the site itself is bindable.</summary>
    [Test] procedure T3_AmbiguousImplLineStaysNoTarget;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  FACTS = '_D-RAG\Fx.typefacts.sqlite';
  SITE_COL = 9;
  FIRST_BAR_SITE = 9;
  BAR_SITES = 5;
  BAZ_SITE = 14;
  BAR_DECL_LINE = 6;
  BAR_IMPL_LINE = 11;
  BAZ_DECL_LINE = 7;
  BAZ_IMPL_LINE = 14;
  SRC_DECL = 'unit FooDecl;' + LF + 'interface' + LF + 'type' + LF + '  TFoo = class' + LF + '  public' + LF +
    '    procedure Bar;' + LF + '    procedure Baz; overload;' + LF + '    procedure Baz(pX: Integer); overload;' + LF +
    '  end;' + LF + 'implementation' + LF + 'procedure TFoo.Bar;' + LF + 'begin' + LF + 'end;' + LF +
    'procedure TFoo.Baz; begin end; procedure TFoo.Baz(pX: Integer); begin end;' + LF + 'end.' + LF;
  SRC_HELPER = 'unit Helper;' + LF + 'interface' + LF + 'function GetIt: TObject;' + LF + 'implementation' + LF +
    'function GetIt: TObject;' + LF + 'begin' + LF + '  Result:= nil;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'procedure Run;' + LF + 'implementation' + LF + 'uses' + LF +
    '  FooDecl, Helper;' + LF + 'procedure Run;' + LF + 'begin' + LF + '  GetIt.Bar;' + LF + '  GetIt.Bar;' + LF +
    '  GetIt.Bar;' + LF + '  GetIt.Bar;' + LF + '  GetIt.Bar;' + LF + '  GetIt.Baz;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FooDecl in ''FooDecl.pas'',' + LF + '  Helper in ''Helper.pas'',' + LF +
    '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Run;' + LF + 'end.' + LF;

procedure TDLV230Lspedge23ImplLineTest.Setup;
begin
  FFx:= TC4Fx.Create('v230-lspedge23');
  FFx.Put('FooDecl.pas', SRC_DECL);
  FFx.Put('Helper.pas', SRC_HELPER);
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Fx.dpr', SRC_DPR);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  Index;
end;

procedure TDLV230Lspedge23ImplLineTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV230Lspedge23ImplLineTest.Index: string;
begin
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index; ' + R.Out);
  Result:= R.Out;
end;

{ The fact DelphiLSP would give for the site at (FxUnit.pas, pLine, SITE_COL): TFoo.<pName> declared in FooDecl.pas pDeclLine. }
procedure TDLV230Lspedge23ImplLineTest.PutFact(pLine: Integer; const pName: string; pDeclLine: Integer);
begin
  var F: TTypeFact:= Default(TTypeFact);
  F.FilePath:= FFx.P('FxUnit.pas');
  F.FileHash:= FileContentHash(F.FilePath);
  F.Line:= pLine;
  F.Col:= SITE_COL;
  F.Name:= pName;
  F.Signature:= 'procedure TFoo.' + pName;
  F.DeclKind:= 'procedure';
  F.OwnerQName:= 'TFoo';
  F.MemberName:= pName;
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

function TDLV230Lspedge23ImplLineTest.Run(const pArgs: array of string): string;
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

procedure TDLV230Lspedge23ImplLineTest.T1_ImplLineFactBinds;
begin
  for var I: Integer:= 0 to BAR_SITES - 1 do
    PutFact(FIRST_BAR_SITE + I, 'Bar', BAR_IMPL_LINE);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=5 used=5 stale=0 bound=5 dl-bound=0 no-target=0', 'stage counts; ' + Log);
  var P: string:= Run(['query', 'find-callers', '--name', 'Bar', '--db', FFx.P(DB)]);
  for var I: Integer:= 0 to BAR_SITES - 1 do
    Assert.Contains(P, Format('FxUnit.pas:%d:%d', [FIRST_BAR_SITE + I, SITE_COL]), 'site bound; ' + P);
  Assert.Contains(P, '[lsp]', 'tagged lsp; ' + P);
end;

procedure TDLV230Lspedge23ImplLineTest.T2_InterfaceLineFactStillBinds;
begin
  PutFact(FIRST_BAR_SITE, 'Bar', BAR_DECL_LINE);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=1 used=1 stale=0 bound=1 dl-bound=0 no-target=0', 'stage counts; ' + Log);
end;

procedure TDLV230Lspedge23ImplLineTest.T3_AmbiguousImplLineStaysNoTarget;
begin
  var Shape: string:= Run(['sql', '--db', FFx.P(DB), '--query',
    Format('SELECT ''n='' || COUNT(*) FROM symbols WHERE name = ''Baz'' AND impl_start_line = %d', [BAZ_IMPL_LINE])]);
  Assert.Contains(Shape, 'n=2', 'precondition: both Baz bodies start on one line; ' + Shape);
  PutFact(BAZ_SITE, 'Baz', BAZ_IMPL_LINE);
  var Log: string:= Index;
  Assert.Contains(Log, 'lsp-edges: facts=1 used=1 stale=0 bound=0 dl-bound=0 no-target=1', 'ambiguous; ' + Log);
  PutFact(BAZ_SITE, 'Baz', BAZ_DECL_LINE);   { same site, the fact replaced: the interface line of one overload }
  Log:= Index;
  Assert.Contains(Log, 'bound=1 dl-bound=0 no-target=0', 'control: the site binds to a unique target; ' + Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Lspedge23ImplLineTest);

end.
