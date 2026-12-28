unit DLT.V280budget28.Incomplete;

/// <summary>2.8 BUDGET28: a rule that ran over its time budget on a file is named in every output: the count line says
/// "incomplete", stderr names the rule, --json has a row with skipped_rules and incomplete, SARIF a notification and the
/// property incomplete, and a run that would exit 0 exits 2, as after a rule that failed.</summary>
/// <remarks>The rule writeln-in-gui-app is slowed down with the environment variable DRAGLINT_TEST_RULE_WORK_MS, so the result
/// does not depend on the machine. Before 2.8 `lint --rule writeln-in-gui-app` said "0 finding(s)" and nothing else.
/// Category v280budget28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>One slow rule over a unit with a finding of it and a finding of another rule.</summary>
  [TestFixture]
  [Category('v280budget28')]
  TDLV280Budget28Test = class
  strict private
    FFx : TC4Fx;
    FPas: string;
    FCfg: string;
    /// <summary>Runs the engine with the rule slowed past the budget (pSlow) or not.</summary>
    function Run(pSlow: Boolean; const pArgs: array of string): TDLProcResult;
    /// <summary>Checks the one row about the slow rule in a --json answer.</summary>
    procedure CheckRow(const pRes: TDLProcResult);
  public
    /// <summary>Copies the unit, writes a config with a 300 ms budget and indexes the folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>CONTROL: in time, lint and lint-all report the finding, exit 1 and do not say incomplete.</summary>
    [Test] procedure InTimeNothingIsSaid;
    /// <summary>lint --rule, text: "0 finding(s) -- incomplete: .." names the rule, stderr names it, exit 2.</summary>
    [Test] procedure LintOneRuleText;
    /// <summary>lint --rule --json: one notice row with skipped_rules and incomplete, stderr names the rule, exit 2.</summary>
    [Test] procedure LintOneRuleJson;
    /// <summary>--quiet: stderr is silent, the count line and the JSON row still say it.</summary>
    [Test] procedure QuietStillSaysIncomplete;
    /// <summary>lint with every rule: the other finding is there, exit 1, and the answer is marked incomplete.</summary>
    [Test] procedure LintAllRulesOfOneFile;
    /// <summary>lint-all --rule, text and --json.</summary>
    [Test] procedure LintAllOneRule;
    /// <summary>SARIF of lint and lint-all: a notification that names the rule and the property incomplete.</summary>
    [Test] procedure Sarif;
    /// <summary>A config that disables the note hides nothing: the run is still incomplete.</summary>
    [Test] procedure DisabledNoteIsStillSaid;
    /// <summary>--stand-in-for: the row carries the path of the real file, not of the snapshot.</summary>
    [Test] procedure StandInKeepsTheRealPath;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s2.Common,
  DLT.T4fs1.Common;

const
  SLOW_RULE  = 'writeln-in-gui-app';
  OTHER_RULE = 'weak-cipher';
  NOTE_RULE  = 'rule-skipped-budget';
  SEAM_VAR   = 'DRAGLINT_TEST_RULE_WORK_MS';
  SLOW_MS    = '=900';    // three times the budget of the config
  SUFFIX     = ' -- incomplete: 1 rule(s) not finished in time on 1 file(s): ' + SLOW_RULE + ' (BudgetFixture.pas)';
  STDERR_END = 'rule budget: 1 skip(s) on 1 file(s): ' + SLOW_RULE + ' (1 file: BudgetFixture.pas)';
  EXIT_FINDINGS   = 1;
  EXIT_INCOMPLETE = 2;
  UNIT_NAME  = 'BudgetFixture.pas';

