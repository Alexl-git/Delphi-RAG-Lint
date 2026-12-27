unit DLT.V290w56.Helper;

/// <summary>2.9 W56: a class helper with an Append of its own takes nothing from the known builder: its call, and a chain that starts with it, are not proven.</summary>
/// <remarks>The helper hands on another builder, so the end of the chain is no longer the builder of the routine.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The fixture folder helper.</summary>
  [TestFixture]
  [Category('v290w56')]
  TDLTV290w56HelperTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and reads the summaries once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One routine, one summary.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V290w56HelperCheck(const pId: string);
  end;

implementation

uses
  DLT.V290w56.Runner;

const
  CT_WANTED: TArray<string> = [
    'HHelper=?',
    'HHelperChain=?'];

procedure TDLTV290w56HelperTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunEffects(FRec, 'helper', CT_WANTED);
end;

procedure TDLTV290w56HelperTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290w56HelperTest.V290w56HelperCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V290w56HelperCheck', EffectIds(CT_WANTED));
  TDUnitX.RegisterTestFixture(TDLTV290w56HelperTest);

end.
