unit DLT.T4ds6.V151TypUnrelatedClassCast;

/// <summary>Twin of run_v151_TYP_unrelated_class_cast.ps1: unrelated-class-cast across a unit boundary (class tree in uTypShapes, casts in uTypUse) fires on the {HIT} lines and stays silent on the {OK} lines; with the rule disabled the findings are gone (positive control).</summary>
/// <remarks>All 6 checks (1:1; the runner loops over the HIT / OK markers, lines 16 17 18 19 of the fixture). Fixture folder tests\autotest\fixtures\v151-TYP\unrelated-class-cast copied to a scratch folder and indexed into a scratch DB. Spawned engine, stdout only. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_TYP_unrelated_class_cast.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V151TypUnrelatedClassCastTest = class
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
    procedure T1V151TypUnrelatedClassCastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

procedure TDLT4ds6V151TypUnrelatedClassCastTest.SetupFixture;
const
  CRule = 'unrelated-class-cast';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6typcast');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v151-TYP\unrelated-class-cast');
    var Db: string:= Fx.P('typcast.sqlite');
    var Use: string:= Fx.P('uTypUse.pas');
    FRec.Add('fixture indexed', TT46.Ix(Fx, Fx.Work, Db) = 0, 'index exit');
    var Hit: TArray<Integer>:= nil;
    var Ok: TArray<Integer>:= nil;
    var Lines: TArray<string>:= TFile.ReadAllLines(Use);
    for var I: Integer:= 0 to High(Lines) do
    begin
      if Lines[I].Contains('{HIT}') then
        Hit:= Hit + [I + 1];
      if Lines[I].Contains('{OK}') then
        Ok:= Ok + [I + 1];
    end;
    var Got: TArray<Integer>:= TT3.LinesOf(TT3.Finds(Fx, ['lint', Use, '--db', Db, '--rule', CRule]), CRule);
    for var L: Integer in Hit do
      FRec.Add('fires at ' + IntToStr(L), TT3.Has(Got, L), 'got: ' + TT3.Show(Got));
    for var L: Integer in Ok do
      FRec.Add('silent at ' + IntToStr(L), not TT3.Has(Got, L), 'got: ' + TT3.Show(Got));
    var Got2: TArray<Integer>:= TT3.LinesOf(TT3.Finds(Fx, ['lint', Use, '--db', Db, '--rule', CRule, '--disable', CRule]), CRule);
    FRec.Add('positive control: --disable removes the findings', Length(Got2) = 0, 'got: ' + TT3.Show(Got2));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V151TypUnrelatedClassCastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V151TypUnrelatedClassCastTest.T1V151TypUnrelatedClassCastCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V151TypUnrelatedClassCastCheck', ['fixture indexed',
    'fires at 16',
    'fires at 17',
    'silent at 18',
    'silent at 19',
    'positive control: --disable removes the findings']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V151TypUnrelatedClassCastTest);

end.
