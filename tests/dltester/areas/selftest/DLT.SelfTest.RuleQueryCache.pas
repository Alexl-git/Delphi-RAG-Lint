unit DLT.SelfTest.RuleQueryCache;

/// <summary>Pins TQueryRuleLoader.ShareCompiled (ENG-START, DTEST0): with the switch on a
/// second load compiles nothing, a changed .scm text compiles anew, the switch off caches
/// nothing, and a second in-process `lint` reuses every compiled query and prints the
/// same findings.</summary>
/// <remarks>New contract, no PowerShell twin. Category selftest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Process-wide compiled rule-query cache.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLRuleQueryCacheTest = class
  strict private
    FRulesDir: string;
    FSavedShare: Boolean;
  public
    /// <summary>Two tiny rules in a private rules dir; the cache starts empty.</summary>
    [Setup] procedure SetUp;
    /// <summary>Drops the dir, empties the cache, restores the switch.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Switch on: load twice -> 2 entries, not 4; the second set outlives the first.</summary>
    [Test] procedure SharedSecondLoadCompilesNothing;
    /// <summary>Switch on: a rule whose text changed is a new entry (keyed by text, never stale).</summary>
    [Test] procedure ChangedRuleTextCompilesAnew;
    /// <summary>Switch off: nothing is cached (the CLI's default path).</summary>
    [Test] procedure UnsharedLoadCachesNothing;
    /// <summary>Two in-process lints of one fixture: same stdout, no new compile, warm run faster.</summary>
    /// <remarks>Runs in-process in every engine mode: a spawned engine has its own cache, so an exe-mode run saw 0 entries here.</remarks>
    [Test] procedure SecondInProcessLintIsWarm;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DRagLint.Parser.Delphi13,
  DRagLint.Lint.QueryRules,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  RULE_A = '(identifier) @warn';
  RULE_B = '((identifier) @warn (#eq? @warn "DltNeverMatches"))';
  RULE_A_CHANGED = '((identifier) @warn (#eq? @warn "DltChanged"))';
  MIN_REAL_RULES = 50;
  LINT_EXIT_FINDINGS = 1;
  ENGINE_MODE_VAR = 'DLTESTER_ENGINE_MODE';

procedure FreeRules(const pRules: TArray<TQueryRule>);
begin
  for var R: TQueryRule in pRules do R.Free;
end;

procedure TDLRuleQueryCacheTest.SetUp;
begin
  FSavedShare:= TQueryRuleLoader.ShareCompiled;
  TQueryRuleLoader.ClearCompiledCache;
  FRulesDir:= TDLWorkDir.New('rqc');
  TFile.WriteAllText(TPath.Combine(FRulesDir, 'dlt-a.scm'), RULE_A, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FRulesDir, 'dlt-b.scm'), RULE_B, TEncoding.ASCII);
end;

procedure TDLRuleQueryCacheTest.TearDown;
begin
  TQueryRuleLoader.ClearCompiledCache;
  TQueryRuleLoader.ShareCompiled:= FSavedShare;
  TDLWorkDir.Drop(FRulesDir);
end;

procedure TDLRuleQueryCacheTest.SharedSecondLoadCompilesNothing;
begin
  TQueryRuleLoader.ShareCompiled:= True;
  var First: TArray<TQueryRule>:= TQueryRuleLoader.LoadAll(tree_sitter_delphi13, FRulesDir);
  try
    Assert.AreEqual(2, Integer(Length(First)), 'rules loaded (positive control)');
    Assert.AreEqual(2, TQueryRuleLoader.CompiledCacheCount, 'entries after the first load');
    var Second: TArray<TQueryRule>:= TQueryRuleLoader.LoadAll(tree_sitter_delphi13, FRulesDir);
    try
      Assert.AreEqual(2, Integer(Length(Second)), 'rules on the second load');
      Assert.AreEqual(2, TQueryRuleLoader.CompiledCacheCount, 'entries after the second load');
      FreeRules(First);
      First:= nil;
      Assert.AreEqual(2, TQueryRuleLoader.CompiledCacheCount, 'freeing a rule set must not free shared queries');
    finally
      FreeRules(Second);
    end;
  finally
    FreeRules(First);
  end;
end;

procedure TDLRuleQueryCacheTest.ChangedRuleTextCompilesAnew;
begin
  TQueryRuleLoader.ShareCompiled:= True;
  FreeRules(TQueryRuleLoader.LoadAll(tree_sitter_delphi13, FRulesDir));
  TFile.WriteAllText(TPath.Combine(FRulesDir, 'dlt-a.scm'), RULE_A_CHANGED, TEncoding.ASCII);
  FreeRules(TQueryRuleLoader.LoadAll(tree_sitter_delphi13, FRulesDir));
  Assert.AreEqual(3, TQueryRuleLoader.CompiledCacheCount, 'old a + b + changed a');
end;

procedure TDLRuleQueryCacheTest.UnsharedLoadCachesNothing;
begin
  TQueryRuleLoader.ShareCompiled:= False;
  var Rules: TArray<TQueryRule>:= TQueryRuleLoader.LoadAll(tree_sitter_delphi13, FRulesDir);
  try
    Assert.AreEqual(2, Integer(Length(Rules)), 'rules loaded (positive control)');
    Assert.AreEqual(0, TQueryRuleLoader.CompiledCacheCount, 'entries with the switch off');
  finally
    FreeRules(Rules);
  end;
end;

procedure TDLRuleQueryCacheTest.SecondInProcessLintIsWarm;
begin
  TQueryRuleLoader.ShareCompiled:= True;
  var Fixture: string:= TDLPaths.Repo('tests\lint\assert-call.pas');
  var Cold, Warm: TDLRunResult;
  var Compiled: Integer;
  var Mode: string:= GetEnvironmentVariable(ENGINE_MODE_VAR);
  SetEnvironmentVariable(PChar(ENGINE_MODE_VAR), 'inproc');
  try
    Cold:= TDLEngine.Run(['lint', Fixture, '--json'], FRulesDir);
    Compiled:= TQueryRuleLoader.CompiledCacheCount;
    Warm:= TDLEngine.Run(['lint', Fixture, '--json'], FRulesDir);
  finally
    SetEnvironmentVariable(PChar(ENGINE_MODE_VAR), PChar(Mode));
  end;
  TDUnitX.CurrentRunner.Log(TLogLevel.Information, Format('lint cold %d ms, warm %d ms, %d queries cached', [Cold.ElapsedMs, Warm.ElapsedMs, Compiled]));
  Assert.AreEqual(LINT_EXIT_FINDINGS, Cold.ExitCode, 'cold exit (findings -> 1); stderr=' + Cold.StdErr);
  Assert.AreEqual(Cold.ExitCode, Warm.ExitCode, 'warm exit = cold exit');
  Assert.IsTrue(Compiled >= MIN_REAL_RULES, Format('the real rules were cached (%d)', [Compiled]));
  Assert.Contains(Cold.StdOut, '"assert-call"', 'cold run finds assert-call (positive control)');
  Assert.AreEqual(Cold.StdOut, Warm.StdOut, 'warm stdout = cold stdout');
  Assert.AreEqual(Compiled, TQueryRuleLoader.CompiledCacheCount, 'the warm run compiled nothing');
  Assert.IsTrue(Warm.ElapsedMs < Cold.ElapsedMs, Format('warm %d ms < cold %d ms', [Warm.ElapsedMs, Cold.ElapsedMs]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLRuleQueryCacheTest);

end.
