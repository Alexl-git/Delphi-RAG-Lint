unit DRagLint.Doc.Drift;

interface

uses
  System.SysUtils, System.Classes, 
  System.Generics.Collections,
  DRagLint.Core.Model, DRagLint.Core.Interfaces,
  DRagLint.Doc.Facts; { TDocFactsRenderOptions -- Analyze's render contract }

const
  /// <summary>Substring common to every Auto-Document provenance marker
  /// (drag-lint:auto BEGIN / END / bare / param). Its presence means the
  /// surrounding doc region was written by us, not by a human.</summary>
  AUTO_TOKEN = 'drag-lint:auto';

type
  /// <summary>The kinds of DETERMINISTIC doc-vs-code drift the engine detects.
  /// Each is a structural mismatch between a DocInsight comment and the code it
  /// documents -- NO natural-language understanding, NO LLM. See TDocDrift for
  /// the per-kind detection rule and which kinds are Fixable.</summary>
  // Per-kind detection rule (deterministic; see TDocDrift.Analyze):
  //   ddParamRenamedOrRemoved - a documented <param> whose name is not a sig param
  //   ddParamMissing          - a sig param with no <param> tag (report-only as of
  //                             v(ADP3 T3) -- see that field's own comment below)
  //   ddParamVolatileMode     - a var/out param whose <param> desc reads input-only (bounded)
  //   ddReturnsButNoValue     - a <returns> on a procedure (no return value)
  //   ddValueButNoReturns     - a function with no <returns> (FIXABLE only when a
  //                             return case is minable -- v(ADP3 T3d); see that
  //                             signal's own call site below for D2/D3)
  //   ddConstructorNotMarked  - a constructor's doc never says 'constructor' (FIXABLE).
  //                             Replaces the old, UNSATISFIABLE demand for a
  //                             <returns> on a constructor -- see HasReturn's
  //                             comment in Analyze.
  //   ddReturnTypeChanged     - a <c>type</c> token in <returns> != the sig return type (bounded)
  //   ddExceptionNotRaised    - an <exception cref> not in the body's actual Raises
  //                             facts. Graded ONLY on a decl that HAS a body
  //                             (ImplStartLine > 0); an interface method has no
  //                             body to observe -- see the rule's own comment.
  //                             Satisfied too by a callee (3 hops), a bodyless
  //                             callee's own cref contract, or a re-raise in a
  //                             handler catching the class. FIXABLE only on an
  //                             engine-written (auto exc) tag.
  //   ddIdentifierGone       - a <c>/<paramref> code identifier no longer present (bounded)
  //   ddFactsBlockStale       - the managed facts block differs from a fresh render
  //                             (FIXABLE only when this index can VOUCH for what the
  //                             regeneration would delete -- see MakeFinding's call
  //                             site and TSharedFacts.RegenerationDropsUnvouchable)
  //   ddHarvestDrift          - a MARKED <summary> no longer matches the comment it
  //                             was harvested from: it will be refreshed, or removed
  //                             when the source comment is gone (FIXABLE -- v(ADP3 T9))
  //   ddParamNoDescription    - a <param> tag that is PRESENT but has an EMPTY body.
  //                             Reported under its OWN rule id at `hint` severity,
  //                             NOT as doc-drift -- nothing drifted, the description
  //                             was simply never written. User ruling 2026-08-07.
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Support.pas), [drag-lint]declaration (DRagLint.Doc.Drift.pas), [drag-lint]declaration (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.CLI.Support.DocDriftKindStr (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Doc.Drift.MakeFinding (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Lint.DocRules.DocDriftRuleId (DRagLint.Lint.DocRules.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocDriftKind = (
    ddParamRenamedOrRemoved,
    ddParamMissing,
    ddParamNoDescription,
    ddParamVolatileMode,
    ddReturnsButNoValue,
    ddValueButNoReturns,
    ddConstructorNotMarked,
    ddReturnTypeChanged,
    ddExceptionNotRaised,
    ddIdentifierGone,
    ddFactsBlockStale,
    ddHarvestDrift
  );

  /// <summary>One drift finding: its kind, a human-readable detail string, the
  /// Fixable flag (True for ddHarvestDrift, for ddFactsBlockStale EXCEPT where
  /// the repair would delete facts this index cannot see, and for the
  /// ddValueButNoReturns instances a fix can actually satisfy -- a mechanical,
  /// prose-free fix; v(ADP3 T3) update: ddParamMissing is report-only, see
  /// MakeFinding's own call site for why), and the doc/decl line it anchors
  /// to.</summary>
  /// <remarks>
  /// v(ADP3 T3d): Fixable is a PER-FINDING answer, not a per-kind
  /// constant. 2026-09-02 added the second instance: ddFactsBlockStale reports
  /// it False when the regeneration would drop stored facts whose unit this
  /// index does not hold -- a compile-closure project index can never see a
  /// test caller, so the repair would delete true information. It is NOT
  /// withheld on a `dl:shared` unit, where the writer already merges and
  /// preserves, nor merely because a list is capped. ddValueButNoReturns reports it True only when the engine can
  /// actually satisfy that instance (a return case is minable and no
  /// hand-written blank &lt;returns&gt; slot is in the way); the same kind on a
  /// function with nothing minable is report-only. Consumers must read this
  /// field, never infer fixability from Kind.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.CLI.DocVerbs.DocDriftDocument (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocDrift (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.Doc.Drift.MakeFinding (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/3 (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart.SkipCalleeFacts (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Lint.DocRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocDriftFinding = record
    Kind   : TDocDriftKind;
    Detail : string       ;
    Fixable: Boolean      ;
    Line   : Integer      ;
  end;

  /// <summary>Pure, deterministic doc-vs-code staleness diff. Given a symbol, its
  /// signature/body facts (from the index) and a parsed DocInsight comment,
  /// reports every STRUCTURAL mismatch as a TDocDriftFinding. No LLM, no
  /// NL-understanding: every signal is an exact/token-level comparison. The three
  /// bounded heuristics (ddParamVolatileMode, ddReturnTypeChanged,
  /// ddIdentifierGone) fire ONLY on high-confidence exact matches -- a false
  /// drift finding is worse than a missed one, so when the signal is ambiguous
  /// the engine stays silent.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.DocVerbs.DoDocDrift (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.ScanDocs (DRagLint.CLI.LintJobs.pas), [drag-lint]DRagLint.CLI.Support.AttachDocDriftLibrary (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas)</para>
  /// <para>Used in units: DRagLint.CLI.DocVerbs, DRagLint.CLI.LintJobs, DRagLint.CLI.Support, DRagLint.Lint.DocRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocDrift = class
  public
    /// <summary>Analyzes ADoc against ASym's live signature and body facts,
    /// returning all drift findings (empty when the doc is structurally current).
    /// Deterministic and side-effect-free: reads the index (via AStore, for the
    /// Raises facts and the fresh facts block) and, through the facts builder,
    /// the SOURCE FILE -- the harvestable comment above the declaration, which
    /// v(ADP3 T9)'s ddHarvestDrift compares the marked summary against -- but
    /// writes nothing.</summary>
    /// <param name="AStore">Open symbol store; not owned. Used for the exception
    /// Raises facts and the fresh facts-block render. Must not be nil.</param>
    /// <param name="ASym">The documented symbol (routine).</param>
    /// <param name="ADoc">The parsed DocInsight comment currently on the decl.</param>
    /// <param name="AOpts">The options the block under test was WRITTEN under.
    /// Drift compares a rebuild against the written text, so anything the two
    /// paths do not share is measured as drift -- see TDocFactsRenderOptions.</param>
    /// <returns>The drift findings, in a stable per-signal order.</returns>
    /// <remarks>
    /// EVERY render option MUST be the one the DOCUMENTER used. The
    /// staleness test regenerates the block and byte-compares, so any option the
    /// two paths do not share is measured as drift rather than drift being
    /// measured. All three known instances of that were real, shipped, and
    /// unclearable by any command:
    /// <para>&lt;seealso&gt; -- a checker regenerating without it while the writer
    /// emitted it produced 514 false 'managed facts block is out of date'
    /// findings on this repo, while `document --unit` on the same files reported
    /// "nothing to document".</para>
    /// <para>the caps -- `docs.max_return_cases` 6 in the manifest against the
    /// default 20 deadlocked every routine with more than 6 minable cases.</para>
    /// <para>the extra stores -- a block documented from two DBs reported as
    /// drifted by a checker that opened one.</para>
    /// That is what TDocFactsRenderOptions is for.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/3 (DRagLint.Doc.Drift.pas), DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart (DRagLint.Lint.DocRules.pas), DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.BareCalls.AlignBareLibraryCalls, DRagLint.Doc.Drift.CallbackArgumentRaises, DRagLint.Doc.Drift.CalleeRaisesType, DRagLint.Doc.Drift.CollapseAllWhitespace, DRagLint.Doc.Drift.DescReadsInputOnly, DRagLint.Doc.Drift.DocParamCovers, DRagLint.Doc.Drift.DocParamTagNames, DRagLint.Doc.Drift.EffectiveIndentWidth, DRagLint.Doc.Drift.EffectiveSignature (+57 more)</para>
    /// <para>Returns: Findings.ToArray</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Complexity: 81 (cyclomatic, outer body), 688 lines (full implementation)</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.BareCalls.AlignBareLibraryCalls"/>
    /// <seealso cref="DRagLint.Doc.Drift.CallbackArgumentRaises"/>
    /// <seealso cref="DRagLint.Doc.Drift.CalleeRaisesType"/>
    /// <seealso cref="DRagLint.Doc.Drift.CollapseAllWhitespace"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Analyze(const AStore: ISymbolStore; const ASym: TSymbol;
      const ADoc: TParsedDoc; const AOpts: TDocFactsRenderOptions): TArray<TDocDriftFinding>; overload;
    /// <summary>Analyze under the documented default render options.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <param name="ADoc"><!-- drag-lint:auto type -->const TParsedDoc</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TDocDriftFinding&gt; -- Observed:
    /// Analyze(AStore, ASym, ADoc, TDocFactsRenderOptions.Defaults).</returns>
    /// <remarks>
    /// For callers with no manifest-configured caps and a single store.
    /// A caller that HAS extra stores or non-default caps must use the overload
    /// above, or the rebuild will not match what the documenter wrote.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoDocDrift (DRagLint.CLI.DocVerbs.pas)</para>
    /// <para>Calls: DRagLint.Doc.Drift.TDocDrift.Analyze/4, DRagLint.Doc.Facts.TDocFactsRenderOptions.Defaults</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Pure</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.Analyze"/>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsRenderOptions.Defaults"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.EndRunMemo"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.FactsBuildTicks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Analyze(const AStore: ISymbolStore; const ASym: TSymbol;
      const ADoc: TParsedDoc): TArray<TDocDriftFinding>; overload;
    /// <summary>Ticks spent in TDocFactsBuilder.Build across every Analyze call
    /// so far, for the DRAGLINT_PROFILE doc-drift breakdown. Diagnostic only.</summary>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: GFactsBuildTicks.</returns>
    /// <remarks>
    /// Analyze regenerates the whole facts block per decl purely to
    /// compare it, so this separates "rebuilding the facts" from the drift
    /// comparisons themselves. Accumulated unconditionally -- two stopwatch
    /// reads per decl -- and read only when the profiler prints.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.Analyze"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.EndRunMemo"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.SetLibraryLocator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FactsBuildTicks: Int64;
    /// <summary>Tells the exception check how to reach the platform library index, so a
    /// documented exception raised inside an RTL callee is not reported as never raised.</summary>
    /// <param name="ALocator">Opens the library store; may return nil (no library, wrong
    /// schema). nil means no library is consulted, which leaves the finding standing.</param>
    /// <remarks>
    /// Called once per cref nothing else satisfied, never per declaration; the
    /// store it returns is released when that check ends, so no connection outlives the
    /// run. A process-wide setting: Analyze's callers are single-threaded.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Support.AttachDocDriftLibrary (DRagLint.CLI.Support.pas)</para>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.Analyze"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.BeginRunMemo"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.EndRunMemo"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.FactsBuildTicks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetLibraryLocator(const ALocator: TFunc<ISymbolStore>);
    /// <summary>Starts keeping what the raise walks behind ddExceptionNotRaised learn, for one sweep over many
    /// declarations (2.0 LINTSPEED), opens a use-directions run so the facts' 'Used in:' classifier is one per
    /// store, and a TSharedUnit run memo so each unit's dl:shared marker is read once (2.1 N27). The findings are
    /// the same with and without it.</summary>
    /// <remarks>Per thread; pair with EndRunMemo in a finally. Only while neither index nor sources change: a
    /// kept answer is not checked again. Analyze works without it, answering every question afresh.</remarks>
    class procedure BeginRunMemo; static;
    /// <summary>Drops what BeginRunMemo kept on this thread; does nothing without one.</summary>
    class procedure EndRunMemo; static;
  end;

implementation

uses
  System.StrUtils,
  DRagLint.Core.FileTime, { KeptSourceStampOf }
  DRagLint.Core.Encoding, System.Diagnostics, { TStopwatch -- FactsBuildTicks, see TDocDrift }
  System.IOUtils,
  System.Math, { Min -- ParamTagLine }
  System.RegularExpressions, { TRegEx -- ParamTagLine }
  System.JSON, { TJSONArray -- CalleeContractDeclares reads exceptions_json }
  { DRagLint.Doc.Facts moved to the INTERFACE uses -- TDocFactsRenderOptions is
    part of Analyze's signature now. It still supplies TDocFactsBuilder here. }
  DRagLint.Refactor.DocStub, DRagLint.Doc.Regions, // dl:unit DRagLint.Doc.Regions accepted -- AUTO_BEGIN/AUTO_END/AUTO_MARK are the managed-block fence TDocRegions writes and parses; every reader and writer of a block must share them (B-33 item 1)
  DRagLint.Doc.BareCalls,
  DRagLint.Doc.SharedFacts,
  DRagLint.Doc.SharedWiring,
  DRagLint.Parser.DocComments, { TDocCommentParser -- StaleEngineTags }
  DRagLint.Query.Callers, { 2.1 N27: Begin/EndUseDirectionsRun -- BeginRunMemo }
  DRagLint.Lint.SharedUnit, { 2.1 N27: TSharedUnit.Begin/EndRunMemo -- BeginRunMemo }
  DRagLint.Lint.ProjectChecks.Parse; { StripPasCommentsKeepLayout -- ReadDeclLine, as Facts.ReadDeclLine }

// ---------------------------------------------------------------------------
// Small deterministic helpers
// ---------------------------------------------------------------------------

// True when C can start a Pascal identifier: letter or underscore.
function IsIdentStart(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '_']) or IsNameCharOutsideAscii(C);
end;

// True when C can continue a Pascal identifier: letter, digit, or underscore.
function IsIdentPart(C: Char): Boolean;
begin
  Result:= IsIdentStart(C) or ((C >= '0') and (C <= '9'));
end;

// 2.4.0 FPFIX24-8 P1: names the first fact line that differs between the stored and the fresh block, as
// ` -- stale fact: <line>` (ASCII, at most 60 characters of it), or '' when the two hold the same lines
// (the drift is then only an ordering / windowing difference). A line of the STORED block that the fresh
// block lacks is preferred (what is stale), else the first fresh line the stored block lacks (what is missing).
function FirstStaleFactNote(const AStored, AFresh: string): string;
const
  MAX_FACT_CHARS = 60;
  function Core(const ALine: string): string;
  begin
    Result:= Trim(ALine).TrimLeft(['/']).Trim;
  end;
  function Lacking(const AFrom, AIn: string): string;
  var
    Line: string;
  begin
    Result:= '';
    for Line in AFrom.Split([#10]) do
      if (Core(Line) <> '') and (not Core(Line).StartsWith('<')) and
         (not AIn.Contains(Core(Line))) then
        Exit(Core(Line));
  end;
var
  Fact: string;
  Ch  : Char;
  Safe: string;
begin
  Fact:= Lacking(AStored, AFresh);
  if Fact = '' then Fact:= Lacking(AFresh, AStored);
  if Fact = '' then Exit('');
  Safe:= '';
  for Ch in Fact do
    Safe:= Safe + (if (Ch >= ' ') and (Ch <= '~') then Ch else '?');  // dl:ok concat-in-loop@96e5 -- REVIEWED 2026-12-23 INTFP24: one stale-fact string per finding, a few dozen chars before the MAX_FACT_CHARS cut
  if Length(Safe) > MAX_FACT_CHARS then Safe:= Copy(Safe, 1, MAX_FACT_CHARS) + '...';
  Result:= ' -- stale fact: ' + Safe;
end;

// 1.61 DOCDRIFT: lower-cases every parenthesised source FILE NAME in a facts
// block -- `(Foo.PAS)` -> `(foo.pas)` -- and nothing else, so a file-name case
// flip between index runs is not drift while a changed routine or unit name
// still is. Only a '(...)' holding no nested '(' and ending in a Delphi source
// extension is touched; '(+3 more)' and the ' ?' confidence mark are not.
function FoldFileNameCase(const ABlock: string): string;
const
  SOURCE_EXTS: array[0..4] of string = ('.pas', '.dpr', '.dpk', '.inc', '.dfm');
var
  OpenAt, CloseAt: Integer;
  Inner          : string;
begin
  Result:= ABlock;
  OpenAt:= Pos('(', Result);
  while OpenAt > 0 do
  begin
    CloseAt:= PosEx(')', Result, OpenAt + 1);
    if CloseAt = 0 then Break;
    Inner:= Copy(Result, OpenAt + 1, CloseAt - OpenAt - 1);
    if (not Inner.Contains('(')) and MatchText(ExtractFileExt(Inner), SOURCE_EXTS) then
      Result:= Copy(Result, 1, OpenAt) + LowerCase(Inner) + Copy(Result, CloseAt, MaxInt);
    OpenAt:= PosEx('(', Result, OpenAt + 1);
  end;
end;

// Collapses every run of whitespace (spaces, tabs, CR, LF) to a single space and
// trims the ends. Used to compare the current managed-block body against a fresh
// render APPLES-TO-APPLES: the doc parser flattens the stored remarks (newlines
// -> spaces via CollapseWhitespace) while RenderFactsBlock emits multi-line text,
// so a raw compare would always differ; normalizing both sides neutralizes that.
function CollapseAllWhitespace(const S: string): string;
var
  Sb  : TStringBuilder;
  I   : Integer       ;
  Prev: Boolean       ; // previous emitted char was a space
begin
  Sb:= TStringBuilder.Create;
  try
    Prev:= False;
    for I:= 1 to Length(S) do
      if CharInSet(S[I], [' ', #9, #13, #10]) then
      begin
        if not Prev then
        begin
          Sb.Append(' ');
          Prev:= True;
        end;
      end
      else
      begin
        Sb.Append(S[I]);
        Prev:= False;
      end;
    Result:= Trim(Sb.ToString);
  finally
    Sb.Free;
  end;
end;

// Extracts the managed facts-block BODY from a (post-parser) remarks string: the
// text strictly BETWEEN the AUTO_BEGIN and AUTO_END sentinels. '' when the block
// is absent or malformed (BEGIN with no following END).
function ExtractManagedBlockBody(const ARemarks: string; const ABegin, AEnd: string): string;
var
  B, E: Integer;
begin
  Result:= '';
  B:= Pos(ABegin, ARemarks);
  if B = 0 then Exit;
  B:= B + Length(ABegin);
  E:= PosEx(AEnd, ARemarks, B);
  if E = 0 then Exit;
  Result:= Copy(ARemarks, B, E - B);
end;

const
  DOC_LINE_SLASHES = '///';

// v(1.20.5, Review Focus 1): True when a PHYSICAL line inside the managed fence
// of ARawBlock is wider than DOC_FACT_MAX_COLS. Such a line was written by
// 1.20.4 or earlier, before the renderer broke long fact lines, and it may not
// compile (F2069). The content compare cannot see it -- BlockDrifted collapses
// whitespace, so the one long line and the wrapped render read as equal -- and
// the unit would stay uncompilable forever; so the WIDTH is drift on its own,
// fail-safe toward drift like the rest of this check.
//
// ARawBlock reaches this point with each line's '///' and indentation already
// stripped (the doc scanner keeps what follows the slashes, leading blank
// included), so the physical width is rebuilt as AIndent + '///' + the raw
// line, AIndent being the width of the declaration LINE's leading whitespace --
// the prefix the renderer writes a managed block with (Facts.EffectiveDocIndent:
// the declaration's indent, or a deeper block's own indent when it sits directly
// on its declaration -- v(1.20.6 T5)).
// NOT the symbol's column: `type TC = class end;` has its name at column 6 and
// an indent of 0, and measuring at the column made a wrapped line of 996..1000
// read as drift that no rewrite could clear.
//
// A single blank-free token longer than the budget cannot be wrapped, so a line
// holding one would stay drift after every rewrite; rendered entries always
// contain a blank ("name (file.pas)"), so this is theoretical.
function StoredFactLineTooLong(const ARawBlock: string; AIndent: Integer): Boolean;
var
  S      : string;
  InFence: Boolean;
begin
  Result := False;
  InFence:= False;
  for S in ARawBlock.Split([#10]) do
    if S.Contains(AUTO_BEGIN) then InFence:= True
    else if S.Contains(AUTO_END) then InFence:= False
    else if InFence
      and (AIndent + Length(DOC_LINE_SLASHES) + Length(S.TrimRight([#13])) > DOC_FACT_MAX_COLS) then
      Exit(True);
end;

// Builds one drift finding.
function MakeFinding(AKind: TDocDriftKind; const ADetail: string;
  AFixable: Boolean; ALine: Integer): TDocDriftFinding;
begin
  Result.Kind   := AKind;
  Result.Detail := ADetail;
  Result.Fixable:= AFixable;
  Result.Line   := ALine;
end;

function FileLinesCached(const AFilePath: string): TArray<string>; forward;

// Reads the 1-based ALine of AFilePath, UNTRIMMED. '' on any error (missing
// file, out-of-range line).
function ReadDeclLineRaw(const AFilePath: string; ALine: Integer): string;
begin
  Result:= '';
  if ALine <= 0 then Exit;
  var Lines: TArray<string>:= FileLinesCached(AFilePath);
  if ALine <= Length(Lines) then Result:= Lines[ALine - 1];
end;

// ReadDeclLineRaw with its comments blanked, trimmed. Comments go for the reason
// Facts.ReadDeclLine strips them (see its header): this line is EffectiveSignature's
// fallback for a parameterless routine, and ParseReturnType reads "text after the last
// ':'" as a return type -- so a parameterless procedure carrying a review marker (the
// one `allow` writes on the declaration line since H2; its `dl`-colon-`ok` prefix
// holds a colon) read as a function returning the marker text and drew a false
// "no <returns> tag" finding. Same scrubber as Facts.
// Pinned by DLTester DLT.D2b2.DocDriftProcedureMarker.
// 152b: also skips leading attribute groups / attribute-only lines (DLTester DLT.D2b2.DocDriftAttrAndOrphan152b).
function ReadDeclLine(const AFilePath: string; ALine: Integer): string;
const
  MAX_ATTR_LINES = 8; // attribute-only lines skipped above the heading
var
  I, L: Integer;
  S: string;
begin
  Result:= '';
  for I:= 0 to MAX_ATTR_LINES - 1 do
  begin
    S:= Trim(StripPasCommentsKeepLayout(ReadDeclLineRaw(AFilePath, ALine + I)));
    // An attribute group `[Test] [Ignore('text')]` sits on the symbol's first line
    // (the index start line includes it): its argument is not a parameter. Drop
    // every leading `[...]` group, quote- and nesting-aware.
    while (S <> '') and (S[1] = '[') do
    begin
      L:= SkipDeclAttributeGroup(S);  { Doc.Facts: one rule for both readers }
      if L = 0 then Exit; // unbalanced (multi-line attribute): nothing reliable to read
      S:= Trim(Copy(S, L + 1, MaxInt));
    end;
    if S <> '' then Exit(S);
  end;
end;

// v(1.20.6 T5): the lines of AFilePath, for the indent decision. Drift asks once
// per documented symbol, all within one file at a time, so ONE entry is cached
// per thread. The key is path + size + last-write time, re-checked on every
// call (a stat, not a read): a file edited between runs -- or by a document
// --apply earlier in the same process -- misses and is re-read, so the cache
// cannot serve a stale answer and needs no explicit invalidation. Unreadable
// answers nil (and is not cached), and the caller reads that as width 0.
threadvar
  GLinesPath : string;  // dl:ok threadvar-managed@a2ab -- v167 LOOPZERO-DL: bounded per-thread line cache keyed by path+size+stamp (one file per thread); see the comment above the threadvar block
  GLinesSize : Int64;
  GLinesStamp: UInt64;
  GLines     : TArray<string>;  // dl:ok threadvar-managed@8f3d -- v167 LOOPZERO-DL: bounded per-thread line cache keyed by path+size+stamp (one file per thread); see the comment above the threadvar block

function FileLinesCached(const AFilePath: string): TArray<string>;
begin
  Result:= nil;
  if AFilePath = '' then Exit;
  var Stamp: TSourceStamp:= KeptSourceStampOf(AFilePath);
  if not Stamp.Valid then Exit;
  try
    if (GLines = nil) or (GLinesPath <> AFilePath) or (GLinesSize <> Stamp.Size) or (GLinesStamp <> Stamp.Written) then
    begin
      GLines     := ReadSourceFileLines(AFilePath);
      GLinesPath := AFilePath;
      GLinesSize := Stamp.Size;
      GLinesStamp:= Stamp.Written;
    end;
    Result:= GLines;
  except  // fail safe by design: a locked, missing or undecodable file has no indent to measure and answers width 0, exactly as the pre-1.20.6 ReadDeclLineRaw swallowed every read error. Drift must never crash on a file it cannot read
    on Exception do
    begin
      GLines:= nil;
      Result:= nil;
    end;
  end;
end;

// v(1.20.6 T5): the width of the indent the renderer builds every /// line of
// the block from -- Facts.EffectiveDocIndent, the one decision the writer
// (Document.BuildForSymbol) shares. An unreadable file answers 0.
function EffectiveIndentWidth(const AFilePath: string; ADeclLine, ADocStart, ADocEnd: Integer): Integer;
begin
  Result:= 0;
  if ADeclLine <= 0 then Exit;
  Result:= Length(EffectiveDocIndent(FileLinesCached(AFilePath), ADeclLine, ADocStart, ADocEnd));
end;
// Returns the effective signature text for ASym: the indexed Signature, or a
// source-line read at the declaration when the index did not capture it (the
// same fallback DocStub / Documenter use).
function EffectiveSignature(const AStore: ISymbolStore; const ASym: TSymbol): string;
begin
  Result:= Trim(ASym.Signature);
  if Result = '' then
    Result:= ReadDeclLine(AStore.GetFilePath(ASym.FileId), ASym.StartLine);
end;

// Parses the return type from a signature: the text after the LAST ':' that is
// outside the parameter parentheses. '' when none (a procedure). Mirrors the
// private ParseReturnType in DRagLint.Doc.Facts (kept local so this unit does
// not depend on that unit's internals).
function ParseReturnType(const ASig: string): string;
var CloseP, Colon: Integer;
begin
  Result:= '';
  CloseP:= ASig.LastDelimiter(')');
  Colon := ASig.LastDelimiter(':');
  if (Colon > CloseP) and (Colon >= 0) then
    Result:= Trim(Copy(ASig, Colon + 2, MaxInt)).TrimRight([';']);
end;

// Splits a param-list string into its ';'-separated GROUPS, each Trimmed and
// non-empty. A group is e.g. 'const A, B: string' or 'var Buf: TBytes'. Used for
// per-group volatile-mode (var/out) detection, which ParseParamNames discards.
function SplitParamGroups(const AParamList: string): TArray<string>;
var
  Raw : TArray<string>;
  Acc : TStringList    ;
  G   : string         ;
begin
  if Trim(AParamList) = '' then Exit(nil);
  Raw:= AParamList.Split([';']);
  Acc:= TStringList.Create;
  try
    for G in Raw do
      if Trim(G) <> '' then Acc.Add(Trim(G));
    Result:= Acc.ToStringArray;
  finally
    Acc.Free;
  end;
end;

// True when the ';'-group AGroup is a var/out (volatile) parameter group -- it
// begins with a whole-word 'var' or 'out' qualifier. 'const'/'in'/plain groups
// are NOT volatile.
function GroupIsVolatile(const AGroup: string): Boolean;
var L: string;
begin
  L:= LowerCase(Trim(AGroup));
  Result:= L.StartsWith('var ') or L.StartsWith('out ');
end;

// Bare param names declared in ONE ';'-group (handles 'A, B: T' grouping and a
// leading const/var/out/in/array-of qualifier). Reuses ParseParamNames, which
// already strips those qualifiers, by feeding it the single group.
function GroupParamNames(const AGroup: string): TArray<string>;
begin
  Result:= ParseParamNames(AGroup);
end;

// Case-insensitive membership of AName in ANames.
function NameInArray(const AName: string; const ANames: TArray<string>): Boolean;
var N: string;
begin
  for N in ANames do
    if SameText(N, AName) then Exit(True);
  Result:= False;
end;

// v1.51.1 R7: the names ONE <param name="..."> tag covers. A tag may group the
// way the signature does (`S, WordDelims`) and may carry a var/const/out/in
// qualifier (`var Pos`): each comma-separated part is one name, qualifier dropped.
function DocParamTagNames(const ATagName: string): TArray<string>;
var
  Parts: TArray<string>;
  Acc  : TList<string> ;
  P, W : string        ;
  I    : Integer       ;
begin
  Acc:= TList<string>.Create;
  try
    Parts:= ATagName.Split([',']);
    for P in Parts do
    begin
      W:= Trim(P);
      I:= Pos(' ', W);
      if (I > 0) and MatchText(Copy(W, 1, I - 1), ['var', 'const', 'out', 'in']) then W:= Trim(Copy(W, I + 1, MaxInt));
      if W <> '' then Acc.Add(W);
    end;
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

// True when ANY name covered by a <param> tag named ATagName is AName.
function DocParamCovers(const ATagName, AName: string): Boolean;
var N: string;
begin
  for N in DocParamTagNames(ATagName) do
    if SameText(N, AName) then Exit(True);
  Result:= False;
end;
// BOUNDED heuristic support: True when ADesc reads as INPUT-ONLY -- the FIRST
// word is exactly 'input' or 'in' (whole word, case-insensitive) AND no later
// whole word marks an output direction ('out', 'output', 'returns', 'returned',
// 'replaced', 'replaces', 'receives', 'updated', 'owns', 'filled').
// v1.20.3: a two-way description ("IN: the current nodes. OUT (only when ...):
// the replacement ...") was reported as input-only because only the first word
// was read (converter INBOX 2026-09-29). Whole words only, so 'without' or
// 'layout' is not a marker. Guard: tests\autodoc\DLTester DLT.Doc1.DriftInputOnly.
function DescReadsInputOnly(const ADesc: string): Boolean;
const
  OUTPUT_MARKERS: array[0..9] of string = ('out', 'output', 'returns', 'returned',
    'replaced', 'replaces', 'receives', 'updated', 'owns', 'filled');
var
  S    : string ;
  I, J : Integer;
  First: string ;
begin
  Result:= False;
  S:= Trim(ADesc);
  if S = '' then Exit;
  // Take the first whitespace/punctuation-delimited word.
  I:= 1;
  while (I <= Length(S)) and not IsIdentStart(S[I]) do Inc(I);
  if I > Length(S) then Exit;
  J:= I;
  while (J <= Length(S)) and IsIdentPart(S[J]) do Inc(J);
  First:= Copy(S, I, J - I);
  if not (SameText(First, 'input') or SameText(First, 'in')) then Exit;
  // Any later whole word that names an output direction makes it two-way.
  I:= J;
  while I <= Length(S) do
  begin
    while (I <= Length(S)) and not IsIdentStart(S[I]) do Inc(I);
    J:= I;
    while (J <= Length(S)) and IsIdentPart(S[J]) do Inc(J);
    if (J > I) and MatchText(Copy(S, I, J - I), OUTPUT_MARKERS) then Exit;
    I:= J + 1;
  end;
  Result:= True;
end;

// BOUNDED heuristic support: extracts EXACT type tokens explicitly named in a
// <returns> description via the <c>Token</c> markup ONLY. Prose that does not
// wrap a token in <c>...</c> yields nothing, so the return-type check never
// guesses a type from free text. Each captured token is a bare identifier
// (letters/digits/underscore/dot for a qualified type).
function ExtractCTokens(const AText: string): TArray<string>;
var
  Acc  : TStringList;
  I, N : Integer    ;
  OpenT: Integer    ;
  CloseT: Integer   ;
  Tok  : string     ;
  Valid: Boolean    ;
  K    : Integer    ;
begin
  Acc:= TStringList.Create;
  try
    I:= 1;
    N:= Length(AText);
    while I <= N do
    begin
      // Find the next '<c>' (case-insensitive) open tag.
      OpenT:= PosEx('<c>', LowerCase(AText), I);
      if OpenT = 0 then Break;
      CloseT:= PosEx('</c>', LowerCase(AText), OpenT + 3);
      if CloseT = 0 then Break;
      Tok:= Trim(Copy(AText, OpenT + 3, CloseT - (OpenT + 3)));
      // Accept only a clean identifier (optionally dotted). Reject anything with
      // whitespace or non-identifier chars -- those are not a type token.
      Valid:= (Tok <> '') and (IsIdentStart(Tok[1]));
      if Valid then
        for K:= 2 to Length(Tok) do
          if not (IsIdentPart(Tok[K]) or (Tok[K] = '.')) then
          begin
            Valid:= False;
            Break;
          end;
      if Valid then Acc.Add(Tok);
      I:= CloseT + 4;
    end;
    Result:= Acc.ToStringArray;
  finally
    Acc.Free;
  end;
end;

// BOUNDED heuristic support: extracts identifiers explicitly marked as CODE in
// the summary/remarks prose -- either <c>Ident</c> or <paramref name="Ident"/>.
// These are the ONLY forms the ddIdentifierGone check inspects: an author who
// wrapped a word in code markup asserted it is a code identifier, so a
// deterministic exact match to a removed name is high-confidence. Ordinary prose
// words (no markup) are never considered, so the check cannot false-positive on
// natural language.
function ExtractCodeIdents(const AText: string): TArray<string>;
var
  Acc   : TStringList;
  LowerT: string     ;
  I, N  : Integer    ;
  OpenT : Integer    ;
  CloseT: Integer    ;
  QOpen : Integer    ;
  QClose: Integer    ;
  Tok   : string     ;

  procedure AddIfIdent(const S: string);
  var K: Integer; V: Boolean;
  begin
    if (S = '') or (not IsIdentStart(S[1])) then Exit;
    V:= True;
    for K:= 2 to Length(S) do
      if not IsIdentPart(S[K]) then
      begin
        V:= False;
        Break;
      end;
    if V then Acc.Add(S);
  end;

begin
  Acc:= TStringList.Create;
  try
    LowerT:= LowerCase(AText);
    N:= Length(AText);
    // <c>Ident</c>
    I:= 1;
    while I <= N do
    begin
      OpenT:= PosEx('<c>', LowerT, I);
      if OpenT = 0 then Break;
      CloseT:= PosEx('</c>', LowerT, OpenT + 3);
      if CloseT = 0 then Break;
      Tok:= Trim(Copy(AText, OpenT + 3, CloseT - (OpenT + 3)));
      AddIfIdent(Tok);
      I:= CloseT + 4;
    end;
    // <paramref name="Ident"/>
    I:= 1;
    while I <= N do
    begin
      OpenT:= PosEx('<paramref', LowerT, I);
      if OpenT = 0 then Break;
      QOpen:= PosEx('name="', LowerT, OpenT);
      if QOpen = 0 then Break;
      QOpen := QOpen + 6;
      QClose:= PosEx('"', AText, QOpen);
      if QClose = 0 then Break;
      Tok:= Trim(Copy(AText, QOpen, QClose - QOpen));
      AddIfIdent(Tok);
      I:= QClose + 1;
    end;
    Result:= Acc.ToStringArray;
  finally
    Acc.Free;
  end;
end;

// ---------------------------------------------------------------------------
// TDocDrift
// ---------------------------------------------------------------------------

{ See FactsBuildTicks. Accumulated across the whole process; the profiler is the
  only reader. }
var
  GFactsBuildTicks: Int64 = 0;

class function TDocDrift.FactsBuildTicks: Int64;
begin
  Result:= GFactsBuildTicks;
end;

{ ---------------------------------------------------------------------------
  Transitive <exception cref> support (INBOX-exception-cref-transitive-raise).

  ddExceptionNotRaised graded a declaration against its OWN body, so a routine
  whose body is a one-line delegation was reported as drift for documenting the
  exception its callee raises. FormsMap.pas:76 -- the singular GenerateFormsCsv
  overload -- was the worked example, and this shape accounted for 3 of the 6
  findings that survived a converged autodoc.

  THREE hops (H2, 2026-10-25; it was one). One hop was "deliberate" on the
  theory that deeper raises would hide findings genuinely about this
  declaration -- but a raise that escapes a callee two or three calls down DOES
  escape this routine, so its <exception cref> is a true statement, and the
  2026-10-25 lint sweep found such crefs reported as drift. The walk is bounded
  (CREF_RAISE_MAX_HOPS hops, CREF_RAISE_MAX_VISITS symbols) and cycle-safe
  (visited set); a raise beyond the bound still reports, which
  run_doc_exception_transitive.ps1 CONTROL-4 pins. The WRITER (`document`,
  TDocFactsBuilder.MineCalleeRaises) still mines ONE hop: the checker may accept
  a deeper cref a human wrote, it never demands one, so the two cannot loop.

  The tempting cheap fix -- skip the check when the body raises nothing but
  calls something -- is WRONG and must not be reinstated: "calls something,
  raises nothing itself" describes most routines, so it would stop grading the
  tag almost everywhere. tests\autodoc\run_doc_exception_transitive.ps1
  CONTROL-1 fails if anyone tries it.

  FAIL-SAFE IN ONE DIRECTION ONLY: suppression requires a POSITIVELY mined
  raise in a resolved callee (or, C9 below, in a library body the library index
  holds). An unresolved edge (TargetSymbolId = 0, i.e. RTL or cross-DB) the library
  cannot answer, a missing symbol, or a bodyless callee all leave the finding
  exactly as it was -- unless that bodyless callee's own <exception cref>
  contract names the class (E17, CalleeContractDeclares). Absence of
  information never silences the rule. The other exception is positive by contract: the shared miner's known OS-error raiser
  table (RaiseLastOSError / RaiseLastWin32Error / Win32Check / CheckOSError ->
  EOSError, owner ruling D2 2026-10-25), so writer and checker still agree.
  --------------------------------------------------------------------------- }
const
  { How deep a raise may sit below the documented routine and still satisfy its
    <exception cref>: 1 = a direct callee raises it. }
  CREF_RAISE_MAX_HOPS   = 3;
  { Symbols the walk may queue before it gives up and lets the finding stand --
    a fan-out cap, so one cref on a hub routine cannot walk the whole graph. }
  CREF_RAISE_MAX_VISITS = 256;

{ The writer must never mine deeper than this checker accepts, or `document` writes
  crefs doc-drift then reports (the ping-pong EXCEPTION_VIA_DEPTH's remarks describe). }
{$IF EXCEPTION_VIA_DEPTH > CREF_RAISE_MAX_HOPS}
  {$MESSAGE ERROR 'EXCEPTION_VIA_DEPTH (writer) exceeds CREF_RAISE_MAX_HOPS (doc-drift checker).'}
{$IFEND}

{ 2.0 LINTSPEED: what the raise walks below learned, kept for one doc-drift run (TDocDrift.BeginRunMemo ..
  EndRunMemo). What a routine raises, or which classes its contract names, does not depend on the declaration
  being graded, yet every <exception cref> its own body does not satisfy walked up to three hops of callees --
  and, into the library, their bodies and overrides -- from scratch: half of doc-drift on this project.
  The index and the sources do not change during a run, so a kept answer is the answer a new walk gives.
  An answer also carries the source files it was read from and replays them, because the caller drops a
  finding whose facts came from a changed file (SourceFilesRead). Without a run memo every question is
  answered afresh, as before. }
type
  TKeptAnswer = record
    Yes  : Boolean       ;
    Names: TArray<string>;
    Reads: TArray<string>; { set by Kept }
  end;

  TRaiseMemo = class
  public
    Stores : TList<ISymbolStore>                     ; { keeps them alive; the position is their key part }
    Answers: TDictionary<string, TKeptAnswer>        ;
    Symbols: TDictionary<string, TSymbol>            ;
    Edges  : TDictionary<string, TArray<TCallEdge>>  ;
    Calls  : TDictionary<string, TArray<TReference>> ;
    Overrides: TDictionary<string, TArray<TSymbol>>  ; { 2.1 N27: LibraryOverrideCandidates }
    constructor Create;
    destructor Destroy; override;
    function Key(const AStore: ISymbolStore; AId: Int64): string;
  end;

threadvar
  GRaiseMemo: TRaiseMemo;

constructor TRaiseMemo.Create;
begin
  inherited Create;
  Stores := TList<ISymbolStore>.Create;
  Answers:= TDictionary<string, TKeptAnswer>.Create;
  Symbols:= TDictionary<string, TSymbol>.Create;
  Edges  := TDictionary<string, TArray<TCallEdge>>.Create;
  Calls  := TDictionary<string, TArray<TReference>>.Create;
  Overrides:= TDictionary<string, TArray<TSymbol>>.Create;
end;

destructor TRaiseMemo.Destroy;
begin
  Overrides.Free;
  Calls.Free;
  Edges.Free;
  Symbols.Free;
  Answers.Free;
  Stores.Free;
  inherited Destroy;
end;

function TRaiseMemo.Key(const AStore: ISymbolStore; AId: Int64): string;
begin
  var N: Integer:= Stores.IndexOf(AStore);
  if N < 0 then N:= Stores.Add(AStore);
  Result:= IntToStr(N) + '|' + IntToStr(AId);
end;

class procedure TDocDrift.BeginRunMemo;
begin
  EndRunMemo;
  GRaiseMemo:= TRaiseMemo.Create;
  BeginUseDirectionsRun; { 2.1 N27: one 'Used in:' classifier per store for the run }
  TSharedUnit.BeginRunMemo; { 2.1 N27: the dl:shared marker test reads each unit once }
  BeginStampMemo; { 2.12: each source file is asked for its date once, not once per question about it }
  BeginFactsRunMemo; { 2.2 PERF22A: `raise EFoo.Create(..)` read every routine named Create per raise }
end;

class procedure TDocDrift.EndRunMemo;
begin
  FreeAndNil(GRaiseMemo);
  EndUseDirectionsRun;
  TSharedUnit.EndRunMemo;
  EndFactsRunMemo;
  EndStampMemo;
end;

{ ACompute's answer to AKey, from the run memo when there is one. }
function Kept(const AKey: string; const ACompute: TFunc<TKeptAnswer>): TKeptAnswer;
begin
  if GRaiseMemo = nil then Exit(ACompute());
  if GRaiseMemo.Answers.TryGetValue(AKey, Result) then
  begin
    NoteSourceFilesRead(Result.Reads);
    Exit;
  end;
  var Before: TArray<string>:= SourceFilesRead;
  ResetSourceFilesRead;
  try
    Result:= ACompute();
    Result.Reads:= SourceFilesRead;
  finally
    NoteSourceFilesRead(Before);
  end;
  GRaiseMemo.Answers.Add(AKey, Result);
end;

{ The key of question AWhat about symbol AId of AStore; '' without a run memo (Kept then ignores it). }
function KeptKey(const AWhat: string; const AStore: ISymbolStore; AId: Int64; const ATypeName: string = ''): string;
begin
  Result:= if GRaiseMemo = nil then '' else AWhat + '|' + GRaiseMemo.Key(AStore, AId) + '|' + LowerCase(ATypeName);
end;

function SymbolOf(const AStore: ISymbolStore; AId: Int64): TSymbol;
begin
  if GRaiseMemo = nil then Exit(AStore.GetSymbolById(AId));
  var K: string:= GRaiseMemo.Key(AStore, AId);
  if GRaiseMemo.Symbols.TryGetValue(K, Result) then Exit;
  Result:= AStore.GetSymbolById(AId);
  GRaiseMemo.Symbols.Add(K, Result);
end;

{ The resolved and external CALL edges of a routine (1.68: an address edge raises nothing). }
function CallEdgesOf(const AStore: ISymbolStore; AId: Int64): TArray<TCallEdge>;
begin
  if GRaiseMemo = nil then Exit(CallEdgesOnly(AStore.GetCallEdgesFromSymbol(AId)));
  var K: string:= GRaiseMemo.Key(AStore, AId);
  if GRaiseMemo.Edges.TryGetValue(K, Result) then Exit;
  Result:= CallEdgesOnly(AStore.GetCallEdgesFromSymbol(AId));
  GRaiseMemo.Edges.Add(K, Result);
end;

function UnresolvedCallsOf(const AStore: ISymbolStore; AId: Int64): TArray<TReference>;
begin
  if GRaiseMemo = nil then Exit(AStore.GetUnresolvedCallsFromSymbol(AId));
  var K: string:= GRaiseMemo.Key(AStore, AId);
  if GRaiseMemo.Calls.TryGetValue(K, Result) then Exit;
  Result:= AStore.GetUnresolvedCallsFromSymbol(AId);
  GRaiseMemo.Calls.Add(K, Result);
end;

function NamesClass(const ANames: TArray<string>; const AClass: string): Boolean;
begin
  for var N: string in ANames do
    if SameText(N, AClass) then Exit(True);
  Result:= False;
end;

{ True when a direct callee of ASym raises ATypeName (exact class, case-insensitive). }
function DirectCalleeRaises(const AStore: ISymbolStore; const ASym: TSymbol; const AEdges: TArray<TCallEdge>;
  const ATypeName: string): Boolean;
begin
  var Raised: TKeptAnswer:= Kept(KeptKey('raises', AStore, ASym.Id),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      for var CR in TDocFactsBuilder.MineCalleeRaises(AStore, ASym, AEdges) do Result.Names:= Result.Names + [CR.ExcClass];
    end);
  Result:= NamesClass(Raised.Names, ATypeName);
end;
{ The classes ASymbolId's own doc block declares with <exception cref>. }
function ContractClasses(const AStore: ISymbolStore; ASymbolId: Int64): TArray<string>;
begin
  Result:= nil;
  if SymbolOf(AStore, ASymbolId).Id <= 0 then Exit;
  { GetSymbolDoc carries the crefs only as the stored symbol_docs.exceptions_json
    text, an array of objects with "type" and "desc"; it never fills .Exceptions. }
  var Raw: string:= AStore.GetSymbolDoc(ASymbolId).ExceptionsJsonRaw;
  if Raw = '' then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Raw);
  try
    if V is TJSONArray then
      for var Item in TJSONArray(V) do
        if Item is TJSONObject then
          Result:= Result + [Trim(TJSONObject(Item).GetValue<string>('type', ''))];
  finally
    V.Free;
  end;
end;
{ E17 (2026-10-26): a BODYLESS callee -- an interface method above all, or an
  abstract one -- has nothing to mine, so the walk used to stop there and a
  cref "propagated from <interface method>" was reported as never raised
  (TPurityStage.Run -> ISymbolStore.PutEffectFacts). Its own <exception cref>
  is its CONTRACT, the one place an interface can state it (rule 7 refuses to
  grade it for exactly that reason), so a contract that names the class is the
  positive evidence the fail-safe asks for. Pinned by
  tests\lint\run_doc_drift_exception_fps.ps1 RED-2 / CONTROL-3.
  REVFIX-161: a BODIED callee's contract counts too (its body is mined as well). Its raise may sit past
  CREF_RAISE_MAX_HOPS from the caller although the callee's own tag is proven within its own hops (INT 1.61:
  PlanCalcGen -> PlanVolatileCalc, EDfmReadError); a wrong callee tag is reported on the callee, and fixing it there
  reports the caller on the next run. RED-4 / CONTROL-6 of the same runner. }
function CalleeContractDeclares(const AStore: ISymbolStore; ASymbolId: Int64;
  const ATypeName: string): Boolean;
begin
  var Named: TKeptAnswer:= Kept(KeptKey('contract', AStore, ASymbolId),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      Result.Names:= ContractClasses(AStore, ASymbolId);
    end);
  Result:= NamesClass(Named.Names, ATypeName);
end;

function CalleeRaisesType(const AStore: ISymbolStore; const ASym: TSymbol;
  const ATypeName: string; var ACallEdges: TArray<TCallEdge>;
  var ALoaded: Boolean): Boolean;
begin
  Result:= False;
  // Loaded once per Analyze and shared across every <exception cref> on the
  // declaration -- the query runs only when a cref is already unmatched by the
  // own body, i.e. exactly where the rule was about to fire anyway.
  if not ALoaded then
  begin
    ACallEdges:= CallEdgesOf(AStore, ASym.Id);
    ALoaded:= True;
  end;

  // THE WALK ITSELF NOW LIVES IN TDocFactsBuilder.MineCalleeRaises, and this is
  // a consumer of it (gap 2, 2026-09-07). It used to be implemented privately
  // here, which is precisely how the writer and the checker came to disagree:
  // `document` mined only the own body, so it would never WRITE the tag this
  // function was already willing to ACCEPT. One traversal, two consumers, and
  // the disagreement becomes impossible rather than merely unlikely.
  //
  // Semantics are unchanged and must stay unchanged -- resolved edges only,
  // self-edge contributes nothing, overload siblings bounded to one scope,
  // fail-safe in one direction. run_doc_exception_transitive.ps1 (RED-A, RED-B,
  // CONTROL-1..4) is what says so; it was green before this extraction and
  // must be green after it, with the same six answers.
  //
  // Exact name, case-insensitive: a descendant does NOT satisfy an ancestor
  // cref, matching what the own-body test does (CONTROL-2 pins this).
  if DirectCalleeRaises(AStore, ASym, ACallEdges, ATypeName) then Exit(True);

  { Hops 2..CREF_RAISE_MAX_HOPS: breadth-first over RESOLVED edges only (the same
    fail-safe as hop 1). Frontier holds the callees at hop (Hop - 1); mining one
    of them with its own edges yields the raises at hop Hop. }
  var Visited: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    Visited.Add(ASym.Id, True);
    var Frontier: TArray<Int64>:= nil;
    for var E in ACallEdges do
      if (E.TargetSymbolId > 0) and not Visited.ContainsKey(E.TargetSymbolId) then
      begin
        Visited.Add(E.TargetSymbolId, True);
        if CalleeContractDeclares(AStore, E.TargetSymbolId, ATypeName) then Exit(True);
        Frontier:= Frontier + [E.TargetSymbolId];
      end;
    for var Hop: Integer:= 2 to CREF_RAISE_MAX_HOPS do
    begin
      var Next: TArray<Int64>:= nil;
      for var Id in Frontier do
      begin
        var Callee: TSymbol:= SymbolOf(AStore, Id);
        if (Callee.Id <= 0) or (Callee.ImplStartLine <= 0) then Continue; { fail safe }
        var Edges: TArray<TCallEdge>:= CallEdgesOf(AStore, Callee.Id);
        if DirectCalleeRaises(AStore, Callee, Edges, ATypeName) then Exit(True);
        for var E in Edges do
          if (E.TargetSymbolId > 0) and not Visited.ContainsKey(E.TargetSymbolId) then
          begin
            if Visited.Count >= CREF_RAISE_MAX_VISITS then Exit(False); { bounded: report }
            Visited.Add(E.TargetSymbolId, True);
            if CalleeContractDeclares(AStore, E.TargetSymbolId, ATypeName) then Exit(True);
            Next:= Next + [E.TargetSymbolId];
          end;
      end;
      Frontier:= Next;
    end;
  finally
    Visited.Free;
  end;
end;

{ 2.16: Exception.RaiseOuterException(ENew.Create(..)) raises ENew. Read in the body text: the index has no raise there. }
function RaisedAsOuter(const AStore: ISymbolStore; const ASym: TSymbol; const ATypeName: string): Boolean;
begin
  var BodyFile: Int64:= if ASym.ImplFileId > 0 then ASym.ImplFileId else ASym.FileId;
  var Lines: TArray<string>:= FileLinesCached(AStore.GetFilePath(BodyFile));
  var First: Integer:= Max(ASym.ImplStartLine, 1);
  var Body: string:= string.Join(' ', Copy(Lines, First - 1, Min(ASym.ImplEndLine, Length(Lines)) - First + 1));
  Result:= ContainsText(Body, 'OuterException') and TRegEx.IsMatch(Body, '\b(?:Raise|Throw)OuterException\s*\(\s*(?:\w+\.)*' +
    TRegEx.Escape(ATypeName.Substring(ATypeName.LastIndexOf('.') + 1)) + '\s*\.\s*Create', [roIgnoreCase]);
end;

{ FPHARV27-A (2.7): a routine handed over as an ARGUMENT and run by the callee raises through ASym like a direct
  call: RunLive(Rec, Script), whose body calls its parameter. The walk above follows calls only, so the documented
  exception of Script read as never raised. Accepted when all three are on record: ASym takes the address of the
  routine; that name stands in the argument list of a call, not right of an assignment (an event handler raises
  later, to somebody else); and a routine ASym calls at or before that line calls a parameter of its own. The routine
  itself is then asked as any other callee is: its contract, its own raises, its callees. }
function CallbackArgumentRaises(const AStore: ISymbolStore; const ASym: TSymbol; const ATypeName: string): Boolean;  // dl:ok data-clump@7ea3 -- REVIEWED 2026-12-24 FPHARV27-A: store, routine and type name are the question every callee check of this unit is asked

  { the last character before column ACol of line ALine that is no blank; #0 at the start of the file }
  function CharBefore(const ALines: TArray<string>; ALine, ACol: Integer): Char;
  begin
    var Head: string:= TrimRight(Copy(ALines[ALine - 1], 1, ACol - 1));
    var Row: Integer:= ALine - 1;
    while (Head = '') and (Row > 0) do
    begin
      Dec(Row);  // dl:ok index-possibly-out-of-range@a818 -- REVIEWED 2026-12-24 FPHARV27-A: the loop condition Row > 0 stands before the Dec, so Row stays in 0..ALine - 2
      Head:= TrimRight(ALines[Row]);
    end;
    Result:= if Head = '' then #0 else Head[Length(Head)];
  end;

  { True when the body of ACallee calls one of its own parameters }
  function RunsAParameter(ACallee: Int64): Boolean;
  begin
    Result:= False;
    for var R: TReference in UnresolvedCallsOf(AStore, ACallee) do
      if AStore.FindChildSymbolByName(ACallee, R.NameText).Kind = skParam then Exit(True);
  end;

begin
  Result:= False;
  var Edges: TArray<TCallEdge>:= AStore.GetCallEdgesFromSymbol(ASym.Id);
  var Runs: Boolean:= False;
  for var E: TCallEdge in CallEdgesOnly(Edges) do
    if (E.TargetSymbolId > 0) and RunsAParameter(E.TargetSymbolId) then
    begin
      Runs:= True;
      Break;
    end;
  if not Runs then Exit;
  var BodyFile: Int64:= if ASym.ImplFileId > 0 then ASym.ImplFileId else ASym.FileId;
  var Lines: TArray<string>:= FileLinesCached(AStore.GetFilePath(BodyFile));
  for var E: TCallEdge in Edges do
  begin
    if (E.EdgeKind <> CALL_EDGE_KIND_ADDRESS) or (E.TargetSymbolId <= 0) then Continue;
    var Target: TSymbol:= SymbolOf(AStore, E.TargetSymbolId);
    for var R: TReference in AStore.FindRefsNamingInFiles([BodyFile], [LowerCase(Target.Name)]) do
    begin
      if (R.EnclosingSymbolId <> ASym.Id) or not InRange(R.StartLine, 1, Length(Lines)) then Continue;
      if not CharInSet(CharBefore(Lines, R.StartLine, R.StartCol), ['(', ',']) then Continue;
      if CalleeContractDeclares(AStore, Target.Id, ATypeName) then Exit(True);
      if NamesClass(TDocFactsBuilder.MineRaises(AStore, Target), ATypeName) then Exit(True);
      var Inner: TArray<TCallEdge>:= nil;
      var Loaded: Boolean:= False;
      if CalleeRaisesType(AStore, Target, ATypeName, Inner, Loaded) then Exit(True);
    end;
  end;
end;

{ C9 (1.44): a call into the RTL has no call_edges row, so the walk above never
  sees it, and `Ini.WriteString` read as "never raises EIniFileException" while
  TIniFile.WriteString raises exactly that. The library index holds the body.
  The fail-safe stays one-directional: only a POSITIVELY mined raise (or the
  contract of a bodyless callee) suppresses. A run with no library, a callee the
  library does not hold, or an unreadable library source leave the finding as it
  was. A member reached through its base also reads the descendants' overrides
  when it is abstract (they are the only bodies there are) or virtual and not
  final (148 DX: each override is a dispatch target). A bare call is answered
  only by a free routine of a unit the calling file uses (148 DX).
  A library raise also satisfies a cref naming an ANCESTOR of the raised class (149 RT).
  Pinned by DLTester DLT.D2b3.ExceptionRtlCallee,
  DLTester DLT.D2b3.ExceptionRtlCalleeScope and DLTester DLT.D2b3.ExceptionRtlAncestor. }
const
  { Free routines of one name the library may hold before the bare-call lookup
    gives up; overrides of one abstract method it will mine. Both are fan-out
    caps: past them the finding stands, as with CREF_RAISE_MAX_VISITS. }
  LIB_BARE_MAX      = 32;
  LIB_OVERRIDES_MAX = 16;

var
  GLibraryLocator: TFunc<ISymbolStore> = nil;

class procedure TDocDrift.SetLibraryLocator(const ALocator: TFunc<ISymbolStore>);
begin
  GLibraryLocator:= ALocator;
end;

{ FPFIX23C (2.3): does the routine still REFERENCE library routine AQName? Evidence is a call, member access or
  read inside ASym named its member -- or, for a `GetX` / `SetX` accessor, the property X: its stored external
  target IS AQName (or that property) (an index built with the library), or it has none and the platform library declares
  AQName. The library is opened at most once per facts block, and only when no external target settled it. }
function RoutineStillCallsLibrary(const AStore: ISymbolStore; const ASym: TSymbol;
  const AQName: string; var ALib: ISymbolStore; var ALibAsked: Boolean): Boolean;
const
  ACCESSOR_PREFIX_LEN = 3;
begin
  Result:= False;
  var Member: string:= Copy(AQName, LastDelimiter('.', AQName) + 1, MaxInt);
  var Names: TArray<string>:= [LowerCase(Member)];
  var Targets: TArray<string>:= [AQName];
  if (Length(Member) > ACCESSOR_PREFIX_LEN) and MatchText(Copy(Member, 1, ACCESSOR_PREFIX_LEN), ['Get', 'Set']) then
  begin
    var Prop: string:= Copy(Member, ACCESSOR_PREFIX_LEN + 1, MaxInt);
    Names  := Names   + [LowerCase(Prop)];
    Targets:= Targets + [Copy(AQName, 1, Length(AQName) - Length(Member)) + Prop];
  end;
  var Files: TArray<Int64>:= [ASym.FileId];
  if (ASym.ImplFileId > 0) and (ASym.ImplFileId <> ASym.FileId) then Files:= Files + [ASym.ImplFileId];
  var Unbound: Boolean:= False;
  for var R: TReference in AStore.FindRefsNamingInFiles(Files, Names, ASym.Id) do
  begin
    if (not MatchText(R.NameText, Names)) or
       not MatchText(R.Kind, [REF_KIND_CALL, 'member-access', 'read']) then Continue;
    if MatchText(R.ExternalTarget, Targets) then Exit(True);
    if R.ExternalTarget = '' then Unbound:= True;
  end;
  if not Unbound then Exit;
  if not ALibAsked then
  begin
    ALibAsked:= True;
    if Assigned(GLibraryLocator) then ALib:= GLibraryLocator();
  end;
  Result:= (ALib <> nil) and (Length(ALib.FindSymbolsByQualifiedName(AQName)) > 0);
end;

{ AText with the `Calls:` entries ADrop names taken out; a line left empty goes with its <para> opener, so
  the residual reads as if it never had one. AText unchanged when it has no `Calls:` line. }
function WithoutCallsEntries(const AText: string; const ADrop: TFunc<string, Boolean>): string;
const
  CALLS_PATTERN = 'Calls:\s*([^<\r\n]*)</para>';
  PARA_OPEN = '<para>';
begin
  Result:= AText;
  var CM: TMatch:= TRegEx.Match(AText, CALLS_PATTERN);
  if not CM.Success then Exit;
  var Kept: TArray<string>:= nil;
  for var E: string in CM.Groups[1].Value.Split([',']) do
    if not ADrop(Trim(E)) then Kept:= Kept + [Trim(E)];
  var Repl: string:= if Length(Kept) = 0 then '' else 'Calls: ' + string.Join(', ', Kept) + '</para>';
  var Start: Integer:= CM.Index;
  if (Length(Kept) = 0) and (Start > Length(PARA_OPEN)) and
     (Copy(AText, Start - Length(PARA_OPEN), Length(PARA_OPEN)) = PARA_OPEN) then
    Start:= Start - Length(PARA_OPEN);
  Result:= Copy(AText, 1, Start - 1) + Repl + Copy(AText, CM.Index + CM.Length, MaxInt);
end;

const
  SEEALSO_PATTERN = '<seealso\s+cref="([^"]*)"\s*/>';
  { a fact line whose end tag was lost, so that it took the see-also lines into itself }
  SWALLOWED_PATTERN = '<para>[^<]*<seealso';

{ FPFIX26-5: True when the ONLY drift of a facts block is which SIBLINGS its <seealso> list names. The list is
  capped, callees first, and members of the same owner fill the free slots in name order, so a new member
  anywhere in a class pushed another one out of the list of every method: no fact changed. A cref that is no
  sibling, or one the index does not hold any more (it was renamed or deleted), keeps the finding, and so does
  a list that appears or disappears as a whole. AKnown = callees the stored Calls: line gives without their
  unit: a fresh cref of one of them says nothing new. }
function OnlySiblingSeeAlsoDrift(const AStore: ISymbolStore; const ASym: TSymbol; const AStored, AFresh: string;
  const AKnown: TArray<string>): Boolean;

  function OwnerOf(const AQName: string): string;
  begin
    Result:= Copy(AQName, 1, LastDelimiter('.', AQName));
  end;

  function CrefsOf(const ABlock: string): TArray<string>;
  begin
    Result:= nil;
    for var M: TMatch in TRegEx.Matches(ABlock, SEEALSO_PATTERN) do Result:= Result + [M.Groups[1].Value];
  end;

begin
  Result:= False;
  var Stored: TArray<string>:= CrefsOf(AStored);
  var Fresh: TArray<string>:= CrefsOf(AFresh);
  if ((Length(Stored) = 0) and (Length(AKnown) = 0)) or (Length(Fresh) = 0) then Exit;
  if TRegEx.IsMatch(AStored, SWALLOWED_PATTERN) then Exit; { a damaged block, not another list }
  for var C: string in Stored + Fresh do
  begin
    if (MatchText(C, Stored) or MatchText(C, AKnown)) and MatchText(C, Fresh) then Continue;
    if not SameText(OwnerOf(C), OwnerOf(ASym.QualifiedName)) then Exit;
    if Length(AStore.FindSymbolsByQualifiedName(C)) = 0 then Exit;
  end;
  Result:= not TSharedFacts.BlockDrifted(FoldFileNameCase(TRegEx.Replace(AStored, SEEALSO_PATTERN, '')),
    FoldFileNameCase(TRegEx.Replace(AFresh, SEEALSO_PATTERN, '')), AStore, AStore.GetFilePath(ASym.FileId));
end;

{ FPFIX26-5: the stored block with the callees an older engine wrote without their unit (`Calls: Foo`) spelled as
  the fresh render spells them (`Calls: uMath.Foo`). Only when exactly one fresh entry ends with that bare name:
  a callee the fresh render does not name stays, and is drift. AKnown = the entries that were respelled. }
function WithQualifiedCallees(const AStored, AFresh: string; out AKnown: TArray<string>): string;
const
  CALLS_PATTERN = '<para>Calls: ([^<]*)</para>';
begin
  Result:= AStored;
  AKnown:= nil;
  var Old: TMatch:= TRegEx.Match(AStored, CALLS_PATTERN);
  var New: TMatch:= TRegEx.Match(AFresh, CALLS_PATTERN);
  if not (Old.Success and New.Success) then Exit;
  var Names: TArray<string>:= Old.Groups[1].Value.Split([',']);
  var Fresh: TArray<string>:= New.Groups[1].Value.Split([',']);
  for var I: Integer:= 0 to High(Names) do
  begin
    Names[I]:= Trim(Names[I]);
    if (Names[I] = '') or Names[I].Contains('.') then Continue;
    var Full: TArray<string>:= nil;
    for var F: string in Fresh do
      if EndsText('.' + Names[I], Trim(F)) then Full:= Full + [Trim(F)];
    if Length(Full) <> 1 then Continue;
    Names[I]:= Full[0];
    AKnown:= AKnown + Full;
  end;
  if Length(AKnown) = 0 then Exit;
  var G: TGroup:= Old.Groups[1];
  Result:= Copy(AStored, 1, G.Index - 1) + string.Join(', ', Names) + Copy(AStored, G.Index + G.Length, MaxInt);
end;

{ FPFIX26-5: the fresh render without a proof the stored block does not mention. Engines before the effect
  analysis wrote no such line, and its absence states nothing: no reader is misled. The opposite -- a stored
  proof the fresh render does not give -- stays drift. }
function WithoutUnclaimedProof(const AFresh, AStored: string): string;
const
  PROOF_LINE = '<para>Effect-free (proven)</para>';
begin
  Result:= AFresh;
  if not ContainsText(AStored, 'Effect-free') and not AStored.Contains('<para>Pure') then
    Result:= AFresh.Replace(PROOF_LINE, '');
end;

{ FPFIX23C (2.3): True when the ONLY drift of a facts block is `Calls:` entries for library routines the
  routine still calls. The fresh render of a project index cannot name a library callee: a member access such
  as `TList<T>.Create` is no call edge, an unresolved call renders bare (`SameText`), and the project DB holds
  no library unit. So a block written where they were rendered -- TCfgBlock.Create's
  `System.Generics.Collections.TList.Create/0` -- read as stale with "names facts in unit(s) this index does
  not hold": ~3,217 of 4,010 doc-engine-refresh findings on drag-lint itself (SELFLZ22). Not drift: the body
  still makes the call. Each such stored entry (TSharedFacts.CallsLostUnseen) is taken out with its
  <seealso>, and so is the fresh render's bare entry for the same member; the rest must then agree. A lost
  entry that is tagged or file-qualified, that the library does not declare or that the body no longer
  names keeps the finding -- and so does a block naming a unit neither DB holds. }
function OnlyLibraryCallsDrift(const AStore: ISymbolStore; const ASym: TSymbol;
  const AStored, AFresh, AUnitPath: string): Boolean;
const
  NAME_PATTERN  = '[' + RE_NAME_START + '][' + RE_NAME_CHAR + ']*';
  ENTRY_PATTERN = '^(' + NAME_PATTERN + '(?:\.' + NAME_PATTERN + ')+)(?:/\d+)?$';
var
  Lib: ISymbolStore;
  LibAsked: Boolean;
begin
  Result:= False;
  var Lost: string:= TSharedFacts.CallsLostUnseen(AStore, AStored, AFresh, AUnitPath, ASym.QualifiedName);
  if Lost = '' then Exit;
  Lib:= nil;
  LibAsked:= False;
  var Drop, Members, Crefs: TArray<string>;
  var EntryRx: TRegEx:= TRegEx.Create(ENTRY_PATTERN);
  for var E: string in Lost.Split([',']) do
  begin
    var M: TMatch:= EntryRx.Match(Trim(E));
    if not M.Success then Exit;
    var QName: string:= M.Groups[1].Value;
    if not RoutineStillCallsLibrary(AStore, ASym, QName, Lib, LibAsked) then Exit;
    Drop   := Drop    + [Trim(E)];
    Members:= Members + [Copy(QName, LastDelimiter('.', QName) + 1, MaxInt)];
    Crefs  := Crefs   + [TRegEx.Escape(QName)];
  end;
  var View: string:= WithoutCallsEntries(AStored,
    function(pEntry: string): Boolean begin Result:= MatchText(pEntry, Drop); end);
  View:= TRegEx.Replace(View, '<seealso\s+cref="(?:' + string.Join('|', Crefs) + ')"\s*/>', '', [roIgnoreCase]);
  var FreshView: string:= WithoutCallsEntries(AFresh,
    function(pEntry: string): Boolean begin Result:= not pEntry.Contains('.') and MatchText(pEntry, Members); end);
  if not TSharedFacts.BlockDrifted(FoldFileNameCase(View), FoldFileNameCase(FreshView), AStore, AUnitPath) then
    Exit(True);
  { The <seealso> list is CAPPED, callees first: where the stored list named a library callee the fresh
    render fills that slot with the next own-unit sibling. So the seealso lines are judged apart -- the view's
    list must be the fresh list minus at most as many extras as library entries were dropped, in order --
    and the rest of the block without them. }
  var ViewRefs: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(View, SEEALSO_PATTERN) do ViewRefs:= ViewRefs + [M.Groups[1].Value];
  var Extras: Integer:= 0;
  var Next: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(FreshView, SEEALSO_PATTERN) do
    if (Next <= High(ViewRefs)) and SameText(ViewRefs[Next], M.Groups[1].Value) then Inc(Next)
    else Inc(Extras);
  if (Next <> Length(ViewRefs)) or (Extras > Length(Drop)) then Exit;
  Result:= not TSharedFacts.BlockDrifted(FoldFileNameCase(TRegEx.Replace(View, SEEALSO_PATTERN, '')),
    FoldFileNameCase(TRegEx.Replace(FreshView, SEEALSO_PATTERN, '')), AStore, AUnitPath);
end;

type
  { DOCTWICE26: a facts block as stored and as rendered, before the FPFIX26-5 respellings. }
  TRawBlocks = record
    Stored: string;
    Fresh : string;
  end;

{ DOCTWICE26: True when the two differ and the index can vouch for what a regeneration drops: the finding they gave
  before the FPFIX26-5 exemptions. Asked for a block those call current. }
function HiddenByExemption(const AStore: ISymbolStore; const ASym: TSymbol; const ABlocks: TRawBlocks): Boolean;
begin
  var UnitPath: string:= AStore.GetFilePath(ASym.FileId);
  Result:= TSharedFacts.BlockDrifted(FoldFileNameCase(ABlocks.Stored), FoldFileNameCase(ABlocks.Fresh), AStore, UnitPath);
  if Result then
  begin
    Result:= not OnlyLibraryCallsDrift(AStore, ASym, ABlocks.Stored, ABlocks.Fresh, UnitPath);
  end;
  if Result then
  begin
    Result:= not TSharedFacts.RegenerationDropsUnvouchable(ABlocks.Stored, ABlocks.Fresh, AStore, UnitPath, ASym.QualifiedName);
  end;
end;

{ DOCTWICE26: the engine-written tags above a facts block that passed only through an FPFIX26-5 exemption and that a
  regeneration would change: '<returns>', '<exception cref="X">', comma-separated; '' = none. Those exemptions judge
  the block alone, so a stale tag that only the block's own finding used to report was hidden. The writer itself is
  asked (its facts, with the raises of direct callees, through MergeComment), so checker and writer cannot
  disagree. A hand-written tag comes back as it is and never differs. }
function StaleEngineTags(const AStore: ISymbolStore; const ASym: TSymbol; const ADoc: TParsedDoc;
  const AOpts: TDocFactsRenderOptions; AHasReturn: Boolean; const ABlocks: TRawBlocks): string;
const
  COMPLEXITY_MIN = 10; { shapes the facts block only, which is not compared here }

  function DescOf(const ATags: TArray<TDocException>; const ATypeName: string): string;
  begin
    Result:= '';
    for var E: TDocException in ATags do
    begin
      if SameText(E.TypeName, ATypeName) then Exit(CollapseAllWhitespace(E.Desc));
    end;
  end;

begin
  Result:= '';
  if not HiddenByExemption(AStore, ASym, ABlocks) then Exit;
  var Facts: TDocFacts:= TDocFactsBuilder.Build(AStore, ASym, AOpts.Handles, AOpts.IncludeSeeAlso, {AIncludeSince=}False,
    {ABaseDir=}'', AOpts.ExtraStores, AOpts.MaxReturnCases, AOpts.MaxCallers, {AIncludeCalleeRaises=}True);
  var Merged: string:= TDocRegions.MergeComment(ADoc, nil, Facts, AHasReturn, ' ', COMPLEXITY_MIN, True);
  if Merged = '' then Exit; { the writer leaves this comment alone }
  var Fresh: TParsedDoc:= TDocCommentParser.ParseXmlDoc(Merged);
  var Stale: TArray<string>:= nil;
  { an absent <returns> is doc-drift's question (a summary-only comment never promised the tag) }
  if TDocRegions.IsEngineOwnedTagText(ADoc.ReturnsText) and
     (CollapseAllWhitespace(ADoc.ReturnsText) <> CollapseAllWhitespace(Fresh.ReturnsText)) then
  begin
    Stale:= ['<returns>'];
  end;
  var Seen: TArray<string>:= nil;
  for var E: TDocException in ADoc.Exceptions + Fresh.Exceptions do
  begin
    if MatchText(E.TypeName, Seen) then Continue;
    Seen:= Seen + [E.TypeName];
    if DescOf(ADoc.Exceptions, E.TypeName) <> DescOf(Fresh.Exceptions, E.TypeName) then
    begin
      Stale:= Stale + ['<exception cref="' + E.TypeName + '">'];
    end;
  end;
  Result:= string.Join(', ', Stale);
end;
function IsLibTypeKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skClass, skRecord, skInterface];
end;

function DeclaresType(const AStore: ISymbolStore; const ATypeName: string): Boolean;
begin
  for var S in AStore.FindSymbolsByExactName(ATypeName) do
    if IsLibTypeKind(S.Kind) then Exit(True);
  Result:= False;
end;

{ 149 RT: a library raise of ARaised satisfies a cref naming ARaised or any of its
  ancestors in the library (Exception over an EInOutError raise). Library bodies only:
  the routine's own-body test stays exact. }
function LibraryRaiseMatchesNow(const ALib: ISymbolStore; const ARaised, ATypeName: string): Boolean;
begin
  if SameText(ARaised, ATypeName) then Exit(True);
  for var Ty in ALib.FindSymbolsByExactName(ARaised) do
  begin
    if not IsLibTypeKind(Ty.Kind) then Continue;
    for var A in ALib.GetTransitiveAncestors(Ty.Id) do
      if (A.SymbolId > 0) and SameText(ALib.GetSymbolById(A.SymbolId).Name, ATypeName) then Exit(True);
  end;
  Result:= False;
end;

{ LibraryRaiseMatchesNow, asked once per library, raised class and cref class of a run (2.1 N27). }
function LibraryRaiseMatches(const ALib: ISymbolStore; const ARaised, ATypeName: string): Boolean;
begin
  if SameText(ARaised, ATypeName) then Exit(True);
  Result:= Kept(KeptKey('libmatch', ALib, 0, ARaised + '|' + ATypeName),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      Result.Yes:= LibraryRaiseMatchesNow(ALib, ARaised, ATypeName);
    end).Yes;
end;

{ The classes MineRaisesDetailed finds raised in one library routine's body, in its order. 2.1 N27: mined
  once per routine of a run -- the answer does not depend on the cref class, and every class asked about
  re-read the library unit (an RTL unit is tens of thousands of lines; SourceLines keeps 16 files). }
function LibraryRaisedClasses(const ALib: ISymbolStore; const ACand: TSymbol): TArray<string>;
begin
  Result:= Kept(KeptKey('libraised', ALib, ACand.Id),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      for var D in TDocFactsBuilder.MineRaisesDetailed(ALib, ACand) do Result.Names:= Result.Names + [D.ExcClass];
      { 2.13: TFileStream.Create raises through a helper of its own: RaiseError(EFCreateError) }
      var Lines: TArray<string>:= FileLinesCached(ALib.GetFilePath(if ACand.ImplFileId > 0 then ACand.ImplFileId else ACand.FileId));
      var Helper: TRegEx:= TRegEx.Create('\b\w*(?:Raise|Error)\w*\s*\(\s*(E[A-Z]\w+)\s*[,)]');
      for var L: Integer:= ACand.ImplStartLine to Min(ACand.ImplEndLine, Length(Lines)) do
        for var M: TMatch in Helper.Matches(Lines[L - 1]) do
          Result.Names:= Result.Names + [M.Groups[1].Value];
    end).Names;
end;

function LibraryCandidatesRaise(const ALib: ISymbolStore; const ACands: TArray<TSymbol>;
  const ATypeName: string): Boolean; forward;

{ 2.5 DOCDRIFTEXC25: the routines a library property names after read / write -- the `property-spec` refs
  the parser puts on the lines of its declaration. A property has no body of its own; what it raises is
  what its accessors raise (`FList[I]` on a TList raises through TList.Get). Kept per property for a run. }
function LibraryPropertyAccessors(const ALib: ISymbolStore; const AProp: TSymbol): TArray<TSymbol>;
begin
  Result:= nil;
  var Ids: TArray<string>:= Kept(KeptKey('propspec', ALib, AProp.Id),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      for var R in ALib.GetReferencesFromFile(AProp.FileId) do
        if (R.Kind = REF_KIND_PROP_SPEC) and (R.SymbolId > 0)
           and (R.StartLine >= AProp.StartLine) and (R.StartLine <= Max(AProp.StartLine, AProp.EndLine)) then
          Result.Names:= Result.Names + [IntToStr(R.SymbolId)];
    end).Names;
  for var Id in Ids do Result:= Result + [SymbolOf(ALib, StrToInt64(Id))];
end;

{ One library routine: its own raises and its callees within the library, or the
  contract when it has no body. A property is judged by its accessors. }
function MineLibraryRoutine(const ALib: ISymbolStore; const ACand: TSymbol;
  const ATypeName: string): Boolean;
begin
  if ACand.Kind = skProperty then
    Exit(LibraryCandidatesRaise(ALib, LibraryPropertyAccessors(ALib, ACand), ATypeName));
  if ACand.ImplStartLine <= 0 then Exit(CalleeContractDeclares(ALib, ACand.Id, ATypeName));
  for var Raised in LibraryRaisedClasses(ALib, ACand) do
    if LibraryRaiseMatches(ALib, Raised, ATypeName) then Exit(True);
  var Edges: TArray<TCallEdge>:= nil;
  var Loaded: Boolean:= False;
  Result:= CalleeRaisesType(ALib, ACand, ATypeName, Edges, Loaded);
end;

{ MineLibraryRoutine's answer, mined once per routine and class of a run. }
function LibraryRoutineRaises(const ALib: ISymbolStore; const ACand: TSymbol;
  const ATypeName: string): Boolean;
begin
  Result:= Kept(KeptKey('library', ALib, ACand.Id, ATypeName),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      Result.Yes:= MineLibraryRoutine(ALib, ACand, ATypeName);
    end).Yes;
end;

{ The bodied virtual overrides of AAbstract in the library's descendants, in lookup order, at most
  LIB_OVERRIDES_MAX + 1 of them (one past the cap says "bounded"). 2.1 N27: kept per routine of a run --
  FindDescendantNames walked the whole class graph again for every cref class asked about. }
function LibraryOverrideCandidates(const ALib: ISymbolStore; const AAbstract: TSymbol): TArray<TSymbol>;
begin
  var K: string:= '';
  if GRaiseMemo <> nil then
  begin
    K:= GRaiseMemo.Key(ALib, AAbstract.Id);
    if GRaiseMemo.Overrides.TryGetValue(K, Result) then Exit;
  end;
  Result:= nil;
  var Owner: TSymbol:= ALib.GetSymbolById(AAbstract.ParentId);
  if Owner.Id > 0 then
    for var Name in Kept(KeptKey('descendants', ALib, 0, Owner.Name),
                      function: TKeptAnswer
                      begin
                        Result:= Default(TKeptAnswer);
                        Result.Names:= ALib.FindDescendantNames(Owner.Name);
                      end).Names do
    begin
      for var Ty in ALib.FindSymbolsByExactName(Name) do
      begin
        if not IsLibTypeKind(Ty.Kind) then Continue;
        for var Cand in ALib.FindSymbolsByQualifiedName(Ty.QualifiedName + '.' + AAbstract.Name) do
          { a static member of the same name HIDES the base one: no dispatch reaches it }
          if (Cand.ImplStartLine > 0) and Cand.IsVirtual and (Length(Result) <= LIB_OVERRIDES_MAX) then
            Result:= Result + [Cand];
      end;
      if Length(Result) > LIB_OVERRIDES_MAX then Break;
    end;
  if GRaiseMemo <> nil then GRaiseMemo.Overrides.Add(K, Result);
end;

{ An abstract method raises what its overrides raise. }
function LibraryOverrideRaises(const ALib: ISymbolStore; const AAbstract: TSymbol;
  const ATypeName: string): Boolean;
begin
  Result:= False;
  var Mined: Integer:= 0;
  for var Cand in LibraryOverrideCandidates(ALib, AAbstract) do
  begin
    if Mined >= LIB_OVERRIDES_MAX then Exit(False); { bounded: report }
    Inc(Mined);
    if LibraryRoutineRaises(ALib, Cand, ATypeName) then Exit(True);
  end;
end;

function LibraryCandidatesRaise(const ALib: ISymbolStore; const ACands: TArray<TSymbol>;
  const ATypeName: string): Boolean;
begin
  for var C in ACands do
  begin
    if LibraryRoutineRaises(ALib, C, ATypeName) then Exit(True);
    var Dispatched: Boolean:= (C.ImplStartLine <= 0)
      or (C.IsVirtual and not MatchText('final', C.Directives.Split([' '])));
    if Dispatched and LibraryOverrideRaises(ALib, C, ATypeName) then Exit(True);
  end;
  Result:= False;
end;

{ AMember on the library type named ATypeLeaf, or on its nearest ancestor that has it. }
function LibraryMemberRaises(const ALib: ISymbolStore; const ATypeLeaf, AMember,
  ATypeName: string): Boolean;
begin
  for var Ty in ALib.FindSymbolsByExactName(ATypeLeaf) do
  begin
    if not IsLibTypeKind(Ty.Kind) then Continue;
    var Cands: TArray<TSymbol>:= ALib.FindSymbolsByQualifiedName(Ty.QualifiedName + '.' + AMember);
    if Length(Cands) = 0 then
      for var A in ALib.GetTransitiveAncestors(Ty.Id) do
      begin
        if A.SymbolId <= 0 then Continue;
        Cands:= ALib.FindSymbolsByQualifiedName(
          ALib.GetSymbolById(A.SymbolId).QualifiedName + '.' + AMember);
        if Length(Cands) > 0 then Break;
      end;
    if LibraryCandidatesRaise(ALib, Cands, ATypeName) then Exit(True);
  end;
  Result:= False;
end;

{ 2.5 DOCDRIFTEXC25: `X[I]` on the library type ATypeLeaf -- what its `default` indexed property (or the
  nearest ancestor's) raises. Same rule as Resolver.TypeAt.DefaultPropertyOf, which this layer cannot use. }
function LibraryIndexRaises(const ALib: ISymbolStore; const ATypeLeaf, ATypeName: string): Boolean;
const
  DEFAULT_INDEXED = 'indexed default';
begin
  for var Ty in ALib.FindSymbolsByExactName(ATypeLeaf) do
  begin
    if not IsLibTypeKind(Ty.Kind) then Continue;
    var Owners: TArray<Int64>:= [Ty.Id];
    for var A in ALib.GetTransitiveAncestors(Ty.Id) do
      if A.SymbolId > 0 then Owners:= Owners + [A.SymbolId];
    for var Owner in Owners do
      for var Kid in ALib.FindAllChildSymbols(Owner) do
        if (Kid.Kind = skProperty) and ContainsText(Kid.Directives, DEFAULT_INDEXED)
           and LibraryCandidatesRaise(ALib, [Kid], ATypeName) then Exit(True);
  end;
  Result:= False;
end;

{ True when library unit AUnitName is one the calling file can see: System and
  SysInit always, else a name in AUses, whole or as the unit-scope short form
  (`SysUtils` for System.SysUtils). AUses = nil means the uses list is unknown
  (no file id): every unit counts, the pre-148 answer. }
function UnitVisible(const AUnitName: string; const AUses: TArray<string>): Boolean;
begin
  if (AUses = nil) or SameText(AUnitName, 'System') or SameText(AUnitName, 'SysInit') then Exit(True);
  for var U in AUses do
    if SameText(AUnitName, U) or EndsText('.' + U, AUnitName) then Exit(True);
  Result:= False;
end;

{ A bare call: a free routine of that name in a unit the calling file uses (148 DX:
  before, ANY library unit, so a same-named routine in an unrelated unit silenced a
  finding). Delphi binds to one of them; which one is not modelled, so any visible
  candidate raising counts: the cref then reads as plausible, and this rule only
  ever reports what is provably absent. }
function LibraryFreeRoutineRaises(const ALib: ISymbolStore; const AName, ATypeName: string;
  const AUses: TArray<string>): Boolean;
begin
  var Cands: TArray<TSymbol>:= nil;
  for var S in ALib.FindSymbolsByExactName(AName) do
    if S.Kind in [skFunction, skProcedure] then
    begin
      if Length(Cands) >= LIB_BARE_MAX then Exit(False); { bounded: report }
      var Owner: TSymbol:= ALib.GetSymbolById(S.ParentId);
      if (Owner.Kind = skUnit) and UnitVisible(Owner.Name, AUses) then Cands:= Cands + [S];
    end;
  { A bare bodyless routine is an `external` import, not an abstract method. }
  for var C in Cands do
    if (C.ImplStartLine > 0) and LibraryRoutineRaises(ALib, C, ATypeName) then Exit(True);
  Result:= False;
end;

{ One unresolved call ref. refs.external_target is only there when the index ran
  with a library; receiver_type_text always is, so both shapes are read. A dot in
  the type text is a pending chain (see TCallEdge.ReceiverTypeText): not a type. }
function LibraryCallRaises(const ALib: ISymbolStore; const ARef: TReference;
  const ATypeName: string; const AUses: TArray<string>): Boolean;
begin
  if ARef.Kind = REF_KIND_INDEX_ACCESS then Exit(LibraryIndexRaises(ALib, ARef.ReceiverTypeText, ATypeName));
  if (ARef.ExternalTarget <> '')
     and LibraryCandidatesRaise(ALib, ALib.FindSymbolsByQualifiedName(ARef.ExternalTarget), ATypeName) then
    Exit(True);
  var TypeLeaf: string:= ARef.ReceiverTypeText;
  if TypeLeaf = '' then
  begin
    if ARef.ReceiverText = '' then Exit(LibraryFreeRoutineRaises(ALib, ARef.NameText, ATypeName, AUses));
    TypeLeaf:= ARef.ReceiverText; { TIniFile.Create: the receiver IS the type }
  end;
  Result:= (not TypeLeaf.Contains('.')) and LibraryMemberRaises(ALib, TypeLeaf, ARef.NameText, ATypeName);
end;

{ DeclaresType, asked once per store and class of a run. }
function StoreDeclares(const AStore: ISymbolStore; const ATypeName: string): Boolean;
begin
  Result:= Kept(KeptKey('declares', AStore, 0, ATypeName),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      Result.Yes:= DeclaresType(AStore, ATypeName);
    end).Yes;
end;

{ LibraryCallRaises, asked once per call shape and class of a run. Only a bare call is looked up through the
  caller's uses clause (LibraryFreeRoutineRaises), so only then is the calling file part of the question. }
function LibraryShapeRaises(const ALib: ISymbolStore; const ARef: TReference; const ATypeName: string;
  const AUses: TArray<string>): Boolean;
begin
  var Shape: string:= LowerCase(ARef.ExternalTarget + '|' + ARef.ReceiverTypeText + '|' + ARef.ReceiverText + '|' + ARef.NameText);
  var Scope: Int64:= if (ARef.ReceiverTypeText = '') and (ARef.ReceiverText = '') then ARef.FileId else 0;
  Result:= Kept(KeptKey('call|' + Shape, ALib, Scope, ATypeName),
    function: TKeptAnswer
    begin
      Result:= Default(TKeptAnswer);
      Result.Yes:= LibraryCallRaises(ALib, ARef, ATypeName, AUses);
    end).Yes;
end;

{ 2.4.0 FPFIX24-8 P2-alt: an ENGINE-WRITTEN exception tag carries the routine it came from
  (`<exception cref="EX"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>`).
  True when ADesc is such a tag and the routine still calls a routine of that name -- a resolved
  edge whose target qualified name ends with the via text, or an unresolved call whose name is its last
  segment (and whose external target, when it has one, ends with the via text or names its type).
  The engine wrote the tag from that call; while the call stands the tag is not stale. A tag with no
  `via`, or whose via routine is no longer called, is not honoured (the cref still fires). }
function ViaTagStillHolds(const AStore: ISymbolStore; const ASym: TSymbol; const ADesc: string): Boolean;
var
  Via   : string;
  Leaf  : string;
  Owner : string;
  At    : Integer;
  Edge  : TCallEdge;
  Ref   : TReference;
begin
  Result:= False;
  if not StartsStr(AUTO_EXC, TrimLeft(ADesc)) then Exit;
  At:= Pos('via ', ADesc);
  if At = 0 then Exit;
  Via:= Trim(Copy(ADesc, At + 4, MaxInt));
  for var I: Integer:= 1 to Length(Via) do
    if CharInSet(Via[I], [' ', '<', #9, #13, #10]) then
    begin
      Via:= Copy(Via, 1, I - 1);
      Break;
    end;
  if Via = '' then Exit;
  Leaf:= Via;
  Owner:= '';
  At:= LastDelimiter('.', Via);
  if At > 0 then
  begin
    Leaf:= Copy(Via, At + 1, MaxInt);
    Owner:= Copy(Via, 1, At - 1);
    At:= LastDelimiter('.', Owner);
    if At > 0 then Owner:= Copy(Owner, At + 1, MaxInt);
  end;
  for Edge in CallEdgesOf(AStore, ASym.Id) do
    if (Edge.TargetSymbolId > 0) and EndsText(Via, SymbolOf(AStore, Edge.TargetSymbolId).QualifiedName) then
      Exit(True);
  for Ref in UnresolvedCallsOf(AStore, ASym.Id) do
    if SameText(Ref.NameText, Leaf) and
       ((Ref.ExternalTarget = '') or EndsText(Via, Ref.ExternalTarget) or
        ((Owner <> '') and ContainsText(Ref.ExternalTarget, Owner))) then
      Exit(True);
end;

{ The type a field / variable / parameter symbol declares, as a bare identifier (`TList<TFoo>` and
  `System.Classes.TList` both give their last name part without generic arguments); '' for anything else. }
function DeclaredTypeIdent(const ASym: TSymbol): string;
begin
  Result:= '';
  if ASym.Kind not in [skField, skVarDecl, skLocalVar, skParam] then Exit;
  var Sig: string:= Trim(ASym.Signature);
  var N: Integer:= 0;
  while (N < Length(Sig)) and (IsIdentPart(Sig[N + 1]) or (Sig[N + 1] = '.')) do Inc(N);
  Result:= Copy(Sig, 1, N);
  if (Result = '') or not IsIdentStart(Result[1]) then Exit('');
  Result:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
end;

{ 2.5 DOCDRIFTEXC25: the refs of one source file that are no CALL ref and still reach a routine -- a member
  access with a known receiver type (`FList.Items`, a property read without parentheses) and an index access
  `X[I]` whose receiver is a field / variable / parameter of a declared type (the type is filled into the
  returned copy's ReceiverTypeText; the index records none). Kept per file for a run. }
function ShapeRefsOfFile(const AStore: ISymbolStore; AFileId: Int64): TArray<TReference>;
const
  MEMBER_ACCESS = 'member-access';
begin
  var K: string:= '';
  if GRaiseMemo <> nil then
  begin
    K:= GRaiseMemo.Key(AStore, -AFileId);
    if GRaiseMemo.Calls.TryGetValue(K, Result) then Exit;
  end;
  var All: TArray<TReference>:= AStore.GetReferencesFromFile(AFileId);
  var Bound: TDictionary<string, Int64>:= TDictionary<string, Int64>.Create;
  var Found: TList<TReference>:= TList<TReference>.Create;
  try
    for var R in All do
      if (R.SymbolId > 0) and (R.Kind <> REF_KIND_INDEX_ACCESS) then
        Bound.TryAdd(IntToStr(R.EnclosingSymbolId) + '|' + LowerCase(R.NameText), R.SymbolId);
    for var R in All do
    begin
      var Fixed: TReference:= R;
      if R.Kind = REF_KIND_INDEX_ACCESS then
      begin
        var Sid: Int64;
        if Bound.TryGetValue(IntToStr(R.EnclosingSymbolId) + '|' + LowerCase(R.ReceiverText), Sid) then
          Fixed.ReceiverTypeText:= DeclaredTypeIdent(SymbolOf(AStore, Sid));
      end
      else if R.Kind <> MEMBER_ACCESS then Continue;
      if Fixed.ReceiverTypeText <> '' then Found.Add(Fixed);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Bound.Free;
  end;
  if GRaiseMemo <> nil then GRaiseMemo.Calls.Add(K, Result);
end;

{ The refs ShapeRefsOfFile finds that sit inside routine AId. }
function ShapeRefsOf(const AStore: ISymbolStore; AId: Int64): TArray<TReference>;
begin
  Result:= nil;
  var Sym: TSymbol:= SymbolOf(AStore, AId);
  var Files: TArray<Int64>:= [Sym.FileId];
  if (Sym.ImplFileId > 0) and (Sym.ImplFileId <> Sym.FileId) then Files:= Files + [Sym.ImplFileId];
  for var F in Files do
    for var R in ShapeRefsOfFile(AStore, F) do
      if R.EnclosingSymbolId = AId then Result:= Result + [R];
end;

{ 2.18: a project that lists the units of the RTL has them in its own index, so the call of RaiseLastOSError or TFileStream.Create is
  resolved and no question for the library index. Its body has no `raise EFoo.Create` all the same: the class stands in the contract
  (RaisesByContract) or goes to a helper as an argument (LibraryRaisedClasses).
  2.19: a routine on the way that raises with RaiseOuterException has no raise in the index either (RaisedAsOuter). }
function IndexedRtlRaises(const AStore: ISymbolStore; const ASym: TSymbol; const ATypeName: string): Boolean;
begin
  Result:= False;
  var Seen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    Seen.Add(ASym.Id, True);
    var Frontier: TArray<Int64>:= [ASym.Id];
    for var Hop: Integer:= 1 to CREF_RAISE_MAX_HOPS do { the limit of CalleeRaisesType }
    begin
      var Next: TArray<Int64>:= nil;
      for var Id: Int64 in Frontier do
        for var E: TCallEdge in CallEdgesOf(AStore, Id) do
        begin
          if (E.TargetSymbolId <= 0) or Seen.ContainsKey(E.TargetSymbolId) then Continue;
          if Seen.Count >= CREF_RAISE_MAX_VISITS then Exit; { bounded: report }
          Seen.Add(E.TargetSymbolId, True);
          var Callee: TSymbol:= SymbolOf(AStore, E.TargetSymbolId);
          if TDocFactsBuilder.RaisesByContract(Callee.QualifiedName, ATypeName) then Exit(True);
          if (Callee.ImplStartLine > 0) and (MatchText(ATypeName, LibraryRaisedClasses(AStore, Callee)) or RaisedAsOuter(AStore, Callee, ATypeName)) then
            Exit(True);
          Next:= Next + [E.TargetSymbolId];
        end;
      Frontier:= Next;
    end;
  finally
    Seen.Free;
  end;
end;

{ The routine and the project callees CalleeRaisesType walks: any of their
  unresolved calls, property reads and index accesses may land in the library.
  Asked last, only for a cref nothing else satisfied, and a class the project
  declares is never the library's to raise.
  2.5 DOCDRIFTEXC25 FAIL-CLOSED: with NO library to ask (none attached, or its answer is nil) a class the
  project does not declare cannot be judged -- any routine of the walk that reaches something unresolved may
  raise it -- so the cref is "cannot verify", read as plausible, never as drift. A library that does not
  declare the class still means nothing in it can raise it: the cref drifts. }
function LibraryCalleeRaisesType(const AStore: ISymbolStore; const ASym: TSymbol;
  const ATypeName: string): Boolean;
begin
  Result:= False;
  if IndexedRtlRaises(AStore, ASym, ATypeName) then Exit(True);
  if StoreDeclares(AStore, ATypeName) then Exit;
  var Lib: ISymbolStore:= nil;
  if Assigned(GLibraryLocator) then Lib:= GLibraryLocator();
  if (Lib <> nil) and (not StoreDeclares(Lib, ATypeName)) then Exit;
  var Visited: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var Asked: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var UsesOf: TDictionary<Int64, TArray<string>>:= TDictionary<Int64, TArray<string>>.Create;
  try
    Visited.Add(ASym.Id, True);
    var Frontier: TArray<Int64>:= [ASym.Id];
    for var Hop: Integer:= 0 to CREF_RAISE_MAX_HOPS do
    begin
      var Next: TArray<Int64>:= nil;
      for var Id in Frontier do
      begin
        for var R in UnresolvedCallsOf(AStore, Id) + ShapeRefsOf(AStore, Id) do
        begin
          if Lib = nil then
          begin
            { cannot verify: see the header; a flow statement is no routine and raises nothing }
            if MatchText(R.NameText, ['Exit', 'Break', 'Continue']) then Continue;
            Exit(True);
          end;
          var Key: string:= LowerCase(IntToStr(R.FileId) + '|' + R.ExternalTarget + '|' + R.ReceiverTypeText + '|' + R.ReceiverText + '|' + R.NameText);
          if Asked.ContainsKey(Key) then Continue;
          Asked.Add(Key, True);
          var FileUses: TArray<string>:= nil;
          if (R.FileId > 0) and not UsesOf.TryGetValue(R.FileId, FileUses) then
          begin
            { never nil for a known file: an empty clause still sees System }
            FileUses:= ['System'];
            for var UU in AStore.GetUnitUsesForFile(R.FileId) do FileUses:= FileUses + [UU.UnitName];
            UsesOf.Add(R.FileId, FileUses);
          end;
          if LibraryShapeRaises(Lib, R, ATypeName, FileUses) then Exit(True);
        end;
        for var E in CallEdgesOf(AStore, Id) do
          if (E.TargetSymbolId > 0) and not Visited.ContainsKey(E.TargetSymbolId) then
          begin
            if Visited.Count >= CREF_RAISE_MAX_VISITS then Exit(False); { bounded: report }
            Visited.Add(E.TargetSymbolId, True);
            Next:= Next + [E.TargetSymbolId];
          end;
      end;
      Frontier:= Next;
    end;
  finally
    UsesOf.Free;
    Asked.Free;
    Visited.Free;
  end;
end;

{ SMALL171 1.70.1: the 1-based line of the `<param name="AName">` tag inside the doc
  block ADocStart..ADocEnd of AFilePath; AFallback when the block has no position,
  the file cannot be read, or no line carries the tag (a PasDoc @param, say). }
function ParamTagLine(const AFilePath: string; ADocStart, ADocEnd: Integer;
  const AName: string; AFallback: Integer): Integer;
begin
  Result:= AFallback;
  if (ADocStart <= 0) or (ADocEnd < ADocStart) then Exit;
  var Lines: TArray<string>:= FileLinesCached(AFilePath);
  var Pattern: string:= '<param\s+name\s*=\s*["'']' + TRegEx.Escape(Trim(AName)) + '["'']';
  for var L: Integer:= ADocStart to Min(ADocEnd, Length(Lines)) do
    if TRegEx.IsMatch(Lines[L - 1], Pattern, [roIgnoreCase]) then Exit(L);
end;

class function TDocDrift.Analyze(const AStore: ISymbolStore; const ASym: TSymbol;
  const ADoc: TParsedDoc): TArray<TDocDriftFinding>;
begin
  Result:= Analyze(AStore, ASym, ADoc, TDocFactsRenderOptions.Defaults);
end;

class function TDocDrift.Analyze(const AStore: ISymbolStore; const ASym: TSymbol;  // dl:ok cognitive-complexity@3546, cyclomatic-complexity@3c46, method-too-long@f4a3 -- 673 lines, cyclomatic 82, cognitive 129; one dispatch over the kinds of rules and facts, splitting it is a refactor of its own and adds no clarity
  const ADoc: TParsedDoc; const AOpts: TDocFactsRenderOptions): TArray<TDocDriftFinding>;
var
  Findings  : TList<TDocDriftFinding>;
  Sig       : string                 ;
  ParamList : string                 ;
  SigNames  : TArray<string>         ;
  Groups    : TArray<string>         ;
  Facts     : TDocFacts              ;
  HasReturn : Boolean                ;
  IsCtor    : Boolean                ;
  RetType   : string                 ;
  DocLine   : Integer                ;
  DP        : TDocParam              ;
  DE        : TDocException          ;
  N         : string                 ;
begin
  Findings:= TList<TDocDriftFinding>.Create;
  HasReturn:= False;
  try
    // The doc-comment anchor line (falls back to the decl line if the parsed doc
    // carries no position).
    DocLine:= if ADoc.StartLine > 0 then ADoc.StartLine else ASym.StartLine;

    // Body facts (for the exception-raised check and the fresh facts-block).
    // AIncludeSeeAlso is THREADED, never defaulted here: the fresh block this
    // builds is compared byte-for-byte (whitespace-collapsed) against the block
    // the DOCUMENTER wrote, so the two must be generated under the same options
    // or the comparison measures the option difference instead of drift.
    //
    // v(2026-08-14): THE CAPS ARE THREADED FOR THE SAME REASON, and until today
    // they were not -- this call passed three arguments and took the defaults
    // for the rest, so the comment above was true and the code did not honour
    // it. `docs.max_return_cases` is 6 in the manifest and 20 in the default,
    // so any routine with more than 6 minable return cases deadlocked:
    // `document` wrote a Returns: list capped at 6, this rebuilt one capped at
    // 20, called it stale, and `document` then re-rendered the same 6 and
    // reported "nothing to document". Forever, with no command able to fix it.
    //
    // Found in the wild on DRagLint.Refactor.EnumHelper's Generate, which has
    // exactly this shape -- predicted, and asked to be reproduced, in
    // docs\INBOX-buildfor-defaulted-args-diverge-between-entry-points.md.
    // max_callers (5) and complexity_min (10) happen to equal their defaults
    // today, which is why only return-cases surfaced; that is luck, not design,
    // and is exactly why they are threaded rather than left to match.
    var TFacts0: Int64:= TStopwatch.GetTimeStamp;
    // v(2026-08-24): AExtraStores IS THREADED TOO, and it is the last of these.
    // It was the one field left at nil after the caps were fixed, which meant a
    // block `document --db A --db B` wrote from BOTH stores was rebuilt here
    // from A alone, found to name a caller A cannot see, and reported drifted --
    // permanently, with no command able to clear it. Reproduced by
    // tests\autotest\pending_doc_drift_extra_stores.ps1.
    //
    // AIncludeSince/ABaseDir stay off: <since> is a documenter opt-in that the
    // checker never compares, and ABaseDir is only read when it is on.
    var Opts: TDocFactsRenderOptions:= AOpts.Normalized;
    // v(2026-09-23): AWholeInboundLists is threaded for the same reason, and
    // asked of the SAME stored block the writer asks it of (see
    // TSharedFacts.WantsWholeInboundLists): a reconciled block compared against
    // a capped render would drift for ever over the window alone.
    Facts:= TDocFactsBuilder.Build(AStore, ASym, Opts.Handles, Opts.IncludeSeeAlso, {AIncludeSince=}False,
                                   {ABaseDir=}'', Opts.ExtraStores,
                                   Opts.MaxReturnCases, Opts.MaxCallers,
                                   {AIncludeCalleeRaises=}False,
                                   TSharedFacts.WantsWholeInboundLists(
                                     TSharedFacts.StoredBlockBody(ADoc.Remarks), AStore,
                                     AStore.GetFilePath(ASym.FileId)));
    { Q21 (1.54.1): the same reconciliation the writer makes, on the same block. }
    ReconcileStoredFacts(Facts, ASym, TSharedFacts.StoredBlockBody(ADoc.Remarks), AStore);
    Inc(GFactsBuildTicks, TStopwatch.GetTimeStamp - TFacts0);

    // Findings 1-6 are param/return drift and make sense ONLY for a routine.
    // On a class/interface/record/type-alias/const/var/property/field symbol,
    // EffectiveSignature returns the ancestor/interface heading (e.g. '(TFrame)'
    // or '(TInterfacedObject, ISomeIntf)'), which ExtractParamList/ParseParamNames
    // would otherwise mis-parse as a parameter list -- spuriously firing
    // ddParamMissing per ancestor/interface name. Gate the whole block (both the
    // sig/param/return computation and the finding emission) on routine kinds.
    if ASym.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor] then
    begin
      // C14: comments inside a (split) parameter list are not parameter text --
      // the same helper the writer (TDocumenter.BuildForSymbol) parses with.
      Sig       := SignatureWithoutComments(EffectiveSignature(AStore, ASym), ASym.Name,
                                            AStore.GetFilePath(ASym.FileId), ASym.StartLine);
      ParamList := ExtractParamList(Sig);
      SigNames  := ParseParamNames(ParamList);
      Groups    := SplitParamGroups(ParamList);
      RetType   := ParseReturnType(Sig);

      // HasReturn: index-grounded first (the indexed Signature has no leading
      // 'function' keyword, so SignatureHasReturn misses it and class functions
      // carry skMethod). Facts.ReturnType is the truth; keep the sig/kind checks
      // as a fallback. Same policy as TDocumenter.BuildFor.
      // v(2026-08-10, owner ruling): a CONSTRUCTOR is excluded here, and the
      // exclusion is the whole point. A constructor declares no return type, so
      // Facts.ReturnType is '' and TDocumenter/MergeComment emit no <returns>
      // for it -- while this rule, counting it as value-returning, demanded
      // one. The finding was UNSATISFIABLE BY CONSTRUCTION: no `--apply` or
      // `--fix` run could ever clear it, because the writer has nothing to
      // write. It accounted for 7 of drag-lint's own 13 residual doc-drift
      // findings, every one of them a constructor.
      //
      // The house pattern, once more: a CHECKER and a WRITER disagreeing --
      // here about KIND. The rule was not measuring the documentation, it was
      // measuring its own disagreement with the emitter.
      //
      // What replaces it is rule 5b below: the engine SAYS `constructor` in
      // the managed facts block (see TDocRegions.RenderFactsBlock, beside the
      // `abstract`/`virtual` markers) and the linter verifies THAT -- a claim
      // the writer can actually satisfy. Pinned by
      // tests\autodoc\DLTester DLT.Doc1.CtorBodyless.
      //
      // The exclusion is a SIGNATURE test, not a kind test, and that detail is
      // load-bearing: the parser indexes a constructor as skMethod, so the
      // obvious `ASym.Kind <> skConstructor` guard is dead code that silently
      // changes nothing. SignatureHasReturn is what actually fires here -- it
      // returns True for any declaration whose first word is `function` OR
      // `constructor`, and for a parameterless constructor the indexed
      // Signature is '' so EffectiveSignature falls back to the declaration
      // line, which reads `constructor Create;`.
      //
      // 1.70.1 DOCFIX: the same checker/writer disagreement for the signature-less
      // `external` completion clause (`function InitializeAcl; external ...`). It has
      // no result type of its own (Facts.ReturnType is ''), so the writer emits no
      // <returns>; its contract lives on the full declaration just before it. The
      // checker agrees instead of the writer copying the declaration's result type
      // onto a second block (IsExternalCompletionClause).
      IsCtor   := SignatureIsConstructor(Sig);
      HasReturn:= (Facts.ReturnType <> '')
                  or (RetType <> '')
                  or SignatureHasReturn(Sig)
                  or (ASym.Kind = skFunction);
      HasReturn:= HasReturn and not IsCtor and not IsExternalCompletionClause(ASym);

      // --- 1. ddParamRenamedOrRemoved: a documented <param> not in the sig. ----
      // SMALL171 1.70.1: anchored on the stale tag's own line (ParamTagLine), not on
      // the doc block's first line -- that is the line a reader has to change.
      for DP in ADoc.Params do
        if Trim(DP.Name) <> '' then
          for N in DocParamTagNames(DP.Name) do
            if not NameInArray(N, SigNames) then
              Findings.Add(MakeFinding(ddParamRenamedOrRemoved,
                Format('documented param "%s" not in signature', [N]), False,
                ParamTagLine(AStore.GetFilePath(ASym.FileId), ADoc.StartLine, ADoc.EndLine, DP.Name, DocLine)));

      // --- 2. ddParamMissing: a sig param with no <param> tag. ----------------
      // v(ADP3 T3): REPORT-ONLY, not Fixable, as of this task -- the auto-fix
      // used to add a marker-only <param> STUB (empty of prose); MergeComment's
      // omit-when-empty rule now forbids that categorically (Rule 2: a fresh or
      // missing <param> is NEVER given a skeleton, since no harvester for
      // param descriptions exists, or ever will -- see DRagLint.Doc.Regions'
      // own MergeComment comment). So this finding can no longer be
      // auto-satisfied by ANY fix pass: only a human typing a real
      // description resolves it. Fixable=True here would be a false promise
      // -- a person acting on it via `lint-all --fix` would see the finding
      // survive forever and reasonably conclude the tool is broken. The
      // finding itself stays useful (a real, permanent "this param has no
      // docs" signal for a human), just no longer claims a mechanical fix.
      // v(2026-08-03): do NOT fire on a doc block that is ENTIRELY our own
      // generated output. Auto-Document emits <returns>/<remarks> and, by the
      // deliberate policy above, never a <param> -- so on a purely generated
      // block this rule reported every parameter of every routine, and the tool
      // was grading its own output (225 of 1871 findings on DataCopy, the
      // second-largest rule, none of them actionable).
      // "Drift" means the doc and the code moved APART. A symbol a human never
      // documented has not drifted; that is missing-doc's job, and it already
      // covers it. So require evidence of human authorship -- a <summary>, or at
      // least one <param> already written. The moment either appears, a param
      // with no tag IS real drift and is reported again.
      // v(PHASE A4): "at least one <param> already written" must mean written by
      // a HUMAN. Since PHASE A3 the engine emits a <param> for every signature
      // parameter, so a bare `Length(ADoc.Params) > 0` is now true of a block
      // nothing human ever touched -- which would re-open exactly the defect
      // this gate was added to close on 2026-08-03 (the tool grading its own
      // output). An engine-marked param proves nothing about authorship, so it
      // does not count toward it; a body a human typed does.
      // v162 INT 3b: an `<inheritdoc/>` block takes its <param> / <returns> from
      // the declaration it implements (an interface method), so neither tag is
      // missing there -- 64 false findings on FieldRepo.LookupFacts' 28 methods.
      var InheritsDoc: Boolean:= ContainsText(ADoc.RawBlock, '<inheritdoc');
      var HandWrittenParams: Boolean:= False;
      for DP in ADoc.Params do
        if not TDocRegions.IsManagedDesc(DP.Desc) then
        begin
          HandWrittenParams:= True;
          Break;
        end;
      var HumanAuthored: Boolean:=
        ADoc.HasSummaryTag or HandWrittenParams or
        (not ContainsText(ADoc.RawBlock, AUTO_TOKEN));
      // FPFIX26-5: a summary-only comment documents no parameter at all, so nothing in it disagrees with the
      // signature: 184 of 216 doc-drift findings were such comments. A missing <param> (and, below, a missing
      // <returns>) is drift when the comment already describes at least one parameter.
      var DescribesParams: Boolean:= Length(ADoc.Params) > 0;
      if HumanAuthored and DescribesParams and not InheritsDoc then
        for N in SigNames do
        begin
          var Documented: Boolean:= False;
          for DP in ADoc.Params do
            if DocParamCovers(DP.Name, N) then
            begin
              Documented:= True;
              Break;
            end;
          if not Documented then
            Findings.Add(MakeFinding(ddParamMissing,
              Format('signature param "%s" has no <param> tag', [N]), False, DocLine));
        end;

      // --- 2b. ddParamNoDescription: the tag is THERE but its body is empty. ---
      // User ruling 2026-08-07, after the volume was put to them explicitly.
      //
      // DELIBERATELY OUTSIDE the HumanAuthored gate above, and that is the one
      // place this parts company with ddParamMissing. That gate exists so the
      // tool does not grade its own output. Here, grading its own output is the
      // POINT: since PHASE A3 the engine writes a <param> for every signature
      // parameter and fills the body only where the source carried a comment
      // beside that parameter (ruling D-3 -- structure always, meaning only if
      // the code carries it), so an empty body is the ordinary generated result
      // and the to-do is for a human. Gating it on human authorship would have
      // silenced this on exactly the files it exists to annotate.
      //
      // Only params in the CURRENT signature count: a tag for a parameter that
      // no longer exists is ddParamRenamedOrRemoved's finding, and reporting
      // both would name one stale tag twice.
      for N in SigNames do
        for DP in ADoc.Params do
          if DocParamCovers(DP.Name, N) and (TDocRegions.StripForDisplay(DP.Desc) = '') then
            { 2.18: the tag that `document` wrote itself is not the user's empty tag, and the finding says so }
            Findings.Add(MakeFinding(ddParamNoDescription,
              Format(if TDocRegions.IsEngineOwnedTagText(DP.Desc)
                then 'param "%s" has no description: document wrote this tag and left it empty, because the source says nothing about the parameter. Write in the tag what it is for'
                else 'param "%s" has a <param> tag but no description', [N]), False, DocLine));

      // --- 3. ddParamVolatileMode: var/out param documented as input-only. ----
      // BOUNDED: fires ONLY when the param's ';'-group is var/out AND the <param>
      // desc's FIRST word is 'input'/'in' and no later whole word marks an
      // output (see DescReadsInputOnly). Any other desc leaves it silent.
      for var Item in Groups do
        if GroupIsVolatile(Item) then
          for var GN in GroupParamNames(Item) do
            for DP in ADoc.Params do
              if DocParamCovers(DP.Name, GN) and DescReadsInputOnly(DP.Desc) then
                Findings.Add(MakeFinding(ddParamVolatileMode,
                  Format('var/out param "%s" documented as input-only', [GN]), False, DocLine));

      // --- 4. ddReturnsButNoValue: <returns> on a procedure. -------------------
      // EXEMPT FOR A CONSTRUCTOR, and this exemption is the necessary other
      // half of removing it from HasReturn (rule 5). Without it, this rule
      // would inherit HasReturn = False and start reporting every constructor
      // an author HAD documented with a <returns> as "returns no value" --
      // trading the old unsatisfiable finding for a new false one, on the very
      // declarations whose authors did the most work. The ruling was that a
      // constructor is not graded on <returns> AT ALL; that means in both
      // directions, not just the one that showed up in the counts.
      if (Trim(ADoc.ReturnsText) <> '') and (not HasReturn) and (not IsCtor) then
        Findings.Add(MakeFinding(ddReturnsButNoValue,
          'documented <returns> but the routine returns no value', False, DocLine));

      // --- 5. ddValueButNoReturns: a function with no <returns>. -------------
      // v(ADP3 T3d, register D2 + D3): Fixable is now CONDITIONAL, not the
      // unconditional True it carried since the rule was written.
      //
      // D2 -- the false promise. `--fix` satisfies this finding through
      // TDocumenter.BuildFor -> MergeComment, whose engine-owned <returns>
      // arm emits the tag ONLY when there is a mined return case to put in
      // it (v(ADP3 T3)'s omit-when-empty rule: a <returns> with nothing to
      // say is never written). A function with no minable return site
      // therefore keeps this finding FOREVER, and Fixable=True told a person
      // running `lint-all --fix --apply` otherwise -- the same false promise
      // ddParamMissing was flipped for in v(ADP3 T3). Flipping this one to a
      // flat False was rejected: unlike <param> (which has no harvester and
      // never will), this finding IS mechanically satisfiable whenever a
      // return case is minable, and that path is proven end-to-end by
      // tests\autodoc\run_doc_drift_rule.ps1's 'Lookup: no fixable drift
      // remains' assertion. Deleting a working auto-fix to silence a
      // false promise would be the wrong trade; reporting the promise
      // ACCURATELY is the fix.
      //
      // The two conjuncts mirror the two things MergeComment needs, in the
      // narrow context where this finding fires at all (Trim(ReturnsText) is
      // '', so the tag is either absent or a literally-present empty one):
      //   * not ADoc.HasReturnsTag -- a literally-present, UNMARKED, empty
      //     '<returns></returns>' is a HUMAN's blank slot, which MergeComment
      //     preserves verbatim (ReturnsHandWritten). It re-emits the same
      //     empty tag forever, so no fix exists for that shape. (A MARKED
      //     empty one cannot reach here at all -- see D3 below.)
      //   * Length(Facts.ReturnCases) > 0 -- exactly the emptiness test
      //     MergeComment's own ObservedSuffix applies, which returns '' if
      //     and only if there are no cases.
      // A <returns> nested inside another tag makes HasReturnsTag True while
      // MergeComment's StandaloneReturns view says False, so this
      // under-promises there (reports not-fixable when a fix might exist).
      // Under-promising is the safe direction for a flag whose whole defect
      // was over-promising. That shape cannot reach this line with NON-EMPTY
      // nested text -- the text itself makes Trim(ReturnsText) non-empty -- but
      // an EMPTY nested tag ('<deprecated>dep <returns></returns> tail
      // </deprecated>') DOES reach it, and is exactly the under-promising
      // case: HasReturnsTag is True here, while MergeComment finds no
      // standalone <returns> and would emit one from the mined cases. Reported
      // as report-only rather than as fixable; a human still sees the finding.
      //
      // D3 -- the deliberate ruling on when this rule fires at all. Since
      // v(ADP3 T1) every engine-written <returns> carries AUTO_MARK
      // immediately after its opening tag, and the parser does NOT strip it
      // (ReturnsText keeps the marker text), so Trim(ADoc.ReturnsText) is
      // never '' for a managed tag and this rule silently stopped firing on
      // engine-written returns. That change was unintended but is CORRECT
      // and is hereby kept deliberately: the finding's own claim is "has no
      // <returns> tag", and for a marked tag that claim is factually false --
      // the tag is right there in the source. Firing on it would be a pure
      // false positive on a tag that demonstrably exists, and no fix could
      // clear it either (the marker keeps ReturnsText non-empty on every
      // subsequent run). Pinned by tests\autodoc\run_doc_p3_drift_fixable.ps1.
      // FPFIX26-5: and only for a comment that describes a parameter or holds an EMPTY <returns> slot -- a
      // summary-only comment never promised the tag (see DescribesParams above).
      if HasReturn and (Trim(ADoc.ReturnsText) = '') and not InheritsDoc
         and (DescribesParams or ADoc.HasReturnsTag) then
        Findings.Add(MakeFinding(ddValueButNoReturns,
          'function returns a value but has no <returns> tag',
          (not ADoc.HasReturnsTag) and (Length(Facts.ReturnCases) > 0), DocLine));

      // --- 5b. ddConstructorNotMarked: a constructor's doc does not say so. ---
      // The replacement for the unsatisfiable <returns> demand removed from
      // HasReturn above (see its comment). The owner's ruling: a constructor
      // should not be asked for a return tag it can never have, but its
      // documentation SHOULD identify it as a constructor -- so the engine
      // writes the word and this rule checks for it.
      //
      // The whole RawBlock is searched, not just the managed facts block: an
      // author who wrote "Constructor. Takes ownership of ..." in their own
      // <summary> has already said it, and a rule that ignored their prose to
      // insist on the engine's marker line would be grading OWNERSHIP rather
      // than documentation -- the exact mistake that produced 514 false
      // findings when the <seealso> option differed between checker and
      // writer. Case-insensitive for the same reason: `constructor` (the
      // engine's marker, lowercase like `abstract`/`virtual`) and
      // "Constructor" (an author opening a sentence) are the same claim.
      //
      // FIXABLE: the engine's own facts block carries the marker, so a
      // regenerating `--fix` satisfies this mechanically -- unlike the
      // <returns> demand it replaces, which nothing could satisfy.
      // 2.13: a summary that opens with "Creates ..." has said it as well.
      if IsCtor and (not ContainsText(ADoc.RawBlock, 'constructor'))
        and not TRegEx.IsMatch(ADoc.RawBlock, '<summary>[\s/]*(?:Creates?|Constructs?|Initiali[sz]es?|Builds?|Instantiates?)\b', [roIgnoreCase]) then
        Findings.Add(MakeFinding(ddConstructorNotMarked,
          'constructor documentation does not identify it as a constructor', True, DocLine));

      // --- 6. ddReturnTypeChanged: a <c>Type</c> in <returns> != the sig type. -
      // BOUNDED TWICE. "Has <c> markup" was not a tight enough bound: DocInsight
      // asks for <c> around CROSS-REFERENCES in prose, so a perfectly correct
      //
      //   <returns>The stamp, or the wall-clock <c>DateTimeFileString</c> when
      //   the file cannot be stat'ed.</returns>
      //
      // on a function returning `string` was reported as naming the wrong type.
      // The rule punished exactly the documentation style the convention asks
      // for. It now fires ONLY when the <returns> element IS a bare type name --
      // one <c> token and nothing else but whitespace around it, e.g.
      // `<returns><c>TFoo</c></returns>` -- which is the only shape where
      // reading it as a type claim is justified. Prose, however many <c>
      // cross-references it carries, is never a type claim.
      if HasReturn and (RetType <> '') and (Trim(ADoc.ReturnsText) <> '') then
      begin
        var CToks: TArray<string>:= ExtractCTokens(ADoc.ReturnsText);
        if Length(CToks) = 1 then
        begin
          var Bare: string:= Trim(StringReplace(StringReplace(ADoc.ReturnsText,
            '<c>', '', [rfReplaceAll, rfIgnoreCase]), '</c>', '', [rfReplaceAll, rfIgnoreCase]));
          if SameText(Bare, CToks[0]) and (not SameText(CToks[0], RetType)) then
            Findings.Add(MakeFinding(ddReturnTypeChanged,
              Format('<returns> names type "%s" but the signature returns "%s"', [CToks[0], RetType]),
              False, DocLine));
        end;
      end;
    end;

    // --- 7. ddExceptionNotRaised: <exception cref> not in the body's Raises. ---
    // v(2026-08-10, owner ruling): ONLY graded when the declaration HAS a body.
    // TDocFactsBuilder populates Facts.Raises exclusively inside its
    // `if ASym.ImplStartLine > 0` gate, so for a bodyless declaration --
    // an INTERFACE method above all, but equally an abstract method or a
    // forward -- Facts.Raises is empty BY CONSTRUCTION. The rule was therefore
    // not observing an absent raise; it was observing that it had never
    // looked, and then reporting that as a defect in the documentation.
    //
    // Worse, it fired precisely where the tag is most correct: an interface
    // method's <exception cref> IS the contract its implementors must honour,
    // and the interface is the only place that contract can be stated. Two of
    // drag-lint's own five residual findings were ISymbolStore methods
    // documenting exactly that.
    //
    // The same ImplStartLine test the facts builder uses, deliberately: one
    // notion of "has a body", not two that can drift apart. Pinned by
    // tests\autodoc\DLTester DLT.Doc1.CtorBodyless.
    //
    // v(2026-08-16): when the OWN body does not raise it, resolve callees
    // before reporting -- a one-line delegation raises nothing itself but its
    // <exception cref> is correct. H2 (2026-10-25): up to THREE hops, bounded
    // and cycle-safe. See CalleeRaisesType above for the fail-safe rules and
    // for why the cheap carve-out is not used.
    //
    // E17 (2026-10-26), two more positive facts, both pinned by
    // tests\lint\run_doc_drift_exception_fps.ps1:
    //  * A RE-RAISE (`raise;` or `raise E` of the handler variable) in a handler
    //    that catches the documented class, or catches everything (`on E:
    //    Exception`, an `else` arm, a bare `except` -- MineHandlers names all
    //    three 'Exception'), lets that class escape. The miner records no class
    //    for a bare `raise;`, so ExecAdditiveDDL's
    //    `except on E: Exception do if ... then raise;` was reported for the one
    //    cref its whole contract is about. A narrower handler (`on E: EBar`)
    //    satisfies only an EBar cref; a handler that does not re-raise satisfies
    //    nothing.
    //  * An ENGINE-WRITTEN tag (body starts with AUTO_EXC) that no longer holds is
    //    FIXABLE: the regenerating --fix re-emits an AUTO_EXC tag only while the
    //    body still raises the class (TDocRegions.MergeComment), so it drops this
    //    one. A hand-written tag stays report-only -- a human decides.
    var XEdges: TArray<TCallEdge>:= nil;
    var XEdgesLoaded: Boolean:= False;
    var XHandlers: TArray<TDocHandlerFact>:= nil;
    var XHandlersLoaded: Boolean:= False;
    for DE in ADoc.Exceptions do
      if (Trim(DE.TypeName) <> '') and (ASym.ImplStartLine > 0) then
      begin
        var Raised: Boolean:= False;
        for var RC in Facts.Raises do
          if SameText(RC, DE.TypeName) then
          begin
            Raised:= True;
            Break;
          end;
        if (not Raised)
          and CalleeRaisesType(AStore, ASym, DE.TypeName, XEdges, XEdgesLoaded) then
          Raised:= True;
        if (not Raised) and CallbackArgumentRaises(AStore, ASym, DE.TypeName) then  // dl:ok side-effect-in-short-circuit@a339 -- REVIEWED 2026-12-24 FPHARV27-A: the effect is the file line cache; the last question is asked only when the earlier ones said no
          Raised:= True;
        if not Raised then
        begin
          if not XHandlersLoaded then
          begin
            XHandlers:= TDocFactsBuilder.MineHandlers(AStore, ASym);
            XHandlersLoaded:= True;
          end;
          for var H in XHandlers do
            if H.Reraises and (SameText(H.ExcClass, 'Exception') or SameText(H.ExcClass, DE.TypeName)) then
            begin
              Raised:= True;
              Break;
            end;
        end;
        if (not Raised) and LibraryCalleeRaisesType(AStore, ASym, DE.TypeName) then
          Raised:= True;
        if (not Raised) and RaisedAsOuter(AStore, ASym, DE.TypeName) then
          Raised:= True;
        // 2.4.0 FPFIX24-8 P2-alt: the engine-written `via <routine>` tag, while that call stands.
        if (not Raised) and ViaTagStillHolds(AStore, ASym, DE.Desc) then
          Raised:= True;
        if not Raised then
          Findings.Add(MakeFinding(ddExceptionNotRaised,
            Format('documented <exception cref="%s"> but the body never raises it', [DE.TypeName]),
            StartsStr(AUTO_EXC, TrimLeft(DE.Desc)), DocLine));
      end;

    // --- 8. ddIdentifierGone: a code-marked identifier (in summary/remarks) ----
    // that is no longer a signature param. BOUNDED: only identifiers wrapped in
    // <c>...</c> or <paramref name="..."/> are considered (the author asserted
    // they are code), and only an EXACT match to a name that WAS documented as a
    // param but is no longer in the signature fires -- i.e. a removed param still
    // referenced by code markup in the prose. Plain prose words never trigger it.
    begin
      var GoneNames: TStringList:= TStringList.Create;
      try
        GoneNames.CaseSensitive:= False;
        // A "gone" identifier = a documented param name absent from the signature.
        for DP in ADoc.Params do
          if (Trim(DP.Name) <> '') and (not NameInArray(DP.Name, SigNames)) then
            GoneNames.Add(DP.Name);
        if GoneNames.Count > 0 then
        begin
          var CodeIdents: TArray<string>:=
            ExtractCodeIdents(ADoc.Summary) + ExtractCodeIdents(ADoc.Remarks);
          var Reported: TStringList:= TStringList.Create;
          try
            Reported.CaseSensitive:= False;
            for var CI in CodeIdents do
              if (GoneNames.IndexOf(CI) >= 0) and (Reported.IndexOf(CI) < 0) then
              begin
                Reported.Add(CI);
                Findings.Add(MakeFinding(ddIdentifierGone,
                  Format('prose references code identifier "%s" no longer in the signature', [CI]),
                  False, DocLine));
              end;
          finally
            Reported.Free;
          end;
        end;
      finally
        GoneNames.Free;
      end;
    end;

    // --- 9. ddFactsBlockStale: managed block text != a fresh render. FIXABLE. --
    // Only fires when the doc ACTUALLY carries a managed block (AUTO_BEGIN in the
    // remarks); a doc with no managed block is not "stale", it simply has none.
    if Pos(AUTO_BEGIN, ADoc.Remarks) > 0 then
    begin
      var CurBlock: string:= ExtractManagedBlockBody(ADoc.Remarks, AUTO_BEGIN, AUTO_END);
      // Match MergeComment's OWN IncludeReturns condition EXACTLY -- v(ADP3
      // T1) review fix (finding 2): this used to hand-expand IsManagedDesc's
      // three arms in-line (empty / the TODO sentinel / marker-keyed), which
      // is exactly the duplication that caused THIS unit to silently drift out
      // of sync with MergeComment the first time (the deleted content sniff
      // had a mirrored copy here too -- see this task's earlier fix commit).
      // Call the shared TDocRegions.IsManagedDesc instead of re-deriving the
      // same predicate a second time, so 'TODO: describe.' (and the marker
      // test) has exactly ONE executable home and the two conditions can never
      // diverge again. A symbol whose <returns> is HAND-WRITTEN (IsManagedDesc
      // False) AND that has mined return cases carries a 'Returns:' fact line
      // in its managed block; Render Fresh the same way, else the block would
      // read as perpetually stale.
      var IncludeRet: Boolean:= HasReturn
        and (not TDocRegions.IsManagedDesc(ADoc.ReturnsText))
        and (Length(Facts.ReturnCases) > 0);
      AlignBareLibraryCalls(AStore, ASym, CurBlock, Facts);
      var Fresh   : string:= TDocRegions.RenderFactsBlock(Facts, '', IncludeRet);
      var Raw: TRawBlocks;
      Raw.Stored:= CurBlock;
      Raw.Fresh := Fresh;
      { FPFIX26-5: the same registrations in the spelling of an older engine are not drift }
      CurBlock:= WithPresentWiringSpelling(CurBlock, Fresh);
      Fresh:= WithoutUnclaimedProof(Fresh, CurBlock);
      var KnownCallees: TArray<string>;
      CurBlock:= WithQualifiedCallees(CurBlock, Fresh, KnownCallees);
      // v0.95 Task 4: the compare is STILL a whitespace-normalized byte compare
      // -- TSharedFacts.BlockDrifted degrades to exactly that -- for every
      // unmarked unit, every truncated list, and every block it cannot parse
      // confidently. What it adds is one exemption, and only on a unit that has
      // declared itself `dl:shared`: an INBOUND entry (Called from:/Used by:/
      // Used in units:) that the source records, this index does not render, and
      // whose unit is not in this project's closure at all.
      //
      // Measured 2026-08-13: YADFOT reported 31 'managed facts block is out of
      // date' findings and YADFSetup 34, every one on a unit all three projects
      // compile, while YADF reported 0 on those same files. YADF.Options.
      // ParseEncoding stored a caller in YadfMain.pas -- a unit YADFOT does not
      // compile -- so YADFOT called the block stale and the repair deleted the
      // entry, after which YADF called it stale the other way. Neither index was
      // wrong; each held its own closure truthfully.
      //
      // An entry in FRESH and not in STORED is still drift, unconditionally.
      // That is what records a genuinely new caller, and it is why the WRITER
      // has to merge (Doc.Document.BuildForSymbol) rather than the checker
      // simply forgiving more: forgiveness alone silences the narrow project
      // while the wide one keeps re-adding what the narrow one dropped.
      // REPORTING AND REPAIRING ARE TWO DIFFERENT QUESTIONS, and until now this
      // line answered both with the same literal True.
      //
      // The block above explains why a narrow index and a wide one each call the
      // other's block stale, truthfully. What it did NOT settle is what to OFFER
      // when the narrow one wins the race: the repair deletes the entry, and a
      // finding whose sanctioned fix makes the committed record less true is
      // worse than noise, because the label [FIXABLE] is what invites it.
      //
      // Measured on DataCopy 2026-09-02: 43 such findings over 9 units, one
      // block losing 30 test callers and a `Covered by:` line naming 41 tests.
      // The reporter declined to apply it, which is the only reason the record
      // survived.
      //
      // So: report unconditionally, and offer the fix only where this index can
      // vouch for what the regeneration would delete. Step 2 makes the
      // regeneration itself preserve them; this stops the bleeding first, and is
      // deliberately separable from it.
      //
      // v(1.20.5): a stored line wider than DOC_FACT_MAX_COLS is drift whatever
      // the content says -- see StoredFactLineTooLong. Measured at the
      // declaration line's indent, which reading the file finds; the symbol's
      // column is never less than that indent, so it is the cheap bound that
      // decides whether the file needs reading at all (an unknown column
      // always reads it).
      //
      // v(1.20.6 T5): the indent is Facts.EffectiveDocIndent, the SAME decision
      // the writer makes -- a block directly on its declaration and deeper than
      // it keeps its own indent, so the declaration's column is no longer a
      // bound on it and the file is always read.
      var TooLong: Boolean:=
        StoredFactLineTooLong(ADoc.RawBlock,
          EffectiveIndentWidth(AStore.GetFilePath(ASym.FileId), ASym.StartLine, ADoc.StartLine, ADoc.EndLine));
      // 1.61 DOCDRIFT (PROBE2-EXT row e): the renderer prints
      // ExtractFileName(files.path), whose spelling follows the index
      // argument, so `(uCaller.pas)` and `(UCALLER.PAS)` flip between runs.
      // The set compare already lowercases entries; a WINDOWED list ('+N
      // more') and a duplicated label byte-compare, so file names are folded
      // on both sides first. Guard: run_v161_docdrift_split.ps1 C1/C2.
      // FPFIX23C (2.3): a block whose only drift is `Calls:` entries for library routines the body still
      // calls is current (OnlyLibraryCallsDrift).
      if TooLong or (TSharedFacts.BlockDrifted(FoldFileNameCase(CurBlock), FoldFileNameCase(Fresh), AStore,
           AStore.GetFilePath(ASym.FileId)) and
           not OnlyLibraryCallsDrift(AStore, ASym, CurBlock, Fresh, AStore.GetFilePath(ASym.FileId)) and
           not OnlySiblingSeeAlsoDrift(AStore, ASym, CurBlock, Fresh, KnownCallees)) then
      begin
        var CanVouch: Boolean:=
          not TSharedFacts.RegenerationDropsUnvouchable(CurBlock, Fresh, AStore,
                AStore.GetFilePath(ASym.FileId), ASym.QualifiedName);
        // The message PREFIX stays byte-identical: two runners match it with
        // -like '*managed facts block is out of date*'.
        var Detail: string:= 'managed facts block is out of date';
        if TooLong then
          Detail:= Detail + Format(' -- a line is over %d characters', [DOC_FACT_MAX_COLS]);
        // 2.4.0 FPFIX24-8 P1 (REJUDGE24, O-FP1): a block that names facts in units this index does not hold
        // is a LIMIT of the index, not drift -- report only when the index can vouch for every fact (or the
        // line is over-long, which needs no index), and name the first differing fact.
        if CanVouch or TooLong then
        begin
          if CanVouch then
            Detail:= Detail + FirstStaleFactNote(FoldFileNameCase(CurBlock), FoldFileNameCase(Fresh));
          Findings.Add(MakeFinding(ddFactsBlockStale, Detail, CanVouch, DocLine));
        end;
      end
      { DOCTWICE26: a block that passed only through an FPFIX26-5 exemption -- the tags above it are compared too }
      else if ASym.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor] then
      begin
        var StaleTags: string:= StaleEngineTags(AStore, ASym, ADoc, Opts, HasReturn, Raw);
        if StaleTags <> '' then
        begin
          Findings.Add(MakeFinding(ddFactsBlockStale, 'engine-written tag above the managed facts block is out of date: ' + StaleTags, True, DocLine));
        end;
      end;
    end;

    // --- 10. ddHarvestDrift: a MARKED <summary> vs a fresh harvest. FIXABLE. --
    // v(ADP3 T9): the REPORT half of the harvest refresh/removal rule (plan
    // Task 9 / spec 3.3). MergeComment already performs the rewrite -- an
    // engine-owned <summary> is refilled from AFacts.HarvestedSummary, or
    // omitted entirely once the harvest is '' (v(ADP3 T3)'s omit-when-empty
    // rule) -- so this finding exists to make that overwrite VISIBLE instead of
    // silent. It reports; it does not block. Fixable: True, and honestly so --
    // NOT the false promise ddParamMissing and ddValueButNoReturns were flipped
    // for. The very next `document --apply` satisfies it, which
    // run_doc_p3_harvest_drift.ps1 asserts end-to-end with its 'the drift CLEARS
    // once the refresh/removal is applied' checks. The store-backed
    // `lint-all --fix --apply` path satisfies it too -- same
    // TDocumenter.BuildFor -> MergeComment underneath -- verified by hand on a
    // scratch index when this was written (the finding is emitted with rule id
    // 'doc-drift', the fix refreshes the summary, and a re-run reports nothing);
    // run_doc_drift_rule.ps1 does not yet cover this KIND specifically.
    //
    // OWNERSHIP IS MARKER-KEYED, and the test is the SAME one MergeComment's
    // <summary> arm uses -- TDocRegions.IsEngineOwnedTagText, promoted to a
    // class function by this task for exactly this call. Hand-expanding its two
    // arms here instead is how this unit silently desynced from MergeComment
    // once already (see check 9's own comment). Note it is NOT IsManagedDesc:
    // that one is True for EMPTY text too, which would adopt a human's blank,
    // unmarked <summary></summary> -- the one shape the plan's table says to
    // never touch and never report.
    //
    // WHITESPACE IS COLLAPSED ON BOTH SIDES, for the same reason check 9 does
    // it: EmitTagged re-prefixes a long summary's continuation lines with '///'
    // and the parser flattens them back to spaces, so a raw compare would report
    // drift on a file the engine itself had just written. Neither side is
    // un-escaped -- the harvester XML-escapes the prose it promotes and the doc
    // parser stores tag text verbatim (no entity decoding), so both are already
    // in the same alphabet.
    //
    // NOT REPORTED: a symbol with NO <summary> at all but a harvest available.
    // The next apply will ADD one, which is not "drift" in any of the plan's
    // four rows -- every row is about a summary that already exists.
    if TDocRegions.IsEngineOwnedTagText(ADoc.Summary) then
    begin
      var CurSummary: string:= CollapseAllWhitespace(TDocRegions.StripMark(ADoc.Summary));
      var FreshHarv : string:= CollapseAllWhitespace(Facts.HarvestedSummary);
      // v(SESSION 74): the removal prediction is gated on AUTO_SUM, because
      // that is now exactly when MergeComment actually removes. A bare
      // AUTO_MARK <summary> holding authored words is PRESERVED by apply
      // (ruling D-4), so predicting "it will be REMOVED" for one would be a
      // false finding of the most alarming kind -- it tells a developer their
      // prose is about to be deleted when it is not. TDocRegions.
      // IsEngineSummaryBody rather than a local marker test, for the
      // desync reason this check's own header records.
      if (CurSummary <> '') and (FreshHarv = '')
         and TDocRegions.IsEngineSummaryBody(ADoc.Summary) then
        Findings.Add(MakeFinding(ddHarvestDrift,
          Format('managed <summary> on "%s" has no source comment left to harvest -- ' +
                 'it will be REMOVED (doc has: "%s")', [ASym.QualifiedName, CurSummary]),
          True, DocLine))
      else if (FreshHarv <> '') and (CurSummary <> FreshHarv) then
        Findings.Add(MakeFinding(ddHarvestDrift,
          Format('managed <summary> on "%s" is out of date -- doc has "%s", the source ' +
                 'comment now yields "%s"', [ASym.QualifiedName, CurSummary, FreshHarv]),
          True, DocLine));
    end;

    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end;

end.
