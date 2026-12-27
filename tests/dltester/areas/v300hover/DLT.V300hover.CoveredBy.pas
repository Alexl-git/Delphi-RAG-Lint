unit DLT.V300hover.CoveredBy;

/// <summary>"Covered by" names the tests that reach a routine through resolved calls, and says when it knows a name only.</summary>
/// <remarks>Fixture: fixtures\cover. Category v300hover.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One index of the fixture; each test asks one hover.</summary>
  [TestFixture]
  [Category('v300hover')]
  TDLV300HoverCoveredByTest = class
  strict private
    FWork: string;
    FDb: string;
    function CoveredBy(const pQName, pFormat: string): string;
  public
    /// <summary>Copies and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The whole line of a routine, in the JSON the plugin reads.</summary>
    /// <param name="pRoutine">The routine in unit shop.</param>
    /// <param name="pTests">What stands after "Covered by: "; '' for no line.</param>
    [Test]
    [TestCase('through a helper that is no test', 'TCart.Add|shopcases.TShopping.AddsAnItem', '|')]
    [TestCase('direct', 'TCart.Total|shopcases.TShopping.KnowsTheTotal', '|')]
    [TestCase('COUNTER: nothing calls it', 'TCart.Untouched|', '|')]
    [TestCase('one name, call not resolved', 'TLog.Stamp|logtest.TLogTests.StampsElsewhere (same name only, not proved)', '|')]
    [TestCase('COUNTER: a name of four routines says nothing', 'TOne.Clear|', '|')]
    [TestCase('COUNTER: the last of the four', 'TFour.Clear|', '|')]
    procedure Names(const pRoutine, pTests: string);
    /// <summary>The Markdown card says the same.</summary>
    [Test] procedure MarkdownSaysTheSame;
    /// <summary>A documentation block keeps the short mark, which the readers of these blocks know.</summary>
    [Test] procedure DocumentationKeepsItsMark;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  FIXTURE = 'tests\dltester\areas\v300hover\fixtures\cover';

procedure TDLV300HoverCoveredByTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.StageDir('v300hover', FIXTURE, Src);
  FDb:= FWork + '\cover.sqlite';
  Assert.AreEqual(0, TD1.Idx(Src, FDb, FWork), 'index');
end;

procedure TDLV300HoverCoveredByTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV300HoverCoveredByTest.CoveredBy(const pQName, pFormat: string): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['hover', '--qname', pQName, '--db', FDb, '--format', pFormat], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.Contains(R.StdOut, pQName.Split(['.'])[1], 'the hover shows the routine');
  Result:= TRegEx.Match(R.StdOut, 'Covered by: ([^"\r\n]*)').Value.Replace('Covered by: ', '');
end;

procedure TDLV300HoverCoveredByTest.Names(const pRoutine, pTests: string);
begin
  Assert.AreEqual(pTests, CoveredBy('shop.' + pRoutine, 'json'));
end;

procedure TDLV300HoverCoveredByTest.MarkdownSaysTheSame;
begin
  Assert.AreEqual('shopcases.TShopping.AddsAnItem', CoveredBy('shop.TCart.Add', 'md'));
  Assert.AreEqual('logtest.TLogTests.StampsElsewhere (same name only, not proved)', CoveredBy('shop.TLog.Stamp', 'md'));
end;

procedure TDLV300HoverCoveredByTest.DocumentationKeepsItsMark;
begin
  var Src: string;
  var Work: string:= TD1.StageDir('v300hoverdoc', FIXTURE, Src);
  try
    var Db: string:= Work + '\cover.sqlite';
    Assert.AreEqual(0, TD1.Idx(Src, Db, Work), 'index');
    TD1.Spawn(['document', '--unit', Src + '\shop.pas', '--db', Db, '--apply'], Work);
    var Text: string:= TD1.Get(Src + '\shop.pas');
    Assert.Contains(Text, 'Covered by: logtest.TLogTests.StampsElsewhere (unverified)');
    Assert.Contains(Text, 'Covered by: shopcases.TShopping.AddsAnItem<');
    Assert.DoesNotContain(Text, 'ClearsElsewhere');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300HoverCoveredByTest);

end.
