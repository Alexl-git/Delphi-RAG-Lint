unit DRagLint.Lint.MarkerHash;

{ Versioned review-marker hashes for the seven whole-routine metric rules
  (v1511 MARK, Y4 / docs\INBOX-yadf-fp-hunt-151.md FP-4).

  WHY. The 1.51.0 marker hash for a routine metric is HashWindow(header)|metric
  (RuleCatalog.MetricHash). When the ENGINE changes how it counts -- wave 147:
  deep-nesting began counting the statement ifElse node (AstChecks), grammar
  v1.4.4 re-parsed if-with-else statements that cyclomatic / cognitive had read
  as uncounted exprIf -- every reviewed routine whose number moved is reported
  stale although nobody touched it. YADF: 10 of 10 stale markers were that.

  THE NEW HASH keeps the marker grammar (`rule@hhhh`, four hex digits) and
  splits the digits:
    * three = SHA2('v2m|' + header + '|' + metric + '|' + version)
    * one   = SHA2('v2b|' + header + '|' + routine-body tokens + '|' + version)
  where version is the rule's measure-algorithm version (ALGO_VERSIONS).
  The verdict (MarkerVerdict):
    1. the legacy 1.51.0 hash matches          -> verified (old markers, no re-stamp);
    2. the metric part matches at ANY version  -> verified (a body edit that does
       not move the number stays silent -- T3, run_marker_metric_scope check 4);
    2b. a legacy hash that recorded a HIGHER value over the same header -> legacy:
       the review covers the smaller value (v160 FP-NOISE); suppressed;
    3. the body part matches at an OLDER version, and the metric part is the one of
       some value from 0 to a little above the present one -> re-measured: the routine
       is unchanged since the stamp and only the counting moved; suppressed;
    4. otherwise                               -> stale (growth under the same
       algorithm, or an edited body under a new one).
  Three hex digits keep a moved metric detected 4095 times in 4096; the body
  digit only decides between "re-measured" and "stale" after an algorithm bump.

  Lives outside DRagLint.Lint.ReviewMarker for the reason RuleCatalog.MetricHash
  does: that unit is mirrored byte-for-byte into YADF (run_reviewmarker_yadf_mirror). }

interface

uses
  DRagLint.Lint.ReviewMarker;

type
  /// <summary>The outcome of checking one `dl:ok` hash against a finding.</summary>
  /// <remarks>
  /// mvRemeasured suppresses like mvVerified: the routine is unchanged
  /// since the review and only the engine's measure-algorithm version moved.
  /// mvLegacy (v152 MARK, ruling B3) also suppresses: a routine-metric marker
  /// stamped under the 1.51.0 "v1" header|metric hash that still matches. Callers
  /// that only ask "is it stale" compare against mvStale and need no change;
  /// callers that report (the CLI lint hint) treat mvRemeasured and mvLegacy
  /// alike via NeedsRestampHint.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.MarkerHash.pas), DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.Lint.MarkerHash.MarkerVerdict (DRagLint.Lint.MarkerHash.pas), DRagLint.Lint.MarkerHash.NeedsRestampHint (DRagLint.Lint.MarkerHash.pas), DRagLint.Lint.MarkerHash.RemeasuredHintText (DRagLint.Lint.MarkerHash.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMarkerVerdict = (mvVerified, mvRemeasured, mvLegacy, mvStale);

const
  /// <summary>Rule id of the hint emitted when a still-valid marker was
  /// re-measured under the v2 hash (default ON, severity hint).</summary>
  RULE_MARKER_REMEASURED = 'review-marker-remeasured';

/// <summary>Whether a verdict that suppressed a finding deserves the
/// `review-marker-remeasured` hint.</summary>
/// <param name="AVerdict">The result of MarkerVerdict.</param>
/// <returns>True for mvRemeasured and mvLegacy: the marker still answers for the
/// code but was not stamped under the current hash. False for mvVerified and
/// mvStale (stale has its own review-marker-stale hint).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas)</para>
/// <para>Returns: AVerdict in [mvRemeasured, mvLegacy]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NeedsRestampHint(AVerdict: TMarkerVerdict): Boolean;

