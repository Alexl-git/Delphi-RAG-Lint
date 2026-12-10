unit DLT.T4fs17.V152BkOwngated;

/// <summary>Twin of run_v152_BK-OWNGATED.ps1 (lane BK-OWNGATED, 1.52): GA-1 cyclomatic-complexity and cognitive-complexity count an if-EXPRESSION (grammar node exprIf) as a decision point (cyclomatic +1 each; cognitive 1 + nesting, an else-if expression arm is the hybrid +1); EX1 by-value-arg-before-assignment is folded into the ON rule used-before-assignment (error when no path assigned, warning when some path did) and its old id is gone from the catalogue. Every negative has a positive control beside it.</summary>
/// <remarks>Twin of run_v152_BK-OWNGATED.ps1; 22 labels as the runner (1:1, same conditions; the runner's `EX negative: $n silent` loop is 2 checks, one id per name). Fixtures are the runner's verbatim under a scratch folder; every engine call is spawned with the worktree's rules directory, `lint` in the fixture folder as the runner does, and compares are case-insensitive as PowerShell -eq / -match are. The runner never starts node; the "node" tag of the slice was a keyword hit. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-OWNGATED.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V152BkOwngatedTest = class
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
    procedure T1S17BkOwngatedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  GaUnit = '''
    unit uGaExpr;
    interface
    function TwoExprIf(A, B: Boolean): Integer;
    function StmtIf(A: Boolean): Integer;
    function NoBranch: Integer;
    function ExprElseIf(A, B: Boolean): Integer;
    function NestedExprIf(A, B: Boolean): Integer;
    implementation
    function TwoExprIf(A, B: Boolean): Integer;
    begin
      Result := (if A then 1 else 2) + (if B then 3 else 4);
    end;
    function StmtIf(A: Boolean): Integer;
    begin
      if A then Result := 1 else Result := 2;
    end;
    function NoBranch: Integer;
    begin
      Result := 7;
    end;
    function ExprElseIf(A, B: Boolean): Integer;
    begin
      Result := if A then 1 else if B then 2 else 3;
    end;
    function NestedExprIf(A, B: Boolean): Integer;
    begin
      if A then
        Result := if B then 1 else 2
      else
        Result := 0;
    end;
    end.
    ''';
  GaCfg = '{ "thresholds": { "cyclomatic-complexity": 0, "cognitive-complexity": 0 } }';
  ExTypes = '''
    unit uBvTypes;
    interface
    type
      TGetter = class
      public
        procedure Take(V: Integer);
        procedure TakeC(const V: Integer);
        procedure GetOut(out V: Integer);
      end;
    implementation
    procedure TGetter.Take(V: Integer); begin end;
    procedure TGetter.TakeC(const V: Integer); begin end;
    procedure TGetter.GetOut(out V: Integer); begin V := 1; end;
    end.
    ''';
  ExUse = '''
    unit uBvUse;
    interface
    uses uBvTypes;
    procedure Use(const V: Integer);
    procedure Cases(G: TGetter; B: Boolean);
    implementation
    procedure Use(const V: Integer); begin end;
    procedure Cases(G: TGetter; B: Boolean);
    var
      tbvDefinite, tbvConst, tbvMay: Integer;
      cbvAssigned, cbvOut, cbvBare: Integer;
    begin
      G.Take(tbvDefinite);
      G.TakeC(tbvConst);
      if B then tbvMay := 1;
      G.Take(tbvMay);
      cbvAssigned := 1;
      G.Take(cbvAssigned);
      G.GetOut(cbvOut);
      G.Take(cbvOut);
      Use(cbvBare);
    end;
    end.
    ''';
  CY = 'cyclomatic-complexity';
  CG = 'cognitive-complexity';
  UBA = 'used-before-assignment';
  OLD = 'by-value-arg-before-assignment';
  Cyclo2 = 2;
  Cyclo3 = 3;

function NameOf(const pFind: TTwinFind): string;
begin
  var M: TMatch:= TRegEx.Match(pFind.Msg, '"([^"]+)"');
  Result:= M.Groups[1].Value;
