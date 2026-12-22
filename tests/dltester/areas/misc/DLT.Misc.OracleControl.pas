unit DLT.Misc.OracleControl;

/// <summary>Positive control for the JS-oracle arms of the preprocess twins (AsmQuotes, IncludeModes, IncludeResolve, OracleCorpus): those arms end with Assert.Pass('SKIP: ...') while tests\preprocess\oracle\preprocessor is absent, which DLT.RunLogger books as a SKIP; this fixture proves the arms are not blind, i.e. that the compare FAILS when an oracle is present and answers wrongly.</summary>
/// <remarks>The wrong oracle is a scratch copy of the preprocess root: the repo's lib\render.js plus a fake oracle\preprocessor\preprocess.js that always answers 'WRONG ANSWER'. It never touches the repo tree. Needs node on PATH, else the control SKIPs with a reason (the real arms then cannot run either). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Oracle-arm positive control.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscOracleControlTest = class
  strict private
    FWork: string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An empty root: OracleOkAt is False and the reason names the missing preprocessor folder.</summary>
    [Test] procedure AbsentOracleGivesReason;
    /// <summary>A wrong oracle present: the arms' own AreEqual raises ETestFailure (the compare can fail).</summary>
    [Test] procedure WrongOracleMakesCompareFail;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DUnitX.Exceptions,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLMiscOracleControlTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('oraclectl');
end;

procedure TDLMiscOracleControlTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscOracleControlTest.AbsentOracleGivesReason;
begin
  var Why: string;
  var Empty: string:= TPath.Combine(FWork, 'empty');
  TDirectory.CreateDirectory(Empty);
  Assert.IsFalse(TMisc.OracleOkAt(Empty, Why), 'no oracle folder -> not ok');
  Assert.IsTrue(Why.Contains('oracle\preprocessor'), 'the reason names the folder: ' + Why);
end;

procedure TDLMiscOracleControlTest.WrongOracleMakesCompareFail;
begin
  var Fake: string:= TPath.Combine(FWork, 'fake');
  TDirectory.CreateDirectory(TPath.Combine(Fake, 'lib'));
  TDirectory.CreateDirectory(TPath.Combine(Fake, 'oracle\preprocessor'));
  TFile.Copy(TDLPaths.Repo('tests\preprocess\lib\render.js'), TPath.Combine(Fake, 'lib\render.js'));
  TFile.WriteAllText(TPath.Combine(Fake, 'oracle\preprocessor\preprocess.js'),
    'exports.preprocess = function () { return { text: "WRONG ANSWER" }; };', TEncoding.ASCII);
  var Why: string;
  if not TMisc.OracleOkAt(Fake, Why) then
  begin
    Assert.Pass('SKIP: ' + Why);
    Exit;
  end;
  var Fixture: string:= TDLPaths.Repo('tests\preprocess\fixtures\asm_quotes.pas');
  var PascalOut: string:= TMisc.Pre(Fixture, [], FWork);
  { 2.3 ORACLEVEND23: lib\render.js prefers env DRAGLINT_PP_ORACLE over its sibling oracle folder;
    unset it for the child so the fake root's oracle is the one that answers. }
  var EnvOracle: string:= GetEnvironmentVariable('DRAGLINT_PP_ORACLE');
  SetEnvironmentVariable('DRAGLINT_PP_ORACLE', nil);
  var JsOut: string;
  try
    JsOut:= TMisc.OracleAt(Fake, Fixture, [], FWork);
  finally
    if EnvOracle <> '' then
      SetEnvironmentVariable('DRAGLINT_PP_ORACLE', PChar(EnvOracle));
  end;
  Assert.AreEqual('WRONG ANSWER', JsOut, 'the fake oracle really answered (the control is live)');
  Assert.WillRaise(
    procedure
    begin
      Assert.AreEqual(JsOut, PascalOut, 'Pascal bytes === JS bytes');
    end, ETestFailureStrCompare);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscOracleControlTest);

end.