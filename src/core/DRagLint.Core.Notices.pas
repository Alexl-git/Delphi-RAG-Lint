unit DRagLint.Core.Notices;

/// <summary>2.4 META24: the registry of the engine's run notices. A notice says something about the RUN (a rule skipped for
/// time, a vendor folder left out, the call-edge census, a library or sibling index that was not read), never about the
/// code, so it is not a finding: lint / lint-all keep it out of the findings array and out of the exit code, the summary
/// count and the baseline, and report it through --notices-file, one stderr line and, for SARIF, toolExecutionNotifications.
/// The ids below are the one list every consumer asks instead of keeping its own partial skip list.</summary>

interface

uses
  System.JSON, System.Generics.Collections, DRagLint.Core.Model;

const
  /// <summary>The "kind" member every notice row carries in the notices file; a finding row never has one.</summary>
  NOTICE_KIND = 'notice';
  /// <summary>Per-file note of a rule skipped for the per-rule time budget (the one notice that is made as a finding).</summary>
  NOTICE_RULE_SKIPPED_BUDGET = 'rule-skipped-budget';
  /// <summary>Vendor / third-party folders the own-code filter left out.</summary>
  NOTICE_THIRD_PARTY_SKIPPED = 'third-party-skipped';
  /// <summary>The own-roots configuration could not be read.</summary>
  NOTICE_OWN_ROOTS_MALFORMED = 'own-roots-malformed';
  /// <summary>The call-edge census of the run (2.2 LSPLINT guard 1).</summary>
  NOTICE_LINT_EDGES = 'lint-edges';
  /// <summary>Platform-library rules did not run.</summary>
  NOTICE_LIBRARY_RULES_NOT_RUN = 'library-rules-not-run';
  /// <summary>Checks on a shared unit were withheld because the sibling index is not current.</summary>
  NOTICE_SHARED_WITHHELD = 'shared-unit-checks-withheld';
  /// <summary>Which indexes of other projects judged shared units, and which were left out (2.9).</summary>
  NOTICE_OTHER_INDEXES = 'other-project-indexes';
  /// <summary>A project index was stale when lint / lint-all started; says whether it was refreshed first (2.4 STALEREIDX24).</summary>
  NOTICE_STALE_INDEX = 'stale-index';
  /// <summary>The rules that start at a program file did not run: the index holds no .dpr (2.5 DPRLESSRULES25).</summary>
  NOTICE_PROGRAM_FILE_RULES_NOT_RUN = 'program-file-rules-not-run';
  /// <summary>Indexed files that are gone from disk were not linted (2.5 STALEDBNOTICE25).</summary>
  NOTICE_MISSING_INDEXED_FILES = 'missing-indexed-files';
  /// <summary>Files that exist but could not be opened (locked, no access) were not linted (2.6 LOCKENABLE26).</summary>
  NOTICE_UNREADABLE_FILES = 'unreadable-files';
  /// <summary>A rule raised an exception; its findings are missing, all other rules reported (2.7).</summary>
  NOTICE_RULE_SKIPPED_ERROR = 'rule-skipped-error';
  /// <summary>Where the time of a lint-all run went; only with --timings (2.9).</summary>
  NOTICE_LINT_TIMINGS = 'lint-timings';
  /// <summary>Member (true) of a notice row that says findings are missing (2.8); in SARIF a property of the invocation.</summary>
  NOTICE_INCOMPLETE_MEMBER = 'incomplete';
  /// <summary>A rule of your own (*.dlrule.json) gave no findings: a broken file, a refused or wrong query, the time limit.</summary>
  NOTICE_INDEX_RULE_FAILED = 'index-rule-failed';
  /// <summary>A rule of your own was not run because the index lacks what it needs, or not all its rows are reported.</summary>
  NOTICE_INDEX_RULE_LIMITED = 'index-rule-limited';
  /// <summary>The project has rules of its own and the user has not allowed them on this machine, so they did not run.</summary>
  NOTICE_INDEX_RULES_NOT_ALLOWED = 'index-rules-not-allowed';
  /// <summary>A rule of the project is an unchanged copy of an older sample of drag-lint; it ran with the old query (2.20).</summary>
  NOTICE_INDEX_RULE_OLD_COPY = 'index-rule-old-copy';
  /// <summary>The editor shows the findings of the quick check only: the full check of the file did not answer (2.10).</summary>
  NOTICE_FULL_CHECK_MISSING = 'full-check-missing';
  /// <summary>A stand-down request stopped the lint-all part way; findings are missing (2.15).</summary>
  NOTICE_RUN_STOPPED = 'run-stopped';

