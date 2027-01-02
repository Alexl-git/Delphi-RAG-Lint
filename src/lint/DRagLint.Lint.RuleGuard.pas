unit DRagLint.Lint.RuleGuard;

/// <summary>2.7: a rule that raises costs only its own findings. TRuleGuard makes one try / except serve every rule call of a
/// pass: the gates in front of the calls are counted, the gate behind which an exception came is closed, and the pass runs
/// again with only the gates after it. What was skipped is named on stderr at once and kept for the document and the exit code.
/// An error that is no fault of the rule (out of memory, a damaged index, a cancelled run, an unreadable file or setting)
/// passes through unchanged.</summary>

interface

uses
  System.JSON,
  System.SysUtils,
  DRagLint.Core.LintBudget,
  DRagLint.Core.Model;

type
  /// <summary>One rule, or the smallest group that runs together, that raised.</summary>
  TRuleSkip = record
    /// <summary>The rules whose findings are missing.</summary>
    RuleIds: TArray<string>;
    /// <summary>The source file; '' when the rule looks at the whole project.</summary>
    FilePath: string;
    /// <summary>The exception as '(class: message)', one line.</summary>
    Reason: string;
    /// <summary>2.8: the rules did not fail but ran over their time budget; Reason is then the whole sentence.</summary>
    OverBudget: Boolean;
    /// <summary>The notice id of the row; '' = rule-skipped-error.</summary>
    Notice: string;
    /// <summary>The whole sentence when Notice is set.</summary>
    Sentence: string;
    /// <summary>True when the rule answered or was left out on purpose: said, but the run counts as complete.</summary>
    Harmless: Boolean;
    /// <summary>The sentence for the user.</summary>
    /// <returns>'rule X: skipped for uX.pas (EClass: message)'; a group starts with 'rules a, b'. With OverBudget: Reason; with Notice: Sentence.</returns>
    function Text: string;
    /// <summary>The notice id of the skip.</summary>
    /// <returns>Notice when it is set, rule-skipped-budget with OverBudget, else rule-skipped-error.</returns>
    function NoticeId: string;
    /// <summary>The severity of the notice.</summary>
    /// <returns>'info' with OverBudget or Harmless, else 'warning'.</returns>
    function Severity: string;
  end;

  /// <summary>Runs the rule calls of one pass so that the one that raises is left out and the others still answer.</summary>
  /// <remarks>Use:
  /// <code>
  /// var Guard: TRuleGuard:= TRuleGuard.Start(FileName);
  /// while Guard.NextPass do
  ///   try
  ///     if Guard.Open(['rule-a'], Wanted('rule-a')) then Findings.AddRange(RuleA);
  ///     if Guard.Open(['rule-b'], Wanted('rule-b')) then Findings.AddRange(RuleB);
  ///   except
  ///     on E: Exception do Guard.Failed(E);
  ///   end;
  /// </code>
  /// The gates must be asked in the same order in each pass, and what stands outside a gate must bear being run twice. A pass
  /// without an exception runs once; the cost is one counter and one array copy per gate. Not thread-safe; one per pass.</remarks>
  TRuleGuard = record
  strict private
    FFile  : string;
    FRules : TArray<string>; { of the last gate that opened }
    FAsked : Integer;        { gates asked in this pass }
    FOpened: Integer;        { the last one that opened; 0 = none }
    FDone  : Integer;        { gates up to here are closed }
    FAgain : Boolean;
    FAny   : Boolean;        { a gate opened in any pass }
    FBefore: TRuleWatchMark; { what the watch saw before Start }
    function IsLeftOut(const ARules: array of string): Boolean;
  public
    /// <summary>A guard for one pass.</summary>
    /// <param name="AFile">The source file the rules look at; '' for the whole project.</param>
    /// <returns>The guard, ready for the first NextPass.</returns>
    class function Start(const AFile: string): TRuleGuard; static;
    /// <summary>Begins a pass.</summary>
    /// <returns>True the first time and after each Failed; False when the last pass ended without an exception.</returns>
    function NextPass: Boolean;
    /// <summary>The gate in front of one rule call.</summary>
    /// <param name="ARules">The rules the call computes; they are named when it raises.</param>
    /// <param name="AWanted">Whether the run wants the call at all.</param>
    /// <param name="ASelfGuarded">True for a call that leaves out its own failing rules; the test seam then waits for the inner gate.</param>
    /// <returns>AWanted, but False for a call that has been made in an earlier pass.</returns>
    function Open(const ARules: array of string; AWanted: Boolean; ASelfGuarded: Boolean = False): Boolean;
    /// <summary>Did any gate open since Start?</summary>
    /// <returns>False when the run wants none of the calls behind this guard. The gates of a run answer alike for every
    /// file, so False for one file means that no file needs this pass.</returns>
    function AnyOpened: Boolean;
    /// <summary>Records the rules of the last open gate as skipped; the next pass goes on behind it.</summary>
    /// <param name="AError">The exception being handled.</param>
    /// <exception cref="Exception">AError itself, when it must pass (see MustPass) or came before any gate opened.</exception>
    procedure Failed(AError: Exception);
    /// <summary>One rule call with the same protection, for a place that has only one.</summary>
    /// <param name="ARules">The rules the call computes.</param>
    /// <param name="AFile">The source file; '' for the whole project.</param>
    /// <param name="ACall">The call.</param>
    /// <returns>The findings; nil when the call raised (the skip is recorded).</returns>
    class function Call(const ARules: array of string; const AFile: string; const ACall: TFunc<TArray<TLintFinding>>): TArray<TLintFinding>; static;
    /// <summary>Is this error no fault of the rule, so that it must end the run (or the file) as it always did?</summary>
    /// <param name="AError">The exception.</param>
    /// <param name="AFile">The source file being checked.</param>
    /// <returns>True for: Ctrl+C and a cancelled run (EAbort), an index that is too old, damaged,
    /// locked or unreadable, a settings file that cannot be read, and AFile itself when it cannot be read.</returns>
    /// <remarks>2.20: not for a lack of memory. What the rule had taken is free again behind the handler, so the other rules can go on; the command
    /// line still ends with exit code 3 (DRagLint.CLI.MemoryWatch). 2.15: never for a stack overflow. It costs the rule on this file; whoever asks here inside an except block calls MendStack behind it.</remarks>
    class function MustPass(const AError: Exception; const AFile: string): Boolean; static;
    /// <summary>2.15: makes the stack of the calling thread usable again after a stack overflow that MustPass has seen.</summary>
    /// <remarks>Call it behind the except block, never in it: a handler of a 32-bit program runs on top of the full stack, where the guard page cannot
    /// be set, and the next overflow without that page ends the process. Costs nothing when no stack overflowed. When the page cannot be set even
    /// here, a watched run is done again without the rule on this file (RuleWatchGiveUp); a run nobody watches goes on without the page.
    /// NextPass, Start and Call do it themselves.</remarks>
    class procedure MendStack; static;
    /// <summary>Test seam: raises when the environment variable DRAGLINT_TEST_FAULT names one of the rules.</summary>
    /// <param name="ARules">The rules of a call that is about to be made.</param>
    /// <remarks>The variable is a comma list of rule ids, read when the program starts; 'id/EOutOfMemory' (or EAbort, ESettingsUnreadable, ESourceUnreadable,
    /// EFDDBEngineException, SQLITE_NOMEM) chooses the class, else EInvalidOpException. EStackOverflow is a real one with large frames; EStackOverflow.Small has the frames
    /// of a rule, about 2 KB (minutes in an engine with EurekaLog); EStackOverflow.Lost has a guard page that cannot be set again.</remarks>
    class procedure TestFault(const ARules: array of string); static;
  end;

