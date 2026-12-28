unit DLT.V311chart.Folded;

/// <summary>The computing calls of the RTL are no steps of a trace: the step they belong to counts them.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartFoldedTest = class
  strict private
    FFx: TTripFx;
    FTrip: string;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Format, Trim, SameText and UpperCase are no steps, also with a condition inside.</summary>
    [Test]
    [TestCase('Format', 'Format')]
    [TestCase('Trim', 'Trim')]
    [TestCase('SameText', 'SameText')]
    [TestCase('UpperCase', 'UpperCase')]
    procedure AComputingCallIsNoStep(const pName: string);
    /// <summary>The step of the routine that makes the calls counts and names its own calls only.</summary>
    [Test] procedure TheStepCountsItsOwnCalls;
    /// <summary>The conditions inside a folded routine go with it; the condition of the program that uses one stays.</summary>
    [Test] procedure OnlyTheConditionsOfTheProgramStay;
    /// <summary>A routine of an RTL unit that reaches the database keeps its step.</summary>
    [Test] procedure ACallWithADataStepStays;
  end;

implementation

procedure TDLV311chartFoldedTest.SetupFixture;
begin
  FFx:= TTripFx.Bare('v311folded');
  FFx.Run(['index', '--project', FFx.At('rtl\TagBook.dpr'), '--db', FFx.At('rtl.sqlite')]);
  FTrip:= FFx.Run(['ask', 'round-trip', '--target', 'frmTags.edtTag', '--db', FFx.At('rtl.sqlite'), '--plain', '--out-root', FFx.At('out')]);
end;

procedure TDLV311chartFoldedTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartFoldedTest.AComputingCallIsNoStep(const pName: string);
begin
  Assert.Contains(FTrip, 'CALLS TfrmTags.WriteTag');
  Assert.DoesNotContain(FTrip, 'CALLS ' + pName);
end;

procedure TDLV311chartFoldedTest.TheStepCountsItsOwnCalls;
begin
  Assert.Contains(FTrip, 'wired at :23 in the form file, 3 computing calls of the RTL not listed: SameText, Trim, Format');
  Assert.Contains(FTrip, 'from :56, 1 computing call of the RTL not listed: UpperCase');
end;

procedure TDLV311chartFoldedTest.OnlyTheConditionsOfTheProgramStay;
begin
  Assert.Contains(FTrip, 'UNLESS SameText(Trim(FMode), ''off'') @uTags.pas:54');
  Assert.DoesNotContain(FTrip, 'UNLESS Length(pA) <> Length(pB)');
end;

procedure TDLV311chartFoldedTest.ACallWithADataStepStays;
begin
  Assert.Contains(FTrip, 'CALLS RunNow');
  Assert.Contains(FTrip, 'RUNS pQuery.ExecSQL');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartFoldedTest);

end.
