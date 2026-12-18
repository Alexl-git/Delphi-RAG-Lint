unit DLT.T4cs6.V151fY7Cast;

/// <summary>Twin of run_v1511_V151F_y7_cast.ps1 (v1511 lane V151F, item Y7): unrelated-class-cast across a unit boundary (the class tree lives in uTypShapes, the casts in uTypUse), decided from the index only. The fixture project is copied to a scratch folder, indexed, then `lint uY7Use.pas --db --rule unrelated-class-cast --json`: every {HIT} line fires, every {OK} line stays silent, and --disable removes the findings (positive control).</summary>
/// <remarks>8 tests: the 7 runner checks plus the failure-only check 'lint output is JSON' of the runner made explicit (ids = the runner Check names; the line numbers are those of the fixture markers). The engine is spawned. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_V151F_y7_cast.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6V151fY7CastTest = class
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
    procedure T4cs6Y7_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_INDEXED = 'fixture indexed';
  ID_JSON = 'lint output is JSON';
  ID_HIT_16 = 'fires at 16';
  ID_OK_17 = 'silent at 17';
  ID_OK_18 = 'silent at 18';
  ID_OK_20 = 'silent at 20';
  ID_OK_23 = 'silent at 23';
  ID_CTRL = 'positive control: --disable removes the findings';
  RULE = 'unrelated-class-cast';

procedure TDLT4cs6V151fY7CastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6y7');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v1511-V151F\y7');
    var Use: string:= Fx.P('uY7Use.pas');
    var Idx: Integer:= TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.P('y7.sqlite')]).ExitCode;
    FRec.Add(ID_INDEXED, Idx = 0, 'index exit ' + IntToStr(Idx));
    var Out1: string:= TT3.Go(Fx, ['lint', Use, '--db', Fx.P('y7.sqlite'), '--rule', RULE, '--json']).StdOut;
    var Jv: TJSONValue:= TJSONObject.ParseJSONValue(Out1);
    try
      FRec.Add(ID_JSON, Jv <> nil, Out1);
    finally
      Jv.Free;
    end;
    var Got: TArray<Integer>:= TT4cs6.Lines(TTwinKit.FindsOf(Out1), RULE);    for var L: Integer in TT4cs6.LinesMatching(Use, '\{HIT\}') do
      FRec.Add('fires at ' + IntToStr(L), TT4cs6.Has(Got, L), 'got: ' + TT4cs6.Show(Got));
    for var L: Integer in TT4cs6.LinesMatching(Use, '\{OK\}') do
      FRec.Add('silent at ' + IntToStr(L), not TT4cs6.Has(Got, L), 'got: ' + TT4cs6.Show(Got));
    var Off: TArray<Integer>:= TT4cs6.Lines(TTwinKit.FindsOf(TT3.Go(Fx, ['lint', Use, '--db', Fx.P('y7.sqlite'), '--rule', RULE, '--disable', RULE, '--json']).StdOut), RULE);
    FRec.Add(ID_CTRL, Length(Off) = 0, 'got: ' + TT4cs6.Show(Off));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6V151fY7CastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6V151fY7CastTest.T4cs6Y7_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Y7_Check', [
    ID_INDEXED,
    ID_JSON,
    ID_HIT_16,
    ID_OK_17,
    ID_OK_18,
    ID_OK_20,
    ID_OK_23,
    ID_CTRL]);
  TDUnitX.RegisterTestFixture(TDLT4cs6V151fY7CastTest);

end.