/// <summary>The message of the `review-marker-remeasured` hint.</summary>
/// <param name="ARuleId">The marker's rule id.</param>
/// <param name="AVerdict">mvRemeasured or mvLegacy; selects the cause wording.</param>
/// <param name="AFindingLine">1-based anchor line of the suppressed finding, for the
/// re-stamp command.</param>
/// <returns>One ASCII line naming the rule, why it was re-measured and the
/// command that re-stamps it (`allow --fix-line N --fix-rule R`).</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RemeasuredHintText(const ARuleId: string; AVerdict: TMarkerVerdict;
  AFindingLine: Integer): string;

/// <summary>The hash a NEW `dl:ok` should carry for a finding (what `allow`
/// writes).</summary>
/// <param name="ALines">The finding's file, one entry per line.</param>
/// <param name="ARuleId">The finding's rule id.</param>
/// <param name="AStartLine">1-based anchor line (TLintFinding.StartLine).</param>
/// <param name="AMetric">The finding's measured value; ignored for a non-metric
/// rule.</param>
/// <returns>Four lowercase hex digits: the versioned hash for a routine-metric
/// rule, the 1.51.0 hash (RuleCatalog.MarkerExpectedHash as it was) for every
/// other rule.</returns>
/// <remarks>
/// RuleCatalog.MarkerExpectedHash is to delegate here (HANDOVER INT);
/// this unit never calls it back. Pure apart from the
/// DRAGLINT_TEST_METRIC_ALGO_BUMP test hook (environment read).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.RuleScope.MarkedLine (DRagLint.CLI.RuleScope.pas), DRagLint.FieldRepo.DataServiceGen.MarkDIUnit (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.LookupSource.ReviewOf (DRagLint.FieldRepo.LookupSource.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Lint.MarkerHash.BodyPart, DRagLint.Lint.MarkerHash.CurrentMetric, DRagLint.Lint.MarkerHash.LegacyExpectedHash, DRagLint.Lint.MarkerHash.MetricAlgoVersion, DRagLint.Lint.MarkerHash.MetricPart, DRagLint.Lint.MarkerHash.RoutineBodyHash, DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow, DRagLint.Lint.RuleCatalog.DocCommentMarkerLine, DRagLint.Lint.RuleCatalog.IsRoutineMetricRule</para>
/// <para>Returns: LegacyExpectedHash(ALines, ARuleId, AStartLine, AMetric)</para>
/// <seealso cref="DRagLint.Lint.MarkerHash.BodyPart"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.CurrentMetric"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.LegacyExpectedHash"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.MetricAlgoVersion"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.MetricPart"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExpectedHash(const ALines: TArray<string>; const ARuleId: string;
  AStartLine, AMetric: Integer): string;

/// <summary>Whether a `dl:ok` hash still answers for a finding.</summary>
/// <param name="ALines">The finding's file, one entry per line.</param>
/// <param name="ARuleId">The finding's rule id.</param>
/// <param name="AMarkerHash">The hash the marker carries (any case).</param>
/// <param name="AStartLine">1-based anchor line (TLintFinding.StartLine).</param>
/// <param name="AMetric">The finding's measured value (TLintFinding.Metric).</param>
/// <returns>mvVerified, mvRemeasured, mvLegacy or mvStale -- the order of checks is
/// in the unit comment. mvLegacy also covers a 1.51.0 marker that recorded a HIGHER
/// value than AMetric over the same header (a lower measure is never stale).</returns>
/// <remarks>
/// The ONE verification every marker checker must use once
/// MarkerExpectedHash delegates to ExpectedHash: comparing a hash for equality with
/// ExpectedHash would reject every legacy marker. Pure apart from the test hook.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.VerifiedMarkerHash (DRagLint.LSP.Completion.pas)</para>
/// <para>Calls: Copy, DRagLint.Lint.MarkerHash.BodyPart, DRagLint.Lint.MarkerHash.CurrentMetric, DRagLint.Lint.MarkerHash.LegacyExpectedHash, DRagLint.Lint.MarkerHash.LegacyRecordedHigher, DRagLint.Lint.MarkerHash.MetricAlgoVersion, DRagLint.Lint.MarkerHash.MetricPart, DRagLint.Lint.MarkerHash.RecordsSomeValue, DRagLint.Lint.MarkerHash.RoutineBodyHash, DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow, DRagLint.Lint.RuleCatalog.DocCommentMarkerLine, DRagLint.Lint.RuleCatalog.IsRoutineMetricRule, System.SysUtils.LowerCase/1</para>
/// <para>Returns: if IsRoutineMetricRule(ARuleId) then mvLegacy else mvVerified; mvStale</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 24 lines (full implementation)</para>
/// <seealso cref="DRagLint.Lint.MarkerHash.BodyPart"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.CurrentMetric"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.LegacyExpectedHash"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.LegacyRecordedHigher"/>
/// <seealso cref="DRagLint.Lint.MarkerHash.MetricAlgoVersion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MarkerVerdict(const ALines: TArray<string>; const ARuleId, AMarkerHash: string;
  AStartLine, AMetric: Integer): TMarkerVerdict;

