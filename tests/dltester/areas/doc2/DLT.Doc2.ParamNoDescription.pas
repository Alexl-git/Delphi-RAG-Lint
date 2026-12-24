unit DLT.Doc2.ParamNoDescription;

/// <summary>The doc-param-no-description rule fires only for a param tag the engine could neither harvest nor type, and never as doc-drift.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_param_no_description.ps1 (10 checks -> 10 tests). Category doc2.</remarks>

interface

uses
  DLT.Json,
  DUnitX.TestFramework;

type
  /// <summary>run_doc_param_no_description.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2ParamNoDescriptionTest = class
  strict private
    FWork: string;
    FDoc: string;
    FFind: TDLFindings;
    FCat: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>APath got a body harvested from its inline comment.</summary>
    [Test] procedure APathHarvested;
    /// <summary>AFlag falls back to its DECLARED TYPE (structure that reflects the code).</summary>
    [Test] procedure AFlagFallsBackToType;
    /// <summary>AUntyped (no comment, no type) is the one left with an EMPTY body.</summary>
    [Test] procedure AUntypedEmptyBody;
    /// <summary>The rule fires for the param with a genuinely empty body.</summary>
    [Test] procedure FiresForEmptyBody;
    /// <summary>The rule does NOT fire for the param whose meaning was harvested.</summary>
    [Test] procedure QuietForHarvested;
    /// <summary>The rule does NOT fire for a param that fell back to its declared type.</summary>
    [Test] procedure QuietForTyped;
    /// <summary>Its severity is warning.</summary>
    [Test] procedure SeverityWarning;
    /// <summary>A routine with no parameters produces none of these.</summary>
    [Test] procedure QuietForNoParams;
    /// <summary>It is NOT reported as doc-drift (doc-drift means the doc and the code moved apart).</summary>
    [Test] procedure NotReportedAsDrift;
    /// <summary>The rule is in the catalogue.</summary>
    [Test] procedure RuleInCatalogue;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir;

const
  FIXTURE_SRC =
  'unit paramnodesc;' + #10 +
  'interface' + #10 +
  '{ APath carries a comment beside it, so the engine harvests its MEANING.' + #10 +
  '  AFlag carries no comment, so it falls back to its DECLARED TYPE.' + #10 +
  '  AUntyped is an untyped var parameter -- no comment AND no type -- so it is the' + #10 +
  '  only one whose tag can still be written with a genuinely EMPTY body. }' + #10 +
  'function Scan(const APath { the folder to scan }: string; AFlag: Boolean; var AUntyped): Boolean;' + #10 +
  '{ no parameters at all -- must never produce a <param> finding of any kind }' + #10 +
  'function NoParamsAtAll: Boolean;' + #10 +
  'implementation' + #10 +
  'function Scan(const APath { the folder to scan }: string; AFlag: Boolean; var AUntyped): Boolean;' + #10 +
  'begin' + #10 +
  '  result:= AFlag and (APath <> '''');' + #10 +
  'end;' + #10 +
  'function NoParamsAtAll: Boolean;' + #10 +
  'begin' + #10 +
  '  result:= True;' + #10 +
  'end;' + #10 +
  'end.';

function CountMsg(const pF: TDLFindings; const pRule, pMsgRe: string): Integer;
begin
  Result:= 0;
  for var F: TDLFinding in pF.Items do
    if (F.Rule = pRule) and TRegEx.IsMatch(F.Message, pMsgRe) then
      Inc(Result);
end;

function NotWarnings(const pF: TDLFindings; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TDLFinding in pF.Items do
    if (F.Rule = pRule) and (F.Severity <> 'warning') then
      Inc(Result);
end;

procedure TDLD2ParamNoDescriptionTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2paramnodesc');
  var Pas: string:= TPath.Combine(FWork, 'paramnodesc.pas');
  TD2.Put(Pas, FIXTURE_SRC);
  var Db: string:= TPath.Combine(FWork, 'p.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db, '--quiet'], FWork);
  TFX.Document(['document', '--qname', 'paramnodesc.Scan', '--db', Db, '--apply', '--no-backup'], FWork);
  TDLEngine.Run(['index', FWork, '--db', Db, '--quiet'], FWork);
  FDoc:= TFile.ReadAllText(Pas);
  FFind:= TD2.FindingsOf(TDLEngine.Run(['lint-all', '--db', Db, '--json'], FWork).StdOut);
  FCat:= TDLEngine.Run(['rules', '--json'], FWork).StdOut;
end;

procedure TDLD2ParamNoDescriptionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2ParamNoDescriptionTest.APathHarvested;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDoc, 'name="APath">.*the folder to scan'), FDoc);
end;

procedure TDLD2ParamNoDescriptionTest.AFlagFallsBackToType;
begin
  Assert.IsTrue(FDoc.Contains('name="AFlag"><!-- drag-lint:auto type -->Boolean</param>'), FDoc);
end;

procedure TDLD2ParamNoDescriptionTest.AUntypedEmptyBody;
begin
  Assert.IsTrue(FDoc.Contains('name="AUntyped"><!-- drag-lint:auto --></param>'), FDoc);
end;

procedure TDLD2ParamNoDescriptionTest.FiresForEmptyBody;
begin
  Assert.IsTrue(CountMsg(FFind, 'doc-param-no-description', 'AUntyped') >= 1, 'findings: ' + IntToStr(FFind.CountOf('doc-param-no-description')));
end;

procedure TDLD2ParamNoDescriptionTest.QuietForHarvested;
begin
  Assert.IsTrue(CountMsg(FFind, 'doc-param-no-description', 'AUntyped') >= 1, 'control: the rule fires on the empty body, so the 0 below is not a disabled rule');
  Assert.AreEqual(0, CountMsg(FFind, 'doc-param-no-description', 'APath'), 'APath finding');
end;

procedure TDLD2ParamNoDescriptionTest.QuietForTyped;
begin
  Assert.IsTrue(CountMsg(FFind, 'doc-param-no-description', 'AUntyped') >= 1, 'control: the rule fires on the empty body, so the 0 below is not a disabled rule');
  Assert.AreEqual(0, CountMsg(FFind, 'doc-param-no-description', 'AFlag'), 'AFlag finding');
end;

procedure TDLD2ParamNoDescriptionTest.SeverityWarning;
begin
  Assert.IsTrue((FFind.CountOf('doc-param-no-description') > 0) and (NotWarnings(FFind, 'doc-param-no-description') = 0), FFind.Summary);
end;

procedure TDLD2ParamNoDescriptionTest.QuietForNoParams;
begin
  Assert.IsTrue(CountMsg(FFind, 'doc-param-no-description', 'AUntyped') >= 1, 'control: the rule fires on the empty body, so the 0 below is not a disabled rule');
  Assert.AreEqual(0, CountMsg(FFind, 'doc-param-no-description', 'NoParamsAtAll'), 'NoParamsAtAll finding');
end;

procedure TDLD2ParamNoDescriptionTest.NotReportedAsDrift;
begin
  Assert.IsTrue(CountMsg(FFind, 'doc-param-no-description', 'AUntyped') >= 1, 'control: the rule fires on the empty body, so the 0 below is not a disabled rule');
  Assert.AreEqual(0, CountMsg(FFind, 'doc-drift', 'no description'), 'doc-drift finding');
end;

procedure TDLD2ParamNoDescriptionTest.RuleInCatalogue;
begin
  Assert.IsTrue(FCat.Contains('doc-param-no-description'), 'rules --json');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2ParamNoDescriptionTest);

end.
