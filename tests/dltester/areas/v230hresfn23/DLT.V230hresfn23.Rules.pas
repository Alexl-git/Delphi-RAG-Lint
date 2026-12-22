unit DLT.V230hresfn23.Rules;

/// <summary>hresult-tested-wrongly must not depend on the file saying HRESULT: the type may come only through the call target.</summary>
/// <remarks>uHrNoWord casts a project function that returns HRESULT (declared in uHrSrc) and never writes the type name; the FIRE
/// line is the positive control. uHrQuiet calls the same function without a cast and must stay silent. Category v230hresfn23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One indexed folder with the three fixtures.</summary>
  [TestFixture]
  [Category('v230hresfn23')]
  TDLV230HresFn23Test = class
  strict private
    FFx: TC4Fx;
    function Count(const pFixture: string; pLine: Integer): Integer;
  public
    /// <summary>Copies and indexes the fixtures.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The cast of an HRESULT-returning call is reported although the file never says HRESULT.</summary>
    [Test] procedure FiresWithoutTheWord;
    /// <summary>A non-HRESULT cast in the same file is not reported.</summary>
    [Test] procedure QuietOnPlainCast;
    /// <summary>A file with the call but no cast reports nothing.</summary>
    [Test] procedure QuietWithoutCast;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.TwinKit;

const
  CDir = 'tests\dltester\areas\v230hresfn23\fixtures\';
  CRule = 'hresult-tested-wrongly';
  CLineCast = 16;
  CLinePlain = 17;
  CUnits: array[0..2] of string = ('uHrSrc', 'uHrNoWord', 'uHrQuiet');

// positive-control: hresult-tested-wrongly
procedure TDLV230HresFn23Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v230hresfn23');
  for var LName: string in CUnits do
    FFx.Put(LName + '.pas', TFile.ReadAllText(TDLPaths.Repo(CDir + LName + '.txt'), TEncoding.ASCII));
  FFx.Index;
end;

procedure TDLV230HresFn23Test.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV230HresFn23Test.Count(const pFixture: string; pLine: Integer): Integer;
begin
  var LFinds: TArray<TTwinFind>:= TTwinKit.Lint(FFx, ['lint', FFx.P(pFixture + '.pas'), '--db', FFx.Db, '--rule', CRule]);
  Result:= Length(LFinds);
  if pLine > 0 then Result:= Length(TTwinKit.At(LFinds, CRule, pLine));
end;

procedure TDLV230HresFn23Test.FiresWithoutTheWord;
begin
  Assert.IsFalse(ContainsText(FFx.Text('uHrNoWord.pas'), 'hresult'), 'fixture must not name the type');
  Assert.AreEqual(1, Count('uHrNoWord', CLineCast), 'Boolean(Open(1))');
end;

procedure TDLV230HresFn23Test.QuietOnPlainCast;
begin
  Assert.AreEqual(0, Count('uHrNoWord', CLinePlain), 'BOOL(Plain(2))');
end;

procedure TDLV230HresFn23Test.QuietWithoutCast;
begin
  Assert.AreEqual(0, Count('uHrQuiet', 0), 'no cast');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230HresFn23Test);

end.
