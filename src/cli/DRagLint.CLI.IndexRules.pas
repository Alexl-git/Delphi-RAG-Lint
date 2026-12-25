unit DRagLint.CLI.IndexRules;

/// <summary>The rules of your own on the index (*.dlrule.json) in the command line: lint, lint-all, rules, explain and the verb rule-check.</summary>

interface

uses
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.CLI.Common;

const
  /// <summary>Milliseconds all rules on the index may take together in one lint-all.</summary>
  INDEX_RULES_LINT_ALL_MS = 60000;
  /// <summary>The same for one lint of a file or a folder.</summary>
  INDEX_RULES_LINT_MS = 10000;

/// <summary>Finds and reads the rules this command knows, and puts them into the catalog.</summary>
/// <param name="pArgs">The command: --db, --project, the file and --rules-dir say where the rules are.</param>
/// <param name="pDbPath">The index the run settled on; '' = not known yet, then pArgs decides.</param>
/// <remarks>Called when a command starts, so that --rule and `rules` know the ids, and again when a lint has found its index.</remarks>
procedure UseIndexRules(const pArgs: TArgs; const pDbPath: string = '');

/// <summary>Forgets the answers of the last run; a lint calls it first.</summary>
procedure BeginIndexRules;

/// <summary>The findings of the rules on the index.</summary>
/// <param name="pDbPath">The index of the run.</param>
/// <param name="pWanted">Asked with a rule id: does this run report it?</param>
/// <param name="pFile">Only findings of this file, as the index spells it; '' = all.</param>
/// <param name="pBudgetMs">The time for all rules of the run; the first call for an index sets it.</param>
/// <returns>The findings. A rule that is broken, refused or too slow gives a notice and no findings.</returns>
/// <exception cref="Exception">The index itself cannot be read.</exception>
function IndexRuleFindings(const pDbPath: string; const pWanted: TFunc<string, Boolean>; const pFile: string; pBudgetMs: Integer): TArray<TLintFinding>;

/// <summary>The rules on the index whose review markers this run cannot judge.</summary>
/// <returns>Lower-case ids: every known rule that has not answered in full.</returns>
function IndexRulesNotJudged: TArray<string>;

/// <summary>drag-lint rule-check: checks one rule file, runs it on an index and prints what it finds.</summary>
/// <param name="pArgs">The rule file (first argument), --db or --project, --rules-dir, --json / --format json.</param>
/// <returns>0: the rule works (also when not every row is reported). 1: the file or its query is wrong, refused or too slow; the
/// reason is printed. 2: nothing was checked -- no file, no index, or the index lacks what the rule needs.</returns>
function DoRuleCheck(const pArgs: TArgs): Integer;

implementation

uses
  System.IOUtils,
  System.JSON,
  DRagLint.Core.JsonFile,
  DRagLint.Lint.IndexRule,
  DRagLint.Lint.IndexRuleFile,
  DRagLint.Lint.IndexRuleRun;

const
  EXIT_WORKS       = 0;
  EXIT_WRONG       = 1;
  EXIT_NOT_CHECKED = 2;
  EXIT_OF: array[TIndexRuleStatus] of Integer = (EXIT_WORKS, EXIT_WORKS, EXIT_NOT_CHECKED, EXIT_WRONG);
  STATUS_WORDS: array[TIndexRuleStatus] of string = ('ok', 'limited', 'not-run', 'failed');

var
  GRun  : TIndexRuleRun;
  GRunDb: string;

function RulesFolder(const pArgs: TArgs): string;
begin
  Result:= if pArgs.RulesDir <> '' then ExpandFileName(pArgs.RulesDir) else TPath.Combine(ExtractFilePath(ParamStr(0)), 'rules');
end;

procedure UseIndexRules(const pArgs: TArgs; const pDbPath: string);
begin
  var Db: string:= pDbPath;
  if (Db = '') and (Length(pArgs.DbPaths) > 0) then Db:= pArgs.DbPaths[0];
  var Source: string:= if pArgs.StandInFor <> '' then pArgs.StandInFor else pArgs.Path;
  TIndexRuleSet.UseFolders(TIndexRuleSet.ProjectFolder(Db, pArgs.ProjectPath, Source), RulesFolder(pArgs));
end;

procedure BeginIndexRules;
begin
  FreeAndNil(GRun);
  GRunDb:= '';
end;

function IndexRuleFindings(const pDbPath: string; const pWanted: TFunc<string, Boolean>; const pFile: string; pBudgetMs: Integer): TArray<TLintFinding>;
begin
  if (GRun = nil) or not SameText(GRunDb, pDbPath) then
  begin
    BeginIndexRules;
    GRun:= TIndexRuleRun.Create(pDbPath, pBudgetMs);
    GRunDb:= pDbPath;
  end;
  Result:= GRun.Findings(pWanted, pFile);