/// <summary>Records rules as skipped and names them on stderr. For code that has its own try / except.</summary>
/// <param name="ARules">The rules whose findings are missing.</param>
/// <param name="AFile">The source file; '' for the whole project.</param>
/// <param name="AError">The exception being handled.</param>
/// <exception cref="Exception">AError itself when TRuleGuard.MustPass is True for it.</exception>
/// <remarks>Call it only from inside the except block. Thread-safe. The same skip is recorded once.</remarks>
procedure NoteRuleSkipped(const ARules: array of string; const AFile: string; AError: Exception);

/// <summary>2.8: records rules that ran over their time budget on a file: the run is then incomplete, like after a failed rule.</summary>
/// <param name="ARules">The rules (or lane keys) whose findings are missing.</param>
/// <param name="AFile">The source file.</param>
/// <param name="AMessage">The sentence for the user.</param>
/// <remarks>Thread-safe. One entry per file: a second pass over the file adds only rules that are not in it yet. Writes nothing;
/// the command names the rules on stderr when it ends.</remarks>
procedure NoteRulesOverBudget(const ARules: TArray<string>; const AFile, AMessage: string);

/// <summary>2.8: gives the skips of a snapshot file the path of the file it stands in for.</summary>
/// <param name="AFrom">The path that was analysed.</param>
/// <param name="ATo">The path the user knows.</param>
procedure RenameSkippedFile(const AFrom, ATo: string);

