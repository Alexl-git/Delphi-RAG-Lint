unit DLT.V171obrpath.Paths;

/// <summary>overwrite-before-read: a dead store is "overwritten before it is read" only when every way to the end of the
/// routine stores again, "never read afterwards" when no way does, and silent when only some ways do.</summary>
/// <remarks>Fixture tests\lint\v171obrpath\V171ObrPath.pas; the prefix of a routine name is its expected verdict.
/// Category v171obrpath.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One check per routine of the fixture, plus a count check.</summary>
  [TestFixture]
  [Category('v171obrpath')]
  TDLTV171ObrPathTest = class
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
    procedure V171ObrPathCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

const
  CRule = 'overwrite-before-read';
  CUnit = 'V171ObrPath.pas';
  COverText = 'overwritten before it is read';
  CNeverText = 'never read afterwards';
  CCount = 'finding count';

  COver: array[0..5] of string = ('OverStraight', 'OverBothBranches', 'OverCaseElse', 'OverRaiseGuard', 'OverInTry',
    'OverInsideHandler');
  CNever: array[0..2] of string = ('NeverLast', 'NeverExclusive', 'NeverLastInLoop');
  CSilent: array[0..4] of string = ('SomeDefaults', 'SomeGuardExit', 'SomeCaseNoElse', 'SomeLoopBody', 'LiveDefault');

procedure TDLTV171ObrPathTest.SetupFixture;
var
  Src  : string;
  Lines: TArray<string>;
  Found: TArray<TTwinFind>;

  { Messages of the rule in one routine: the last routine header at or above the finding names its owner. }
  function MsgOf(const pRoutine: string): string;
  begin
    Result:= '';
    for var F: TTwinFind in Found do
    begin
      var Row: Integer:= F.Line;
      while (Row > 0) and not TRegEx.IsMatch(Lines[Row - 1], '^procedure\s') do
        Dec(Row);
      if (F.Rule = CRule) and (Row > 0) and Lines[Row - 1].StartsWith('procedure ' + pRoutine + '(') then
        Result:= Result + F.Msg + '|';
    end;
  end;

begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v171obrpath');
  try
    Fx.CopyFixture('tests\lint\v171obrpath');
    Fx.Put('drag-lint.json', '{}');
    var Db: string:= Fx.P('v171obrpath.sqlite');
    TT46.Ix(Fx, Fx.Work, Db);
    Src:= Fx.P(CUnit);
    Lines:= TFile.ReadAllLines(Src);
    Found:= TT3.Finds(Fx, ['lint', Src, '--db', Db, '--rule', CRule]);
    for var S: string in COver do
      FRec.Add(S, MsgOf(S).Contains(COverText), 'msg: ' + MsgOf(S));
    for var S: string in CNever do
      FRec.Add(S, MsgOf(S).Contains(CNeverText) and not MsgOf(S).Contains(COverText), 'msg: ' + MsgOf(S));
    for var S: string in CSilent do
      FRec.Add(S, MsgOf(S) = '', 'msg: ' + MsgOf(S));
    FRec.Add(CCount, Length(Found) = Length(COver) + Length(CNever), 'findings: ' + IntToStr(Length(Found)));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV171ObrPathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV171ObrPathTest.V171ObrPathCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids, in the order SetupFixture records them.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var S: string in COver do
    Result:= Result + [S];
  for var S: string in CNever do
    Result:= Result + [S];
  for var S: string in CSilent do
    Result:= Result + [S];
  Result:= Result + [CCount];
end;

initialization
  TC4Registry.Add('V171ObrPathCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV171ObrPathTest);

end.