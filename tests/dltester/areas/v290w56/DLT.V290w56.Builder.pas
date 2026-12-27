unit DLT.V290w56.Builder;

/// <summary>2.9 W56: TStringBuilder.Append of a text, a character or a number changes the builder and nothing else; a builder the routine makes itself and shows to nobody makes no effect.</summary>
/// <remarks>E.. = effect-free. H.. = never effect-free: an object, a Boolean, a record with an implicit operator, a builder of the caller, of a field, of a global variable or of a descendant, one name with two types, a builder passed on.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The fixture folder builder.</summary>
  [TestFixture]
  [Category('v290w56')]
  TDLTV290w56BuilderTest = class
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
    procedure V290w56BuilderCheck(const pId: string);
  end;

implementation

uses
  DLT.V290w56.Runner;

const
  CT_WANTED: TArray<string> = [
    'EBuild=',
    'EChain=',
    'ELines=',
    'ETwo=',
    'EResult=',
    'HObject=?',
    'HBoolean=?',
    'HRecord=?',
    'HEnum=?',
    'HCompare=?',
    'HNext=?',
    'HTell=?',
    'HParam=p0',
    'HParamChain=p0',
    'HAlias=p0',
    'HMaybe=p0',
    'HProp=p0',
    'HAliasProp=p0',
    'HGlobal=?',
    'HDescendant=?',
    'HMade=?',
    'HCastMade=?',
    'HPassed=?',
    'HTwins=?',
    'HNested=?',
    'HField=s',
    'HAliasField=s',
    'HAliasCall=s',
    'HSelfProp=?',
    'HKeep=s',
    'HHand=s'];

procedure TDLTV290w56BuilderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunEffects(FRec, 'builder', CT_WANTED);
end;

procedure TDLTV290w56BuilderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290w56BuilderTest.V290w56BuilderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V290w56BuilderCheck', EffectIds(CT_WANTED));
  TDUnitX.RegisterTestFixture(TDLTV290w56BuilderTest);

end.
