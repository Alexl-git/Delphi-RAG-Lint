unit DLT.Lint.Defaults168;

/// <summary>DEFAULTS168 (1.68, PLAN-ALL-168PLUS-v2 section 8 rows R12-R18 + the MEASURE-ON2 / MEASURE-ON3 OFF-rule
/// sweep): pins the rule defaults the measurement changed, and the measured reason each changed rule carries.</summary>
/// <remarks>New tests (no runner twin). White-box half: TRuleCatalog.BuildCatalog and BUILTIN_RULES_OFF_BY_DEFAULT
/// (the catalogue and the run must agree). Black-box half, in-process (TDLEngine): `rules --json` and `explain`
/// print the reason, and a plain `lint` / `lint-all` with an empty config keeps exactly the rules the catalogue
/// says -- each OFF check has its positive control (`--rule` on the same fixture fires), each ON check compares
/// the plain run with the `--rule` run. Two unchanged rules are controls: uses-global-census stays ON (R16,
/// measured precise) and magic-literal stays OFF. Category lint.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The 1.68 rule defaults (DEFAULTS168) and their measured reasons.</summary>
  [TestFixture]
  [Category('lint')]
  TDLLintDefaults168Test = class
  strict private
    FWork: string;
  public
    /// <summary>A fresh scratch folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The rules DEFAULTS168 switched ON are default-enabled in the catalogue.</summary>
    [Test] procedure FlippedOnAreOnInCatalogue;
    /// <summary>The rules DEFAULTS168 switched OFF are default-disabled in the catalogue.</summary>
    [Test] procedure FlippedOffAreOffInCatalogue;
    /// <summary>For every changed rule the catalogue and BUILTIN_RULES_OFF_BY_DEFAULT (what a run keeps) agree.</summary>
    [Test] procedure CatalogueAndRunListAgree;
    /// <summary>Every changed rule carries a DefaultReason naming the release (since 1.68) and its measured counts.</summary>
    [Test] procedure ChangedRulesCarryMeasuredReason;
    /// <summary>Controls: uses-global-census stays ON, magic-literal stays OFF, neither carries a DEFAULTS168 reason.</summary>
    [Test] procedure UnchangedControlsKeepTheirDefaults;
    /// <summary>The changed thresholds: routine-nesting-depth 2 / 6 and duplicate-code 150 tokens.</summary>
    [Test] procedure ThresholdDefaultsRaised;
    /// <summary>`rules --json` prints default_enabled and default_reason for every changed rule.</summary>
    [Test] procedure RulesJsonPrintsReason;
    /// <summary>`explain method-order` prints Default OFF and the measured reason.</summary>
    [Test] procedure ExplainPrintsReason;
    /// <summary>Plain `lint` (empty config) fires each switched-ON rule on exactly the lines `--rule` fires.</summary>
    [Test] procedure PlainLintKeepsFlippedOn;
    /// <summary>Plain `lint` (empty config) is silent for each switched-OFF rule; `--rule` fires (positive control).</summary>
    [Test] procedure PlainLintDropsFlippedOff;
    /// <summary>Plain `lint-all` (empty config) is silent for data-clump; `--rule data-clump` fires (positive control).</summary>
    [Test] procedure PlainLintAllDropsDataClump;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Lint.RuleCatalog,
  DRagLint.V167.RCG1,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  { Switched ON by DEFAULTS168 }
  FLIPPED_ON: TArray<string> = ['sql-select-star', 'processmessages-in-handler'];
  { Switched OFF by DEFAULTS168 }
  FLIPPED_OFF: TArray<string> = ['boolean-flag-parameter', 'data-clump', 'default-parameter', 'method-order'];
  { Threshold changes: the reason sits on the rule, its default stays ON }
  RETUNED: TArray<string> = ['routine-nesting-depth', 'duplicate-code'];
  REASON_TAG    = 'since 1.68';
  CONTROL_ON    = 'uses-global-census';
  CONTROL_OFF   = 'magic-literal';
  LINT_DIR      = 'tests\lint\';
  CLUMP_FIXTURE = 'tests\lint-project\q2rules\uClumpPos.pas';
  WANT_NEST_DEPTH  = 2;
  WANT_NEST_COUNT  = 6;
  WANT_DUP_TOKENS  = 150;
  NEST_DEPTH_KEY   = 'routine-nesting-depth';

type
  /// <summary>One switched rule and the tests\lint fixture it fires on.</summary>
  TFixtureRow = record
    Rule: string;
    Fixture: string;
  end;

const
  ON_FIXTURES: array[0..1] of TFixtureRow = (
    (Rule: 'sql-select-star';            Fixture: 'sql-select-star.pas'),
    (Rule: 'processmessages-in-handler'; Fixture: 'processmessages-in-handler.pas'));
  OFF_FIXTURES: array[0..2] of TFixtureRow = (
    (Rule: 'boolean-flag-parameter'; Fixture: 'boolean-flag-parameter.pas'),
    (Rule: 'default-parameter';      Fixture: 'default-parameter.pas'),
    (Rule: 'method-order';           Fixture: 'method-order.pas'));

