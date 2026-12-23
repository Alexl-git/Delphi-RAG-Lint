unit DRagLint.Doc.Regions;  // dl:ok unit-too-large@3502 -- REVIEWED 2026-11-22 SLZ-S07: unit-too-large measured 5172 lines (limit 2000), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)

// THE PROVENANCE CONTRACT -- this unit's governing invariant (v(ADP3) T1/T15).
//
// Every tag this engine owns carries the marker AUTO_MARK
// (`<!-- drag-lint:auto -->`) immediately after its opening tag, and the facts
// block is fenced by AUTO_BEGIN..AUTO_END. Ownership is decided BY THAT MARKER
// AND BY NOTHING ELSE:
//
//   * A tag WITHOUT the marker belongs to the human. It is preserved verbatim
//     -- its text, its whitespace, whatever it says -- and MergeComment must
//     never rewrite, reflow or delete it. A tag this unit does not even model
//     is carried through byte-for-byte (v(ADP3 T3f)/T9).
//   * A tag WITH the marker is engine-owned and its contents are regenerated on
//     every run, regardless of what now sits between the markers.
//   * Ownership changes hands ONLY by REMOVING the marker. It never changes by
//     the engine sniffing content -- the pre-v(ADP3) StartsText('Observed:')
//     sniff, which silently adopted any human sentence beginning that way, was
//     deleted in T1 and must not come back in any form. An exact-string compare
//     against generated text is the same mistake by the back door.
//
// The consequence, stated rather than hidden: a human edit made INSIDE a marked
// tag is overwritten on the next run. It has to be -- "a human edited inside
// the markers" and "the source comment this was harvested from changed" are the
// same string comparison, so both refresh. What the engine owes in exchange is
// VISIBILITY, not silence: Doc.Drift's ddHarvestDrift reports the overwrite,
// naming the symbol and both texts. Documented for users in docs/AI-USAGE.md.
//
// This contract is also exactly what makes `document --strip` (Doc.Strip) an
// EXACT inverse rather than a heuristic: the marker says what to remove.
//
// One more invariant lives here: FormatPhase2FactLines is the SINGLE home for
// the fact lines of BOTH surfaces, the managed doc block and the hover popup,
// so the two can never show different facts for the same TDocFacts. The order
// of the lines is part of that contract -- appending is safe, inserting in the
// middle rewrites every already-documented block in the corpus.

interface

uses
  System.SysUtils, System.Classes, System.StrUtils,
  DRagLint.Core.Model, DRagLint.Doc.Facts;

const
  AUTO_BEGIN = '<!-- drag-lint:auto BEGIN -->';
  AUTO_END   = '<!-- drag-lint:auto END -->';
  /// Uniform provenance marker (v(ADP3 T1)). Emitted immediately after the
  /// OPENING tag of every &lt;summary&gt;/&lt;param&gt;/&lt;returns&gt; the engine writes, so
  /// the marker becomes the first characters of the tag's text content and
  /// survives the doc parser's round-trip (unlike the legacy trailing
  /// AUTO_PARAM, which the parser stripped). It is an HTML comment, so
  /// DocInsight tooltips do not render it. A tag WITHOUT this marker is
  /// hand-written, full stop -- there is no content-based fallback (the
  /// pre-v(ADP3) StartsText('Observed:') sniff is deleted, see MergeComment).
  /// READ PATH ONLY: MergeComment/IsManagedDesc/the doc-drift comparison need
  /// to see this marker to know what the engine owns, so it is never stripped
  /// on read. Human-facing surfaces call StripForDisplay, never this constant
  /// directly, to hide it (see that function's own comment).
  AUTO_MARK  = '<!-- drag-lint:auto -->';
  /// <summary>The label that starts every AI-written line in a doc block (2.2 AI description layer).</summary>
  /// <remarks>Written only by `document --describe-in-remarks` (DRagLint.Ai.Remarks), one per line:
  /// `/// AI-written (&lt;model&gt;, &lt;date&gt;, facts &lt;sha12&gt;): ...`, inside an AI_DESC_OPEN..AI_DESC_CLOSE element.
  /// It is NOT an ownership marker: the lines carry no AUTO_MARK and sit outside the AUTO_BEGIN..AUTO_END fence, so
  /// under THE PROVENANCE CONTRACT they are hand text -- MergeComment carries the unmodeled element byte-for-byte and
  /// `document --strip` leaves it. Deliberately not a superstring of AUTO_MARK, so no consumer of the marker adopts
  /// them. Pinned by DLTester area v220aidesc3 (spec test 5a).</remarks>
  AI_LABEL   = 'AI-written (';
  /// <summary>The opening tag of the element holding AI-written lines; not a DocInsight tag, so tooltips skip it.</summary>
  AI_DESC_OPEN  = '<ai-description>';
  /// <summary>The closing tag of the element holding AI-written lines.</summary>
  AI_DESC_CLOSE = '</ai-description>';
  // v(PHASE C, B8): the column budget for ENGINE-OWNED /// prose, prefix
  // included. 100 is what YADF's hand-written comments already use and what the
  // review asked generated text to match; the point of the fix is that a
  // one-word change stops rewriting a 759-column line, so the exact value
  // matters far less than having one. Hand-written text is never measured
  // against this -- see WrapEngineProse's ownership note.
  DOC_WRAP_COLS = 100;
  /// <summary>The widest physical line the engine may write for ONE fact of a
  /// managed block, prefix included.</summary>
  /// <remarks>
  /// dcc 37.0 rejects an over-long source line with F2069 "Line too long (more
  /// than 1023 characters)", and a comment line counts. Measured 2026-09-30
  /// (dcc64, comment and code lines alike): a 1020-character line compiled at
  /// every file offset sampled; longer lines compiled at SOME offsets and failed
  /// at others (a 4056-character line compiled near the start of a file, a
  /// 1021-character one failed elsewhere). The mechanism is not settled -- a
  /// "4 KB block, compiles to the block end" model was contradicted at offsets
  /// 4096 and 8192 -- so a line over 1020 characters is a build that can break
  /// when an edit above it moves it. The inbound lists of a
  /// reconciliation block are uncapped by design (a window onto a list is not
  /// the list), so they grow past that. 1000 keeps a margin for a hand edit and
  /// keeps a list reviewable. A fact line at or under this width is written as
  /// ONE line, byte-identical to before; only a longer one is broken, at entry
  /// boundaries (WrapFactLine), and a stored managed-block line over
  /// it is drift (TDocDrift.Analyze). Unrelated to DOC_WRAP_COLS, which budgets
  /// engine PROSE for readability.
  /// </remarks>
  DOC_FACT_MAX_COLS = 1000;
  /// Legacy trailing param marker TEXT. DECLARATION-ONLY as of v(ADP3 T1): no
  /// code reads or writes this constant anymore (the engine never emits it;
  /// IsManagedText/IsManagedDesc never test for it). A pre-v(ADP3) file still
  /// self-heals, but not by recognizing this literal string -- the doc parser
  /// strips a trailing sentinel like this one (plus the /// prefix) BEFORE
  /// TParsedDoc.Params is populated, so the desc MergeComment actually sees is
  /// already EMPTY; it is IsManagedDesc's empty-desc arm that then classifies
  /// the param as managed. Retained only as a record of the legacy format.
  AUTO_PARAM = '<!-- drag-lint:auto param -->';
  /// <summary>Ownership marker for a &lt;param&gt; body that is ENTIRELY the
  /// engine's declared-type baseline ('const string', 'TArray&lt;T&gt;'), as
  /// opposed to a harvested meaning or a human's prose.</summary>
  /// <remarks>
  /// A SEPARATE marker rather than AUTO_MARK, because ownership here has to be
  /// decidable LEXICALLY by two different consumers:
  ///
  ///   * MergeComment, which must regenerate its own type text but PRESERVE a
  ///     meaning a human typed inside a marked tag (ruling D-4); and
  ///   * `document --strip`, which runs over raw LINES with no index, no facts
  ///     and therefore no way to compute what type the engine would generate.
  ///
  /// Inferring ownership by comparing the body to a freshly built type was tried
  /// first and is why this constant exists. It failed twice: once on long types
  /// that WRAP across several /// lines and come back re-wrapped (an exact
  /// compare missed them, the preserve path claimed them, and the marker was
  /// dropped on the next run -- 6 pending edits across 2 files), and once in
  /// --strip, which cannot do the comparison at all and so left every typed tag
  /// behind, breaking the strip round-trip. An explicit marker answers both, and
  /// removes the whitespace fragility outright.
  ///
  /// CONTRACT, and it matches &lt;summary&gt;'s: this marker means engine-owned,
  /// full stop -- regenerated by apply, deleted by strip, whatever body follows
  /// it. A human who wants to write real meaning replaces the body AND the
  /// marker (or simply deletes the marker); a plain AUTO_MARK tag still gets
  /// D-4's protection for text typed inside it.
  /// </remarks>
  AUTO_TYPE  = '<!-- drag-lint:auto type -->';

  /// <summary>Ownership marker for an &lt;exception cref&gt; body that is the
  /// engine's MINED RAISE MESSAGE, as opposed to a description a human typed
  /// inside the engine's tag.</summary>
  /// <remarks>
  /// A SEPARATE marker for exactly the reason AUTO_TYPE is one, and the failure
  /// it prevents was reproduced before it existed. Ruling D-4 decides ownership
  /// of an &lt;exception&gt; body by EMPTINESS: marked-and-blank is the engine's
  /// (regenerate it, and delete it when the raise goes away), marked-with-text
  /// is a human's (keep the words, drop the marker). The moment the engine
  /// started writing the raise MESSAGE into that body, its own output became
  /// indistinguishable from a human's -- so pass 2 took the preserve path,
  /// re-emitted the tag without its marker, the file changed on every run, and
  /// a deleted `raise` no longer deleted its tag. That is the same breakage
  /// DESIGN-2026-08-10 records for typed &lt;param&gt; bodies, with the same cause:
  /// ownership INFERRED from content rather than stated.
  ///
  /// CONTRACT, matching AUTO_TYPE's: this marker means engine-owned, full stop
  /// -- regenerated by apply, whatever body follows it. D-4 is untouched and
  /// still governs a plain AUTO_MARK tag; a human who wants to own the text
  /// replaces the body AND the marker, or simply deletes the marker.
  ///
  /// Deliberately NOT a superstring of AUTO_MARK, so a consumer searching for
  /// AUTO_MARK cannot match this by accident -- the same property AUTO_TYPE
  /// documents, and for the same reason.
  /// </remarks>
  AUTO_EXC   = '<!-- drag-lint:auto exc -->';

  /// <summary>Ownership marker for a &lt;summary&gt; body that is the engine's
  /// HARVESTED source-comment prose, as opposed to words a human typed inside
  /// the engine's tag.</summary>
  /// <remarks>
  /// THE THIRD TIME THIS EXACT PROBLEM HAS BEEN SOLVED THE SAME WAY, and the
  /// first two (AUTO_TYPE, AUTO_EXC) both say why in their own headers: the
  /// moment the engine writes real PROSE into a tag, its output stops being
  /// distinguishable from a human's, and any ownership rule keyed on CONTENT
  /// becomes a guess. State it lexically instead.
  ///
  /// What went wrong without it (session 74). &lt;summary&gt; carried only the
  /// bare AUTO_MARK, so these two were the same string to the engine:
  ///
  ///   * a developer's 53 words typed into an engine stub whose HTML comment
  ///     they never removed -- ruling D-4 says that is a HUMAN's text; and
  ///   * the engine's OWN harvested prose whose source comment has since been
  ///     deleted -- which must be REMOVED, and whose removal doc-drift
  ///     announces ("has no source comment left to harvest").
  ///
  /// Reading the marker as "always mine" destroyed the first (reproduced on
  /// real source: DRagLint.Lint.Linter.pas lost 53 words on the 91-file
  /// sweep). Reading it as "the human's whenever it has words" broke the
  /// second (reproduced by run_doc_p3_harvest_drift STEP 4). Neither reading
  /// is available while one marker means both things.
  ///
  /// CONTRACT, matching AUTO_TYPE's and AUTO_EXC's: this marker means
  /// engine-owned, full stop -- refreshed by apply while the source comment
  /// yields something, REMOVED when it stops, deleted by strip, whatever body
  /// follows it. A human takes ownership by replacing the body AND the marker,
  /// or simply by deleting the marker. A plain AUTO_MARK &lt;summary&gt; holding
  /// authored words now gets D-4's protection instead (kept, unmarked).
  ///
  /// MIGRATION IS AUTOMATIC AND IS NOT CONTENT-KEYED, which matters because a
  /// content compare is the thing AUTO_TYPE exists to avoid. A legacy
  /// bare-AUTO_MARK summary whose source comment STILL yields a harvest simply
  /// takes MergeComment's ordinary refill arm and is re-emitted under this
  /// marker -- so it stays engine-owned without anything comparing strings.
  /// Only the genuinely ambiguous legacy case (bare marker, no harvest left)
  /// falls through, and it fails SAFE: the words are kept.
  ///
  /// Deliberately NOT a superstring of AUTO_MARK, so a consumer searching for
  /// AUTO_MARK cannot match this by accident -- the same property AUTO_TYPE
  /// and AUTO_EXC each document, and for the same reason.
  /// </remarks>
  AUTO_SUM   = '<!-- drag-lint:auto sum -->';

