unit DLT.T4fs17.GrammarShapeAudit;

/// <summary>Twin of run_grammar_shape_audit.ps1 (lane 149-GA): the tree-walking lint rules read the grammar v1.4.4 / v1.4.5 shapes: (b) is-always-true on `is TBase`, `is GA_IsDotted.TBase` (typerefDot) and `is TBase and pFlag` (grouping) with its negative control, (a) constant-condition / else-after-exit / identical-then-else on the ifElse forms, (c) not-comparison-precedence and unsigned-compare-always-true on the comparison grouping, (d) GA_NewSyntax.pas parses without a syntax-error / parser-error finding and is still linted.</summary>
/// <remarks>Twin of run_grammar_shape_audit.ps1, check for check: 13 labels in the runner's order, fixtures read in place from tests\fixtures\grammar-shape-audit (never written). Every engine call is the SPAWNED private engine from the repository root as working folder (the runner's Set-Location $Repo); `lint --json` reads stdout only (2&gt;$null). Fixture lines are found by text (case-insensitive, first hit, like Select-String -SimpleMatch); a lost fixture line raises like the runner's throw. The store-backed (b) checks use a scratch DB indexed from the isdotted fixture folder. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_shape_audit.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17GrammarShapeAuditTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17GrammarShapeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  LabB1 = 'B1 is-always-true on `is TBase` (positive control)';
  LabB2 = 'B2 is-always-true on `is GA_IsDotted.TBase` (typerefDot)';
  LabB3 = 'B3 is-always-true on `is TBase and pFlag` (grouping)';
  LabB4 = 'B4 no is-always-true on `is TOther` (negative control)';
  LabA1t = 'A1 constant-condition on `if True then .. else ..`';
  LabA1f = 'A1 constant-condition on `if False then .. else ..`';
  LabA2x = 'A2 else-after-exit on `if .. then Exit else DoB`';
  LabA2i = 'A2 identical-then-else on `if .. then DoA else DoA`';
  LabC1n = 'C1 not-comparison-precedence on `not pA < pB`';
  LabC1p = 'C1 unsigned-compare-always-true on `pW < 0` (positive control)';
  LabC1s = 'C1 no unsigned-compare-always-true on `pA + pW < 0`';
  LabD1p = 'D1 GA_NewSyntax.pas parses (no syntax-error / parser-error)';
  LabD1c = 'D1 positive control: the unit is linted (unprotected-object-free fires)';

/// <summary>The runners' Get-GaLine: 1-based line of the first line holding the text (case-insensitive substring); a lost fixture line is a broken fixture.</summary>
/// <exception cref="EArgumentException">The fixture lost the line.</exception>
function GaLine(const pFile, pText: string): Integer;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if Pos(LowerCase(pText), LowerCase(Lines[I])) > 0 then  // dl:ok pos-for-contains@26fa -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
      Exit(I + 1);
  raise EArgumentException.Create('fixture ' + pFile + ' lost the line ''' + pText + '''');
end;

/// <summary>The runners' Test-GaHit: a finding of the rule on the line.</summary>
function GaHit(const pFinds: TArray<TTwinFind>; const pRule: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pFinds do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Exit(True);
end;

procedure TDLT4fs17GrammarShapeAuditTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-gsa');
  try
    Fx.Cwd:= TDLPaths.RepoRoot;
    var FxDir: string:= TDLPaths.Repo('tests\fixtures\grammar-shape-audit');

    // (b) store-backed: is-always-true through TRefTypeScan.WrittenType
    var IsDir: string:= TPath.Combine(FxDir, 'isdotted');
    var IsPas: string:= TPath.Combine(IsDir, 'GA_IsDotted.pas');
    var Db: string:= Fx.P('isdotted.sqlite');
    TT3.Go(Fx, ['index', IsDir, '--db', Db]);
    var F: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', IsPas, '--db', Db, '--rule', 'is-always-true']);
    FRec.Add(LabB1, GaHit(F, 'is-always-true', GaLine(IsPas, 'pLeaf is TBase then')));
    FRec.Add(LabB2, GaHit(F, 'is-always-true', GaLine(IsPas, 'pLeaf is GA_IsDotted.TBase then')));
    FRec.Add(LabB3, GaHit(F, 'is-always-true', GaLine(IsPas, 'pLeaf is TBase and pFlag')));
    FRec.Add(LabB4, not GaHit(F, 'is-always-true', GaLine(IsPas, 'pLeaf is TOther then')));

    // (a) if..else is ifElse
    var IfPas: string:= TPath.Combine(FxDir, 'GA_IfElse.pas');
    F:= TT3.Finds(Fx, ['lint', IfPas, '--rule', 'constant-condition,else-after-exit,identical-then-else']);
    FRec.Add(LabA1t, GaHit(F, 'constant-condition', GaLine(IfPas, 'if True then DoA else DoB')));
    FRec.Add(LabA1f, GaHit(F, 'constant-condition', GaLine(IfPas, 'if False then DoA else DoB')));
    FRec.Add(LabA2x, GaHit(F, 'else-after-exit', GaLine(IfPas, 'if pFlag then Exit else DoB')));
    FRec.Add(LabA2i, GaHit(F, 'identical-then-else', GaLine(IfPas, 'if pFlag then DoA else DoA')));

    // (c) comparison grouping
    var BinPas: string:= TPath.Combine(FxDir, 'GA_Binary.pas');
    F:= TT3.Finds(Fx, ['lint', BinPas, '--rule', 'not-comparison-precedence,unsigned-compare-always-true']);
    FRec.Add(LabC1n, GaHit(F, 'not-comparison-precedence', GaLine(BinPas, 'if not pA < pB then')));
    FRec.Add(LabC1p, GaHit(F, 'unsigned-compare-always-true', GaLine(BinPas, 'if pW < 0 then')));
    FRec.Add(LabC1s, not GaHit(F, 'unsigned-compare-always-true', GaLine(BinPas, 'if pA + pW < 0 then')));

    // (d) newly parsing constructs
    var NewPas: string:= TPath.Combine(FxDir, 'GA_NewSyntax.pas');
    F:= TT3.Finds(Fx, ['lint', NewPas]);
    var Syn: string:= '';
    var SynCount: Integer:= 0;
    var NFree: Integer:= 0;
    for var X: TTwinFind in F do
    begin
      if (X.Rule = 'syntax-error') or (X.Rule = 'parser-error') then
      begin
        Inc(SynCount);
        Syn:= Syn + (if Syn = '' then '' else ',') + X.Line.ToString;
      end;
      if X.Rule = 'unprotected-object-free' then
        Inc(NFree);
    end;
    FRec.Add(LabD1p, SynCount = 0, 'lines: ' + Syn);
    FRec.Add(LabD1c, NFree > 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17GrammarShapeAuditTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17GrammarShapeAuditTest.T1S17GrammarShapeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17GrammarShapeCheck', [LabB1, LabB2, LabB3, LabB4, LabA1t, LabA1f, LabA2x, LabA2i, LabC1n, LabC1p, LabC1s, LabD1p, LabD1c]);
  TDUnitX.RegisterTestFixture(TDLT4fs17GrammarShapeAuditTest);

end.