/// <summary>Is this rule id a run notice rather than a finding rule?</summary>
/// <param name="pRuleId">The "rule" member of a finding or note row; matched case-insensitively.</param>
/// <returns>True for the notice ids above; False for every other id, including ''.</returns>
function IsNoticeRule(const pRuleId: string): Boolean;

/// <summary>Splits notice findings (made by the rule frame, today only rule-skipped-budget) off a findings array.</summary>
/// <param name="pFindings">The run's findings.</param>
/// <param name="pNotices">Receives the findings whose rule is a notice rule, order kept.</param>
/// <returns>The findings that are not notices, order kept.</returns>
function PartitionNotices(const pFindings: TArray<TLintFinding>; out pNotices: TArray<TLintFinding>): TArray<TLintFinding>;

/// <summary>The notices-file row of a notice finding: the finding row shape plus "kind":"notice".</summary>
/// <param name="pFinding">The finding to render; a notice-rule finding (its rule is a notice rule).</param>
/// <returns>A new TJSONObject; the caller owns it.</returns>
function NoticeRowOfFinding(const pFinding: TLintFinding): TJSONObject;

/// <summary>Adds "kind":"notice" to a note row that does not carry it yet.</summary>
/// <param name="pRow">The row; nil is ignored.</param>
procedure MarkNoticeRow(const pRow: TJSONObject);

/// <summary>The one stderr line that names the notices of a run.</summary>
/// <param name="pRows">The notice rows (each has a "rule").</param>
/// <returns>'notices: N (rule-skipped-budget x2, lint-edges) -- see --notices-file', or '' when pRows is empty.</returns>
function NoticesSummaryLine(const pRows: TObjectList<TJSONObject>): string;

/// <summary>Adds each notice to a SARIF document as runs[0].invocations[0].toolExecutionNotifications[] (level note,
/// descriptor.id = the rule, message.text = the row's message). A row with incomplete adds properties.incomplete to the
/// invocation (2.8).</summary>
/// <param name="pSarif">The SARIF document text.</param>
/// <param name="pRows">The notice rows; empty returns pSarif untouched.</param>
/// <returns>The document with the notifications; pSarif itself when it does not parse as a SARIF run.</returns>
function SarifWithNotifications(const pSarif: string; const pRows: TObjectList<TJSONObject>): string;
implementation

uses
  DRagLint.Core.JsonFile, { JsonDocText }
  System.SysUtils, System.StrUtils;

function IsNoticeRule(const pRuleId: string): Boolean;
begin
  Result:= IndexText(pRuleId, [NOTICE_RULE_SKIPPED_BUDGET, NOTICE_THIRD_PARTY_SKIPPED, NOTICE_OWN_ROOTS_MALFORMED, NOTICE_LINT_EDGES,
    NOTICE_LIBRARY_RULES_NOT_RUN, NOTICE_SHARED_WITHHELD, NOTICE_OTHER_INDEXES, NOTICE_STALE_INDEX, NOTICE_PROGRAM_FILE_RULES_NOT_RUN,
    NOTICE_MISSING_INDEXED_FILES, NOTICE_UNREADABLE_FILES, NOTICE_RULE_SKIPPED_ERROR, NOTICE_INDEX_RULE_FAILED, NOTICE_INDEX_RULE_LIMITED,
    NOTICE_INDEX_RULES_NOT_ALLOWED, NOTICE_INDEX_RULE_OLD_COPY, NOTICE_FULL_CHECK_MISSING, NOTICE_LINT_TIMINGS, NOTICE_RUN_STOPPED]) >= 0;
end;

function PartitionNotices(const pFindings: TArray<TLintFinding>; out pNotices: TArray<TLintFinding>): TArray<TLintFinding>;
begin
  pNotices:= nil;
  Result:= nil;
  for var F: TLintFinding in pFindings do
    if IsNoticeRule(F.RuleId) then pNotices:= pNotices + [F]
    else Result:= Result + [F];
end;

