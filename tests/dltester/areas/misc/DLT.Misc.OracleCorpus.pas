unit DLT.Misc.OracleCorpus;

/// <summary>Preprocessor corpus under a fixed profile (--define win64 --define unicode): output length
/// equals input length for six tricky fixtures, plus a byte diff against the JS oracle.</summary>
/// <remarks>Twin of tests\preprocess\run_oracle_corpus.ps1 (12 checks -> 12 tests via TestCase: 6 length,
/// 6 oracle diff; without node or the JS oracle an oracle test is a SKIP that names what is missing, and it FAILS when
/// DRAGLINT_PP_ORACLE names an oracle that is not there; three controls hold both).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_oracle_corpus.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscOracleCorpusTest = class
  strict private
    FWork: string;
    function Fixture(const pName: string): string;
    function Run(const pName: string): string;
  public
    /// <summary>Makes the scratch working directory.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Length(Pascal output) == Length(input): the offset-identity invariant.</summary>
    /// <param name="pName">Fixture base name.</param>
    [Test]
    [TestCase('undef', 'undef')]
    [TestCase('elseif_chain', 'elseif_chain')]
    [TestCase('ifopt', 'ifopt')]
    [TestCase('passthrough_dir', 'passthrough_dir')]
    [TestCase('strings_with_braces', 'strings_with_braces')]
    [TestCase('comment_dollar', 'comment_dollar')]
    procedure OffsetIdentity(const pName: string);
    /// <summary>Pascal bytes equal the JS oracle bytes.</summary>
    /// <param name="pName">Fixture base name.</param>
    [Test]
    [TestCase('undef', 'undef')]
    [TestCase('elseif_chain', 'elseif_chain')]
    [TestCase('ifopt', 'ifopt')]
    [TestCase('passthrough_dir', 'passthrough_dir')]
    [TestCase('strings_with_braces', 'strings_with_braces')]
    [TestCase('comment_dollar', 'comment_dollar')]
    procedure OracleDiff(const pName: string);
    /// <summary>An oracle the caller named (DRAGLINT_PP_ORACLE) that is not there FAILS the test: a wrong path is no skip.</summary>
    [Test] procedure NamedOracleThatIsNotThereFails;
    /// <summary>With no oracle named and none in the repo the comparison is a SKIP that says what is missing, never a pass and never red.</summary>
    [Test] procedure AbsentOracleSkipsWithReason;
    /// <summary>Positive control: with node and preprocess.js present, RequireOracleAt does not raise.</summary>
    [Test] procedure PresentOracleDoesNotFail;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.Exceptions,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

const
  PROFILE: array[0..3] of string = ('--define', 'win64', '--define', 'unicode');

function TDLMiscOracleCorpusTest.Fixture(const pName: string): string;
begin
  Result:= TDLPaths.Repo('tests\preprocess\fixtures\' + pName + '.pas');
end;

function TDLMiscOracleCorpusTest.Run(const pName: string): string;
begin
  Result:= TMisc.Pre(Fixture(pName), PROFILE, FWork);
end;

procedure TDLMiscOracleCorpusTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('oraclecorpus');
end;

procedure TDLMiscOracleCorpusTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscOracleCorpusTest.OffsetIdentity(const pName: string);  // dl:ok dunitx-test-without-assert@61ab -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(Fixture(pName), Run(pName), pName + ': Length(output) == Length(input)');
end;

procedure TDLMiscOracleCorpusTest.OracleDiff(const pName: string);
begin
  TMisc.RequireOracle;
  Assert.AreEqual(TMisc.Oracle(Fixture(pName), PROFILE, FWork), Run(pName), pName + ': Pascal bytes === JS bytes');
end;

procedure TDLMiscOracleCorpusTest.NamedOracleThatIsNotThereFails;
begin
  for var Node: Boolean in [True, False] do
    Assert.WillRaise(
      procedure
      begin
        TMisc.RequireOracleAt(Node, FWork + '\no-such-oracle\preprocess.js', FWork + '\no-such-oracle');
      end, ETestFailure);
end;

procedure TDLMiscOracleCorpusTest.AbsentOracleSkipsWithReason;
begin
  var Text: string:= '';
  try
    TMisc.RequireOracleAt(True, FWork + '\no-such-oracle\preprocess.js', '');
  except
    on E: ETestPass do Text:= E.Message; { how DUnitX ends a test early; DLT.RunLogger books it as a skip }
  end;
  Assert.StartsWith('SKIP: preprocessor oracle not here', Text);
  Assert.Contains(Text, 'no-such-oracle\preprocess.js', 'the reason names what is missing');
end;

procedure TDLMiscOracleCorpusTest.PresentOracleDoesNotFail;
begin
  var Js: string:= TPath.Combine(FWork, 'fake-preprocess.js');
  TMisc.Put(Js, '// stand-in');
  TMisc.RequireOracleAt(True, Js, FWork);
  Assert.AreEqual('', TMisc.OracleWhy(True, Js), 'no reason when node and preprocess.js exist');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscOracleCorpusTest);

end.
