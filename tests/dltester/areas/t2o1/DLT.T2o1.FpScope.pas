unit DLT.T2o1.FpScope;

/// <summary>Twin of run_v161_fp_scope.ps1: five false-positive scopes from the 1.60 ORM3 FP-NOISE table, each with a NEGATIVE fixture (the false positive goes silent) and a POSITIVE control (the true case still fires): a param-name-prefix digit, an IDE-required DevExpress unit of a DFM unit, a Type Library import unit, layout arguments and table cells of large-magic-number, hex / float / zero-padded 0 and 1 and Initialize field defaults of magic-literal.</summary>
/// <remarks>Same checks and expectations as the runner (rows a, b, c, d, e; 5+4+2+5+6 = 22 checks). The fixture units are the runner's here-strings, kept verbatim as tests\dltester\areas\t2o1\fixtures\fpscope_*.txt. The engine runs in-process (TDLEngine), stdout only; its rules\ folder is the tester's own staged mirror (the runner re-stages the exe-dir copy first). Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_fp_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1FpScopeTest = class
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
    procedure O1FpScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit;

/// <summary>Writes the fixture file number pN of this runner as pName below the scratch folder.</summary>
procedure PutFix(pFx: TC4Fx; pN: Integer; const pName: string);
begin
  pFx.Put(pName, TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2o1\fixtures\fpscope_' + IntToStr(pN) + '.txt'), TEncoding.ASCII));
end;

/// <summary>The lines of the findings of one rule.</summary>
function LinesOf(const pAll: TArray<TTwinFind>; const pRule: string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F.Line];
end;

/// <summary>Whether a line is in the list.</summary>
function Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

/// <summary>The lines as detail text.</summary>
function Detail(const pLines: TArray<Integer>): string;
begin
  var S: string:= '';
  for var L: Integer in pLines do
    S:= S + (if S = '' then '' else ',') + IntToStr(L);
  Result:= 'lines=' + S;
end;

/// <summary>Whether a finding of the rule sits in the file and its message names the unit.</summary>
function UnitHit(const pAll: TArray<TTwinFind>; const pRule, pFile, pUnit: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and SameText(F.FileName, pFile) and TRegEx.IsMatch(F.Msg, TRegEx.Escape(pUnit)) then
      Exit(True);
end;

/// <summary>How many findings of the rule sit in the file.</summary>
function CountIn(const pAll: TArray<TTwinFind>; const pRule, pFile: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and SameText(F.FileName, pFile) then
      Inc(Result);
end;

procedure TDLT2o1FpScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2ofpscope');
  try
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
    // a  param-name-prefix: a digit after the prefix
    PutFix(Fx, 1, 'uPnp.pas');
    var N: TArray<Integer>:= LinesOf(TTwinKit.Lint(Fx, ['lint', Fx.P('uPnp.pas'), '--rule', 'param-name-prefix']), 'param-name-prefix');
    FRec.Add('a1 A32Bit (digit after prefix A) is silent', not Has(N, 5) and not Has(N, 13), Detail(N));  // dl:ok magic-literal@f850 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('a2 p1Value and A2 are silent', not Has(N, 6) and not Has(N, 17), Detail(N));  // dl:ok large-magic-number@b572, magic-literal@b572 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('a3 control: Count (no prefix) still fires', Has(N, 7), Detail(N));  // dl:ok magic-literal@e262 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('a4 control: P1 (capital P is not the prefix p) still fires', Has(N, 8), Detail(N));  // dl:ok magic-literal@5a10 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('a5 control: Z1 still fires', Has(N, 9), Detail(N));  // dl:ok magic-literal@19ca -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check

    // d  large-magic-number: layout arguments and table cells
    PutFix(Fx, 2, 'uLmn.pas');
    N:= LinesOf(TTwinKit.Lint(Fx, ['lint', Fx.P('uLmn.pas'), '--rule', 'large-magic-number']), 'large-magic-number');
    FRec.Add('d1 SetBounds(8, AY + 3, 210, 17): 210 silent', not Has(N, 17), Detail(N));  // dl:ok large-magic-number@765f, magic-literal@765f -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('d2 Rect(10, 20, 310, 417): 310 / 417 silent', not Has(N, 18), Detail(N));  // dl:ok large-magic-number@3582, magic-literal@3582 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('d3 table cells GTab[3, 4] := 37814080 silent', not Has(N, 19) and not Has(N, 20), Detail(N));  // dl:ok large-magic-number@98c7, magic-literal@98c7 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('d4 control: X := 43200 still fires', Has(N, 21), Detail(N));  // dl:ok large-magic-number@339d, magic-literal@339d -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('d5 control: Compute(5000) nested in SetBounds still fires', Has(N, 22), Detail(N));  // dl:ok large-magic-number@9c15, magic-literal@9c15 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check

    // e  magic-literal: 0 / 1 in hex and float forms, Initialize defaults
    PutFix(Fx, 3, 'uMl.pas');
    N:= LinesOf(TTwinKit.Lint(Fx, ['lint', Fx.P('uMl.pas'), '--rule', 'magic-literal', '--enable', 'magic-literal']), 'magic-literal');
    FRec.Add('e1 0.0 / 1.0 silent', not Has(N, 21) and not Has(N, 22), Detail(N));  // dl:ok large-magic-number@8fac, magic-literal@8fac -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('e2 $0 / $01 / 00 silent', not Has(N, 23) and not Has(N, 24) and not Has(N, 25), Detail(N));  // dl:ok large-magic-number@209b, magic-literal@209b -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('e3 control: 1.5 and $7E still fire', Has(N, 26) and Has(N, 27), Detail(N));  // dl:ok large-magic-number@ee2e, magic-literal@ee2e -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('e4 Initialize field defaults (200, 1.5, $10) silent', not Has(N, 34) and not Has(N, 35) and not Has(N, 36), Detail(N));  // dl:ok large-magic-number@ff20, magic-literal@ff20 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('e5 control: part of an rhs (200 + 3) and a local (300) in Initialize still fire', Has(N, 37) and Has(N, 38), Detail(N));  // dl:ok large-magic-number@5be5, magic-literal@5be5 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check
    FRec.Add('e6 control: the same default outside Initialize still fires', Has(N, 43), Detail(N));  // dl:ok large-magic-number@a491, magic-literal@a491 -- REVIEWED 2026-12-04 DTEST2o: expected fixture line number or literal copied from the runner check

    // b  unused-unit-in-uses: IDE-required DevExpress units of a DFM unit
    PutFix(Fx, 4, 'b\cxGraphics.pas');
    PutFix(Fx, 5, 'b\cxGrid.pas');
    PutFix(Fx, 6, 'b\UtilsX.pas');
    PutFix(Fx, 7, 'b\uForm.pas');
    PutFix(Fx, 8, 'b\uForm.dfm');
    PutFix(Fx, 9, 'b\uPlainForm.pas');
    PutFix(Fx, 10, 'b\uPlainForm.dfm');
    PutFix(Fx, 11, 'b\uNoDfm.pas');
    Fx.Index(Fx.P('b'), Fx.P('b.sqlite'));
    var Fb: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.P('b.sqlite'), '--rule', 'unused-unit-in-uses']);
    var Cnt: string:= 'findings=' + IntToStr(Length(Fb));
    FRec.Add('b1 cxGraphics in uForm (sibling dfm instantiates TcxGrid) is silent', not UnitHit(Fb, 'unused-unit-in-uses', 'uForm.pas', 'cxGraphics'), Cnt);
    FRec.Add('b2 control: UtilsX in uForm still fires', UnitHit(Fb, 'unused-unit-in-uses', 'uForm.pas', 'UtilsX'), Cnt);
    FRec.Add('b3 control: cxGraphics in a DFM unit with no Tcx/Tdx component still fires', UnitHit(Fb, 'unused-unit-in-uses', 'uPlainForm.pas', 'cxGraphics'), Cnt);
    FRec.Add('b4 control: cxGraphics in a unit with no DFM still fires', UnitHit(Fb, 'unused-unit-in-uses', 'uNoDfm.pas', 'cxGraphics'), Cnt);

    // c  unused-global: Type Library import units
    PutFix(Fx, 12, 'c\Foo_TLB.pas');
    PutFix(Fx, 13, 'c\Plain.pas');
    Fx.Index(Fx.P('c'), Fx.P('c.sqlite'));
    var Fc: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.P('c.sqlite'), '--rule', 'unused-global']);
    var Tlb: Integer:= CountIn(Fc, 'unused-global', 'Foo_TLB.pas');
    var Plain: Integer:= CountIn(Fc, 'unused-global', 'Plain.pas');
    FRec.Add('c1 interface consts of Foo_TLB.pas (Type Library import) are silent', Tlb = 0, 'tlb=' + IntToStr(Tlb));
    FRec.Add('c2 control: interface consts of an ordinary unit still fire (2)', Plain = 2, 'plain=' + IntToStr(Plain) + ' total=' + IntToStr(Length(Fc)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1FpScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1FpScopeTest.O1FpScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1FpScopeCheck', ['a1 A32Bit (digit after prefix A) is silent', 'a2 p1Value and A2 are silent', 'a3 control: Count (no prefix) still fires',
    'a4 control: P1 (capital P is not the prefix p) still fires', 'a5 control: Z1 still fires',
    'd1 SetBounds(8, AY + 3, 210, 17): 210 silent', 'd2 Rect(10, 20, 310, 417): 310 / 417 silent', 'd3 table cells GTab[3, 4] := 37814080 silent',
    'd4 control: X := 43200 still fires', 'd5 control: Compute(5000) nested in SetBounds still fires',
    'e1 0.0 / 1.0 silent', 'e2 $0 / $01 / 00 silent', 'e3 control: 1.5 and $7E still fire', 'e4 Initialize field defaults (200, 1.5, $10) silent',
    'e5 control: part of an rhs (200 + 3) and a local (300) in Initialize still fire', 'e6 control: the same default outside Initialize still fires',
    'b1 cxGraphics in uForm (sibling dfm instantiates TcxGrid) is silent', 'b2 control: UtilsX in uForm still fires',
    'b3 control: cxGraphics in a DFM unit with no Tcx/Tdx component still fires', 'b4 control: cxGraphics in a unit with no DFM still fires',
    'c1 interface consts of Foo_TLB.pas (Type Library import) are silent', 'c2 control: interface consts of an ordinary unit still fire (2)']);
  TDUnitX.RegisterTestFixture(TDLT2o1FpScopeTest);

end.