/// <summary>The catalogue row of AId; fails the test when the id is not catalogued.</summary>
function RowOf(const AId: string): TRuleInfo;
begin
  Result:= Default(TRuleInfo);
  for var R: TRuleInfo in TRuleCatalog.BuildCatalog(TDLPaths.Repo('rules'), '', False) do
    if SameText(R.Id, AId) then Exit(R);
  Assert.Fail('rule not catalogued: ' + AId);
end;

/// <summary>Default value of the integer parameter AName of rule AId, -1 when absent.</summary>
function ParamDefault(const AId, AName: string): Integer;
begin
  Result:= -1;
  for var P: TRuleParam in RowOf(AId).Params do
    if SameText(P.Name, AName) then Exit(StrToIntDef(P.DefaultVal, -1));
end;

/// <summary>Findings of ARule in one `lint` run of AUnit with config ACfg and the extra args AExtra.</summary>
function LintCount(const AUnit, ACfg, ARule: string; const AExtra: array of string): TArray<Integer>;
var
  Args: TArray<string>;
begin
  Args:= ['lint', AUnit, '--config', ACfg, '--json'];
  for var I: Integer:= Low(AExtra) to High(AExtra) do
    Args:= Args + [AExtra[I]];
  Result:= nil;
  for var F: TDLFinding in TDLJson.Findings(TDLEngine.Run(Args, ExtractFilePath(AUnit)).StdOut).Items do
    if SameText(F.Rule, ARule) then Result:= Result + [F.StartLine];
end;