/// <summary>The `dl:ok` mark of a line that decides about a finding: the one that names the rule, else one that names the rule the
/// finding belonged to before (unconnected-control for command-does-nothing, unchecked-conversion for input-text-not-checked).</summary>
/// <param name="ALineText">One source line.</param>
/// <param name="ARuleId">The rule of the finding; upper and lower case are equal.</param>
/// <param name="AMarker">The mark, with the name as it is written.</param>
/// <returns>False when the line has no such mark.</returns>
function FindMark(const ALineText, ARuleId: string; out AMarker: TReviewMarker): Boolean;

/// <summary>TReviewMarkers.IgnoreDirectiveCovers, also for the name the rule had before it was divided.</summary>
/// <param name="ALineText">One source line.</param>
/// <param name="ARuleId">The rule of the finding.</param>
/// <returns>True when `drag-lint:ignore` on the line covers the finding.</returns>
function IgnoredByDirective(const ALineText, ARuleId: string): Boolean;

/// <summary>TReviewMarkers.Suppresses, also for the name the rule had before it was divided. A mark with the present name decides
/// alone.</summary>
/// <param name="ALines">The lines of the file.</param>
/// <param name="ARuleId">The rule of the finding.</param>
/// <param name="AStartLine">First line of the finding, from 1.</param>
/// <param name="AEndLine">Last line; a smaller or impossible value means AStartLine.</param>
/// <param name="AExpectedHash">The hash a mark must carry.</param>
/// <returns>True when a mark or a directive covers the finding.</returns>
function MarkSuppresses(const ALines: TArray<string>; const ARuleId: string; AStartLine, AEndLine: Integer; const AExpectedHash: string): Boolean;

/// <summary>The ids and, for each id a rule was divided from, the new rule: marks that name AIds can answer all of these.</summary>
/// <param name="AIds">Rule ids that marks name.</param>
/// <returns>AIds first, in their order.</returns>
function WithDividedRules(const AIds: TArray<string>): TArray<string>;