/// <summary>Records what the run must say about one rule under a notice id of its own, and writes it to stderr.</summary>
/// <param name="ANotice">The notice id, one of DRagLint.Core.Notices.</param>
/// <param name="ARule">The rule; '' when it ran and nothing of it is missing.</param>
/// <param name="AFile">The file the sentence is about.</param>
/// <param name="ASentence">The sentence, one line.</param>
/// <param name="AHarmless">False: findings are missing, so the run ends with exit code 2 instead of 0.</param>
/// <remarks>Thread-safe. The same sentence is recorded once.</remarks>
procedure NoteRuleNotice(const ANotice, ARule, AFile, ASentence: string; AHarmless: Boolean);

/// <summary>Did a rule fail or run over its time since the last ForgetRuleSkips, so that findings are missing?</summary>
/// <returns>True for at least one skip that is not Harmless; a rule that ran over its time counts.</returns>
function RuleFailed: Boolean;

/// <summary>What was skipped since the last ForgetRuleSkips.</summary>
/// <returns>In the order it happened; empty when every rule ran.</returns>
function RuleSkips: TArray<TRuleSkip>;

/// <summary>Takes over a skip of a scan process of lint-all --jobs, whose stderr has named it already.</summary>
/// <param name="ASkip">The skip.</param>
/// <remarks>Thread-safe. The same skip is recorded once.</remarks>
procedure AddRuleSkip(const ASkip: TRuleSkip);

/// <summary>Starts a new list: at the start of a command, and in a server for each answer.</summary>
procedure ForgetRuleSkips;

/// <summary>One notice row (rule rule-skipped-error or rule-skipped-budget) per skip, for the JSON document.</summary>
/// <returns>New objects the caller owns: the members of a finding row, plus skipped_rules, an array with every rule id, and
/// incomplete: true unless the skip is Harmless.</returns>
function RuleSkipRows: TArray<TJSONObject>;

/// <summary>The skips as notice findings (rule rule-skipped-error or rule-skipped-budget, line 1), for a server whose answer is a list of findings.</summary>
/// <returns>One per skip; empty when every rule ran.</returns>
function RuleSkipFindings: TArray<TLintFinding>;

/// <summary>The end of every count line (lint, lint-all, lint-project, the MCP tool lint): which rules did not run, and where.</summary>
/// <returns>' -- incomplete: 7 rule(s) failed on 1 file(s): a (u1.pas), b (u1.pas) and 5 more; 1 rule(s) not finished in time on 2 file(s): c (u1.pas, u2.pas)',
/// or '' when every rule ran.</returns>
/// <remarks>2.10: until 2.9 lint-all counted failed calls without a name, and lint said only "0 finding(s)".</remarks>
function RuleSkipSummarySuffix: string;
/// <summary>For stderr: the rules that ran over their time budget, or never ended, and the files.</summary>
/// <returns>'rule budget: N skip(s) on M file(s): a (1 file: u1.pas), b (2 files: u1.pas, u2.pas)', sorted by rule, or '' when none did.</returns>
function RuleTimeSummaryLine: string;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.StrUtils,
  System.SyncObjs,
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Stan.Error,
  DRagLint.Core.Encoding,
  DRagLint.Core.Notices,
  DRagLint.Storage.IndexAge;

