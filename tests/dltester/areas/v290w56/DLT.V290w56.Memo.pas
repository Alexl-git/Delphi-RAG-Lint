unit DLT.V290w56.Memo;

/// <summary>2.9 W56: a function that asks ContainsKey, stores a missing answer and answers what stands under the key is "not proven", not "writes its own fields", and so is its caller.</summary>
/// <remarks>P.. = such a function. W.. keeps the effect: a counter, another key, a stored value that is not the answer, a fill after a hit, a registration, a second written field. None is ever effect-free: the comparer of a dictionary is virtual.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The fixture folder memo.</summary>
  [TestFixture]
  [Category('v290w56')]
  TDLTV290w56MemoTest = class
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
    procedure V290w56MemoCheck(const pId: string);
  end;

implementation

uses
  DLT.V290w56.Runner;

const
  CT_WANTED: TArray<string> = [
    'PExit=?',
    'PAddFirst=?',
    'PElse=?',
    'PHitFirst=?',
    'PItems=?',
    'PIndex=?',
    'PCaller=?',
    'WBump=s,?',
    'WKey=s,?',
    'WKeyMoves=s,?',
    'WKeyPart=s,p0,?',
    'WOther=s,?',
    'WSeen=s,?',
    'WNoRead=s,?',
    'WAfterHit=s,?',
    'WStoredElse=s,?',
    'WAlso=s,?',
    'WRegister=s,?'];

procedure TDLTV290w56MemoTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunEffects(FRec, 'memo', CT_WANTED);
end;

procedure TDLTV290w56MemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290w56MemoTest.V290w56MemoCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V290w56MemoCheck', EffectIds(CT_WANTED));
  TDUnitX.RegisterTestFixture(TDLTV290w56MemoTest);

end.
