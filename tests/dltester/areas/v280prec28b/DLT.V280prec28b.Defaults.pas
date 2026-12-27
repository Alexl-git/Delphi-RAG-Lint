unit DLT.V280prec28b.Defaults;

/// <summary>PREC28 (2.8, standing owner rule): a rule that stays below 90 % right in 20 or more findings that were read is
/// OFF by default.</summary>
/// <remarks>`rules --json` reports default_enabled = false and the figure as default_reason; a plain `lint` is silent on the
/// fixture of the rule, `--rule` and a config "enabled" entry fire there. Control: the two new rules that 2.9 switches on fire.
/// Category v280prec28b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rules that 2.8 and 2.9 switch off, and how to switch one on again.</summary>
  [TestFixture]
  [Category('v280prec28b')]
  TDLTV280Prec28BDefaultsTest = class
  strict private
    FWork: string;
    function Fires(const pUnit, pRule, pConfig: string; const pExtra: TArray<string>): Boolean;
  public
    /// <summary>A fresh scratch folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The list of rules says OFF and gives the measured figure.</summary>
    [Test] procedure ListSaysOffAndWhy;
    /// <summary>The list says ON for the rules at 80 % or more and for the four exceptions the page rules names.</summary>
    [Test] procedure ListSaysOnForTheExceptions;
    /// <summary>Silent by default, reported with `--rule` and with a config entry.</summary>
    /// <param name="pRule">Rule id; its fixture is tests\lint\ID.pas.</param>
    [Test]
    [TestCase('maybe-used-before-assignment', 'maybe-used-before-assignment')]
    [TestCase('maybe-object-leak', 'maybe-object-leak')]
    [TestCase('out-param-not-set', 'out-param-not-set')]
    [TestCase('method-pascalcase', 'method-pascalcase')]
    [TestCase('param-name-prefix', 'param-name-prefix')]
    [TestCase('outputdebugstring', 'outputdebugstring')]
    [TestCase('unsafe-string-api', 'unsafe-string-api')]
    [TestCase('pchar-arithmetic', 'pchar-arithmetic')]
    [TestCase('type-name-prefix', 'type-name-prefix')]
    [TestCase('empty-except', 'empty-except')]
    [TestCase('overwrite-before-read', 'overwrite-before-read')]
    [TestCase('field-by-name-in-loop', 'field-by-name-in-loop')]
    [TestCase('unrelated-class-cast', 'unrelated-class-cast')]
    [TestCase('null-compare', 'null-compare')]
    procedure SilentUntilAsked(const pRule: string);
    /// <summary>A rule that is right in 80 % of its findings or more, or that is named as an exception, reports without being asked.</summary>
    /// <param name="pRule">Rule id; its fixture is tests\lint\ID.pas.</param>
    [Test]
    [TestCase('money-as-float', 'money-as-float')]
    [TestCase('prefer-case', 'prefer-case')]
    [TestCase('misleading-indentation', 'misleading-indentation')]
    [TestCase('exception unprotected-object-free', 'unprotected-object-free')]
    procedure ReportsUnasked(const pRule: string);
    /// <summary>Control: a new rule of 2.9 that was read as right fires in lint-all without a config entry; both need an index.</summary>
    /// <param name="pFolder">The project below tests\lint-project.</param>
    /// <param name="pRule">Rule id.</param>
    [Test]
    [TestCase('var-param-could-be-out', 'localrules,var-param-could-be-out')]
    [TestCase('local-used-only-in-nested-routine', 'proofrules,local-used-only-in-nested-routine')]
    procedure NewRuleIsOn(const pFolder, pRule: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.Lint.RuleCatalog,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.RuleCounts,
  DLT.WorkDir;

const
  REASON_TAG = 'OFF since 2.';
  LINT_DIR   = 'tests\lint\';

function TDLTV280Prec28BDefaultsTest.Fires(const pUnit, pRule, pConfig: string; const pExtra: TArray<string>): Boolean;
begin
  Result:= False;
  var Args: TArray<string>:= ['lint', pUnit, '--config', pConfig, '--json'] + pExtra;
  for var F: TDLFinding in TDLJson.Findings(TDLEngine.Run(Args, FWork).StdOut).Items do
    if SameText(F.Rule, pRule) then Exit(True);
end;

procedure TDLTV280Prec28BDefaultsTest.Setup;
begin
  TDLProcess.PlainDefaults:= True;
  FWork:= TDLWorkDir.New('v280prec28bdef');
end;

procedure TDLTV280Prec28BDefaultsTest.TearDown;
begin
  TDLProcess.PlainDefaults:= False;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV280Prec28BDefaultsTest.ListSaysOffAndWhy;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], FWork).StdOut);
  try
    var Seen: Integer:= 0;
    for var Row: TJSONValue in TJSONObject(Root).GetValue('rules') as TJSONArray do
    begin
      var Id: string:= Row.GetValue<string>('id');
      if not (MatchText(Id, RULES_OFF_SINCE_28) or MatchText(Id, RULES_OFF_SINCE_29)) then Continue;
      Inc(Seen);
      Assert.IsFalse(Row.GetValue<Boolean>('default_enabled'), Id + ' is OFF by default');
      var Why: string:= '';
      Assert.IsTrue(Row.TryGetValue<string>('default_reason', Why) and Why.Contains(REASON_TAG), Id + ' gives the measured reason');
    end;
    Assert.AreEqual(Integer(Length(RULES_OFF_SINCE_28) + Length(RULES_OFF_SINCE_29)), Seen, 'every rule of the list is in the catalogue');
  finally
    Root.Free;
  end;
