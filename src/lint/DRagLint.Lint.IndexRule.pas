unit DRagLint.Lint.IndexRule;

/// <summary>The rules of your own that ask the index: which there are, and their findings in one run.</summary>
/// <remarks>A rule is a file *.dlrule.json (DRagLint.Lint.IndexRuleFile). They are read from the folder _D-RAG\rules of the
/// project and from the rules folder of the run (--rules-dir, else the one beside the engine). A rule of the project replaces
/// one of the rules folder with the same id, so a sample is changed by copying it. An id that drag-lint uses itself is refused.
/// A rule of a project runs only when the user has allowed it as it is now (DRagLint.Lint.IndexRuleTrust); until then it is listed,
/// it replaces nothing, and a run that wants it says that it did not run.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Lint.IndexRuleFile,
  DRagLint.Lint.IndexRuleRun;

type
  /// <summary>The rules on the index that the present command or request knows.</summary>
  /// <remarks>Thread-safe: UseFolders replaces the whole list.</remarks>
  TIndexRuleSet = class
  public
    /// <summary>The rules folder of the project an index belongs to.</summary>
    /// <param name="pDbPath">The index; '' when it is not known yet. Only one in a folder _D-RAG has project rules beside it.</param>
    /// <param name="pProjectFile">The .dproj, asked when pDbPath gives no folder; '' = none.</param>
    /// <param name="pSourceFile">A source file, asked last: the nearest folder above it with a _D-RAG\rules; '' = none.</param>
    /// <returns>The folder; '' when there is none.</returns>
    class function ProjectFolder(const pDbPath, pProjectFile, pSourceFile: string): string; static;
    /// <summary>Reads the rules of two folders and puts them into the catalog.</summary>
    /// <param name="pProjectFolder">The rules of the project; '' = none. Naming the same folder as pRulesFolder allows it.</param>
    /// <param name="pRulesFolder">The rules folder of the run.</param>
    class procedure UseFolders(const pProjectFolder, pRulesFolder: string); static;
    /// <summary>The rules of the last UseFolders that may run, broken ones included.</summary>
    /// <returns>Those of the project first.</returns>
    class function All: TArray<TIndexRule>; static;
    /// <summary>The rules of the project of the last UseFolders that the user has not allowed as they are now.</summary>
    /// <returns>New and changed ones, or all when the user has allowed none.</returns>
    class function NotAllowed: TArray<TIndexRule>; static;
    /// <summary>Why a rule cannot be used although its file is in order.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pRulesFolder">The rules folder of the run.</param>
    /// <returns>A sentence when drag-lint has a rule with this id; else ''.</returns>
    class function Conflict(const pRule: TIndexRule; const pRulesFolder: string): string; static;
  end;

  /// <summary>The rules on the index in one run on one index. Each rule runs at most once; not thread-safe.</summary>
  TIndexRuleRun = class
  strict private
    FRunner  : TIndexRuleRunner;
    FBudgetMs: Integer;
    FWallTime: Boolean;
    FAnswers : TDictionary<string, TArray<TLintFinding>>; { rule file -> its findings }
    FJudged  : TDictionary<string, Boolean>;              { ids whose findings are complete }
    function Answer(const pRule: TIndexRule): TArray<TLintFinding>;
    class procedure SayNotAllowed(const pWanted: TFunc<string, Boolean>); static;
  public
    /// <summary>Prepares the run.</summary>
    /// <param name="pDbPath">The index.</param>
    /// <param name="pBudgetMs">The time for all rules together.</param>
    /// <param name="pWallTime">False: processor time. True: wall time, for an editor that waits.</param>
    constructor Create(const pDbPath: string; pBudgetMs: Integer; pWallTime: Boolean = False);
    destructor Destroy; override;
    /// <summary>The findings of the rules the run wants.</summary>
    /// <param name="pWanted">Asked with the id of each rule.</param>
    /// <param name="pFile">Only findings of this file; '' = all.</param>
    /// <returns>The findings. What a rule could not answer is recorded as a notice (NoteRuleNotice).</returns>
    /// <exception cref="Exception">The index itself cannot be read.</exception>
    function Findings(const pWanted: TFunc<string, Boolean>; const pFile: string): TArray<TLintFinding>;
    /// <summary>The rules that have not answered in full, so a review marker for them cannot be called unused.</summary>
    /// <returns>Lower-case ids of TIndexRuleSet.All and NotAllowed.</returns>
    function NotJudged: TArray<string>;
  end;

implementation

uses
  System.IOUtils,
  System.SyncObjs,
  System.Diagnostics,
  DRagLint.Core.LintBudget,  // dl:unit DRagLint.Core.LintBudget accepted -- the names of these constants belong to that unit
  DRagLint.Core.Notices,
  DRagLint.Lint.IndexRuleTrust,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Lint.RuleGuard;

const
  INDEX_FOLDER = '_D-RAG';
  RULES_FOLDER = 'rules';
  WALK_UP      = 12; { folders above a source file }

