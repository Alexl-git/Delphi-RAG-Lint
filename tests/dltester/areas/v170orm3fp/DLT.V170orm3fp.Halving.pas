unit DLT.V170orm3fp.Halving;

/// <summary>ORM3 FP hunt (INBOX-orm3-fp-hunt-151, RESULT-C magic-literal "halving literal in a formula",
/// chisquaredistr.pas `IncompleteGamma(v / 2.0, x / 2.0)`): a float spelling of 2 (2.0, 2.00) that is an operand
/// of * or / is silent, as the integer 2 already is. Positive controls: 2.5 as a divisor, 2.0 as an additive
/// operand and 3.0 as a factor still fire.</summary>
/// <remarks>Fixture areas\v170orm3fp\fixtures\uHalf.txt; its lines are found by their // H1 .. markers, never
/// hard-coded. The engine runs in-process (TTwinKit.Lint). Category v170orm3fp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>magic-literal halving / doubling float literal checks.</summary>
  [TestFixture]
  [Category('v170orm3fp')]
  TDLTV170orm3fpHalvingTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Lints the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure HalvingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.TwinKit;

const
  CFixture = 'tests\dltester\areas\v170orm3fp\fixtures\uHalf.txt';
  CRule = 'magic-literal';

/// <summary>The 1-based line of the fixture text that carries the marker pMarker.</summary>
function MarkerLine(const pText, pMarker: string): Integer;
begin
  Result:= 0;
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= pText;
    for var I: Integer:= 0 to L.Count - 1 do
      if L[I].Contains(pMarker) then
        Exit(I + 1);
  finally
    L.Free;
  end;
end;

/// <summary>How many findings of the rule sit on the line.</summary>
function CountOn(const pAll: TArray<TTwinFind>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = CRule) and (F.Line = pLine) then
      Inc(Result);
end;

procedure TDLTV170orm3fpHalvingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170orm3fp');
  try
    var Txt: string:= TFile.ReadAllText(TDLPaths.Repo(CFixture), TEncoding.ASCII);
    Fx.Put('uHalf.pas', Txt);
    var All: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint', Fx.P('uHalf.pas'), '--rule', CRule, '--enable', CRule]);
    var Det: string:= 'findings=' + IntToStr(Length(All));
    FRec.Add('H1 v / 2.0 and x * 2.0 are silent', CountOn(All, MarkerLine(Txt, '// H1')) = 0, Det);
    FRec.Add('H2 x / 2.00 and 2.0 * x are silent', CountOn(All, MarkerLine(Txt, '// H2')) = 0, Det);
    FRec.Add('C1 control: x / 2.5 still fires', CountOn(All, MarkerLine(Txt, '// C1')) = 1, Det);
    FRec.Add('C2 control: an additive 2.0 still fires', CountOn(All, MarkerLine(Txt, '// C2')) = 1, Det);
    FRec.Add('C3 control: a 3.0 factor still fires', CountOn(All, MarkerLine(Txt, '// C3')) = 1, Det);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV170orm3fpHalvingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV170orm3fpHalvingTest.HalvingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('HalvingCheck', ['H1 v / 2.0 and x * 2.0 are silent', 'H2 x / 2.00 and 2.0 * x are silent',
    'C1 control: x / 2.5 still fires', 'C2 control: an additive 2.0 still fires', 'C3 control: a 3.0 factor still fires']);
  TDUnitX.RegisterTestFixture(TDLTV170orm3fpHalvingTest);

end.