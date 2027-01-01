unit DLT.V250ruleconflict25.Rules;

/// <summary>2.5 RULECONFLICT25: missing-begin-end (off by default) and redundant-begin-end (on) ask for opposite
/// spellings of a one-statement body. With every rule on, the bracketed spelling is clean; rules --json says
/// which of the two stands down (yields_to), and only the off-by-default style rule can win.</summary>
/// <remarks>Category v250ruleconflict25. Each case writes its fixture into its own folder and removes it.
/// Fixture lines carry a trailing `// tag`; the assertions find the line by tag, not by number.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One clean spelling of a single-statement if with all rules on, and the yields_to data.</summary>
  [TestFixture]
  [Category('v250ruleconflict25')]
  TDLV250RuleConflict25Test = class
  public
    /// <summary>With every off-by-default rule enabled, a bracketed one-statement if body raises neither
    /// begin-end rule, while the bare body raises missing-begin-end (positive control); with redundant-begin-end alone
    /// the bracketed body raises redundant-begin-end (control: the rule is live, it only stands down).</summary>
    [Test] procedure AllRulesSingleStatementIfHasCleanSpelling;
    /// <summary>rules --json carries yields_to = missing-begin-end on redundant-begin-end, and on no other rule;
    /// every yields_to names a known rule that is off by default. Since 2.11 the rule that yields is off by default too.</summary>
    [Test] procedure RulesJsonNamesTheRuleThatStandsDown;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir,
  DLT.Engine;

const
  RULE_MISSING = 'missing-begin-end';
  RULE_REDUNDANT = 'redundant-begin-end';
  { The bracketed body's begin line, found by its text: a tag comment inside the block would be a second child
    node and stop redundant-begin-end from matching. }
  BRACKETED_BEGIN = '  begin';
  { How much of a non-JSON rules output a failure message echoes. }
  ECHO_CHARS = 200;
  FIXTURE: array[0..25] of string = (
    'unit RcFx;',
    '',
    'interface',
    '',
    'function Bare(const pX: Integer): Integer;',
    'function Bracketed(const pX: Integer): Integer;',
    '',
    'implementation',
    '',
    'function Bare(const pX: Integer): Integer;',
    'begin',
    '  Result := 0;',
    '  if pX > 0 then',
    '    Result := pX;  // bare-body',
    'end;',
    '',
    'function Bracketed(const pX: Integer): Integer;',
    'begin',
    '  Result := 0;',
    '  if pX > 0 then',
    '  begin',
    '    Result := pX;',
    '  end;',
    'end;',
    '',
    'end.');

/// <summary>The parsed rules array of `rules --json`; the caller frees the returned root value.</summary>
function RulesJson(out pRules: TJSONArray): TJSONValue;
begin
  var LRun: TDLRunResult:= TDLEngine.Run(['rules', '--json']);
  Assert.AreEqual(0, LRun.ExitCode, 'rules --json: ' + LRun.Both);
  Result:= TJSONObject.ParseJSONValue(LRun.StdOut);
  Assert.IsTrue(Result is TJSONObject, 'rules --json parses: ' + Copy(LRun.StdOut, 1, ECHO_CHARS));
  pRules:= (Result as TJSONObject).GetValue('rules') as TJSONArray;
  Assert.IsTrue(Assigned(pRules) and (pRules.Count > 0), 'rules --json has a rules array');
end;

/// <summary>Comma list of every rule id that is off by default.</summary>
function OffByDefaultIds: string;
var
  LRules: TJSONArray;
begin
  var LIds: TArray<string>:= [];
  var LRoot: TJSONValue:= RulesJson(LRules);
  try
    for var LItem: TJSONValue in LRules do
    begin
      if not (LItem as TJSONObject).GetValue<Boolean>('default_enabled') then
      begin
        LIds:= LIds + [(LItem as TJSONObject).GetValue<string>('id')];
      end;
    end;
  finally
    LRoot.Free;
  end;
  Result:= string.Join(',', LIds);
end;

