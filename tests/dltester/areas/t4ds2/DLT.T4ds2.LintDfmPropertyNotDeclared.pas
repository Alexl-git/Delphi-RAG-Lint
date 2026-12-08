unit DLT.T4ds2.LintDfmPropertyNotDeclared;

/// <summary>Twin of run_lint_dfm_property_not_declared.ps1 (R1's guard): the dfm-property-not-declared rule reports a property a .dfm sets that the component's class and its ancestors do not declare, and stays SILENT on correct code: a property inherited from an ancestor, a DOTTED property (checked by its first segment only), an ancestor mis-resolved to a RECORD, an UNRESOLVED ancestor, a property inside a collection item block, and a name streamed by an inherited DefineProperties; it still FIRES on a name the class neither declares nor streams, and on a literal outside the DefineProperties span. The CONTROL (the rule is reachable at all, the OptIn trap) comes first and the rule is ON by default (owner ruling 2026-09-14).</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1 (ids = the runner's Check names). The three fixture files are in tests\dltester\areas\t4ds2\fixtures (dfmprop_*.txt; IMPLICIT roots on purpose: `class(TObject)` would silence the rule). Every engine call is a SPAWNED engine (index --rebuild, lint-all --quiet with and without --enable; stdout only, as the runner's 2&gt;$null). Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_dfm_property_not_declared.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2LintDfmPropertyNotDeclaredTest = class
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
    procedure T1DfmPropCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

const
  RULE = 'dfm-property-not-declared';
  IDS: array[0..12] of string = (
    'fixture indexed',
    'CONTROL the rule is reachable and produced at least one row',
    'POS an undeclared property is reported',
    'NEG a property inherited from an ancestor is SILENT',
    'NEG a DOTTED property is checked by its first segment only',
    'NEG an ancestor mis-resolved to a RECORD is SILENT, not an empty chain',
    'NEG an UNRESOLVED ancestor is SILENT, not treated as empty',
    'NEG a property inside a collection item block is SILENT',
    'NEG the collection property itself is declared, so Columns is not reported',
    'NEG a name streamed by an inherited DefineProperties is SILENT',
    'POS a class WITH DefineProperties still reports a name it neither declares nor streams',
    'POS a literal OUTSIDE the DefineProperties span still FIRES',
    'the rule is ON by default (owner ruling 2026-09-14)');

/// <summary>How many rows (lines) mention a text (case-insensitive, as the runner's -match).</summary>
function Mentions(const pRows: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var R: string in pRows do
    if R.ToLower.Contains(pText.ToLower) then
      Inc(Result);
end;

procedure TDLT4ds2LintDfmPropertyNotDeclaredTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2dfmprop');
  try
    TT4s2.PutFix(Fx, 'dfmprop_uBase.pas.txt', 'src\uBase.pas');
    TT4s2.PutFix(Fx, 'dfmprop_uForm.pas.txt', 'src\uForm.pas');
    TT4s2.PutFix(Fx, 'dfmprop_uForm.dfm.txt', 'src\uForm.dfm');
    var Db: string:= Fx.P('fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--rebuild']);
    FRec.Add(IDS[0], TFile.Exists(Db), Db);
    var Out1: string:= TT3.Go(Fx, ['lint-all', '--output', Fx.P('lintall.txt'), '--db', Db, '--quiet', '--enable', RULE]).StdOut;
    var Rows: TArray<string>:= nil;
    for var L: string in Out1.Split([#10]) do
      if L.ToLower.Contains(RULE) then
        Rows:= Rows + [L];
    FRec.Add(IDS[1], Length(Rows) >= 1, '0 rows: the rule is unreachable (check the OptIn arrays in CLI.pas), not the corpus clean');
    FRec.Add(IDS[2], Mentions(Rows, 'Nonsense') >= 1, 'rows: ' + IntToStr(Length(Rows)));
    FRec.Add(IDS[3], Mentions(Rows, 'Caption') = 0, 'flagging inherited Caption would fire on most forms in the corpus');
    FRec.Add(IDS[4], Mentions(Rows, 'Font.Height') = 0, 'Font is declared; Font.Height is a property of what Font holds');
    FRec.Add(IDS[5], Mentions(Rows, 'sets "Left"') = 0, 'a class ancestor that resolves to a record is a wrong resolution');
    FRec.Add(IDS[6], Mentions(Rows, 'Whatever') = 0, 'treating unresolved as "no such property" reports the whole VCL as undeclared');
    FRec.Add(IDS[7], Mentions(Rows, 'ItemOnly') = 0, 'the item value is one row; splitting it would report names no class was ever asked about');
    FRec.Add(IDS[8], Mentions(Rows, '"Columns"') = 0, 'Columns is undeclared on TDerivedThing -- if this fires, the fixture, not the rule, is wrong');
    FRec.Add(IDS[9], Mentions(Rows, 'Streamed') = 0, 'Left/Top and 226 of the 321 ORM3 findings are exactly this shape');
    FRec.Add(IDS[10], Mentions(Rows, 'Bogus') >= 1, 'this refutes "silence the whole class"');
    FRec.Add(IDS[11], Mentions(Rows, 'Decoy') >= 1, 'proves the IMPL-SPAN filter rather than "any literal anywhere in the unit"');
    var Out2: string:= TT3.Go(Fx, ['lint-all', '--output', Fx.P('lintall2.txt'), '--db', Db, '--quiet']).StdOut;
    FRec.Add(IDS[12], Out2.ToLower.Contains(RULE), 'all THREE gates must agree: catalog default_enabled, the print filter, and ShouldKeep(id, ADefaultDisabled=False)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2LintDfmPropertyNotDeclaredTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2LintDfmPropertyNotDeclaredTest.T1DfmPropCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DfmPropCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds2LintDfmPropertyNotDeclaredTest);

end.