type
  /// <summary>The ownership-marker predicates of the provenance contract (AUTO_MARK,
  /// AUTO_SUM, the legacy sentinel) and the display strip. Split out of TDocRegions
  /// (E-TDOCREGIONS-RFC, wave 147); TDocRegions delegates here.</summary>
  /// <remarks>
  /// Pure class functions; thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Doc.Regions.McClassifyParamAction (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitEngineParam (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitExceptions (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitParams (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitSummary (DRagLint.Doc.Regions.pas) (+11 more)</para>
  /// <para>Used in units: DRagLint.Doc.Regions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocMarkers = class
  public
    /// <summary>True when S is engine-emitted (managed) tag content: its text
    /// begins with AUTO_MARK. This is the ONLY managed test as of v(ADP3 T1) --
    /// ownership is marker-keyed, never content-keyed, so a human whose prose
    /// happens to start with 'Observed:' or read 'TODO: describe.' is no longer
    /// silently adopted.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: StartsStr(AUTO_MARK,
    /// TrimLeft(S)) or StartsStr(AUTO_TYPE, TrimLeft(S)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McClassifyParamAction (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitSummary (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McKeptStoredSummary (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocMarkers.IsManagedDesc (DRagLint.Doc.Regions.pas) (+1 more)</para>
    /// <para>Calls: System.StrUtils.StartsStr, System.SysUtils.TrimLeft</para>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <seealso cref="System.SysUtils.TrimLeft"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineSummaryBody"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedDesc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsManagedText(const S: string): Boolean;  // dl:ok compiler-magic-comments@e170 -- the doc comment quotes the legacy 'TODO: describe.' sentinel this routine detects; it is not a TODO
    /// <summary>True when S is engine-owned tag text WITHOUT regard to
    /// emptiness: it carries AUTO_MARK (IsManagedText), or it is the legacy
    /// 'TODO: describe.' sentinel. This is the ownership test for
    /// &lt;summary&gt; and &lt;returns&gt; ONLY -- marked there means engine-owned,
    /// full stop, whatever follows the marker.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: IsManagedText(S) or
    /// SameText(Trim(S), 'TODO: describe.').</returns>
    /// <remarks>
    /// Deliberately NOT IsManagedDesc: that one also answers True for
    /// EMPTY text, which is right for a &lt;param&gt; slot and wrong here -- a
    /// human's blank, unmarked &lt;summary&gt;&lt;/summary&gt; is hand-written and
    /// must be preserved verbatim, not adopted.
    /// v(ADP3 T9): PROMOTED from a nested function inside MergeComment to a
    /// class function, for the same reason IsManagedDesc was promoted in
    /// v(ADP3 T1) -- the Task 9 harvest-drift check in DRagLint.Doc.Drift needs
    /// this EXACT test, and hand-expanding its two arms a second time is how
    /// that unit silently drifted out of sync with MergeComment once already.
    /// One executable home; both callers read it.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McIsEngineOwnedRegardlessOfContent (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.IsManagedText, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineSummaryBody"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedDesc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsEngineOwnedTagText(const S: string): Boolean;  // dl:ok compiler-magic-comments@4482 -- the doc comment quotes the legacy 'TODO: describe.' sentinel this routine detects; it is not a TODO

    /// <summary>True when S is the engine's own HARVESTED &lt;summary&gt; prose
    /// -- i.e. it carries AUTO_SUM.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: StartsStr(AUTO_SUM,
    /// TrimLeft(S)).</returns>
    /// <remarks>
    /// Decided LEXICALLY by the marker, for the reason AUTO_SUM's header gives
    /// at length: a bare AUTO_MARK could not tell the engine's harvested prose
    /// apart from words a human typed into an engine stub, and each misreading
    /// destroyed something real.
    /// A CLASS FUNCTION RATHER THAN A NESTED ONE, deliberately, and this file
    /// has the scar that says why: Doc.Drift needs the SAME test MergeComment
    /// uses to predict whether an apply will REMOVE a summary, and
    /// hand-expanding such a test in that unit is exactly how it silently
    /// desynced from MergeComment once already (see IsEngineOwnedTagText, which
    /// was promoted for the same reason, and check 9's own comment in Drift).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McEmitSummary (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McKeptStoredSummary (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: System.StrUtils.StartsStr, System.SysUtils.TrimLeft</para>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <seealso cref="System.SysUtils.TrimLeft"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedDesc"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsEngineSummaryBody(const S: string): Boolean;
    /// <summary>Removes a leading AUTO_MARK, if present, from S -- and, either
    /// way, also removes any leading whitespace: the TrimLeft this performs is
    /// UNCONDITIONAL, not gated on the marker being found, so S is NOT
    /// returned byte-for-byte unchanged when it carries no marker (only its
    /// leading whitespace changes). Used to recover the previously-emitted
    /// text for a drift comparison.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McClassifyParamAction (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitEngineParam (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitExceptions (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitParams (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitSummary (DRagLint.Doc.Regions.pas) (+4 more)</para>
    /// <para>Calls: Copy, System.StrUtils.StartsStr, System.SysUtils.TrimLeft</para>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <seealso cref="System.SysUtils.TrimLeft"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineSummaryBody"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedDesc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StripMark(const S: string): string;
    /// <summary>True when S is MANAGED (auto-generated/regenerable) content,
    /// as opposed to hand-typed prose: S begins with AUTO_MARK (IsManagedText),
    /// or S is empty, or S is exactly the legacy 'TODO: describe.' sentinel.
    /// The two legacy arms exist ONLY so a file written by a pre-v(ADP3) build
    /// self-heals on its next run; new output always carries AUTO_MARK. This
    /// is the SAME three-way test MergeComment's own IncludeReturns condition
    /// uses -- exposed publicly (v(ADP3 T1) review fix) so every OTHER
    /// consumer that needs this exact test (the doc-drift ddFactsBlockStale
    /// comparison today; the Task 9 drift compare next) calls this ONE
    /// implementation instead of hand-expanding the three arms again, which is
    /// how 'TODO: describe.' ends up with two homes and drifts out of
    /// sync.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: IsManagedText(S) or (Trim(S)
    /// = '').</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McEmitExceptions (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitParams (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McEmitVanishedParams (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.IsManagedDesc (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.IsManagedText, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsManagedDesc(const S: string): Boolean;  // dl:ok compiler-magic-comments@e01e -- the doc comment quotes the legacy 'TODO: describe.' sentinel this routine detects; it is not a TODO
    /// <summary>Strips human-invisible engine bookkeeping from S for DISPLAY
    /// ONLY: a leading AUTO_MARK (via StripMark) plus any AUTO_BEGIN/AUTO_END
    /// facts-fence marker text found anywhere in S -- the facts LINES between
    /// a fence pair are left untouched, only the two fence marker strings
    /// themselves are removed. Trims the result, so a field that was ONLY the
    /// marker (or the fence with no facts) becomes '', letting a caller's
    /// existing `if X &lt;&gt; '' then` guard keep suppressing the line exactly as
    /// it did before the marker existed. v(ADP3 T1) review fix: every surface
    /// that renders Summary/ReturnsText/a &lt;param&gt; desc/Remarks to a HUMAN
    /// (hover's CLI/LSP/JSON renderers, the context bundle, MCP's doc JSON, LSP
    /// completion/signature-help, TypeAt's plain-text render) must call THIS,
    /// and only this, to clean the text -- never open-code a second
    /// Replace('&lt;!-- drag-lint:auto --&gt;', ''). The READ path (MergeComment,
    /// IsManagedDesc, the doc-drift comparison) must NEVER call this: it needs
    /// the raw marker to know what the engine owns.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.TDocRegions.StripForDisplay (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.StripMark, System.SysUtils.StringReplace, System.SysUtils.Trim</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.StripMark"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StripForDisplay(const S: string): string;
  end;

  /// <summary>The managed-block scanner: strips the fenced block and the preserved
  /// containers, re-parses a block per tag and partitions its residual lines. Split
  /// out of TDocRegions (E-TDOCREGIONS-RFC, wave 147); TDocCommentMerger is its caller.</summary>
  /// <remarks>
  /// Pure class functions. Private, so visible in this unit only, as they were
  /// in TDocRegions.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Doc.Regions.McClassifyStandalone (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McPrepareRemarks (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McResolveEffective (DRagLint.Doc.Regions.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Regions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocBlockScanner = class
  private
    /// <summary>Removes any managed fenced block from S: everything from the
    /// first AUTO_BEGIN occurrence through the end of the line containing the
    /// following AUTO_END (inclusive). Prose before/after the fence is kept.
    /// Idempotent regeneration relies on this so re-runs never nest blocks.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Copy(S, 1, BeginPos -
    /// 1).TrimRight([#13, #10, ' ', '/']); if (Head &lt;&gt; '') and (Tail &lt;&gt; '')
    /// then Head + sLineBreak + Tail.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McPrepareRemarks (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: Copy, Pos, System.StrUtils.PosEx</para>
    /// <seealso cref="System.StrUtils.PosEx"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.BuildStandaloneFor"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.SplitResidualLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.StandaloneBodyOf"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.StripElement"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StripManagedBlock(const S: string): string;
    /// <summary>Removes every well-formed &lt;ATagName ...&gt;...&lt;/ATagName&gt;
    /// span from S (non-greedy, case-insensitive, tolerates attributes on the
    /// opening tag, e.g. &lt;param name="X"&gt;; ALL occurrences are removed, not
    /// just the first).</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ATagName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Re.Replace(S, '').</returns>
    /// <remarks>
    /// v(ADP3 T3b review, Critical 1 fix): used to determine which raw
    /// content sits OUTSIDE the containers MergeComment already preserves
    /// verbatim (&lt;summary&gt;/&lt;param&gt;/&lt;returns&gt;/&lt;remarks&gt;/&lt;exception&gt;/
    /// &lt;example&gt;/&lt;deprecated&gt;/&lt;since&gt;), so an inline tag NESTED inside one
    /// of them (e.g. a hand-written &lt;see cref="X"/&gt; that is part of a
    /// human's &lt;summary&gt; prose) is not ALSO captured as if it were a
    /// standalone sibling tag and duplicated on re-emit -- see MergeComment's
    /// own remarks for the full defect this closes.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.TDocBlockScanner.BuildStandaloneFor (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.ContainerLoosePattern</para>
    /// <seealso cref="DRagLint.Doc.Regions.ContainerLoosePattern"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.BuildStandaloneFor"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.SplitResidualLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.StandaloneBodyOf"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.StripManagedBlock"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StripElement(const S, ATagName: string): string;
    /// <summary>Reparses ARawBlock with every container in
    /// PRESERVED_VERBATIM_CONTAINERS stripped EXCEPT AOwnTagName (pass '' to
    /// strip all of them), then returns TDocCommentParser.ParseXmlDoc's
    /// result on that stripped copy.</summary>
    /// <param name="ARawBlock"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AOwnTagName">The ONE container type NOT to strip -- the
    /// caller is about to read that field from the result. Must be excluded
    /// from its own strip pass: stripping '<exception>' before reading
    /// Result.Exceptions would remove every exception, including genuinely
    /// standalone ones, which is the exact content this call is trying to
    /// recover -- see MergeComment's own remarks for why "strip everything"
    /// is wrong and "strip everything else" is required instead.</param>
    /// <returns><!-- drag-lint:auto -->TParsedDoc -- Observed:
    /// TDocCommentParser.ParseXmlDoc(Text).</returns>
    /// <remarks>
    /// v(ADP3 T3b review round 2, Critical 1 still-open fix): a tag
    /// from ANY of the five preserved-verbatim fields (exception/example/
    /// deprecated/since -- seealso/see are never stripped by StripElement at
    /// all, since RxSee never captures a body, so they need no self-exclusion)
    /// can nest inside ANY OTHER one of them, not only inside &lt;summary&gt;
    /// (confirmed empirically: &lt;since&gt; inside &lt;exception&gt;, &lt;seealso&gt; inside
    /// &lt;example&gt;/&lt;deprecated&gt;/&lt;exception&gt;, &lt;exception&gt; inside &lt;example&gt;) --
    /// a single shared "Standalone" that strips a FIXED list can never be
    /// correct for more than one of the five fields at once, because
    /// whichever field's own tag type is in that fixed list is thereby
    /// erased before it can be read back. MergeComment therefore calls this
    /// once per field, each time excluding that field's own container.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McClassifyStandalone (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocBlockScanner.StripElement, DRagLint.Parser.DocComments.TDocCommentParser.ParseXmlDoc, System.SysUtils.SameText/2</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.StripElement"/>
    /// <seealso cref="DRagLint.Parser.DocComments.TDocCommentParser.ParseXmlDoc"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.SplitResidualLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocBlockScanner.StandaloneBodyOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BuildStandaloneFor(const ARawBlock, AOwnTagName: string): TParsedDoc;
    /// <summary>Body text of the FIRST GENUINELY STANDALONE occurrence of
    /// ATagName in ARawBlock -- read verbatim out of the original text at that
    /// occurrence's own offsets, then normalized exactly as
    /// TDocCommentParser.ParseXmlDoc normalizes that tag. AFallback when there
    /// is no standalone occurrence, or when the one found has an empty
    /// body.</summary>
    /// <param name="ARawBlock"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ATagName">One of PRESERVED_VERBATIM_CONTAINERS, and one of
    /// the SINGULAR-MATCH ones (a bare &lt;tag&gt; opening form); raises
    /// otherwise. &lt;param&gt;/&lt;exception&gt; are refused deliberately -- their
    /// opening tag carries the attribute holding their natural key, so it is not
    /// fixed-length and the body arithmetic here would read past it.</param>
    /// <param name="AFallback">What to return when this function cannot improve
    /// on the caller's own value -- always the caller's corresponding
    /// TParsedDoc field, so the result is byte-identical to the pre-v(ADP3 T3h)
    /// behaviour on every shape with at most one occurrence.</param>
    /// <returns>The chosen occurrence's normalized body, or AFallback.</returns>
    /// <exception cref="EInvalidOpException">TDocRegions.StandaloneBodyOf:
    /// "%s" is not a singular-match container.</exception>
    /// <remarks>
    /// v(ADP3 T3h, register N2). The COMPANION to BuildStandaloneFor:
    /// that one answers PRESENCE ("is there a genuine, standalone tag of this
    /// kind at all"), this one answers CONTENT ("and what does THAT occurrence
    /// say"). MergeComment took presence from the filtered view and content from
    /// the unfiltered singular field, so the two could describe DIFFERENT
    /// occurrences -- and a nested look-alike's text was then written out at the
    /// genuine tag's slot, unmarked, where `document --strip` could not remove
    /// it.
    /// A tag OCCURRENCE is identified by its character span in the cleaned text
    /// (TDocCommentParser.BuildCleaned), obtained by masking every OTHER
    /// container LENGTH-PRESERVINGLY instead of deleting it -- see MaskMatches.
    /// "Nested look-alike" versus "genuine sibling" is therefore NOT a new
    /// judgment: it is BuildStandaloneFor's existing one (the same
    /// ContainerLoosePattern spans), now able to report WHERE as well as
    /// WHETHER. Getting that distinction wrong in the permissive direction
    /// destroys author content and in the conservative direction leaves the
    /// defect, so it is deliberately not re-derived here.
    /// NOT a fix for a tag nested inside ANOTHER unkeyed tag (a &lt;returns&gt;
    /// inside a &lt;summary&gt;): MergeComment's HasAnySignal gate leaves the
    /// filtered views switched off for that shape, which is the bounded residual
    /// T3b round 3 disclosed and deliberately did not widen (it would put nine
    /// extra parses on every plainly-documented symbol).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McClassifyStandalone (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: Copy, DRagLint.Doc.Regions.ContainerIndexOf, DRagLint.Doc.Regions.EnsureResidualRegexes, DRagLint.Doc.Regions.IsSingularMatchContainer, DRagLint.Doc.Regions.MaskMatches, DRagLint.Doc.Regions.NormalizeContainerBody, DRagLint.Parser.DocComments.TDocCommentParser.BuildCleaned, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
    /// <para>Returns: AFallback; Body</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Doc.Regions.ContainerIndexOf"/>
    /// <seealso cref="DRagLint.Doc.Regions.EnsureResidualRegexes"/>
    /// <seealso cref="DRagLint.Doc.Regions.IsSingularMatchContainer"/>
    /// <seealso cref="DRagLint.Doc.Regions.MaskMatches"/>
    /// <seealso cref="DRagLint.Doc.Regions.NormalizeContainerBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StandaloneBodyOf(const ARawBlock, ATagName, AFallback: string): string;
    /// <summary>Partitions ARawBlock's LINES into the ones the engine can
    /// fully account for (returned, joined, in AAccountedRaw) and the ones it
    /// cannot (returned verbatim, in AResidualLines). True when at least one
    /// residual line was found; when False, AAccountedRaw is ARawBlock
    /// unchanged and AResidualLines is empty, so the caller can skip the whole
    /// mechanism and behave exactly as it did before v(ADP3 T3f).</summary>
    /// <param name="ARawBlock">The region's raw text, as
    /// TDocCommentScanner.Scan produced it: one entry per source line, the
    /// leading /// already removed by the scanner, every other character --
    /// INCLUDING the interior indentation of a code sample -- intact.</param>
    /// <param name="AEngineEmitsOwnRemarks">v(ADP3 T3d, T3f minor 1): True
    /// when the caller will emit its OWN &lt;remarks&gt; element for this symbol
    /// (RenderFactsBlock produces something). Only then is an author
    /// &lt;remarks&gt; span non-retractable on that ground alone -- retracting it
    /// would leave the author's element sitting verbatim beside the engine's.
    /// When the engine will emit none, an unmarked, unfenced author
    /// &lt;remarks&gt; is retractable like any other round-tripped container, so a
    /// tail beside it is preserved instead of dropped. A &lt;remarks&gt; that
    /// carries a fence or a marker stays non-retractable regardless.</param>
    /// <param name="AAccountedRaw">The accounted lines, joined with sLineBreak.
    /// Parse THIS, not ARawBlock, to drive the repair path: a tag sitting on a
    /// residual line is thereby invisible to the emitter, so it can never be
    /// re-emitted a second time alongside the verbatim line that already
    /// carries it.</param>
    /// <param name="AResidualLines">The residual lines, in source order, right-
    /// trimmed, still without their /// prefix. The caller re-prefixes and
    /// emits them verbatim.</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; ResEmitCarried(S,
    /// AAccountedRaw, AResidualLines).</returns>
    /// <remarks>
    /// The rule is LINE-LEVEL OWNERSHIP: the engine owns a line only
    /// when it can represent EVERYTHING on it. A line carrying any non-
    /// whitespace the engine cannot re-emit is handed back to the author whole,
    /// and every span that touches such a line is retracted (transitively, to a
    /// fixed point) so the emitter forgets about it. Splitting a mixed line
    /// into "the bits the engine knows" plus "the bits it does not" was
    /// rejected: re-emitting only the unaccounted CHARACTERS mangles the
    /// author's prose exactly the way reading &lt;deprecated&gt;'s message from a
    /// stripped view once did ("Added in and still valid."), and emitting the
    /// whole line WITHOUT retracting its spans duplicates every tag on it --
    /// unboundedly for &lt;see&gt;/&lt;seealso&gt;, whose parser regex is a plural
    /// .Matches. A multi-line &lt;example&gt; that is not nested inside another
    /// container is deliberately treated as unaccounted: it IS modeled, but the
    /// engine cannot re-serialize a code sample without destroying its interior
    /// indentation, so handing it back verbatim is the only faithful option.
    /// Accounted spans are the eight PRESERVED_VERBATIM_CONTAINERS -- matched
    /// with THE PARSER's own strict patterns, never StripElement's
    /// attribute-tolerant ones, so a tag the parser cannot represent (an
    /// attributed &lt;remarks xml:lang="en"&gt;, a cref-less &lt;exception&gt;) falls to
    /// residual instead of being accounted and then silently dropped -- plus
    /// the self-closing &lt;see&gt;/&lt;seealso&gt;/&lt;deprecated/&gt; forms, the engine's own
    /// drag-lint HTML markers, and the untagged leading run that
    /// ParseXmlDoc's own fallback turns into the summary. An AUTO_BEGIN with
    /// no matching AUTO_END FAILS CLOSED and aborts the whole mechanism for
    /// the region (this returns False, so the caller behaves exactly as it did
    /// before v(ADP3 T3f)) -- a region whose engine/author boundary cannot be
    /// established is a statement about the region, not about one line. Lines
    /// inside a well-formed fence are never residual at all: they are
    /// re-derived every run.
    /// v(ADP3 T3d, T3f minor 3): a residual line overlapping a span whose
    /// content the engine REGENERATES no longer aborts the region. That line
    /// alone loses its carry-through (it is forced back to accounted, so its
    /// spans are still emitted exactly once); every OTHER residual line in the
    /// same region still comes back verbatim. A span retracted earlier in the
    /// closure, whose only residual line is then BLOCKED, is not a loss: the
    /// Dropped flag governs the residual partition alone, and AAccountedRaw is
    /// built from the residual flags, so a blocked line is still handed to the
    /// parser and its tag is still emitted.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McResolveEffective (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: Default, DRagLint.Doc.Regions.ResCollectSpans, DRagLint.Doc.Regions.ResDropMultilineExamples, DRagLint.Doc.Regions.ResDropSurplusOccurrences, DRagLint.Doc.Regions.ResEmitCarried, DRagLint.Doc.Regions.ResMarkFences, DRagLint.Doc.Regions.ResRetractToFixpoint, DRagLint.Doc.Regions.ResSplitJoin</para>
    /// <para>Mutates: AAccountedRaw (out), AResidualLines (out)</para>
    /// <seealso cref="DRagLint.Doc.Regions.ResCollectSpans"/>
    /// <seealso cref="DRagLint.Doc.Regions.ResDropMultilineExamples"/>
    /// <seealso cref="DRagLint.Doc.Regions.ResDropSurplusOccurrences"/>
    /// <seealso cref="DRagLint.Doc.Regions.ResEmitCarried"/>
    /// <seealso cref="DRagLint.Doc.Regions.ResMarkFences"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SplitResidualLines(const ARawBlock: string;
      AEngineEmitsOwnRemarks: Boolean;
      out AAccountedRaw: string; out AResidualLines: TArray<string>): Boolean;
  end;

  /// <summary>Renders the fenced facts block and the Phase-2 fact lines. Split out of
  /// TDocRegions (E-TDOCREGIONS-RFC, wave 147); TDocRegions delegates here.</summary>
  /// <remarks>
  /// Pure class functions; thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Doc.Regions.McPrepareFacts (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McResolveEffective (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.RenderFactsBlock (DRagLint.Doc.Regions.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Regions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocFactsRenderer = class
  public
    /// <summary>Renders the fenced facts-block body lines (each prefixed
    /// APrefix), from AFacts. Sections: Called from (or Used by, see below) /
    /// Calls / Used in units /
    /// Raises / Deprecated / Overrides / Overridden by / Implements / Overload
    /// k of n / abstract / virtual / constructor / Complexity / Reads/Writes fields / Owns
    /// returned / Handles / SQL tables touched / Covered by / Since / SeeAlso.
    /// Empty sections omitted; '' when there are no facts. Displayed
    /// counts below
    /// the true *Total get a ' (+N more)' suffix.
    /// <para>v(ADP3 T4) -- TWO RULES GOVERN THE REFERENCE LINE
    /// (AFacts.CalledFrom), and both are about honesty rather than content.
    /// (1) THE VERB IS KIND-SELECTED, from AFacts.SymbolKind via
    /// DRagLint.Core.Model.CanBeCallTarget: a callable renders 'Called from:',
    /// every other kind renders 'Used by:', because a record/class/interface/
    /// constant is USED, not called -- its entries are type mentions that reach
    /// the list through DRagLint.Doc.Facts' non-routine path. No kind list is
    /// written here; CanBeCallTarget owns that question. (2) THE ' ?'
    /// UNCERTAINTY MARKER IS EMITTED ONLY ON A MIXED LIST. An entry whose
    /// Confidence is neither '' nor 'certain' gets a trailing ' ?' iff the list
    /// ALSO holds at least one certain entry; a uniformly uncertain list renders
    /// plain, exactly as a uniformly certain one does. A marker on every entry
    /// distinguishes nothing, and most lists are uniform (measured: 70.7% of
    /// YADF's caller entries and 85.4% of drag-lint's own carried it). List
    /// CONTENTS, the certain-before-uncertain ordering, the display cap and the
    /// '(+N more)' suffix are unchanged by both rules.</para>
    /// Deprecated is ground-truth
    /// from the Pascal 'deprecated' directive (not the unrelated
    /// &lt;deprecated/&gt; doc-comment tag) -- emitted only when the directive
    /// was found on the declaration. The cheap fact group (v(ADP1 T3):
    /// Overrides/Overridden by/Implements/Overload/abstract/virtual) is
    /// gathered unconditionally for method-like symbols -- see TDocFacts'
    /// field comments for how each is derived and
    /// DRagLint.Doc.Facts.DetectMethodDirectives for the virtual/abstract
    /// source probe. Reads/Writes fields (v(ADP2 T4)) is ONE line, 'Reads: a,
    /// b Writes: c' (three spaces between the two sides) -- either side is
    /// omitted when empty, and the WHOLE line is omitted when both are empty;
    /// AFacts.ReadsFields/WritesFields are already display-ready (capped,
    /// formatted) so this is a plain passthrough, like Complexity's raw
    /// values. Owns returned (v(ADP2 T8), 'Owns returned: new (caller owns)'
    /// / 'Owns returned: borrowed' / 'Owns returned: self') is ONE line,
    /// emitted only when AFacts.ReturnsOwner is non-empty -- deliberately a
    /// DISTINCT label from the Phase 1.x mined return-cases 'Returns:' line
    /// above (a different concept: who owns the returned reference, not what
    /// expression computed it) so the two can never collide. ABSENCE OVER A
    /// WRONG VERDICT is this fact's own governing principle (a wrong 'new'
    /// invites a double-free), so '' -- the line omitted -- is the routine
    /// default whenever the analysis has any doubt at all; see
    /// TDocFacts.ReturnsOwner's own field comment for the full list of
    /// absence conditions. Handles (v(ADP2 T6), 'Handles: Button1.OnClick') is ONE line,
    /// emitted only when AFacts.DfmEvent is non-empty -- the routine is a
    /// published method wired as an event handler in its own paired .dfm;
    /// AFacts.DfmEvent is already the final display string (computed at
    /// index time), so this too is a plain passthrough. SQL tables touched
    /// (v(ADP2 T7), 'SQL: reads A, B; writes C') is ONE line -- unlike
    /// Reads/Writes fields above, the two sides here are joined with
    /// '; ' (semicolon-space), not three literal spaces, matching the
    /// design spec's own rendering example -- either side omitted when
    /// empty, and the WHOLE line omitted when both are empty;
    /// AFacts.SqlReads/SqlWrites are already display-ready, so this too is a
    /// plain passthrough. Covered by (v(ADP2 T5), 'Covered by: A, B (+N more)') is the
    /// SAME kind of already-display-ready passthrough -- AFacts.CoveredBy is
    /// computed LAZILY by DRagLint.Doc.SymbolFacts.ComputeCoveredBy (a
    /// bounded reverse call-graph closure filtered to test callers), never
    /// read back from the index; omitted when empty (no detected test
    /// caller). SeeAlso emits one &lt;seealso cref&gt; line per entry; it is
    /// populated only when the facts were built with the --seealso opt-in, so
    /// by default no &lt;seealso&gt; line appears.</summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDocFacts</param>
    /// <param name="APrefix"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIncludeReturns"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <param name="AComplexityMin">v(ADP2 T3): the docs.complexity_min
    /// threshold (manifest-configured; default 10). 'Complexity: N
    /// (cyclomatic), M lines' is emitted ONLY when AFacts.Cyclomatic &gt;=
    /// AComplexityMin -- so a trivial routine's block stays lean. Applied HERE
    /// (at render time), not when AFacts was built, so changing
    /// docs.complexity_min takes effect on the next `document` run with NO
    /// reindex (the raw Cyclomatic/BodyLoc values are already in the index;
    /// only the display gate changes).</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Sb.ToString.TrimRight([#13,
    /// #10]).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.McPrepareFacts (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McResolveEffective (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.RenderFactsBlock (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Core.Model.CanBeCallTarget, DRagLint.Doc.Regions.EscXml, DRagLint.Doc.Regions.EscXmlAttr, DRagLint.Doc.Regions.TDocFactsRenderer.FormatPhase2FactLines, DRagLint.Doc.Regions.TDocFactsRenderer.FormatUsedInLines, DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock.AppendFact, DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock.JoinEsc, DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock.JoinRefs, DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock.MoreSuffix, IsCertain (+8 more)</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 330 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Core.Model.CanBeCallTarget"/>
    /// <seealso cref="DRagLint.Doc.Regions.EscXml"/>
    /// <seealso cref="DRagLint.Doc.Regions.EscXmlAttr"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocFactsRenderer.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocFactsRenderer.FormatUsedInLines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RenderFactsBlock(const AFacts: TDocFacts; const APrefix: string;
      AIncludeReturns: Boolean = False; AComplexityMin: Integer = 10): string;
    /// <summary>Formats the SIX Phase-2 index-time analysis facts (v(ADP2
    /// T3/T4/T5/T6/T7/T8)) as bare, omit-when-empty display lines, in the
    /// SAME fixed order RenderFactsBlock emits them in the managed doc
    /// block: Complexity / Reads-Writes fields / Owns returned / Handles /
    /// Catches (the exceptions handled -- gap 3, doc-time, see
    /// TDocFacts.Catches) / SQL tables touched / Covered by. Each returned line is UNPREFIXED (no
    /// '/// ', no leading indentation) -- RenderFactsBlock prepends its own
    /// APrefix per line when it calls this helper; a hover renderer appends
    /// the lines as-is. This is the v(ADP2 T9) DOC/HOVER CONSISTENCY LOCK:
    /// the ONE place either surface computes what a Phase-2 fact line says,
    /// so `document`'s managed block and `hover`'s markdown -- both built
    /// from the SAME TDocFactsBuilder.Build(AStore, ASym) result -- can
    /// never drift apart on the same symbol. Every OTHER fact
    /// RenderFactsBlock renders (Called from / Calls / Used in units /
    /// Raises / Deprecated / the ADP1 T3 cheap group / Since / SeeAlso) is
    /// Phase 1.x or opt-in doc-only content, deliberately out of scope for
    /// this helper and for hover.
    /// <para>PLUS two later additions, each APPENDED after the last emitter so
    /// that already-documented blocks stay byte-identical but for a new
    /// trailing line: &lt;c&gt;Directives&lt;/c&gt; (v22), and -- 2026-09-16 --
    /// &lt;c&gt;Implemented by&lt;/c&gt; / &lt;c&gt;Extended by&lt;/c&gt;. "SIX" above is
    /// therefore the ORIGINAL count, not the current one; the invariant that
    /// still holds is that this is the ONE formatter both surfaces call.</para>
    /// <para>Implemented by / Extended by are the INTERFACE's reverse edge and
    /// are populated only for an interface symbol. They are NOT the mirror of
    /// the &lt;c&gt;Implements&lt;/c&gt; line above: that one is Phase 1.x, doc-only,
    /// per-member, and hover never shows it. These are here precisely so hover
    /// DOES -- answering "what satisfies this contract" for a reader hovering
    /// &lt;c&gt;var X: IFoo&lt;/c&gt;. The two are separate lines because a class that
    /// implements and an interface that extends are different claims; each is
    /// omitted when empty, with no "(none)" form, since an empty index would
    /// otherwise render as a measured absence. Both are capped at
    /// OVERRIDDENBY_CAP with a ' (+N more)' suffix from the *Total fields.
    /// Sourced from ISymbolStore.FindDescendantNamesOfKind -- NOT
    /// FindDescendantNames, which cannot traverse an interface chain. Pinned by
    /// DLTester DLT.T4fs2.HoverInterfaceImplementors.</para></summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDocFacts</param>
    /// <param name="AComplexityMin">Same threshold/semantics as
    /// RenderFactsBlock's own AComplexityMin param (see its comment): the
    /// 'Complexity:' line is emitted only when AFacts.Cyclomatic &gt;=
    /// AComplexityMin (and Cyclomatic &gt; 0, ruling out the "never
    /// analyzed" sentinel).</param>
    /// <param name="AHasOtherContent">v(ADP3 T13): True when the caller's block
    /// ALREADY carries content from outside this helper (the Phase-1 lines).
    /// Governs the derived &lt;c&gt;Pure&lt;/c&gt; line ONLY: Pure never creates a block of
    /// its own, because a doc block is a file edit and 'Pure' alone is a
    /// statement about the ABSENCE of findings -- see the emit site for the full
    /// reasoning. Defaults True so a read-only surface (hover), which is not
    /// writing anything to disk, keeps showing it.</param>
    /// <returns>Zero or more display lines, in Complexity / Reads-Writes /
    /// Owns returned / Handles / SQL / Covered-by order; empty when AFacts
    /// carries none of the six.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.AddBehaviourFactLines, DRagLint.Doc.Regions.AddClosingFactLines, DRagLint.Doc.Regions.AddCoreFactLines, DRagLint.Doc.Regions.AddTouchWiringFactLines, System.Classes.TStringList.Create/0, System.Classes.TStrings.ToStringArray</para>
    /// <para>Returns: Lines.ToStringArray</para>
    /// <seealso cref="DRagLint.Doc.Regions.AddBehaviourFactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.AddClosingFactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.AddCoreFactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.AddTouchWiringFactLines"/>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FormatPhase2FactLines(const AFacts: TDocFacts; AComplexityMin: Integer = 10;
      AHasOtherContent: Boolean = True): TArray<string>;
    /// <summary>The 'Used in:' fact line of a property or field (zero or one
    /// line): its resolved uses, 'Routine (file.pas) [r|w|rw]' per entry,
    /// XML-escaped; and (wave 148) one 'Used in (via property X):' line per
    /// property a getter/setter serves, listing the accesses that ran it.</summary>
    /// <param name="AFacts">Facts from TDocFactsBuilder.Build; only UsedIn,
    /// UsedInSitesTotal and UsedInVia are read.</param>
    /// <returns>'Used in: ...' (with '(+N more)' past the cap) when UsedIn is
    /// non-empty, then the via lines; an empty array when both are empty -- the
    /// FormatPhase2FactLines shape, so a caller prepends or appends it the same
    /// way.</returns>
    /// <remarks>
    /// E-USE-EDGES-PHASE2 (owner ruling 2026-11-08: default ON). ONE
    /// formatter for every surface: RenderFactsBlock writes it in place of
    /// 'Used by:', and the hover assembly (CLI md/json, LSP hover and
    /// hoverBundle) appends it to its fact lines -- so the doc block and the
    /// popup cannot disagree. Entries are sorted with
    /// TSharedFacts.CompareInboundEntries, after the cap, like every inbound
    /// list. Guard: DLTester DLT.T4as4.UsedInRender.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.EscXml, DRagLint.Doc.Regions.JoinUsedInEntries, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: Lines.ToArray</para>
    /// <seealso cref="DRagLint.Doc.Regions.EscXml"/>
    /// <seealso cref="DRagLint.Doc.Regions.JoinUsedInEntries"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FormatUsedInLines(const AFacts: TDocFacts): TArray<string>;
  end;

  /// <summary>Merges an existing doc comment with the regenerated facts, under the
  /// provenance contract at the head of this unit. Split out of TDocRegions
  /// (E-TDOCREGIONS-RFC, wave 147); TDocRegions delegates here.</summary>
  /// <remarks>
  /// Pure class function; thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Doc.Regions.TDocRegions.MergeComment (DRagLint.Doc.Regions.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Regions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocCommentMerger = class
  public
    /// <summary>Produces the full merged DocInsight comment text (///-prefixed
    /// lines joined by CRLF): preserved hand-written prose + a regenerated
    /// managed facts block (fenced inside remarks) + managed param/summary/
    /// returns tags. v(ADP3 T1): every managed tag this function emits carries
    /// AUTO_MARK as the FIRST characters of its text content, immediately
    /// after the opening tag -- summary/param(s) get the bare marker; a
    /// managed/empty returns gets the marker followed by the mined 'Observed:
    /// ...' suffix, if any. Ownership is marker-keyed ONLY: a tag without
    /// AUTO_MARK is hand-written, full stop. The pre-v(ADP3)
    /// StartsText('Observed:', ...) content sniff that used to misclassify a
    /// hand-written returns starting with that word as managed is DELETED --
    /// see IsManagedDesc / TDocRegions.IsManagedText for the marker-keyed test
    /// that replaces it. Fresh comments emit marker-only managed placeholders
    /// (summary/param carry just AUTO_MARK; returns carries AUTO_MARK plus the
    /// mined 'Observed: ...' facts, if any) -- never "TODO" text, so generated
    /// docs never trip drag-lint's own TODO rule. Repair preserves Summary/
    /// Remarks prose and hand-typed param descriptions verbatim (no marker),
    /// adds/removes managed param tags, and flags hand-typed params no longer
    /// present in the signature. v(ADP3 T3f): repair also CARRIES THROUGH,
    /// verbatim, every line of the existing region it cannot fully account
    /// for -- an unmodeled tag (&lt;value&gt;/&lt;para&gt;/&lt;list&gt;/...), author prose
    /// sitting beside a modeled tag on the same line, and a multi-line
    /// &lt;example&gt; whose interior indentation the emitter cannot reproduce.
    /// Those lines are re-emitted with their original indentation, in source
    /// order, after every modeled tag and before the facts &lt;remarks&gt; block,
    /// and nothing on such a line is ALSO re-emitted from the model (see
    /// SplitResidualLines). When the carried-through lines are the ONLY thing
    /// there would be to write, this returns '' instead and the region is
    /// left untouched.</summary>
    /// <param name="AExisting"><!-- drag-lint:auto type -->const TParsedDoc</param>
    /// <param name="ASigParams"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDocFacts</param>
    /// <param name="AHasReturn"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="APrefix"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AComplexityMin">v(ADP2 T3): forwarded to RenderFactsBlock
    /// as-is; see its own param comment. Default 10 matches the manifest
    /// default (docs.complexity_min).</param>
    /// <param name="AExistingHasAnyTag">v(ADP3 T3 review round 2, Finding 4):
    /// True when the EXISTING doc region carries any tag at all --
    /// HasSummaryTag/HasReturnsTag/a non-empty Params array/an unmodeled tag
    /// found in the raw region -- computed by the caller (BuildForSymbol),
    /// NOT read off TParsedDoc.HasContent (which stays narrower, for its
    /// OTHER consumers -- the indexer's symbol_docs write, context
    /// bundling, TypeAt, MCP, LSP hover -- that correctly treat a blank-
    /// slot-only comment as "not documented"). Used ONLY to decide the
    /// repair-vs-fresh branch below: a comment consisting solely of a
    /// human's blank &lt;summary&gt;&lt;/summary&gt; (HasContent False, no
    /// &lt;param&gt;) must still take the REPAIR path, not insert a second,
    /// separate block below it. Default False preserves prior behavior for
    /// any caller that has no such region to report.</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: McFreshComment(C); if
    /// (C.LenBeforeResidual = 0) and (C.Sb.Length = C.LenAfterResidual) then ''.</returns>
    /// <exception cref="EInvalidOpException">TDocRegions.MergeComment:
    /// SeeAlso/SeeAlsoIsInline length mismatch (%d vs %d) --</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Regions.TDocRegions.MergeComment (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: Default, DRagLint.Doc.Regions.HasMalformedManagedFence, DRagLint.Doc.Regions.McClassifyStandalone, DRagLint.Doc.Regions.McEmitDeprecated, DRagLint.Doc.Regions.McEmitExampleSeeSince, DRagLint.Doc.Regions.McEmitExceptions, DRagLint.Doc.Regions.McEmitParams, DRagLint.Doc.Regions.McEmitRemarks, DRagLint.Doc.Regions.McEmitResidual, DRagLint.Doc.Regions.McEmitReturns (+10 more)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Doc.Regions.HasMalformedManagedFence"/>
    /// <seealso cref="DRagLint.Doc.Regions.McClassifyStandalone"/>
    /// <seealso cref="DRagLint.Doc.Regions.McEmitDeprecated"/>
    /// <seealso cref="DRagLint.Doc.Regions.McEmitExampleSeeSince"/>
    /// <seealso cref="DRagLint.Doc.Regions.McEmitExceptions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MergeComment(const AExisting: TParsedDoc;
      const ASigParams: TArray<string>; const AFacts: TDocFacts;
      AHasReturn: Boolean; const APrefix: string; AComplexityMin: Integer = 10;
      AExistingHasAnyTag: Boolean = False): string;
  end;

  /// <summary>The public face of the doc-region engine. Every method delegates, with
  /// the same contract, to TDocMarkers, TDocFactsRenderer or TDocCommentMerger: the
  /// E-TDOCREGIONS-RFC split (wave 147) took the response set from 93 to under 50 per
  /// class without touching a caller.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Regions.IsManagedDesc (DRagLint.Doc.Regions.pas), [drag-lint]DRagLint.Hover.Renderer.HasAnyParamDescription (DRagLint.Hover.Renderer.pas), [drag-lint]DRagLint.Hover.Renderer.HoverDocLines (DRagLint.Hover.Renderer.pas), [drag-lint]DRagLint.Hover.Renderer.RenderHoverJson/2 (DRagLint.Hover.Renderer.pas), [drag-lint]DRagLint.Hover.Renderer.RenderHoverMarkdown (DRagLint.Hover.Renderer.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.MakeCompletionItem (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas),
  /// [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatDocAsJson (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas), [drag-lint]DRagLint.Query.ProjectNotes.FillBuildFacts (DRagLint.Query.ProjectNotes.pas), [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderText (DRagLint.Resolver.TypeAt.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Doc.Document, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Doc.Regions, [drag-lint]DRagLint.Hover.Renderer, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Query.HoverModel, [drag-lint]DRagLint.Query.ProjectNotes, [drag-lint]DRagLint.Resolver.TypeAt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocRegions = class
  public
    /// <summary>Facade: TDocFactsRenderer.RenderFactsBlock, same contract.</summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDocFacts</param>
    /// <param name="APrefix"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIncludeReturns"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <param name="AComplexityMin"><!-- drag-lint:auto type -->Integer = 10</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed:
    /// TDocFactsRenderer.RenderFactsBlock(AFacts, APrefix, AIncludeReturns,
    /// AComplexityMin).</returns>
    /// <seealso cref="TDocFactsRenderer.RenderFactsBlock"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RenderFactsBlock(const AFacts: TDocFacts; const APrefix: string;
      AIncludeReturns: Boolean = False; AComplexityMin: Integer = 10): string;
    /// <summary>Facade: TDocFactsRenderer.FormatPhase2FactLines, same contract.</summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDocFacts</param>
    /// <param name="AComplexityMin"><!-- drag-lint:auto type -->Integer = 10</param>
    /// <param name="AHasOtherContent"><!-- drag-lint:auto type -->Boolean = True</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
    /// TDocFactsRenderer.FormatPhase2FactLines(AFacts, AComplexityMin, AHasOtherContent).</returns>
    /// <seealso cref="TDocFactsRenderer.FormatPhase2FactLines"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas), DRagLint.Query.ProjectNotes.FillBuildFacts (DRagLint.Query.ProjectNotes.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocFactsRenderer.FormatPhase2FactLines</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocFactsRenderer.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsManagedDesc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FormatPhase2FactLines(const AFacts: TDocFacts; AComplexityMin: Integer = 10;
      AHasOtherContent: Boolean = True): TArray<string>;
    /// <summary>Facade: TDocFactsRenderer.FormatUsedInLines, same contract.</summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDocFacts</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
    /// TDocFactsRenderer.FormatUsedInLines(AFacts).</returns>
    /// <seealso cref="TDocFactsRenderer.FormatUsedInLines"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas), DRagLint.Query.ProjectNotes.FillBuildFacts (DRagLint.Query.ProjectNotes.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocFactsRenderer.FormatUsedInLines</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocFactsRenderer.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsManagedDesc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FormatUsedInLines(const AFacts: TDocFacts): TArray<string>;
    /// <summary>Facade: TDocCommentMerger.MergeComment, same contract.</summary>
    /// <param name="AExisting"><!-- drag-lint:auto type -->const TParsedDoc</param>
    /// <param name="ASigParams"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDocFacts</param>
    /// <param name="AHasReturn"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="APrefix"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AComplexityMin"><!-- drag-lint:auto type -->Integer = 10</param>
    /// <param name="AExistingHasAnyTag"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <seealso cref="TDocCommentMerger.MergeComment"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocCommentMerger.MergeComment</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocCommentMerger.MergeComment"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MergeComment(const AExisting: TParsedDoc;
      const ASigParams: TArray<string>; const AFacts: TDocFacts;
      AHasReturn: Boolean; const APrefix: string; AComplexityMin: Integer = 10;
      AExistingHasAnyTag: Boolean = False): string;
    /// <summary>Facade: TDocMarkers.IsManagedText, same contract.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: TDocMarkers.IsManagedText(S).</returns>
    /// <seealso cref="TDocMarkers.IsManagedText"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.IsManagedText</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsManagedText(const S: string): Boolean;
    /// <summary>Facade: TDocMarkers.IsEngineOwnedTagText, same contract.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
    /// TDocMarkers.IsEngineOwnedTagText(S).</returns>
    /// <seealso cref="TDocMarkers.IsEngineOwnedTagText"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsManagedDesc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsEngineOwnedTagText(const S: string): Boolean;
    /// <summary>Facade: TDocMarkers.IsEngineSummaryBody, same contract.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
    /// TDocMarkers.IsEngineSummaryBody(S).</returns>
    /// <seealso cref="TDocMarkers.IsEngineSummaryBody"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.IsEngineSummaryBody</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsEngineSummaryBody"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsManagedDesc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsEngineSummaryBody(const S: string): Boolean;
    /// <summary>Facade: TDocMarkers.StripMark, same contract.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: TDocMarkers.StripMark(S).</returns>
    /// <seealso cref="TDocMarkers.StripMark"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.StripMark</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.StripMark"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StripMark(const S: string): string;
    /// <summary>Facade: TDocMarkers.IsManagedDesc, same contract.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: TDocMarkers.IsManagedDesc(S).</returns>
    /// <seealso cref="TDocMarkers.IsManagedDesc"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), DRagLint.Doc.Regions.IsManagedDesc (DRagLint.Doc.Regions.pas)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.IsManagedDesc</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.IsManagedDesc"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsManagedDesc(const S: string): Boolean;
    /// <summary>Facade: TDocMarkers.StripForDisplay, same contract.</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed:
    /// TDocMarkers.StripForDisplay(S).</returns>
    /// <seealso cref="TDocMarkers.StripForDisplay"/>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas), DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), DRagLint.Hover.Renderer.HasAnyParamDescription (DRagLint.Hover.Renderer.pas), DRagLint.Hover.Renderer.HoverDocLines (DRagLint.Hover.Renderer.pas), DRagLint.Hover.Renderer.RenderHoverJson/2 (DRagLint.Hover.Renderer.pas) (+5 more)</para>
    /// <para>Calls: DRagLint.Doc.Regions.TDocMarkers.StripForDisplay</para>
    /// <seealso cref="DRagLint.Doc.Regions.TDocMarkers.StripForDisplay"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineOwnedTagText"/>
    /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.IsEngineSummaryBody"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StripForDisplay(const S: string): string;
    /// <summary>How many standalone &lt;remarks&gt; elements of a doc block carry hand-written text.</summary>
    /// <param name="ARawBlock">The raw /// block (TParsedDoc.RawBlock).</param>
    /// <returns>The count of &lt;remarks&gt; elements, not nested inside another preserved container, whose body
    /// still holds text once the managed fence, engine markers and /// prefixes are removed.</returns>
    /// <remarks>MergeComment keeps ONE &lt;remarks&gt; body (ParseXmlDoc reads it with a singular match), so a block
    /// for which this returns 2 or more cannot be rewritten without deleting hand-written text: MergeComment then
    /// leaves the region alone and BuildForSymbol says so on stderr. Pure; thread-safe.</remarks>
    class function CountAuthorRemarks(const ARawBlock: string): Integer;
  end;

/// <summary>Splits one managed-block fact line into the physical lines the
/// engine writes: one line when it fits DOC_FACT_MAX_COLS, else several,
/// broken at entry boundaries.</summary>
/// <param name="APrefix">The comment prefix up to and including '/// ', e.g.
/// '  /// '. Repeated at the start of every emitted line.</param>
/// <param name="AText">The fact text after the prefix, e.g.
/// '&lt;para&gt;Used by: A (a.pas), B (b.pas)&lt;/para&gt;'.</param>
/// <returns>[APrefix + AText] when Length(APrefix) + Length(AText) &lt;=
/// DOC_FACT_MAX_COLS (byte-identical to an unwrapped write), and also when
/// AText does not start with '&lt;para&gt;' -- a legacy fact line, which
/// FoldFactLine cannot fold back, so a continuation line would be an orphan
/// in the fence; it stays one line whatever its length. Otherwise lines
/// APrefix + Chunk[i] whose chunks satisfy string.Join(' ', Chunks) = AText:
/// exactly one blank is dropped at each break.</returns>
/// <remarks>
/// Each break is the RIGHTMOST blank inside the budget that follows ',' or
/// ';' (an entry boundary); failing that, the rightmost blank at position 2
/// or later; failing that, nothing can be broken without changing the text,
/// so the rest is emitted whole -- over the limit -- and the loop ends. A
/// single token longer than the budget is therefore never split and never
/// loops. Inverse: FoldFactLine.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.AddWrappedFact (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.Regions.SelfTestFactWrap (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock.AppendFact (DRagLint.Doc.Regions.pas), DRagLint.Doc.SharedFacts.InsertFactLines (DRagLint.Doc.SharedFacts.pas), DRagLint.Doc.SharedFacts.ReplaceFactLines (DRagLint.Doc.SharedFacts.pas) (+1 more)</para>
/// <para>Calls: Copy, DRagLint.Doc.Regions.LastBreakBlank, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: [APrefix + AText]; L.ToArray</para>
/// <seealso cref="DRagLint.Doc.Regions.LastBreakBlank"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WrapFactLine(const APrefix, AText: string): TArray<string>;
/// <summary>The LOGICAL fact line that starts at ALines[AStart]: a
/// &lt;para&gt; the writer split over several '///' lines, joined back into
/// one.</summary>
/// <param name="ALines">Physical lines; a trailing #13 on any of them is
/// ignored and stripped from the result.</param>
/// <param name="AStart">Index of the line the fact starts on.</param>
/// <param name="ALast">Receives the index of the fact's last physical line
/// (AStart when the fact is one line).</param>
/// <returns>The first line (stripped of #13) when it holds no &lt;para&gt;
/// or already holds &lt;/para&gt;. Otherwise that line followed, for each
/// next line up to and including the one holding &lt;/para&gt;, by ' ' plus
/// the text after its first '///' with leading blanks removed -- the exact
/// inverse of WrapFactLine.</returns>
/// <remarks>
/// FAIL-SAFE: when a continuation candidate holds AUTO_END, AUTO_BEGIN or a
/// new &lt;para&gt;, or does not start (after leading blanks) with '///', or
/// the array ends before &lt;/para&gt; appears, the fold is abandoned:
/// ALast := AStart and the result is the first line alone. A hand-broken,
/// unterminated &lt;para&gt; therefore never swallows the fence END or the
/// facts after it. A legacy line without &lt;para&gt; is always one line.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.FenceCarriesTags (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.ProjectTags.ForgetTags (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.ProjectTags.ListTags (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.Regions.SelfTestFactWrap (DRagLint.Doc.Regions.pas), DRagLint.Doc.SharedFacts.AfterUsedInUnits (DRagLint.Doc.SharedFacts.pas) (+2 more)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.TrimLeft, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.TrimRight/1</para>
/// <para>Returns: ALines[AStart].TrimRight([#13]); Joined</para>
/// <para>Mutates: ALast (out)</para>
/// <seealso cref="System.SysUtils.TrimLeft"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <seealso cref="System.SysUtils.TStringHelper.TrimRight"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FoldFactLine(const ALines: TArray<string>; AStart: Integer;
  out ALast: Integer): string;
/// <summary>The part of a physical fact line that WrapFactLine repeats on
/// every line it emits.</summary>
/// <param name="ALine">One fact line, e.g. '    /// &lt;para&gt;Calls: X&lt;/para&gt;'.</param>
/// <returns>Everything before '&lt;para&gt;' when the line holds one; else
/// everything up to and including the first '/// ' (or '///' when no blank
/// follows it); else ''.</returns>
/// <remarks>
/// Used by every rewriter to split a line into (prefix, text)
/// before handing it to WrapFactLine.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.ProjectTags.AddWrappedFact (DRagLint.Doc.ProjectTags.pas), DRagLint.Doc.Regions.SelfTestFactWrap (DRagLint.Doc.Regions.pas), DRagLint.Doc.SharedFacts.ReplaceFactLines (DRagLint.Doc.SharedFacts.pas)</para>
/// <para>Calls: Copy, Pos</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FactLinePrefix(const ALine: string): string;
/// <summary>The executable contract of WrapFactLine, FoldFactLine and
/// FactLinePrefix, run by `selftest fact-wrap`.</summary>
/// <param name="AFailure">Receives the first failed case, '' on success.</param>
/// <returns>True when every case holds.</returns>
/// <remarks>
/// Cases: a short line stays one line; a 200-entry list wraps at
/// ', ' with every line within DOC_FACT_MAX_COLS and round-trips through
/// FoldFactLine; a blank-free 1500-character token is returned whole; a
/// '; '-separated list breaks after ';'; an unterminated or interrupted
/// &lt;para&gt; folds to its first line; trailing CRs are stripped;
/// FactLinePrefix with and without &lt;para&gt;; each break is the rightmost
/// boundary; comma-free text breaks at the rightmost blank; a line of exactly
/// DOC_FACT_MAX_COLS stays whole and one more character breaks it; a legacy
/// line without &lt;para&gt; is never broken.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DoSelfTestFactWrap (DRagLint.CLI.pas)</para>
/// <para>Calls: Copy, DRagLint.Doc.Regions.FactLinePrefix, DRagLint.Doc.Regions.FoldFactLine, DRagLint.Doc.Regions.SelfTestFactWrap.Expect, DRagLint.Doc.Regions.SelfTestFactWrap.Joined, DRagLint.Doc.Regions.SelfTestFactWrap.Rejoined, DRagLint.Doc.Regions.SelfTestFactWrap.WellWrapped, DRagLint.Doc.Regions.WrapFactLine, StringOfChar, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: AFailure = ''</para>
/// <para>Complexity: 20 (cyclomatic, outer body), 159 lines (full implementation)</para>
/// <para>Mutates: AFailure (out)</para>
/// <seealso cref="DRagLint.Doc.Regions.FactLinePrefix"/>
/// <seealso cref="DRagLint.Doc.Regions.FoldFactLine"/>
/// <seealso cref="DRagLint.Doc.Regions.SelfTestFactWrap.Expect"/>
/// <seealso cref="DRagLint.Doc.Regions.SelfTestFactWrap.Joined"/>
/// <seealso cref="DRagLint.Doc.Regions.SelfTestFactWrap.Rejoined"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelfTestFactWrap(out AFailure: string): Boolean;

/// <summary>XML-escapes S for use as ELEMENT TEXT content: ampersand, less-than
/// and greater-than become their XML entity references. The ampersand pass runs
/// first so the ampersand it introduces for a later entity is not re-escaped.</summary>
/// <param name="S"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto type -->string</returns>
/// <remarks>
/// Applied to EVERY mined value emitted into the managed facts block
/// (caller/callee names, unit names, raised/overridden/implemented types,
/// deprecated messages, return cases). Mined content is NOT guaranteed to be a
/// bare identifier -- a generic type, an operator method, or an arbitrary
/// deprecated message can carry angle brackets or an ampersand. Without this the
/// generated DocInsight XML is ill-formed ("Bad XML documentation comment"), and
/// a literal remarks close tag inside a fact additionally breaks the regex-based
/// re-parse (the non-greedy match stops at the injected close tag) on which the
/// idempotent strip-and-regenerate depends.
/// v(ADP3 T7): PROMOTED from this unit's implementation section to its
/// interface. The harvester (DRagLint.Doc.Harvest.HarvestText) escapes the prose
/// it promotes out of a hand-written comment, and that prose is arbitrary human
/// text -- far likelier to carry an ampersand or an angle bracket than a mined
/// identifier ever was. One escaper, one behaviour: Doc.Harvest calls THIS
/// rather than carrying a second copy that could drift in its pass order.
/// Doc.Harvest reaches it through its IMPLEMENTATION uses clause, so the
/// dependency cycle this unit's interface would otherwise close
/// (Regions -&gt; Facts -&gt; Harvest -&gt; Regions) never forms.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Harvest.HarvestText (DRagLint.Doc.Harvest.pas), DRagLint.Doc.Regions.AddBehaviourFactLines (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.AddClosingFactLines (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.AddCoreFactLines (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.AddTouchWiringFactLines (DRagLint.Doc.Regions.pas) (+12 more)</para>
/// <para>Calls: System.SysUtils.StringReplace</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EscXml(const S: string): string;

implementation

uses
  // v(ADP3 T3b): MergeComment's exception/example/seealso/since preserve
  // logic re-parses a copy of the existing raw comment block, stripped of
  // the containers it already preserves verbatim, via the SAME
  // TDocCommentParser.ParseXmlDoc already used to parse it the first time --
  // reused as-is (no duplicated regex, no parser change), never a new
  // heuristic. No circularity: this unit does not depend on DRagLint.Doc.Regions.
  DRagLint.Parser.DocComments,
  // v(ADP3 T3b review, Critical 1 fix): StripElement's TRegEx.
  System.RegularExpressions,
  // JoinRefs sorts its rendered entries through the ONE shared comparator, so
  // the writer and the merge cannot drift into two orders again.
  System.Generics.Collections, System.Generics.Defaults, DRagLint.Doc.SharedFacts;