/// <summary>Output of `lint` on the fixture, with pEnable as --enable when it is not empty.</summary>
function LintFixture(const pEnable: string): string;
begin
  var LDir: string:= TDLWorkDir.New('v250ruleconflict25');
  try
    var LFile: string:= TPath.Combine(LDir, 'RcFx.pas');
    TFile.WriteAllText(LFile, string.Join(#13#10, FIXTURE) + #13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(LDir, 'drag-lint-lint.json'), '{"params":{"missing-begin-end":{"bodies":"all"}}}', TEncoding.ASCII); { the bodies are simple }
    Result:= if pEnable = '' then TDLEngine.Run(['lint', LFile], LDir).Both
      else TDLEngine.Run(['lint', LFile, '--enable', pEnable], LDir).Both;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

/// <summary>True when pOut holds a pRule finding on the fixture line tagged pTag, or equal to pTag when no line carries the tag.</summary>
function Hit(const pOut, pRule, pTag: string): Boolean;
begin
  Result:= False;
  var LLine: Integer:= 0;
  for var LIdx: Integer:= 0 to High(FIXTURE) do
  begin
    if FIXTURE[LIdx].EndsWith('// ' + pTag) or FIXTURE[LIdx].Equals(pTag) then
    begin
      LLine:= LIdx + 1;
    end;
  end;
  Assert.IsTrue(LLine > 0, 'fixture tag ' + pTag);
  for var LRow: string in pOut.Split([#10]) do
  begin
    if LRow.Contains('RcFx.pas:' + IntToStr(LLine) + ':') and LRow.Contains(' ' + pRule + ':') then Exit(True);
  end;
end;

procedure TDLV250RuleConflict25Test.AllRulesSingleStatementIfHasCleanSpelling;
begin
  var LOffIds: string:= OffByDefaultIds;
  Assert.IsTrue(LOffIds.Contains(RULE_MISSING), 'missing-begin-end is off by default: ' + LOffIds);
  var LAll: string:= LintFixture(LOffIds);
  Assert.IsFalse(Hit(LAll, RULE_REDUNDANT, BRACKETED_BEGIN), 'all rules: bracketed body has no redundant-begin-end: ' + LAll);
  Assert.IsFalse(Hit(LAll, RULE_MISSING, BRACKETED_BEGIN), 'all rules: bracketed body has no missing-begin-end: ' + LAll);
  Assert.IsTrue(LAll.Contains(' ' + RULE_MISSING + ':'), 'positive control, all rules: the bare body fires missing-begin-end: ' + LAll);
  var LDefault: string:= LintFixture('redundant-begin-end');
  Assert.IsTrue(Hit(LDefault, RULE_REDUNDANT, BRACKETED_BEGIN), 'control, the rule alone: redundant-begin-end fires: ' + LDefault);
  Assert.IsFalse(LDefault.Contains(' ' + RULE_MISSING + ':'), 'control, the rule alone: missing-begin-end is off: ' + LDefault);
end;

procedure TDLV250RuleConflict25Test.RulesJsonNamesTheRuleThatStandsDown;
var
  LRules: TJSONArray;
begin
  var LRoot: TJSONValue:= RulesJson(LRules);
  try
    var LYielding: Integer:= 0;
    var LRedundantTo: string:= '';
    for var LItem: TJSONValue in LRules do
    begin
      var LRule: TJSONObject:= LItem as TJSONObject;
      var LTo: string:= '';
      if not LRule.TryGetValue<string>('yields_to', LTo) then Continue;
      Inc(LYielding);
      var LId: string:= LRule.GetValue<string>('id');
      if SameText(LId, RULE_REDUNDANT) then
      begin
        LRedundantTo:= LTo;
      end;
      var LWinnerOff: Boolean:= False;
      var LWinnerFound: Boolean:= False;
      for var LOther: TJSONValue in LRules do
      begin
        if not SameText((LOther as TJSONObject).GetValue<string>('id'), LTo) then Continue;
        LWinnerFound:= True;
        LWinnerOff:= not (LOther as TJSONObject).GetValue<Boolean>('default_enabled');
      end;
      Assert.IsTrue(LWinnerFound, LId + ' yields to a known rule: ' + LTo);
      Assert.IsTrue(LWinnerOff, LId + ' yields to an off-by-default rule: ' + LTo);
    end;
    Assert.AreEqual(RULE_MISSING, LRedundantTo, 'redundant-begin-end yields_to');
    Assert.AreEqual(1, LYielding, 'exactly one rule yields');
  finally
    LRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250RuleConflict25Test);

end.
