unit DRagLint.Lint.ReviewMarker;

{ The `dl:ok` reviewed-marker: a visible, self-invalidating record that a human
  looked at one finding on one line and accepted it.

    except // dl:ok bare-except@7f3a -- rethrown by the caller

  The `@7f3a` is 4 hex of a hash over the line's CODE TOKENS -- comments
  excluded, whitespace dropped, identifiers lowercased, string-literal content
  preserved verbatim. That normalisation is chosen so YADF's reindentation and
  case normalisation do NOT invalidate a review, while a real edit does. When the
  hash no longer matches, the finding is re-reported rather than silently kept
  suppressed; a review that outlives the code it reviewed is worse than none.

  Everything here is PURE -- no file, store or config access -- so the whole
  contract is testable from a console program (tests\reviewmarker).

  Design: docs\superpowers\specs\2026-08-12-reviewed-marker-design.md }

interface

uses
  System.Hash;

type
  /// <summary>One `dl:ok &lt;rule-id&gt;[@&lt;hash&gt;]` entry parsed off a source
  /// line, together with the free-text reason shared by every entry on that
  /// line.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.MarkerHash.pas) ?, [drag-lint]declaration (DRagLint.Lint.ReviewMarker.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.FindSupersededMarker (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers.SiteMarker (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.MarkedRuleIds (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ReviewedCycleMemberFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.RuleScope.MarkedLine (DRagLint.CLI.RuleScope.pas) ?, [drag-lint]DRagLint.Lint.MarkerHash.FindMark (DRagLint.Lint.MarkerHash.pas), [drag-lint]DRagLint.Lint.MarkerHash.MarkSuppresses (DRagLint.Lint.MarkerHash.pas) ?,
  /// [drag-lint]DRagLint.Lint.ReviewMarker.InsertIntoSegmented (DRagLint.Lint.ReviewMarker.pas) ?, [drag-lint]DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers (DRagLint.Lint.ReviewMarker.pas) ?, [drag-lint]DRagLint.Lint.ReviewMarker.TReviewMarkers.InsertInto (DRagLint.Lint.ReviewMarker.pas) ?, [drag-lint]DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse (DRagLint.Lint.ReviewMarker.pas), [drag-lint]DRagLint.Lint.ReviewMarker.TReviewMarkers.RemoveFrom (DRagLint.Lint.ReviewMarker.pas) ?, [drag-lint]DRagLint.Lint.ReviewMarker.TReviewMarkers.Suppresses (DRagLint.Lint.ReviewMarker.pas) ?, [drag-lint]DRagLint.LSP.Completion.MarkerReviews (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.VerifiedMarkerHash (DRagLint.LSP.Completion.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.RuleScope, [drag-lint]DRagLint.Lint.MarkerHash, [drag-lint]DRagLint.Lint.ReviewMarker, [drag-lint]DRagLint.LSP.Completion</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReviewMarker = record
    /// <summary>Rule id exactly as written in the marker.</summary>
    RuleId: string;
    /// <summary>4 lowercase hex chars, or '' when the marker carries no
    /// `@hash` (hand-written and therefore unverifiable).</summary>
    Hash: string;
    /// <summary>Free text after the `--` separator; '' when absent.</summary>
    Reason: string;
  end;

  /// <summary>How a marker reason's `REVIEWED &lt;yyyy-mm-dd&gt;` stamp stands
  /// against a date and an age limit. See TReviewMarkers.ReviewStamp.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.ReviewStamp (DRagLint.Lint.ReviewMarker.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReviewStampState = (
    /// <summary>No `REVIEWED` keyword in the reason.</summary>
    rssMissing,
    /// <summary>The keyword is there but no valid yyyy-mm-dd date follows it.</summary>
    rssMalformed,
    /// <summary>The stamp is dated after the reference date.</summary>
    rssFuture,
    /// <summary>The stamp is older than the age limit.</summary>
    rssExpired,
    /// <summary>A valid stamp within the age limit.</summary>
    rssCurrent);

  /// <summary>Parsing, hashing and insertion of `dl:ok` reviewed-markers. All
  /// members are pure.</summary>
  /// <remarks>
  /// Thread-safe: no shared state.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.EndsStatementOrHeader (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.FindSupersededMarker (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.IsInUsesClause (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers.SiteMarker (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.CircularUsesForFile.CycleReviewedAt (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.MarkedRuleIds (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ReviewedCycleMemberFindings (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.RuleScope.MarkedLine (DRagLint.CLI.RuleScope.pas), [drag-lint]DRagLint.CLI.RuleScope.MarkerInForm (DRagLint.CLI.RuleScope.pas),
  /// [drag-lint]DRagLint.CLI.RuleScope.RunLineScope (DRagLint.CLI.RuleScope.pas), [drag-lint]DRagLint.CLI.TeamExport.FingerprintTexts (DRagLint.CLI.TeamExport.pas), [drag-lint]DRagLint.FieldRepo.OrmGen.GenReviewed (DRagLint.FieldRepo.OrmGen.pas), [drag-lint]DRagLint.FieldRepo.OrmGen.TOrmGenerator.MarkWideDataClass (DRagLint.FieldRepo.OrmGen.pas), [drag-lint]DRagLint.FieldRepo.OrmHeaders.ReviewRegisterLine (DRagLint.FieldRepo.OrmHeaders.pas), [drag-lint]DRagLint.FieldRepo.OrmTestGen.StampMarkers (DRagLint.FieldRepo.OrmTestGen.pas), [drag-lint]DRagLint.Fix.Hygiene.FixPlaceholderHash (DRagLint.Fix.Hygiene.pas), [drag-lint]DRagLint.Lint.MarkerHash.ExpectedHash (DRagLint.Lint.MarkerHash.pas), [drag-lint]DRagLint.Lint.MarkerHash.FindMark (DRagLint.Lint.MarkerHash.pas), [drag-lint]DRagLint.Lint.MarkerHash.IgnoredByDirective (DRagLint.Lint.MarkerHash.pas), [drag-lint]DRagLint.Lint.MarkerHash.LegacyExpectedHash (DRagLint.Lint.MarkerHash.pas),
  /// [drag-lint]DRagLint.Lint.MarkerHash.LegacyRecordedHigher (DRagLint.Lint.MarkerHash.pas), [drag-lint]DRagLint.Lint.MarkerHash.MarkerVerdict (DRagLint.Lint.MarkerHash.pas), [drag-lint]DRagLint.Lint.MarkerHash.MarkSuppresses (DRagLint.Lint.MarkerHash.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ReviewMarker.ExtendOrAppendReason (DRagLint.Lint.ReviewMarker.pas), [drag-lint]DRagLint.Lint.ReviewMarker.InsertIntoSegmented (DRagLint.Lint.ReviewMarker.pas), [drag-lint]DRagLint.LSP.Completion.MarkerReviews (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.RuleScope, [drag-lint]DRagLint.CLI.TeamExport, [drag-lint]DRagLint.FieldRepo.OrmGen, [drag-lint]DRagLint.FieldRepo.OrmHeaders, [drag-lint]DRagLint.FieldRepo.OrmTestGen, [drag-lint]DRagLint.Fix.Hygiene, [drag-lint]DRagLint.Lint.MarkerHash, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.ReviewMarker, [drag-lint]DRagLint.LSP.Completion</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReviewMarkers = class
  strict private
    /// <summary>1-based index just past the `//` that opens the line comment,
    /// skipping any `//` that occurs inside a string literal or a block
    /// comment; 0 when the line carries no line comment.</summary>
    /// <param name="ALineText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ReviewMarker.TReviewMarkers.InsertInto (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.RemoveFrom (DRagLint.Lint.ReviewMarker.pas)</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 49 lines (full implementation)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LineCommentStart(const ALineText: string): Integer; static;
    /// <summary>Splits the text following the `dl:ok` tag into the comma-separated
    /// rule list and the free-text reason, on whichever separator appears
    /// FIRST: a `--` that follows whitespace, or a `:`.</summary>
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ARules"><!-- drag-lint:auto type -->out string</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <remarks>
    /// Both forms are accepted because both are written by hand. The
    /// loser is left in the reason verbatim, so `-- see note: why` keeps its
    /// colon. Rule ids and the 4-hex @hash contain no colon, which is what
    /// makes the first colon unambiguous.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse (DRagLint.Lint.ReviewMarker.pas)</para>
    /// <para>Calls: Copy, Pos, System.SysUtils.CharInSet/2, System.SysUtils.Trim</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 43 lines (full implementation)</para>
    /// <para>Mutates: ARules (out), AReason (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SplitReason(const AText: string; out ARules, AReason: string); static;
    /// <summary>Renders `&lt;rule&gt;@&lt;hash&gt;`, or just `&lt;rule&gt;` when
    /// AHash is ''.</summary>
    /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHash"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: if AHash = '' then ARuleId.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.InsertInto (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.RemoveFrom (DRagLint.Lint.ReviewMarker.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RuleToken(const ARuleId, AHash: string): string; static;
    { The one comment-state walk behind MarkerBearingLines and
      BlockOpenAtLineStart: per line, whether a `//` reached in code state can
      carry a marker, and whether a brace or star-paren block is already open
      when the line begins. }
    /// <summary><!-- drag-lint:auto sum -->The one comment-state walk behind
    /// MarkerBearingLines and BlockOpenAtLineStart: per line, whether a `//` reached in
    /// code state can carry a marker, and whether a brace or star-paren block is already
    /// open when the line begins.</summary>
    /// <param name="ALines"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="ACanBear"><!-- drag-lint:auto type -->out TArray&lt;Boolean&gt;</param>
    /// <param name="AInBlockAtStart"><!-- drag-lint:auto type -->out TArray&lt;Boolean&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.MarkerBearingLines (DRagLint.Lint.ReviewMarker.pas)</para>
    /// <para>Calls: Copy, DRagLint.Lint.ReviewMarker.DocLineCarriesMarker, Odd, System.SysUtils.CharInSet/2, System.SysUtils.Trim</para>
    /// <para>Complexity: 33 (cyclomatic, outer body), 116 lines (full implementation)</para>
    /// <para>Mutates: AInBlockAtStart (out), ACanBear (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.DocLineCarriesMarker"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure ScanCommentState(const ALines: TArray<string>;
      out ACanBear, AInBlockAtStart: TArray<Boolean>); static;
  public
    /// <summary>For each line of a whole file, whether it BEGINS inside a
    /// brace or star-paren block comment opened on an earlier line.</summary>
    /// <param name="ALines">Every line of the file, in order, without terminators.</param>
    /// <returns>One flag per input line (0-based, line N is Result[N - 1]).</returns>
    /// <remarks>
    /// The same walk as <see cref="MarkerBearingLines"/> -- string literals
    /// open nothing, block state carries across lines. It feeds
    /// <see cref="EmbeddedMarkers"/>'s AStartsInComment, which cannot be derived
    /// from MarkerBearingLines: that is False for EVERY line without a live `//`,
    /// code lines included, and treating those as comment text reported a
    /// `dl:ok` quoted inside a string literal. Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Lint.ReviewMarker.TReviewMarkers.ScanCommentState</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.ScanCommentState"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BlockOpenAtLineStart(const ALines: TArray<string>): TArray<Boolean>; static;
    /// <summary>For each line of a whole file, whether a `dl:ok` on that line
    /// could be a REAL marker rather than prose ABOUT one.</summary>
    /// <param name="ALines">Every line of the file, in order, without terminators.</param>
    /// <returns>One flag per input line, same indexing (0-based array, so line N
    /// is Result[N - 1]).</returns>
    /// <remarks>
    /// WHY A WHOLE-FILE PASS AND NOT A PER-LINE TEST. LineCommentStart above
    /// already skips string literals and block comments that open AND close on
    /// the one line it is given, but a single line cannot know that a `{` on an
    /// EARLIER line is still open. `review-marker-unused` walks every line of
    /// every scanned file looking for the tag, so it hit exactly that: two
    /// findings on the unit that DEFINES the marker syntax, neither line
    /// carrying a marker --
    /// * a line inside this unit's own `{ }` header block whose text reads
    /// like code plus a trailing marker, and is entirely commented out;
    /// * a `///` doc-comment line quoting the marker grammar as an example.
    /// The rule said a marker "no longer matches any finding" on lines that
    /// never had one, and advised removing documentation.
    /// "IGNORE MARKERS IN COMMENTS" IS NOT THE TEST -- a real marker is ALWAYS
    /// in a comment. The discriminator is WHICH comment: a `//` reached in code
    /// state can carry one; a `{ }` or `(* *)` block cannot, and neither can a
    /// `///` doc comment.
    /// DELIBERATELY NOT CHECKED: whether code precedes the `//`. A real marker
    /// always trails code, so requiring it would be MORE correct -- and would
    /// also stop reporting a stranded own-line marker as unused, which is a
    /// behaviour change neither reported case needs. Both come out right on
    /// block state and `///` alone, so that is all this does.
    /// SCOPE, and why this is safe: consumed ONLY by the unused-marker
    /// reporter, never by the suppression path. Suppression is decided against
    /// a line that already carries a finding, so this cannot cause a real
    /// `dl:ok` to stop suppressing -- the failure mode that would return every
    /// suppressed finding across every project at once with no signal as to
    /// why. Gating suppression too is a separate, measured change.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus (DRagLint.Lint.ProjectRules.pas)</para>
    /// <para>Pure</para>
    /// <para>Calls: DRagLint.Lint.ReviewMarker.TReviewMarkers.ScanCommentState</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.ScanCommentState"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MarkerBearingLines(const ALines: TArray<string>): TArray<Boolean>; static;
    /// <summary>The line reduced to its code tokens: comments removed,
    /// whitespace dropped, identifiers lowercased, string-literal content kept
    /// verbatim and case-sensitive. Compiler directives (`{$...}`, `(*$...*)`)
    /// count as CODE, not comment -- `{$IFDEF A}` and `{$IFDEF B}` are different
    /// programs and must not share a hash.</summary>
    /// <param name="ALineText">One source line, without its line terminator.</param>
    /// <returns>The normalized token string; '' for a blank or comment-only line.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.EndsStatementOrHeader (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.IsInUsesClause (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.RuleScope.MarkedLine (DRagLint.CLI.RuleScope.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine (DRagLint.Lint.ReviewMarker.pas) (+1 more)</para>
    /// <para>Calls: System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Returns: SB.ToString</para>
    /// <para>Complexity: 34 (cyclomatic, outer body), 115 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NormalizeLine(const ALineText: string): string; static;
    /// <summary>4 lowercase hex characters over <see cref="NormalizeLine"/>.</summary>
    /// <param name="ALineText">One source line, without its line terminator.</param>
    /// <returns>Exactly 4 chars from [0-9a-f].</returns>
    /// <remarks>
    /// A staleness detector, not a security primitive: a collision keeps
    /// one changed line suppressed, which is the same failure mode as carrying no
    /// hash at all, and more characters buy only line noise.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.GenReviewed (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmHeaders.ReviewRegisterLine (DRagLint.FieldRepo.OrmHeaders.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow (DRagLint.Lint.ReviewMarker.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.InsertInto (DRagLint.Lint.ReviewMarker.pas)</para>
    /// <para>Calls: Copy, DRagLint.Lint.ReviewMarker.TReviewMarkers.NormalizeLine, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: LowerCase(Copy(THashSHA2.GetHashString(NormalizeLine(ALineText)), 1, 4))</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.NormalizeLine"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function HashLine(const ALineText: string): string; static;
    /// <summary>4 hex chars over a WINDOW of normalized lines starting at
    /// AStartIdx (0-based), rather than over one line.</summary>
    /// <param name="ALines">The whole file, as lines.</param>
    /// <param name="AStartIdx">0-based index of the anchor line.</param>
    /// <param name="AMaxLines">Hard cap on normalized lines consumed.</param>
    /// <returns>The 4-char hash, or HashLine's value when the window degenerates
    /// to a single line.</returns>
    /// <remarks>
    /// WHY THIS EXISTS. HashLine pins a marker to ONE line, which works only
    /// while that line carries content that can change. After bare-except moved
    /// its anchor to the `except` KEYWORD, every marker in every project hashed
    /// the single token `except` and came out identical (`@b112` x12 across two
    /// repos, where the same twelve previously held eight distinct hashes). A
    /// hash that cannot vary cannot go stale, so the marker verified forever no
    /// matter how the handler was rewritten -- the accountability property was
    /// gone while every count looked better.
    /// The window is bounded and stops after a line normalizing to `end`, so it
    /// covers the construct the reviewer actually accepted, not the file.
    /// 1.62 (Q162-8): an attribute-only anchor (`[Column('X')]`) widens too, over the run
    /// of attribute lines and the declaration they decorate, so changing the declaration
    /// makes the marker stale; markers stamped on such a line before 1.62 read stale once.
    /// KNOWN OVER-SENSITIVITY, ACCEPTED DELIBERATELY: NormalizeLine is a
    /// per-line function and cannot see that a `{` opened on an earlier line, so
    /// prose inside a multi-line comment within the window counts as content.
    /// That makes the hash change when a comment changes. It is the SAFE
    /// direction: the error can only make a marker go stale (loud, and the fix
    /// is to re-approve), never make one verify wrongly (silent). Threading
    /// block state here would mean a second implementation of what
    /// MarkerBearingLines already does; do that only if the noise is observed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.FindSupersededMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ApplyLineMarkers.SiteMarker (DRagLint.CLI.LintRun.pas) (+9 more)</para>
    /// <para>Calls: Copy, DRagLint.Lint.ReviewMarker.NormalizedIsAttributeOnly, DRagLint.Lint.ReviewMarker.NormalizedIsLoneKeyword, DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine, DRagLint.Lint.ReviewMarker.TReviewMarkers.NormalizeLine, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Returns: HashLine(ALines[AStartIdx]); LowerCase(Copy(THashSHA2.GetHashString(SB.ToString), 1, 4))</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 69 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.NormalizedIsAttributeOnly"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.NormalizedIsLoneKeyword"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.NormalizeLine"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function HashWindow(const ALines: TArray<string>; AStartIdx: Integer;
      AMaxLines: Integer = 6): string; static;
    /// <summary>Every `dl:ok` entry on the line, in written order.</summary>
    /// <param name="ALineText">One source line, without its line terminator.</param>
    /// <returns>[] when the line carries no marker. A `dl:ok` occurring inside a
    /// string literal is NOT a marker.</returns>
    /// <remarks>
    /// A line may carry several `// dl:ok` comments (`// dl:ok a -- one  // dl:ok b -- two`):
    /// each one is a marker with its own reason, entries in written order. A
    /// `dl:ok` inside a reason that is NOT led by its own `//` stays prose.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.FindSupersededMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.CircularUsesForFile.CycleReviewedAt (DRagLint.CLI.LintRun.pas) (+11 more)</para>
    /// <para>Calls: Copy, Default, DRagLint.Lint.ReviewMarker.NextLineCommentTag, DRagLint.Lint.ReviewMarker.TReviewMarkers.LineCommentStart, DRagLint.Lint.ReviewMarker.TReviewMarkers.SplitReason, Pos, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.NextLineCommentTag"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.LineCommentStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.SplitReason"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Parse(const ALineText: string): TArray<TReviewMarker>; static;
    /// <summary>Every `dl:ok` entry written ANYWHERE on the line -- inside a
    /// `{ }` or `(* *)` block, a `///` doc comment, or a `//` comment alike.</summary>
    /// <param name="ALineText">One source line, without its line terminator.</param>
    /// <param name="AStartsInComment">True when the line begins INSIDE a block
    /// comment opened on an earlier line (see <see cref="BlockOpenAtLineStart"/>)
    /// -- the whole line is then comment text. False (the default) reads the
    /// line from code state: a tag counts only inside a comment that opens on
    /// the line (`{`, `(*`, `//` or `///`), never inside a string literal.</param>
    /// <returns>[] when no qualifying `dl:ok` tag is found; otherwise the entries
    /// after the FIRST qualifying tag, split exactly as <see cref="Parse"/>
    /// splits them.</returns>
    /// <remarks>
    /// NOT A MARKER READER. Only a `//` line comment carries a live marker,
    /// and Parse is the only function that decides suppression. This exists for
    /// `review-marker-placeholder-hash`, which must SEE the markers that can
    /// never work -- a `dl:ok` in a brace comment suppresses nothing and was, until
    /// that rule, reported by nothing either. It also reads prose ABOUT markers
    /// (a doc comment quoting the grammar), so its callers must filter hard: the
    /// CLI reports an entry only when it names a known rule AND carries an
    /// all-zero hash. Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: Copy, DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse, Pos, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 47 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function EmbeddedMarkers(const ALineText: string;
      AStartsInComment: Boolean = False): TArray<TReviewMarker>; static;
    /// <summary>True when AHash is a PLACEHOLDER -- non-empty and made only of
    /// `0` characters, e.g. `@0000`.</summary>
    /// <param name="AHash">The hash as <see cref="Parse"/> returned it (lowercased).</param>
    /// <returns>False for '' (the hashless form, which is reported separately
    /// as unverifiable) and for any hash containing a non-zero character.</returns>
    /// <remarks>
    /// `0000` IS a value HashLine can produce, with probability 1 in 65536.
    /// This predicate cannot tell the two apart and does not try: the CLI asks
    /// it only AFTER the hash has failed to equal the line's real hash, and a
    /// hash that matches is honoured however it is spelled. Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.Fix.Hygiene.FixPlaceholderHash (DRagLint.Fix.Hygiene.pas)</para>
    /// <para>Returns: AHash &lt;&gt; ''</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsPlaceholderHash(const AHash: string): Boolean; static;
    /// <summary>True when AHash cannot be a computed hash at all: non-empty and
    /// not exactly 4 characters from [0-9a-f].</summary>
    /// <param name="AHash">The hash as <see cref="Parse"/> returned it (lowercased).</param>
    /// <returns>False for '' and for any 4-lowercase-hex value, `0000`
    /// included (see <see cref="IsPlaceholderHash"/>).</returns>
    /// <remarks>
    /// Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.Fix.Hygiene.FixPlaceholderHash (DRagLint.Fix.Hygiene.pas)</para>
    /// <para>Calls: System.SysUtils.CharInSet/2</para>
    /// <para>Returns: False</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsMalformedHash(const AHash: string): Boolean; static;
    /// <summary>Finds the `REVIEWED &lt;yyyy-mm-dd&gt;` stamp in a marker's
    /// reason and classifies it against a date and an age limit.</summary>
    /// <param name="AReason">The reason text (TReviewMarker.Reason).</param>
    /// <param name="AToday">The reference date; the CLI passes the system date.</param>
    /// <param name="AMaxAgeDays">Oldest acceptable stamp, in days. 0 or less
    /// disables the age check, so only presence and validity are required.</param>
    /// <param name="AStampDate">The stamp's date when one parsed; 0 otherwise.</param>
    /// <returns>rssMissing when the reason has no `REVIEWED` keyword;
    /// rssMalformed when it has the keyword but no valid yyyy-mm-dd date after
    /// it; rssFuture when the date is after AToday; rssExpired when it is more
    /// than AMaxAgeDays before AToday; rssCurrent otherwise.</returns>
    /// <remarks>
    /// THE STAMP SYNTAX (owner ruling OWN-7, 2026-09-23): the uppercase word
    /// `REVIEWED`, whitespace, an ISO date, anywhere in the reason:
    /// `// dl:ok concat-in-loop@1a2b -- REVIEWED 2026-09-23 the loop is bounded`.
    /// The keyword is CASE-SENSITIVE and must stand as a whole word, so ordinary
    /// prose ("reviewed, the loop is bounded") is never mistaken for a stamp. The
    /// FIRST occurrence is the one classified. FPFIX25-8: ONE lane tag may stand between the
    /// word and the date (`REVIEWED SLZ-S11 2026-11-22: why`): a letter, then letters, digits,
    /// `_`, `-` or `.`; a tag with no date after it (`REVIEWED TAG-1: why`) is still rssMalformed.
    /// The stamp lives in the `//` comment, which NormalizeLine drops, so adding
    /// or refreshing a stamp never changes the marker's @hash and never makes it
    /// stale -- pinned by ReviewMarkerTests R7/R7b and
    /// DLTester DLT.T4as3.ReviewMarkerReasonUnreviewed. Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Lint.ReviewMarker.TryParseIsoDateAt, Pos, System.SysUtils.CharInSet/2</para>
    /// <para>Returns: rssFuture; rssExpired; rssCurrent</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 33 lines (full implementation)</para>
    /// <para>Mutates: AStampDate (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TryParseIsoDateAt"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ReviewStamp(const AReason: string; AToday: TDate; AMaxAgeDays: Integer;
      out AStampDate: TDate): TReviewStampState; static;
    /// <summary>The marker body (without the leading `//`) recording ARuleId as
    /// reviewed on ALineText.</summary>
    /// <param name="ARuleId">Rule id being accepted.</param>
    /// <param name="ALineText">The line the marker will live on; hashed.</param>
    /// <param name="AReason">Optional free text; omitted from the result when ''.</param>
    /// <returns>e.g. `dl:ok bare-except@7f3a -- rethrown by the caller`.</returns>
    /// <remarks>
    /// THE single place a marker is ever formatted. The LSP code action
    /// and the Delphi IDE plugin panel must both come through here rather than
    /// building the text a second time.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine, DRagLint.Lint.ReviewMarker.TReviewMarkers.RuleToken, System.SysUtils.Trim</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.RuleToken"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FormatMarker(const ARuleId, ALineText, AReason: string): string; static;
    /// <summary>ALineText with the `dl:ok` entry for ARuleId removed. The
    /// inverse of InsertInto, for superseding a review rather than adding a
    /// second one beside it.</summary>
    /// <param name="ALineText">One source line, without its line terminator.</param>
    /// <param name="ARuleId">Rule id whose entry is removed; matched case-insensitively.</param>
    /// <returns>The rewritten line. ALineText UNCHANGED when the line carries no
    /// marker for ARuleId -- an unchanged result is how the caller learns this
    /// was a no-op.</returns>
    /// <remarks>
    /// Every surviving entry is re-emitted verbatim, hash included, so
    /// removing one review can neither validate nor invalidate another. When the
    /// last entry goes the `dl:ok` comment goes too, and the `//` with it if that
    /// comment held nothing else. Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.FindSupersededMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.RuleScope.MarkerInForm (DRagLint.CLI.RuleScope.pas), DRagLint.CLI.RuleScope.RunLineScope (DRagLint.CLI.RuleScope.pas), DRagLint.CLI.TeamExport.FingerprintTexts (DRagLint.CLI.TeamExport.pas)</para>
    /// <para>Calls: Copy, DRagLint.Lint.ReviewMarker.TReviewMarkers.LineCommentStart, DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse, DRagLint.Lint.ReviewMarker.TReviewMarkers.RuleToken, Pos, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TrimRight, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: ALineText; TrimRight(Copy(ALineText, 1, CStart - 3)); TrimRight(Prefix); TrimRight(Prefix + Body)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 70 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.LineCommentStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.RuleToken"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RemoveFrom(const ALineText, ARuleId: string): string; static;
    /// <summary>AReason without its `REVIEWED &lt;yyyy-mm-dd&gt;` stamp and the one separator that
    /// held it; a reason with no well-formed stamp comes back trimmed and otherwise unchanged.</summary>
    /// <param name="AReason">A dl:ok marker reason, as Parse returns it.</param>
    /// <returns>The reason, unstamped and trimmed.</returns>
    /// <remarks>
    /// The same strip InsertInto applies when it re-hashes an entry (L3: a re-hash is not
    /// a re-review); `allow` uses it when it MOVES a superseded marker's reason to the anchor line,
    /// so the reviewer's text survives and only the vouching date goes. Pure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.Lint.ReviewMarker.ExtendOrAppendReason (DRagLint.Lint.ReviewMarker.pas)</para>
    /// <para>Calls: DRagLint.Lint.ReviewMarker.StripReviewStamp</para>
    /// <para>Returns: StripReviewStamp(AReason)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.StripReviewStamp"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.FormatMarker"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function WithoutReviewStamp(const AReason: string): string; static;
    /// <summary>ALineText with a `dl:ok` entry for ARuleId recorded at the
    /// current hash: appended as a new marker, merged into the line's existing
    /// one, or -- when that entry's hash is stale -- re-hashed. A re-hash DROPS
    /// any `REVIEWED yyyy-mm-dd` stamp from the kept reason (a re-hash is not a
    /// re-review; see ReviewMarkerTests TestRehashDropsStamp). An entry whose
    /// hash still matches returns ALineText byte-identical.</summary>
    /// <param name="ALineText">One source line, without its line terminator.</param>
    /// <param name="ARuleId">Rule id being accepted.</param>
    /// <param name="AReason">Optional free text. An existing reason is preserved,
    /// minus any REVIEWED stamp when the entry is re-hashed.</param>
    /// <param name="AHashOverride"><!-- drag-lint:auto type -->const string = ''</param>
    /// <param name="AReplaceReason">True (`allow --reason`, 1.52): AReason REPLACES the marker's reason,
    /// stamp included -- the human who passes it is the re-review -- and an entry whose hash still matches
    /// is rewritten when its reason differs. Only a marker that records ARuleId ALONE is replaced; on a
    /// marker shared with other rules AReason is appended with '; ' (once), so a neighbour's reviewed
    /// reason is never dropped (v1523). False (default): the existing reason wins, as above.</param>
    /// <returns>The whole new line: 7-bit ASCII, no trailing whitespace, original
    /// indentation and code untouched.</returns>
    /// <remarks>
    /// Idempotent only when the review is still valid: a rule already
    /// recorded with a hash matching the current line returns ALineText
    /// byte-identical. A rule recorded with a STALE hash -- or with none at all --
    /// has that one entry re-hashed to the line as it now stands, which is how a
    /// human re-accepts a review after the code moved on. Neighbouring markers
    /// keep their own hashes, stale ones included: re-validating a review of code
    /// nobody re-examined is the failure this design exists to prevent. The marker
    /// is a comment, so the hash it stores is unaffected by its own
    /// insertion.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.RuleScope.MarkedLine (DRagLint.CLI.RuleScope.pas), DRagLint.Lint.ReviewMarker.InsertIntoSegmented (DRagLint.Lint.ReviewMarker.pas), DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions (DRagLint.LSP.Completion.pas)</para>
    /// <para>Calls: Copy, DRagLint.Lint.ReviewMarker.ExtendOrAppendReason, DRagLint.Lint.ReviewMarker.InsertIntoSegmented, DRagLint.Lint.ReviewMarker.StripReviewStamp, DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine, DRagLint.Lint.ReviewMarker.TReviewMarkers.LineCommentStart, DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse, DRagLint.Lint.ReviewMarker.TReviewMarkers.RuleToken, Pos, System.StrUtils.IndexStr (+6 more)</para>
    /// <para>Returns: TrimRight(Result); TrimRight(Prefix + Body)</para>
    /// <para>Complexity: 26 (cyclomatic, outer body), 105 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.ExtendOrAppendReason"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.InsertIntoSegmented"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.StripReviewStamp"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashLine"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.LineCommentStart"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function InsertInto(const ALineText, ARuleId, AReason: string;
      const AHashOverride: string = ''; AReplaceReason: Boolean = False): string; static;
    /// <summary>True when the legacy `// drag-lint:ignore [&lt;rule-id&gt; ...]`
    /// directive on the line covers ARuleId: bare, it covers every rule; with a
    /// list, only the rules named (space, comma or tab separated).</summary>
    /// <param name="ALineText">One source line, without its line terminator.</param>
    /// <param name="ARuleId">The finding's rule id; compared case-insensitively.</param>
    /// <returns>False when the line carries no directive after a `//`.</returns>
    /// <remarks>
    /// Deliberately the original NAIVE scan (first `//`, then the tag
    /// anywhere after it): tightening it would change what existing projects
    /// suppress. Pure.
    /// <!-- drag-lint:auto -->---------------------------------------------------------------------------
    /// Suppression -- the predicate ApplyLineMarkers (CLI) and BuildDiagnostics (LSP) share, so the
    /// gutter and `lint` cannot disagree about a marked line.
    /// ---------------------------------------------------------------------------
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.CircularUsesForFile.CycleReviewedAt (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ReviewedCycleMemberFindings (DRagLint.CLI.LintRun.pas), DRagLint.Lint.MarkerHash.IgnoredByDirective (DRagLint.Lint.MarkerHash.pas), DRagLint.Lint.ReviewMarker.TReviewMarkers.Suppresses (DRagLint.Lint.ReviewMarker.pas)</para>
    /// <para>Calls: Copy, Pos, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Returns: False</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IgnoreDirectiveCovers(const ALineText, ARuleId: string): Boolean; static;
    /// <summary>The suppression predicate of the CLI's ApplyLineMarkers, as a
    /// pure function: True when a finding of ARuleId spanning
    /// AStartLine..AEndLine is dropped by a marker in its file.</summary>
    /// <param name="ALines">The finding's file, one entry per line (the live
    /// buffer for the LSP, the disk file for the CLI).</param>
    /// <param name="ARuleId">The finding's rule id; compared case-insensitively.</param>
    /// <param name="AStartLine">1-based anchor line of the finding.</param>
    /// <param name="AEndLine">1-based last line; a value below AStartLine or past
    /// the file is treated as AStartLine.</param>
    /// <param name="AExpectedHash">The hash a marker must carry to verify --
    /// DRagLint.Lint.RuleCatalog.MarkerExpectedHash (the window hash, with the
    /// metric folded in for a routine-metric rule). Passed in, not computed here,
    /// so this unit stays pure and mirror-safe.</param>
    /// <returns>True when (1) IgnoreDirectiveCovers holds on AStartLine, or (2)
    /// a `dl:ok` marker for ARuleId on any line of the span carries no hash or
    /// carries AExpectedHash. Only the FIRST marker for the rule on each line is
    /// consulted, exactly as ApplyLineMarkers does. A placeholder, malformed or
    /// stale hash suppresses nothing. False when AStartLine is outside ALines.</returns>
    /// <remarks>
    /// Excludes the duplicate-code PAIR rule: the partner-site check (a marker on RelatedLine) needs the finding, so callers apply it themselves after this. The REPORTER side of ApplyLineMarkers -- the unused, stale,
    /// placeholder and reason hints -- stays CLI-only; this answers only "is
    /// this finding suppressed". Pure; thread-safe.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.MarkerHash.MarkSuppresses (DRagLint.Lint.MarkerHash.pas)</para>
    /// <para>Calls: DRagLint.Lint.ReviewMarker.TReviewMarkers.IgnoreDirectiveCovers, DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse, System.SysUtils.SameText/2</para>
    /// <para>Returns: False</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 19 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.IgnoreDirectiveCovers"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.BlockOpenAtLineStart"/>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.EmbeddedMarkers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Suppresses(const ALines: TArray<string>; const ARuleId: string;
      AStartLine, AEndLine: Integer; const AExpectedHash: string): Boolean; static;
  end;