function NoticeRowOfFinding(const pFinding: TLintFinding): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('rule', pFinding.RuleId);
  Result.AddPair('severity', pFinding.Severity);
  Result.AddPair('file_path', pFinding.FilePath);
  Result.AddPair('start_line', TJSONNumber.Create(pFinding.StartLine));
  Result.AddPair('start_col', TJSONNumber.Create(pFinding.StartCol));
  Result.AddPair('end_line', TJSONNumber.Create(pFinding.EndLine));
  Result.AddPair('end_col', TJSONNumber.Create(pFinding.EndCol));
  Result.AddPair('message', pFinding.Message);
  Result.AddPair('kind', NOTICE_KIND);
end;

procedure MarkNoticeRow(const pRow: TJSONObject);
begin
  if (pRow <> nil) and (pRow.GetValue('kind') = nil) then pRow.AddPair('kind', NOTICE_KIND);
end;

function NoticesSummaryLine(const pRows: TObjectList<TJSONObject>): string;
begin
  Result:= '';
  if pRows.Count = 0 then Exit;
  var Names: TList<string>:= TList<string>.Create;
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var Row: TJSONObject in pRows do
    begin
      var Rule: string:= Row.GetValue<string>('rule', '');
      var N: Integer;
      if Counts.TryGetValue(Rule, N) then Counts[Rule]:= N + 1
      else
      begin
        Names.Add(Rule);
        Counts.Add(Rule, 1);
      end;
    end;
    var Parts: string:= '';
    for var Rule: string in Names do
    begin
      if Parts <> '' then Parts:= Parts + ', ';  // dl:ok concat-in-loop@3726 -- REVIEWED 2026-12-23 SELFLZ24: joins the distinct rule names of one notice line (a handful of short names); a TStringBuilder adds no clarity at this size
      Parts:= Parts + Rule;  // dl:ok concat-in-loop@e00d -- REVIEWED 2026-12-23 SELFLZ24: joins the distinct rule names of one notice line (a handful of short names); a TStringBuilder adds no clarity at this size
      if Counts[Rule] > 1 then Parts:= Parts + ' x' + IntToStr(Counts[Rule]);  // dl:ok concat-in-loop@6c2e -- REVIEWED 2026-12-23 SELFLZ24: joins the distinct rule names of one notice line (a handful of short names); a TStringBuilder adds no clarity at this size
    end;
    Result:= Format('notices: %d (%s) -- see --notices-file', [pRows.Count, Parts]);
  finally
    Counts.Free;
    Names.Free;
  end;
end;

function SarifWithNotifications(const pSarif: string; const pRows: TObjectList<TJSONObject>): string;
begin
  Result:= pSarif;
  if pRows.Count = 0 then Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pSarif);
  try
    var Runs: TJSONArray:= nil;
    if (Doc is TJSONObject) and (TJSONObject(Doc).GetValue('runs') is TJSONArray) then Runs:= TJSONArray(TJSONObject(Doc).GetValue('runs'));
    if (Runs = nil) or (Runs.Count = 0) or (Runs[0] is not TJSONObject) then Exit;
    var Run: TJSONObject:= TJSONObject(Runs[0]);
    var Invs: TJSONArray:= TJSONArray.Create;
    var Inv: TJSONObject:= TJSONObject.Create;
    var Notes: TJSONArray:= TJSONArray.Create;
    var Incomplete: Boolean:= False;
    for var Row: TJSONObject in pRows do
    begin
      if Row.GetValue<Boolean>(NOTICE_INCOMPLETE_MEMBER, False) then Incomplete:= True;
      var Note: TJSONObject:= TJSONObject.Create;
      Note.AddPair('level', 'note');
      var Desc: TJSONObject:= TJSONObject.Create;
      Desc.AddPair('id', Row.GetValue<string>('rule', ''));
      Note.AddPair('descriptor', Desc);
      var Msg: TJSONObject:= TJSONObject.Create;
      Msg.AddPair('text', Row.GetValue<string>('message', ''));
      Note.AddPair('message', Msg);
      Notes.AddElement(Note);
    end;
    Inv.AddPair('executionSuccessful', TJSONTrue.Create);
    Inv.AddPair('toolExecutionNotifications', Notes);
    if Incomplete then
    begin
      var Bag: TJSONObject:= TJSONObject.Create;
      Bag.AddPair(NOTICE_INCOMPLETE_MEMBER, TJSONBool.Create(True));
      Inv.AddPair('properties', Bag);
    end;
    Invs.AddElement(Inv);
    var Old: TJSONPair:= Run.RemovePair('invocations');
    Old.Free;
    Run.AddPair('invocations', Invs);
    Result:= JsonDocText(TJSONObject(Doc));
  finally
    Doc.Free;
  end;
end;
end.