// v(ADP3 T7): emits AHarvested (harvested prose beyond the first paragraph)
// into an already-open <remarks> element, one APrefix-prefixed line per line,
// with AUTO_MARK on the FIRST line so `document --strip` and the drift check
// can identify exactly these lines as engine-owned. No-op when AHarvested is ''.
//
// ONE emitter for BOTH of MergeComment's paths (fresh and repair). They had
// drifted apart before -- see the residual/prose handling either side of this
// call -- and harvested prose that appeared on only one of them would look like
// a harvester bug rather than a wiring one.
//
// Emitted ABOVE the AUTO_BEGIN fence by both callers, never inside it: the
// fence's contents are regenerated wholesale on every run, so prose placed
// inside would be destroyed by the next regeneration.
//
// Every line carries APrefix, never a bare embedded newline -- the 5ebde68
// corruption was exactly an unprefixed interior line turning the rest of a doc
// block into code.
// v(PHASE C, B8): greedy word-wrap for ENGINE-OWNED doc prose.
//
// WHY PER-LINE, AND WHY THAT IS THE WHOLE IDEMPOTENCY ARGUMENT
// ------------------------------------------------------------------
// Each existing line is wrapped INDEPENDENTLY and lines already within budget
// pass through untouched. That makes the function its own fixed point --
// Wrap(Wrap(x)) = Wrap(x) -- because every line Wrap produces is, by
// construction, within budget and therefore survives the next pass unchanged.
// The alternative (join everything, then re-flow) is NOT a fixed point once the
// value round-trips through the parser, which preserves interior line breaks:
// it re-flows differently as the budget interacts with the joined text, and a
// second --apply becomes a non-empty diff. B8's first attempt died of exactly
// that class of instability, so the property is stated here rather than left to
// be rediscovered.
//
// A word longer than the budget is emitted on its own over-long line rather
// than being split mid-token: a 60-character qualified name in a fact list is
// not improved by being cut in half, and callers that assert a width must
// exempt the unbreakable case (the DLTester twin DLT.T5as3.Wrap does).
//
// OWNERSHIP IS THE CALLER'S DECISION, NOT THIS FUNCTION'S. It reflows whatever
// it is handed. Only call it for text the engine generated and will regenerate;
// reflowing a human's words is a destructive edit dressed as formatting.
// AFirstBudget is the budget for the FIRST emitted chunk only. It exists
// because that chunk shares its physical line with the OPEN TAG -- a
// '<summary><!-- drag-lint:auto -->' is 32 columns of it -- so charging it the
// same budget as every other line overshoots by exactly the tag's width.
// Subsequent chunks start at the prefix and get the full budget.
function WrapEngineProse(const AText: string; ABudget, AFirstBudget: Integer): string;
var
  Lines  : TArray<string>;
  Words  : TArray<string>;
  Sb     : TStringBuilder;
  Cur    : string        ;
  i, w   : Integer       ;
  First  : Boolean       ;
  CurBud : Integer       ;