const
  /// <summary>The marker tag. Short, greppable, 7-bit ASCII.</summary>
  REVIEW_MARK = 'dl:ok';
  /// <summary>Separator between the rule list and the free-text reason.</summary>
  REVIEW_REASON_SEP = '--';
  /// <summary>The shared-unit marker tag. Same family as dl:ok.</summary>
  SHARED_MARK = 'dl:shared';
  /// <summary>Default age limit, in days, of a `REVIEWED` stamp before
  /// `review-marker-reason-unreviewed` asks for a re-review. Overridden per
  /// project by the rule's threshold in drag-lint-lint.json.</summary>
  REVIEW_STAMP_DEFAULT_MAX_AGE_DAYS = 180;

implementation

uses
  System.SysUtils,
  System.RegularExpressions, System.StrUtils;

{ ---------------------------------------------------------------------------
  Normalisation
  --------------------------------------------------------------------------- }

class function TReviewMarkers.NormalizeLine(const ALineText: string): string;  // dl:ok cyclomatic-complexity@8d7b, cognitive-complexity@261b -- REVIEWED 2026-11-21 SLZ-S05: measured 82 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
var
  SB  : TStringBuilder;
  I   : Integer       ;
  Len : Integer       ;
  C   : Char          ;
begin
  SB:= TStringBuilder.Create(Length(ALineText));
  try
    I  := 1;
    Len:= Length(ALineText);
    while I <= Len do
    begin
      C:= ALineText[I];

      { String literal: content is preserved VERBATIM, including case. Delphi
        identifiers are case-insensitive but literal content is not, so
        lowercasing here would let 'Abc' and 'abc' share a hash. }
      if C = '''' then
      begin
        SB.Append(C);
        Inc(I);
        while I <= Len do
        begin
          SB.Append(ALineText[I]);
          if ALineText[I] = '''' then
          begin
            { A doubled quote is an escaped quote, not the end of the literal. }
            if (I < Len) and (ALineText[I + 1] = '''') then
            begin
              SB.Append('''');
              Inc(I, 2);
              Continue;
            end;
            Inc(I);
            Break;
          end;
          Inc(I);
        end;
        Continue;
      end;

      { Line comment: everything to end of line is excluded. This is what makes
        the marker able to describe the line it sits on. }
      if (C = '/') and (I < Len) and (ALineText[I + 1] = '/') then Break;

      { Brace form: a directive is code, a comment is not. }
      if C = '{' then
      begin
        if (I < Len) and (ALineText[I + 1] = '$') then
        begin
          while (I <= Len) and (ALineText[I] <> '}') do
          begin
            if not CharInSet(ALineText[I], [' ', #9]) then SB.Append(LowerCase(ALineText[I]));
            Inc(I);
          end;
          if I <= Len then SB.Append('}');
          Inc(I);
        end
        else
        begin
          while (I <= Len) and (ALineText[I] <> '}') do Inc(I);
          Inc(I);
        end;
        Continue;
      end;

      { Parenthesised form, same split. }
      if (C = '(') and (I < Len) and (ALineText[I + 1] = '*') then
      begin
        if (I + 2 <= Len) and (ALineText[I + 2] = '$') then
        begin
          while I <= Len do
          begin
            if (ALineText[I] = '*') and (I < Len) and (ALineText[I + 1] = ')') then
            begin
              SB.Append('*)');
              Inc(I, 2);
              Break;
            end;
            if not CharInSet(ALineText[I], [' ', #9]) then SB.Append(LowerCase(ALineText[I]));
            Inc(I);
          end;
        end
        else
        begin
          Inc(I, 2);
          while I <= Len do
          begin
            if (ALineText[I] = '*') and (I < Len) and (ALineText[I + 1] = ')') then
            begin
              Inc(I, 2);
              Break;
            end;
            Inc(I);
          end;
        end;
        Continue;
      end;

      { Whitespace dropped, so reindentation and interior alignment do not
        invalidate a review -- YADF changes both by design. }
      if CharInSet(C, [' ', #9]) then
      begin
        Inc(I);
        Continue;
      end;

      SB.Append(LowerCase(C));
      Inc(I);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

class function TReviewMarkers.HashLine(const ALineText: string): string;
begin
  Result:= LowerCase(Copy(THashSHA2.GetHashString(NormalizeLine(ALineText)), 1, 4));  // dl:ok magic-literal@501b -- REVIEWED 2026-11-21 SLZ-S05: literal 1,4; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
end;

{ True when the normalized line is a single Delphi keyword (optionally with a
  trailing ';'). Such a line is identical in every file that contains it, so a
  hash over it alone can never go stale. NormalizeLine has already stripped
  comments and whitespace and lowercased, so this is a plain set test. }
function NormalizedIsLoneKeyword(const ANorm: string): Boolean;
const
  LONE: array[0..10] of string = (
    'except', 'finally', 'try', 'begin', 'end', 'else', 'do', 'then',
    'repeat', 'of', 'asm');
var
  S: string;
  K: string;
begin
  S:= ANorm;
  if (S <> '') and (S[Length(S)] = ';') then S:= Copy(S, 1, Length(S) - 1);
  for K in LONE do
    if S = K then Exit(True);
  Result:= False;
end;

{ True when the normalized line is an attribute and nothing else: `[...]` with no
  code after the closing bracket (Q162-8). Such a line repeats verbatim on every
  declaration that carries the attribute, so a hash over it alone cannot go stale. }
function NormalizedIsAttributeOnly(const ANorm: string): Boolean;
begin
  Result:= (Length(ANorm) > 2) and (ANorm[1] = '[') and (ANorm[Length(ANorm)] = ']');
end;

class function TReviewMarkers.HashWindow(const ALines: TArray<string>;
  AStartIdx: Integer; AMaxLines: Integer): string;
var
  SB   : TStringBuilder;
  I    : Integer       ;
  Taken: Integer       ;
  N    : string        ;
  AttrMode: Boolean;
begin
  if (AStartIdx < 0) or (AStartIdx > High(ALines)) then Exit(HashLine(''));

  { WIDEN ONLY WHERE THE LINE CANNOT CARRY A HASH -- i.e. when the anchor
    normalizes to a LONE KEYWORD.

    The first cut of this widened unconditionally, and that is a corpus-wide
    churn event, not a fix: every marker for every rule in every project changes
    hash at once. Measured on the four consumer projects -- review-marker-stale
    went 0/0/0/0 -> 102/128/114/49 and the totals 6/6/9/44 -> 232/299/263/152,
    because ~390 markers anchored on ordinary STATEMENTS were invalidated to
    repair twelve anchored on a keyword.

    A statement line already varies with the code, so HashLine is exactly right
    for it and must keep returning the same value it always has. Only an anchor
    like `except` -- one invariant token, the same in every file forever -- needs
    the construct behind it to make the hash mean anything.

    So the widening is CONDITIONAL and the condition is a property of the line,
    not a list of rule ids: any rule that anchors on a bare keyword gets this
    automatically, including the sibling keyword-anchored rules (empty-except,
    empty-finally, empty-on-handler, empty-conditional, empty-loop-body,
    empty-case-branch), and no rule that anchors on real code is disturbed. }
  { Q162-8 (1.62): an attribute-only anchor is widened the same way, over the run of
    attribute lines AND the declaration they decorate, so a change to the
    declaration makes the marker stale. A statement anchor is untouched. }
  AttrMode:= NormalizedIsAttributeOnly(NormalizeLine(ALines[AStartIdx]));
  if (not AttrMode) and (not NormalizedIsLoneKeyword(NormalizeLine(ALines[AStartIdx]))) then
    Exit(HashLine(ALines[AStartIdx]));

  SB:= TStringBuilder.Create;
  try
    Taken:= 0;
    I    := AStartIdx;
    while (I <= High(ALines)) and (Taken < AMaxLines) do
    begin
      N:= NormalizeLine(ALines[I]);
      { Blank and comment-only lines contribute nothing. Skipping them rather
        than counting them keeps the window anchored to CODE, so reformatting or
        commenting inside the handler does not shrink what is covered. }
      if N <> '' then
      begin
        SB.Append(N);
        SB.Append(#10);
        Inc(Taken);
        { Stop AFTER the construct's terminator, never before it: `end` is part
          of what was reviewed. Guarded on Taken > 1 so an anchor line that is
          itself an `end` cannot terminate the window at once and collapse this
          back to a single-line hash -- which is the exact failure being fixed. }
        if AttrMode then
        begin
          if not NormalizedIsAttributeOnly(N) then Break;
        end
        else if (Taken > 1) and ((N = 'end') or (N = 'end;')) then Break;
      end;
      Inc(I);
    end;
    Result:= LowerCase(Copy(THashSHA2.GetHashString(SB.ToString), 1, 4));  // dl:ok magic-literal@7ceb -- REVIEWED 2026-11-21 SLZ-S05: literal 1,4; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
  finally
    SB.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  Parsing
  --------------------------------------------------------------------------- }

{ True when a `///` doc-comment line carries a REAL trailing marker, as in
  `/// <exception cref="E">x</exception>  // dl:ok doc-drift@7f20 -- why`
  (v163 B4: such a line was always treated as prose, so an UNUSED marker there
  was never reported). Prose QUOTING the grammar stays prose: the tag's `//`
  must be preceded by a blank and sit outside a backtick code span (an even
  number of backticks before it). AFrom is the 1-based position of the
  leading `///`. }
function DocLineCarriesMarker(const ALine: string; AFrom: Integer): Boolean;
var
  I, J, Ticks: Integer;
  SlashPair, NotTriple: Boolean;
begin
  Result:= False;
  Ticks := 0;
  for I:= AFrom + Length('///') to Length(ALine) - 1 do
  begin
    if ALine[I] = '`' then Inc(Ticks);
    SlashPair:= (ALine[I] = '/') and (ALine[I + 1] = '/') and CharInSet(ALine[I - 1], [' ', #9]);
    NotTriple:= (I + 2 > Length(ALine)) or (ALine[I + 2] <> '/');
    if SlashPair and NotTriple and (not Odd(Ticks)) then
    begin
      J:= I + 2;
      while (J <= Length(ALine)) and CharInSet(ALine[J], [' ', #9]) do Inc(J);
      if SameText(Copy(ALine, J, Length(REVIEW_MARK)), REVIEW_MARK) then Exit(True);
    end;
  end;
end;
class function TReviewMarkers.MarkerBearingLines(const ALines: TArray<string>): TArray<Boolean>;
var
  Ignored: TArray<Boolean>;
begin
  ScanCommentState(ALines, Result, Ignored);
end;

class function TReviewMarkers.BlockOpenAtLineStart(const ALines: TArray<string>): TArray<Boolean>;
var
  Ignored: TArray<Boolean>;
begin
  ScanCommentState(ALines, Ignored, Result);
end;

class procedure TReviewMarkers.ScanCommentState(const ALines: TArray<string>;
  out ACanBear, AInBlockAtStart: TArray<Boolean>);
var
  LI, I, Len : Integer;
  { Named in prose, not shown: a closing brace inside a braced comment ends it
    early. That is the same trap DRagLint.Lint.SharedUnit's header records
    paying for, and writing these two comments the obvious way cost a build
    here too. }
  InBrace    : Boolean; { brace comment     -- spans lines }
  InParen    : Boolean; { star-paren comment -- spans lines }
  Line       : string ;
  CanBear    : Boolean;
  InMulti    : Boolean; { inside a ''' multi-line string literal -- spans lines }
  MultiQuotes: Integer; { the quote count that opened it, and closes it }
  Quotes     : Integer;
  J          : Integer;
const
  MULTI_STRING_MIN_QUOTES = 3; { ''' opens a multi-line string; '' is one escaped quote }
begin
  SetLength(ACanBear, Length(ALines));
  SetLength(AInBlockAtStart, Length(ALines));
  { Block-comment state is the whole point: it is carried ACROSS lines. String
    and `//` state are not -- neither can span a line in Object Pascal -- so both
    are re-initialised per line below. }
  InBrace:= False;
  InParen:= False;
  InMulti:= False;
  MultiQuotes:= 0;
  for LI:= 0 to High(ALines) do
  begin
    AInBlockAtStart[LI]:= InBrace or InParen;
    Line   := ALines[LI];
    Len    := Length(Line);
    CanBear:= False;
    I      := 1;
    { 1.66 INPROC: a Delphi 12+ multi-line string (an odd run of 3+ quotes ending its line)
      runs until a line whose first non-blank characters are the same quote run. Its lines
      are TEXT: a `// dl:ok` or a brace in them is neither a marker nor a comment. }
    if InMulti then
    begin
      J:= 1;
      while (J <= Len) and CharInSet(Line[J], [' ', #9]) do Inc(J);
      Quotes:= 0;
      while (J + Quotes <= Len) and (Line[J + Quotes] = '''') do Inc(Quotes);
      if Quotes < MultiQuotes then
      begin
        ACanBear[LI]:= False;
        Continue;
      end;
      InMulti:= False;
      I:= J + MultiQuotes;
    end;
    while I <= Len do
    begin
      if InBrace then
      begin
        if Line[I] = '}' then InBrace:= False;
        Inc(I);
        Continue;
      end;
      if InParen then
      begin
        if (Line[I] = '*') and (I < Len) and (Line[I + 1] = ')') then
        begin
          InParen:= False;
          Inc(I, 2);
          Continue;
        end;
        Inc(I);
        Continue;
      end;
      { A string literal, so a `//` or `{` inside one opens nothing. A doubled
        quote just re-opens the literal on the next pass -- same net state. }
      if Line[I] = '''' then
      begin
        Quotes:= 0;
        while (I + Quotes <= Len) and (Line[I + Quotes] = '''') do Inc(Quotes);
        if (Quotes >= MULTI_STRING_MIN_QUOTES) and Odd(Quotes) and (Trim(Copy(Line, I + Quotes, MaxInt)) = '') then
        begin
          InMulti    := True;
          MultiQuotes:= Quotes;
          Break;
        end;
        Inc(I);
        while I <= Len do
        begin
          if Line[I] = '''' then begin Inc(I);
          Break; end;
          Inc(I);
        end;
        Continue;
      end;
      if Line[I] = '{' then begin InBrace:= True;
      Inc(I);
      Continue; end;
      if (Line[I] = '(') and (I < Len) and (Line[I + 1] = '*') then
      begin
        InParen:= True;
        Inc(I, 2);
        Continue;
      end;
      if (Line[I] = '/') and (I < Len) and (Line[I + 1] = '/') then
      begin
        { `///` is a DocInsight doc comment -- prose, and the home of the quoted
          grammar example that produced one of the two false positives. A `//`
          reached here is in code state and can carry a real marker. Either way
          the rest of the line is comment, so block state cannot change again and
          the line is done. }
        CanBear:= not ((I + 2 <= Len) and (Line[I + 2] = '/'))
          or DocLineCarriesMarker(Line, I);
        Break;
      end;
      Inc(I);
    end; // while
    ACanBear[LI]:= CanBear;
  end; // for
end;

class function TReviewMarkers.LineCommentStart(const ALineText: string): Integer;
var
  I  : Integer;
  Len: Integer;
begin
  Result:= 0;
  I  := 1;
  Len:= Length(ALineText);
  while I <= Len do
  begin
    { Skip string literals -- a '//' inside one opens no comment, which is
      exactly the case a bare Pos() gets wrong. }
    if ALineText[I] = '''' then
    begin
      Inc(I);
      while I <= Len do
      begin
        if ALineText[I] = '''' then
        begin
          if (I < Len) and (ALineText[I + 1] = '''') then begin Inc(I, 2);
          Continue; end;
          Inc(I);
          Break;
        end;
        Inc(I);
      end;
      Continue;
    end;
    if (ALineText[I] = '/') and (I < Len) and (ALineText[I + 1] = '/') then Exit(I + 2);
    { A '//' inside a block comment opens nothing either. }
    if ALineText[I] = '{' then
    begin
      while (I <= Len) and (ALineText[I] <> '}') do Inc(I);
      Inc(I);
      Continue;
    end;
    if (ALineText[I] = '(') and (I < Len) and (ALineText[I + 1] = '*') then
    begin
      Inc(I, 2);
      while I <= Len do
      begin
        if (ALineText[I] = '*') and (I < Len) and (ALineText[I + 1] = ')') then begin Inc(I, 2);
        Break; end;
        Inc(I);
      end;
      Continue;
    end;
    Inc(I);
  end;
end;

class procedure TReviewMarkers.SplitReason(const AText: string; out ARules, AReason: string);
var
  I       : Integer;
  DashPos : Integer;
  ColonPos: Integer;
begin
  ARules := AText;
  AReason:= '';

  DashPos:= 0;
  for I:= 1 to Length(AText) - 1 do
    if (AText[I] = '-') and (AText[I + 1] = '-') and
       ((I = 1) or CharInSet(AText[I - 1], [' ', #9])) then
    begin
      { Preceded by whitespace, so a hyphenated rule id such as 'bare-except'
        cannot be mistaken for the separator. }
      DashPos:= I;
      Break;
    end;

  { A colon separates the rules from the prose too. Nothing to the LEFT of a
    separator can legally contain one -- rule ids and the 4-hex @hash are both
    colon-free -- so the first colon is unambiguous.

    This form is accepted because people write it and it used to fail SILENTLY:
    the whole tail became the rule list, the named rule did not exist, and the
    marker suppressed nothing while reading as a review. DataCopy hit it on 11
    sites. See the review-marker-malformed block in DRagLint.CLI. }
  ColonPos:= Pos(':', AText);

  { WHICHEVER SEPARATOR COMES FIRST WINS, so the other one is ordinary prose:
    `-- see note: it is rethrown` keeps its colon, and `: rethrown -- by the
    caller` keeps its dashes. }
  if (ColonPos > 0) and ((DashPos = 0) or (ColonPos < DashPos)) then
  begin
    ARules := Copy(AText, 1, ColonPos - 1);
    AReason:= Trim(Copy(AText, ColonPos + 1, MaxInt));
  end
  else if DashPos > 0 then
  begin
    ARules := Copy(AText, 1, DashPos - 1);
    AReason:= Trim(Copy(AText, DashPos + 2, MaxInt));
  end;
end;

{ 1-based position of the first `//` in AText that is followed (after optional
  blanks) by a `dl:ok` tag, or 0. Parse uses it to split a line that carries
  more than one `// dl:ok` comment. }
{ ALLOWREASON (2.2): the shared-marker reason (`; `-joined, one segment per reviewer) meets a new --reason. When the new text
  EXTENDS a segment already there (starts with it and carries on at a word boundary: `a, b` then `a, b, c`), that segment is
  replaced, so the old text is not printed twice. Every other segment stays verbatim, and a reason that extends nothing is
  appended (INT-W2b: a neighbour rule's review is never dropped). The new text contains the replaced one, so nothing is lost. }
function ExtendOrAppendReason(const AReason, ANewReason: string): string;
var
  Segs   : TArray<string>;
  SegText: string         ;
  NewText: string         ;
begin
  Segs   := AReason.Split(['; ']);
  NewText:= TReviewMarkers.WithoutReviewStamp(ANewReason);
  for var K: Integer:= 0 to High(Segs) do
  begin
    { ALLOWREASON23: compared WITHOUT the REVIEWED stamp, so the same text re-stamped with a newer date replaces the segment. }
    SegText:= TReviewMarkers.WithoutReviewStamp(Segs[K]);
    if (SegText <> '') and NewText.StartsWith(SegText) and
       ((Length(NewText) = Length(SegText)) or CharInSet(NewText[Length(SegText) + 1], [',', ';', ' ', '.', ':'])) then
    begin
      Segs[K]:= ANewReason;
      Exit(string.Join('; ', Segs));
    end;
  end;
  Result:= AReason + '; ' + ANewReason;
end;

function NextLineCommentTag(const AText: string): Integer;
var
  Lower: string;
  I    : Integer;
  J    : Integer;
begin
  Result:= 0;
  Lower := LowerCase(AText);
  for I:= 1 to Length(Lower) - 1 do
    if (Lower[I] = '/') and (Lower[I + 1] = '/') then
    begin
      J:= I + 2;
      while (J <= Length(Lower)) and CharInSet(Lower[J], [' ', #9, '/']) do Inc(J);
      if Copy(Lower, J, Length(REVIEW_MARK)) = REVIEW_MARK then Exit(I);
    end;
end;

class function TReviewMarkers.Parse(const ALineText: string): TArray<TReviewMarker>;
var
  CStart : Integer         ;
  Comment: string          ;
  TagPos : Integer         ;
  Rest   : string          ;
  Rules  : string          ;
  Reason : string          ;
  Part   : string          ;
  AtPos  : Integer         ;
  M      : TReviewMarker   ;
  NextTag: Integer         ;
  Segment: string          ;
begin
  Result:= nil;
  CStart:= LineCommentStart(ALineText);
  if CStart = 0 then Exit;

  Comment:= Copy(ALineText, CStart, MaxInt);
  TagPos := Pos(REVIEW_MARK, LowerCase(Comment));
  if TagPos = 0 then Exit;

  Rest:= Copy(Comment, TagPos + Length(REVIEW_MARK), MaxInt);
  while Rest <> '' do
  begin
    { A further `// dl:ok` on the same line opens a SECOND marker (W5-B): before,
      it was read as prose inside the first marker's reason, so its rules were
      silently never honoured. Only a tag led by its own `//` counts -- a bare
      `dl:ok` inside a reason stays prose. }
    NextTag:= NextLineCommentTag(Rest);
    if NextTag > 0 then
    begin
      Segment:= Copy(Rest, 1, NextTag - 1);
      Rest   := Copy(Rest, NextTag, MaxInt);
      Rest   := Copy(Rest, Pos(REVIEW_MARK, LowerCase(Rest)) + Length(REVIEW_MARK), MaxInt);
    end
    else
    begin
      Segment:= Rest;
      Rest   := '';
    end;
    SplitReason(Segment, Rules, Reason);

    for Part in Rules.Split([',']) do
    begin
      M:= Default(TReviewMarker);
      M.Reason:= Reason;
      AtPos:= Pos('@', Part);
      if AtPos > 0 then
      begin
        M.RuleId:= Trim(Copy(Part, 1, AtPos - 1));
        M.Hash  := LowerCase(Trim(Copy(Part, AtPos + 1, MaxInt)));
      end
      else
        M.RuleId:= Trim(Part);
      if M.RuleId <> '' then Result:= Result + [M];
    end;
  end;
end;

class function TReviewMarkers.EmbeddedMarkers(const ALineText: string;
  AStartsInComment: Boolean): TArray<TReviewMarker>;
var
  TagPos : Integer;
  I, Len : Integer;
  InLit  : Boolean;
  InBrace: Boolean;
  InParen: Boolean;
  InLineCmt : Boolean;
begin
  TagPos:= 0;
  if AStartsInComment then
    TagPos:= Pos(REVIEW_MARK, LowerCase(ALineText))
  else
  begin
    { From code state, a tag counts only where a comment has opened and no
      string literal is open: a quoted brace-and-tag is data, not a comment.
      A doubled quote closes and reopens the literal, which is exactly its
      meaning, so plain toggling is correct. }
    InLit    := False;
    InBrace  := False;
    InParen  := False;
    InLineCmt:= False;
    Len:= Length(ALineText);
    I:= 1;
    while (I <= Len) and (TagPos = 0) do
    begin
      if InLineCmt or InBrace or InParen then
      begin
        if InBrace and (ALineText[I] = '}') then InBrace:= False
        else if InParen and (ALineText[I] = '*') and (I < Len) and (ALineText[I + 1] = ')') then InParen:= False
        else if SameText(Copy(ALineText, I, Length(REVIEW_MARK)), REVIEW_MARK) then TagPos:= I;
      end
      else if InLit then
        InLit:= ALineText[I] <> ''''
      else if ALineText[I] = '''' then InLit:= True
      else if ALineText[I] = '{' then InBrace:= True
      else if (ALineText[I] = '(') and (I < Len) and (ALineText[I + 1] = '*') then InParen:= True
      else if (ALineText[I] = '/') and (I < Len) and (ALineText[I + 1] = '/') then InLineCmt:= True;
      Inc(I);
    end;
  end;
  if TagPos = 0 then Exit(nil);
  { Re-use Parse rather than a second splitter: re-open the tail as if it were a
    `//` comment, so the rule list, @hash and reason come out byte-for-byte the
    way a live marker's would. }
  Result:= Parse('//' + Copy(ALineText, TagPos, MaxInt));
end;

class function TReviewMarkers.IsPlaceholderHash(const AHash: string): Boolean;
var
  C: Char;
begin
  Result:= AHash <> '';
  for C in AHash do
    if C <> '0' then Exit(False);
end;

class function TReviewMarkers.IsMalformedHash(const AHash: string): Boolean;
const
  HASH_LEN = 4;
var
  C: Char;
begin
  if AHash = '' then Exit(False);
  if Length(AHash) <> HASH_LEN then Exit(True);
  Result:= False;
  for C in AHash do
    if not CharInSet(C, ['0'..'9', 'a'..'f']) then Exit(True);
end;

{ Whether AText holds an ISO yyyy-mm-dd date starting at AFrom, and that date.
  Digits are checked one by one -- TryStrToInt alone would take ' 1' or '+1' for
  a month -- and a digit straight after the ten characters means the text was
  longer than an ISO date. }
function TryParseIsoDateAt(const AText: string; AFrom: Integer; out ADate: TDate): Boolean;
const
  DATE_LEN = 10;          { yyyy-mm-dd }
  DASH1    = 5;           { 1-based offsets of the two dashes inside it }
  DASH2    = 8;
var
  Txt: string;
  Dt : TDateTime;
begin
  ADate:= 0;
  Txt  := Copy(AText, AFrom, DATE_LEN);
  Result:= (Length(Txt) = DATE_LEN) and (Txt[DASH1] = '-') and (Txt[DASH2] = '-')
           and not ((AFrom + DATE_LEN <= Length(AText)) and CharInSet(AText[AFrom + DATE_LEN], ['0'..'9']));
  for var K: Integer:= 1 to DATE_LEN do
    if Result and (K <> DASH1) and (K <> DASH2) then Result:= CharInSet(Txt[K], ['0'..'9']);
  Result:= Result and TryEncodeDate(Word(StrToInt(Copy(Txt, 1, DASH1 - 1))),
                                    Word(StrToInt(Copy(Txt, DASH1 + 1, DASH2 - DASH1 - 1))),
                                    Word(StrToInt(Copy(Txt, DASH2 + 1, DATE_LEN - DASH2))), Dt);
  if Result then ADate:= Trunc(Dt);
end;

class function TReviewMarkers.ReviewStamp(const AReason: string; AToday: TDate;
  AMaxAgeDays: Integer; out AStampDate: TDate): TReviewStampState;
const
  STAMP_WORD = 'REVIEWED';
  WORD_CHARS: TSysCharSet = ['A'..'Z', 'a'..'z', '0'..'9', '_'];
var
  P, Q: Integer;
begin
  AStampDate:= 0;
  { Whole-word, case-sensitive: `REVIEWEDX` and `xREVIEWED` are not stamps. }
  P:= Pos(STAMP_WORD, AReason);
  while (P > 0) and (((P > 1) and CharInSet(AReason[P - 1], WORD_CHARS)) or
        ((P + Length(STAMP_WORD) <= Length(AReason)) and
         CharInSet(AReason[P + Length(STAMP_WORD)], WORD_CHARS))) do
    P:= Pos(STAMP_WORD, AReason, P + 1);
  if P = 0 then Exit(rssMissing);

  Q:= P + Length(STAMP_WORD);
  while (Q <= Length(AReason)) and CharInSet(AReason[Q], [' ', #9]) do Inc(Q);
  if not TryParseIsoDateAt(AReason, Q, AStampDate) then
  begin
    { FPFIX25-8: a lane tag may stand between the word and the date -- `REVIEWED SLZ-S11 2026-11-22`.
      One tag token (a letter, then letters / digits / `_` `-` `.`) and blanks; anything else stays malformed. }
    if (Q > Length(AReason)) or not CharInSet(AReason[Q], ['A'..'Z', 'a'..'z']) then Exit(rssMalformed);
    while (Q <= Length(AReason)) and CharInSet(AReason[Q], WORD_CHARS + ['-', '.']) do Inc(Q);
    if (Q > Length(AReason)) or not CharInSet(AReason[Q], [' ', #9]) then Exit(rssMalformed);
    while (Q <= Length(AReason)) and CharInSet(AReason[Q], [' ', #9]) do Inc(Q);
    if not TryParseIsoDateAt(AReason, Q, AStampDate) then Exit(rssMalformed);
  end;

  if AStampDate > Trunc(AToday) then Result:= rssFuture
  else if (AMaxAgeDays > 0) and (Trunc(AToday) - AStampDate > AMaxAgeDays) then Result:= rssExpired
  else Result:= rssCurrent;
end;

{ ---------------------------------------------------------------------------
  Insertion
  --------------------------------------------------------------------------- }

class function TReviewMarkers.RuleToken(const ARuleId, AHash: string): string;
begin
  Result:= if AHash = '' then ARuleId else ARuleId + '@' + AHash;
end;

class function TReviewMarkers.FormatMarker(const ARuleId, ALineText, AReason: string): string;
begin
  Result:= REVIEW_MARK + ' ' + RuleToken(ARuleId, HashLine(ALineText));
  if Trim(AReason) <> '' then Result:= Result + ' ' + REVIEW_REASON_SEP + ' ' + Trim(AReason);
end;

{ AReason without its `REVIEWED <yyyy-mm-dd>` stamp (the form ReviewStamp
  reads, case-sensitive and whole-word), with the brackets and ONE adjacent
  separator that held it, and any doubled whitespace tidied away. The separator
  is the one AFTER the stamp (`;` `,` `.` `:`, or a ` -` / ` --` token) when
  there is one, else the one BEFORE it (`,` `;` `:`) -- so
  `REVIEWED 2026-09-23: reason` and `reason, REVIEWED 2026-09-23` both come back
  `reason` (D29: the first used to leave `: reason`, re-emitted as `-- : reason`).
  A separator is only ever taken WITH a stamp: a reason with no well-formed
  stamp comes back trimmed and otherwise unchanged. }
function StripReviewStamp(const AReason: string): string;
const
  STAMP_RX   = '\(?\bREVIEWED\s+(?:[A-Za-z][\w.\-]*\s+)?\d{4}-\d{2}-\d{2}\b\)?';
  { The punctuation branch has no lookahead ON PURPOSE, unlike the dash one:
    the pre-D29 pattern took `;` `,` `.` unconditionally, so
    `REVIEWED 2026-09-23;reason` -> `reason` must not regress, and punctuation
    right after a date is a separator in every form written. A dash needs the
    lookahead because it also begins words and flags (`-Exe`, `-1`). }
  AFTER_RX   = '(?:\s*[;,.:]|\s+--?(?=\s|$))';
  BEFORE_RX  = '[,;:]\s*';
begin
  Result:= TRegEx.Replace(AReason,
    STAMP_RX + AFTER_RX + '|' + BEFORE_RX + STAMP_RX + '(?!' + AFTER_RX + ')|' + STAMP_RX, ' ');
  Result:= Trim(TRegEx.Replace(Result, '\s{2,}', ' '));
end;

class function TReviewMarkers.WithoutReviewStamp(const AReason: string): string;
begin
  Result:= StripReviewStamp(AReason);
end;

{ F2: a line carrying SEVERAL `// dl:ok` comments keeps each comment (and its reason) as written.
  InsertInto used to fold them into one comment and join the reasons with `; `, so every rule on
  the line ended up claiming every reason. Here only the comment that already records ARuleId is
  rewritten (the last comment when none does); the others are returned byte for byte.
  Returns False when the line has a single tag, so the caller takes its normal path. }
function InsertIntoSegmented(const ALineText, ARuleId, AReason, AHash: string; ACStart: Integer;
  AReplaceReason: Boolean; out AResult: string): Boolean;
var
  Starts: TArray<Integer>;
  CStart: Integer;
  Pos0  : Integer;
  Nxt   : Integer;
  I     : Integer;
  K     : Integer;
  Piece : string;
  Edited: string;
  Tail  : string;
  Parts : TArray<string>;
  M     : TReviewMarker;

  { Text of comment I: piece 0 also carries the code before the first tag. }
  function PieceAt(AIdx: Integer): string;
  var
    From: Integer;
    Upto: Integer;
  begin
    From:= (if AIdx = 0 then 1 else Starts[AIdx]);
    Upto:= (if AIdx < High(Starts) then Starts[AIdx + 1] else Length(ALineText) + 1);
    Result:= Copy(ALineText, From, Upto - From);
  end; // function

begin
  AResult:= '';
  Parts  := nil;
  CStart := ACStart;
  Pos0:= CStart + Pos(REVIEW_MARK, LowerCase(Copy(ALineText, CStart, MaxInt))) - 1 + Length(REVIEW_MARK);
  Starts:= [CStart];
  Nxt:= NextLineCommentTag(Copy(ALineText, Pos0, MaxInt));
  while Nxt > 0 do
  begin
    Starts:= Starts + [Pos0 + Nxt - 1];
    Pos0  := Starts[High(Starts)] + Pos(REVIEW_MARK, LowerCase(Copy(ALineText, Starts[High(Starts)], MaxInt))) - 1 + Length(REVIEW_MARK);
    Nxt   := NextLineCommentTag(Copy(ALineText, Pos0, MaxInt));
  end;
  Result:= Length(Starts) > 1;
  if not Result then Exit;
  K:= High(Starts);
  for I:= 0 to High(Starts) do
  begin
    Piece:= PieceAt(I);
    for M in TReviewMarkers.Parse(Piece) do
      if SameText(M.RuleId, ARuleId) then
      begin
        K:= I;
        Break;
      end;
    if K = I then Break;
  end;
  for I:= 0 to High(Starts) do
  begin
    Piece:= PieceAt(I);
    if I = K then
    begin
      Tail  := Copy(Piece, Length(TrimRight(Piece)) + 1, MaxInt);
      Edited:= TReviewMarkers.InsertInto(Piece, ARuleId, AReason, AHash, AReplaceReason);
      Piece := Edited + (if I < High(Starts) then Tail else '');
    end;
    Parts:= Parts + [Piece];
  end;
  AResult:= string.Join('', Parts);
end; // function

class function TReviewMarkers.InsertInto(const ALineText, ARuleId, AReason: string;
  const AHashOverride: string; AReplaceReason: Boolean): string;
var
  Existing: TArray<TReviewMarker>;
  M       : TReviewMarker        ;
  Hash    : string               ;
  Reason  : string               ;
  Body    : string               ;
  Comment : string               ;
  CStart  : Integer              ;
  TagPos  : Integer              ;
  Prefix  : string               ;
  Head    : string               ;
  Refreshed: Boolean             ;
begin
  { The WRITER and the CHECKER must agree on the hash input or every marker is
    born stale. The checker hashes a window (see HashWindow); it passes that
    value here rather than letting this function re-derive a single-line hash it
    has no way to reproduce -- InsertInto only ever receives one line. }
  Hash:= if AHashOverride <> '' then AHashOverride else HashLine(ALineText);
  Existing:= Parse(ALineText);

  { Idempotent: a rule this line already records AND whose hash still matches the
    code is not recorded twice, and the line comes back byte-identical so an
    Allow on an already-clean finding cannot dirty an editor buffer.

    Matching on the rule id ALONE would be wrong. A stale marker re-reports its
    finding by design, and the way a human clears that is to allow it again --
    the same action, not a separate one. Bailing out here would make that click
    a silent no-op. A hashless hand-written marker takes the same path and
    acquires a hash. }
  for M in Existing do
    if SameText(M.RuleId, ARuleId) and SameText(M.Hash, Hash) and
       ((not AReplaceReason) or (Trim(M.Reason) = Trim(AReason))) then Exit(ALineText);

  if (Length(Existing) > 1) and InsertIntoSegmented(ALineText, ARuleId, AReason, Hash, LineCommentStart(ALineText), AReplaceReason, Result) then Exit;

  if Length(Existing) = 0 then
  begin
    Body:= REVIEW_MARK + ' ' + RuleToken(ARuleId, Hash);
    if Trim(AReason) <> '' then Body:= Body + ' ' + REVIEW_REASON_SEP + ' ' + Trim(AReason);
    Head:= TrimRight(ALineText);
    if Head = '' then Result:= '// ' + Body else Result:= Head + '  // ' + Body;  // dl:ok ifthen-to-if-expression@956d -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
    Exit(TrimRight(Result));
  end;

  { Merge into the existing marker: rebuild its body from the entries already
    there plus the new one, so there is exactly one dl:ok comment on the line. An
    existing reason wins -- it was written by a human about this same code. }
  { A line written as two `// dl:ok` comments carries one reason per comment;
    the merge keeps every distinct one so no human-written reason is dropped. }
  var Reasons: TArray<string>:= nil;
  for M in Existing do
    if (Trim(M.Reason) <> '') and (IndexStr(Trim(M.Reason), Reasons) < 0) then
      Reasons:= Reasons + [Trim(M.Reason)];
  Reason:= string.Join('; ', Reasons);
  if Reason = '' then Reason:= Trim(AReason);

  Refreshed:= False;
  Body     := REVIEW_MARK + ' ';
  for var K: Integer:= 0 to High(Existing) do
  begin
    if K > 0 then Body:= Body + ', ';  // dl:ok concat-in-loop@e4f5 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    if SameText(Existing[K].RuleId, ARuleId) then
    begin
      { Re-accepting a review whose code moved on: THIS entry is re-hashed to the
        line as it now stands. Every neighbour keeps its own hash verbatim --
        including a stale one. Refreshing the whole line would silently
        re-validate a review of code nobody re-examined, which is the single
        failure this design exists to prevent. Second finding, second click. }
      Body     := Body + RuleToken(ARuleId, Hash);  // dl:ok concat-in-loop@be10 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
      Refreshed:= True;
    end
    else
      Body:= Body + RuleToken(Existing[K].RuleId, Existing[K].Hash);  // dl:ok concat-in-loop@4b59 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  end;
  if not Refreshed then Body:= Body + ', ' + RuleToken(ARuleId, Hash);
  { A RE-HASH IS NOT A RE-REVIEW (L3, 2026-09-23). Refreshed means this entry's
    hash no longer matched: the code changed after the review. A `REVIEWED
    <date>` stamp carried over verbatim would then vouch, with an old date, for
    code nobody is recorded as having re-read -- and would keep
    review-marker-reason-unreviewed quiet about it. So the stamp is DROPPED and
    the rest of the reason kept: the rule then asks for a fresh stamp, and a
    human who did re-read the code writes one. Dropping rather than keeping is
    the loud direction. The stamp belongs to the whole marker, so a neighbour
    entry on the same line loses it too; that is also the loud direction. }
  { v1523 INT-W2b: a REPLACING reason (allow --reason) replaces only a marker that
    records ARuleId alone. On a shared marker the old reason is a neighbour rule's
    review, so the new reason is appended instead of silently dropping it
    (docs\INBOX-allow-apply-overwrites-reason.md; guard run_v1523_ALLOWREASON). }
  if AReplaceReason and Refreshed and (Length(Existing) = 1) then Reason:= Trim(AReason)
  else if AReplaceReason then
  begin
    if Reason = '' then Reason:= Trim(AReason)
    else if not Reason.Contains(Trim(AReason)) then Reason:= ExtendOrAppendReason(Reason, Trim(AReason));
  end
  else if Refreshed then Reason:= StripReviewStamp(Reason);
  if Trim(Reason) <> '' then Body:= Body + ' ' + REVIEW_REASON_SEP + ' ' + Trim(Reason);

  CStart := LineCommentStart(ALineText);
  Comment:= Copy(ALineText, CStart, MaxInt);
  TagPos := Pos(REVIEW_MARK, LowerCase(Comment));
  Prefix := Copy(ALineText, 1, CStart + TagPos - 2);

  Result:= TrimRight(Prefix + Body);
end;

class function TReviewMarkers.RemoveFrom(const ALineText, ARuleId: string): string;
{ The inverse of InsertInto, and deliberately its mirror image: same Parse, same
  rebuild loop, same Prefix arithmetic. A separate hand-rolled deletion would be
  a second place that has to know how a marker is spelled, which is the one
  property this unit exists to prevent.

  Only ARuleId's entry goes. Every neighbour is re-emitted VERBATIM, hash
  included -- deleting a superseded review must not silently re-validate, or
  invalidate, a review of code nobody re-examined.

  When the last entry goes, the `dl:ok` comment goes with it, and so does the
  `//` that opened it -- but ONLY when that comment held nothing else. A line
  reading `// see ticket 41 dl:ok foo` keeps `// see ticket 41`; a bare
  `// dl:ok foo` leaves the code alone with no dangling `//`. The reason text
  belongs to the marker, so it leaves with the last entry and is kept while any
  entry remains. }
var
  Existing: TArray<TReviewMarker>;
  Kept    : TArray<TReviewMarker>;
  Tokens  : TArray<string>       ;
  M       : TReviewMarker        ;
  Found   : Boolean              ;
  Body    : string               ;
  Comment : string               ;
  CStart  : Integer              ;
  TagPos  : Integer              ;
  Prefix  : string               ;
begin
  Result  := ALineText;
  Existing:= Parse(ALineText);
  if Length(Existing) = 0 then Exit;

  Found:= False;
  Kept := nil;
  for M in Existing do
    if SameText(M.RuleId, ARuleId) then Found:= True
    else Kept:= Kept + [M];
  { Nothing to remove is not an error, and must not rewrite the line: an
    unchanged line is how the caller learns this was a no-op. }
  if not Found then Exit;

  CStart := LineCommentStart(ALineText);
  Comment:= Copy(ALineText, CStart, MaxInt);
  TagPos := Pos(REVIEW_MARK, LowerCase(Comment));
  if (CStart = 0) or (TagPos = 0) then Exit;
  Prefix := Copy(ALineText, 1, CStart + TagPos - 2);

  if Length(Kept) = 0 then
  begin
    { Was there any other comment text before the tag? Prefix still carries the
      `//`, so measure what sits BETWEEN the opener and the tag. }
    if Trim(Copy(ALineText, CStart, TagPos - 1)) = '' then  // dl:ok ifthen-to-if-expression@9fd9 -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
      Result:= TrimRight(Copy(ALineText, 1, CStart - 3))  { drop the `//` too }  // dl:ok magic-literal@9872 -- REVIEWED 2026-11-21 SLZ-S05: literal 1,3; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    else
      Result:= TrimRight(Prefix);
    Exit;
  end;

  { Joined rather than accumulated with `+` in the loop. InsertInto above builds
    its body the accumulating way and carries `concat-in-loop` for it; this is
    new code, so it is held to the whole rule set (the lint-clean standard),
    and string.Join is what that rule's own message recommends. }
  SetLength(Tokens, Length(Kept));
  for var K: Integer:= 0 to High(Kept) do
    Tokens[K]:= RuleToken(Kept[K].RuleId, Kept[K].Hash);
  Body:= REVIEW_MARK + ' ' + string.Join(', ', Tokens);
  if Trim(Kept[0].Reason) <> '' then
    Body:= Body + ' ' + REVIEW_REASON_SEP + ' ' + Trim(Kept[0].Reason);

  Result:= TrimRight(Prefix + Body);
end;

{ ---------------------------------------------------------------------------
  Suppression -- the predicate ApplyLineMarkers (CLI) and BuildDiagnostics
  (LSP) share, so the gutter and `lint` cannot disagree about a marked line.
  --------------------------------------------------------------------------- }

class function TReviewMarkers.IgnoreDirectiveCovers(const ALineText, ARuleId: string): Boolean;
const
  IGNORE_MARK = 'drag-lint:ignore';
var
  CPos, MPos: Integer;
  Rest      : string ;
  Tok       : string ;
begin
  CPos:= Pos('//', ALineText);
  MPos:= Pos(IGNORE_MARK, LowerCase(ALineText));
  if (CPos = 0) or (MPos <= CPos) then Exit(False);
  Rest:= Trim(Copy(ALineText, MPos + Length(IGNORE_MARK), MaxInt));
  if Rest = '' then Exit(True);
  for Tok in Rest.Split([' ', ',', #9]) do
    if SameText(Trim(Tok), ARuleId) then Exit(True);
  Result:= False;
end;

class function TReviewMarkers.Suppresses(const ALines: TArray<string>; const ARuleId: string;
  AStartLine, AEndLine: Integer; const AExpectedHash: string): Boolean;
var
  MarkHi: Integer      ;
  ML    : Integer      ;
  M     : TReviewMarker;
begin
  if (AStartLine < 1) or (AStartLine > Length(ALines)) then Exit(False);
  if IgnoreDirectiveCovers(ALines[AStartLine - 1], ARuleId) then Exit(True);
  MarkHi:= AStartLine;
  if (AEndLine > MarkHi) and (AEndLine <= Length(ALines)) then MarkHi:= AEndLine;
  for ML:= AStartLine to MarkHi do
    for M in Parse(ALines[ML - 1]) do
    begin
      if not SameText(M.RuleId, ARuleId) then Continue;
      if (M.Hash = '') or SameText(M.Hash, AExpectedHash) then Exit(True);
      Break; { first marker for the rule on this line decides it, as in ApplyLineMarkers }
    end;
  Result:= False;
end;

end.