const
  TEST_FAULT_ENV = 'DRAGLINT_TEST_FAULT';
  MAX_NAMED      = 12; { rules written out in the sentence; the JSON row holds all }
  MAX_FILES      = 3;  { the same for the files of one rule }
  MAX_SUMMARY    = 5;  { the same for the rules in a count line }
  { SQLite results that say something about the index or the run, not about the statement. }
  SQLITE_BUSY = 5; SQLITE_LOCKED = 6; SQLITE_NOMEM = 7; SQLITE_INTERRUPT = 9; SQLITE_IOERR = 10; SQLITE_CORRUPT = 11;
  SQLITE_FULL = 13; SQLITE_CANTOPEN = 14; SQLITE_NOTADB = 26;
  SQLITE_IOERR_NOMEM = 3082; { a read that found no memory; its primary code is SQLITE_IOERR }
  STORE_FAULTS = [SQLITE_BUSY, SQLITE_LOCKED, SQLITE_INTERRUPT, SQLITE_IOERR, SQLITE_CORRUPT, SQLITE_FULL,
    SQLITE_CANTOPEN, SQLITE_NOTADB];
  PRIMARY_CODE = $FF; { an extended result code holds the primary one in its low byte }
  { DRAGLINT_TEST_FAULT, beside the exception classes }
  FAULT_SMALL_FRAMES = 'EStackOverflow.Small';
  FAULT_STACK_LOST   = 'EStackOverflow.Lost';
  FAULT_SQL_MEMORY   = 'SQLITE_NOMEM';

threadvar
  GStackKept: Boolean; { KeepStackForHandlers has run on this thread }
  GStackSpent: Boolean; { a stack overflow was caught and the guard page is not set again yet }

var
  GLock : TCriticalSection;
  GSkips: TArray<TRuleSkip>;
  GFault: string; { the planted fault, read once: this is asked at every gate }
  GStackLost: Boolean; { test seam: the guard page cannot be set again }

function IdsOf(const ARules: array of string): TArray<string>;
begin
  SetLength(Result, Length(ARules));
  for var I: Integer:= 0 to High(ARules) do Result[I]:= ARules[I];
end;

function TRuleSkip.NoticeId: string;
begin
  if Notice <> '' then Exit(Notice);
  Result:= if OverBudget then NOTICE_RULE_SKIPPED_BUDGET else NOTICE_RULE_SKIPPED_ERROR;
end;

function TRuleSkip.Severity: string;
begin
  Result:= if OverBudget or Harmless then 'info' else 'warning';
end;

function TRuleSkip.Text: string;
begin
  if OverBudget then Exit(Reason);
  if Notice <> '' then Exit(Sentence);
  var Names: string:= string.Join(', ', Copy(RuleIds, 0, MAX_NAMED));
  if Length(RuleIds) > MAX_NAMED then Names:= Names + Format(' and %d more', [Length(RuleIds) - MAX_NAMED]);
  Result:= Format('%s %s: skipped for %s %s', [if Length(RuleIds) = 1 then 'rule' else 'rules', Names,
    if FilePath = '' then 'the project' else ExtractFileName(FilePath), Reason]);
end;

{ Records a skip that is not in the list yet; True when it was new. Called under GLock. }
function Recorded(const ASkip: TRuleSkip): Boolean;
begin
  for var Known: TRuleSkip in GSkips do
    if SameText(Known.FilePath, ASkip.FilePath) and SameText(Known.Reason, ASkip.Reason) and (Known.Notice = ASkip.Notice) and (Known.Sentence = ASkip.Sentence)
      and SameText(string.Join(',', Known.RuleIds), string.Join(',', ASkip.RuleIds)) then Exit(False);
  GSkips:= GSkips + [ASkip];
  Result:= True;
end;

procedure AddRuleSkip(const ASkip: TRuleSkip);
begin
  GLock.Enter;
  try
    Recorded(ASkip);
  finally
    GLock.Leave;
  end;
end;

