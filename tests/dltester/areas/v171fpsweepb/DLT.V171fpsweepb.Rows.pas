unit DLT.V171fpsweepb.Rows;

/// <summary>False-positive rows of const-casing (Prefix_Name families), type-name-prefix (TPName = ^TName),
/// destructor-not-nil-safe (an access behind a condition that already dereferences the field) and
/// empty-on-handler (a plain comment does not silence it, a dl:ok marker does), each with controls.</summary>
/// <remarks>Lines are found by the fixture markers. The engine runs in-process (TTwinKit.Lint).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Verdict rows for four lint rules over two fixtures.</summary>
  [TestFixture]
  [Category('v171fpsweepb')]
  TDLTV171fpsweepbRowsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Lints both fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure FpSweepBCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.TwinKit;

const
  CDir = 'tests\dltester\areas\v171fpsweepb\fixtures\';
  CConst = 'const-casing';
  CType = 'type-name-prefix';
  CDtor = 'destructor-not-nil-safe';
  CEmpty = 'empty-on-handler';
  CRules = CConst + ',' + CType + ',' + CDtor + ',' + CEmpty;

/// <summary>The 1-based line whose text holds the marker as a whole word; 0 when absent.</summary>
function MarkerLine(const pText, pMarker: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if ContainsStr(Lines[I].TrimRight + ' ', pMarker + ' ') then
      Exit(I + 1);
end;

procedure TDLTV171fpsweepbRowsTest.SetupFixture;

  function Load(const pFx: TC4Fx; const pName: string; out pText: string): TArray<TTwinFind>;
  begin
    pText:= TFile.ReadAllText(TDLPaths.Repo(CDir + pName + '.txt'), TEncoding.ASCII);
    pFx.Put(pName + '.pas', pText);
    Result:= TTwinKit.Lint(pFx, ['lint', pFx.P(pName + '.pas'), '--enable', CRules]);
  end;

  procedure Check(const pId, pText: string; const pAll: TArray<TTwinFind>; const pRule, pMarker: string; pWant: Integer);
  begin
    var Line: Integer:= MarkerLine(pText, pMarker);
    var Got: Integer:= 0;
    for var F: TTwinFind in pAll do
      if (F.Rule = pRule) and (F.Line = Line) then
        Inc(Got);
    FRec.Add(pId, (Line > 0) and (Got = pWant), Format('line %d want %d got %d of %d findings', [Line, pWant, Got, Length(pAll)]));
  end;

begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v171fpsweepb');
  try
    var NamTxt: string;
    var DtoTxt: string;
    var Nam: TArray<TTwinFind>:= Load(Fx, 'uNaming', NamTxt);
    var Dto: TArray<TTwinFind>:= Load(Fx, 'uDtor', DtoTxt);
    Check('A1 enum-style family InspStatus_* is silent', NamTxt, Nam, CConst, '// A1', 0);
    Check('A2 its second member is silent', NamTxt, Nam, CConst, '// A2', 0);
    Check('A3 an upper-case tail (RTState_ON) is silent', NamTxt, Nam, CConst, '// A3', 0);
    Check('A4 RTState_OFF is silent', NamTxt, Nam, CConst, '// A4', 0);
    Check('AC1 control: a lone Max_Items still fires', NamTxt, Nam, CConst, '// AC1', 1);
    Check('AC2 control: wm_ExitProgram still fires', NamTxt, Nam, CConst, '// AC2', 1);
    Check('AC3 control: its wm_ sibling still fires', NamTxt, Nam, CConst, '// AC3', 1);
    Check('AC4 control: Grid_rows still fires', NamTxt, Nam, CConst, '// AC4', 1);
    Check('AC5 control: Grid_cols still fires', NamTxt, Nam, CConst, '// AC5', 1);
    Check('B1 TPAdvizor = ^TAdvizor is silent', NamTxt, Nam, CType, '// B1', 0);
    Check('B2 PAdvizor = ^TAdvizor is silent', NamTxt, Nam, CType, '// B2', 0);
    Check('BC1 control: TPOther = ^TAdvizor still fires', NamTxt, Nam, CType, '// BC1', 1);
    Check('BC2 control: AdvizorPtr still fires', NamTxt, Nam, CType, '// BC2', 1);
    Check('BC3 control: record SamplesRec still fires', NamTxt, Nam, CType, '// BC3', 1);
    Check('D1 the condition that dereferences the field fires', DtoTxt, Dto, CDtor, '// D1', 1);
    Check('D2 the branch behind it is silent', DtoTxt, Dto, CDtor, '// D2', 0);
    Check('D3 an or-operand that may be skipped fires', DtoTxt, Dto, CDtor, '// D3', 1);
    Check('D4 control: the branch behind it still fires', DtoTxt, Dto, CDtor, '// D4', 1);
    Check('D6 control: another field in the branch still fires', DtoTxt, Dto, CDtor, '// D6', 1);
    Check('D7 control: behind a bracketed or the branch still fires', DtoTxt, Dto, CDtor, '// D7', 1);
    Check('D8 the first operand of an and decides: the branch is silent', DtoTxt, Dto, CDtor, '// D8', 0);
    Check('E1 an explained empty handler still fires', DtoTxt, Dto, CEmpty, '// E1', 1);
    Check('E2 a dl:ok marker silences it', DtoTxt, Dto, CEmpty, '// dl:ok', 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV171fpsweepbRowsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV171fpsweepbRowsTest.FpSweepBCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('FpSweepBCheck', [
    'A1 enum-style family InspStatus_* is silent',
    'A2 its second member is silent',
    'A3 an upper-case tail (RTState_ON) is silent',
    'A4 RTState_OFF is silent',
    'AC1 control: a lone Max_Items still fires',
    'AC2 control: wm_ExitProgram still fires',
    'AC3 control: its wm_ sibling still fires',
    'AC4 control: Grid_rows still fires',
    'AC5 control: Grid_cols still fires',
    'B1 TPAdvizor = ^TAdvizor is silent',
    'B2 PAdvizor = ^TAdvizor is silent',
    'BC1 control: TPOther = ^TAdvizor still fires',
    'BC2 control: AdvizorPtr still fires',
    'BC3 control: record SamplesRec still fires',
    'D1 the condition that dereferences the field fires',
    'D2 the branch behind it is silent',
    'D3 an or-operand that may be skipped fires',
    'D4 control: the branch behind it still fires',
    'D6 control: another field in the branch still fires',
    'D7 control: behind a bracketed or the branch still fires',
    'D8 the first operand of an and decides: the branch is silent',
    'E1 an explained empty handler still fires',
    'E2 a dl:ok marker silences it']);
  TDUnitX.RegisterTestFixture(TDLTV171fpsweepbRowsTest);

end.