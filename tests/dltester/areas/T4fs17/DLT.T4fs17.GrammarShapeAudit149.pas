unit DLT.T4fs17.GrammarShapeAudit149;

/// <summary>Twin of run_grammar_shape_audit_149.ps1 (lane 150-RG2): the lint rules and the index read the grammar v1.4.9 shape, Automation named arguments `Foo(Name := Value)` (exprArgNamed): RG_149.pas parses; used-before-assignment ignores the LABEL of a named argument whose name equals an unassigned local but still fires on a real read (positive control); the index records a read ref for the VALUE of a named argument and none for a LABEL.</summary>
/// <remarks>Twin of run_grammar_shape_audit_149.ps1, check for check: 5 labels in the runner's order. Each fixture unit is copied into its own scratch folder and indexed there with the spawned private engine (repository root as working folder, as the runner's Set-Location $Repo); `lint ... --library-db none --enable &lt;rule&gt; --json` reads stdout only (2&gt;$null), the N4 `sql --json` query reads the positional rows. Fixture lines are located by text (case-insensitive first hit); a lost line raises like the runner's throw. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_shape_audit_149.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17GrammarShapeAudit149Test = class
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
    procedure T1S17Gsa149Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  LabN1 = 'N1 RG_149.pas (named arguments) parses';
  LabN2 = 'N2 used-before-assignment ignores named-argument labels';
  LabN3 = 'N3 used-before-assignment still fires on a real read (positive control)';
  LabN4v = 'N4 named-argument VALUE lTmp is a read ref';
  LabN4l = 'N4 named-argument LABEL Format/FileName is no ref';

/// <summary>The runners' Get-RgLine: 1-based line of the first line holding the text (case-insensitive substring).</summary>
/// <exception cref="EArgumentException">The fixture lost the line.</exception>
function RgLine(const pFile, pText: string): Integer;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if Pos(LowerCase(pText), LowerCase(Lines[I])) > 0 then  // dl:ok pos-for-contains@26fa -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
      Exit(I + 1);
  raise EArgumentException.Create('fixture ' + pFile + ' lost the line ''' + pText + '''');
end;

/// <summary>Whether a text is in a list (PowerShell -contains: case-insensitive).</summary>
function HasText(const pList: TArray<string>; const pText: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pText) then
      Exit(True);
end;

procedure TDLT4fs17GrammarShapeAudit149Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-gsa149');
  try
    Fx.Cwd:= TDLPaths.RepoRoot;
    var FxDir: string:= TDLPaths.Repo('tests\fixtures\grammar-shape-audit');
    for var Unit_: string in ['RG_149', 'RG_149b'] do
    begin
      var One: string:= Fx.P(Unit_);
      TDirectory.CreateDirectory(One);
      TFile.Copy(TPath.Combine(FxDir, Unit_ + '.pas'), TPath.Combine(One, Unit_ + '.pas'));
      TT3.Go(Fx, ['index', One, '--db', TPath.Combine(One, 'db.sqlite')]);
    end;

    // N1
    var A: string:= Fx.P('RG_149');
    var Errs: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', TPath.Combine(A, 'RG_149.pas'), '--db', TPath.Combine(A, 'db.sqlite'), '--library-db', 'none', '--enable', 'syntax-error,parser-error']);
    var ErrCount: Integer:= 0;
    var ErrLines: string:= '';
    for var E: TTwinFind in Errs do
      if (E.Rule = 'syntax-error') or (E.Rule = 'parser-error') then
      begin
        Inc(ErrCount);
        ErrLines:= ErrLines + (if ErrLines = '' then '' else ',') + E.Line.ToString;
      end;
    FRec.Add(LabN1, ErrCount = 0, 'errors at lines ' + ErrLines);

    // N2 / N3
    var B: string:= Fx.P('RG_149b');
    var PasB: string:= TPath.Combine(FxDir, 'RG_149b.pas');
    var Fb: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', TPath.Combine(B, 'RG_149b.pas'), '--db', TPath.Combine(B, 'db.sqlite'), '--library-db', 'none', '--enable', 'used-before-assignment']);
    var Uba: TArray<Integer>:= TT3.LinesOf(Fb, 'used-before-assignment');
    var LnLabel1: Integer:= RgLine(PasB, 'pSheet.AutoFormat(FileName');
    var LnLabel2: Integer:= RgLine(PasB, 'pSheet.Do(Count := 3)');
    var LnRead: Integer:= RgLine(PasB, 'Result := Count');
    FRec.Add(LabN2, (not TT3.Has(Uba, LnLabel1)) and (not TT3.Has(Uba, LnLabel2)), 'fires at lines ' + TT3.Show(Uba));
    FRec.Add(LabN3, TT3.Has(Uba, LnRead));

    // N4
    var Q: string:= 'select kind, name_text, start_line from refs where start_line in (' + RgLine(PasB, 'pSheet.Other(Format').ToString + ', ' + LnLabel1.ToString + ') and kind = ''read''';
    var Rows: TTwinRows:= TT3.Sql(Fx, TPath.Combine(B, 'db.sqlite'), Q);
    var Names: TArray<string>:= nil;
    for var R: TArray<string> in Rows.Rows do
      Names:= Names + [R[1]];
    FRec.Add(LabN4v, HasText(Names, 'lTmp'), 'read refs: ' + string.Join(',', Names));
    FRec.Add(LabN4l, (not HasText(Names, 'Format')) and (not HasText(Names, 'FileName')));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17GrammarShapeAudit149Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17GrammarShapeAudit149Test.T1S17Gsa149Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17Gsa149Check', [LabN1, LabN2, LabN3, LabN4v, LabN4l]);
  TDUnitX.RegisterTestFixture(TDLT4fs17GrammarShapeAudit149Test);

end.
