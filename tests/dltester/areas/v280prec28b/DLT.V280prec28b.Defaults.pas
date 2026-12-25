unit DLT.V280prec28b.Defaults;

/// <summary>PREC28 (2.8, standing owner rule): a rule that stays below 90 % right in 20 or more findings that were read is
/// OFF by default.</summary>
/// <remarks>`rules --json` reports default_enabled = false and the figure as default_reason; a plain `lint` is silent on the
/// fixture of the rule, `--rule` and a config "enabled" entry fire there. Control: overwrite-before-read stays ON.
/// Category v280prec28b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rules m to z that 2.8 switches off, and how to switch one on again.</summary>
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
    /// <summary>Silent by default, reported with `--rule` and with a config entry.</summary>
    /// <param name="pRule">Rule id; its fixture is tests\lint\ID.pas.</param>
    [Test]
    [TestCase('used-before-assignment', 'used-before-assignment')]
    [TestCase('object-leak', 'object-leak')]
    [TestCase('out-param-not-set', 'out-param-not-set')]
    [TestCase('method-pascalcase', 'method-pascalcase')]
    [TestCase('param-name-prefix', 'param-name-prefix')]
    [TestCase('outputdebugstring', 'outputdebugstring')]
    [TestCase('unsafe-string-api', 'unsafe-string-api')]
    [TestCase('pchar-arithmetic', 'pchar-arithmetic')]
    procedure SilentUntilAsked(const pRule: string);
    /// <summary>Control: a rule that was read as right stays ON and fires without a config entry.</summary>
    [Test] procedure ControlStaysOn;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Lint.RuleCatalog,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  SWITCHED_OFF: TArray<string> = ['message-handler-without-inherited', 'out-param-not-set', 'virtual-never-overridden',
    'method-pascalcase', 'param-name-prefix', 'property-getter-with-effect', 'parameter-type-too-wide',
    'taint-path-traversal', 'taint-command-injection', 'used-before-assignment', 'object-leak', 'outputdebugstring',
    'writeln-in-source', 'unsafe-string-api', 'pchar-arithmetic'];
  REASON_TAG = 'PREC28';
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
  FWork:= TDLWorkDir.New('v280prec28bdef');
end;

procedure TDLTV280Prec28BDefaultsTest.TearDown;
begin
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
      if not MatchText(Id, SWITCHED_OFF) then Continue;
      Inc(Seen);
      Assert.IsFalse(Row.GetValue<Boolean>('default_enabled'), Id + ' is OFF by default');
      var Why: string:= '';
      Assert.IsTrue(Row.TryGetValue<string>('default_reason', Why) and Why.Contains(REASON_TAG), Id + ' gives the measured reason');
    end;
    Assert.AreEqual(Integer(Length(SWITCHED_OFF)), Seen, 'every rule of the list is in the catalogue');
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

procedure TDLTV280Prec28BDefaultsTest.ControlStaysOn;
begin
  Assert.IsFalse(MatchText('overwrite-before-read', BUILTIN_RULES_OFF_BY_DEFAULT), 'overwrite-before-read stays ON');
  var Plain: string:= IncludeTrailingPathDelimiter(FWork) + 'plain.json';
  TDLWorkDir.WriteAsciiCrlf(Plain, '{}');
  var Src: string:= TDLWorkDir.CopyInto(TDLPaths.Repo('tests\lint-project\prec28b_small\uDeadStores.pas'), FWork);
  Assert.IsTrue(Fires(Src, 'overwrite-before-read', Plain, []), 'overwrite-before-read fires by default');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Prec28BDefaultsTest);

end.