var
  GLock : TCriticalSection;
  GRules: TArray<TIndexRule>;
  GNotAllowed: TArray<TIndexRule>;
  GSomeAllowed: Boolean; { the user has allowed other rules of that folder, or other versions of these }

{ A broken file without a usable id is known by its file name, which is no rule id. }
function HasRuleId(const pRule: TIndexRule): Boolean;
begin
  Result:= not pRule.Id.Contains('.');
end;

class function TIndexRuleSet.ProjectFolder(const pDbPath, pProjectFile, pSourceFile: string): string;

  function RulesBeside(const pFolder: string): string;
  begin
    Result:= TPath.Combine(TPath.Combine(pFolder, INDEX_FOLDER), RULES_FOLDER);
    if not TDirectory.Exists(Result) then Result:= '';
  end;

begin
  Result:= '';
  if pDbPath <> '' then
  begin
    var Folder: string:= ExtractFileDir(ExpandFileName(pDbPath));
    if SameText(ExtractFileName(Folder), INDEX_FOLDER) then Exit(RulesBeside(ExtractFileDir(Folder)));
  end;
  if pProjectFile <> '' then Exit(RulesBeside(ExtractFileDir(ExpandFileName(pProjectFile))));
  if (pDbPath <> '') or (pSourceFile = '') then Exit;
  var Above: string:= ExpandFileName(pSourceFile);
  for var I: Integer:= 1 to WALK_UP do
  begin
    var Parent: string:= ExtractFileDir(Above);
    if (Parent = '') or SameText(Parent, Above) then Exit;
    Above:= Parent;
    Result:= RulesBeside(Above);
    if Result <> '' then Exit;
  end;
end;

class function TIndexRuleSet.Conflict(const pRule: TIndexRule; const pRulesFolder: string): string;
begin
  Result:= if HasRuleId(pRule) and IsShippedRule(pRule.Id, pRulesFolder)
    then Format('the id "%s" belongs to a rule of drag-lint; choose another one', [pRule.Id]) else '';
end;

class procedure TIndexRuleSet.UseFolders(const pProjectFolder, pRulesFolder: string);
begin
  var Rules: TArray<TIndexRule>:= nil;
  var Blocked: TArray<TIndexRule>:= nil;
  var Answer: TIndexRuleAnswer:= TIndexRuleTrust.AnswerFor(pProjectFolder);
  var Rows: TArray<TRuleInfo>:= nil;
  var Known: TDictionary<string, string>:= TDictionary<string, string>.Create; { id -> its folder }
  try
    var Mine: TArray<TIndexRule>:= nil;
    var IsOneFolder: Boolean:= SameText(pProjectFolder, pRulesFolder);
    for var Rule: TIndexRule in TIndexRuleFile.ReadFolder(pProjectFolder) do
      if IsOneFolder or Answer.Covers(Rule) then Mine:= Mine + [Rule] else Blocked:= Blocked + [Rule];
    var MayRun: TArray<TIndexRule>:= Mine;
    if not IsOneFolder then MayRun:= MayRun + TIndexRuleFile.ReadFolder(pRulesFolder);
    var Loaded: TArray<TIndexRule>:= MayRun + Blocked; { what may not run comes last: it replaces no other rule }
    for var I: Integer:= 0 to High(Loaded) do
    begin
      var Rule: TIndexRule:= Loaded[I];
      var IsBlocked: Boolean:= I >= Length(MayRun);
      var Folder: string:= ExtractFileDir(Rule.FileName);
      var FirstFolder: string;
      var Why: string:= Conflict(Rule, pRulesFolder);
      if (Why = '') and Known.TryGetValue(Rule.Id, FirstFolder) then
      begin
        if not SameText(FirstFolder, Folder) then Continue; { the rule of the project replaces this one }
        Why:= Format('the id "%s" is used by another rule of this folder', [Rule.Id]);
      end;
      if Why <> '' then
      begin
        Rule.Problem:= Why;
        Rule.Id:= ExtractFileName(Rule.FileName); { must not answer for the other rule }
      end;
      if not IsBlocked then Rules:= Rules + [Rule];
      if not HasRuleId(Rule) then Continue;
      Known.Add(Rule.Id, Folder);
      var Row: TRuleInfo:= Default(TRuleInfo);
      Row.Id:= Rule.Id;
      Row.Category:= Rule.Category;
      Row.Title:= if Rule.Title <> '' then Rule.Title else Rule.Problem;
      Row.DefaultSeverity:= Rule.Severity;
      Row.Source:= INDEX_RULE_SOURCE;
      Row.DefaultEnabled:= Rule.Enabled;
      Rows:= Rows + [Row];
    end;
  finally
    Known.Free;
  end;
  SetIndexRules(Rows);
  GLock.Enter;
  try
    GRules:= Rules;
    GNotAllowed:= Blocked;
    GSomeAllowed:= Answer.Digests <> nil;
  finally
    GLock.Leave;
  end;
end;