begin
  if (ABudget <= 0) or (AFirstBudget <= 0) or (AText = '') then Exit(AText);
  Lines:= AText.Split([#10]);
  Sb:= TStringBuilder.Create;
  try
    for i:= 0 to High(Lines) do
    begin
      if i > 0 then Sb.Append(#10);
      CurBud:= if i = 0 then AFirstBudget else ABudget;
      if Length(Lines[i]) <= CurBud then
      begin
        Sb.Append(Lines[i]);
        Continue;
      end;
      Words:= Lines[i].Split([' '], TStringSplitOptions.ExcludeEmpty);
      Cur:= '';
      First:= True;
      for w:= 0 to High(Words) do
      begin
        if Cur = '' then
          Cur:= Words[w]
        else if Length(Cur) + 1 + Length(Words[w]) <= CurBud then
          Cur:= Cur + ' ' + Words[w]
        else
        begin
          if not First then Sb.Append(#10);
          Sb.Append(Cur);
          First:= False;
          CurBud:= ABudget;   // only the first chunk pays for the open tag
          Cur:= Words[w];
        end;
      end;
      if Cur <> '' then
      begin
        if not First then Sb.Append(#10);
        Sb.Append(Cur);
      end;
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure EmitHarvestedRemarks(ASb: TStringBuilder; const APrefix, AHarvested: string);
var
  Norm : string        ;
  Parts: TArray<string>;
  i    : Integer       ;
begin
  if AHarvested = '' then Exit;
  Norm := StringReplace(AHarvested, #13#10, #10, [rfReplaceAll]);
  Norm := StringReplace(Norm, #13, #10, [rfReplaceAll]);
  // v(PHASE C, B8): harvested prose is ENGINE-OWNED without qualification --
  // it is re-derived from the source // comment on every run and the first line
  // carries AUTO_MARK -- so it wraps unconditionally, with no ownership test.
  // This is the path behind B8's worst case (YADF.Layout.pas:103 at 759
  // columns): the harvester deliberately JOINS a comment's wrapped source lines
  // with single spaces (the DLTester twin DLT.Doc2.P3HarvestText pins that join), and until
  // now nothing ever put the breaks back.
  Norm := WrapEngineProse(Norm,
            DOC_WRAP_COLS - Length(APrefix),
            DOC_WRAP_COLS - Length(APrefix) - Length(AUTO_MARK));
  Parts:= Norm.Split([#10]);
  for i:= 0 to High(Parts) do
    if i = 0 then ASb.AppendLine(APrefix + AUTO_MARK + Trim(Parts[i]))
    else ASb.AppendLine((APrefix + Trim(Parts[i])).TrimRight);
end;

// v(PHASE A1, ruling D-1): drops from AHarvested every line whose text is
// ALREADY present in APresent, so a re-run cannot accumulate the same prose
// twice. Returns what is left, or '' when everything was a duplicate.
//
// THE DUPLICATION IS REAL AND IT IS THE OWNERSHIP HANDOVER. Marked lines are
// engine-owned and regenerated; ownership passes to a human by DELETING the
// marker (v(ADP3 T3)), after which MergeComment preserves the line as hand
// prose. But the harvest is recomputed from a SOURCE comment that is still
// sitting in the file, so EmitHarvestedRemarks re-emits its own copy beneath
// the human's -- and the paragraph appears twice, for good, with no marker on
// the first copy for `--strip` to find. The truncate-at-first-marker rule below
// cannot see this: by then the line no longer carries a marker.
//
// Ruling D-1 is what this implements -- "textually compare and delete identical
// phrases so the summary does not explode on re-runs" -- and it is deliberately
// TEXTUAL and deliberately EXACT. Comparison is on whitespace-collapsed,
// case-folded text; a paraphrase is NOT a duplicate, because dropping prose a
// human might have edited on purpose would be a silent destruction of their
// words. Only a line the reader would see twice is removed.
function DropAlreadyPresentPhrases(const AHarvested, APresent: string): string;

  // Whitespace-collapsed, case-folded view. One reader per side, so the two
  // cannot normalise differently.
  function Norm(const S: string): string;
  var
    i   : Integer       ;
    Prev: Boolean       ;
    Sb  : TStringBuilder;
  begin
    Sb:= TStringBuilder.Create;
    try
      Prev:= False;
      for i:= 1 to Length(S) do
        if CharInSet(S[i], [' ', #9, #10, #13]) then
        begin
          if not Prev then Sb.Append(' ');
          Prev:= True;
        end
        else
        begin
          Sb.Append(S[i]);
          Prev:= False;
        end;
      Result:= LowerCase(Trim(Sb.ToString));
    finally
      Sb.Free;
    end;
  end;

var
  Present: string        ;
  Line   : string        ;
  L      : string        ;
  Kept   : TStringBuilder;
begin
  Result:= AHarvested;
  if (AHarvested = '') or (Trim(APresent) = '') then Exit;
  Present:= Norm(APresent);
  if Present = '' then Exit;
  Kept:= TStringBuilder.Create;
  try
    for Line in StringReplace(StringReplace(AHarvested, #13#10, #10, [rfReplaceAll]),
                              #13, #10, [rfReplaceAll]).Split([#10]) do
    begin
      L:= Norm(Line);
      // A blank separator line carries no text to duplicate; it is kept only
      // when something survives around it, which the final Trim takes care of.
      if (L <> '') and Present.Contains(L) then Continue;
      if Kept.Length > 0 then Kept.Append(#10);
      Kept.Append(Line);
    end;
    Result:= Trim(Kept.ToString);
  finally
    Kept.Free;
  end;
end;

// v(ADP3 T7): the DocInsight contract for this function now lives on its
// INTERFACE declaration, which is the surface Doc.Harvest compiles against.
// Restated here it would be a second copy free to drift from the one callers
// read.
function EscXml(const S: string): string;
begin
  Result:= StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result:= StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result:= StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
end;

/// <summary>XML-escapes S for use inside a double-quoted ATTRIBUTE value: as
/// EscXml, plus the double-quote character becomes its XML entity, so a mined
/// cref containing a quote (or a generic type's angle brackets) can never
/// terminate the cref attribute early.</summary>
function EscXmlAttr(const S: string): string;
begin
  Result:= StringReplace(EscXml(S), '"', '&quot;', [rfReplaceAll]);
end;

/// <summary>Builds the " Observed: a; b." suffix (XML-escaped) from mined return
/// cases, or '' when none. Used to fill a managed/empty &lt;returns&gt; tag.</summary>
function ObservedSuffix(const ACases: TArray<string>): string;
var i: Integer; Sb: TStringBuilder;
begin
  Result:= '';
  if Length(ACases) = 0 then Exit;
  Sb:= TStringBuilder.Create;
  try
    Sb.Append(' Observed: ');
    for i:= 0 to High(ACases) do
    begin
      if i > 0 then Sb.Append('; ');
      Sb.Append(EscXml(ACases[i]));
    end;
    Sb.Append('.');
    Result:= Sb.ToString;
  finally Sb.Free; end;
end;

// Module-level forwarder (v(ADP3 T1) review fix): the real implementation is
// now the public TDocRegions.IsManagedDesc, exposed so consumers OUTSIDE this
// unit (Doc.Drift's ddFactsBlockStale check today) share the exact same
// three-way test instead of hand-expanding it again. Kept as a bare function
// so every EXISTING call site inside this unit (MergeComment) needs no edit.
function IsManagedDesc(const S: string): Boolean;
begin
  Result:= TDocRegions.IsManagedDesc(S);
end;

class function TDocBlockScanner.StripManagedBlock(const S: string): string;
var
  BeginPos: Integer;
  EndPos  : Integer;
  EolPos  : Integer;
  Head    : string ;
  Tail    : string ;
begin
  // Input is POST-PARSER: the XML doc parser has already stripped the /// prefix
  // and joined lines, so S is the bare Remarks prose (no leading ///). Find the
  // fenced block by the sentinel SUBSTRINGS. The TrimRight over '/'/space below is
  // a harmless safety net for a hypothetical raw-block caller that still carries a
  // /// prefix; it is a no-op on parser-supplied input.
  BeginPos:= Pos(AUTO_BEGIN, S);
  if BeginPos = 0 then Exit(S);
  EndPos:= PosEx(AUTO_END, S, BeginPos);
  if EndPos = 0 then
  begin
    // Malformed: BEGIN with no END. Drop from BEGIN's line start to end.
    Result:= Copy(S, 1, BeginPos - 1).TrimRight([#13, #10, ' ', '/']);
    Exit;
  end;
  // Head = text before the BEGIN. Trim trailing newline/space (the '/' in the set
  // is the safety net noted above; no /// arrives via the parser path).
  Head:= Copy(S, 1, BeginPos - 1).TrimRight([#13, #10, ' ', '/']);
  // Tail = text after the line that contains AUTO_END.
  EolPos:= EndPos + Length(AUTO_END);
  while (EolPos <= Length(S)) and (S[EolPos] <> #13) and (S[EolPos] <> #10) do
    Inc(EolPos);
  Tail:= Copy(S, EolPos, MaxInt).TrimLeft([#13, #10]);
  Result:= if (Head <> '') and (Tail <> '') then Head + sLineBreak + Tail else Head + Tail;
end;

// The ONE spelling of the attribute-tolerant container pattern: non-greedy
// content ([\s\S]*?), an optional attribute list on the opening tag
// ((?:\s[^>]*)?, e.g. ' name="X"' for <param>). v(ADP3 T3h): factored out
// because MaskMatches (see StandaloneBodyOf) must remove EXACTLY the spans
// StripElement removes -- BuildStandaloneFor's strip is what defines "nested
// inside another preserved container" for every presence gate in MergeComment,
// and a mask built from a second, independently-maintained pattern string could
// answer that question differently for content than the presence gate answered
// it, which is the very class of presence/content disagreement this task fixes.
// DELIBERATELY NOT the parser's stricter PRESERVED_CONTAINER_PATTERNS: those
// answer "what can the emitter represent" (T3f's residual mask), a different
// question -- see PRESERVED_CONTAINER_PATTERNS' own comment.
function ContainerLoosePattern(const ATagName: string): string;
begin
  Result:= '<' + ATagName + '(?:\s[^>]*)?>[\s\S]*?</' + ATagName + '>';
end;

class function TDocBlockScanner.StripElement(const S, ATagName: string): string;
var
  Re: TRegEx;
begin
  // ALL occurrences removed (TRegEx.Replace with no count limit replaces every
  // match) -- see this function's own interface remarks for why "every
  // occurrence, not just the first" matters (a hand-typed <param> repeats once
  // per parameter; each is ALREADY preserved individually by MergeComment's own
  // param loop, so each must also be excluded here).
  Re:= TRegEx.Create(ContainerLoosePattern(ATagName), [roIgnoreCase]);
  Result:= Re.Replace(S, '');
end;

// v(ADP3 T3b review round 2, Critical 1 still-open fix): the SINGLE canonical
// enumeration of every tag MergeComment re-emits verbatim (the author's own
// raw captured text, unparsed) -- BOTH the emitter (each tag's own emission
// in MergeComment, below) and BuildStandaloneFor (which strips this exact
// list, minus the one field being computed) must agree on this set, so it
// cannot silently drift the way the round-1 fix's hand-written 4-item list
// did (it named only summary/param/returns/remarks and silently missed
// exception/example/deprecated/since, all four of which are ALSO preserved
// verbatim and can ALSO contain further nested tags -- confirmed
// empirically: <since> inside <exception>, <seealso> inside <example>/
// <deprecated>/<exception>, <exception> inside <example>). 'seealso'/'see'
// are DELIBERATELY excluded from this list: they are always self-closing
// (RxSee never captures a body -- its own pattern ends at the opening tag,
// '\s*/?>'), so StripElement (which requires an explicit closing tag) can
// never match them regardless of what list it is given -- including them
// would be a guaranteed no-op, not a needed protection, and they never need
// "exclude self" treatment in BuildStandaloneFor for the same reason.
const
  PRESERVED_VERBATIM_CONTAINERS: array[0..7] of string = (
    'summary', 'param', 'returns', 'remarks',
    'exception', 'example', 'deprecated', 'since'
  );

class function TDocBlockScanner.BuildStandaloneFor(const ARawBlock, AOwnTagName: string): TParsedDoc;
var
  Text: string;
  Tag : string;
begin
  Text:= ARawBlock;
  for Tag in PRESERVED_VERBATIM_CONTAINERS do
    if not SameText(Tag, AOwnTagName) then
      Text:= StripElement(Text, Tag);
  Result:= TDocCommentParser.ParseXmlDoc(Text);
end;

// v(ADP3 T3f): SplitResidualLines' regex set, hoisted to file scope and built
// once, lazily -- the same idiom, for the same reason, as
// DRagLint.Parser.DocComments' EnsureParserRegexes: SplitResidualLines runs on
// EVERY repaired comment, and constructing a dozen TRegEx per symbol on a
// whole-project run is exactly the per-call cost that unit already removed
// from ParseXmlDoc. Not thread-guarded, same as that cache and for the same
// reason (doc parsing is single-threaded in this codebase).
//
// v(ADP3 T3f review, IMPORTANT 1): RxResContainer mirrors THE PARSER's own
// per-tag patterns, character for character, NOT StripElement's
// attribute-tolerant form. The mask decides what the emitter will re-emit, and
// the emitter can only re-emit what the parser REPRESENTED -- so the two must
// agree or the gap between them is silently deleted.
//
// The first cut of this used StripElement's '<TAG(?:\s[^>]*)?>...</TAG>' on the
// reasoning that BuildStandaloneFor strips with that pattern, so the two "must
// agree on what a container occupies". That reasoning was wrong: the strip set
// and the REPRESENTATION set are different questions, and four shapes fell in
// the gap and were destroyed by a single `document --apply` -- '<exception>'
// with no cref, '<param>' with no name, and the perfectly VALID attributed
// forms '<remarks xml:lang="en">' and '<example lang="pascal">'. None of them
// is captured by the parser, so none is ever re-emitted; accounting for them
// meant they were not carried through either. With the strict patterns they
// fall to residual and survive verbatim.
//
// There is no interaction with BuildStandaloneFor's looser strip: a line the
// mask does not account for is REMOVED from the accounted text before
// BuildStandaloneFor ever sees it, so StripElement is never handed the shape
// the two patterns disagree about.
//
// INDEX-ALIGNED with PRESERVED_VERBATIM_CONTAINERS, entry for entry. Adding a
// container name there requires adding its pattern here at the same index.
const
  PRESERVED_CONTAINER_PATTERNS: array[0..7] of string = (
    '<summary>[\s\S]*?</summary>',
    '<param\s+name="[^"]+">[\s\S]*?</param>',
    '<returns>[\s\S]*?</returns>',
    '<remarks>[\s\S]*?</remarks>',
    '<exception\s+cref="[^"]+">[\s\S]*?</exception>',
    '<example>[\s\S]*?</example>',
    '<deprecated>[\s\S]*?</deprecated>',
    '<since>[\s\S]*?</since>'
  );

var
  ResidualRegexesReady: Boolean = False;
  RxResContainer      : array[0..7] of TRegEx;
  // v(ADP3 T3h): the attribute-tolerant twin of RxResContainer, index-aligned
  // with it and with PRESERVED_VERBATIM_CONTAINERS. Built from
  // ContainerLoosePattern, the same function StripElement uses, so a mask and a
  // strip can never disagree about what a container occupies.
  RxLooseContainer    : array[0..7] of TRegEx;
  RxResSummaryBody    : TRegEx;
  RxResSee            : TRegEx;
  RxResDeprecatedBare : TRegEx;
  RxResEngineMarker   : TRegEx;

procedure EnsureResidualRegexes;
var
  I: Integer;
begin
  if ResidualRegexesReady then Exit;
  for I:= Low(PRESERVED_CONTAINER_PATTERNS) to High(PRESERVED_CONTAINER_PATTERNS) do
    RxResContainer[I]:= TRegEx.Create(PRESERVED_CONTAINER_PATTERNS[I], [roIgnoreCase]);
  for I:= Low(PRESERVED_VERBATIM_CONTAINERS) to High(PRESERVED_VERBATIM_CONTAINERS) do
    RxLooseContainer[I]:= TRegEx.Create(ContainerLoosePattern(PRESERVED_VERBATIM_CONTAINERS[I]), [roIgnoreCase]);
  // Deliberately the PARSER's own <summary> pattern, character for character
  // (no attribute tolerance): this one is used only to decide whether
  // ParseXmlDoc's untagged-prefix fallback would fire, so it has to answer
  // that question the way ParseXmlDoc itself answers it -- the fallback runs
  // whenever Result.Summary is still '', which is exactly "RxSummary did not
  // match, or matched a body that Trim()s away to nothing".
  RxResSummaryBody   := TRegEx.Create('<summary>([\s\S]*?)</summary>', [roIgnoreCase]);
  RxResSee           := TRegEx.Create('<(?:see|seealso)\s+cref="[^"]+"\s*/?>', [roIgnoreCase]);
  RxResDeprecatedBare:= TRegEx.Create('<deprecated\s*/>', [roIgnoreCase]);
  // Every HTML comment the engine itself writes: AUTO_MARK, AUTO_BEGIN,
  // AUTO_END, the legacy AUTO_PARAM sentinel, and the stale-param note
  // MergeComment appends after a no-longer-existing '<param>'. Without this,
  // that stale-param note would be unaccounted text on an otherwise accounted
  // line, which would reclassify the whole line as residual and quietly move
  // it out of the param slot.
  RxResEngineMarker  := TRegEx.Create('<!--\s*drag-lint\b[\s\S]*?-->', [roIgnoreCase]);
  ResidualRegexesReady:= True;
end;

// v(ADP3 T3h): position of ATagName within the two index-aligned container
// arrays. Raises rather than returning -1: every caller passes a literal from
// PRESERVED_VERBATIM_CONTAINERS, so a miss can only mean the arrays and a call
// site have drifted apart, and a silent -1 would degrade into "no filtering at
// all" -- exactly the pre-T3b behaviour these arrays exist to replace.
function ContainerIndexOf(const ATagName: string): Integer;
var
  I: Integer;
begin
  for I:= Low(PRESERVED_VERBATIM_CONTAINERS) to High(PRESERVED_VERBATIM_CONTAINERS) do
    if SameText(PRESERVED_VERBATIM_CONTAINERS[I], ATagName) then Exit(I);
  raise EInvalidOpException.CreateFmt(
    'TDocRegions: "%s" is not one of PRESERVED_VERBATIM_CONTAINERS -- the ' +
    'container arrays and a call site have drifted apart.', [ATagName]);
end;

// v(ADP3 T3h): True for the containers TDocCommentParser.ParseXmlDoc reads with
// a SINGULAR .Match, so TParsedDoc holds exactly ONE body for them however many
// the author wrote. MIRRORS that unit's own .Match-vs-.Matches choice, tag for
// tag: summary/remarks/returns/example/since/deprecated are singular; <param>
// (correlated by name) and <exception> (by cref) are plural .Matches and are
// therefore NOT listed -- each of their occurrences gets its own emission and
// none of them is ever surplus.
//
// Expressed as one function rather than a third array index-aligned with the
// other two: the register already warns that the two parallel arrays are a
// drift surface, and this predicate has to be READ next to the parser's
// behaviour to be checked at all, which a bare column of Booleans would not be.
function IsSingularMatchContainer(const ATagName: string): Boolean;
begin
  Result:=
    SameText(ATagName, 'summary' ) or SameText(ATagName, 'remarks') or  // dl:ok boolean-expression-complexity@5cf8 -- REVIEWED 2026-11-22 SLZ-S07: boolean-expression-complexity measured 5 and/or/xor operators (limit 4), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
    SameText(ATagName, 'returns' ) or SameText(ATagName, 'example') or
    SameText(ATagName, 'since'   ) or SameText(ATagName, 'deprecated');
end;

// v(ADP3 T3h): may a SURPLUS occurrence of this container be RETRACTED (handed
// back to the author verbatim by SplitResidualLines)? Every singular-match
// container EXCEPT <remarks>.
//
// <remarks> is excluded for a STRUCTURAL reason, not a cautionary one: it is the
// only modeled tag MergeComment emits AFTER the carried-through residual block.
// (Read that function's emission order: summary, deprecated, param, returns,
// exception, example, seealso, since, THEN the residual lines, THEN <remarks>.)
// So retracting a surplus <remarks> moves it AHEAD of the occurrence that keeps
// the slot; the next scan therefore reads the OTHER one as occurrence 1, and the
// two swap places on every run -- a period-2 permutation that never reaches a
// fixed point. MEASURED, not hypothesized: a two-<remarks> shape oscillated
// md5 A/B/A across three cycles when this predicate was still
// IsSingularMatchContainer, which is a hard violation of the branch's binding
// zero-byte-diff criterion.
//
// So while the residual block sits where T3f deliberately put it, the engine
// simply cannot represent "a second <remarks> after the first"; a surplus
// <remarks> stays accounted and its text is still lost -- exactly as before this
// task, no better and no worse. Both tagoccurrence.TwoRemarks* shapes pin that,
// so the outcome is uniform and visible instead of depending on whether the
// symbol happens to have facts.
function IsRetractableSurplusContainer(const ATagName: string): Boolean;
begin
  Result:= IsSingularMatchContainer(ATagName) and (not SameText(ATagName, 'remarks'));
end;

// v(ADP3 T3h): ParseXmlDoc's own per-tag normalization of a captured body, in
// ONE place so a located body is normalized EXACTLY as the parsed one was --
// <example> is Trim (a code sample's interior spacing is content), every other
// container is CollapseWhitespace. Reading these apart would make the fix
// visible as whitespace churn on shapes it is supposed to leave alone.
function NormalizeContainerBody(const ATagName, ABody: string): string;
begin
  Result:= if SameText(ATagName, 'example') then Trim(ABody) else TDocCommentParser.CollapseWhitespace(ABody);
end;

// v(ADP3 T3h): every match of ARe replaced by an EQUAL-LENGTH run of spaces
// (line breaks kept as they are, so the masked copy has the same line structure
// as well as the same length). That is the whole trick this task turns on: a
// DELETING strip -- StripElement, hence BuildStandaloneFor -- destroys offsets,
// so a match found in a stripped copy cannot be read back out of the original;
// a length-preserving mask keeps every offset valid in BOTH, which makes "which
// occurrence is genuinely standalone" and "what does that occurrence say" the
// same question, answered once, instead of two answers that can disagree.
function MaskMatches(const S: string; const ARe: TRegEx): string;
var
  MC: TMatchCollection;
  I : Integer         ;
  J : Integer         ;
begin
  Result:= S;
  MC:= ARe.Matches(S);
  for I:= 0 to MC.Count - 1 do
    for J:= MC[I].Index to MC[I].Index + MC[I].Length - 1 do
      if (Result[J] <> #13) and (Result[J] <> #10) then Result[J]:= ' ';
end;

class function TDocBlockScanner.StandaloneBodyOf(const ARawBlock, ATagName, AFallback: string): string;
var
  Cleaned : string ;
  Masked  : string ;
  Own     : Integer;
  I       : Integer;
  M       : TMatch ;
  OpenLen : Integer;
  CloseLen: Integer;
  BodyLen : Integer;
  Body    : string ;
begin
  Result:= AFallback;
  Own:= ContainerIndexOf(ATagName);
  // The body arithmetic below assumes a FIXED-LENGTH, attribute-free opening tag
  // ('<tag>'), which is true of exactly the singular-match containers -- and not
  // by coincidence: <param>/<exception> are plural PRECISELY because they have a
  // natural key, the key lives in an attribute, and the attribute is what makes
  // their opening tag variable-length. Passing one of those would silently read
  // the wrong characters (off by the length of ' name="..."'), so it is refused
  // loudly instead. They need nothing from this function anyway: their emitters
  // correlate occurrences by name/cref and already read the right body.
  if not IsSingularMatchContainer(ATagName) then
    raise EInvalidOpException.CreateFmt(
      'TDocRegions.StandaloneBodyOf: "%s" is not a singular-match container. ' +
      'Only tags whose opening form is a bare <tag> can have their body located ' +
      'by offset here; <param>/<exception> carry an attribute and are correlated ' +
      'by key at their own emission sites instead.', [ATagName]);
  // The SAME text ParseXmlDoc matches against, so an offset means the same
  // thing here as it does there (see BuildCleaned's own remarks).
  Cleaned:= TDocCommentParser.BuildCleaned(ARawBlock);
  if Cleaned = '' then Exit;
  EnsureResidualRegexes;
  Masked:= Cleaned;
  for I:= Low(PRESERVED_VERBATIM_CONTAINERS) to High(PRESERVED_VERBATIM_CONTAINERS) do
    if I <> Own then Masked:= MaskMatches(Masked, RxLooseContainer[I]);
  // The parser's OWN strict pattern for this tag, on the masked copy: the
  // occurrence found is therefore both (a) genuinely standalone, by
  // BuildStandaloneFor's definition, and (b) exactly the span ParseXmlDoc would
  // have captured, so the arithmetic below lands on the parser's own body.
  M:= RxResContainer[Own].Match(Masked);
  if not M.Success then Exit;
  // Every one of the six singular containers has a FIXED-LENGTH opening tag
  // (no attributes in the strict pattern), and roIgnoreCase cannot change a
  // length -- so the body is the match minus '<tag>' and '</tag>', with no
  // capture group needed.
  OpenLen := Length(ATagName) + 2;
  CloseLen:= Length(ATagName) + 3;  // dl:ok magic-literal@9b28 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 3 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
  // v(ADP3 T3k, T3h minor 1): FAIL-CLOSED CHECK ON THE PATTERN, not just on the
  // caller. The refusal above guards the tag NAME; this guards the thing the
  // arithmetic actually depends on -- that the matched opening really is the
  // bare literal '<tag>'. Both facts hold today, but they are held by DIFFERENT
  // declarations: IsSingularMatchContainer names the tags, while the opening
  // form lives in PRESERVED_CONTAINER_PATTERNS, and only the second one makes
  // OpenLen correct.
  //
  // Those pattern arrays get edited whenever tag handling changes, and the
  // harvester tasks that change tag handling run next. If a pattern ever gains
  // attribute tolerance, Copy() below starts at the wrong offset, the body is
  // read past the attribute, and the emitter writes CORRUPTED TEXT -- silently,
  // because nothing downstream can tell a mis-offset body from a real one.
  // T3h's own self-review raised exactly this hazard for the caller dimension
  // and left the pattern dimension open; the pattern dimension is the door far
  // more likely to be opened.
  //
  // Degrading to AFallback is strictly safe: it is the value the parser already
  // produced for this tag, i.e. the behaviour of every build before
  // StandaloneBodyOf existed.
  if not SameText(Copy(Masked, M.Index, OpenLen), '<' + ATagName + '>') then Exit;
  BodyLen := M.Length - OpenLen - CloseLen;
  if BodyLen <= 0 then Exit;
  // Read out of the UNMASKED text: anything legitimately nested inside this
  // genuinely-standalone occurrence comes back verbatim. Reading the masked (or
  // stripped) copy instead is what mangled '<deprecated>Added in <since>2.0
  // </since> and still valid.' down to 'Added in  and still valid.' in an
  // earlier round -- the reason every content read in MergeComment was moved off
  // the filtered views in the first place.
  Body:= NormalizeContainerBody(ATagName, Copy(Cleaned, M.Index + OpenLen, BodyLen));
  // An EMPTY located body defers to AFallback rather than overriding it, which
  // reproduces ParseXmlDoc's own 'if Result.Summary = '' then <untagged-prefix
  // fallback>' semantics: for <summary> specifically, a present-but-empty tag is
  // exactly when the parser adopts the region's leading prose, and returning ''
  // here would blank a summary the parser had legitimately filled. For every
  // other container the fallback is that container's own parsed value, which is
  // '' too on this shape, so deferring changes nothing.
  if Body = '' then Exit;
  Result:= Body;
end;

{ True when ARawBlock carries a BROKEN managed fence -- an AUTO_BEGIN that never
  reaches an AUTO_END, or an AUTO_END with no AUTO_BEGIN before it.

  Either shape is ambiguous corruption: the engine cannot tell where its own
  content ends and the author's begins, so it must not rewrite the region at all.
  MergeComment consults this FIRST and returns '' -- see the call site for why
  that is the safe landing and why the previous protection (the engine merely
  having nothing to emit) was an accident rather than a guard.

  Deliberately a plain line scan over the RAW block, not a parse: the block is by
  definition malformed, so anything that needs it to be well-formed is the wrong
  tool. Mirrors RegionFullyEngineOwned and StripRegion, which already fail closed
  on precisely these two shapes. }
function HasMalformedManagedFence(const ARawBlock: string): Boolean;
var
  Lines: TArray<string>;
  I, J : Integer       ;
begin
  Result:= False;
  if Pos(AUTO_BEGIN, ARawBlock) + Pos(AUTO_END, ARawBlock) = 0 then Exit; { fast path: no fence at all }
  Lines:= ARawBlock.Split([sLineBreak, #10, #13]);
  I:= 0;
  while I <= High(Lines) do
  begin
    if Pos(AUTO_BEGIN, Lines[I]) > 0 then
    begin
      J:= I;
      while (J <= High(Lines)) and (Pos(AUTO_END, Lines[J]) = 0) do Inc(J);
      if J > High(Lines) then Exit(True); { BEGIN with no END }
      I:= J + 1;
      Continue;
    end;
    if Pos(AUTO_END, Lines[I]) > 0 then Exit(True); { END with no opening BEGIN }
    Inc(I);
  end;
end;

// SplitResidualLines state and helpers (150 DQ: the 388-line body split into one routine per pass; no logic change).
type
  // One span of ARawBlock the engine can re-emit on its own. Dropped spans are
  // retracted: the emitter must NOT see them, because the line carrying them
  // is being handed back to the author verbatim instead.
  TResSpan = record
    Lo, Hi        : Integer;
    // v(ADP3 T3h): index into PRESERVED_VERBATIM_CONTAINERS, or -1 for a span
    // that is not a container at all (a <see>/<seealso>, a bare <deprecated/>,
    // an engine marker, the untagged summary prefix). Needed to count a
    // container's occurrences separately per tag, and to tell "nested inside
    // ANOTHER container" from "nested inside itself".
    TagIx         : Integer;
    IsExample     : Boolean;
    // v(ADP3 T3f review, IMPORTANT 2 and 3): True when the engine REGENERATES
    // this span's content rather than round-tripping it -- any <remarks> (the
    // facts fence is rebuilt every run), and any span carrying an engine
    // marker (a marked <summary>/<param>/<returns>, whose content is refilled
    // from the harvest or the mined return cases). Such a span must never be
    // retracted: handing it back verbatim would freeze engine-generated text
    // as un-maintained, un-strippable author content AND leave the engine to
    // emit a SECOND <remarks>/<returns> beside the frozen copy -- a one-way
    // ratchet from engine content to author content.
    NonRetractable: Boolean;
    Dropped       : Boolean;
  end;

  // The working state of one SplitResidualLines call, threaded through its passes.
  TResidualScan = record
    EmitsOwnRemarks: Boolean;
  RawLines : TArray<string> ;
  Joined   : string         ;
  LineLo   : TArray<Integer>;
  LineHi   : TArray<Integer>;
  Accounted: TArray<Boolean>;
  Residual : TArray<Boolean>;
  // v(ADP3 T3d, T3f minor 3): a line that overlaps a NON-RETRACTABLE span.
  // It can never be carried through (that would duplicate the tag), so it is
  // forced back to accounted -- but ONLY it, not the rest of the region.
  Blocked  : TArray<Boolean>;
  InFence  : TArray<Boolean>;
  Spans    : TArray<TResSpan>;
  end;

procedure ResAddSpan(var S: TResidualScan; APos, ALen, ATagIx: Integer; AIsExample, AIsRemarks: Boolean);
var
  Body: string;
begin
  if ALen <= 0 then Exit;
  Body:= Copy(S.Joined, APos, ALen);
  SetLength(S.Spans, Length(S.Spans) + 1);
  S.Spans[High(S.Spans)].Lo            := APos;
  S.Spans[High(S.Spans)].Hi            := APos + ALen - 1;
  S.Spans[High(S.Spans)].TagIx         := ATagIx;
  S.Spans[High(S.Spans)].IsExample     := AIsExample;
  // Tested with RxResEngineMarker itself rather than a second, literal
  // spelling of the marker text -- one definition of "an engine marker",
  // so this test can never drift from what the mask accounts for.
  //
  // v(ADP3 T3d, T3f minor 1): the <remarks> arm is now CONDITIONAL. It used
  // to be an unconditional AIsRemarks, which is broader than its own
  // justification: the rule exists to stop the engine freezing its OWN
  // regenerated text and to stop it emitting a SECOND <remarks> beside a
  // frozen copy, and NEITHER hazard exists for a <remarks> that carries no
  // fence and no marker when the engine is going to emit no <remarks> at
  // all. On that shape the unconditional rule aborted the carry-through and
  // dropped the tail with no duplicate to avoid and no stale fact to trade
  // against -- a strict regression against the first cut of this mechanism,
  // which preserved it. The two real hazards are tested directly instead:
  //   * AEngineEmitsOwnRemarks -- the caller has already established that
  //     RenderFactsBlock produces something, so a retracted author
  //     <remarks> would sit verbatim beside the engine's own. Computed by
  //     the caller because only it holds AFacts (see MergeComment's call).
  //   * a fence inside the span -- its lines are engine-generated and
  //     re-derived every run. The marker test below would ALSO catch this
  //     (AUTO_BEGIN is itself a drag-lint HTML marker), but relying on that
  //     coincidence would make the fence's protection depend on the fence's
  //     spelling continuing to match a generic pattern, so it is asserted
  //     here in its own right.
  S.Spans[High(S.Spans)].NonRetractable:=
    (AIsRemarks and (S.EmitsOwnRemarks or Body.Contains(AUTO_BEGIN)))
    or RxResEngineMarker.IsMatch(Body);
  S.Spans[High(S.Spans)].Dropped       := False;
end;

procedure ResAddMatches(var S: TResidualScan; const ARe: TRegEx; ATagIx: Integer; AIsExample, AIsRemarks: Boolean);
var
  MC: TMatchCollection;
  M : Integer         ;
begin
  MC:= ARe.Matches(S.Joined);
  for M:= 0 to MC.Count - 1 do
    ResAddSpan(S, MC[M].Index, MC[M].Length, ATagIx, AIsExample, AIsRemarks);
end;

// v(ADP3 T3h): True when span AIx sits entirely inside the span of a
// DIFFERENT container -- i.e. it is a nested look-alike, whose line the OUTER
// container already accounts for, so it never needs a slot of its own and can
// never be "surplus". Same containment shape as the multi-line-<example>
// nesting test below; TagIx is what makes "a different container" expressible
// (a span can only ever be compared against another CONTAINER, never against
// a marker or a <see>, and never against itself).
function ResNestedInOtherContainer(const S: TResidualScan; AIx: Integer): Boolean;
var
  K2: Integer;
begin
  Result:= False;
  for K2:= 0 to High(S.Spans) do
    if (S.Spans[K2].TagIx >= 0) and (S.Spans[K2].TagIx <> S.Spans[AIx].TagIx)
       and (S.Spans[K2].Lo <= S.Spans[AIx].Lo) and (S.Spans[AIx].Hi <= S.Spans[K2].Hi) then
      Exit(True);
end;

// Pass 1: split the raw block into lines and build the joined text with per-line offsets. False = empty.
function ResSplitJoin(var S: TResidualScan; const ARawBlock: string): Boolean;
var
  I : Integer       ;
  Sb: TStringBuilder;
begin
  Result:= False;
  S.RawLines:= ARawBlock.Split([sLineBreak, #10, #13]);
  if Length(S.RawLines) = 0 then Exit(False);

  // An LF-joined copy of the same lines: identical to ARawBlock as far as tag
  // matching is concerned (a line break is a line break to every pattern
  // here), but with trivially computable 1-based per-line offsets -- exactly
  // one separator character per break. Line I occupies [LineLo[I]..LineHi[I]];
  // an EMPTY line yields Hi = Lo - 1, an empty range, which every loop below
  // simply skips.
  SetLength(S.LineLo, Length(S.RawLines));
  SetLength(S.LineHi, Length(S.RawLines));
  Sb:= TStringBuilder.Create;
  try
    for I:= 0 to High(S.RawLines) do
    begin
      if I > 0 then Sb.Append(#10);
      S.LineLo[I]:= Sb.Length + 1;
      Sb.Append(S.RawLines[I]);
      S.LineHi[I]:= Sb.Length;
    end;
    S.Joined:= Sb.ToString;
  finally
    Sb.Free;
  end;
  if S.Joined = '' then Exit(False);
  Result:= True;
end;

// Pass 2: collect every span the engine can re-emit on its own.
procedure ResCollectSpans(var S: TResidualScan);
var
  I: Integer;
begin
  EnsureResidualRegexes;

  for I:= Low(PRESERVED_VERBATIM_CONTAINERS) to High(PRESERVED_VERBATIM_CONTAINERS) do
    ResAddMatches(S, RxResContainer[I], I,
      SameText(PRESERVED_VERBATIM_CONTAINERS[I], 'example'),
      SameText(PRESERVED_VERBATIM_CONTAINERS[I], 'remarks'));
  // <see>/<seealso>/<deprecated/> are round-tripped verbatim, so they ARE
  // retractable -- that is what lets an inline <see cref> inside an unmodeled
  // <para> stay on the author's own line instead of being hoisted out.
  ResAddMatches(S, RxResSee           , -1, False, False);
  ResAddMatches(S, RxResDeprecatedBare, -1, False, False);
  // Engine markers carry AUTO_MARKER_LEAD by construction, so AddSpan marks
  // every one of them non-retractable: a line mixing the engine's own
  // bookkeeping with author content is ambiguous, and this whole mechanism
  // fails closed on ambiguity.
  ResAddMatches(S, RxResEngineMarker  , -1, False, False);

  // ParseXmlDoc's untagged-prefix fallback: when no <summary> body survives,
  // the run before the first '<' (or the WHOLE text, when there is no '<' at
  // all) becomes the summary -- so the engine does re-emit it, and it is
  // accounted for. When a real <summary> body IS present the fallback never
  // fires, so leading prose there is genuinely unrepresented and must stay
  // residual.
  var SumM: TMatch:= RxResSummaryBody.Match(S.Joined);
  if (not SumM.Success) or (Trim(SumM.Groups[1].Value) = '') then
  begin
    var LtPos: Integer:= Pos('<', S.Joined);
    if LtPos = 0 then ResAddSpan(S, 1, Length(S.Joined), -1, False, False)
    else if LtPos > 1 then ResAddSpan(S, 1, LtPos - 1, -1, False, False);
  end;
end;

// Pass 3: mark the lines inside managed fences. False = unterminated fence (fail closed).
function ResMarkFences(var S: TResidualScan): Boolean;
var
  I, J, K: Integer;
begin
  Result:= False;
  // v(ADP3 T3f review, IMPORTANT 2): lines inside an AUTO_BEGIN..AUTO_END fence
  // are ENGINE-GENERATED and re-derived on every run, so they can never be
  // author content and must never be carried through -- not even when the
  // <remarks> element around them has been retracted, and not when the fence is
  // orphaned outside any <remarks> at all. Carrying them through freezes a fact
  // the engine should keep maintaining, and strips its markers off so
  // `document --strip` can no longer remove it.
  //
  // An AUTO_BEGIN with no matching AUTO_END is ambiguous corruption: abort the
  // whole mechanism and leave the region exactly as it is, the same way
  // RegionFullyEngineOwned and StripRegion both already fail closed on it.
  SetLength(S.InFence, Length(S.RawLines));
  I:= 0;
  while I <= High(S.RawLines) do
    if Pos(AUTO_BEGIN, S.RawLines[I]) > 0 then
    begin
      J:= I;
      while (J <= High(S.RawLines)) and (Pos(AUTO_END, S.RawLines[J]) = 0) do Inc(J);
      if J > High(S.RawLines) then Exit(False); // unterminated fence -- fail closed
      for K:= I to J do S.InFence[K]:= True;
      I:= J + 1;
    end
    else Inc(I);
  Result:= True;
end;

// Pass 4: retract multi-line top-level <example> spans.
procedure ResDropMultilineExamples(var S: TResidualScan);
var
  I, J: Integer;
begin
  // A multi-line <example> that is not nested inside another container is
  // retracted up front: see this function's interface remarks for why the
  // engine cannot faithfully re-serialize a code sample. Nested ones are left
  // accounted, so shapes where <example> sits inside <remarks>/<since>/... keep
  // behaving exactly as they did before.
  for I:= 0 to High(S.Spans) do
    if S.Spans[I].IsExample
       and (Copy(S.Joined, S.Spans[I].Lo, S.Spans[I].Hi - S.Spans[I].Lo + 1).Contains(#10)) then
    begin
      var Nested: Boolean:= False;
      for J:= 0 to High(S.Spans) do
        if (J <> I) and (S.Spans[J].Lo <= S.Spans[I].Lo) and (S.Spans[I].Hi <= S.Spans[J].Hi) then
        begin
          Nested:= True;
          Break;
        end;
      if not Nested then S.Spans[I].Dropped:= True;
    end;
end;

// Pass 5: retract surplus occurrences of the singular-match containers.
procedure ResDropSurplusOccurrences(var S: TResidualScan);
var
  // v(ADP3 T3h): occurrence counter for the surplus pass. Declared HERE, and
  // reset explicitly per tag, rather than as an inline `var Ordinal: Integer:= 0`
  // inside the loop body -- an inline declaration in a loop is a footgun worth
  // avoiding in a function this delicate, and "reset once per tag" is the whole
  // correctness condition when a region carries surplus occurrences of TWO
  // different tags (covered by tagoccurrence.TwoSinceAndTwoSummary).
  Ordinal  : Integer        ;
  I, J     : Integer;
begin
  // v(ADP3 T3h, register N2/D11): SURPLUS occurrences of a SINGULAR-MATCH
  // container are retracted, so their lines come back verbatim.
  //
  // This is THIS FUNCTION's own rule -- "the engine owns a line only when it can
  // represent EVERYTHING on it" -- applied to a capacity the mask was not
  // testing. The mask accounted for every MATCH of a container pattern, while
  // TParsedDoc holds exactly ONE body for these six tags (ParseXmlDoc reads them
  // with .Match, not .Matches); so an author who wrote two <since> tags had the
  // second one accounted -- hence NOT carried through -- and then never emitted,
  // i.e. silently deleted. Counting occurrences here is what makes the mask
  // agree with the parser's actual capacity rather than with its patterns.
  //
  // Ordinal 1 is the occurrence the emitter will use, and it is chosen by the
  // SAME rule StandaloneBodyOf uses: the first one that is not nested inside
  // another container. (A nested look-alike is skipped, not counted: its line is
  // accounted by the OUTER container regardless, and it competes for no slot.)
  // Spans for one tag are appended in match order, so ordinal order is source
  // order.
  //
  // A NonRetractable surplus is deliberately LEFT ACCOUNTED -- the conservative
  // direction. Retracting it would freeze engine-regenerated text (a marked
  // <summary>/<returns>, say, which only a corrupted or hand-duplicated file can
  // carry twice) as un-maintained, un-strippable author content, which this
  // function already argues is the worse failure; the surplus text is then still
  // lost, exactly as before this task, rather than newly damaged.
  //
  // <remarks> is excluded from the whole pass for a separate, structural reason
  // -- see IsRetractableSurplusContainer, and the TwoRemarks* fixture shapes
  // that pin the outcome.
  //
  // v(ADP3 T3k, Group 2b item 5): ON PURPOSE, this pass cannot see the BARE
  // self-closing '<deprecated/>' form. That span is added with TagIx = -1 (it is
  // not one of the paired containers this loop indexes by), so `Spans[J].TagIx =
  // I` never selects it and a SURPLUS bare <deprecated/> is still silently
  // dropped rather than retracted to its line. Harmless -- the form carries no
  // text, so nothing an author wrote is lost, which is the only reason it is
  // acceptable to leave. But it IS an uncovered instance of the class this pass
  // exists to handle, and stating that here is the difference between a
  // deliberate exclusion and an oversight nobody rediscovers.
  for I:= Low(PRESERVED_VERBATIM_CONTAINERS) to High(PRESERVED_VERBATIM_CONTAINERS) do
  begin
    if not IsRetractableSurplusContainer(PRESERVED_VERBATIM_CONTAINERS[I]) then Continue;
    Ordinal:= 0;
    for J:= 0 to High(S.Spans) do
      if (S.Spans[J].TagIx = I) and (not S.Spans[J].Dropped) and (not ResNestedInOtherContainer(S, J)) then
      begin
        Inc(Ordinal);
        if (Ordinal > 1) and (not S.Spans[J].NonRetractable) then S.Spans[J].Dropped:= True;
      end;
  end;
end;

// One retraction step of the fixed-point closure for span AIx (150 DQ: split out of ResRetractToFixpoint to cut its nesting; no logic change). True when anything changed.
function ResRetractSpan(var S: TResidualScan; AIx: Integer): Boolean;
var
  K: Integer;
begin
  Result:= False;
  for K:= 0 to High(S.RawLines) do
    if S.Residual[K] and (S.Spans[AIx].Lo <= S.LineHi[K]) and (S.LineLo[K] <= S.Spans[AIx].Hi) then
    begin
      // v(ADP3 T3f review, IMPORTANT 2 and 3): a span whose content the
      // engine regenerates cannot be handed back. There is no third
      // option for THAT LINE -- emitting it verbatim WITHOUT retracting
      // the span duplicates the tag (measured: two <returns>, one
      // permanently stale), and retracting the span freezes engine
      // content. So the line loses its carry-through and falls back to
      // the pre-v(ADP3 T3f) behaviour, which drops the unmodeled text on
      // it. That is a real, disclosed non-improvement for this shape,
      // chosen deliberately over a malformed comment carrying a fact the
      // engine has silently stopped maintaining.
      //
      // v(ADP3 T3d, T3f minor 3): the blast radius is now THE OFFENDING
      // LINE, not the whole region. This used to Exit outright, which
      // aborted the mechanism for every OTHER line too -- so an innocent
      // <value> sitting on its own line, overlapping nothing
      // non-retractable, was deleted because a DIFFERENT line elsewhere
      // in the same comment happened to mix author text into an
      // engine-marked tag. Nothing about that innocent line is
      // ambiguous, and the fail-closed argument above says nothing about
      // it. Blocking just this line keeps the argument exactly as narrow
      // as its own justification: the line stays accounted (so its spans
      // are still emitted, unduplicated) and every other residual line
      // still carries through.
      //
      // Note the two OTHER fail-closed exits in this function still
      // abort the WHOLE region, and correctly so: an unterminated fence
      // means the region's engine/author boundary cannot be established
      // at all, which is a statement about the region, not a line.
      if S.Spans[AIx].NonRetractable then
      begin
        if not S.Blocked[K] then
        begin
          S.Blocked[K] := True;
          S.Residual[K]:= False;
          Result     := True;
        end;
        Continue;
      end;
      S.Spans[AIx].Dropped:= True;
      Result:= True;
      Break;
    end;
end;

// Pass 6: fixed-point closure of accounted / residual / blocked lines.
procedure ResRetractToFixpoint(var S: TResidualScan);
var
  I, J: Integer;
  Changed: Boolean;
begin
  // Fixed-point closure. Retracting a span can leave a line that was accounted
  // only BECAUSE of it newly residual, which can in turn retract further
  // spans; the loop is monotone (spans are only ever dropped, residual lines
  // only ever added, lines only ever blocked), so it terminates in at most
  // Length(Spans) + Length(RawLines) rounds.
  SetLength(S.Accounted, Length(S.Joined) + 1);
  SetLength(S.Residual , Length(S.RawLines));
  SetLength(S.Blocked  , Length(S.RawLines));
  repeat
    for J:= 1 to Length(S.Joined) do S.Accounted[J]:= False;
    for I:= 0 to High(S.Spans) do
      if not S.Spans[I].Dropped then
        for J:= S.Spans[I].Lo to S.Spans[I].Hi do S.Accounted[J]:= True;

    for I:= 0 to High(S.RawLines) do
    begin
      S.Residual[I]:= False;
      if S.InFence[I] then Continue; // engine-generated, re-derived: never author content
      if S.Blocked[I] then Continue; // see the NonRetractable arm below
      for J:= S.LineLo[I] to S.LineHi[I] do
        if (not S.Accounted[J]) and (S.Joined[J] > ' ') then
        begin
          S.Residual[I]:= True;
          Break;
        end;
    end;

    Changed:= False;
    for I:= 0 to High(S.Spans) do
      if (not S.Spans[I].Dropped) and ResRetractSpan(S, I) then Changed:= True;
  until not Changed;
end;

// Pass 7: hand the residual lines back and rebuild the accounted raw block. False = nothing residual.
function ResEmitCarried(const S: TResidualScan; var AAccountedRaw: string; var AResidualLines: TArray<string>): Boolean;
var
  I, K    : Integer       ;
  First   : Boolean       ;
  ResCount: Integer       ;
  Sb      : TStringBuilder;
begin
  Result:= False;
  ResCount:= 0;
  for I:= 0 to High(S.RawLines) do if S.Residual[I] then Inc(ResCount);
  if ResCount = 0 then Exit(False); // nothing unrepresented: caller stays on the pre-v(ADP3 T3f) path

  SetLength(AResidualLines, ResCount);
  K    := 0;
  First:= True;
  Sb   := TStringBuilder.Create;
  try
    for I:= 0 to High(S.RawLines) do
      if S.Residual[I] then
      begin
        // Right-trimmed only: leading whitespace IS the indentation this
        // whole mechanism exists to preserve. Trailing whitespace would
        // otherwise be written back into the source, and (being idempotent
        // to remove) costs nothing to drop.
        AResidualLines[K]:= TrimRight(S.RawLines[I]);
        Inc(K);
      end
      else
      begin
        if not First then Sb.Append(sLineBreak);
        Sb.Append(S.RawLines[I]);
        First:= False;
      end;
    AAccountedRaw:= Sb.ToString;
  finally
    Sb.Free;
  end;
  Result:= True;
end;

class function TDocBlockScanner.SplitResidualLines(const ARawBlock: string;
  AEngineEmitsOwnRemarks: Boolean;
  out AAccountedRaw: string; out AResidualLines: TArray<string>): Boolean;
var
  S: TResidualScan;
begin
  AAccountedRaw := ARawBlock;
  AResidualLines:= nil;
  Result        := False;
  S:= Default(TResidualScan);
  S.EmitsOwnRemarks:= AEngineEmitsOwnRemarks;
  if not ResSplitJoin(S, ARawBlock) then Exit;
  ResCollectSpans(S);
  if not ResMarkFences(S) then Exit;
  ResDropMultilineExamples(S);
  ResDropSurplusOccurrences(S);
  ResRetractToFixpoint(S);
  Result:= ResEmitCarried(S, AAccountedRaw, AResidualLines);
end;

// v210 DOCAPPLY: a second hand-written <remarks> was accounted by the residual
// mask (IsRetractableSurplusContainer excludes <remarks>) and never re-emitted,
// so `document --apply` deleted it. Counting them lets MergeComment refuse the
// region instead. Nested look-alikes are stripped first (BuildStandaloneFor's
// rule); a fenced engine <remarks> with no prose of its own does not count.
class function TDocRegions.CountAuthorRemarks(const ARawBlock: string): Integer;
var
  Text: string ;
  Tag : string ;
  M   : TMatch ;
  Body: string ;
  RxTag, RxPrefix, RxMarker: TRegEx;
begin
  Result:= 0;
  if not ContainsText(ARawBlock, '<remarks') then Exit;
  Text:= ARawBlock;
  for Tag in PRESERVED_VERBATIM_CONTAINERS do
    if not SameText(Tag, 'remarks') then Text:= TDocBlockScanner.StripElement(Text, Tag);
  RxTag   := TRegEx.Create('</?remarks(?:\s[^>]*)?>', [roIgnoreCase]);
  RxPrefix:= TRegEx.Create('(?m)^\s*///');
  RxMarker:= TRegEx.Create('<!--\s*drag-lint[\s\S]*?-->', [roIgnoreCase]);
  for M in TRegEx.Matches(Text, ContainerLoosePattern('remarks'), [roIgnoreCase]) do
  begin
    Body:= RxTag.Replace(M.Value, '');
    Body:= RxPrefix.Replace(Body, '');
    Body:= TDocBlockScanner.StripManagedBlock(Body);
    Body:= RxMarker.Replace(Body, '');
    if Trim(Body) <> '' then Inc(Result);
  end;
end;

class function TDocMarkers.IsManagedText(const S: string): Boolean;
begin
  { AUTO_TYPE counts: it is engine-generated content by definition (see the
    constant), so every consumer that asks "did we write this?" must say yes.
    AUTO_SUM (v(SESSION 74)) counts for exactly the same reason. }
  Result:= StartsStr(AUTO_MARK, TrimLeft(S)) or StartsStr(AUTO_TYPE, TrimLeft(S))
        or StartsStr(AUTO_EXC, TrimLeft(S))  or StartsStr(AUTO_SUM, TrimLeft(S));
end;

// v(ADP3 T3, promoted to a class function in v(ADP3 T9)): True when S is
// engine-owned WITHOUT regard to emptiness -- carries AUTO_MARK, or is the
// legacy 'TODO: describe.' sentinel (the pre-v(ADP3) format; still self-heals
// here). Used for <summary> and <returns> ONLY: marked there means engine-owned,
// full stop, regardless of what follows the marker -- see the plan's own
// recorded deviation (a human edit inside the markers is not separable from "the
// source comment changed", so both refresh; ownership changes hands only by
// REMOVING the marker, never by the engine sniffing content). v(ADP3 T3 review
// round 2): a content-keyed exception was tried here and reverted -- an exact-
// string compare against generated text is content-keyed ownership by the back
// door, MORE brittle than the StartsText('Observed:') sniff Task 1 deleted
// (exact equality survives neither whitespace normalization nor legitimate
// drift, where a prefix match would have survived both) -- see MergeComment's
// own remarks for the reproduced breakage.
class function TDocMarkers.IsEngineOwnedTagText(const S: string): Boolean;
begin
  Result:= IsManagedText(S) or SameText(Trim(S), 'TODO: describe.');
end;

class function TDocMarkers.IsEngineSummaryBody(const S: string): Boolean;
begin
  Result:= StartsStr(AUTO_SUM, TrimLeft(S));
end;

class function TDocMarkers.StripMark(const S: string): string;
begin
  Result:= TrimLeft(S);
  if StartsStr(AUTO_MARK, Result) then
    Result:= Copy(Result, Length(AUTO_MARK) + 1, MaxInt)
  else if StartsStr(AUTO_TYPE, Result) then
    Result:= Copy(Result, Length(AUTO_TYPE) + 1, MaxInt)
  else if StartsStr(AUTO_EXC, Result) then
    Result:= Copy(Result, Length(AUTO_EXC) + 1, MaxInt)
  else if StartsStr(AUTO_SUM, Result) then
    Result:= Copy(Result, Length(AUTO_SUM) + 1, MaxInt);
end;

class function TDocMarkers.IsManagedDesc(const S: string): Boolean;
begin
  Result:= IsManagedText(S) or (Trim(S) = '')
        or SameText(Trim(S), 'TODO: describe.');
end;

// v(ADP3 T1) review fix: the ONE presentation-layer stripper. StripMark (the
// primitive) handles the LEADING marker + the unconditional TrimLeft; this
// layers on top of it a global removal of any EMBEDDED AUTO_MARK occurrence
// (needed for a compound raw blob like MCP's params_json, where the marker
// sits mid-string inside a per-param "desc" value, not at string position 1)
// plus the AUTO_BEGIN/AUTO_END fence marker TEXT wherever it appears in S --
// the facts LINES a fence wraps are left completely untouched, only the two
// marker strings themselves are removed. Swept for fence-PARSING consumers
// before writing this: every consumer that locates content BY the fence
// (StripManagedBlock, Doc.Drift's ExtractManagedBlockBody, Doc.Batch's
// HasManagedBlock) operates on the RAW read-path value, never on this
// function's output, so stripping the fence here for display cannot break
// any of them.
class function TDocMarkers.StripForDisplay(const S: string): string;
begin
  Result:= StripMark(S);
  Result:= StringReplace(Result, AUTO_MARK,  '', [rfReplaceAll]);
  Result:= StringReplace(Result, AUTO_SUM,   '', [rfReplaceAll]);
  Result:= StringReplace(Result, AUTO_BEGIN, '', [rfReplaceAll]);
  Result:= StringReplace(Result, AUTO_END,   '', [rfReplaceAll]);
  Result:= Trim(Result);
end;

const
  FACT_PARA_OPEN  = '<para>';
  FACT_PARA_CLOSE = '</para>';
  FACT_SLASHES    = '///';

// v(1.20.5): the RIGHTMOST blank at or before AUpTo (and at position 2 or later)
// in S, optionally only one that follows ',' or ';' -- an entry boundary. 0 when
// there is none.
function LastBreakBlank(const S: string; AUpTo: Integer; AEntryBoundary: Boolean): Integer;
var
  K, Top: Integer;
begin
  Top:= if AUpTo < Length(S) then AUpTo else Length(S);
  for K:= Top downto 2 do
    if (S[K] = ' ') and ((not AEntryBoundary) or CharInSet(S[K - 1], [',', ';'])) then Exit(K);
  Result:= 0;
end;

// v(1.20.5, owner ruling 2026-09-29): break ONLY a line that would exceed the
// limit, and only at a blank; every line at or under it stays byte-identical.
function WrapFactLine(const APrefix, AText: string): TArray<string>;
var
  Rest  : string;
  Budget: Integer;
  B     : Integer;
  L     : TList<string>;
begin
  Result:= [APrefix + AText];
  if Length(APrefix) + Length(AText) <= DOC_FACT_MAX_COLS then Exit;
  { a legacy line (no <para>) stays whole: FoldFactLine cannot fold it back, so
    its continuation lines would be orphans in the fence }
  if not AText.StartsWith(FACT_PARA_OPEN) then Exit;
  L:= TList<string>.Create;
  try
    Rest  := AText;
    Budget:= DOC_FACT_MAX_COLS - Length(APrefix);
    while Length(Rest) > Budget do
    begin
      { Budget + 1: a blank AT Budget + 1 leaves a chunk of exactly Budget. }
      B:= LastBreakBlank(Rest, Budget + 1, True);
      if B = 0 then B:= LastBreakBlank(Rest, Budget + 1, False);
      { no blank inside the window: one token longer than the budget. Emitting
        it whole is the only option that does not change the text. }
      if B = 0 then Break;
      L.Add(APrefix + Copy(Rest, 1, B - 1));
      Rest:= Copy(Rest, B + 1, MaxInt);
    end;
    L.Add(APrefix + Rest);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function FoldFactLine(const ALines: TArray<string>; AStart: Integer;
  out ALast: Integer): string;
var
  K     : Integer;
  S, C  : string;
  Joined: string;
  P     : Integer;
begin
  ALast := AStart;
  Result:= ALines[AStart].TrimRight([#13]);
  if (not Result.Contains(FACT_PARA_OPEN)) or Result.Contains(FACT_PARA_CLOSE) then Exit;
  Joined:= Result;
  for K:= AStart + 1 to High(ALines) do
  begin
    S:= ALines[K].TrimRight([#13]);
    { FAIL-SAFE: anything that is not a plain continuation abandons the fold,
      so an unterminated <para> never swallows the fence or the next fact. }
    if S.Contains(AUTO_END) or S.Contains(AUTO_BEGIN) or S.Contains(FACT_PARA_OPEN) then Exit;
    C:= TrimLeft(S);
    if not C.StartsWith(FACT_SLASHES) then Exit;
    P     := Pos(FACT_SLASHES, S);
    Joined:= Joined + ' ' + TrimLeft(Copy(S, P + Length(FACT_SLASHES), MaxInt));
    if S.Contains(FACT_PARA_CLOSE) then
    begin
      ALast := K;
      Result:= Joined;
      Exit;
    end;
  end;
end;

function FactLinePrefix(const ALine: string): string;
var
  P: Integer;
begin
  P:= Pos(FACT_PARA_OPEN, ALine);
  if P > 0 then Exit(Copy(ALine, 1, P - 1));
  P:= Pos(FACT_SLASHES, ALine);
  if P = 0 then Exit('');
  Result:= Copy(ALine, 1, P + Length(FACT_SLASHES) - 1);
  if Copy(ALine, P + Length(FACT_SLASHES), 1) = ' ' then Result:= Result + ' ';
end;

function SelfTestFactWrap(out AFailure: string): Boolean;
const
  PFX         = '  /// ';
  ENTRY_COUNT = 200;
  CASE_COUNT  = 150;
  TOKEN_LEN   = 1500;
  LIST_FMT    = 'U%0:.3d.P%0:.3d (U%0:.3d.pas)';
  CASE_FMT    = 'Result:= Value%d';
  WORD_FMT    = 'word%.3dz';
  WORD_END    = 'z';
  BOUNDARY_TAIL = ', Y';
var
  Text   : string;
  Lines  : TArray<string>;
  CrLines: TArray<string>;
  I, L   : Integer;
  Folded : string;

  { Records the FIRST failed case only; later cases still run but cannot
    overwrite it, so the report names where the contract first broke. }
  procedure Expect(AOk: Boolean; const AWhy: string);
  begin
    if (not AOk) and (AFailure = '') then AFailure:= AWhy;
  end;

  function Joined(ACount: Integer; const AFmt, ASep: string): string;
  var
    Parts: TArray<string>;
    K    : Integer;
  begin
    SetLength(Parts, ACount);
    for K:= 0 to ACount - 1 do Parts[K]:= Format(AFmt, [K]);
    Result:= string.Join(ASep, Parts);
  end;

  { every line fits, starts with PFX, and every line but the last ends with AEnd }
  function WellWrapped(const ALines: TArray<string>; AEnd: Char): Boolean;
  var
    K: Integer;
  begin
    Result:= True;
    for K:= 0 to High(ALines) do
      Result:= Result and (Length(ALines[K]) <= DOC_FACT_MAX_COLS) and ALines[K].StartsWith(PFX)
        and ((K = High(ALines)) or ALines[K].EndsWith(AEnd));
  end;

  { the chunks after the prefix, rejoined by one blank }
  function Rejoined(const ALines: TArray<string>): string;
  var
    K    : Integer;
    Parts: TArray<string>;
  begin
    SetLength(Parts, Length(ALines));
    for K:= 0 to High(ALines) do Parts[K]:= Copy(ALines[K], Length(PFX) + 1, MaxInt);
    Result:= string.Join(' ', Parts);
  end;

begin
  AFailure:= '';

  { case 1: a short line is one line, byte-identical }
  Text := '<para>Called from: A (a.pas)</para>';
  Lines:= WrapFactLine(PFX, Text);
  Expect((Length(Lines) = 1) and (Lines[0] = PFX + Text), 'case 1 short line not returned as one identical line');

  { case 2: a 200-entry ', ' list wraps at entry boundaries }
  Text := FACT_PARA_OPEN + 'Used by: ' + Joined(ENTRY_COUNT, LIST_FMT, ', ') + FACT_PARA_CLOSE;
  Lines:= WrapFactLine(PFX, Text);
  Expect(Length(Lines) > 1, 'case 2 long list was not wrapped');
  Expect(WellWrapped(Lines, ','), 'case 2 a line is over the limit, lacks the prefix, or ends mid-entry');
  Expect(Lines[0].StartsWith(PFX + FACT_PARA_OPEN + 'Used by: '), 'case 2 line 1 lost the label');
  Expect(Rejoined(Lines) = Text, 'case 2 chunks do not rejoin to the text');

  { case 3: round trip through the fold }
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((Folded = PFX + Text) and (L = High(Lines)), 'case 3 fold of a wrapped list is not the text on its last line');

  { case 7: trailing CRs are stripped from every physical line (case 2's list) }
  SetLength(CrLines, Length(Lines));
  for I:= 0 to High(Lines) do CrLines[I]:= Lines[I] + #13;
  Folded:= FoldFactLine(CrLines, 0, L);
  Expect((not Folded.Contains(#13)) and (Folded = PFX + Text), 'case 7 fold with CRs kept a CR or differs from the text');

  { case 4: one blank-free token over the limit is returned whole }
  Text := FACT_PARA_OPEN + StringOfChar('X', TOKEN_LEN) + FACT_PARA_CLOSE;
  Lines:= WrapFactLine(PFX, Text);
  Expect((Length(Lines) = 1) and (Lines[0] = PFX + Text), 'case 4 an unbreakable token was split or changed');

  { case 5: a '; ' list breaks after ';' and round-trips }
  Text := FACT_PARA_OPEN + 'Returns: ' + Joined(CASE_COUNT, CASE_FMT, '; ') + FACT_PARA_CLOSE;
  Lines:= WrapFactLine(PFX, Text);
  Expect((Length(Lines) > 1) and WellWrapped(Lines, ';'), 'case 5 long ; list not wrapped after ;');
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((Folded = PFX + Text) and (L = High(Lines)), 'case 5 round trip failed');

  { case 6: an unterminated <para> must not swallow the fence END }
  Lines := ['  /// <para>Used by: A,', '  /// ' + AUTO_END];
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((L = 0) and (Folded = Lines[0]), 'case 6 unterminated para swallowed the fence END');
  { ...and each stop condition holds on its own, even when a '</para>' follows
    it: without that line the array's end would stop the fold and mask them. }
  Lines := ['  /// <para>Used by: A,', '  /// ' + AUTO_END, '  /// B</para>'];
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((L = 0) and (Folded = Lines[0]), 'case 6b fold ran through the fence END');
  Lines := ['  /// <para>Used by: A,', '  /// ' + AUTO_BEGIN, '  /// B</para>'];
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((L = 0) and (Folded = Lines[0]), 'case 6c fold ran through a fence BEGIN');
  Lines := ['  /// <para>Used by: A,', '  procedure X;', '  /// B</para>'];
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((L = 0) and (Folded = Lines[0]), 'case 6d fold ran through a non-/// line');

  { case 8: a single-line <para>...</para> folds to itself }
  Lines := ['  /// <para>Calls: X</para>', '  /// <para>Pure</para>'];
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((L = 0) and (Folded = Lines[0]), 'case 8 single-line para did not fold to itself');

  { case 9: the next line opening a new <para> stops the fold }
  Lines := ['  /// <para>Used by: A,', '  /// <para>Calls: X</para>'];
  Folded:= FoldFactLine(Lines, 0, L);
  Expect((L = 0) and (Folded = Lines[0]), 'case 9 fold ran into the next para');

  { case 10: FactLinePrefix with and without <para> }
  Expect(FactLinePrefix('    /// <para>Calls: X</para>') = '    /// ', 'case 10 FactLinePrefix with para');
  Expect(FactLinePrefix('  /// Calls: X') = '  /// ', 'case 10 FactLinePrefix without para');

  { case 11: each break is the RIGHTMOST boundary -- line 1 of case 2's list is
    within one entry of the limit, not merely under it }
  Text := FACT_PARA_OPEN + 'Used by: ' + Joined(ENTRY_COUNT, LIST_FMT, ', ') + FACT_PARA_CLOSE;
  Lines:= WrapFactLine(PFX, Text);
  Expect(Length(Lines[0]) > DOC_FACT_MAX_COLS - Length(Format(LIST_FMT, [ENTRY_COUNT - 1]) + ', '),
    'case 11 line 1 did not break at the rightmost entry boundary');

  { case 12: comma-free text with inner blanks falls back to the rightmost blank }
  Text := FACT_PARA_OPEN + Joined(ENTRY_COUNT, WORD_FMT, ' ') + FACT_PARA_CLOSE;
  Lines:= WrapFactLine(PFX, Text);
  Expect((Length(Lines) > 1) and (Rejoined(Lines) = Text), 'case 12 comma-free text not wrapped at a blank');
  Expect(WellWrapped(Lines, WORD_END), 'case 12 a line is over the limit or ends mid-word');
  Expect(Length(Lines[0]) > DOC_FACT_MAX_COLS - Length(Format(WORD_FMT, [ENTRY_COUNT - 1]) + ' '),
    'case 12 line 1 did not break at the rightmost blank');

  { case 13: the boundary -- a line of exactly DOC_FACT_MAX_COLS stays one line,
    one more character breaks it }
  Text := FACT_PARA_OPEN + StringOfChar('X', DOC_FACT_MAX_COLS - Length(PFX) - Length(BOUNDARY_TAIL)
    - Length(FACT_PARA_OPEN) - Length(FACT_PARA_CLOSE)) + BOUNDARY_TAIL + FACT_PARA_CLOSE;
  Lines:= WrapFactLine(PFX, Text);
  Expect((Length(PFX + Text) = DOC_FACT_MAX_COLS) and (Length(Lines) = 1) and (Lines[0] = PFX + Text),
    'case 13 a line of exactly the limit was not kept whole');
  Text := FACT_PARA_OPEN + 'X' + Copy(Text, Length(FACT_PARA_OPEN) + 1, MaxInt);
  Lines:= WrapFactLine(PFX, Text);
  Expect((Length(Lines) = 2) and (Rejoined(Lines) = Text), 'case 13 a line one over the limit was not broken in two');

  { case 14: a LEGACY fact line (no <para>) is never broken, whatever its length:
    FoldFactLine cannot fold it back, so a continuation line would be orphaned }
  Text := 'Used by: ' + Joined(ENTRY_COUNT, LIST_FMT, ', ');
  Lines:= WrapFactLine(PFX, Text);
  Expect((Length(PFX + Text) > DOC_FACT_MAX_COLS) and (Length(Lines) = 1) and (Lines[0] = PFX + Text),
    'case 14 a legacy line without <para> was broken');

  Result:= AFailure = '';
end;

// Local twins of RenderFactsBlock's MoreSuffix/JoinEsc. They are nested
// functions THERE, so they are not reachable here; duplicated rather than
// hoisted because hoisting would change RenderFactsBlock's own shape in a
// change whose subject is a new fact. Same format string, deliberately: two
// '(+N more)' spellings in one block would read as two different measurements.
function MoreSuffixP2(AShown, ATotal: Integer): string;
begin
  Result:= if ATotal > AShown then Format(' (+%d more)', [ATotal - AShown]) else '';
end;
function JoinEscP2(const A: TArray<string>): string;
var i: Integer;
begin
  Result:= '';
  for i:= 0 to High(A) do
  begin
    if i > 0 then Result:= Result + ', ';
    Result:= Result + EscXml(A[i]);
  end;
end;

// Complexity / Reads+Writes / Owns-returned lines of FormatPhase2FactLines (split out of it, 150 DQ; no logic change).
procedure AddCoreFactLines(ALines: TStringList; const AFacts: TDocFacts; AComplexityMin: Integer);
begin
  // v(ADP2 T3): Complexity -- THRESHOLD APPLIED HERE (render time), not when
  // AFacts was built: AFacts.Cyclomatic/BodyLoc are the RAW index-time
  // values, so a routine at or above AComplexityMin (docs.complexity_min,
  // default 10) gets the line and everything else stays lean -- changing
  // the threshold takes effect on the very next `document`/`hover` call
  // with NO reindex. 'Cyclomatic > 0' guards the AComplexityMin <= 0 edge
  // case: a REAL analyzed routine's cyclomatic complexity is
  // architecturally always >= 1, so 0 is an UNAMBIGUOUS "not computed"
  // sentinel (no symbol_facts row, or no matching defProc at index time).
  // PHASE C B4: the two numbers on this line MEASURE DIFFERENT SCOPES, and
  // saying so is the whole fix. CyclomaticCountDecisions returns at a nested
  // `defProc` ("nested routine counted separately"), so the count covers the
  // OUTER body only; BodyLoc is impl_end - impl_start, the whole
  // implementation including every nested routine. Presented as a bare pair
  // they read as one measurement of one thing, and on YADF's FormatSource that
  // is 'Complexity: 24 (cyclomatic), 603 lines' for a range holding 109
  // decision keywords across 15 nested routines -- a reader can only conclude
  // the numbers are wrong.
  //
  // Labelled, the SAME pair becomes the useful signal the review pointed at:
  // a low outer complexity over a long implementation says the work sits in
  // nested scopes. The labels are unconditional because they are always true;
  // suppressing them when the body has no nested routine would need a nested
  // count the index does not record (that is B3's boundary work), and a label
  // that appears only sometimes is a worse contract than one that always does.
  if (AFacts.Cyclomatic > 0) and (AFacts.Cyclomatic >= AComplexityMin) then
    ALines.Add(Format('Complexity: %d (cyclomatic, outer body), %d lines (full implementation)',
                     [AFacts.Cyclomatic, AFacts.BodyLoc]));
  // v(ADP2 T4): Reads/Writes fields -- ONE line, each side omitted when
  // empty, the WHOLE line omitted when both are empty. AFacts.ReadsFields/
  // WritesFields are ALREADY display-ready (capped, ', '-joined, a
  // ' (+N more)' suffix when truncated), so this is a passthrough. Three
  // literal spaces separate the two sides, per the design spec's own
  // rendering example.
  if (AFacts.ReadsFields <> '') or (AFacts.WritesFields <> '') then
  begin
    var RWLine: string:= '';
    if AFacts.ReadsFields <> '' then RWLine:= 'Reads: ' + EscXml(AFacts.ReadsFields);
    if AFacts.WritesFields <> '' then
    begin
      if RWLine <> '' then RWLine:= RWLine + '   ';
      RWLine:= RWLine + 'Writes: ' + EscXml(AFacts.WritesFields);
    end;
    ALines.Add(RWLine);
  end;
  // v(ADP2 T8): Returned-object ownership -- ONE line, omitted entirely
  // when AFacts.ReturnsOwner = '' (no unanimous, high-confidence verdict --
  // absence over a wrong verdict, since a wrong 'new' invites a
  // double-free). 'new' expands to the fuller 'new (caller owns)' display
  // text here (at render time); 'borrowed'/'self' are already the final
  // display word.
  if AFacts.ReturnsOwner <> '' then
  begin
    var OwnsWord: string;
    OwnsWord:= if AFacts.ReturnsOwner = 'new' then 'new (caller owns)' else AFacts.ReturnsOwner;
    ALines.Add('Owns returned: ' + EscXml(OwnsWord));
  end;
end;

// Recursive / Handles / Catches / SQL / Covered / Mutates / UI-affinity lines of FormatPhase2FactLines (150 DQ split).
procedure AddBehaviourFactLines(ALines: TStringList; const AFacts: TDocFacts);
begin
  // Recursion -- ONE word, emitted only on a call_edges SELF-LOOP. It is the
  // one caller/callee fact the Calls list deliberately discards (it drops the
  // symbol's own name, because the impl span includes the routine header and
  // because 'Calls: self' reads as noise), so without this line genuine
  // recursion is invisible in the docs -- and recursion is exactly what a
  // reader wants flagged, since it bounds stack depth and termination.
  //
  // SELF-loops only; mutual recursion would need a cycle walk and is not
  // claimed. Placed with 'Owns returned' and 'Pure' because all three are
  // CONCLUSIONS about the routine itself rather than lists of things it
  // touches.
  if AFacts.IsRecursive then
    ALines.Add('Recursive');
  // v(ADP2 T6): DFM event-wiring -- ONE line, 'Handles: Button1.OnClick',
  // omitted entirely when AFacts.DfmEvent = ''. Already the final display
  // string (index-time), so no cap/threshold logic is needed here.
  if AFacts.DfmEvent <> '' then
    ALines.Add('Handles: ' + EscXml(AFacts.DfmEvent));
  // INBOX-report-exceptions-raised-and-handled gap 3: the exceptions the
  // body HANDLES -- ONE line, 'Catches: EConvertError (dialog: ShowMessage);
  // Exception (re-raise)', omitted entirely when AFacts.Catches = ''.
  // Display-ready (sorted, deduped, capped by TDocFactsBuilder.RenderCatches
  // under the caller's TDocHandlesOptions), so a passthrough like DfmEvent.
  // A DIFFERENT label from the DFM line above on purpose: Doc.SharedFacts
  // bounds a fact's slice in the flattened stored block BY LABEL, so a
  // second 'Handles:' would collide with the first there. Placed directly
  // after it because both answer "what does this routine respond to".
  if AFacts.Catches <> '' then
    ALines.Add('Catches: ' + EscXml(AFacts.Catches));
  // v(ADP2 T7): SQL tables touched -- ONE line, 'SQL: reads A, B; writes
  // C', either side omitted when empty, the WHOLE line omitted when both
  // sides are empty. Semicolon-SPACE separates the two sides here (NOT the
  // three-literal-space separator Reads/Writes fields uses above -- this
  // line's own format per the design spec's rendering example).
  if (AFacts.SqlReads <> '') or (AFacts.SqlWrites <> '') then
  begin
    var SqlLine: string:= '';
    if AFacts.SqlReads <> '' then SqlLine:= 'reads ' + EscXml(AFacts.SqlReads);
    if AFacts.SqlWrites <> '' then
    begin
      if SqlLine <> '' then SqlLine:= SqlLine + '; ';
      SqlLine:= SqlLine + 'writes ' + EscXml(AFacts.SqlWrites);
    end;
    ALines.Add('SQL: ' + SqlLine);
  end;
  // v(ADP2 T5): Covered-by-tests -- CONTROLLER OVERRIDE: AFacts.CoveredBy
  // is computed LAZILY by the caller (DRagLint.Doc.SymbolFacts.
  // ComputeCoveredBy), never read back from the index -- see TDocFacts.
  // CoveredBy's own field comment for the full rationale. Already
  // DISPLAY-READY, so this is a one-line omit-when-empty emit.
  if AFacts.CoveredBy <> '' then
    ALines.Add('Covered by: ' + EscXml(AFacts.CoveredBy));
  // v(ADP3 T11): Mutates -- the var/out parameters the routine writes
  // through. Closes the Phase-2 T4 deferred gap (that fact covered the owning
  // class's FIELDS only, so a free procedure that exists solely to fill an
  // `out` parameter said nothing). Display-ready at index time, so this is a
  // passthrough; omitted entirely when empty, like every other fact line.
  //
  // POSITION IS PART OF THE CONTRACT. The Phase 3 lines are appended AFTER
  // the existing six, in the plan's fixed order -- Mutates: (T11), UI thread
  // only (T12), Touches:/Transaction: (T13), Registered as:/Dataset: (T14),
  // Pure last (T13). Fixing the order here is what keeps the doc/hover
  // consistency lock meaningful and regeneration byte-idempotent: this ONE
  // function is the single home for both surfaces, so a line inserted in the
  // middle would rewrite every already-documented block in the corpus.
  if AFacts.MutatesParams <> '' then
    ALines.Add('Mutates: ' + EscXml(AFacts.MutatesParams));
  // v(ADP3 T12): UI affinity -- POSITIVE FINDINGS ONLY. The absence of this
  // line means "no UI touch was DETECTED", never "this routine is
  // thread-safe": a stale curated list under-reports, and a thread-safety
  // claim cannot be proven by this analysis. Nothing here may ever grow an
  // `else` arm that says the opposite.
  if AFacts.UiAffinity <> '' then
    ALines.Add('UI thread only -- touches ' + EscXml(AFacts.UiAffinity));
  // v(ADP3 T13): external surfaces touched, as CATEGORIES (not call sites)
  // and transaction verbs. Stored as 'resources|transactions'; either side
  // may be empty, and the whole line pair is omitted when both are.
end;

// Touches / Transaction and DI-wiring lines of FormatPhase2FactLines (150 DQ split).
procedure AddTouchWiringFactLines(ALines: TStringList; const AFacts: TDocFacts);
begin
  if AFacts.Touches <> '' then
  begin
    var TouchParts: TArray<string>:= AFacts.Touches.Split(['|']);
    if (Length(TouchParts) > 0) and (TouchParts[0] <> '') then
      ALines.Add('Touches: ' + EscXml(TouchParts[0]));
    if (Length(TouchParts) > 1) and (TouchParts[1] <> '') then
      ALines.Add('Transaction: ' + EscXml(TouchParts[1]));
  end;
  // v(ADP3 T14): DI/ORM wiring -- a JOIN over already-indexed tables
  // (di_bindings / orm_links / fb_relations / fb_columns), NOT a new
  // analysis. Stored as '; '-joined 'di:'/'ds:' entries; split into two
  // display lines here so each can be omitted independently.
  if AFacts.Wiring <> '' then
  begin
    var DiPart: string:= '';
    var DsPart: string:= '';
    var Shown: TArray<string>:= [];
    for var WEntry in AFacts.Wiring.Split(['; ']) do
    begin
      { INBOX-orm3-server-153 item 4: two containers registering one type store the
        same entry twice (one di_bindings row per registration); it is ONE fact. }
      if MatchStr(WEntry, Shown) then Continue;
      Shown:= Shown + [WEntry];
      if StartsStr('di:', WEntry) then
      begin
        if DiPart <> '' then DiPart:= DiPart + ', ';
        DiPart:= DiPart + Copy(WEntry, 4, MaxInt);  // dl:ok magic-literal@5ac6 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 4 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
      end
      else if StartsStr('ds:', WEntry) then
      begin
        if DsPart <> '' then DsPart:= DsPart + ', ';
        DsPart:= DsPart + Copy(WEntry, 4, MaxInt);  // dl:ok magic-literal@1cf7 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 4 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
      end;
    end;
    if DiPart <> '' then ALines.Add('Registered as: ' + EscXml(DiPart));
    if DsPart <> '' then ALines.Add('Dataset: ' + EscXml(DsPart));
  end;
end;

// Effect-free / Directives / Implemented-by / Extended-by lines of FormatPhase2FactLines (150 DQ split).
procedure AddClosingFactLines(ALines: TStringList; const AFacts: TDocFacts; AHasOtherContent: Boolean);
begin
  // PURITY V2 (spec docs\superpowers\specs\2026-09-15-interprocedural-
  // purity.md section 12): 'Effect-free (proven)' is READ from
  // symbol_facts.effect_free, written by the `purity` resolve stage. It is a
  // POSITIVE CLAIM -- the stage proved it, by translating every callee's
  // effect summary through this routine's own arguments to a fixpoint -- and
  // its ABSENCE says nothing at all: -1 means nobody judged this routine and
  // 0 means the proof did not go through, which is not the same as an effect
  // having been observed. Emitted LAST, per the fixed Phase 3 line order,
  // in the slot the old line held.
  //
  // WHAT IT REPLACED, and why the rename is the point. Until 2026-09-22 this
  // line was 'Pure', DERIVED here from five local facts being empty --
  // BodyLoc > 0 with no WritesFields / MutatesParams / Touches / SqlWrites /
  // SqlReads. That could never see past the routine's own body, so it was
  // wrong in both directions the moment a routine called anything: a routine
  // writing a unit-level GLOBAL (not a field, so WritesFields stayed empty)
  // was labelled Pure, and so was every routine that merely called it. The
  // with-a-body gate is gone from here because the stage subsumes it -- it
  // judges only routines that have a symbol_facts row, and a symbol with no
  // row reads back -1.
  //
  // THE LINE NEVER CREATES A BLOCK OF ITS OWN -- the AHasOtherContent gate,
  // carried over unchanged and for the unchanged reason. Being effect-free is
  // true of a very large fraction of any real codebase, so an unconditional
  // emit would give a managed block to nearly every trivial routine --
  // reversing the long-standing "omit when empty" contract corpus-wide, and
  // silently: five existing suites assert in so many words that a symbol with
  // nothing to say gets NO managed block at all (DLT.Doc2.P2Sql's 'NoSql has
  // NO managed block at all (no fact fires)' and its four siblings), and every
  // one of them went red when the literal version was tried. Writing a doc
  // block into a file is an EDIT; the bar for creating one is "there was
  // something to say". The line still appears on every block that exists for
  // any other reason, which is where it is actually useful.
  //
  // 'Pure' IS NEVER EMITTED AGAIN. It stays registered in
  // DRagLint.Doc.SharedFacts.ALL_LABELS as a LEGACY PARSE label only -- see
  // the comment there -- because every block written before this change still
  // carries it, and in an unwrapped block it is the only terminator the fact
  // above it has. DLT.T2a1.AutodocAllLabelsCoversRenderer asserts that
  // split two-way.
  if (AFacts.EffectFree = 1) and ((ALines.Count > 0) or AHasOtherContent) then
    ALines.Add('Effect-free (proven)');
  { v22 (PLAN-routine-directives-in-index.md): the routine's declared
    DIRECTIVES, appended AFTER the effect line.
    POSITION. Every other Phase 3 line has a fixed slot and the order is a
    contract, because this ONE function feeds BOTH the managed doc block and
    hover -- a line inserted mid-block would rewrite every already-documented
    block in the corpus. Appending after the last existing emitter is the only
    placement that leaves existing blocks byte-identical except for the new
    trailing line, which is exactly what the autodoc golden triage expects to
    see and nothing else.
    DISPLAY FORM DIFFERS FROM STORED FORM ON PURPOSE. The column is
    space-joined and canonical ('virtual overload stdcall') because it is a
    machine-readable list; the line is '; '-joined because that is how a
    Delphi programmer writes directives and this line is read by people.
    Omitted entirely when empty, like every other fact line -- and it never
    creates a block of its own for the same reason Pure does not: it is
    gated behind the same content test by virtue of being appended here. }
  if AFacts.Directives <> '' then
    ALines.Add('Directives: ' + EscXml(StringReplace(AFacts.Directives, ' ', '; ', [rfReplaceAll])));
  { Implemented by / Extended by -- the interface's own reverse edge, the
    answer to "what satisfies this contract?".

    POSITION: appended after the last existing emitter, for the reason the
    Directives note above states in full -- this ONE function feeds BOTH the
    managed doc block and hover, so a line inserted mid-block would rewrite
    every already-documented block in the corpus. These two are last.

    WHY THEY ARE HERE AND NOT IN RenderFactsBlock. `Implements` -- the FORWARD
    edge -- is rendered by RenderFactsBlock and is deliberately doc-only, so
    hover has never shown it. The owner's request was specifically that
    HOVERING an interface answer the question, and this helper is the only
    formatter hover calls. Putting the fact here therefore makes the doc block
    and hover agree BY CONSTRUCTION (the v(ADP2 T9) consistency lock) instead
    of by a second implementation that can drift.

    THIS FUNCTION'S SUMMARY SAYS "THE SIX PHASE-2 FACTS" AND IS NOW WRONG;
    it is corrected in the same change rather than left to be discovered.

    TWO LINES, NEVER MERGED: a class implementing IFoo and an interface
    extending IFoo are different claims. Each is omitted when empty -- there
    is no 'Implemented by: (none)', because that would assert a measured
    absence over whatever corpus happened to be indexed. }
  if Length(AFacts.ImplementedBy) > 0 then
    ALines.Add('Implemented by: ' + JoinEscP2(AFacts.ImplementedBy)
              + MoreSuffixP2(Length(AFacts.ImplementedBy), AFacts.ImplementedByTotal));
  if Length(AFacts.ExtendedBy) > 0 then
    ALines.Add('Extended by: ' + JoinEscP2(AFacts.ExtendedBy)
              + MoreSuffixP2(Length(AFacts.ExtendedBy), AFacts.ExtendedByTotal));
end;

// v(ADP2 T9): the DOC/HOVER CONSISTENCY LOCK -- see this function's own
// DocInsight comment (interface section) for the full rationale. Logic here
// is a byte-for-byte lift of the six Phase-2 blocks RenderFactsBlock used to
// inline directly: same guards, same EscXml calls, same separators (three
// literal spaces for Reads/Writes, semicolon-space for SQL), same order.
// Lines are UNPREFIXED -- callers (RenderFactsBlock, hover) each apply
// whatever leading text their own surface needs.
class function TDocFactsRenderer.FormatPhase2FactLines(const AFacts: TDocFacts; AComplexityMin: Integer = 10;
  AHasOtherContent: Boolean = True): TArray<string>;
var
  Lines: TStringList;
begin
  Lines:= TStringList.Create;
  try
    AddCoreFactLines(Lines, AFacts, AComplexityMin);
    AddBehaviourFactLines(Lines, AFacts);
    AddTouchWiringFactLines(Lines, AFacts);
    AddClosingFactLines(Lines, AFacts, AHasOtherContent);
    Result:= Lines.ToStringArray;
  finally
    Lines.Free;
  end;
end;

{ One 'Used in' entry list: 'Routine (file.pas) [mode], ...' sorted like every
  inbound list, plus '(+N more)' when ATotal exceeds what is shown. }
function JoinUsedInEntries(const AUses: TArray<TDocFactRef>; ATotal: Integer): string;
var
  Rendered: TArray<string>;
begin
  SetLength(Rendered, Length(AUses));
  for var I:= 0 to High(AUses) do
    Rendered[I]:= EscXml(AUses[I].Display) + ' (' + EscXml(AUses[I].Location) + ') [' + AUses[I].Mode + ']';
  TArray.Sort<string>(Rendered, TComparer<string>.Construct(
    function(const X, Y: string): Integer
    begin
      Result:= TSharedFacts.CompareInboundEntries(X, Y);
    end));
  Result:= string.Join(', ', Rendered) +
           (if ATotal > Length(AUses) then Format(' (+%d more)', [ATotal - Length(AUses)]) else '');
end;

class function TDocFactsRenderer.FormatUsedInLines(const AFacts: TDocFacts): TArray<string>;
var
  Lines: TList<string>;
begin
  Lines:= TList<string>.Create;
  try
    if Length(AFacts.UsedIn) > 0 then
      Lines.Add('Used in: ' + JoinUsedInEntries(AFacts.UsedIn, AFacts.UsedInSitesTotal));
    { Wave 148 UP (spec sec 8.1 bullet 2): a getter/setter's echo rows, one line
      per property it serves, after 'Called from:' (which is unchanged). }
    for var Via in AFacts.UsedInVia do
      if Length(Via.Entries) > 0 then
        Lines.Add('Used in (via property ' + EscXml(Via.PropertyName) + '): ' +
                  JoinUsedInEntries(Via.Entries, Via.EntriesTotal));
    Result:= Lines.ToArray;
  finally
    Lines.Free;
  end;
end;

class function TDocFactsRenderer.RenderFactsBlock(const AFacts: TDocFacts; const APrefix: string;
  AIncludeReturns: Boolean = False; AComplexityMin: Integer = 10): string;
var
  Sb: TStringBuilder;
  function MoreSuffix(AShown, ATotal: Integer): string;
  begin
    Result:= if ATotal > AShown then Format(' (+%d more)', [ATotal - AShown]) else '';
  end;
  // Escapes each element then joins with ', '. Used for every mined name list
  // emitted as element text (Calls / Used in units / Raises / Overridden by).
  function JoinEsc(const A: TArray<string>): string;
  var i: Integer;
  begin
    Result:= '';
    for i:= 0 to High(A) do
    begin
      if i > 0 then Result:= Result + ', ';
      Result:= Result + EscXml(A[i]);
    end;
  end;
  // Is this entry a CERTAIN one? '' and 'certain' are the two certain spellings
  // (the store leaves Confidence empty on a path that never had a doubt);
  // 'ambiguous' and 'unverified' are the uncertain ones. ONE declaration, read
  // by both the survey pass and the emit pass below -- the two must agree about
  // every entry or the survey could report "mixed" while the emit marks all or
  // none, which is a shape no test would obviously name.
  function IsCertain(const R: TDocFactRef): Boolean;
  begin
    Result:= (R.Confidence = '') or SameText(R.Confidence, 'certain');
  end;
  // v(ADP3 T4): the ' ?' uncertainty marker is emitted ONLY when the list is
  // MIXED. A marker on EVERY entry distinguishes nothing, and that is the state
  // most lists were measured to be in on the pre-T4 tree, on both a real
  // consumer corpus and this repo's own source. So a uniformly uncertain list
  // now renders plain, exactly as a uniformly certain one always has, and what
  // survives is the COMPARATIVE information: within one list, which entries are
  // the weaker ones. Mixed lists were not rare enough in that measurement for
  // this to be an empty promise.
  //
  // THE FIGURES THAT USED TO BE HERE ARE GONE, DELIBERATELY (register K18).
  // Four percentages and two counts sat in this comment, produced by
  // scratchpad\measure_markers.ps1, which was never committed and no longer
  // exists. They were dated and attributed -- the mitigation the stale "49 of
  // 49" lacked -- but that is not enough, and here it cannot be repaired the way
  // T4b repaired its own numbers by committing tools\measure\returns_blast.py:
  // the quantity is a property of the PRE-T4 RENDERING, produced by a binary
  // (f5fc66e's) that no longer exists, of output this engine no longer emits.
  // No commit of this repo after T4 can re-derive it. A number nobody can check
  // reads as a current property of the code and slowly stops being one -- so it
  // belongs in a DATED record, and it has one: the phase ledger's T17 section
  // ("FOUR ONE-TIME REWRITES TO EXPECT", cause 2) and the T4 report carry the
  // measurement with its date and corpora. What belongs HERE is the rule.
  //
  // The rule's ORIGINAL justification in the plan ("it fired 49 times out of
  // 49") was itself stale and was re-measured rather than inherited: it predates
  // T3i, which stopped counting 'member-access' refs as unresolved call sites
  // and so removed one cause of the saturation. The rule survived that
  // correction. That is the part worth keeping, and it needs no percentage.
  //
  // This is a RENDERING change and nothing more. The root cause -- weak
  // call_edges resolution in project DBs, which is why so many lists are
  // uniformly uncertain in the first place -- is the D5 follow-up; Confidence
  // itself, the Facts builder's certain-before-uncertain ORDERING, the display
  // cap and the '(+N more)' suffix are all untouched.
  { CANONICAL ORDER, AND THE SORT RUNS AFTER THE CAP.

    Order. The fresh render used to join in STORE order while the merge path
    re-joined the same entries SORTED, so a type block was written one way on
    its first apply and the other way on its second -- ~130 inbound lines in
    this repo, and it read as the writer being non-deterministic. Both sides
    now route through TSharedFacts.CompareInboundEntries, so the merge is a
    no-op on text this function produced.

    AFTER the cap, not before, and this is the load-bearing half. A is ALREADY
    truncated by the caller; sorting the entries here reorders what is shown
    without changing WHICH callers are shown. Sorting before the cap would
    silently change the membership of every truncated line in every repo --
    a content change dressed up as a formatting one.

    Entry strings are built BEFORE the sort because the ' ?' suffix depends on
    the whole-list Mixed survey, so an entry cannot be rendered in isolation. }
  function JoinRefs(const A: TArray<TDocFactRef>): string;
  var
    i: Integer;
    AnyCertain, AnyUncertain, Mixed: Boolean;
    Rendered: TArray<string>;
  begin
    AnyCertain  := False;
    AnyUncertain:= False;
    for i:= 0 to High(A) do
      if IsCertain(A[i]) then AnyCertain:= True else AnyUncertain:= True;
    Mixed:= AnyCertain and AnyUncertain;

    SetLength(Rendered, Length(A));
    for i:= 0 to High(A) do
    begin
      Rendered[i]:= EscXml(A[i].Display) + ' (' + EscXml(A[i].Location) + ')';
      if Mixed and not IsCertain(A[i]) then
        Rendered[i]:= Rendered[i] + ' ?';
    end;

    TArray.Sort<string>(Rendered, TComparer<string>.Construct(
      function(const X, Y: string): Integer
      begin
        Result:= TSharedFacts.CompareInboundEntries(X, Y);
      end));

    Result:= string.Join(', ', Rendered);
  end;
  // v(PHASE C, B8): the single emission point for a facts-block line.
  //
  // A FACT LIST IS NOT WORD-WRAPPED to DOC_WRAP_COLS, and that is a decision,
  // not an oversight. B8 wraps engine-owned PROSE (<summary>, <remarks>,
  // harvested text) because prose is what made a one-word change rewrite a
  // 759-column line. A fact list is structured data, not prose: 'Called from:'
  // and friends are read back by tooling, and breaking a comma-joined list
  // mid-entry buys reviewable diffs at the cost of a format every consumer has
  // to re-learn. So these lines still exceed DOC_WRAP_COLS -- measured at 262
  // columns on YADF.LineScan's 'Called from:'.
  //
  // v(1.20.5, OWNER RULING 2026-09-29): a fact line over DOC_FACT_MAX_COLS IS
  // broken -- at entry boundaries, and ONLY when it is over that limit. The
  // uncapped inbound lists of a reconciliation block grew past what dcc
  // compiles (F2069; see DOC_FACT_MAX_COLS for the measured limit), and a unit
  // the engine documents must still build. Every line within the limit is
  // written byte-identical to before, so no project churns; the readers fold a
  // broken line back (FoldFactLine).
  //
  // THE PREFERRED SHAPE, if reviewable diffs are ever wanted, is still ONE ENTRY
  // PER LINE, which keeps every entry atomic and greppable and makes a diff show
  // exactly the caller that changed. That change belongs here, in this one
  // procedure, which is why the call sites route through it rather than calling
  // Sb.AppendLine directly.
  procedure AppendFact(const AText: string);
  begin
    { v(P8, 2026-08-24): each fact is its own <para>.

      WHY, and how it was decided rather than assumed. Help Insight renders
      <remarks> as flowed prose, so consecutive /// lines ran together into
      one paragraph: `Calls: X Reads: FY Transaction: none` on a single
      line. Embarcadero's own RTL uses <para>, which was suggestive but not
      proof, and this rewrites the managed block in EVERY documented unit --
      too expensive to get wrong on a guess. So it was TESTED in a live IDE
      (2026-08-24) with two methods side by side, one wrapped and one not:
      the wrapped one broke onto three lines, the bare one did not.

      THIS PROCEDURE IS THE ONLY PLACE IT BELONGS. The plan named
      FormatPhase2FactLines instead -- twice -- and that is WRONG: that
      function is shared with the hover JSON and the CLI markdown, neither of
      which is XML, so <para> there would leak tags into two surfaces that
      render them literally. Nine prose facts that had been calling
      Sb.AppendLine directly were routed through here first, so the wrapper
      reaches all of them.

      NOT WRAPPED, DELIBERATELY: <since> and <seealso>. They are real
      elements, not prose, and still call Sb.AppendLine. }
    for var FL in WrapFactLine(APrefix, FACT_PARA_OPEN + AText + FACT_PARA_CLOSE) do
      Sb.AppendLine(FL);
  end;
begin
  Sb:= TStringBuilder.Create;
  try
    if Length(AFacts.CalledFrom) > 0 then
    begin
      // v(ADP3 T4): 'Called from:' is a claim that the symbol is CALLED, and it
      // is only true of a callable. A record/class/interface/constant is USED --
      // its entries reach this list through the non-routine path in
      // DRagLint.Doc.Facts (CanBeCallTarget is False, so the name-match bucket
      // is not restricted to call sites) and are type mentions, not call sites.
      // The YADF rollout rendered 'Called from:' over exactly those. Same list,
      // same cap, same '(+N more)', same marker rule -- only the verb is
      // kind-selected.
      //
      // CanBeCallTarget is THE declaration for this question (Core.Model); the
      // kind set is deliberately not restated here. DRagLint.Doc.Facts' gather
      // reads the same one to decide what goes INTO this list, so the label and
      // the contents cannot drift apart into disagreeing about what a callable
      // is -- which is the whole reason T3i/T3k collapsed the copies.
      var RefVerb: string;
      RefVerb:= if CanBeCallTarget(AFacts.SymbolKind) then 'Called from: ' else 'Used by: ';
      // E-USE-EDGES-PHASE2: a property/field with RESOLVED uses says so with
      // modes, and the name-matched list is not rendered beside it (a resolved
      // list must not be diluted with guesses -- spec 2026-09-14 sec 8.1).
      if Length(AFacts.UsedIn) = 0 then
        AppendFact(RefVerb + JoinRefs(AFacts.CalledFrom) + MoreSuffix(Length(AFacts.CalledFrom), AFacts.CalledFromTotal));
    end;
    for var UsedInLine in FormatUsedInLines(AFacts) do
      AppendFact(UsedInLine);
    if Length(AFacts.Calls) > 0 then
      AppendFact('Calls: ' + JoinEsc(AFacts.Calls) + MoreSuffix(Length(AFacts.Calls), AFacts.CallsTotal));
    // Mined Result:=/Exit() return cases as a FACT line -- emitted ONLY when the
    // caller asks (AIncludeReturns), which MergeComment sets solely for a symbol
    // that ALREADY has a HAND-WRITTEN <returns>. For a managed/empty <returns>
    // the observed cases go in the tag itself (ObservedSuffix), so the two never
    // duplicate. Off by default so the drift engine's Fresh render is unchanged.
    // Same mined set the hover popup surfaces, unifying the two views. Semicolon-
    // joined + XML-escaped (a return expression can carry < > &).
    if AIncludeReturns and (Length(AFacts.ReturnCases) > 0) then
    begin
      var Rc: string:= '';
      for var Ri:= 0 to High(AFacts.ReturnCases) do
      begin
        if Ri > 0 then Rc:= Rc + '; ';
        Rc:= Rc + EscXml(AFacts.ReturnCases[Ri]);
      end;
      AppendFact('Returns: ' + Rc);
    end;
    if Length(AFacts.UsedInUnits) > 0 then
      AppendFact('Used in units: ' + JoinEsc(AFacts.UsedInUnits) + MoreSuffix(Length(AFacts.UsedInUnits), AFacts.UsedInTotal));
    // Mined raises are NOT a fact line any more. They are emitted as real
    // <exception cref="..."/> tags by MergeComment -- the tag this project's
    // documentation standard actually requires, and the element DocInsight and
    // Help Insight render as their own section. Keeping the line too would say
    // the same thing twice in one comment.
    //
    // Nothing else read it: `Raises:` appeared ONLY here, in the managed doc
    // block. Hover and the context bundle build their facts through
    // FormatPhase2FactLines, which never carried it, so no other surface loses
    // anything by this.
    // v(ADF T3): ground-truth 'deprecated' directive line. Emitted only when
    // AFacts.Deprecated (the directive was actually found on the decl -- see
    // TDocFactsBuilder.DetectDeprecated). A message renders 'Deprecated: <msg>';
    // a bare directive (no message string) renders the bare 'Deprecated.' line.
    if AFacts.Deprecated then
    begin
      if AFacts.DeprecatedMsg <> '' then
        AppendFact('Deprecated: ' + EscXml(AFacts.DeprecatedMsg))
      else
        AppendFact('Deprecated.');
    end;
    // v(ADP1 T3): cheap fact group -- each line omit-when-empty, same discipline
    // as the sections above. Overrides/Implements are plain qualified names
    // (never '?'-tagged -- Overrides is ancestry-grounded, Implements is a
    // documented name-based heuristic per TDocFacts.Implements' comment, not an
    // uncertain/ambiguous match in the CalledFrom sense). Overridden by mirrors
    // CalledFrom's cap-plus-'(+N more)' pattern. Overload is a single 'k of n'
    // line, only when n > 1. abstract/virtual are bare one-word marker lines
    // and are INDEPENDENT facts -- a virtual; abstract method correctly
    // renders BOTH (abstract implies virtual). The mutual exclusion that IS
    // enforced is virtual-vs-Overrides: an override suppresses the virtual
    // marker, emitting Overrides instead (see TDocFacts.IsVirtual).
    if AFacts.Overrides <> '' then
      AppendFact('Overrides: ' + EscXml(AFacts.Overrides));
    if Length(AFacts.OverriddenBy) > 0 then
      AppendFact('Overridden by: ' + JoinEsc(AFacts.OverriddenBy) + MoreSuffix(Length(AFacts.OverriddenBy), AFacts.OverriddenByTotal));
    if AFacts.Implements <> '' then
      AppendFact('Implements: ' + EscXml(AFacts.Implements));
    if AFacts.OverloadCount > 1 then
      AppendFact(Format('Overload %d of %d', [AFacts.OverloadOrdinal, AFacts.OverloadCount]));
    if AFacts.IsAbstract then
      AppendFact('abstract');
    if AFacts.IsVirtual then
      AppendFact('virtual');
    // v(2026-08-10, owner ruling): the `constructor` marker -- a bare one-word
    // line, the same shape and the same neighbourhood as abstract/virtual, and
    // kind-selected off AFacts.SymbolKind rather than off any directive probe.
    //
    // It exists because doc-drift STOPPED demanding a <returns> tag on a
    // constructor (see DRagLint.Doc.Drift's HasReturn comment): a constructor
    // declares no return type, so the writer could never emit that tag and the
    // finding could never be cleared. The ruling was to have the engine state
    // the fact it actually knows -- this declaration is a constructor -- and
    // have the linter check for THAT instead.
    //
    // Deliberately in the managed facts block rather than in <summary>: the
    // block is the one region the engine fully owns and regenerates, so the
    // marker self-heals through the ordinary `--apply` path and needs no
    // second ownership rule. A <summary> is the author's, and MergeComment's
    // standing rule is that the engine never invents summary prose.
    //
    // CONSEQUENCE, stated plainly: every documented constructor's facts block
    // changes, so the first run after this lands reports ddFactsBlockStale
    // across the corpus and one autodoc pass clears it. A constructor that
    // previously had NO managed block at all (no callers, nothing else to say)
    // now gains one carrying just this line.
    if AFacts.IsConstructor then
      AppendFact('constructor');
    // v(ADP2 T9): the six Phase-2 fact lines (Complexity / Reads-Writes
    // fields / Owns returned / Handles / SQL tables touched / Covered by)
    // are rendered by the SHARED FormatPhase2FactLines helper -- the SAME
    // helper `hover` calls (DRagLint.Hover.Renderer.RenderHoverMarkdown's
    // AFactLines param, threaded in from DoHover/HandleHover) -- so the
    // managed doc block and the hover popup can NEVER show different facts
    // for the same AFacts value (the doc/hover consistency lock). See
    // FormatPhase2FactLines' own comment for what each line means, where its
    // value comes from, and the per-line omit-when-empty/threshold rules --
    // this call site only adds APrefix per line, byte-identical to the
    // pre-extraction output.
    // AHasOtherContent: Sb already holds every Phase-1 line for this symbol, so
    // its emptiness IS the test for 'this block would not exist but for Pure'.
    for var P2Line in FormatPhase2FactLines(AFacts, AComplexityMin, Sb.Length > 0) do
      AppendFact(P2Line);
    // v(ADF T5): OPT-IN git <since> line. AFacts.Since is '' unless the caller
    // built the facts with --since (TDocFactsBuilder.Build's AIncludeSince) AND
    // git confidently attributed the declaration line, so this renders NOTHING by
    // default and NOTHING on any git failure (absence over a wrong fact) -- the
    // non-since managed block is unchanged. The date is a real git commit date
    // (YYYY-MM-DD), never a guess; one line so the block regenerates idempotently.
    if AFacts.Since <> '' then
      Sb.AppendLine(APrefix + '<since>' + EscXml(AFacts.Since) + '</since>');
    // <seealso> cref lines. Each entry is a real indexed qualified name (a
    // resolved callee or a sibling), so no '?'-tagged cref is ever emitted. The
    // list is pre-sorted+capped by Build; one cref per line so the block
    // regenerates idempotently.
    //
    // ON BY DEFAULT since the Phase C doc pass (AFacts.SeeAlso used to be empty
    // unless --seealso was passed), but -- exactly like 'Pure' above --
    // SEEALSO NEVER CREATES A BLOCK OF ITS OWN.
    //
    // That second half is not a refinement, it is what makes the default safe,
    // and it was MEASURED rather than predicted: with the flag simply flipped,
    // DLT.Doc2.P2Sql went red on five assertions of the form "NoSql has NO
    // managed block at all (no fact fires)". A cref list is derived from the
    // call graph and the sibling scan, so very nearly every declaration in a
    // real codebase has one -- an unconditional emit therefore hands a managed
    // block to almost every symbol that had nothing to say, reversing the
    // long-standing omit-when-empty contract corpus-wide. That is precisely the
    // block explosion the 'Pure' gate documents having already been caught by
    // once; this is the same trap through a different door.
    //
    // Sb.Length is the same "would this block exist but for me" test the Pure
    // gate uses. Chaining is consistent: when nothing else fired, Pure did not
    // append either, so Sb is genuinely empty here.
    if Sb.Length > 0 then
      for var SeeI:= 0 to High(AFacts.SeeAlso) do
        Sb.AppendLine(APrefix + '<seealso cref="' + EscXmlAttr(AFacts.SeeAlso[SeeI]) + '"/>');
    Result:= Sb.ToString.TrimRight([#13, #10]);
  finally
    Sb.Free;
  end;
end;

{ v(2026-09-15, PLAN-autofix-campaign 4.2 defect 3): THE AUTHOR'S OWN LINES.

  The provenance contract (docs\AI-USAGE.md) says a tag without the marker is
  never touched -- "not its text, not its whitespace". The repair path rebuilt
  every preserved tag from the PARSED model: the parser collapses blank runs
  (TDocCommentParser.CollapseWhitespace, shared with the indexer and not to be
  changed for this), EmitTagged trims every continuation line, and the <param>
  arm writes the SIGNATURE's spelling of the name. The words survived; the
  bytes did not. BASICSF.CopyRecords came back with `Count` re-spelled to
  `COunt` and its summary reflowed -- a delete+insert the owner has to review
  for nothing, 559 files' worth of it on ORM3.

  Whitespace collapsed to one blank, then trimmed; blanks touching a tag
  bracket are dropped too, so `<param name="X"> (T) </param>` (BASICSF's
  shape, measured) compares equal to the parser's trimmed `<param
  name="X">(T)</param>`, and `<seealso cref="X" />` to the emitter's
  `<seealso cref="X"/>`. Every difference this erases is whitespace the
  parser itself already discards, so the compare can never call two
  DIFFERENT texts equal. Used ONLY to decide whether two spellings say the
  same thing -- never to produce output. }
function CollapseForCompare(const S: string): string;
begin
  Result:= TRegEx.Replace(S, '\s+', ' ');
  Result:= StringReplace(Result, ' />', '/>', [rfReplaceAll]);
  Result:= StringReplace(Result, '> ', '>', [rfReplaceAll]);
  Result:= StringReplace(Result, ' <', '<', [rfReplaceAll]);
  Result:= Trim(Result);
end;

{ The raw lines (as the scanner left them: everything after the three slashes,
  leading blank included) of the occurrence of <ATag ...> in ARawBlock that

    (a) OWNS its lines -- opens at the start of a line and closes at the end
        of one, so no other tag shares a line with it; and
    (b) SAYS THE SAME THING the emitter was about to write: its collapsed text
        equals CollapseForCompare(AOpen + AValue + AClose), case-insensitively,
        so an author's `name="Count"` matches the signature's `COunt`.

  (b) is the safety net and the reason this can sit beside the standalone /
  residual / nested-occurrence machinery without changing any of its rulings:
  a nested look-alike, a second occurrence, a tag whose attribute is spelled
  differently, a line the author shares with another tag -- every shape that
  fails the compare falls through to the parsed-model emit exactly as before.
  Only the plain case, where the author's lines and the model agree, stops
  being rewritten. Nil when no occurrence qualifies. }
function VerbatimTagLines(const ARawBlock, ATag, AOpen, AValue, AClose: string): TArray<string>;
var
  Lines : TArray<string>;
  Want  : string;
  OpenL : string;
  CloseL: string;
  I, K  : Integer;
  Acc   : string;
  Cand  : TArray<string>;
begin
  Result:= nil;
  Want  := CollapseForCompare(AOpen + AValue + AClose);
  if Want = '' then Exit;
  Lines := ARawBlock.Split([sLineBreak, #10, #13]);
  OpenL := '<' + LowerCase(ATag);
  CloseL:= '</' + LowerCase(ATag) + '>';
  I:= 0;
  while I <= High(Lines) do
  begin
    var T: string:= LowerCase(Trim(Lines[I]));
    // An opening tag at the start of the line: `<tag>`, `<tag attr...>` or a
    // self-closing `<tag .../>`; `<tagname>` where tagname merely starts with
    // ATag (e.g. <see> vs <seealso>) is not a match.
    var Opens: Boolean:= StartsStr(OpenL, T) and (Length(T) > Length(OpenL))
      and CharInSet(T[Length(OpenL) + 1], ['>', ' ', '/']);
    if not Opens then
    begin
      Inc(I);
      Continue;
    end;
    Cand:= nil;
    K:= I;
    var Closed: Boolean:= False;
    if EndsStr('/>', T) and (Pos('>', T) = Length(T)) then
    begin
      Cand  := [Lines[I]];
      Closed:= True;
    end
    else
      while K <= High(Lines) do
      begin
        var TK: string:= LowerCase(Trim(Lines[K]));
        // A second opening before this one closed: this occurrence does not
        // own its lines; abandon it and let the outer loop try the next.
        if (K > I) and StartsStr(OpenL, TK) and (Length(TK) > Length(OpenL))
           and CharInSet(TK[Length(OpenL) + 1], ['>', ' ', '/']) then Break;
        Cand:= Cand + [Lines[K]];
        Closed:= EndsStr(CloseL, TK);
        if Closed then Break;
        Inc(K);
      end;
    if not Closed then
    begin
      Inc(I);
      Continue;
    end;
    Acc:= string.Join(' ', Cand);
    if SameText(CollapseForCompare(Acc), Want) then Exit(Cand);
    I:= K + 1;
  end;
end;

{ The author's hand-written prose lines inside a multi-line <remarks> -- the
  raw lines strictly between an opening line that is exactly `<remarks>` and
  the first fence, marker or closing line -- when their collapsed text equals
  ANormProse's. Same contract and same safety net as VerbatimTagLines; nil
  when the shape is anything else (prose on the opening line, no standalone
  <remarks>, a compare mismatch), in which case the caller re-emits from the
  model as before. }
function VerbatimRemarksProseLines(const ARawBlock, ANormProse: string): TArray<string>;
var
  Lines: TArray<string>;
  I, K : Integer;
  Acc  : string;
begin
  Result:= nil;
  if Trim(ANormProse) = '' then Exit;
  Lines:= ARawBlock.Split([sLineBreak, #10, #13]);
  for I:= 0 to High(Lines) do
  begin
    if not SameText(Trim(Lines[I]), '<remarks>') then Continue;
    var Cand: TArray<string>:= nil;
    K:= I + 1;
    while K <= High(Lines) do
    begin
      var TK: string:= Trim(Lines[K]);
      if TK.Contains(AUTO_BEGIN) or TK.Contains(AUTO_MARK)
         or TK.Contains(AUTO_SUM) or EndsText('</remarks>', TK) then Break;
      Cand:= Cand + [Lines[K]];
      Inc(K);
    end;
    if Length(Cand) = 0 then Continue;
    Acc:= string.Join(' ', Cand);
    if SameText(CollapseForCompare(Acc), CollapseForCompare(ANormProse)) then Exit(Cand);
  end;
end;

// MergeComment working state and helpers (150 DQ: the 1471-line body split into phases; no logic change).
type
  // v(ADP3 T3 review round 2, Finding 1 -- PARAM ONLY): the action the
  // repair path takes for one existing <param>'s raw parsed text -- see
  // ClassifyParamAction's own comment (below) for the full per-arm
  // rationale. <summary>/<returns> do NOT use this: per the coordinator's
  // reversal of their own original Finding-1 ruling, the PLAN had already
  // adjudicated marked+content for those two, deliberately: a human edit
  // inside the markers is NOT separable from "the source comment changed"
  // by the plan's own string comparison, so BOTH refresh, and a human takes
  // ownership by REMOVING the marker -- Task 9's drift report is the
  // documented, future safeguard, not a Task-3 content compare. <param> is
  // the one narrow exception: harvesting is explicitly out of scope for it
  // forever, so "engine-owned, dropped" there is PERMANENT loss with no
  // refresh mechanism and no drift report to ever surface it -- a decision
  // the plan never made, unlike summary/returns.
  TTagAction = (taEngineOwned, taPreserveStripped, taPreserveVerbatim);
  // The inputs and the state MergeComment's phases share. Eff / Standalone* / Body* are the
  // views of the existing comment; Sb collects the output.
  TMergeCtx = record
    AExisting         : TParsedDoc;
    ASigParams        : TArray<string>;
    AFacts            : TDocFacts;
    AHasReturn        : Boolean;
    APrefix           : string;
    AComplexityMin    : Integer;
    AExistingHasAnyTag: Boolean;
    Sb                : TStringBuilder;
    Facts             : string;
    Eff               : TParsedDoc;
    Residual          : TArray<string>;
    LinePrefix        : string;
    StandaloneExc     : TParsedDoc;
    StandaloneExample : TParsedDoc;
    StandaloneDep     : TParsedDoc;
    StandaloneSee     : TParsedDoc;
    StandaloneSince   : TParsedDoc;
    StandaloneSummary : TParsedDoc;
    StandaloneParam   : TParsedDoc;
    StandaloneReturns : TParsedDoc;
    StandaloneRemarks : TParsedDoc;
    BodySummary       : string;
    BodyReturns       : string;
    BodyRemarks       : string;
    BodySince         : string;
    BodyDep           : string;
    BodyExample       : string;
    ReturnsHandWritten: Boolean;
    IncludeReturns    : Boolean;
    SummaryRaw        : string;
    LenBeforeResidual : Integer;
    LenAfterResidual  : Integer;
    ResidualCarriesRemarks: Boolean;
    HarvestedForEmit  : string;
    Prose             : string;
    NormProse         : string;
  end;

// Emits APrefix + AOpen + AValue + AClose as one or more ///-prefixed lines.
// A hand-written summary/param/returns description may span several source
// lines -- the parser preserves the interior #10 line breaks -- so each
// continuation line MUST be re-prefixed (like the remarks-prose path below).
// Emitting a multi-line value on a single AppendLine would leave the interior
// lines WITHOUT a /// prefix: that both corrupts the source and breaks the
// ///-comment block, so a later run mis-parses the fragment and injects/
// duplicates managed blocks. Single-line values are emitted unchanged.
function McEmitTagged(const C: TMergeCtx; const AOpen, AValue, AClose: string): string;
var Norm: string; Parts: TArray<string>; i: Integer;
begin
  Norm:= StringReplace(AValue, #13#10, #10, [rfReplaceAll]);
  Norm:= StringReplace(Norm, #13, #10, [rfReplaceAll]);
  // v(PHASE C, B8): wrap generated prose -- and ONLY generated prose. The
  // discriminator is AUTO_MARK in the OPEN TAG, which is precisely how this
  // emitter already distinguishes the two arms that reach it: the engine arm
  // stamps the marker (e.g. '<summary>' + AUTO_MARK), the preserve arm that
  // carries a human's text does not (see the <returns> preserve arm, which
  // passes a bare '<returns>'). Keying on the marker therefore reuses an
  // existing, already-tested invariant instead of inventing a parallel one,
  // and it is what makes the reverted first attempt at B8 safe this time:
  // that one reflowed hand-written values too, which changed the text the
  // merge re-parses and made doc blocks disappear from
  // DLT.T5as2.DecayRouting's fixtures.
  //
  // The budget subtracts the prefix (every line carries it) and the closing
  // tag (the last line carries it, and reserving it for all lines is the
  // cheap, still-idempotent over-approximation).
  // AUTO_SUM (v(SESSION 74)) wraps too: a harvested <summary> is engine
  // PROSE, which is exactly what this budget exists for. Omitting it here
  // would leave harvested summaries unwrapped the moment they stopped
  // carrying AUTO_MARK, silently reintroducing the 759-column lines B8 fixed.
  if AOpen.Contains(AUTO_MARK) or AOpen.Contains(AUTO_SUM) then
    Norm:= WrapEngineProse(Norm,
             DOC_WRAP_COLS - Length(C.APrefix) - Length(AClose),
             DOC_WRAP_COLS - Length(C.APrefix) - Length(AClose) - Length(AOpen));
  Parts:= Norm.Split([#10]);
  Result:= C.APrefix + AOpen;
  for i:= 0 to High(Parts) do
    Result:= if i = 0 then Result + Parts[i] else Result + sLineBreak + C.APrefix + Trim(Parts[i]);
  Result:= Result + AClose;
end;
// v(2026-09-15, defect 3): the preserve arms' emitter. The author's own
// lines from ARaw (see VerbatimTagLines) when they exist and say what the
// model says; EmitTagged's rebuild otherwise. ALinePrefix is the comment
// marker WITHOUT APrefix's trailing blank, for the same reason the residual
// carry-through uses it: the scanner leaves the blank after the slashes on
// the raw line, so re-adding it would indent every preserved line by one
// more column per run.
function McEmitPreserved(const C: TMergeCtx; const ARaw, ALinePrefix, ATag, AOpen, AValue, AClose: string): string;
var Raw: TArray<string>;
begin
  Raw:= VerbatimTagLines(ARaw, ATag, AOpen, AValue, AClose);
  if Length(Raw) = 0 then Exit(McEmitTagged(C, AOpen, AValue, AClose));
  Result:= ALinePrefix + string.Join(sLineBreak + ALinePrefix, Raw);
end;
// INBOX-orm3-server-153 item 5: a plain, UNTAGGED /// note becomes a <summary> with
// its own line breaks kept (a numbered list must not collapse into one line). The
// parser's Summary is whitespace-collapsed, so the lines are taken from RawBlock. ''
// when the comment is not an untagged one or has a single line -- McEmitPreserved's
// rebuild is already verbatim there. The next run meets a TAGGED multi-line summary,
// which VerbatimTagLines carries through unchanged, so this is written once.
function McEmitUntaggedSummary(const C: TMergeCtx): string;
var
  Lines: TArray<string>;
  First: Integer;
  Last : Integer;
begin
  Result:= '';
  if C.AExisting.Format <> dfOneline then Exit;
  Lines:= StringReplace(C.Eff.RawBlock, #13#10, #10, [rfReplaceAll]).Split([#10]);
  First:= 0;
  Last := High(Lines);
  while (First <= Last) and (Trim(Lines[First]) = '') do Inc(First);
  while (Last >= First) and (Trim(Lines[Last]) = '') do Dec(Last);
  if First >= Last then Exit;
  Result:= C.APrefix + '<summary>' + Trim(Lines[First]);
  for var I: Integer:= First + 1 to Last do
    Result:= Result + sLineBreak + C.LinePrefix + TrimRight(Lines[I]);
  Result:= Result + '</summary>';
end;
// v(ADP3 T9): the body of this test now lives on TDocRegions itself, as
// IsEngineOwnedTagText -- Doc.Drift's harvest-drift check needs the SAME
// ownership test, and a second hand-expansion of its two arms is exactly how
// that unit desynced from MergeComment before (see IsManagedDesc's own
// remarks). This local name is kept only so the call sites and the comments
// that cite them read unchanged.
function McIsEngineOwnedRegardlessOfContent(const S: string): Boolean;
begin
  Result:= TDocMarkers.IsEngineOwnedTagText(S);
end;
// E-DOC-ORPHAN-PARAM: a hand tag whose name is not ONE bare parameter name --
// a list (`S, WordDelims`) or a modifier-prefixed one (`var Pos`). ParamTagCovers
// says whether such a tag names the signature parameter AParam.
function McIsCompoundParamTag(const AName: string): Boolean;
begin
  Result:= AName.Contains(',') or Trim(AName).Contains(' ');
end;
function McParamTagCovers(const AName, AParam: string): Boolean;
var Part: string; Words: TArray<string>;
begin
  Result:= False;
  for Part in AName.Split([',']) do
  begin
    Words:= Trim(Part).Split([' ']);
    if (Length(Words) > 0) and SameText(Words[High(Words)], AParam) then Exit(True);
  end;
end;
// v(PHASE A3, ruling D-3): the MEANING mined for parameter AName, or '' when
// the source states none. '' is not a failure -- it is the ordinary case, and
// it produces a <param> tag with an empty body: structure without meaning.
function McParamNoteFor(const C: TMergeCtx; const AName: string): string;
var PN: TDocParamNote;
begin
  Result:= '';
  for PN in C.AFacts.ParamNotes do
    if SameText(PN.Name, AName) then Exit(EscXml(PN.Text));
end;
// The DENSE type baseline, escaped on the same terms as a mined note: a type
// can contain '<' ('TArray<string>'), and an unescaped one would close the
// <param> element and corrupt every downstream doc/HTML help build.
function McParamTypeFor(const C: TMergeCtx; const AName: string): string;
var PT: TDocParamNote;
begin
  Result:= '';
  for PT in C.AFacts.ParamTypes do
    if SameText(PT.Name, AName) then Exit(EscXml(PT.Text));
end;
// The engine-owned <param> emit. ONE writer for both MergeComment paths (the
// fresh insert and the repair), because a <param> that appeared on only one of
// them would look like a mining bug rather than a wiring one -- the same
// reasoning EmitHarvestedRemarks records for itself.
//
// Marked, so `document --strip` and the drift check can tell this tag is the
// engine's. ClassifyParamAction then reads that marker on the NEXT run:
// marked-and-empty is engine-owned (regenerated), marked-with-text is
// preserved -- which is exactly ruling D-4's "regenerate the structure, leave
// the meaning alone", including a meaning a human typed INSIDE the tag without
// removing the marker.
function McEmitEngineParam(const C: TMergeCtx; const AName: string): string;
begin
  // PHASE C B7, as CLARIFIED by the user 2026-08-09: "Autodocument has to
  // produce the param section among other things if it does not reflect the
  // correct situation. Warnings and errors is what Linter produces."
  //
  // So <param> is STRUCTURAL and ruling D-3 stands: the tag set mirrors the
  // signature, always, because the documenter's job is to make the block
  // reflect the code. It is NOT one of the "empty sections are omitted" cases
  // -- those are <summary> and <returns>, elements that carry prose and
  // nothing else, where a blank one is purely a blank tooltip.
  //
  // An undocumented parameter is therefore reported by the LINTER, not
  // silently dropped here: ddParamNoDescription at WARNING (severity set by
  // the same 2026-08-09 ruling, in DRagLint.Lint.DocRules).
  //
  // v(2026-08-10, owner ruling): the tag is no longer allowed to be EMPTY. It
  // must "reflect the current situation" -- so when the source states no
  // meaning for this parameter, the DECLARED TYPE is the body, written under
  // AUTO_TYPE so both MergeComment and --strip can recognise it as ours
  // without recomputing it. Precedence is meaning-over-type: a mined note WINS
  // (D-3's "meaning only where the source states it").
  //
  // Why a type is not redundant with the declaration one line below: these
  // comments are also generated into doc/HTML help, where the parameter table
  // is the deliverable and the signature is not adjacent to it.
  //
  // A parameter with neither note nor type (untyped var/const) still emits an
  // empty AUTO_MARK tag -- the structure is D-3's, and the linter still names
  // it, which is the one case doc-param-no-description is left reporting.
  var Body: string:= McParamNoteFor(C, AName);
  if Trim(TDocMarkers.StripMark(Body)) <> '' then
    Exit(McEmitTagged(C, '<param name="' + AName + '">' + AUTO_MARK, Body, '</param>'));
  Body:= McParamTypeFor(C, AName);
  if Body = '' then
    Exit(McEmitTagged(C, '<param name="' + AName + '">' + AUTO_MARK, '', '</param>'));
  Result:= McEmitTagged(C, '<param name="' + AName + '">' + AUTO_TYPE, Body, '</param>');
end;

// PHASE C B7: an element whose body is blank once its marker is removed. Such
// an element carries NOTHING TO PRESERVE, so the ownership question that
// governs every other merge decision simply does not arise -- dropping it
// cannot lose a human's words, because there are none. That is what lets this
// clear tags the engine did not write: YADF's corpus holds 78 empty elements
// that carry no marker at all, are therefore treated as hand-written, and
// survived every regeneration precisely because the merge was protecting them.
function McIsBlankBody(const AText: string): Boolean;
begin
  Result:= Trim(TDocMarkers.StripMark(AText)) = '';
end;
// INBOX-orm3-server-153 item 1, the heal: 1.53.0 turned a banner line (`//////`)
// into a <summary> made of slashes alone, unmarked, so the next run kept it as a
// human's. A body of slashes only says nothing and is blank; one letter beside
// them is a human's text and stays.
function McIsBlankSummary(const AText: string): Boolean;
begin
  Result:= McIsBlankBody(StringReplace(TDocMarkers.StripMark(AText), '/', '', [rfReplaceAll]));
end;
// The engine's own declared-type baseline is regenerable, not a human's
// meaning -- decided LEXICALLY by its marker. See AUTO_TYPE for why this is a
// marker test and not a content comparison against a freshly built type.
function McIsEngineTypeBody(const AText: string): Boolean;
begin
  Result:= StartsStr(AUTO_TYPE, TrimLeft(AText));
end;
// The engine-owned <returns>, on exactly the terms EmitEngineParam uses.
//
// Was: emit ONLY when a return expression could be MINED from the body, and
// omit the tag entirely otherwise. That left `doc-drift: function returns a
// value but has no <returns> tag` findings the documenter could not clear --
// the rule demanded a tag the writer refused to write, which is the same
// checker-vs-writer split that produced the <seealso> and scope defects.
//
// Now: mined observation FIRST (it says what the function actually returns),
// and the DECLARED RETURN TYPE as the baseline beneath it, under AUTO_TYPE so
// both MergeComment and --strip recognise it as ours. Same ruling as <param>:
// reflect the CURRENT situation, and these comments are generated into
// doc/HTML help where the returns row is part of the deliverable.
//
// THE FIRST ATTEMPT AT THIS DESTROYED HAND-WRITTEN PROSE, and the reason is
// worth keeping: emitting for EVERY function turns "no edit" into "always an
// edit", which drags previously-untouched declarations into MergeComment's
// rewrite -- including ones whose only protection was that the engine had
// nothing to say about them. A malformed managed fence is exactly that shape.
// It is safe now because HasMalformedManagedFence makes that protection
// EXPLICIT at the top of MergeComment instead of incidental.
//
// A procedure never reaches here (callers gate on AHasReturn), and a function
// whose return type the index could not recover still emits nothing rather
// than an empty tag -- absence over a blank row.
function McEmitEngineReturns(const C: TMergeCtx; const AF: TDocFacts): string;
var Obs, Ty: string;
begin
  Obs:= Trim(ObservedSuffix(AF.ReturnCases));
  Ty := Trim(AF.ReturnType);

  { v(2026-08-24, owner): the type travels WITH the observed values.

    This used to be an either/or -- mined cases won and the declared type
    was dropped -- so the moment the miner found anything, the reader was
    told what came out and never what shape it is. Backwards for the common
    case: a function with several return sites is precisely the one whose
    type you most want stated.

    THE TYPE LEADS because it is the CERTAIN fact -- it is declared in the
    source. The observed list is mined from `Result :=` sites: a sample, not
    a proof, since a site the miner cannot see is simply absent from it and
    the list can be capped. Ordering says which is which without a sentence
    explaining it.

    The MARKER stays AUTO_MARK whenever a description is emitted. AUTO_TYPE
    is reserved for the bare-type case, and drift/idempotency both key off
    which marker is present -- swapping them would make every existing
    documented unit read as hand-written. }
  if (Obs <> '') and (Ty <> '') then
    Exit(McEmitTagged(C, '<returns>' + AUTO_MARK, EscXml(Ty) + ' -- ' + Obs, '</returns>'));
  if Obs <> '' then
    Exit(McEmitTagged(C, '<returns>' + AUTO_MARK, Obs, '</returns>'));
  if Ty <> '' then
    Exit(McEmitTagged(C, '<returns>' + AUTO_TYPE, EscXml(Ty), '</returns>'));
  Result:= '';
end;
// The STRUCTURAL <exception cref> for one mined raise class, on exactly the
// same terms as EmitEngineParam: the tag set mirrors what the code does, and
// the description is left for a human to fill.
//
// <exception cref=""> is the one tag REQUIRED by this project's own
// documentation standard that the engine never generated. Mined raises used
// to surface only as a `Raises: EFoo` line inside <remarks>, which is prose
// in the wrong element: DocInsight and Help Insight render <exception> as its
// own section, and a linter looking for the required tag never saw one.
//
// Empty rather than invented: the class name is the only thing the source
// states. WHEN it is raised is a claim the miner cannot make, and guessing it
// would be the "absence over wrong" policy broken in the place a wrong claim
// does most damage.
{ AMessage is the literal the raise was constructed with, mined by
  TDocFactsBuilder.MineRaisesDetailed, and is EMPTY whenever nothing was
  captured -- a bare raise, a re-raise, or a message the miner declines to
  claim. The empty case emits exactly what this function emitted before
  messages existed, so a symbol whose message cannot be mined is unchanged
  rather than newly blank. }
function McEmitEngineException(const C: TMergeCtx; const ATypeName: string; const AMessage: string = ''): string;
begin
  { AUTO_EXC, not AUTO_MARK, whenever there IS a message: ruling D-4 reads a
    non-blank AUTO_MARK body as a human's text, so emitting the mined message
    under AUTO_MARK made the engine's own output indistinguishable from a
    human's -- pass 2 preserved it, dropped the marker, and a deleted `raise`
    stopped deleting its tag. The empty case keeps AUTO_MARK exactly as
    before, so nothing about an undescribed exception changes. }
  Result:= if Trim(AMessage) <> '' then McEmitTagged(C, '<exception cref="' + ATypeName + '">' + AUTO_EXC, EscXml(Trim(AMessage)), '</exception>') else McEmitTagged(C, '<exception cref="' + ATypeName + '">' + AUTO_MARK, '', '</exception>');
end;
{ EVERY distinct mined message for ACls, joined, or '' when that class was
  raised only in forms the miner declines to describe. Matched
  case-INSENSITIVELY because AFacts.Raises is a case-insensitive set and the
  two must agree about which class an entry belongs to.

  ALL of them, not the first, and that is the point. One <exception cref> is
  emitted per CLASS, but a routine routinely raises one class from several
  places with different messages -- TCompileChecker.SpawnAndCapture raises
  Exception for both 'CreatePipe failed' and 'CreateProcessW failed: %d'.
  Taking the first would pick by source order, which is arbitrary, and would
  silently hide the other; a reader who saw one message would reasonably
  believe it was the only one. Distinct, in source order, joined with '; '. }
function McMinedRaiseMessage(const AF: TDocFacts; const ACls: string): string;
begin
  Result:= '';
  var Seen: TStringList:= TStringList.Create;
  try
    Seen.Sorted:= True;
    Seen.Duplicates:= dupIgnore;
    Seen.CaseSensitive:= False;
    for var D in AF.RaisesDetailed do
    begin
      var M: string:= Trim(D.Message);
      if (M = '') or (not SameText(D.ExcClass, ACls)) then Continue;
      if Seen.IndexOf(M) >= 0 then Continue;
      Seen.Add(M);
      Result:= if Result = '' then M else Result + '; ' + M;
    end;

    { TRANSITIVE ATTRIBUTION (gap 2). Everything above is what THIS routine
      raises; everything below is what a resolved one-hop callee raises, and
      the two are deliberately not blended.

      WHY NAME THE CALLEE. `via <qname>` is the difference between a fact and
      a puzzle. A cref on a one-line delegator is otherwise indistinguishable
      from one the routine earns itself, and a reader who finds it wrong has
      nowhere to look. The name is also what makes the tag REAPABLE with
      confidence: the emitter can tell its own attribution from a human's
      sentence without guessing.

      OWN MESSAGES FIRST, always. A routine that raises a class itself is
      describing its own contract; the delegated raise is supporting detail.
      AF.CalleeRaises arrives sorted by class then callee qualified name --
      stable, because the edge query has no ORDER BY and an unstable order
      would rewrite the same file on every run.

      CAPPED at MAX_EXCEPTION_VIA, then counted. A tag that lists a dozen
      callees is not more informative than one that lists three and says how
      many more there are, and it wraps across half the doc block. }
    var Shown: Integer:= 0;
    var Extra: Integer:= 0;
    for var CR in AF.CalleeRaises do
    begin
      if not SameText(CR.ExcClass, ACls) then Continue;
      if Shown >= MAX_EXCEPTION_VIA then
      begin
        Inc(Extra);
        Continue;
      end;
      var Attrib: string:= 'via ' + CR.ViaQName;
      if Trim(CR.Message) <> '' then Attrib:= Attrib + ': ' + Trim(CR.Message);
      if Seen.IndexOf(Attrib) >= 0 then Continue;
      Seen.Add(Attrib);
      Inc(Shown);
      Result:= if Result = '' then Attrib else Result + '; ' + Attrib;
    end;
    if Extra > 0 then
      Result:= Result + Format(' (+%d more)', [Extra]);
  finally
    Seen.Free;
  end;
end;
// v(ADP3 T3 review round 2, Finding 1 -- PARAM ONLY): classifies
// ownership of one existing <param>'s raw parsed text (S) for the repair
// path, given whether the tag is literally present at all (AHasTag) --
//   - marked (AUTO_MARK) + EMPTY post-marker body -> taEngineOwned: DROP
//     entirely (v(ADP3 T3)'s omit-when-empty rule; no harvester for
//     params exists, or ever will, so there is no "regenerate" arm).
//   - marked + NON-EMPTY post-marker body -> taPreserveStripped: a human
//     added real text INSIDE the tag WITHOUT removing the marker. Unlike
//     <summary>/<returns>, the plan's "both refresh" deviation does not
//     reach params (harvesting is explicitly out of scope for <param>
//     forever), so "engine-owned, dropped" here would be PERMANENT,
//     unrecoverable loss with no refresh and no drift report ever able to
//     surface it -- preserved instead, marker stripped (the human is now
//     the de facto owner).
//   - the legacy pre-v(ADP3) 'TODO: describe.'/trailing-AUTO_PARAM
//     sentinel -> taEngineOwned UNCONDITIONALLY: the sentinel carries no
//     real information regardless of its own non-empty text, so it always
//     self-heals away.
//   - unmarked, tag literally present (AHasTag), not the legacy sentinel
//     -> taPreserveVerbatim: hand-written, preserved exactly as parsed,
//     including a deliberately blank slot.
//   - unmarked, no tag at all -> taEngineOwned (nothing to preserve).
function McClassifyParamAction(const S: string; AHasTag: Boolean): TTagAction;
begin
  if TDocMarkers.IsManagedText(S) then
    Result:= if Trim(TDocMarkers.StripMark(S)) = '' then taEngineOwned else taPreserveStripped
  else if SameText(Trim(S), 'TODO: describe.') then Result:= taEngineOwned
  else if AHasTag then Result:= taPreserveVerbatim
  else Result:= taEngineOwned;
end;
// Resolves Eff (the existing comment minus its carried-through residual lines) and LinePrefix (150 DQ: split out of MergeComment; no logic change).
procedure McResolveEffective(var C: TMergeCtx);
begin
  C.Eff:= C.AExisting;
  C.Residual:= nil;
  if C.AExistingHasAnyTag and (C.AExisting.Format = dfXmlDoc) then
  begin
    var AccountedRaw: string;
    // v(ADP3 T3d, T3f minor 1): "will the engine emit a <remarks> of its
    // own?", answered by RENDERING rather than by guessing at AFacts'
    // fields -- RenderFactsBlock applies its own gating (the complexity
    // threshold, per-section emptiness), so rendering is the only test that
    // cannot disagree with what actually gets emitted below.
    //
    // AIncludeReturns is passed True, the MAXIMAL render, because the real
    // IncludeReturns is not computable yet: it derives from Eff, which is
    // what this call produces. Maximal is the SAFE direction -- it can only
    // say "the engine may emit a <remarks>" when the truth is "it will not",
    // which keeps an author <remarks> non-retractable, which is exactly the
    // pre-v(ADP3 T3d) behaviour. It can never say "no remarks" when one is
    // coming. The one shape where the two answers differ is a symbol whose
    // ONLY fact is the mined 'Returns:' line AND whose <returns> is not
    // hand-written; that shape keeps the old, conservative outcome.
    //
    // COST, stated honestly rather than waved away: this renders ONCE PER
    // REPAIRED XML doc comment, residual lines or not -- it cannot be made
    // lazy, because SplitResidualLines takes it as an argument and needs it
    // inside AddSpan. It is a string build over facts this call site has
    // already computed, on a path that may also run nine BuildStandaloneFor
    // re-parses, and Facts is rendered again a few hundred lines below
    // anyway; so the added work is one more render on a path that already
    // does far more than that, not a new order of cost.
    var EngineEmitsOwnRemarks: Boolean:=
      TDocFactsRenderer.RenderFactsBlock(C.AFacts, C.APrefix, True, C.AComplexityMin) <> '';
    if TDocBlockScanner.SplitResidualLines(C.AExisting.RawBlock, EngineEmitsOwnRemarks, AccountedRaw, C.Residual) then
      C.Eff:= TDocCommentParser.ParseXmlDoc(AccountedRaw);
  end;
  // Residual lines are re-emitted with the comment marker ONLY -- never
  // APrefix's trailing space -- because the scanner strips exactly the three
  // slashes and leaves everything after them, the leading space included. So
  // '///' + ' <example>' reproduces '/// <example>' and '///' + '   Foo;'
  // reproduces '///   Foo;', both byte-exact, which is what makes the
  // carry-through a fixed point instead of a slow re-indent on every run.
  C.LinePrefix:= TrimRight(C.APrefix);

end;

// Builds the per-tag standalone views and bodies of Eff (150 DQ: split out of MergeComment; no logic change).
procedure McClassifyStandalone(var C: TMergeCtx);
begin
  // v(ADP3 T3b review, Critical 1 fix; round 2 -- STILL-OPEN GAP CLOSED;
  // round 3 -- STRUCTURAL 1, moved to the TOP of the function and expanded
  // to all eight containers): every container in PRESERVED_VERBATIM_
  // CONTAINERS (<summary>/<param>/<returns>/<remarks>/<exception>/
  // <example>/<deprecated>/<since>) is preserved verbatim below (its own
  // raw text, unparsed) -- but AExisting's fields for ALL of them come from
  // regexes that match ANYWHERE in the raw block, so a tag genuinely
  // nested inside ONE of the eight can ALSO be captured as if it were a
  // second, separate, standalone sibling and re-emitted a second time.
  // Round 2 wired this protection into only FOUR of the eight emission
  // sites (exception/example/deprecated/since); STRUCTURAL 1 (round 3)
  // found the other four (summary/param/returns/remarks) still read
  // AExisting directly, unconditionally, so e.g. a <summary> nested inside
  // <exception>'s own desc still fabricated a standalone sibling
  // (reproduced: '<exception cref="E1">exc text <summary>nested summary
  // </summary> tail</exception>' emitted a standalone '<summary>nested
  // summary</summary>' in addition to the exception's own, unmangled,
  // verbatim desc). Moved here (was previously computed just before the
  // <deprecated/> emission, deep in this function) because
  // ReturnsHandWritten, just below, now needs StandaloneReturns before it
  // is computed -- Object Pascal has no forward-reference problem with
  // this (it is one flat function body), but the OLD position textually
  // preceded ReturnsHandWritten's own USE two hundred lines apart, which
  // made the dependency easy to miss; now they are adjacent.
  //
  // A SINGLE shared "Standalone" cannot be correct for more than one field
  // at once: stripping <exception> before reading Standalone.Exceptions
  // would erase every exception, genuinely standalone ones included --
  // exactly the content this is trying to recover. BuildStandaloneFor (see
  // its own remarks) is called ONCE PER FIELD, each time excluding that
  // field's own container from the strip list -- so a tag nested inside
  // any OTHER preserved container never survives to be (re-)captured,
  // while a field's own genuinely top-level occurrences always do (their
  // container was never stripped for their own computation). Gated on
  // AExisting.Format = dfXmlDoc (the eight containers are XML-DocInsight
  // syntax; PasDoc's own @tag recognition is anchored to the START of a
  // trimmed line -- RxTag's own '(?m)^\s*@(\w+)' -- so it has no
  // equivalent match-anywhere nesting risk).
  //
  // v(ADP3 T3b review round 3, STRUCTURAL 1): HasAnySignal's OR-chain is
  // UNCHANGED from round 2 -- it still tests only the four "rich-body"
  // containers (exception/example/deprecated/since) plus seealso, NOT
  // summary/param/returns/remarks themselves. This is deliberate, not an
  // oversight: nesting REQUIRES an outer container and a distinct inner
  // one, so a <summary>/<param>/<returns>/<remarks> can only be
  // fabricated from something nested INSIDE one of these five -- if NONE
  // of them are present, there is nothing for any of the four "plain"
  // fields to be nested inside (short of nesting inside EACH OTHER --
  // <summary> inside <param>, say -- which every one of the review's own
  // reproductions leaves untested, and which this fix does NOT protect
  // against; disclosed as a bounded residual in this task's report).
  // Reusing this same narrow gate for the four NEW fields keeps the
  // expensive path exactly as rare as round 2 left it: a plain,
  // thoroughly-documented function (<summary>+<param>s+<returns>+a
  // <remarks> facts block, no exotic tag at all) is the overwhelming
  // common case in any real codebase, and must NOT pay for nine extra
  // ParseXmlDoc calls on every single one of them -- it still does not,
  // here, since HasAnySignal stays False for exactly that shape, same as
  // before this round.
  //
  // v(ADP3 T3b review round 4, MINOR): AExistingHasAnyTag is now the FIRST
  // conjunct. Round 3 moved this block to the top of the function (it has
  // to be here: ReturnsHandWritten, just below, needs StandaloneReturns) --
  // which also moved it ABOVE the fresh path's own Exit, so nine
  // BuildStandaloneFor calls (nine ParseXmlDoc parses plus their ~63
  // StripElement regex constructions) ran on every FRESH comment and were
  // then discarded unread. Verified behaviour-neutral by reading every
  // Standalone* use in this function: the ONLY one textually before the
  // fresh path's Exit is ReturnsHandWritten's own
  // "AExistingHasAnyTag and StandaloneReturns.HasReturnsTag", whose value is
  // already False whenever AExistingHasAnyTag is False regardless of what
  // StandaloneReturns holds (and IncludeReturns/RenderFactsBlock derive from
  // it, so they are unaffected too); every other read -- <summary>,
  // <deprecated>, both <param> loops, <exception>, <example>,
  // <seealso>/<see>, <since>, <remarks> -- sits AFTER that Exit, on the
  // repair path, where AExistingHasAnyTag is True by construction and this
  // conjunct is therefore always satisfied. A revert-to-RED check is
  // impossible for this one BY CONSTRUCTION (a behaviour-neutral change has
  // no failing state to revert to); it is evidenced instead by the whole
  // idempotency sweep producing byte-identical md5s before and after.
  var HasAnySignal: Boolean:=
    C.AExistingHasAnyTag and  // dl:ok boolean-expression-complexity@243f -- REVIEWED 2026-11-22 SLZ-S07: boolean-expression-complexity measured 6 and/or/xor operators (limit 4), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
    (C.Eff.Format = dfXmlDoc) and
    ((Length(C.Eff.Exceptions) > 0) or C.Eff.HasExampleTag or
     (Length(C.Eff.SeeAlso) > 0) or C.Eff.HasSinceTag or C.Eff.Deprecated);
  // v(ADP3 T3b review round 3, STRUCTURAL 1): the four fields round 2 left
  // unprotected -- see each one's own emission site, below, for how its
  // presence gate now reads from these instead of from AExisting directly.
  // v(ADP3 T3h, register N2): the CONTENT half of the presence/content split
  // for the six SINGULAR-MATCH containers -- the body of the occurrence the
  // matching Standalone* view found PRESENT, rather than of whichever
  // occurrence happened to come first in the region. <param> and <exception>
  // need no equivalent: they are plural .Matches and correlate by name/cref,
  // so they already read the right occurrence's text (see their own loops).
  //
  // Computed in THIS block, on THIS gate, deliberately: presence and content
  // must describe the SAME occurrence, so wherever presence falls back to the
  // unfiltered Eff (HasAnySignal False -- no exotic container present to hide
  // anything behind) content must fall back with it. Each call's fallback is
  // the very field it replaces, so this is a byte-for-byte no-op on every
  // shape with at most one occurrence of the tag -- see StandaloneBodyOf.
  if HasAnySignal then
  begin
    // v(ADP3 T3f): every one of these nine reads Eff.RawBlock, the ACCOUNTED
    // lines -- not AExisting.RawBlock. A tag sitting on a residual line is
    // therefore invisible to the presence views too, which is what keeps the
    // verbatim line the sole emitter of that tag (see the Eff computation at
    // the top of this function). Eff.RawBlock IS AExisting.RawBlock whenever
    // nothing is residual.
    C.StandaloneExc     := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'exception');
    C.StandaloneExample := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'example');
    C.StandaloneDep     := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'deprecated');
    // seealso/see never need self-exclusion (StripElement can never match
    // their always-self-closing form -- see PRESERVED_VERBATIM_CONTAINERS'
    // own comment), so '' (strip everything) is correct and simplest.
    C.StandaloneSee     := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, '');
    C.StandaloneSince   := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'since');
    C.StandaloneSummary := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'summary');
    C.StandaloneParam   := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'param');
    C.StandaloneReturns := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'returns');
    C.StandaloneRemarks := TDocBlockScanner.BuildStandaloneFor(C.Eff.RawBlock, 'remarks');
    C.BodySummary       := TDocBlockScanner.StandaloneBodyOf(C.Eff.RawBlock, 'summary'   , C.Eff.Summary       );
    C.BodyReturns       := TDocBlockScanner.StandaloneBodyOf(C.Eff.RawBlock, 'returns'   , C.Eff.ReturnsText   );
    C.BodyRemarks       := TDocBlockScanner.StandaloneBodyOf(C.Eff.RawBlock, 'remarks'   , C.Eff.Remarks       );
    C.BodySince         := TDocBlockScanner.StandaloneBodyOf(C.Eff.RawBlock, 'since'     , C.Eff.SinceText     );
    C.BodyDep           := TDocBlockScanner.StandaloneBodyOf(C.Eff.RawBlock, 'deprecated', C.Eff.DeprecatedText);
    C.BodyExample       := TDocBlockScanner.StandaloneBodyOf(C.Eff.RawBlock, 'example'   , C.Eff.ExampleText   );
  end
  else
  begin
    C.StandaloneExc     := C.Eff;
    C.StandaloneExample := C.Eff;
    C.StandaloneDep     := C.Eff;
    C.StandaloneSee     := C.Eff;
    C.StandaloneSince   := C.Eff;
    C.StandaloneSummary := C.Eff;
    C.StandaloneParam   := C.Eff;
    C.StandaloneReturns := C.Eff;
    C.StandaloneRemarks := C.Eff;
    C.BodySummary       := C.Eff.Summary       ;
    C.BodyReturns       := C.Eff.ReturnsText   ;
    C.BodyRemarks       := C.Eff.Remarks       ;
    C.BodySince         := C.Eff.SinceText     ;
    C.BodyDep           := C.Eff.DeprecatedText;
    C.BodyExample       := C.Eff.ExampleText   ;
  end;

end;

// Decides ReturnsHandWritten / IncludeReturns and renders the facts block (150 DQ: split out of MergeComment; no logic change).
procedure McPrepareFacts(var C: TMergeCtx);
begin
  // The mined return cases surface in exactly ONE place. For a symbol whose
  // existing <returns> is HAND-WRITTEN (a real tag, not engine-owned) they go
  // in a managed 'Returns:' fact line (so they show alongside the author's
  // prose); for an engine-owned <returns> they fill the tag itself
  // (ObservedSuffix, below). Never both. v(ADP3 T3): "hand-written" now
  // requires AExisting.HasReturnsTag (the tag literally exists) as well as
  // not-engine-owned -- so a human's deliberately EMPTY <returns></returns>
  // is ALSO hand-written (gets a Returns: fact line, exactly like non-empty
  // prose), whereas NO tag at all (HasReturnsTag False) is never
  // "hand-written": its mined cases go straight into the (possibly
  // newly-added) tag instead of ALSO duplicating into a fact line. v(ADP3
  // T1): ownership is otherwise marker-keyed; the pre-v(ADP3)
  // StartsText('Observed:', ...) content sniff stays deleted -- and (v(ADP3
  // T3 review round 2)) stays deleted for good reason: a marked <returns>
  // is ALWAYS engine-owned regardless of content (see
  // IsEngineOwnedRegardlessOfContent's own comment).
  // v(ADP3 T3 review round 2, Finding 4 interaction): gated on
  // AExistingHasAnyTag, not AExisting.HasContent -- since AExistingHasAnyTag
  // (not just HasContent) is what now decides whether the repair path runs
  // at all (see below), gating "hand-written" on the narrower HasContent
  // here would be internally inconsistent: a comment consisting ONLY of an
  // unmarked, blank <returns></returns> (HasReturnsTag True, HasContent
  // False) correctly enters the repair path via AExistingHasAnyTag, and
  // must ALSO be recognized as hand-written there (preserved verbatim) --
  // not silently regenerated because a narrower, pre-Finding-4 gate never
  // anticipated reaching this code with HasContent still False.
  // v(ADP3 T3b review round 3, STRUCTURAL 1): reads StandaloneReturns.
  // HasReturnsTag, not AExisting.HasReturnsTag -- a <returns> genuinely
  // nested inside e.g. <deprecated>'s own text (reproduced: '<deprecated>
  // dep <returns>nested returns text</returns> tail</deprecated>') must
  // not ALSO be treated as this symbol's own hand-written returns tag.
  // v(ADP3 T3h): the ownership test reads BodyReturns -- the body of the
  // occurrence StandaloneReturns.HasReturnsTag is True ABOUT -- not Eff's
  // first-occurrence-anywhere body. With a <returns> nested inside
  // <deprecated> and the engine's OWN marked <returns> beside it, Eff's body
  // is the nested (unmarked) one, so this read said "hand-written" about a tag
  // that is engine-owned: the engine then re-emitted the nested text at its own
  // slot, unmarked -- an unstrippable fabrication -- AND duplicated the mined
  // case into a 'Returns:' fact line, breaking "never both".
  C.ReturnsHandWritten:= 
    C.AExistingHasAnyTag and C.StandaloneReturns.HasReturnsTag
    and (not McIsEngineOwnedRegardlessOfContent(C.BodyReturns));
  C.IncludeReturns:= 
    C.ReturnsHandWritten and C.AHasReturn and (Length(C.AFacts.ReturnCases) > 0);
  C.Facts:= TDocFactsRenderer.RenderFactsBlock(C.AFacts, C.APrefix, C.IncludeReturns, C.AComplexityMin);
end;

// The fresh (no existing tags) comment (150 DQ: split out of MergeComment; no logic change).
function McFreshComment(var C: TMergeCtx): string;
var
  P: string;
begin
  // v(ADP3 T3 review round 2, Finding 4): AExistingHasAnyTag is a SEPARATE
  // signal from AExisting.HasContent, computed by the caller (BuildForSymbol)
  // from HasSummaryTag/HasReturnsTag/Params/AExisting.HasContent itself/an
  // unmodeled-tag check over the raw region -- NOT a widening of
  // TParsedDoc.HasContent itself (reverted; other consumers -- the
  // indexer's symbol_docs write, context bundling, TypeAt, MCP, LSP hover
  // -- correctly treat a blank-slot-only comment as "not documented", and
  // that must stay true). Only THIS repair-vs-fresh decision needs "does a
  // comment region exist at all", so only this decision gets the wider
  // signal (AExistingHasAnyTag already subsumes AExisting.HasContent --
  // see BuildForSymbol's own computation -- so testing it alone suffices).
  // v(ADP3 T3): omit-when-empty. A tag with nothing to say is not written
  // at all -- an empty <summary> renders as a BLANK DocInsight tooltip,
  // which is strictly worse than no tooltip. The FRESH path has no
  // hand-written content by definition, so <summary> is emitted only when
  // the harvester (v(ADP3 T7)) supplied text, and <param> never (see the
  // spec's out-of-scope note on <param> harvesting -- a fresh comment
  // never carries a <param> skeleton at all).
  // v(SESSION 74): AUTO_SUM -- harvested prose is the engine's, and saying
  // so lexically is what lets a later run REMOVE it when the source comment
  // goes away without also deleting words a human typed (see AUTO_SUM).
  if C.AFacts.HarvestedSummary <> '' then
    C.Sb.AppendLine(McEmitTagged(C, '<summary>' + AUTO_SUM, C.AFacts.HarvestedSummary, '</summary>'));
  // v(PHASE A3, ruling D-3): STRUCTURE ALWAYS. The comment above used to
  // read "and <param> never", on the ground that no harvester for parameter
  // descriptions existed. One does now, and more importantly the omission
  // was itself a defect: `doc-drift` reported every one of these tags as
  // missing while `document` refused to write any, so the two halves could
  // never converge -- 22 unclearable findings on one corpus
  // (INBOX-datacopy-2026-08-06, section 3). An automatic generator supplies
  // structure, not meaning; the body is filled only where the source states
  // it, and is otherwise empty.
  for P in C.ASigParams do
    C.Sb.AppendLine(McEmitEngineParam(C, P));
  if C.AHasReturn then
  begin
    var RetLine: string:= McEmitEngineReturns(C, C.AFacts);
    if RetLine <> '' then C.Sb.AppendLine(RetLine);
  end;
  // Mined raises, in DocInsight's element order (after <returns>, before
  // <remarks>). Structural, like <param>: a fresh comment has no
  // hand-written exception tag to collide with by definition.
  for var RaiseCls in C.AFacts.Raises do
    C.Sb.AppendLine(McEmitEngineException(C, RaiseCls, McMinedRaiseMessage(C.AFacts, RaiseCls)));
  // v(ADP3 T7): the <remarks> element is now also warranted by harvested
  // prose alone -- a symbol can have a second paragraph worth promoting and
  // no facts at all -- so the condition is widened past `Facts <> ''`.
  if (C.Facts <> '') or (C.AFacts.HarvestedRemarks <> '') then
  begin
    C.Sb.AppendLine(C.APrefix + '<remarks>');
    EmitHarvestedRemarks(C.Sb, C.APrefix, C.AFacts.HarvestedRemarks);
    if C.Facts <> '' then
    begin
      C.Sb.AppendLine(C.APrefix + AUTO_BEGIN);
      C.Sb.AppendLine(C.Facts);
      C.Sb.AppendLine(C.APrefix + AUTO_END);
    end;
    C.Sb.AppendLine(C.APrefix + '</remarks>');
  end;
  Result:= C.Sb.ToString.TrimRight([#13, #10]);
end;

// Emits the summary element (150 DQ: split out of MergeComment; no logic change).
procedure McEmitSummary(var C: TMergeCtx);
begin
  // Existing comment: preserve prose, regenerate managed regions. Rebuild
  // from the parsed model: keep Summary (or drop it when it is engine-
  // owned and the harvest has nothing to say), keep hand-typed params +
  // descs (including a MARKED <param> with real post-marker text --
  // Finding 1, param-only), never add a <param> skeleton for a sig param
  // with nothing hand-written (no harvester, ever), flag hand-typed stale
  // params, then the returns tag, then a fresh <remarks> managed block.
  //
  // v(ADP3 T3): three-way rule for <summary> --
  //   unmarked + the tag is LITERALLY PRESENT (HasSummaryTag), empty or
  //     not -> a HUMAN wrote it: preserve verbatim, whatever it says.
  //   marked (or legacy self-heal), or no tag at all -> ENGINE-owned:
  //     refill from the harvest, or omit entirely when there is nothing
  //     to refill with (v(ADP3 T3)'s omit-when-empty rule) -- v(ADP3 T3
  //     review round 2): marked ALWAYS means engine-owned here regardless
  //     of post-marker content, same as <returns> -- see
  //     IsEngineOwnedRegardlessOfContent's own comment.
  // v(ADP3 T3b review round 3, STRUCTURAL 1): reads StandaloneSummary.
  // HasSummaryTag, not AExisting.HasSummaryTag -- a <summary> genuinely
  // nested inside e.g. <exception>'s own desc (reproduced: '<exception
  // cref="E1">exc text <summary>nested summary</summary> tail</exception>')
  // must not ALSO be treated as this symbol's own hand-written summary.
  // Content (SummaryRaw) still reads AExisting.Summary, not
  // StandaloneSummary.Summary: computing StandaloneSummary strips
  // <exception>/<example>/<deprecated>/<since> from the WHOLE block, which
  // would ALSO strip anything legitimately nested INSIDE a genuinely
  // standalone summary's own prose (e.g. NestedTagsInSummary's inline
  // <exception cref> -- see that fixture's own comment) -- HasSummaryTag
  // only needs to answer "is there a genuine, standalone summary at all",
  // never "what does it say".
  // v(ADP3 T3h): BodySummary, not Eff.Summary -- the body of the occurrence
  // StandaloneSummary.HasSummaryTag is True ABOUT. The reasoning above still
  // holds in full (a STRIPPED view's Summary would lose anything nested inside
  // a genuinely standalone summary's own prose); StandaloneBodyOf reads the
  // located occurrence out of the UNSTRIPPED text precisely so both properties
  // hold at once.
  C.SummaryRaw:= C.BodySummary;
  // PHASE C B7: `and not IsBlankBody` is the added clause. An UNMARKED empty
  // <summary> used to satisfy the preserve arm and be re-emitted verbatim
  // forever -- 39 of them in YADF, every one a blank DocInsight tooltip that no
  // regeneration could clear. Empty means there is nothing to preserve, so the
  // harvested summary (if any) gets its chance below, and otherwise no tag is
  // written at all.
  if C.StandaloneSummary.HasSummaryTag and (not McIsEngineOwnedRegardlessOfContent(C.SummaryRaw))
     and (not McIsBlankSummary(C.SummaryRaw)) then
  begin
    var Untagged: string:= McEmitUntaggedSummary(C);
    if Untagged = '' then
      Untagged:= McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'summary', '<summary>', C.SummaryRaw, '</summary>');
    C.Sb.AppendLine(Untagged);
  end
  // v(SESSION 74): AUTO_SUM, not AUTO_MARK. This arm is also the MIGRATION
  // for every legacy bare-AUTO_MARK summary: reaching it means the source
  // comment still yields prose, so the tag is the engine's, and it is
  // re-emitted under the marker that says so. Nothing compares strings to
  // decide that -- see AUTO_SUM's header for why a content compare was not
  // an option.
  else if C.AFacts.HarvestedSummary <> '' then
    C.Sb.AppendLine(McEmitTagged(C, '<summary>' + AUTO_SUM, C.AFacts.HarvestedSummary, '</summary>'))
  // v(SESSION 74, owner ruling 2026-09-06 -- D-4 WINS OVER THE T3 DEVIATION).
  //
  // The arm below splits what a single bare AUTO_MARK used to conflate, and
  // getting EITHER side wrong was reproduced before this code existed:
  //
  //   * AUTO_SUM + no harvest left  -> the engine's own harvested prose whose
  //     source comment was DELETED. It must be OMITTED -- that removal is a
  //     designed, announced behaviour ("has no source comment left to harvest
  //     -- it will be REMOVED"), pinned by run_doc_p3_harvest_drift STEP 4.
  //     This is what the `not IsEngineSummaryBody` clause excludes; without
  //     it the engine's own stale prose is promoted to human-owned and the
  //     removal silently stops working.
  //   * AUTO_MARK + authored words  -> a human typed into an engine stub
  //     without removing its HTML comment. D-4 calls that the human's text.
  //     Deleting it cost 53 words out of DRagLint.Lint.Linter.pas on the real
  //     91-file sweep, which is what kept that sweep blocked.
  //
  // ORDER IS THE WHOLE MECHANISM. The refill arm above runs FIRST, so the
  // engine keeps (and re-marks) its tag whenever it still has something to
  // say; only then does ownership get decided, and only for words the engine
  // cannot replace.
  //
  // IsManagedText, deliberately, and NOT IsEngineOwnedRegardlessOfContent:
  // the latter also answers True for the legacy 'TODO: describe.' sentinel,
  // which is a stub and must keep being deleted (DLT.D2b4.DocNoTodo).
  //
  // The marker is DROPPED, which is the second half of D-4 ("keep the
  // words, drop the marker") and is load-bearing rather than cosmetic:
  // leaving it would re-arm this same deletion on the next run. Ownership
  // transfers once, and visibly in the diff. Emitting without a marker also
  // routes past EmitTagged's WrapEngineProse call, so a human's own line
  // breaks are not reflowed to the engine's column budget.
  else if C.StandaloneSummary.HasSummaryTag and TDocMarkers.IsManagedText(C.SummaryRaw)
     and (not TDocMarkers.IsEngineSummaryBody(C.SummaryRaw))
     and (not McIsBlankSummary(C.SummaryRaw)) then
    C.Sb.AppendLine(McEmitTagged(C, '<summary>', Trim(TDocMarkers.StripMark(C.SummaryRaw)), '</summary>'));
  // else: engine-owned-and-EMPTY, or genuinely absent, and nothing
  // harvested -- omit the tag entirely (v(ADP3 T3), narrowed above from
  // "engine-owned" to "engine-owned and holding no authored words").

end;

// Emits the deprecated tag (150 DQ: split out of MergeComment; no logic change).
procedure McEmitDeprecated(var C: TMergeCtx);
begin
  // <deprecated/>: v(ADP3 T3b; review Important 2 -- message preserved).
  // Fixed order (see this function's own header remarks): <summary> ->
  // <deprecated/> -> <param>s -> <returns> -> <exception>s -> <example> ->
  // <seealso>s -> <since> -> <remarks>. Never engine-owned -- MergeComment
  // has never generated this XML tag (the ground-truth 'Deprecated: msg'/
  // 'Deprecated.' PLAIN-TEXT fact line inside the AUTO_BEGIN..AUTO_END
  // fence is a DIFFERENT thing: the Pascal `deprecated` directive, not
  // this doc-comment tag -- see RenderFactsBlock's own comment), so there
  // is nothing to classify: whenever a human wrote it, it is preserved;
  // nothing ever refills it, same as <param>. A message is re-emitted
  // verbatim (no re-escaping -- opaque hand-written XML text, same
  // reasoning as <exception>/<example> below); a bare tag has no
  // message-text spelling to preserve regardless (self-closing vs. an
  // explicit close tag with empty content both collapse to '', so the
  // canonical bare '<deprecated/>' is emitted either way).
  //
  // v(ADP3 T3b review round 2, Critical 1 -- SECOND bug found while fixing
  // the first): StandaloneDep is used ONLY to decide WHETHER a <deprecated>
  // is genuinely standalone (not nested inside something else) -- its OWN
  // DeprecatedText must NEVER be read for the actual message, because
  // BuildStandaloneFor('deprecated') strips example/exception/since FROM
  // THE WHOLE RAW BLOCK, including from WITHIN this <deprecated>'s own
  // body -- a message that legitimately contains e.g. "<see cref=.../>...
  // <since>2.0</since>" would have that '<since>' silently deleted, not
  // merely excluded from double-counting (reproduced empirically: without
  // this fix, "Added in <since>2.0</since> and still valid." mangled down
  // to "Added in  and still valid."). AExisting.DeprecatedText -- the
  // ORIGINAL, entirely unstripped parse -- is always the correct source
  // for the message text; only presence/absence needs the filtered view.
  // v(ADP3 T3h): BodyDep, the located standalone occurrence's own message --
  // still the UNSTRIPPED text, so the '"Added in <since>2.0</since> and still
  // valid." -> "Added in  and still valid."' mangling this comment describes
  // stays fixed; what changes is only WHICH <deprecated> supplies it.
  if C.StandaloneDep.Deprecated then
  begin
    if C.BodyDep <> '' then
      C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'deprecated', '<deprecated>', C.BodyDep, '</deprecated>'))
    else
      C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'deprecated', '<deprecated/>', '', ''));
  end;

end;

// Emits one param tag per signature parameter (150 DQ: split out of MergeComment; no logic change).
procedure McEmitParams(var C: TMergeCtx);
var
  P: string;
begin
  // <param>: v(ADP3 T3 review round 2, Finding 1 -- the ONE tag where
  // marked+content is preserved rather than treated as engine-owned; see
  // ClassifyParamAction's own comment for why params differ from
  // summary/returns.
  // v(ADP3 T3b review round 3, STRUCTURAL 1): presence now DOES need a
  // separate check -- a matching EP existing in AExisting.Params is no
  // longer sufficient proof of standalone presence, since AExisting.Params
  // also captures a <param name="X"> genuinely nested inside e.g.
  // <example>'s own body (reproduced: '<example>Ex <param name="AV">
  // nested param desc</param> body.</example>' fabricated a standalone
  // '<param name="AV">nested param desc</param>' for a signature parameter
  // named AV, even though the author never wrote a top-level <param> for
  // it at all). A matching entry must ALSO exist in StandaloneParam.Params
  // (built by stripping every OTHER preserved container first) before this
  // is treated as hand-written. Content (EP.Desc) still comes from
  // AExisting -- the correlation is by NAME (params have a natural key,
  // same pattern as <exception>'s cref-based correlation below), so there
  // is no risk of reading the wrong occurrence's text the way an unkeyed,
  // single-match field would have.
  // existing params first, in signature order where possible
  var CompoundDone: string:= '|';
  for P in C.ASigParams do
  begin
    // v(PHASE A3): tracks whether the HAND-WRITTEN arm already emitted this
    // param, so the structural arm below does not write a second tag for it.
    var ParamEmitted: Boolean:= False;
    // E-DOC-ORPHAN-PARAM: a standalone hand tag naming several real params or
    // a `var`/`const`/`out`-prefixed one is not stale and not duplicated: it
    // is kept, once, with its own bytes, and covers every name it lists.
    for var CP in C.Eff.Params do
    begin
      if not (McIsCompoundParamTag(CP.Name) and McParamTagCovers(CP.Name, P)) then Continue;
      var CompoundStandalone: Boolean:= False;
      for var SP in C.StandaloneParam.Params do
        if SameText(SP.Name, CP.Name) then
        begin
          CompoundStandalone:= True;
          Break;
        end;
      if not CompoundStandalone then Continue;
      ParamEmitted:= True;
      if not CompoundDone.Contains('|' + LowerCase(CP.Name) + '|') then
      begin
        CompoundDone:= CompoundDone + LowerCase(CP.Name) + '|';
        C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'param', '<param name="' + CP.Name + '">', CP.Desc, '</param>'));
      end;
    end;
    if not ParamEmitted then
    for var EP in C.Eff.Params do
      if SameText(EP.Name, P) then
      begin
        var IsStandaloneParam: Boolean:= False;
        for var SP in C.StandaloneParam.Params do
          if SameText(SP.Name, P) then
          begin
            IsStandaloneParam:= True;
            Break;
          end;
        if IsStandaloneParam then
        begin
          // v(PHASE A3): IS THIS MARKED BODY THE ENGINE'S OWN HARVEST, OR A
          // HUMAN'S EDIT INSIDE THE ENGINE'S TAG? Before A3 the question could
          // not arise -- nothing ever filled a <param>, so marked-with-content
          // could only be a human (Finding 1's taPreserveStripped rule). Now
          // the miner fills one, and taPreserveStripped applied to ITS OWN
          // output strips the marker on the second run: the block changes
          // every cycle (measured: cycle 2 removed four markers) and the
          // engine quietly hands ownership of its own text to the human.
          //
          // The question is answerable EXACTLY rather than by heuristic:
          // compare the marked body with what the miner produces from the
          // CURRENT source. Equal means the engine wrote it and the source
          // still says so -- regenerate, and the run is a fixed point. Not
          // equal means a human typed something else there, or the source
          // comment changed under a body someone has since adjusted; ruling
          // D-4 says leave that meaning alone, so it falls through to the
          // preserve arm exactly as before.
          var MinedNow: string:= Trim(McParamNoteFor(C, P));
          if (MinedNow <> '') and TDocMarkers.IsManagedDesc(EP.Desc)
             and SameText(Trim(TDocMarkers.StripMark(EP.Desc)), MinedNow) then
          begin
            C.Sb.AppendLine(McEmitEngineParam(C, P));
            ParamEmitted:= True;
            Break;
          end;
          // PHASE C B7: an UNMARKED empty tag falls through to be REGENERATED
          // rather than preserved verbatim. It carries nothing to protect (see
          // IsBlankBody), and regenerating re-marks it as the engine's, so a
          // description mined later can fill it. Marked-and-empty already fell
          // through; this only adds the unmarked case, which the preserve arms
          // below would otherwise freeze forever -- the property that kept
          // YADF's empty tags alive through every regeneration.
          if McIsBlankBody(EP.Desc) or McIsEngineTypeBody(EP.Desc) then
          begin
            C.Sb.AppendLine(McEmitEngineParam(C, P));
            ParamEmitted:= True;
            Break;
          end;
          case McClassifyParamAction(EP.Desc, True) of
            // RULING D-4, the meaning half: a body a human wrote is never
            // overwritten -- including one typed INSIDE the engine's own tag
            // without removing the marker (taPreserveStripped).
            taPreserveStripped:
              begin
                C.Sb.AppendLine(McEmitTagged(C, '<param name="' + P + '">', TDocMarkers.StripMark(EP.Desc), '</param>'));
                ParamEmitted:= True;
              end;
            taPreserveVerbatim:
            begin
              C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'param', '<param name="' + P + '">', EP.Desc, '</param>'));
              ParamEmitted:= True;
            end;
            taEngineOwned: ;  // engine-owned and empty: fall through and REGENERATE
          end;
        end;
        Break;
      end;
    // v(PHASE A3, ruling D-3), replacing "fresh/missing params never get a
    // skeleton": no hand-written tag exists for this signature parameter (no
    // match at all, a non-standalone match, or an engine-owned empty one), so
    // the STRUCTURE is (re)generated here. That is D-4's other half -- the
    // structure part is regenerated on every run, which is what makes a
    // renamed parameter's tag follow the signature instead of rotting.
    if not ParamEmitted then C.Sb.AppendLine(McEmitEngineParam(C, P));
  end;
end;

// Re-emits author params whose parameter no longer exists (150 DQ: split out of MergeComment; no logic change).
procedure McEmitVanishedParams(var C: TMergeCtx);
var
  P: string;
begin
  // stale hand-typed params: in the comment but not the signature -> flag, keep.
  // v(ADP3 T3b review round 3, STRUCTURAL 1): same standalone-presence
  // check as the loop above -- a nested-elsewhere <param> for a name that
  // does not even match a current signature parameter must not be flagged
  // as a "stale" leftover either (same fabrication risk, for a name with
  // no real sig-param counterpart at all).
  for var EP in C.Eff.Params do
  begin
    var StillThere: Boolean:= False;
    for P in C.ASigParams do
      if SameText(EP.Name, P) or (McIsCompoundParamTag(EP.Name) and McParamTagCovers(EP.Name, P)) then
      begin
        StillThere:= True;
        Break;
      end;
    var IsStandaloneParam: Boolean:= False;
    for var SP in C.StandaloneParam.Params do
      if SameText(SP.Name, EP.Name) then
      begin
        IsStandaloneParam:= True;
        Break;
      end;
    // E-DOC-ORPHAN-PARAM: the orphan keeps its own bytes (blanks inside the
    // tag); only the trailing marker is appended to its last line.
    if (not StillThere) and (not TDocMarkers.IsManagedDesc(EP.Desc)) and IsStandaloneParam then
      C.Sb.AppendLine(McEmitPreserved(C, StringReplace(C.Eff.RawBlock, ' <!-- drag-lint: param no longer exists -->', '', [rfReplaceAll]),
          C.LinePrefix, 'param', '<param name="' + EP.Name + '">', EP.Desc, '</param>')
        + ' <!-- drag-lint: param no longer exists -->');
  end;

end;

// Emits the returns tag (150 DQ: split out of MergeComment; no logic change).
procedure McEmitReturns(var C: TMergeCtx);
begin
  if C.AHasReturn then
  begin
    // PHASE C B7: the "deliberate blank slot" is no longer honoured. The user's
    // 2026-08-09 ruling is that an empty section is omitted, and a blank
    // <returns> is a blank tooltip like any other -- 2 of them in YADF, frozen
    // by exactly this preserve arm. A hand-written blank falls through to the
    // engine arm, which refills it from the mined cases or writes nothing.
    if C.ReturnsHandWritten and (not McIsBlankBody(C.BodyReturns)) then
      // hand-written, with content -- preserved verbatim; its mined cases (if
      // any) went into the 'Returns:' fact line above (IncludeReturns) instead
      // of disturbing this text.
      C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'returns', '<returns>', C.BodyReturns, '</returns>'))
    else
    begin
      // engine-owned (marked -- ALWAYS, regardless of post-marker content,
      // v(ADP3 T3 review round 2) -- or the legacy TODO self-heal) or no
      // tag at all: refill from the mined cases, or omit entirely when
      // there is nothing mined to say (v(ADP3 T3): a managed/empty
      // <returns> is never written).
      var RetLine: string:= McEmitEngineReturns(C, C.AFacts);
      if RetLine <> '' then C.Sb.AppendLine(RetLine);
    end;
  end;

end;

// Emits preserved and mined exception tags (150 DQ: split out of MergeComment; no logic change).
procedure McEmitExceptions(var C: TMergeCtx);
begin
  // <exception>: v(ADP3 T3b). Never engine-owned -- MergeComment has never
  // generated this tag, so, like <param> and <deprecated/>, there is
  // nothing to classify: every <exception> found is hand-written,
  // preserved verbatim (mirrors the <param> loop's shape above). TypeName
  // (the cref) and Desc are re-emitted EXACTLY as parsed, with NO
  // re-escaping: they were captured raw out of already-valid XML text (the
  // author's own source), so they are opaque strings to round-trip, not
  // fresh content to escape -- exactly like Desc in the <param> loop above
  // and SummaryRaw/AExisting.ReturnsText below. Escaping them again here
  // would double-escape any entity the author's text already carries
  // (e.g. a hand-written '&amp;' would become '&amp;amp;') and would not
  // be idempotent -- EscXml/EscXmlAttr are reserved in this function for
  // MINED content only (RenderFactsBlock/ObservedSuffix), never for a
  // verbatim hand-written passthrough. Multiple <exception> tags keep
  // their relative SOURCE order (Excs is populated in regex-match order
  // by the parser; the parser does not track cross-TYPE tag order, hence
  // this function's fixed emission order -- see its own header remarks).
  //
  // v(ADP3 T3b review round 2, Critical 1 -- SECOND bug, same class as
  // <deprecated>'s own fix just above): StandaloneExc.Exceptions is used
  // ONLY to determine WHICH cref values are genuinely standalone (not
  // nested inside example/deprecated/summary/etc.) -- its OWN Desc text
  // must NOT be re-emitted directly, because BuildStandaloneFor
  // ('exception') strips example/deprecated/since from the WHOLE raw
  // block, including from WITHIN this exception's own desc (reproduced:
  // "Added in <since>2.0</since> and still valid." mangled down to
  // "Added in  and still valid." before this fix). For each standalone
  // cref, look up the MATCHING entry in AExisting.Exceptions (the
  // ORIGINAL, entirely unstripped parse) by TypeName, and re-emit ITS
  // Desc -- unmangled, whatever it contains. (Two <exception> tags
  // sharing the identical cref is the one case this cannot disambiguate;
  // out of scope, same as the pre-existing "keeps only the first
  // <deprecated>/<since>" limitation.)
  //
  // OWNERSHIP (new, with the generated tags below): the engine now writes
  // <exception> too, so "every <exception> found is hand-written" -- true
  // when the paragraph above was written -- no longer is. The split mirrors
  // <param>'s exactly:
  //   * marked AND blank      -> the engine's own from a prior run. NOT
  //     preserved; it is regenerated below IF the body still raises that
  //     class, which is what makes a deleted `raise` delete its tag instead
  //     of freezing it forever.
  //   * marked AND non-blank  -> a human typed inside the engine's tag
  //     without removing the marker. Ruling D-4: their words stay, and the
  //     marker is dropped so the tag is hand-written from now on.
  //   * unmarked              -> hand-written, preserved verbatim, exactly
  //     as before.
  var PreservedCrefs: TArray<string>:= nil;
  for var StandaloneExcItem in C.StandaloneExc.Exceptions do
    for var OrigExc in C.Eff.Exceptions do
      if SameText(OrigExc.TypeName, StandaloneExcItem.TypeName) then
      begin
        { AUTO_EXC says the body is the engine's own mined raise message, so
          it is engine-owned REGARDLESS of being non-blank -- same contract as
          AUTO_TYPE for a typed <param>. Falling through to the preserve arm
          below would strip the marker and freeze the message, which is the
          exact breakage D-4's emptiness test causes once the engine writes
          prose of its own. Checked BEFORE the blank test because a mined
          message is never blank. }
        if TDocMarkers.IsManagedDesc(OrigExc.Desc) and StartsStr(AUTO_EXC, TrimLeft(OrigExc.Desc)) then Break;
        if TDocMarkers.IsManagedDesc(OrigExc.Desc) and McIsBlankBody(OrigExc.Desc) then Break;
        if TDocMarkers.IsManagedDesc(OrigExc.Desc) then
          C.Sb.AppendLine(McEmitTagged(C, '<exception cref="' + OrigExc.TypeName + '">', TDocMarkers.StripMark(OrigExc.Desc), '</exception>'))
        else
          C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'exception', '<exception cref="' + OrigExc.TypeName + '">', OrigExc.Desc, '</exception>'));
        PreservedCrefs:= PreservedCrefs + [OrigExc.TypeName];
        Break;
      end;

  // Generated structural tags for every mined raise class that no
  // hand-written tag already covers. A hand-written <exception> for a class
  // the body does not raise is left alone above -- the author may be
  // documenting a raise from a callee, which the miner cannot see.
  for var RaiseCls in C.AFacts.Raises do
  begin
    var Covered: Boolean:= False;
    for var PC in PreservedCrefs do
      if SameText(PC, RaiseCls) then
      begin
        Covered:= True;
        Break;
      end;
    if not Covered then
      C.Sb.AppendLine(McEmitEngineException(C, RaiseCls, McMinedRaiseMessage(C.AFacts, RaiseCls)));
  end;

end;

// Emits example, see/seealso and since tags (150 DQ: split out of MergeComment; no logic change).
procedure McEmitExampleSeeSince(var C: TMergeCtx);
begin
  // <example>: v(ADP3 T3b; review Minor 1 -- gated on HasExampleTag, not
  // ExampleText <> '', so a deliberate, empty <example></example> is
  // preserved rather than silently dropped -- consistent with <summary>'s
  // own HasSummaryTag gate, and required for the strip round-trip to be
  // byte-exact on that shape). Same reasoning as <exception> -- never
  // engine-owned, always hand-written when present, preserved verbatim
  // (no re-escaping, see above).
  //
  // v(ADP3 T3b review round 2, Critical 1 -- same "presence vs. content"
  // split as <deprecated>/<exception> above): StandaloneExample.
  // HasExampleTag decides WHETHER this is genuinely standalone; the TEXT
  // always comes from AExisting.ExampleText (the original, unmangled
  // parse), never from StandaloneExample.ExampleText, which could have a
  // legitimately-nested tag (e.g. a nested <exception>) stripped out from
  // within it by BuildStandaloneFor('example')'s own exception/deprecated/
  // since strip.
  // v(ADP3 T3h): BodyExample, the located standalone occurrence's own text
  // (still unstripped, for the reason just above).
  if C.StandaloneExample.HasExampleTag then
    C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'example', '<example>', C.BodyExample, '</example>'));

  // <seealso>/<since>: v(ADP3 T3b) -- UNLIKE exception/example/deprecated,
  // these two DO have an engine-generated counterpart: RenderFactsBlock
  // emits an opt-in auto '<seealso cref=.../>' per related symbol and an
  // opt-in auto '<since>date</since>' fact, both INSIDE the AUTO_BEGIN..
  // AUTO_END fence (see its own comment) when the caller opted in via
  // --seealso/--since. StandaloneSee's/StandaloneSince's own strip
  // (BuildStandaloneFor, above) removes the <remarks> element wholesale,
  // which is where the fence always lives, so an auto-generated line from
  // a PRIOR run is excluded the same way any other remarks-nested content
  // is (the Task 3b brief's own "Trap 1", confirmed empirically before
  // this fix).
  //
  // v(ADP3 T3b review, Critical 1 fix, second symptom): RxSee's own
  // '(?:see|seealso)' alternation means SeeAlso conflates a hand-written
  // bare '<see cref="X"/>' (an inline cross-reference) with '<seealso
  // cref="X"/>' (a separate, top-level "also see" entry) -- two DIFFERENT
  // DocInsight tags that render differently. Re-emitting every entry as
  // '<seealso ...>' would silently rewrite an author's '<see>' into a
  // '<seealso>' -- a destruction (the '<see>' is gone) AND a fabrication
  // (a '<seealso>' the author never wrote appears), both violating
  // "preserve verbatim, never fabricate". SeeAlsoIsInline (parallel to
  // SeeAlso, same index correspondence, set by the parser -- see
  // TParsedDoc's own field comment) records which spelling the author
  // actually used, so the ORIGINAL tag name is what gets re-emitted.
  //
  // v(ADP3 T3b review round 2, Minor): FAIL LOUDLY on a length mismatch
  // rather than silently defaulting every out-of-range entry to
  // '<seealso>' (a silent default is exactly how the very rewrite this
  // field exists to prevent could reappear unnoticed -- e.g. a future
  // producer that fills SeeAlso without ALSO filling SeeAlsoIsInline, such
  // as a rehydrate from SeeAlsoJsonRaw). Both current producers
  // (ParseXmlDoc, ParsePasDoc) always size them equal, so this can only
  // fire if a THIRD producer is added later without updating this
  // invariant -- exactly the case worth a loud, immediate failure over a
  // silently-wrong tag name.
  if Length(C.StandaloneSee.SeeAlso) <> Length(C.StandaloneSee.SeeAlsoIsInline) then
    raise EInvalidOpException.CreateFmt(
      'TDocRegions.MergeComment: SeeAlso/SeeAlsoIsInline length mismatch (%d vs %d) -- ' +
      'every TParsedDoc producer must size SeeAlsoIsInline to match SeeAlso.',
      [Length(C.StandaloneSee.SeeAlso), Length(C.StandaloneSee.SeeAlsoIsInline)]);
  for var SeeIx:= 0 to High(C.StandaloneSee.SeeAlso) do
  begin
    var SeeTag: string:= 'seealso';
    if C.StandaloneSee.SeeAlsoIsInline[SeeIx] then SeeTag:= 'see';
    C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, SeeTag,
      '<' + SeeTag + ' cref="' + C.StandaloneSee.SeeAlso[SeeIx] + '"/>', '', ''));
  end;
  // v(ADP3 T3b review round 3, NEW IMPORTANT): reads StandaloneSince.
  // HasSinceTag for PRESENCE (not the old SinceText <> '' content test,
  // and NOT StandaloneSince.SinceText for the actual text). The old
  // content-test gate was doubly wrong: (1) SinceText <> '' cannot tell
  // "no <since> at all" apart from a human's deliberate, empty
  // <since></since> -- the same presence-vs-content gap HasSummaryTag/
  // HasReturnsTag/HasExampleTag/HasRemarksTag already closed for their own
  // tags; (2) far worse, reading the CONTENT from StandaloneSince (built by
  // stripping <exception>/<example>/<deprecated>/<summary>/etc. from the
  // WHOLE block) silently deleted anything legitimately nested inside a
  // genuinely standalone <since>'s own body -- reproduced: '<since>1.0
  // <exception cref="EInSince">x</exception></since>' emitted only
  // '<since>1.0</since>', and '<since>2.0 <example>see the sample below
  // </example> onwards</since>' emitted '<since>2.0 onwards</since>' (the
  // nested tag's own text silently gone, not merely excluded from
  // double-counting). The WORST shape combined this with <deprecated>'s
  // OWN self-exclusion: '<since><deprecated>2.0-beta</deprecated></since>'
  // deleted the ENTIRE hand-written comment, because StandaloneSince
  // strips 'deprecated' (so SinceText became '', failing the old gate) AND
  // StandaloneDep strips 'since' (so Deprecated became False, failing
  // ITS gate) -- both tags vanished simultaneously, worse than round 1's
  // duplication and round 2's line-deletion defect, both of which at
  // least left something behind. AExisting.SinceText (the ORIGINAL,
  // entirely unstripped parse) is always the correct source for the text,
  // exactly like DeprecatedText/exception Desc/ExampleText above; only
  // presence/absence needed the filtered view.
  // v(ADP3 T3h): BodySince, the located standalone occurrence's own text. Note
  // this is also where register D11 stops being a loss: a SECOND <since> is now
  // a surplus occurrence, retracted by SplitResidualLines and carried through
  // verbatim below, instead of being accounted for and then never emitted.
  if C.StandaloneSince.HasSinceTag then
    C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'since', '<since>', C.BodySince, '</since>'));

end;

// Carries the residual (unrepresentable) lines through verbatim (150 DQ: split out of MergeComment; no logic change).
procedure McEmitResidual(var C: TMergeCtx);
begin
  // v(ADP3 T3f): the carried-through residual -- every line of the original
  // region this function could not fully account for, verbatim, in source
  // order, re-prefixed with LinePrefix -- the comment marker WITHOUT
  // APrefix's trailing space, so the INTERIOR indentation the scanner left
  // after the slashes survives byte-exact (see LinePrefix, above).
  // v(ADP3 T3g): APrefix now carries the declaration's own indentation, so
  // LinePrefix is that indentation plus the marker, not a bare marker; the
  // line therefore lands where its indented siblings do while everything the
  // scanner handed back is still reproduced character for character.
  //
  // Position: AFTER every modeled tag, BEFORE the <remarks> facts block.
  // The engine's own fixed emission order already reorders modeled tags
  // relative to the source, so "the author's original relative position"
  // is not on offer for anything here -- what IS load-bearing is that the
  // position be DERIVED (so it is the same on every run, hence a fixed
  // point) and that it not be FIRST. Emitting residual prose ahead of every
  // tag would put it before the first '<' in the region, where ParseXmlDoc's
  // untagged-prefix fallback would adopt it as the summary on the NEXT run
  // and re-emit it inside a <summary> the author never wrote -- a
  // fabrication AND a non-idempotent one. Keeping the facts block last also
  // preserves the convention every other shape in this codebase already
  // follows.
  C.LenBeforeResidual:= C.Sb.Length;
  // v(ADP3 T9): note whether the carried-through residual ALREADY contains a
  // <remarks> element of the author's. See ResidualCarriesRemarks' use below.
  C.ResidualCarriesRemarks:= False;
  for var ResidualLine in C.Residual do
  begin
    C.Sb.AppendLine(C.LinePrefix + ResidualLine);
    if not C.ResidualCarriesRemarks then
      C.ResidualCarriesRemarks:= ContainsText(ResidualLine, '<remarks');
  end;
  C.LenAfterResidual:= C.Sb.Length;

end;

{ 1.70 SMALLROWS (doc-drift fixpoint): the stored <summary> text the summary arm writes BACK, else ''.
  Mirrors the arms of the summary emitter above: a hand-written summary is kept; an engine-owned one
  is kept only as the D-4 ownership handover (no harvest left, authored words in a managed stub).
  An AUTO_SUM summary the harvest no longer yields -- e.g. demoted to remarks by DemoteForeignSummary
  -- is NOT written back, so it must not count as "already present": deduplicating against it dropped
  the demoted prose on pass 1 and pass 2 re-added it (ORM3 iLoggingServiceP.TMessageType). }
function McKeptStoredSummary(const C: TMergeCtx): string;
begin
  Result:= '';
  if (not C.StandaloneSummary.HasSummaryTag) or McIsBlankSummary(C.SummaryRaw) then Exit;
  if not McIsEngineOwnedRegardlessOfContent(C.SummaryRaw) then Exit(C.SummaryRaw);
  if (C.AFacts.HarvestedSummary = '') and TDocMarkers.IsManagedText(C.SummaryRaw)
     and (not TDocMarkers.IsEngineSummaryBody(C.SummaryRaw)) then
    Result:= C.SummaryRaw;
end;

// Computes the harvested / prose remarks inputs (150 DQ: split out of MergeComment; no logic change).
procedure McPrepareRemarks(var C: TMergeCtx);
begin
  // v(ADP3 T9): DO NOT FABRICATE A SECOND <remarks> BESIDE THE AUTHOR'S.
  //
  // The shape (fixtures/docp3/guards.pas, UnfencedRemarksTail):
  //   /// <remarks>Plain hand prose, no fence, no marker.</remarks> <value>tail value</value>
  // T3f carries that whole line through VERBATIM, because the author's prose
  // shares the line with an unmodeled <value> tail. Carrying it through also
  // removes it from AccountedRaw, so Eff parses no remarks and Prose is ''
  // (which is why the author's prose is correctly emitted exactly once).
  // The harvester then had HarvestedRemarks <> '' with nowhere to put it, so
  // the emitter below opened a <remarks> of its OWN -- and the region ended
  // up with two sibling <remarks> elements, which is not well-formed
  // DocInsight. run_doc_p3_guards' "no <remarks> was fabricated beside the
  // author's" check names exactly this.
  //
  // The rule applied here is T8's, not a new one: HAND-WRITTEN WINS.
  // Harvested prose is the fallback for a symbol whose author wrote none --
  // an author who HAS written <remarks> outranks it. Nothing is destroyed by
  // dropping it either: the harvest is derived from a source comment that is
  // still sitting in the file, so it is recomputed, not lost.
  //
  // NARROW ON PURPOSE -- gated on Facts = ''. When there ARE facts, the fence
  // genuinely needs a <remarks> container and suppressing it would drop real
  // engine output; that case keeps its own element and is covered by the
  // idempotency sweep's NON-DESTRUCTIVE checks. This gate only removes an
  // element whose ENTIRE contents would have been the harvested paragraph.
  C.HarvestedForEmit:= C.AFacts.HarvestedRemarks;
  if C.ResidualCarriesRemarks and (C.Facts = '') then
    C.HarvestedForEmit:= '';

  // remarks: keep hand prose (AExisting.Remarks) OUTSIDE the fence, then a fresh
  // managed block. Strip any old fenced block from the prose before re-emitting
  // so a second run does not nest blocks.
  // v(ADP3 T3b review round 3, STRUCTURAL 1): only reads AExisting.Remarks
  // when StandaloneRemarks.HasRemarksTag confirms a genuinely standalone
  // <remarks> exists -- a <remarks> nested inside e.g. <example>'s own
  // body (reproduced: '<example>ex <remarks>nested remarks</remarks> tail
  // </example>') used to become the engine's real remarks prose, with the
  // facts fence wrongly attaching to it. When not standalone, Prose stays
  // '' regardless of what AExisting.Remarks captured -- there is nothing
  // genuine to preserve from a fabricated match, so (unlike summary/
  // returns/since/param above) there is no unstripped content to read
  // instead; the whole point is that this text was never the author's
  // real remarks prose to begin with.
  // v(ADP3 T3h): BodyRemarks, the located standalone occurrence's own prose.
  // The gate alone was not enough: on the SECOND apply cycle the region holds
  // BOTH the nested <remarks> and the engine's own (folded in by
  // MergeAdjacentSameKind), so the gate correctly said "a standalone <remarks>
  // exists" while Eff.Remarks still returned the NESTED one's text -- and
  // 'nested remarks' was duplicated into the engine's prose slot, above the
  // fence, unmarked, where --strip left it forever.
  C.Prose:= '';
  if C.StandaloneRemarks.HasRemarksTag then
    C.Prose:= TDocBlockScanner.StripManagedBlock(C.BodyRemarks);
  C.NormProse:= StringReplace(Trim(C.Prose), #13#10, #10, [rfReplaceAll]);
  C.NormProse:= StringReplace(C.NormProse, #13, #10, [rfReplaceAll]);
  // v(ADP3 T7): DROP AUTO_MARK-carrying lines from the preserved-prose slot.
  // Harvested remarks live inside <remarks> ABOVE the fence, so
  // StripManagedBlock -- which removes the AUTO_BEGIN..AUTO_END fence and
  // nothing else -- leaves them behind and they arrive here looking exactly
  // like hand-written prose. Re-emitted as prose AND regenerated by
  // EmitHarvestedRemarks below, the harvested paragraph DOUBLED on every
  // apply cycle: measured, cycle 2 of DLT.Doc2.P3HarvestText carried the
  // paragraph twice.
  //
  // This is the same defect shape the comment above describes for nested
  // <remarks>, and it takes the same marker-keyed answer the rest of this
  // unit uses: marked means engine-owned, so it is regenerated, never
  // preserved. Ownership changes hands by REMOVING the marker (v(ADP3 T3)) --
  // a human who deletes it keeps the line as their own prose, and the
  // harvester will not put it back because MergeComment no longer recognises
  // it as its own.
  if C.NormProse <> '' then
  begin
    // The harvested block is a RUN, not a set of individually marked lines.
    // EmitHarvestedRemarks marks only its FIRST line (so the emitted prose is
    // not littered with one HTML comment per line), which means a per-line
    // marker test kept paragraphs 2..N -- they arrived here looking
    // hand-written, were re-emitted as prose AND regenerated below, and the
    // block grew by its own length on EVERY apply cycle. Measured on
    // fixtures/docp3/tagoccurrence.pas: a constant +1501 bytes per cycle,
    // never converging. The original T7 fix was verified only against
    // harvest_text.pas, whose harvest is a single line, so it could not
    // surface this.
    //
    // Truncating at the first marked line is what TDocStripper's rule 1b
    // already does (delete from the marked line to the next tag/fence), and
    // the two verbs MUST agree or apply and strip diverge again. It is safe
    // for the same reason rule 1b states: MergeComment emits preserved
    // hand-written prose ABOVE this block and never below it, so everything
    // from the marker onward is engine-written continuation.
    var Kept: TStringBuilder:= TStringBuilder.Create;
    try
      for var PL in C.NormProse.Split([#10]) do
      begin
        if Pos(AUTO_MARK, PL) > 0 then Break;
        if Kept.Length > 0 then Kept.Append(#10);
        Kept.Append(PL);
      end;
      C.NormProse:= Trim(Kept.ToString);
    finally
      Kept.Free;
    end;
    C.Prose:= C.NormProse; // keep the two views in step -- both branches below read them
  end;
  // v(PHASE A1, ruling D-1): ... and now drop any harvested line the reader
  // would otherwise see TWICE -- once as preserved hand prose (or in the
  // hand-written summary), once regenerated below. See
  // DropAlreadyPresentPhrases for why the truncate-at-first-marker rule above
  // cannot catch this: the duplicate copy is the one whose marker a human
  // removed to take ownership of it.
  //
  // Placed AFTER the truncation, deliberately: the two rules compose in one
  // direction only. Truncation removes the engine's own still-marked tail, and
  // this then compares what a human genuinely owns against what is about to be
  // regenerated. Reversed, it would compare against text the truncation was
  // going to delete anyway and drop harvested prose that had no duplicate.
  C.HarvestedForEmit:= DropAlreadyPresentPhrases(C.HarvestedForEmit,
                                               C.NormProse + #10 + McKeptStoredSummary(C));
end;

// Emits the remarks element (150 DQ: split out of MergeComment; no logic change).
procedure McEmitRemarks(var C: TMergeCtx);
begin
  // v(ADP3 T2 adjacent fix): a SINGLE-LINE hand-written remarks with NO
  // facts to add is re-emitted on ONE line -- '<remarks>prose</remarks>' --
  // exactly like EmitTagged already does for a single-line summary/param/
  // returns value, instead of the unconditional open-tag-alone / prose-
  // alone / close-tag-alone split below. Without this, merely touching a
  // comment that has an UNTOUCHED single-line <remarks> (e.g. adding a
  // managed <returns> tag elsewhere in the SAME comment) forces that
  // remarks tag to expand into three lines even though nothing about it
  // needed to change -- churn a marker-keyed `document --strip` can never
  // undo, since there is no marker distinguishing "the engine reformatted
  // this" from "a human genuinely wrote three lines" (see TDocStripper's
  // own marker-only ownership rule). Multi-line prose, or any Facts to
  // fence, still take the multi-line path below unchanged -- a fence
  // always needs its own lines.
  // v(ADP3 T7): ... and no harvested prose to place above a fence. The
  // one-line form has nowhere to put a second, marked paragraph, so harvested
  // remarks take the multi-line path below exactly as Facts already do.
  if (Trim(C.Prose) <> '') and (C.Facts = '') and (C.HarvestedForEmit = '') and (not C.NormProse.Contains(#10)) then
    C.Sb.AppendLine(McEmitPreserved(C, C.Eff.RawBlock, C.LinePrefix, 'remarks', '<remarks>', Trim(C.Prose), '</remarks>'))
  else if (Trim(C.Prose) <> '') or (C.Facts <> '') or (C.HarvestedForEmit <> '') then
  begin
    C.Sb.AppendLine(C.APrefix + '<remarks>');
    if Trim(C.Prose) <> '' then
    begin
      // Hand-written remarks prose may contain multiple lines (the parser joins
      // them with bare #10). Emit EACH line APrefix-prefixed so every output line
      // carries /// and the final CRLF join stays valid -- never one line with an
      // embedded bare LF.
      // v(2026-09-15, defect 3): the author's own lines when they exist and
      // say what NormProse says (VerbatimRemarksProseLines) -- their
      // indentation and blank lines are theirs to keep; the trimmed rebuild
      // only when the shape is one the helper declines.
      var RawProse: TArray<string>:= VerbatimRemarksProseLines(C.Eff.RawBlock, C.NormProse);
      if Length(RawProse) > 0 then
        for var RawLine in RawProse do
          C.Sb.AppendLine(C.LinePrefix + RawLine)
      else
        for var ProseLine in C.NormProse.Split([#10]) do
          if Trim(ProseLine) <> '' then
            C.Sb.AppendLine(C.APrefix + Trim(ProseLine));
    end;
    // v(ADP3 T7): after the preserved hand prose, before the fence.
    // v(ADP3 T9): HarvestedForEmit, not AFacts.HarvestedRemarks -- see the
    // "DO NOT FABRICATE A SECOND <remarks>" comment above.
    EmitHarvestedRemarks(C.Sb, C.APrefix, C.HarvestedForEmit);
    if C.Facts <> '' then
    begin
      C.Sb.AppendLine(C.APrefix + AUTO_BEGIN);
      C.Sb.AppendLine(C.Facts);
      C.Sb.AppendLine(C.APrefix + AUTO_END);
    end;
    C.Sb.AppendLine(C.APrefix + '</remarks>');
  end;
end;

class function TDocCommentMerger.MergeComment(const AExisting: TParsedDoc;
  const ASigParams: TArray<string>; const AFacts: TDocFacts;
  AHasReturn: Boolean; const APrefix: string; AComplexityMin: Integer;
  AExistingHasAnyTag: Boolean): string;
var
  C: TMergeCtx;
begin
  C:= Default(TMergeCtx);
  C.AExisting         := AExisting;
  C.ASigParams        := ASigParams;
  C.AFacts            := AFacts;
  C.AHasReturn        := AHasReturn;
  C.APrefix           := APrefix;
  C.AComplexityMin    := AComplexityMin;
  C.AExistingHasAnyTag:= AExistingHasAnyTag;
  C.Sb:= TStringBuilder.Create;
  try
    // v(ADP3 T3f): FIRST, split the region into the lines this function can
    // fully account for and the ones it cannot (SplitResidualLines -- see its
    // own remarks for the line-level-ownership rule and why splitting a MIXED
    // line by characters instead was rejected). Everything downstream then
    // reads Eff, the unstripped parse of the ACCOUNTED lines, in place of
    // AExisting.
    //
    // This does NOT disturb the presence/content split; it re-bases it. The
    // rule was, and remains: PRESENCE from a filtered view (BuildStandaloneFor,
    // which answers "is this tag genuinely standalone, or merely nested inside
    // another container"), CONTENT from the unstripped parse of the same text.
    // Eff IS that unstripped parse -- of the region the engine owns. Reading
    // content from AExisting instead, while gating presence off Eff, would
    // reintroduce the very class of bug this file has been fixing since round
    // 2: with two <since> tags, one on a residual line and one accounted,
    // AExisting.SinceText is the RESIDUAL one's text (RxSinceTag is a singular
    // .Match, first occurrence wins), so the emitter would write out the
    // residual tag's text at the <since> slot AND emit the residual line
    // carrying it verbatim -- a duplication, from exactly the sort of
    // mismatched pair of views that deleted whole comments before.
    //
    // INERT BY CONSTRUCTION when there is nothing residual: SplitResidualLines
    // returns False, Eff stays AExisting byte-for-byte (never a re-parse), and
    // every line below runs on precisely the value it ran on before this
    // change. Gated on AExistingHasAnyTag so the fresh path pays nothing, and
    // on dfXmlDoc because Eff is rebuilt with ParseXmlDoc specifically --
    // TDocCommentParser.Dispatch routes a malformed or tagless /// region to
    // ParseOneline/ParseLoose instead, and re-parsing one of those as XML
    // would change its meaning wholesale.
    // MALFORMED MANAGED FENCE -> LEAVE THE REGION ALONE, and say so explicitly.
    //
    // SplitResidualLines' own header already states the intent: "An AUTO_BEGIN
    // with no matching AUTO_END is ambiguous corruption: abort the whole
    // mechanism and leave the region exactly as it is." Its implementation is a
    // bare Exit, which returns False -- and False only means "I could not
    // classify the lines". The caller then merged ANYWAY, from a TParsedDoc that
    // cannot represent an unmodeled tag, so a hand-written <value> after the
    // broken fence was destroyed. Stated intent and code disagreed.
    //
    // Until now that block survived BY ACCIDENT: the engine happened to have
    // nothing to emit for those declarations, so no edit was produced. The moment
    // it had something to say (a <returns> type baseline), the accident stopped
    // holding and run_doc_p3_guards went red. Protection that depends on having
    // nothing to say is not protection.
    //
    // Returning '' lands on the behaviour that is already correct: BuildForSymbol
    // treats Merged='' as "nothing to say", and deletes the region ONLY when
    // RegionFullyEngineOwned agrees -- which fails closed on this exact shape.
    // So the region is left byte-identical and the action is daUnchanged. This
    // is the same fail-closed posture RegionFullyEngineOwned and StripRegion
    // already take, which SplitResidualLines' comment cites as precedent.
    if HasMalformedManagedFence(C.AExisting.RawBlock) then Exit('');
    // v210 DOCAPPLY: two hand-written <remarks> -- the emitter keeps one body,
    // so any rewrite deletes the other. Same fail-closed landing as above.
    if TDocRegions.CountAuthorRemarks(C.AExisting.RawBlock) > 1 then Exit('');

    McResolveEffective(C);
    McClassifyStandalone(C);
    McPrepareFacts(C);
    if not C.AExistingHasAnyTag then
    begin
      Result:= McFreshComment(C);
      Exit;
    end;
    McEmitSummary(C);
    McEmitDeprecated(C);
    McEmitParams(C);
    McEmitVanishedParams(C);
    McEmitReturns(C);
    McEmitExceptions(C);
    McEmitExampleSeeSince(C);
    McEmitResidual(C);
    McPrepareRemarks(C);
    McEmitRemarks(C);
    // v(ADP3 T3f): carried-through residual ALONE is not output. When the
    // engine modeled nothing and generated nothing, the only thing it could
    // write is a copy of lines that are already sitting in the file -- so it
    // writes NOTHING instead, reports Merged='' to BuildForSymbol, and the
    // region is left exactly as the author has it. That is strictly more
    // conservative than rewriting it (no reordering, no dropped engine-owned
    // empty tag, no delete+insert at all), and it keeps the Merged='' branch's
    // own RegionFullyEngineOwned guard reachable and exercised by the fixture
    // that covers it (unhandledtags.HasValueTag) instead of quietly bypassing
    // it. Identical to the pre-v(ADP3 T3f) expression whenever Residual is
    // empty: both conditions then reduce to "Sb is empty", which TrimRight
    // would have returned as '' anyway.
    Result:= if (C.LenBeforeResidual = 0) and (C.Sb.Length = C.LenAfterResidual) then '' else C.Sb.ToString.TrimRight([#13, #10]);
  finally
    C.Sb.Free;
  end;
end;

{ ---- TDocRegions: the facade (E-TDOCREGIONS-RFC, wave 147). The defaults stay on the
  interface declarations; every body forwards every argument unchanged. ---- }

class function TDocRegions.RenderFactsBlock(const AFacts: TDocFacts; const APrefix: string;
  AIncludeReturns: Boolean; AComplexityMin: Integer): string;
begin
  Result:= TDocFactsRenderer.RenderFactsBlock(AFacts, APrefix, AIncludeReturns, AComplexityMin);
end;

class function TDocRegions.FormatPhase2FactLines(const AFacts: TDocFacts; AComplexityMin: Integer;
  AHasOtherContent: Boolean): TArray<string>;
begin
  Result:= TDocFactsRenderer.FormatPhase2FactLines(AFacts, AComplexityMin, AHasOtherContent);
end;

class function TDocRegions.FormatUsedInLines(const AFacts: TDocFacts): TArray<string>;
begin
  Result:= TDocFactsRenderer.FormatUsedInLines(AFacts);
end;

class function TDocRegions.MergeComment(const AExisting: TParsedDoc;
  const ASigParams: TArray<string>; const AFacts: TDocFacts;
  AHasReturn: Boolean; const APrefix: string; AComplexityMin: Integer;
  AExistingHasAnyTag: Boolean): string;
begin
  Result:= TDocCommentMerger.MergeComment(AExisting, ASigParams, AFacts, AHasReturn, APrefix,
    AComplexityMin, AExistingHasAnyTag);
end;

class function TDocRegions.IsManagedText(const S: string): Boolean;
begin
  Result:= TDocMarkers.IsManagedText(S);
end;

class function TDocRegions.IsEngineOwnedTagText(const S: string): Boolean;
begin
  Result:= TDocMarkers.IsEngineOwnedTagText(S);
end;

class function TDocRegions.IsEngineSummaryBody(const S: string): Boolean;
begin
  Result:= TDocMarkers.IsEngineSummaryBody(S);
end;

class function TDocRegions.StripMark(const S: string): string;
begin
  Result:= TDocMarkers.StripMark(S);
end;

class function TDocRegions.IsManagedDesc(const S: string): Boolean;
begin
  Result:= TDocMarkers.IsManagedDesc(S);
end;

class function TDocRegions.StripForDisplay(const S: string): string;
begin
  Result:= TDocMarkers.StripForDisplay(S);
end;

end.