/// <summary>Why a review marker must not be written into this file; '' when it may be.</summary>
/// <param name="AFile">The file that would get the marker.</param>
/// <param name="ARuleId">The rule it would name.</param>
/// <returns>For a form file (.dfm, .fmx, .xfm, any letter case) the text of the refusal with the unit and the command that works
/// there; '' for every other file.</returns>
/// <remarks>A form file holds no comment: with one in it the form can neither be compiled nor opened. Every writer of a marker asks here first.</remarks>
function FormFileRefusal(const AFile, ARuleId: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Hash,
  System.Generics.Collections,
  DRagLint.Lint.RuleCatalog;  // dl:ok circular-uses@cc45 -- implementation-section only, by design (v1511 Y4 HANDOVER): RuleCatalog.MarkerExpectedHash delegates to MarkerHash.ExpectedHash; MarkerHash.LegacyExpectedHash never calls back

type
  TAlgoVersion = record
    RuleId : string;
    Version: Integer;
  end;

const
  { Version 1 = the counting of engine 1.51.1 (ifElse counted by deep-nesting,
    grammar v1.4.4 if-with-else counted by cyclomatic and cognitive).
    deep-nesting 2 = lane AST 2fc9770ec, also 1.51.1: control statements only --
    if-expressions and try..finally no longer nest, try..except still does. A marker
    stamped by a 1.51.1 build without that change carries version 1 and is
    re-measured, not stale. Bump an entry whenever its checker, or a grammar
    change, moves the value it reports for unchanged code.
    cyclomatic-complexity 2 / cognitive-complexity 2 = 1.52 GA-1: an if-EXPRESSION
    (exprIf) is a decision point (owner ruling 2026-11-18).
    cyclomatic-complexity 3 = 2.20: for..in (foreach) is a decision point like every other loop.
    too-many-locals 2 = 2.9: inline variables count too. }
  ALGO_VERSIONS: array[0..6] of TAlgoVersion = (
    (RuleId: 'too-many-exit-points' ; Version: 1),
    (RuleId: 'cyclomatic-complexity'; Version: 3),
    (RuleId: 'cognitive-complexity' ; Version: 2),
    (RuleId: 'method-too-long'      ; Version: 1),
    (RuleId: 'too-many-locals'      ; Version: 2),
    (RuleId: 'too-many-parameters'  ; Version: 1),
    (RuleId: 'deep-nesting'         ; Version: 2));

  { Test hook: `<rule>:+<n>[,<rule>:+<n>]` -- version + 1 and measured value + n,
    so a runner can simulate an engine change in counting. }
  ALGO_BUMP_ENV = 'DRAGLINT_TEST_METRIC_ALGO_BUMP';
  METRIC_DIGITS = 3;   { hex digits of the metric part; HASH_DIGITS - this = the body part }
  HASH_DIGITS   = 4;   { the marker grammar's hash length }
  BODY_DIGITS   = 8;   { RoutineBodyHash length }
  MAX_ROUTINE_LINES = 20000;
  LAST_ASCII    = #127;
  { Smallest number of higher recorded values MarkerVerdict tries for a legacy
    marker (v160 FP-NOISE); the span is max(this, metric div LEGACY_LOWER_SPAN_DIV)
    (v161 NITS: it was max(metric, this), a ~0.5 % false-legacy rate at metric 311). }
  LEGACY_LOWER_MIN_SPAN = 8;
  { A recount drop is proportional to the metric, and a short one: one eighth of it. }
  LEGACY_LOWER_SPAN_DIV = 8;

type
  { Places that OldId reported and NewId reports now. Marks written before keep their effect. }
  TDividedRule = record
    OldId: string;
    NewId: string;
  end;

const
  DIVIDED_RULES: array[0..1] of TDividedRule = (
    (OldId: 'unconnected-control'; NewId: 'command-does-nothing'), { 2.11: buttons and menu items }
    (OldId: 'unchecked-conversion'; NewId: 'input-text-not-checked')); { 2.11: the text of an edit }

{ The rule ARuleId was divided from; '' for every other rule. }
function FormerRuleOf(const ARuleId: string): string;
begin
  Result:= '';
  for var Divided in DIVIDED_RULES do
    if SameText(Divided.NewId, ARuleId) then Exit(Divided.OldId);
end;

function FindMark(const ALineText, ARuleId: string; out AMarker: TReviewMarker): Boolean;
begin
  AMarker:= Default(TReviewMarker);
  Result:= False;
  var Former: string:= FormerRuleOf(ARuleId);
  for var Marker in TReviewMarkers.Parse(ALineText) do
  begin
    if SameText(Marker.RuleId, ARuleId) then
    begin
      AMarker:= Marker;
      Exit(True);
    end;
    if not Result and (Former <> '') and SameText(Marker.RuleId, Former) then
    begin
      AMarker:= Marker;
      Result:= True;
    end;
  end;
end;

function IgnoredByDirective(const ALineText, ARuleId: string): Boolean;
begin
  Result:= TReviewMarkers.IgnoreDirectiveCovers(ALineText, ARuleId);
  if Result then Exit;
  var Former: string:= FormerRuleOf(ARuleId);
  Result:= (Former <> '') and TReviewMarkers.IgnoreDirectiveCovers(ALineText, Former);
end;

function MarkSuppresses(const ALines: TArray<string>; const ARuleId: string; AStartLine, AEndLine: Integer; const AExpectedHash: string): Boolean;
begin
  Result:= TReviewMarkers.Suppresses(ALines, ARuleId, AStartLine, AEndLine, AExpectedHash);
  var Former: string:= FormerRuleOf(ARuleId);
  if Result or (Former = '') or (AStartLine < 1) or (AStartLine > Length(ALines)) then Exit;
  var Last: Integer:= if (AEndLine > AStartLine) and (AEndLine <= Length(ALines)) then AEndLine else AStartLine;
  for var Line: Integer:= AStartLine to Last do
  begin
    var Marker: TReviewMarker;
    if FindMark(ALines[Line - 1], ARuleId, Marker) and SameText(Marker.RuleId, ARuleId) then Exit;
  end;
  Result:= TReviewMarkers.Suppresses(ALines, Former, AStartLine, AEndLine, AExpectedHash);
end;

function WithDividedRules(const AIds: TArray<string>): TArray<string>;
begin
  Result:= AIds;
  for var Divided in DIVIDED_RULES do
    if MatchText(Divided.OldId, AIds) and not MatchText(Divided.NewId, AIds) then Result:= Result + [Divided.NewId];
end;

function FormFileRefusal(const AFile, ARuleId: string): string;
begin
  if not MatchText(ExtractFileExt(AFile), ['.dfm', '.fmx', '.xfm']) then Exit('');
  Result:= Format('%s is a form file: a comment in it breaks the form, so nothing was written. Silence the rule for its unit instead: ' +
    'drag-lint rules disable --rule %s --scope unit --in "%s" --project <App.dproj> --reason "<why>"', [AFile, ARuleId, ChangeFileExt(AFile, '.pas')]);
end;

{ The test hook's delta for ARuleId, or -1 when the hook does not name it. }
function TestBump(const ARuleId: string): Integer;
var
  Item, Delta: string;
  Colon      : Integer;
begin
  Result:= -1;
  for Item in GetEnvironmentVariable(ALGO_BUMP_ENV).Split([',']) do
  begin
    Colon:= Pos(':', Item);
    if (Colon = 0) or not SameText(Trim(Copy(Item, 1, Colon - 1)), ARuleId) then Continue;
    Delta:= Trim(Copy(Item, Colon + 1, MaxInt));
    if Delta.StartsWith('+') then Delta:= Copy(Delta, 2, MaxInt);
    Exit(StrToIntDef(Delta, 0));
  end;
end;

{ The measure-algorithm version of a routine-metric rule; 0 for any other rule. }
function MetricAlgoVersion(const ARuleId: string): Integer;
begin
  Result:= 0;
  for var A: TAlgoVersion in ALGO_VERSIONS do
    if SameText(A.RuleId, ARuleId) then
    begin
      Result:= A.Version;
      Break;
    end;
  if (Result > 0) and (TestBump(ARuleId) >= 0) then Inc(Result);
end;

{ The value the CURRENT algorithm reports: AMetric, plus the test hook's delta. }
function CurrentMetric(const ARuleId: string; AMetric: Integer): Integer;
begin
  Result:= AMetric;
  var Bump: Integer:= TestBump(ARuleId);
  if Bump > 0 then Inc(Result, Bump);
end;

function IsIdentStart(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '_']) or (C > LAST_ASCII);
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result:= IsIdentStart(C) or CharInSet(C, ['0'..'9']);
end;

function IsHeaderWord(const AWord: string): Boolean;
begin
  Result:= MatchText(AWord, ['procedure', 'function', 'constructor', 'destructor', 'operator']);
end;

{ A header word after one of these is a procedural TYPE, not a routine. }
function IsTypePrefix(const APrev: string): Boolean;
begin
  Result:= MatchText(APrev, ['=', ':', '(', ',', 'of', 'to']);
end;

{ The end of the string literal opening at S[AFrom]: the index of its closing quote
  (a doubled quote is an escaped one), or Length(S) when it runs off the line. }
function LiteralEnd(const S: string; AFrom: Integer): Integer;
begin
  Result:= AFrom + 1;
  while Result <= Length(S) do
  begin
    if S[Result] = '''' then
    begin
      if (Result < Length(S)) and (S[Result + 1] = '''') then Inc(Result)
      else Exit;
    end;
    Inc(Result);
  end;
  Result:= Length(S);
end;

type
  { A one-line-at-a-time Delphi token reader that carries block-comment state
    across lines. Comments and whitespace yield nothing; identifiers come back
    lowercased; literals verbatim; a one-line compiler directive lowercased. }
  TTokenReader = record
    InBrace: Boolean;
    InParen: Boolean;
    function Next(const S: string; var I: Integer; out AToken: string): Boolean;
  end;

function TTokenReader.Next(const S: string; var I: Integer; out AToken: string): Boolean;
var
  J: Integer;
begin
  AToken:= '';
  while I <= Length(S) do
  begin
    if InBrace then
      InBrace:= S[I] <> '}'
    else if InParen then
    begin
      if (S[I] = '*') and (I < Length(S)) and (S[I + 1] = ')') then
      begin
        InParen:= False;
        Inc(I);
      end;
    end
    else if (S[I] = '/') and (I < Length(S)) and (S[I + 1] = '/') then
      Break
    else if S[I] = '{' then
    begin
      J:= Pos('}', S, I);
      if (I < Length(S)) and (S[I + 1] = '$') and (J > 0) then
      begin
        AToken:= LowerCase(Copy(S, I, J - I + 1));
        I:= J + 1;
        Exit(True);
      end;
      InBrace:= True;
    end
    else if (S[I] = '(') and (I < Length(S)) and (S[I + 1] = '*') then
    begin
      InParen:= True;
      Inc(I);
    end
    else if S[I] = '''' then
    begin
      J:= LiteralEnd(S, I);
      AToken:= Copy(S, I, J - I + 1);
      I:= J + 1;
      Exit(True);
    end
    else if IsIdentStart(S[I]) then
    begin
      J:= I;
      while (J <= Length(S)) and IsIdentChar(S[J]) do Inc(J);
      AToken:= LowerCase(Copy(S, I, J - I));
      I:= J;
      Exit(True);
    end
    else if not CharInSet(S[I], [' ', #9]) then
    begin
      AToken:= S[I];
      Inc(I);
      Exit(True);
    end;
    Inc(I);
  end;
  Result:= False;
end;

type
  { Where a routine ends. Pending counts routine headers whose body has not closed
    (the anchored routine plus any local routine before its `begin`); Blocks is
    the stack of open begin/try/case/asm/record, True for a body block
    (begin/asm). A body block closing at depth 0 completes one pending routine;
    the anchored routine is done when Pending returns to 0. A header at block
    depth > 0 is an anonymous method inside a body. }
  TRoutineExtent = record
    Blocks : TStack<Boolean>;
    Pending: Integer;
    Done   : Boolean;
    { False when the scan must give up (no body to hash). }
    function Feed(const AWord, APrev: string): Boolean;
  end;

function TRoutineExtent.Feed(const AWord, APrev: string): Boolean;
begin
  Result:= True;
  if (APrev = '.') or (APrev = '&') then Exit;   { a member or escaped identifier }
  if IsHeaderWord(AWord) then
  begin
    if (Blocks.Count = 0) and not IsTypePrefix(APrev) then Inc(Pending);
  end
  else if MatchText(AWord, ['forward', 'external']) then
  begin
    if Blocks.Count > 0 then Exit;
    Dec(Pending);
    Result:= Pending > 0;
  end
  else if MatchText(AWord, ['begin', 'try', 'case', 'asm', 'record']) then
    Blocks.Push(MatchText(AWord, ['begin', 'asm']))
  else if AWord = 'end' then
  begin
    if Blocks.Count = 0 then Exit(False);
    if Blocks.Pop and (Blocks.Count = 0) then
    begin
      Dec(Pending);
      Done:= Pending = 0;
    end;
  end;
end;

{ A hash of a routine's tokens, from its header line (1-based AHeaderLine) to the
  `end` that closes it: eight hex digits, or '' when no routine opens on that line
  or its end is not found (unbalanced blocks, a variant record, a forward
  declaration). Comments, whitespace and identifier case are ignored, so a dl:ok
  edit, re-indent or re-comment does not change it. }
function RoutineBodyHash(const ALines: TArray<string>; AHeaderLine: Integer): string;
var
  SB    : TStringBuilder;
  Reader: TTokenReader;
  Extent: TRoutineExtent;
  Prev  : string;
  Tok   : string;
  I     : Integer;
begin
  Result:= '';
  if (AHeaderLine < 1) or (AHeaderLine > Length(ALines)) then Exit;
  SB:= TStringBuilder.Create;
  Extent:= Default(TRoutineExtent);
  Extent.Blocks:= TStack<Boolean>.Create;
  try
    Reader:= Default(TTokenReader);
    Prev:= '';
    for var LineIdx: Integer:= AHeaderLine - 1 to Min(High(ALines), AHeaderLine + MAX_ROUTINE_LINES) do
    begin
      I:= 1;
      while (not Extent.Done) and Reader.Next(ALines[LineIdx], I, Tok) do
      begin
        SB.Append(Tok).Append(' ');
        if not Extent.Feed(Tok, Prev) then Exit;
        Prev:= Tok;
      end;
      if Extent.Done then Exit(LowerCase(Copy(THashSHA2.GetHashString(SB.ToString), 1, BODY_DIGITS)));
      { The header line must open a routine, or there is no body to hash. }
      if Extent.Pending = 0 then Exit;
    end;
  finally
    Extent.Blocks.Free;
    SB.Free;
  end;
end;

{ The 1.51.0 marker hash (RuleCatalog.MarkerExpectedHash before this unit), kept so
  every marker stamped until now keeps verifying. Never calls MarkerExpectedHash,
  which is to delegate to ExpectedHash. }
function LegacyExpectedHash(const ALines: TArray<string>; const ARuleId: string;
  AStartLine, AMetric: Integer): string;
begin
  Result:= TReviewMarkers.HashWindow(ALines, DocCommentMarkerLine(ALines, AStartLine) - 1);
  if IsRoutineMetricRule(ARuleId) then Result:= MetricHash(Result, AMetric);
end;

function HexPrefix(const AText: string; ADigits: Integer): string;
begin
  Result:= LowerCase(Copy(THashSHA2.GetHashString(AText), 1, ADigits));
end;

{ The two parts of a versioned hash, for header window AWindow. }
function MetricPart(const AWindow: string; AMetric, AVersion: Integer): string;
begin
  Result:= HexPrefix('v2m|' + AWindow + '|' + IntToStr(AMetric) + '|' + IntToStr(AVersion), METRIC_DIGITS);
end;

function BodyPart(const AWindow, ABody: string; AVersion: Integer): string;
begin
  Result:= HexPrefix('v2b|' + AWindow + '|' + ABody + '|' + IntToStr(AVersion), HASH_DIGITS - METRIC_DIGITS);
end;

function ExpectedHash(const ALines: TArray<string>; const ARuleId: string;
  AStartLine, AMetric: Integer): string;
begin
  if not IsRoutineMetricRule(ARuleId) then
    Exit(LegacyExpectedHash(ALines, ARuleId, AStartLine, AMetric));
  var Anchor : Integer:= DocCommentMarkerLine(ALines, AStartLine);
  var Window : string := TReviewMarkers.HashWindow(ALines, Anchor - 1);
  var Version: Integer:= MetricAlgoVersion(ARuleId);
  Result:= MetricPart(Window, CurrentMetric(ARuleId, AMetric), Version) +
           BodyPart(Window, RoutineBodyHash(ALines, Anchor), Version);
end;

function NeedsRestampHint(AVerdict: TMarkerVerdict): Boolean;
begin
  Result:= AVerdict in [mvRemeasured, mvLegacy];
end;

function RemeasuredHintText(const ARuleId: string; AVerdict: TMarkerVerdict;
  AFindingLine: Integer): string;
begin
  var Cause: string:= if AVerdict = mvLegacy
    then 'was stamped under the 1.51.0 hash'
    else 'was stamped under an older measure algorithm';
  Result:= Format('dl:ok marker for "%s" %s; re-measured under the v2 hash and still valid (finding stays suppressed). ' +
                  'Re-stamp it with: allow --fix-line %d --fix-rule %s',
                  [ARuleId, Cause, AFindingLine, ARuleId]);
end;

{ v160 FP-NOISE: whether a LEGACY routine-metric hash recorded a HIGHER value than
  AMetric over the same header window. The legacy hash has no body digit, so an
  unchanged routine whose number dropped because the counting changed (1.51.1 FP-3:
  try..finally no longer nests) read as stale -- YADF 1.59: 4 of 4 deep-nesting
  markers, bodies untouched since the stamp (git blame). A review that accepted the
  routine at the recorded value covers it at any smaller one; growth is not searched
  and stays stale. The span is bounded (max(8, metric div 8)) so a chance collision stays near Span / 65536: 0.06 % at metric 311, was 0.5 %. }
function LegacyRecordedHigher(const ALines: TArray<string>; const AHash: string;
  AStartLine, AMetric: Integer): Boolean;
begin
  Result:= False;
  var Window: string:= TReviewMarkers.HashWindow(ALines, DocCommentMarkerLine(ALines, AStartLine) - 1);
  for var Old: Integer:= AMetric + 1 to AMetric + Max(AMetric div LEGACY_LOWER_SPAN_DIV, LEGACY_LOWER_MIN_SPAN) do
    if AHash = MetricHash(Window, Old) then Exit(True);
end;

{ 2.10: whether AMetricPart was made from any value the routine can have had under AVersion. The body part has one digit, so an
  invented hash met it one time in sixteen; with this test it is about one time in 1400 at a value of 40. }
function RecordsSomeValue(const AWindow, AMetricPart: string; AMetric, AVersion: Integer): Boolean;
begin
  Result:= False;
  for var Old: Integer:= 0 to AMetric + Max(AMetric div LEGACY_LOWER_SPAN_DIV, LEGACY_LOWER_MIN_SPAN) do
    if AMetricPart = MetricPart(AWindow, Old, AVersion) then Exit(True);
end;

function MarkerVerdict(const ALines: TArray<string>; const ARuleId, AMarkerHash: string;
  AStartLine, AMetric: Integer): TMarkerVerdict;
begin
  var Hash : string := LowerCase(AMarkerHash);
  var Metric: Integer:= CurrentMetric(ARuleId, AMetric);
  if (Hash = LegacyExpectedHash(ALines, ARuleId, AStartLine, Metric)) or
     (IsRoutineMetricRule(ARuleId) and LegacyRecordedHigher(ALines, Hash, AStartLine, Metric)) then
    { A non-metric rule's current hash IS the legacy one: verified. For a routine-metric
      rule the current hash is v2, so a legacy match was re-measured (B3 hint). }
    Exit(if IsRoutineMetricRule(ARuleId) then mvLegacy else mvVerified);
  if (not IsRoutineMetricRule(ARuleId)) or (Length(Hash) <> HASH_DIGITS) then Exit(mvStale);
  var Anchor : Integer:= DocCommentMarkerLine(ALines, AStartLine);
  var Window : string := TReviewMarkers.HashWindow(ALines, Anchor - 1);
  var Current: Integer:= MetricAlgoVersion(ARuleId);
  var MPart  : string := Copy(Hash, 1, METRIC_DIGITS);
  for var V: Integer:= Current downto 1 do
    if MPart = MetricPart(Window, Metric, V) then Exit(mvVerified);
  var Body: string:= RoutineBodyHash(ALines, Anchor);
  { No body found: nothing proves the routine unchanged, so no re-measure. }
  if Body = '' then Exit(mvStale);
  var BPart: string:= Copy(Hash, METRIC_DIGITS + 1, MaxInt);
  for var V: Integer:= Current - 1 downto 1 do
    if (BPart = BodyPart(Window, Body, V)) and RecordsSomeValue(Window, MPart, Metric, V) then Exit(mvRemeasured);
  Result:= mvStale;
end;

end.