class function TIndexRuleSet.All: TArray<TIndexRule>;
begin
  GLock.Enter;
  try
    Result:= GRules;
  finally
    GLock.Leave;
  end;
end;

class function TIndexRuleSet.NotAllowed: TArray<TIndexRule>;
begin
  GLock.Enter;
  try
    Result:= GNotAllowed;
  finally
    GLock.Leave;
  end;
end;

{ A broken file has no id a configuration could name, so what it says about itself counts. }
function IsWanted(const pRule: TIndexRule; const pWanted: TFunc<string, Boolean>): Boolean;
begin
  Result:= if HasRuleId(pRule) then pWanted(pRule.Id) else pRule.Enabled and pWanted(pRule.Id);
end;

constructor TIndexRuleRun.Create(const pDbPath: string; pBudgetMs: Integer; pWallTime: Boolean);
begin
  inherited Create;
  FBudgetMs:= pBudgetMs;
  FWallTime:= pWallTime;
  FRunner := TIndexRuleRunner.Create(pDbPath, pWallTime);
  FAnswers:= TDictionary<string, TArray<TLintFinding>>.Create;
  FJudged := TDictionary<string, Boolean>.Create;
end;

destructor TIndexRuleRun.Destroy;
begin
  FJudged.Free;
  FAnswers.Free;
  FRunner.Free;
  inherited;
end;

function TIndexRuleRun.Answer(const pRule: TIndexRule): TArray<TLintFinding>;
begin
  if FAnswers.TryGetValue(pRule.FileName, Result) then Exit;
  var Clock: TStopwatch:= TStopwatch.StartNew;
  var Cpu: Int64:= ThreadCpuTicks;
  var Ran: TIndexRuleResult:= FRunner.Run(pRule, FBudgetMs);
  Dec(FBudgetMs, if FWallTime then Integer(Clock.ElapsedMilliseconds) else Integer((ThreadCpuTicks - Cpu) div CPU_TICKS_PER_MS));
  if Ran.Status = irsOk then FJudged.AddOrSetValue(LowerCase(pRule.Id), True)
  else
    NoteRuleNotice(if Ran.Status = irsFailed then NOTICE_INDEX_RULE_FAILED else NOTICE_INDEX_RULE_LIMITED, pRule.Id, pRule.FileName,
      Format('rule %s (%s): %s', [pRule.Id, ExtractFileName(pRule.FileName), Ran.Reason]), {AHarmless=}Ran.Status <> irsFailed);
  var Old: string:= TIndexRuleFile.OldCopyNote(pRule);
  if Old <> '' then NoteRuleNotice(NOTICE_INDEX_RULE_OLD_COPY, '', pRule.FileName, Old, {AHarmless=}True);
  Result:= Ran.Findings;
  FAnswers.Add(pRule.FileName, Result);
end;

{ One sentence for the folder, not one per rule. }
class procedure TIndexRuleRun.SayNotAllowed(const pWanted: TFunc<string, Boolean>);
begin
  var Blocked: TArray<TIndexRule>:= TIndexRuleSet.NotAllowed;
  var Ids: TArray<string>:= nil;
  for var Rule: TIndexRule in Blocked do
    if IsWanted(Rule, pWanted) then Ids:= Ids + [Rule.Id];
  if Length(Ids) = 0 then Exit;
  var Folder: string:= ExtractFileDir(Blocked[0].FileName);
  NoteRuleNotice(NOTICE_INDEX_RULES_NOT_ALLOWED, Ids[0], Blocked[0].FileName,
    if GSomeAllowed then Format('%d rule(s) of the project did not run, because they are new or changed since you allowed the others: %s. Read the files in %s, then allow them: drag-lint rule-allow "%s"',
      [Length(Ids), string.Join(', ', Ids), Folder, Folder])
    else Format('%d rule(s) that came with the project did not run: %s is not allowed on this machine. Read the files, then allow them: drag-lint rule-allow "%s"',
      [Length(Ids), Folder, Folder]), {AHarmless=}False);
end;

function TIndexRuleRun.Findings(const pWanted: TFunc<string, Boolean>; const pFile: string): TArray<TLintFinding>;
begin
  Result:= nil;
  SayNotAllowed(pWanted);
  for var Rule: TIndexRule in TIndexRuleSet.All do
  begin
    if not IsWanted(Rule, pWanted) then Continue;
    if pFile = '' then Result:= Result + Answer(Rule)
    else
      for var Finding: TLintFinding in Answer(Rule) do
        if SameText(Finding.FilePath, pFile) then Result:= Result + [Finding];
  end;
end;

function TIndexRuleRun.NotJudged: TArray<string>;
begin
  Result:= nil;
  for var Rule: TIndexRule in TIndexRuleSet.All + TIndexRuleSet.NotAllowed do
    if not FJudged.ContainsKey(LowerCase(Rule.Id)) then Result:= Result + [LowerCase(Rule.Id)];
end;

initialization
  GLock:= TCriticalSection.Create;

finalization
  GLock.Free;

end.
