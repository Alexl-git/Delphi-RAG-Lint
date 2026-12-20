unit DLT.V210medbug2.Rules;

/// <summary>The seven 2.1 rules of lane MEDBUG2, each over one indexed fixture unit: it reports on every line marked
/// "// FIRE" and on no other line.</summary>
/// <remarks>The QUIET lines name the case that must stay silent; the FIRE lines of the same fixture are the positive control
/// (a fixture without one fails). The engine runs lint --db with --rule, so no other rule takes part. Category v210medbug2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One indexed folder with all fixtures; two tests per rule and one for the catalogue.</summary>
  [TestFixture]
  [Category('v210medbug2')]
  TDLV210Medbug2Test = class
  strict private
    FFx: TC4Fx;
    function Differences(const pFixture, pRule: string; pWantFire: Boolean): string;
  public
    /// <summary>Copies and indexes the fixtures.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rule reports every line marked FIRE, once.</summary>
    /// <param name="pFixture">Fixture unit name.</param>
    /// <param name="pRule">Rule id.</param>
    [Test]
    [TestCase('RootDelete', 'uRootDelete,recursive-delete-of-root-folder')]
    [TestCase('RegexLoop', 'uRegexLoop,regex-created-in-loop')]
    [TestCase('Stub', 'uStub,not-implemented-stub')]
    [TestCase('LastError', 'uLastError,getlasterror-after-other-call')]
    [TestCase('HResult', 'uHResult,hresult-tested-wrongly')]
    [TestCase('EvalOrder', 'uEvalOrder,evaluation-order-dependence')]
    [TestCase('Fresh', 'uFresh,new-object-read-and-dropped')]
    procedure FiresOnMarkedLines(const pFixture, pRule: string);
    /// <summary>The rule reports nothing on any other line.</summary>
    /// <param name="pFixture">Fixture unit name.</param>
    /// <param name="pRule">Rule id.</param>
    [Test]
    [TestCase('RootDelete', 'uRootDelete,recursive-delete-of-root-folder')]
    [TestCase('RegexLoop', 'uRegexLoop,regex-created-in-loop')]
    [TestCase('Stub', 'uStub,not-implemented-stub')]
    [TestCase('LastError', 'uLastError,getlasterror-after-other-call')]
    [TestCase('HResult', 'uHResult,hresult-tested-wrongly')]
    [TestCase('EvalOrder', 'uEvalOrder,evaluation-order-dependence')]
    [TestCase('Fresh', 'uFresh,new-object-read-and-dropped')]
    procedure SilentElsewhere(const pFixture, pRule: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit;

const
  CDir = 'tests\dltester\areas\v210medbug2\fixtures\';
  CMark = '// FIRE ';
  CUnits: array[0..6] of string = ('uRootDelete', 'uRegexLoop', 'uStub', 'uLastError', 'uHResult', 'uEvalOrder', 'uFresh');

// positive-control: recursive-delete-of-root-folder
// positive-control: regex-created-in-loop
// positive-control: not-implemented-stub
// positive-control: getlasterror-after-other-call
// positive-control: hresult-tested-wrongly
// positive-control: evaluation-order-dependence
// positive-control: new-object-read-and-dropped
procedure TDLV210Medbug2Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v210medbug2');
  for var LName: string in CUnits do
    FFx.Put(LName + '.pas', TFile.ReadAllText(TDLPaths.Repo(CDir + LName + '.txt'), TEncoding.ASCII));
  FFx.Index;
end;

procedure TDLV210Medbug2Test.TearDownFixture;
begin
  FFx.Free;
end;

{ The lines where the findings and the marks disagree: marked lines without exactly one finding (pWantFire), or unmarked
  lines with one. }
function TDLV210Medbug2Test.Differences(const pFixture, pRule: string; pWantFire: Boolean): string;
begin
  Result:= '';
  var LFinds: TArray<TTwinFind>:= TTwinKit.Lint(FFx, ['lint', FFx.P(pFixture + '.pas'), '--db', FFx.Db, '--rule', pRule]);
  var LLines: TArray<string>:= FFx.Text(pFixture + '.pas').Split([#10]);
  var LMarked: Integer:= 0;
  for var I: Integer:= 0 to High(LLines) do
  begin
    var LIsMarked: Boolean:= ContainsStr(LLines[I], CMark);
    if LIsMarked then Inc(LMarked);
    if LIsMarked <> pWantFire then Continue;
    var LCount: Integer:= Length(TTwinKit.At(LFinds, pRule, I + 1));
    if LCount <> Ord(pWantFire) then Result:= Result + Format('%d x line %d: %s'#10, [LCount, I + 1, Trim(LLines[I])]);
  end;
  Assert.IsTrue(LMarked > 0, pFixture + ' has no FIRE line');
end;

procedure TDLV210Medbug2Test.FiresOnMarkedLines(const pFixture, pRule: string);
begin
  Assert.AreEqual('', Differences(pFixture, pRule, True), pRule);
end;

procedure TDLV210Medbug2Test.SilentElsewhere(const pFixture, pRule: string);
begin
  Assert.AreEqual('', Differences(pFixture, pRule, False), pRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Medbug2Test);

end.