/// <summary>Lines as one comma list, for messages and comparisons.</summary>
function LinesText(const ALines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in ALines do
    Result:= Result + IfThen(Result <> '', ',') + IntToStr(L);
end;

/// <summary>Writes the empty lint config into ADir and returns its path.</summary>
function EmptyCfg(const ADir: string): string;
begin
  Result:= IncludeTrailingPathDelimiter(ADir) + 'empty.json';
  TDLWorkDir.WriteAsciiCrlf(Result, '{}');
end;

procedure TDLLintDefaults168Test.Setup;
begin
  FWork:= TDLWorkDir.New('def168');
end;

procedure TDLLintDefaults168Test.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLLintDefaults168Test.FlippedOnAreOnInCatalogue;
begin
  for var Id: string in FLIPPED_ON do
    Assert.IsTrue(RowOf(Id).DefaultEnabled, Id + ' must be ON by default since 1.68 (DEFAULTS168)');
end;

procedure TDLLintDefaults168Test.FlippedOffAreOffInCatalogue;
begin
  for var Id: string in FLIPPED_OFF do
    Assert.IsFalse(RowOf(Id).DefaultEnabled, Id + ' must be OFF by default since 1.68 (DEFAULTS168)');
end;

procedure TDLLintDefaults168Test.CatalogueAndRunListAgree;
begin
  for var Id: string in FLIPPED_ON + FLIPPED_OFF do
    Assert.AreEqual(not RowOf(Id).DefaultEnabled, MatchText(Id, BUILTIN_RULES_OFF_BY_DEFAULT),
      Id + ': the catalogue default and BUILTIN_RULES_OFF_BY_DEFAULT disagree');
end;

procedure TDLLintDefaults168Test.ChangedRulesCarryMeasuredReason;
begin
  for var Id: string in FLIPPED_ON + FLIPPED_OFF + RETUNED do
  begin
    var Why: string:= RowOf(Id).DefaultReason;
    Assert.IsTrue(Why.Contains(REASON_TAG), Id + ': DefaultReason does not name ' + REASON_TAG + ': "' + Why + '"');
    { a measured reason quotes at least one count }
    Assert.IsTrue(Why.IndexOfAny(['0', '1', '2', '3', '4', '5', '6', '7', '8', '9']) >= 0, Id + ': DefaultReason quotes no count: "' + Why + '"');
  end;
end;

procedure TDLLintDefaults168Test.UnchangedControlsKeepTheirDefaults;
begin
  Assert.IsTrue(RowOf(CONTROL_ON).DefaultEnabled, CONTROL_ON + ' stays ON');
  Assert.IsFalse(RowOf(CONTROL_OFF).DefaultEnabled, CONTROL_OFF + ' stays OFF');
  Assert.IsFalse(RowOf(CONTROL_ON).DefaultReason.Contains(REASON_TAG), CONTROL_ON + ' was not changed by ' + REASON_TAG);
  Assert.IsFalse(RowOf(CONTROL_OFF).DefaultReason.Contains(REASON_TAG), CONTROL_OFF + ' was not changed by ' + REASON_TAG);
end;

procedure TDLLintDefaults168Test.ThresholdDefaultsRaised;
begin
  Assert.AreEqual(WANT_NEST_DEPTH, DEFAULT_MAX_DEPTH, 'routine-nesting-depth max_depth (thresholds."routine-nesting-depth")');
  Assert.AreEqual(WANT_NEST_COUNT, DEFAULT_MAX_NESTED, 'routine-nesting-depth max_nested (thresholds."routine-nesting-depth.max-nested")');
  Assert.IsTrue(RowOf(NEST_DEPTH_KEY).Title.Contains('max_depth (2)') and RowOf(NEST_DEPTH_KEY).Title.Contains('max_nested (6)'), 'the catalogue title states the new limits');
  Assert.AreEqual(WANT_DUP_TOKENS, ParamDefault('duplicate-code', 'threshold'), 'duplicate-code threshold');
end;

procedure TDLLintDefaults168Test.RulesJsonPrintsReason;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], FWork).StdOut);
  try
    Assert.IsTrue(Root is TJSONObject, 'rules --json is an object');
    var Rules: TJSONArray:= TJSONObject(Root).GetValue('rules') as TJSONArray;
    for var Id: string in FLIPPED_ON + FLIPPED_OFF + RETUNED do
    begin
      var Found: TJSONObject:= nil;
      for var V: TJSONValue in Rules do
        if SameText(TJSONObject(V).GetValue<string>('id'), Id) then Found:= TJSONObject(V);
      Assert.IsNotNull(Found, 'rules --json lists ' + Id);
      Assert.AreEqual(not MatchText(Id, FLIPPED_OFF), Found.GetValue<Boolean>('default_enabled'), Id + ' default_enabled');
      var Why: string:= '';
      Assert.IsTrue(Found.TryGetValue<string>('default_reason', Why), Id + ': rules --json has no default_reason');
      Assert.IsTrue(Why.Contains(REASON_TAG), Id + ': default_reason does not name ' + REASON_TAG);
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLLintDefaults168Test.ExplainPrintsReason;
begin
  var R: TDLRunResult:= TDLEngine.Run(['explain', 'method-order'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'explain exit');
  Assert.IsTrue(R.StdOut.Contains('Default:        OFF'), 'explain says OFF: ' + R.StdOut);
  Assert.IsTrue(R.StdOut.Contains(REASON_TAG), 'explain prints the measured reason: ' + R.StdOut);
end;

procedure TDLLintDefaults168Test.PlainLintKeepsFlippedOn;
begin
  var Cfg: string:= EmptyCfg(FWork);
  for var Row: TFixtureRow in ON_FIXTURES do
  begin
    var LUnit: string:= TDLWorkDir.CopyInto(TDLPaths.Repo(LINT_DIR + Row.Fixture), FWork);
    var Want: TArray<Integer>:= LintCount(LUnit, Cfg, Row.Rule, ['--rule', Row.Rule]);
    Assert.IsTrue(Length(Want) > 0, Row.Rule + ': --rule fires on ' + Row.Fixture + ' (control)');
    var Got: TArray<Integer>:= LintCount(LUnit, Cfg, Row.Rule, []);
    Assert.AreEqual(LinesText(Want), LinesText(Got), Row.Rule + ': plain lint keeps the rule (ON by default)');
  end;
end;

procedure TDLLintDefaults168Test.PlainLintDropsFlippedOff;
begin
  var Cfg: string:= EmptyCfg(FWork);
  for var Row: TFixtureRow in OFF_FIXTURES do
  begin
    var LUnit: string:= TDLWorkDir.CopyInto(TDLPaths.Repo(LINT_DIR + Row.Fixture), FWork);
    Assert.IsTrue(Length(LintCount(LUnit, Cfg, Row.Rule, ['--rule', Row.Rule])) > 0, Row.Rule + ': --rule fires on ' + Row.Fixture + ' (control)');
    var Got: TArray<Integer>:= LintCount(LUnit, Cfg, Row.Rule, []);
    Assert.AreEqual('', LinesText(Got), Row.Rule + ': plain lint must not keep the rule (OFF by default)');
  end;
end;

procedure TDLLintDefaults168Test.PlainLintAllDropsDataClump;
begin
  var Src: string:= IncludeTrailingPathDelimiter(FWork) + 'src';
  Assert.IsTrue(ForceDirectories(Src), 'create ' + Src);
  TDLWorkDir.CopyInto(TDLPaths.Repo(CLUMP_FIXTURE), Src);
  var Db: string:= IncludeTrailingPathDelimiter(FWork) + 'clump.sqlite';
  var Cfg: string:= EmptyCfg(FWork);
  Assert.AreEqual(0, TDLEngine.Run(['index', Src, '--db', Db], FWork).ExitCode, 'index the clump fixture');
  var Ctl: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--config', Cfg,
    '--rule', 'data-clump', '--json'], FWork).StdOut);
  var CtlN: Integer:= 0;
  for var F: TDLFinding in Ctl.Items do
    if SameText(F.Rule, 'data-clump') then Inc(CtlN);
  Assert.IsTrue(CtlN > 0, 'data-clump: --rule fires on the clump fixture (control)');
  var Plain: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--config', Cfg,
    '--json'], FWork).StdOut);
  var N: Integer:= 0;
  for var F: TDLFinding in Plain.Items do
    if SameText(F.Rule, 'data-clump') then Inc(N);
  Assert.AreEqual(0, N, 'data-clump: plain lint-all must not keep the rule (OFF by default)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLLintDefaults168Test);

end.
