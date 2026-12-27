unit DLT.V290w56.Words;

/// <summary>2.9 W56: BoolToStr with the words puts the default words into the empty public lists TrueBoolStrs and FalseBoolStrs. That is "not proven", neither effect-free nor "writes global state".</summary>
/// <remarks>E.. = without the words, effect-free as before. M.. = with them. G.. = a global write beside the call, or a write to the list itself, keeps the effect.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The fixture folder words.</summary>
  [TestFixture]
  [Category('v290w56')]
  TDLTV290w56WordsTest = class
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
    procedure V290w56WordsCheck(const pId: string);
  end;

implementation

uses
  DLT.V290w56.Runner;

const
  CT_WANTED: TArray<string> = [
    'EPlain=',
    'EFalse=',
    'MWords=?',
    'MAsked=?',
    'MCaller=?',
    'GAlso=g,?',
    'GOwnList=g'];

procedure TDLTV290w56WordsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunEffects(FRec, 'words', CT_WANTED);
end;

procedure TDLTV290w56WordsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290w56WordsTest.V290w56WordsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V290w56WordsCheck', EffectIds(CT_WANTED));
  TDUnitX.RegisterTestFixture(TDLTV290w56WordsTest);

end.