procedure NoteRuleSkipped(const ARules: array of string; const AFile: string; AError: Exception);
begin
  if TRuleGuard.MustPass(AError, AFile) then raise Exception(AcquireExceptionObject);
  var Skip: TRuleSkip:= Default(TRuleSkip);
  Skip.RuleIds := IdsOf(ARules);
  Skip.FilePath:= AFile;
  Skip.Reason  := Format('(%s: %s)', [AError.ClassName, AError.Message.Replace(#13, ' ').Replace(#10, ' ').Trim]);
  GLock.Enter;
  try
    if Recorded(Skip) then Writeln(ErrOutput, Skip.Text);  // dl:ok writeln-in-source@3ffe -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
  finally
    GLock.Leave;
  end;
end;

procedure NoteRulesOverBudget(const ARules: TArray<string>; const AFile, AMessage: string);
begin
  GLock.Enter;
  try
    for var I: Integer:= 0 to High(GSkips) do
      if GSkips[I].OverBudget and SameText(GSkips[I].FilePath, AFile) then
      begin
        var Before: Integer:= Length(GSkips[I].RuleIds);
        for var Id: string in ARules do
          if not MatchText(Id, GSkips[I].RuleIds) then GSkips[I].RuleIds:= GSkips[I].RuleIds + [Id];
        if Length(GSkips[I].RuleIds) > Before then GSkips[I].Reason:= GSkips[I].Reason + '; ' + AMessage;
        Exit;
      end;
    var Skip: TRuleSkip:= Default(TRuleSkip);
    Skip.RuleIds   := Copy(ARules);
    Skip.FilePath  := AFile;
    Skip.Reason    := AMessage;
    Skip.OverBudget:= True;
    GSkips:= GSkips + [Skip];
  finally
    GLock.Leave;
  end;
end;

procedure RenameSkippedFile(const AFrom, ATo: string);
begin
  GLock.Enter;
  try
    for var I: Integer:= 0 to High(GSkips) do
      if SameText(GSkips[I].FilePath, AFrom) then GSkips[I].FilePath:= ATo;
  finally
    GLock.Leave;
  end;
end;

procedure NoteRuleNotice(const ANotice, ARule, AFile, ASentence: string; AHarmless: Boolean);
begin
  var Skip: TRuleSkip:= Default(TRuleSkip);
  if ARule <> '' then Skip.RuleIds:= [ARule];
  Skip.FilePath:= AFile;
  Skip.Notice  := ANotice;
  Skip.Sentence:= ASentence;
  Skip.Harmless:= AHarmless;
  GLock.Enter;
  try
    for var Known: TRuleSkip in GSkips do
      if (Known.Notice = ANotice) and (Known.Sentence = ASentence) then Exit;
    GSkips:= GSkips + [Skip];
    Writeln(ErrOutput, ASentence);
  finally
    GLock.Leave;
  end;
end;

function RuleFailed: Boolean;
begin
  Result:= False;
  for var Skip: TRuleSkip in RuleSkips do
    if not Skip.Harmless then Exit(True);
end;

function RuleSkips: TArray<TRuleSkip>;
begin
  GLock.Enter;
  try
    Result:= Copy(GSkips);
  finally
    GLock.Leave;
  end;
end;

procedure ForgetRuleSkips;
begin
  GLock.Enter;
  try
    GSkips:= nil;
  finally
    GLock.Leave;
  end;
end;

function RuleSkipRows: TArray<TJSONObject>;
begin
  Result:= nil;
  for var Skip: TRuleSkip in RuleSkips do
  begin
    var Row: TJSONObject:= TJSONObject.Create;
    Row.AddPair('rule', Skip.NoticeId);
    Row.AddPair('severity', Skip.Severity);
    Row.AddPair('file_path', Skip.FilePath);
    for var Key: string in TArray<string>.Create('start_line', 'start_col', 'end_line', 'end_col') do Row.AddPair(Key, TJSONNumber.Create(Ord(Skip.OverBudget))); { line 1, as since 1.52 }
    Row.AddPair('message', Skip.Text);
    var Ids: TJSONArray:= TJSONArray.Create;
    for var Id: string in Skip.RuleIds do Ids.Add(Id);
    Row.AddPair('skipped_rules', Ids);
    if not Skip.Harmless then Row.AddPair(NOTICE_INCOMPLETE_MEMBER, TJSONBool.Create(True));
    Result:= Result + [Row];
  end;
end;

function RuleSkipFindings: TArray<TLintFinding>;
begin
  Result:= nil;
  for var Skip: TRuleSkip in RuleSkips do
  begin
    var Note: TLintFinding:= Default(TLintFinding);
    Note.RuleId   := Skip.NoticeId;
    Note.Severity := Skip.Severity;
    Note.FilePath := Skip.FilePath;
    Note.Message  := Skip.Text;
    Note.StartLine:= 1;
    Note.StartCol := 1;
    Note.EndLine  := 1;
    Note.EndCol   := 1;
    Result:= Result + [Note];
  end;
end;

type
  { Why a rule gave no findings: it raised, it was too slow, a rule of your own failed or was only partly answered, or may not run here. }
  TSkipKind = (skFailed, skLate, skOwn, skPartly, skForbidden);
  { One rule that was left out, and the names of the files. }
  TLateRule = TPair<string, TArray<string>>;

function KindOf(const ASkip: TRuleSkip): TSkipKind;
begin
  if ASkip.OverBudget then Exit(skLate);
  if ASkip.Notice = '' then Exit(skFailed);
  if ASkip.Harmless then Exit(skPartly);
  Result:= if ASkip.Notice = NOTICE_INDEX_RULES_NOT_ALLOWED then skForbidden else skOwn;
end;

{ Sorted by rule, the files too: they are checked in parallel. AFiles = how many files, ASkips = how many pairs of rule and file. }
function LateRules(AKind: TSkipKind; out AFiles, ASkips: Integer): TArray<TLateRule>;
begin
  AFiles:= 0;
  ASkips:= 0;
  var Paths: TArray<string>:= nil; { a file can have several skips }
  var ByRule: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    for var Skip: TRuleSkip in RuleSkips do
    begin
      if KindOf(Skip) <> AKind then Continue;
      if not MatchText(Skip.FilePath, Paths) then Paths:= Paths + [Skip.FilePath];
      Inc(ASkips, Length(Skip.RuleIds));
      for var Id: string in Skip.RuleIds do
      begin
        var Names: TArray<string>;
        if not ByRule.TryGetValue(Id, Names) then Names:= nil;
        var Name: string:= if Skip.FilePath = '' then 'the project' else ExtractFileName(Skip.FilePath);
        if not MatchText(Name, Names) then ByRule.AddOrSetValue(Id, Names + [Name]);
      end;
    end;
    AFiles:= Length(Paths);
    Result:= ByRule.ToArray;
  finally
    ByRule.Free;
  end;
  TArray.Sort<TLateRule>(Result, TComparer<TLateRule>.Construct(function(const ALeft, ARight: TLateRule): Integer
    begin
      Result:= CompareStr(ALeft.Key, ARight.Key);
    end));
  for var I: Integer:= 0 to High(Result) do TArray.Sort<string>(Result[I].Value);
end;

function NamedFiles(const ALate: TLateRule): string;
begin
  Result:= string.Join(', ', Copy(ALate.Value, 0, MAX_FILES));
  if Length(ALate.Value) > MAX_FILES then Result:= Result + Format(' and %d more', [Length(ALate.Value) - MAX_FILES]);
end;

function RuleSkipSummarySuffix: string;
const
  SAID: array[skFailed..skPartly] of string = ('failed', 'not finished in time', 'of your own failed', 'of your own not run or answered in part');
begin
  var Parts: TArray<string>:= nil;
  for var Kind: TSkipKind:= skFailed to skPartly do
  begin
    var Files, Skips: Integer;
    var Late: TArray<TLateRule>:= LateRules(Kind, Files, Skips);
    if Late = nil then Continue;
    var Names: TArray<string>:= nil;
    for var Rule: TLateRule in Copy(Late, 0, MAX_SUMMARY) do Names:= Names + [Format('%s (%s)', [Rule.Key, NamedFiles(Rule)])];
    Parts:= Parts + [Format('%d rule(s) %s on %d file(s): %s', [Length(Late), SAID[Kind], Files, string.Join(', ', Names)])
      + (if Length(Late) > MAX_SUMMARY then Format(' and %d more', [Length(Late) - MAX_SUMMARY]) else '')];
  end;
  var OwnFiles, OwnSkips: Integer;
  if LateRules(skForbidden, OwnFiles, OwnSkips) <> nil then Parts:= Parts + ['the rules that came with the project are not allowed here'];
  Result:= if Parts = nil then '' else ' -- ' + (if RuleFailed then 'incomplete: ' else 'note: ') + string.Join('; ', Parts);
end;
function RuleTimeSummaryLine: string;
begin
  var Files, Skips: Integer;
  var Late: TArray<TLateRule>:= LateRules(skLate, Files, Skips);
  if Files = 0 then Exit('');
  var Parts: TArray<string>:= nil;
  for var Rule: TLateRule in Late do
    Parts:= Parts + [Format('%s (%d file%s: %s)', [Rule.Key, Length(Rule.Value), if Length(Rule.Value) = 1 then '' else 's', NamedFiles(Rule)])];
  Result:= Format('rule budget: %d skip(s) on %d file(s): %s', [Skips, Files, string.Join(', ', Parts)]);
end;
{ 2.10 R6: a handler of a stack overflow starts while the stack is still full, and EurekaLog traces the calls there. Windows
  leaves it a few pages, too little: the process died without a word. This sets more aside, once for each thread. }
procedure KeepStackForHandlers;
const
  RESERVE_BYTES = 256 * 1024;
begin
  if GStackKept then Exit;
  GStackKept:= True;
  var Bytes: UInt64:= RESERVE_BYTES;
  SetThreadStackGuarantee(Bytes); { refused on a thread with a smaller stack: then it is as before }
end;

class function TRuleGuard.Start(const AFile: string): TRuleGuard;
begin
  KeepStackForHandlers;
  MendStack;
  Result:= Default(TRuleGuard);
  Result.FFile := AFile;
  Result.FAgain:= True;
  Result.FBefore:= RuleWatchEnter(nil, AFile);
end;

function TRuleGuard.NextPass: Boolean;
begin
  MendStack; { behind the except block of the last pass, with the mark of the rule still set }
  Result := FAgain;
  if not Result then RuleWatchRestore(FBefore);
  FAgain := False;
  FAsked := 0;
  FOpened:= 0;
end;

{ An earlier try of this run stood still in the call: it is named and not made again. }
function TRuleGuard.IsLeftOut(const ARules: array of string): Boolean;
begin
  var Said: string;
  Result:= RuleIsLeftOut(ARules, FFile, Said);
  if Result then NoteRulesOverBudget(IdsOf(ARules), FFile, Said);
end;

function TRuleGuard.Open(const ARules: array of string; AWanted, ASelfGuarded: Boolean): Boolean;
begin
  RuleWatchEnter(nil, FFile); { the call before this gate has come back }
  Inc(FAsked);
  Result:= AWanted and (FAsked > FDone);
  if not Result then Exit;
  FAny   := True;
  FOpened:= FAsked;
  FRules := IdsOf(ARules);
  if IsLeftOut(ARules) then Exit(False);
  RuleWatchEnter(FRules, FFile);
  if ASelfGuarded then Exit;
  TestFault(ARules);
  RuleTestDelay(ARules);
end;

function TRuleGuard.AnyOpened: Boolean;
begin
  Result:= FAny;
end;

procedure TRuleGuard.Failed(AError: Exception);
begin
  if FOpened = 0 then raise Exception(AcquireExceptionObject);
  NoteRuleSkipped(FRules, FFile, AError);
  FDone := FOpened;
  FAgain:= True;
end;

class function TRuleGuard.Call(const ARules: array of string; const AFile: string; const ACall: TFunc<TArray<TLintFinding>>): TArray<TLintFinding>;
begin
  Result:= nil;
  try
    TestFault(ARules);
    Result:= ACall();
  except
    on E: Exception do NoteRuleSkipped(ARules, AFile, E);
  end;
  MendStack;
end;

{ SQLite says the index cannot be read (or the run was interrupted); a wrong statement of a rule is not that, and no memory for it neither. }
function IsStoreFault(const AError: EFDDBEngineException): Boolean;
begin
  Result:= AError.Kind = ekServerGone;
  for var I: Integer:= 0 to AError.ErrorCount - 1 do
    if (AError[I].ErrorCode <> SQLITE_IOERR_NOMEM) and (Byte(AError[I].ErrorCode and PRIMARY_CODE) in STORE_FAULTS) then Exit(True);
end;

{ 2.10 R6: sets the guard page of the stack again. Without it the next overflow of the thread ends the process at once.
  0 = it could not be set. }
function _resetstkoflw: Integer; cdecl; external 'ucrtbase.dll' name '_resetstkoflw';

{ The guard page is set again: True. In the handler of a 32-bit program it is not: RtlUnwind leaves the stack pointer below the
  handler, and Delphi moves it up only when the except block ends. }
function GuardPageIsBack: Boolean;
begin
  Result:= not GStackLost and (_resetstkoflw <> 0);
end;

class procedure TRuleGuard.MendStack;
begin
  if not GStackSpent then Exit;
  if GuardPageIsBack then GStackSpent:= False
  else RuleWatchGiveUp('after its calls had used up the stack');
end;

class function TRuleGuard.MustPass(const AError: Exception; const AFile: string): Boolean;
begin
  if AError is ESourceUnreadable then
    Exit((AError is ESettingsUnreadable) or ((AFile <> '') and SameText(ExpandFileName(ESourceUnreadable(AError).Path), ExpandFileName(AFile))));
  if AError is EFDDBEngineException then Exit(IsStoreFault(EFDDBEngineException(AError)));
  { one rule on one file is lost, not the run; what the page needs beyond this is done in MendStack }
  if (AError is EStackOverflow) and not GuardPageIsBack then GStackSpent:= True;
  Result:= (AError is EControlC) or (AError is EAbort) or (AError is EIndexTooOld);
end;

{ Fills the stack: ADepth never gets to the end of it. Frames of 1 MB: EurekaLog traces every frame of an
  exception, and with small ones that takes minutes. }
function Deeper(ADepth: Integer): Integer;
var
  Pad: array[Word] of TGUID;
begin
  Pad[Word(ADepth)].D1:= ADepth;
  if ADepth < MaxInt then Pad[Word(ADepth)].D1:= Deeper(ADepth + 1);
  Result:= Integer(Pad[Word(ADepth)].D1);
end;

{ The same with the frames of a rule: about 2 KB, as the walk over a syntax tree has them, each with a string that the unwinding has to free. }
function DeeperInSmallSteps(ADepth: Integer): Integer;
var
  Pad: array[Byte] of Int64;
begin
  Pad[Byte(ADepth)]:= ADepth;
  var Text: string:= IntToStr(Pad[Byte(ADepth)]);
  Result:= Length(Text);
  if ADepth < MaxInt then Inc(Result, DeeperInSmallSteps(ADepth + 1) and 1);
end;

{ The exception DRAGLINT_TEST_FAULT asks for. }
function FaultOf(const AClass, ARule: string): Exception;
const
  TEXT_OF = 'the planted fault of %s';
begin
  var Msg: string:= Format(TEXT_OF, [ARule]);
  if SameText(AClass, EOutOfMemory.ClassName) then Exit(EOutOfMemory.Create(Msg));
  if SameText(AClass, EAbort.ClassName) then Exit(EAbort.Create(Msg));
  if SameText(AClass, ESettingsUnreadable.ClassName) then Exit(ESettingsUnreadable.Create(Msg, 'planted.json'));
  if SameText(AClass, ESourceUnreadable.ClassName) then Exit(ESourceUnreadable.Create(Msg, 'planted.pas'));
  var NoMemory: Boolean:= SameText(AClass, FAULT_SQL_MEMORY);
  if not NoMemory and not SameText(AClass, EFDDBEngineException.ClassName) then Exit(EInvalidOpException.Create(Msg));
  var Broken: EFDDBEngineException:= EFDDBEngineException.Create(0, Msg);
  Broken.AppendError(0, if NoMemory then SQLITE_NOMEM else SQLITE_CORRUPT, Msg, '', ekOther, -1, -1);
  Result:= Broken;
end;

class procedure TRuleGuard.TestFault(const ARules: array of string);
begin
  if GFault = '' then Exit;
  for var Item: string in GFault.Split([',']) do
  begin
    var Parts: TArray<string>:= Item.Split(['/']);
    if not MatchText(Parts[0], ARules) then Continue;
    var Wanted: string:= if Length(Parts) > 1 then Parts[1] else '';
    if SameText(Wanted, FAULT_STACK_LOST) then GStackLost:= True;
    if SameText(Wanted, EStackOverflow.ClassName) or GStackLost then Deeper(0); { raises a real one }
    if SameText(Wanted, FAULT_SMALL_FRAMES) then DeeperInSmallSteps(0);
    raise FaultOf(Wanted, Parts[0]);
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  GFault:= System.SysUtils.GetEnvironmentVariable(TEST_FAULT_ENV);

finalization
  GLock.Free;

end.