end;

function Has(const pFinds: TArray<TTwinFind>; const pRule, pName: string; const pSev: string = ''): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pFinds do
    if SameText(F.Rule, pRule) and SameText(NameOf(F), pName) and ((pSev = '') or SameText(F.Severity, pSev)) then
      Exit(True);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4fs17V152BkOwngatedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-bkowngated');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    // ---------------- GA-1 ----------------
    Fx.Put('ga\uGaExpr.pas', GaUnit + #10);
    Fx.Put('ga\cfg.json', GaCfg + #10);
    var GaPas: string:= Fx.P('ga\uGaExpr.pas');
    var GaLines: TArray<string>:= TFile.ReadAllLines(GaPas);
    Fx.Cwd:= Fx.P('ga');
    var Gf: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint', GaPas, '--config', Fx.P('ga\cfg.json'), '--rules-dir', Rules, '--rule', CY + ',' + CG, '--json']).StdOut);
    Fx.Cwd:= '';
    var Score: TFunc<string, string, Integer>:= function(pRule, pRoutine: string): Integer
      begin
        Result:= 0;
        for var F: TTwinFind in Gf do
        begin
          if not SameText(F.Rule, pRule) then Continue;
          if not TRegEx.IsMatch(GaLines[(F.Line - 1 + Length(GaLines)) mod Length(GaLines)], '\b' + pRoutine + '\b', [roIgnoreCase]) then Continue;
          var M: TMatch:= TRegEx.Match(F.Msg, 'complexity (\d+)', [roIgnoreCase]);
          if M.Success then Exit(StrToInt(M.Groups[1].Value));
        end;
      end;
    FRec.Add('GA control: statement if is cyclomatic 2', Score(CY, 'StmtIf') = Cyclo2);
    FRec.Add('GA control: no branch is cyclomatic 1', Score(CY, 'NoBranch') = 1);
    FRec.Add('GA control: statement if is cognitive 1', Score(CG, 'StmtIf') = 1);
    FRec.Add('GA cyclomatic counts each if-expression (2 -> 3)', Score(CY, 'TwoExprIf') = Cyclo3, 'got ' + IntToStr(Score(CY, 'TwoExprIf')));
    FRec.Add('GA cyclomatic counts an else-if expression chain (3)', Score(CY, 'ExprElseIf') = Cyclo3, 'got ' + IntToStr(Score(CY, 'ExprElseIf')));
    FRec.Add('GA cyclomatic counts if-expression under an if (3)', Score(CY, 'NestedExprIf') = Cyclo3, 'got ' + IntToStr(Score(CY, 'NestedExprIf')));
    FRec.Add('GA cognitive: two flat if-expressions = 2', Score(CG, 'TwoExprIf') = Cyclo2, 'got ' + IntToStr(Score(CG, 'TwoExprIf')));
    FRec.Add('GA cognitive: else-if expression arm is hybrid (+1) = 2', Score(CG, 'ExprElseIf') = Cyclo2, 'got ' + IntToStr(Score(CG, 'ExprElseIf')));
    FRec.Add('GA cognitive: if-expression nested in an if pays nesting = 3', Score(CG, 'NestedExprIf') = Cyclo3, 'got ' + IntToStr(Score(CG, 'NestedExprIf')));

    // ---------------- EX1 ----------------
    Fx.Put('ex\uBvTypes.pas', ExTypes + #10);
    Fx.Put('ex\uBvUse.pas', ExUse + #10);
    var Use: string:= Fx.P('ex\uBvUse.pas');
    var Db: string:= TT4fDb.Guard(Fx.P('bv.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('ex'), '--db', Db]);
    FRec.Add('EX index built', TFile.Exists(Db), Db);
    var Dflt: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint', Use, '--db', Db, '--rules-dir', Rules, '--json']).StdOut);
    var Only: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint', Use, '--db', Db, '--rules-dir', Rules, '--rule', UBA, '--json']).StdOut);
    var LaFile: string:= Fx.P('la.txt');
    var AllT: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--library-db', 'none', '--output', LaFile]).Both;
    var AllR: string:= if TFile.Exists(LaFile) then TFile.ReadAllText(LaFile) else '';
    var Cat: string:= TT3.Go(Fx, ['rules', '--json', '--rules-dir', Rules]).StdOut;
    FRec.Add('EX control: bare Use(cbvBare) reports under used-before-assignment', Has(Dflt, UBA, 'cbvBare'));
    FRec.Add('EX default run: G.Take(tbvDefinite) reports under used-before-assignment, error', Has(Dflt, UBA, 'tbvDefinite', 'error'));
    FRec.Add('EX default run: G.TakeC(tbvConst) reports (const counts as by value)', Has(Dflt, UBA, 'tbvConst'));
    FRec.Add('EX default run: possible path is a warning', Has(Dflt, UBA, 'tbvMay', 'warning'));
    var Tbv: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in Dflt do
      if SameText(F.Rule, UBA) and SameText(NameOf(F), 'tbvDefinite') then
        Tbv:= Tbv + [F];
    var ExLines: TArray<string>:= TFile.ReadAllLines(Use);
    FRec.Add('EX reports once, on the call line', (Length(Tbv) = 1) and TRegEx.IsMatch(ExLines[Tbv[0].Line - 1], 'G\.Take\(tbvDefinite\)', [roIgnoreCase]), 'findings=' + IntToStr(Length(Tbv)));
    FRec.Add('EX negative: cbvAssigned silent', not Has(Dflt, UBA, 'cbvAssigned'));
    FRec.Add('EX negative: cbvOut silent', not Has(Dflt, UBA, 'cbvOut'));
    var OldSeen: Integer:= 0;
    for var F: TTwinFind in Dflt do
      if SameText(F.Rule, OLD) then
        Inc(OldSeen);
    FRec.Add('EX the old id never appears in a finding', OldSeen = 0);
    FRec.Add('EX --rule used-before-assignment runs the by-value pass', Has(Only, UBA, 'tbvDefinite'));
    FRec.Add('EX lint-all default reports the by-value site', Rx(AllT + AllR, 'used-before-assignment: Local "tbvDefinite"'), AllR);
    FRec.Add('EX control: lint-all default reports the bare site', Rx(AllT + AllR, 'used-before-assignment: Local "cbvbare"'));
    FRec.Add('EX catalogue: old id removed', not Rx(Cat, TRegEx.Escape('"' + OLD + '"')));
    FRec.Add('EX catalogue: used-before-assignment listed', Rx(Cat, TRegEx.Escape('"' + UBA + '"')));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17V152BkOwngatedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V152BkOwngatedTest.T1S17BkOwngatedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17BkOwngatedCheck', ['GA control: statement if is cyclomatic 2', 'GA control: no branch is cyclomatic 1', 'GA control: statement if is cognitive 1',
    'GA cyclomatic counts each if-expression (2 -> 3)', 'GA cyclomatic counts an else-if expression chain (3)', 'GA cyclomatic counts if-expression under an if (3)',
    'GA cognitive: two flat if-expressions = 2', 'GA cognitive: else-if expression arm is hybrid (+1) = 2', 'GA cognitive: if-expression nested in an if pays nesting = 3',
    'EX index built', 'EX control: bare Use(cbvBare) reports under used-before-assignment', 'EX default run: G.Take(tbvDefinite) reports under used-before-assignment, error',
    'EX default run: G.TakeC(tbvConst) reports (const counts as by value)', 'EX default run: possible path is a warning', 'EX reports once, on the call line',
    'EX negative: cbvAssigned silent', 'EX negative: cbvOut silent', 'EX the old id never appears in a finding', 'EX --rule used-before-assignment runs the by-value pass',
    'EX lint-all default reports the by-value site', 'EX control: lint-all default reports the bare site', 'EX catalogue: old id removed',
    'EX catalogue: used-before-assignment listed']);
  TDUnitX.RegisterTestFixture(TDLT4fs17V152BkOwngatedTest);

end.