end;

procedure TDLTV280Prec28BDefaultsTest.ListSaysOnForTheExceptions;
const
  STAY_ON: TArray<string> = ['money-as-float', 'nested-with', 'prefer-case', 'misleading-indentation',
    'unprotected-object-free', 'with-hides-outer-symbol', 'ui-access-in-thread-typed', 'query-in-loop'];
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json'], FWork).StdOut);
  try
    var Seen: Integer:= 0;
    for var Row: TJSONValue in TJSONObject(Root).GetValue('rules') as TJSONArray do
    begin
      if not MatchText(Row.GetValue<string>('id'), STAY_ON) then Continue;
      Inc(Seen);
      Assert.IsTrue(Row.GetValue<Boolean>('default_enabled'), Row.GetValue<string>('id') + ' is ON by default');
    end;
    Assert.AreEqual(Integer(Length(STAY_ON)), Seen, 'every rule of the list is in the catalogue');
  finally
    Root.Free;
  end;
end;

procedure TDLTV280Prec28BDefaultsTest.SilentUntilAsked(const pRule: string);
begin
  var Src: string:= TDLWorkDir.CopyInto(TDLPaths.Repo(LINT_DIR + pRule + '.pas'), FWork);
  var Plain: string:= IncludeTrailingPathDelimiter(FWork) + 'plain.json';
  TDLWorkDir.WriteAsciiCrlf(Plain, '{}');
  var Asked: string:= IncludeTrailingPathDelimiter(FWork) + 'asked.json';
  TDLWorkDir.WriteAsciiCrlf(Asked, '{ "enabled": ["' + pRule + '"] }');
  Assert.IsFalse(Fires(Src, pRule, Plain, []), pRule + ' is silent by default');
  Assert.IsTrue(Fires(Src, pRule, Plain, ['--rule', pRule]), pRule + ' fires with --rule');
  Assert.IsTrue(Fires(Src, pRule, Asked, []), pRule + ' fires with a config entry');
end;

procedure TDLTV280Prec28BDefaultsTest.ReportsUnasked(const pRule: string);
begin
  var Src: string:= TDLWorkDir.CopyInto(TDLPaths.Repo(LINT_DIR + pRule + '.pas'), FWork);
  var Plain: string:= IncludeTrailingPathDelimiter(FWork) + 'plain.json';
  TDLWorkDir.WriteAsciiCrlf(Plain, '{}');
  Assert.IsTrue(Fires(Src, pRule, Plain, []), pRule + ' reports by default');
end;

procedure TDLTV280Prec28BDefaultsTest.NewRuleIsOn(const pFolder, pRule: string);
begin
  Assert.IsFalse(MatchText(pRule, BUILTIN_RULES_OFF_BY_DEFAULT), pRule + ' is ON');
  var Folder: string:= TPath.Combine(FWork, pFolder);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), Folder);
  var Plain: string:= TPath.Combine(FWork, 'plain.json');
  TDLWorkDir.WriteAsciiCrlf(Plain, '{}');
  var Db: string:= TPath.Combine(FWork, 'x.sqlite');
  TDLEngine.Run(['index', Folder, '--db', Db], FWork);
  var Seen: Integer:= 0;
  for var F: TDLFinding in TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--config', Plain, '--json'], FWork).StdOut).Items do
    if SameText(F.Rule, pRule) then Inc(Seen);
  Assert.IsTrue(Seen > 0, pRule + ' fires by default');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Prec28BDefaultsTest);

end.