procedure TDLV280Budget28Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v280budget28');
  TDirectory.CreateDirectory(FFx.P('src'));
  FPas:= FFx.P('src\' + UNIT_NAME);
  TFile.Copy(TDLPaths.Repo('tests\autotest\fixtures\v152budget\' + UNIT_NAME), FPas);
  FCfg:= FFx.P('cfg.json');
  FFx.Put('cfg.json', '{ "rule_time_budget_ms": 300 }');
  Assert.AreEqual(0, Run(False, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none']).ExitCode, 'index');
end;

procedure TDLV280Budget28Test.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV280Budget28Test.Run(pSlow: Boolean; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3s2.GoEnv(FFx, pArgs, [SEAM_VAR, if pSlow then SLOW_RULE + SLOW_MS else '']);
end;

procedure TDLV280Budget28Test.CheckRow(const pRes: TDLProcResult);
begin
  var Keep: TJSONValue:= nil;
  var Rows: TArray<TJSONValue>:= TT4s1.Rows(pRes.StdOut, Keep);
  try
    var Seen: Integer:= 0;
    for var Row: TJSONValue in Rows do
      if TT4s1.Str(Row, 'rule') = NOTE_RULE then
      begin
        Inc(Seen);
        Assert.AreEqual('notice', TT4s1.Str(Row, 'kind'), 'the row is a notice');
        Assert.IsTrue(Row.GetValue<Boolean>('incomplete', False), 'incomplete is true: ' + Row.ToJSON);
        Assert.AreEqual(SLOW_RULE, Row.GetValue<string>('skipped_rules[0]', ''), 'the rule is named: ' + Row.ToJSON);
        Assert.AreEqual(UNIT_NAME, ExtractFileName(TT4s1.Str(Row, 'file_path')), 'the file is named');
      end;
    Assert.AreEqual(1, Seen, 'one row about the rule: ' + pRes.StdOut);
  finally
    Keep.Free;
  end;
  Assert.IsTrue(pRes.StdErr.Contains(STDERR_END), 'stderr names the rule: ' + pRes.StdErr);
end;

procedure TDLV280Budget28Test.InTimeNothingIsSaid;
begin
  var One: TDLProcResult:= Run(False, ['lint', FPas, '--config', FCfg, '--no-budget', '--rule', SLOW_RULE]);
  Assert.AreEqual(EXIT_FINDINGS, One.ExitCode, One.StdOut);
  Assert.IsTrue(One.StdOut.Contains('1 finding(s)'), One.StdOut);
  Assert.IsFalse((One.StdOut + One.StdErr).Contains('incomplete'), One.StdOut + One.StdErr);
  var All: TDLProcResult:= Run(False, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--no-budget', '--rule', SLOW_RULE, '--json']);
  Assert.AreEqual(EXIT_FINDINGS, All.ExitCode, All.StdOut);
  Assert.IsFalse((All.StdOut + All.StdErr).Contains('incomplete'), All.StdOut + All.StdErr);
end;

procedure TDLV280Budget28Test.LintOneRuleText;
begin
  var Res: TDLProcResult:= Run(True, ['lint', FPas, '--config', FCfg, '--rule', SLOW_RULE]);
  Assert.IsTrue(Res.StdOut.Contains('0 finding(s)' + SUFFIX), 'the count line: ' + Res.StdOut);
  Assert.IsTrue(Res.StdErr.Contains('lint: incomplete -- ' + STDERR_END), 'stderr: ' + Res.StdErr);
  Assert.AreEqual(EXIT_INCOMPLETE, Res.ExitCode, 'not the exit code of a clean run');
end;

procedure TDLV280Budget28Test.LintOneRuleJson;
begin
  var Res: TDLProcResult:= Run(True, ['lint', FPas, '--config', FCfg, '--rule', SLOW_RULE, '--json']);
  CheckRow(Res);
  Assert.AreEqual(EXIT_INCOMPLETE, Res.ExitCode, 'not the exit code of a clean run');
end;

procedure TDLV280Budget28Test.QuietStillSaysIncomplete;
begin
  var Text: TDLProcResult:= Run(True, ['lint', FPas, '--config', FCfg, '--rule', SLOW_RULE, '--quiet']);
  Assert.IsTrue(Text.StdOut.Contains(SUFFIX), Text.StdOut);
  var Json: TDLProcResult:= Run(True, ['lint', FPas, '--config', FCfg, '--rule', SLOW_RULE, '--quiet', '--json']);
  Assert.IsTrue(Json.StdOut.Contains('"incomplete"'), Json.StdOut);
  Assert.IsFalse(Json.StdErr.Contains('rule budget'), '--quiet: ' + Json.StdErr);
end;

procedure TDLV280Budget28Test.LintAllRulesOfOneFile;
begin
  var Res: TDLProcResult:= Run(True, ['lint', FPas, '--config', FCfg, '--json']);
  CheckRow(Res);
  Assert.IsTrue(Res.StdOut.Contains('"' + OTHER_RULE + '"'), 'the other rule reports: ' + Res.StdOut);
  Assert.AreEqual(EXIT_FINDINGS, Res.ExitCode, 'findings: exit 1');
end;

procedure TDLV280Budget28Test.LintAllOneRule;
begin
  var Text: TDLProcResult:= Run(True, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--config', FCfg, '--rule', SLOW_RULE,
    '--output', FFx.P('report.txt')]);
  Assert.IsTrue(Text.StdOut.Contains('lint-all: 0 finding(s)') and Text.StdOut.Contains(SUFFIX), 'the summary: ' + Text.StdOut);
  Assert.IsTrue(TFile.ReadAllText(FFx.P('report.txt')).Contains(SUFFIX), 'the report file says it too');
  Assert.IsTrue(Text.StdErr.Contains('lint-all: ' + STDERR_END), 'stderr: ' + Text.StdErr);
  Assert.AreEqual(EXIT_INCOMPLETE, Text.ExitCode, 'not the exit code of a clean run');
  var Json: TDLProcResult:= Run(True, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--config', FCfg, '--rule', SLOW_RULE, '--json']);
  CheckRow(Json);
  Assert.AreEqual(EXIT_INCOMPLETE, Json.ExitCode, 'not the exit code of a clean run');
end;

procedure TDLV280Budget28Test.Sarif;

  procedure Check(const pVerb: string; const pRes: TDLProcResult);
  begin
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pRes.StdOut);
    try
      Assert.IsNotNull(Doc, pVerb + ': SARIF parses');
      Assert.IsTrue(Doc.GetValue<Boolean>('runs[0].invocations[0].properties.incomplete', False), pVerb + ': incomplete: ' + pRes.StdOut);
      var Notes: string:= Doc.GetValue<TJSONArray>('runs[0].invocations[0].toolExecutionNotifications').ToJSON;
      Assert.IsTrue(Notes.Contains(NOTE_RULE) and Notes.Contains(SLOW_RULE), pVerb + ': the notification: ' + Notes);
    finally
      Doc.Free;
    end;
  end;

begin
  Check('lint', Run(True, ['lint', FPas, '--config', FCfg, '--rule', SLOW_RULE, '--format', 'sarif']));
  Check('lint-all', Run(True, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--config', FCfg, '--rule', SLOW_RULE, '--format', 'sarif']));
end;

procedure TDLV280Budget28Test.DisabledNoteIsStillSaid;
begin
  FFx.Put('off.json', '{ "rule_time_budget_ms": 300, "disabled": ["' + NOTE_RULE + '"] }');
  CheckRow(Run(True, ['lint', FPas, '--config', FFx.P('off.json'), '--json']));
end;

procedure TDLV280Budget28Test.StandInKeepsTheRealPath;
begin
  TFile.Copy(FPas, FFx.P('snapshot.pas'), True);
  var Res: TDLProcResult:= Run(True, ['lint', FFx.P('snapshot.pas'), '--stand-in-for', FPas, '--config', FCfg, '--json']);
  CheckRow(Res);
  Assert.IsFalse(Res.StdOut.Contains('snapshot.pas'), Res.StdOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280Budget28Test);

end.
