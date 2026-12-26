unit DLT.SelfTest.RulesOff;

/// <summary>Pins the per-area rule-disable hook (ABSCTRL26): with DLTESTER_RULES_OFF set, every lint / lint-all call of
/// TDLEngine.Run gets `--disable ids`, so the rule's findings vanish; unset, nothing changes.</summary>
/// <remarks>Why it exists: a test that asserts "finding X is absent" passes as well when the rule is off or broken. The hook runs an area
/// with the rule it tests switched off; an area whose absence assertions are paired with a positive control must then go RED.
/// Map of area to rules: tests\dltester\parity\absence-controls.tsv. Category selftest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The hook's argument rewriting (pure) and its effect on a real lint run.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLRulesOffCases = class
  strict private
    FSaved: string;
  public
    /// <summary>Saves DLTESTER_RULES_OFF.</summary>
    [Setup] procedure SetUp;
    /// <summary>Restores DLTESTER_RULES_OFF.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Off: args unchanged. On: lint and lint-all get --disable; an existing --disable is merged; other verbs untouched.</summary>
    [Test] procedure ArgsAreRewrittenOnlyWhenOnForLint;
    /// <summary>Control, hook off: used-before-assignment is reported. Hook on with it: gone. Hook on with another rule: still reported (the hook is not a blanket mute).</summary>
    [Test] procedure DisabledRuleVanishesFromARealLint;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths;

procedure TDLRulesOffCases.SetUp;
begin
  FSaved:= GetEnvironmentVariable('DLTESTER_RULES_OFF');
end;

procedure TDLRulesOffCases.TearDown;
begin
  SetEnvironmentVariable('DLTESTER_RULES_OFF', if FSaved = '' then nil else PChar(FSaved));
end;

procedure TDLRulesOffCases.ArgsAreRewrittenOnlyWhenOnForLint;
begin
  SetEnvironmentVariable('DLTESTER_RULES_OFF', nil);
  Assert.AreEqual('lint|x.pas', string.Join('|', TDLEngine.WithRulesOff(['lint', 'x.pas'])), 'hook off: unchanged');
  SetEnvironmentVariable('DLTESTER_RULES_OFF', 'r1,r2');
  Assert.AreEqual('lint|x.pas|--disable|r1,r2', string.Join('|', TDLEngine.WithRulesOff(['lint', 'x.pas'])), 'lint');
  Assert.AreEqual('lint-all|--db|d|--disable|r1,r2', string.Join('|', TDLEngine.WithRulesOff(['lint-all', '--db', 'd'])), 'lint-all');
  Assert.AreEqual('lint|x.pas|--disable|a,r1,r2|--json', string.Join('|', TDLEngine.WithRulesOff(['lint', 'x.pas', '--disable', 'a', '--json'])), 'merged into an existing --disable');
  Assert.AreEqual('query|--name|x', string.Join('|', TDLEngine.WithRulesOff(['query', '--name', 'x'])), 'other verbs untouched');
  Assert.AreEqual(0, Integer(Length(TDLEngine.WithRulesOff([]))), 'no args');
end;

procedure TDLRulesOffCases.DisabledRuleVanishesFromARealLint;
begin
  var Fixture: string:= TDLPaths.Repo('tests\lint\assert-call.pas');
  SetEnvironmentVariable('DLTESTER_RULES_OFF', nil);
  Assert.Contains(TDLEngine.Run(['lint', Fixture, '--json']).StdOut, '"used-before-assignment"', 'control: hook off, the rule fires');
  SetEnvironmentVariable('DLTESTER_RULES_OFF', 'used-before-assignment');
  Assert.DoesNotContain(TDLEngine.Run(['lint', Fixture, '--json']).StdOut, '"used-before-assignment"', 'hook on: the rule is silent');
  SetEnvironmentVariable('DLTESTER_RULES_OFF', 'no-such-rule-id');
  Assert.Contains(TDLEngine.Run(['lint', Fixture, '--json']).StdOut, '"used-before-assignment"', 'negative control: another rule off, the rule still fires');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLRulesOffCases);

end.