end;

function IndexRulesNotJudged: TArray<string>;
begin
  if GRun <> nil then Exit(GRun.NotJudged);
  Result:= nil;
  for var Rule: TIndexRule in TIndexRuleSet.All do Result:= Result + [LowerCase(Rule.Id)];
end;

procedure PrintCheckJson(const pRule: TIndexRule; const pDb: string; const pRan: TIndexRuleResult);
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    Doc.AddPair('schema', 'rule-check/1');
    Doc.AddPair('rule', pRule.Id);
    Doc.AddPair('file', pRule.FileName);
    Doc.AddPair('db', pDb);
    Doc.AddPair('enabled', TJSONBool.Create(pRule.Enabled));
    Doc.AddPair('status', STATUS_WORDS[pRan.Status]);
    Doc.AddPair('reason', pRan.Reason);
    var Rows: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('rows', Rows);
    for var Finding: TLintFinding in pRan.Findings do
    begin
      var Row: TJSONObject:= TJSONObject.Create;
      Rows.AddElement(Row);
      Row.AddPair('file', Finding.FilePath);
      Row.AddPair('line', TJSONNumber.Create(Finding.StartLine));
      Row.AddPair('col', TJSONNumber.Create(Finding.StartCol));
      Row.AddPair('symbol', Finding.SymbolName);
      Row.AddPair('severity', Finding.Severity);
      Row.AddPair('message', Finding.Message);
    end;
    Doc.AddPair('row_count', TJSONNumber.Create(Length(pRan.Findings)));
    Doc.AddPair('elapsed_ms', TJSONNumber.Create(pRan.ElapsedMs));
    Writeln(JsonDocText(Doc));
  finally
    Doc.Free;
  end;
end;

procedure PrintCheckText(const pRule: TIndexRule; const pRan: TIndexRuleResult);
begin
  for var Finding: TLintFinding in pRan.Findings do
    Writeln(Format('%s:%d:%d  [%s] %s: %s', [Finding.FilePath, Finding.StartLine, Finding.StartCol, Finding.Severity, Finding.RuleId, Finding.Message]));
  if pRan.Status in [irsOk, irsLimited] then
    Writeln(Format('rule %s works: %d row(s) in %d ms; %s', [pRule.Id, Length(pRan.Findings), pRan.ElapsedMs,
      if pRule.Enabled then 'it is on' else 'it is off ("enabled": false)']));
  if pRan.Reason <> '' then Writeln(ErrOutput, Format('rule %s (%s): %s', [pRule.Id, ExtractFileName(pRule.FileName), pRan.Reason]));
end;

function DoRuleCheck(const pArgs: TArgs): Integer;
begin
  Result:= EXIT_NOT_CHECKED;
  if pArgs.Path = '' then
  begin
    Writeln(ErrOutput, 'Usage: drag-lint rule-check <file' + INDEX_RULE_EXT + '> --db <file.sqlite> | --project <X.dproj> [--rules-dir <dir>] [--json]');
    Exit;
  end;
  if not pArgs.Path.EndsWith(INDEX_RULE_EXT, {IgnoreCase=}True) or not TFile.Exists(pArgs.Path) then
  begin
    Writeln(ErrOutput, Format('ERROR: rule-check: no such rule file (*%s): %s', [INDEX_RULE_EXT, pArgs.Path]));
    Exit;
  end;
  if not ExplicitDbsExist(pArgs, 'rule-check') then Exit;
  var Db: string:= if Length(pArgs.DbPaths) > 0 then pArgs.DbPaths[0] else if pArgs.ProjectPath <> '' then pArgs.DbPath else '';
  if (Db = '') or not TFile.Exists(Db) then
  begin
    Writeln(ErrOutput, 'ERROR: rule-check: --db <file.sqlite> or --project <X.dproj> with an index is required.');
    Exit;
  end;
  var Rule: TIndexRule:= TIndexRuleFile.Read(pArgs.Path);
  if Rule.Problem = '' then Rule.Problem:= TIndexRuleSet.Conflict(Rule, RulesFolder(pArgs));
  var Runner: TIndexRuleRunner:= TIndexRuleRunner.Create(Db);
  try
    var Ran: TIndexRuleResult:= Runner.Run(Rule, TIndexRuleFile.MAX_TIMEOUT_MS);
    if pArgs.AsJson or SameText(pArgs.Format, 'json') then PrintCheckJson(Rule, Db, Ran)
    else PrintCheckText(Rule, Ran);
    Result:= EXIT_OF[Ran.Status];
  finally
    Runner.Free;
  end;
end;

initialization

finalization
  GRun.Free;

end.