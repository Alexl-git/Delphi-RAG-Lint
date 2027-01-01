unit DRagLint.Doc.Facts;  // dl:ok unit-too-large@aab5 -- REVIEWED 2026-11-22 SLZ-S07: unit-too-large measured 5754 lines (limit 2000), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)

interface

uses
  System.SysUtils, System.Classes,
  System.Generics.Collections, System.Generics.Defaults, System.RegularExpressions,
  DRagLint.Core.Model, DRagLint.Core.Interfaces;

const
  // Display cap for the <seealso> related-symbol list (ADF T4). At most this many
  // <seealso cref> lines are emitted, keeping the managed block terse.
  SEEALSO_CAP = 5;
  // v(ADP1 T3): display cap for the 'Overridden by:' descendant-method list --
  // at most this many are shown; OverriddenByTotal carries the true count so the
  // renderer can add '(+N more)', mirroring CalledFrom's cap discipline.
  OVERRIDDENBY_CAP = 6;

  /// ONE constant, read by BOTH the writer and the checker, and that is the
  /// whole point of it being here rather than a literal on each side.
  ///
  /// The WRITER mines callee raises this many hops away. doc-drift ACCEPTS a cref
  /// justified up to CREF_RAISE_MAX_HOPS (3) hops away (Doc.Drift.CalleeRaisesType;
  /// H2 2026-10-25, a compile-time check there keeps this <= it). If the WRITER ever
  /// walked deeper than the CHECKER accepts, `document` would emit tags that doc-drift then
  /// reports as drift, and `--fix` would delete what `document` just wrote --
  /// a ping-pong the user cannot break, because each half is behaving
  /// correctly by its own lights.
  ///
  /// The checker walking DEEPER than the writer is safe (it accepts what a human
  /// wrote, it never demands it). See run_doc_exception_transitive.ps1 CONTROL-4
  /// (checker bound) and run_doc_exception_transitive_writer.ps1 assertion 3
  /// (writer bound).
  EXCEPTION_VIA_DEPTH = 1;

  /// Display cap on how many callees are NAMED in one <exception cref> body
  /// before the rest are counted as '(+N more)', mirroring CalledFrom's cap
  /// discipline. A plain constant rather than a docs.* knob deliberately: a
  /// knob would live in Manifest.pas, which is inside the extractor's hashed
  /// surface, so adding one would force a full re-parse of every index to buy
  /// a display preference. Measured fan-out on this repo at the time of
  /// writing was 29 declarations with one callee and 1 with two, so 3 is slack.
  MAX_EXCEPTION_VIA = 3;

type
  /// <summary>One signature parameter's harvested MEANING (ruling D-3): the
  /// text of a comment written beside that parameter INSIDE the parameter
  /// list.</summary>
  /// <remarks>
  /// A parameter with no such comment gets NO entry here. That is the
  /// whole of D-3's split: an automatic generator supplies STRUCTURE for every
  /// parameter (the emitter writes a &lt;param&gt; tag regardless) and MEANING
  /// only where the source states it. Nothing in this record is ever
  /// invented.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.MineParamNotes (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.MineParamTypes (DRagLint.Doc.Facts.pas), DRagLint.Doc.Regions.McParamNoteFor (DRagLint.Doc.Regions.pas), DRagLint.Doc.Regions.McParamTypeFor (DRagLint.Doc.Regions.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Facts, DRagLint.Doc.Regions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocParamNote = record
    Name: string;
    Text: string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.FoldUseRows (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.FormatHoverCalledFromLine (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddDistinct (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddEchoRows (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddUseRows (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.ToFactRef (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.Regions.JoinUsedInEntries (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock.IsCertain (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock.JoinRefs (DRagLint.Doc.Regions.pas) ?</para>
  /// <para>Used in units: DRagLint.Doc.Facts, DRagLint.Doc.Regions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocFactRef = record
    Display   : string;   { e.g. 'Unit1.DoThing' }
    Location  : string;   { file name only, e.g. 'U1.pas' -- NO :line (volatile) }
    // v14 (D5): 'certain' | 'ambiguous' | 'unverified' | ''. The renderer marks
    // any value OTHER than 'certain'/'' with a trailing ' ?' (honest uncertainty):
    // 'ambiguous' = resolved to this symbol but >1 candidate on the type chain;
    // 'unverified' = a CALL SITE whose name matches but which has NO call_edges
    // row (receiver untypable). v(ADP3 T3i): "call site" is load-bearing -- a
    // usage ref (read/write/type_use/member-access) is not one, see
    // REF_KIND_CALL in DRagLint.Core.Model.
    Confidence: string;
    /// <summary>The access mode of a 'Used in:' entry: 'r', 'w' or 'rw' (every
    /// site of the member in that routine folded together); '' on every other
    /// list.</summary>
    Mode      : string;
  end;

  /// <summary>The 'Used in (via property X):' list of a getter or setter: the
  /// property accesses that RAN this accessor, for ONE property (wave 148 UP,
  /// spec 2026-09-14-use-edges-design.md sec 8.1 bullet 2).</summary>
  /// <remarks>
  /// Entries holds one entry per enclosing routine, Mode 'r' / 'w' / 'rw',
  /// capped like CalledFrom; EntriesTotal is the distinct count before the cap.
  /// An accessor shared by several properties gets one record per property.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.Facts.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Facts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocUsedInVia = record
    /// <summary>The accessed property's name, e.g. 'Value'.</summary>
    PropertyName: string             ;
    /// <summary>The accessing routines, folded per routine.</summary>
    Entries     : TArray<TDocFactRef>;
    /// <summary>Distinct accessing routines before the cap.</summary>
    EntriesTotal: Integer            ;
  end;

  /// <summary>One mined `raise` with the message literal it was constructed
  /// with, when there is one.</summary>
  /// <remarks>
  /// Message is the FIRST string literal after `.Create(` / `.CreateFmt(`, and
  /// is EMPTY whenever the raise carries no literal the miner is willing to
  /// claim -- a bare `raise E;`, a re-raise, a message built by concatenation
  /// or from a variable. Empty means "no message captured", never "no message
  /// exists": callers must render the class alone in that case, exactly as
  /// they did before messages were mined at all.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.CollectRaiseDetail (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.CollectRaiseDetail.OpenPendingRaiseAt (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.CollectRaiseDetail.SetPendingMessage (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.MineRaisesDetailed (DRagLint.Doc.Facts.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Facts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRaiseDetail = record
    /// <summary>The exception class name as written at the raise site.</summary>
    ExcClass: string;
    /// <summary>The first string literal of the constructor call, unquoted and
    /// with Pascal's doubled '' collapsed. Empty when none was captured.</summary>
    Message : string;
  end;

  /// <summary>One exception a resolved CALLEE raises, attributed to that
  /// callee. The transitive counterpart of TRaiseDetail.</summary>
  /// <remarks>
  /// ViaQName is what makes this reportable rather than merely true: an
  /// &lt;exception cref&gt; on a one-line delegator is otherwise indistinguishable
  /// from one the routine earns itself, and a reader cannot tell where to look
  /// when it turns out to be wrong.
  /// Message carries the callee's own mined literal and is empty on the same
  /// terms as TRaiseDetail.Message -- "no message captured", never "no message
  /// exists".
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises.AddRaise (DRagLint.Doc.Facts.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Facts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCalleeRaise = record
    /// <summary>The exception class the callee raises.</summary>
    ExcClass: string;
    /// <summary>Qualified name of the callee that raises it.</summary>
    ViaQName: string;
    /// <summary>The callee's mined message literal; empty when none.</summary>
    Message : string;
  end;

  /// <summary>One exception handler in a routine body -- an `on` clause, an
  /// `else` arm, or a bare `except` block -- and what its body does, as mined
  /// by TDocFactsBuilder.MineHandlers. The disposition is NOT decided here:
  /// RenderCatches decides it against the configured dialog list, so the
  /// same mined facts render identically for every consumer.</summary>
  /// <remarks>
  /// Calls holds the dotted call chains of the handler body as the source
  /// spells them (`Application.MessageBox`), deduped case-insensitively in
  /// source order; that spelling is what the 'dialog:' witness prints.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Facts.AdvanceOnClause (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.BeginOnClause (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.CloseTopHandler (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.CollectHandlers (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.HandleBodyWord (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.HandleExceptElse (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.HandleStructureWord (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.OpenHandler (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.Facts.PopFrame (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.RecordCall (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.RecordRaise (DRagLint.Doc.Facts.pas) ?,
  /// [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineHandlers (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.RenderCatches (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.RenderCatches.DispositionOf (DRagLint.Doc.Facts.pas) ?</para>
  /// <para>Used in units: DRagLint.Doc.Drift, DRagLint.Doc.Facts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocHandlerFact = record
    /// <summary>The class the handler catches; 'Exception' for an `else` arm
    /// or a bare `except` block, the last segment of a dotted type otherwise.</summary>
    ExcClass  : string;
    /// <summary>True when the body has no statement at all.</summary>
    IsEmpty   : Boolean;
    /// <summary>True on a bare `raise;` or a `raise` of the handler's own variable.</summary>
    Reraises  : Boolean;
    /// <summary>The class of a `raise X.Create(..)` / `raise X(..)` in the body
    /// (a translation); '' when none, or when the class could not be named.</summary>
    RaisesCls : string;
    /// <summary>True when the body raised something that could not be named
    /// (`raise SomeVar;` with no binding): a raise happened, the class is unknown.</summary>
    RaisesUnnamed: Boolean;
    /// <summary>Dotted call chains in the body, source spelling, deduped.</summary>
    Calls     : TArray<string>;
  end;

  /// <summary>Index-grounded facts about one symbol, for the managed
  /// DocInsight remarks block. All lists are capped for display; the *Total
  /// fields carry the true count so the renderer can add '(+N more)'.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Doc.BareCalls.pas) ?, [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]declaration (DRagLint.Doc.Regions.pas) ?, [drag-lint]declaration (DRagLint.Doc.SharedWiring.pas) ?, [drag-lint]declaration (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.Doc.BareCalls.AlignBareLibraryCalls (DRagLint.Doc.BareCalls.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Drift.StaleEngineTags (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Facts.DemoteForeignSummary (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.FormatHoverCalledFromLine (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.HarvestInterfaceComment (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.SetCallNames (DRagLint.Doc.Facts.pas) ?,
  /// [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.Regions.AddBehaviourFactLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.AddClosingFactLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.AddCoreFactLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.AddTouchWiringFactLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.McEmitEngineReturns (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.McMinedRaiseMessage (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocCommentMerger.MergeComment (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocFactsRenderer.FormatPhase2FactLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocFactsRenderer.FormatUsedInLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocFactsRenderer.RenderFactsBlock (DRagLint.Doc.Regions.pas) ?,
  /// [drag-lint]DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocRegions.MergeComment (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocRegions.RenderFactsBlock (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.SharedWiring.ReconcileStoredFacts (DRagLint.Doc.SharedWiring.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas) ?, [drag-lint]DRagLint.Query.ProjectNotes.FillBuildFacts (DRagLint.Query.ProjectNotes.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Doc.BareCalls, [drag-lint]DRagLint.Doc.Document, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Doc.Regions, [drag-lint]DRagLint.Doc.SharedWiring, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.Query.HoverModel, [drag-lint]DRagLint.Query.ProjectNotes</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocFacts = record
    CalledFrom     : TArray<TDocFactRef>;
    Calls          : TArray<string>     ;
    UsedInUnits    : TArray<string>     ;
    Raises         : TArray<string>     ;
    /// <summary>The same raises as Raises, each paired with its message literal
    /// where one was captured. PARALLEL to Raises, deliberately not a
    /// replacement: Doc.Drift.BodyRaises and ddExceptionNotRaised consume
    /// Raises as a deduped set of CLASS NAMES, and widening that would change
    /// what those rules compare.</summary>
    /// <remarks>Not deduped by class: two raises of one class with different
    /// messages are two entries, because the emit side picks the first entry
    /// carrying a message and a dedupe would decide that arbitrarily.</remarks>
    RaisesDetailed : TArray<TRaiseDetail>;
    /// <summary>Exceptions raised by resolved callees EXCEPTION_VIA_DEPTH hops
    /// away, each attributed to the callee that raises it. Sorted by class,
    /// then by callee qualified name.</summary>
    /// <remarks>Filled only when TDocFactsRenderOptions.IncludeCalleeRaises is
    /// set, which `document` does and doc-drift and hover deliberately do not:
    /// the walk reads other symbols' bodies, and paying that on the checker's
    /// per-declaration path would put a cross-file read into every lint-all.
    /// When it IS filled, Raises is widened to the union of own and callee
    /// classes so the emit and repair loops see one set.</remarks>
    CalleeRaises   : TArray<TCalleeRaise>;
    ReturnType     : string             ;
    // v(item1 T8): distinct return-expression RHS strings mined from the
    // function's body via the hover MineReturnExpressions miner (DRagLint.
    // Hover.Returns) -- the SAME pure miner the hover popup uses, so hover
    // and autodoc's <returns> agree. RAW (XML-unescaped); Task 9's emit
    // escapes at render time. Capped at Build's AMaxReturnCases (first-seen
    // order, truncated). Empty for procedures (ReturnType = '') and whenever
    // AMaxReturnCases <= 0 (enumeration disabled -> bare TODO at emit).
    ReturnCases    : TArray<string>     ;
    CalledFromTotal: Integer            ;
    /// <summary>Unverified by-name caller edges the builder REFUSED, one line
    /// each -- '<caller> (<file>): receiver <R> is a <Type>, not <Owner> or a
    /// descendant'.</summary>
    /// <remarks>C14. An unresolved call site whose receiver has a KNOWN declared
    /// type unrelated to the documented method's class is not a caller of it,
    /// so it is left out of CalledFrom and CalledFromTotal and listed here
    /// instead, for the writer to report. Never rendered into a doc block.</remarks>
    SkippedCallers : TArray<string>     ;
    CallsTotal     : Integer            ;
    /// <summary>All names of 'Calls:', sorted; Calls is what is shown of them (SetCallNames).</summary>
    CallNames      : TArray<string>     ;
    /// <summary>The names in CallNames that only a library call without parentheses gives (`T:= Now;`). The index
    /// knows such a call only when it was built with the platform library.</summary>
    BareLibraryCalls: TArray<string>    ;
    UsedInTotal    : Integer            ;
    /// <summary>E-USE-EDGES-PHASE2 (wave 147): the RESOLVED uses of a property
    /// or field, one entry per enclosing routine, Mode 'r' / 'w' / 'rw'.</summary>
    /// <remarks>Filled only for skProperty / skField, only from the moded rows
    /// of FindResolvedCallers (member_accesses, bound usages) -- never from the
    /// name-match bucket. Capped like CalledFrom (docs.max_callers; whole on a
    /// dl:shared unit); UsedInSitesTotal is the distinct count before the cap.
    /// When non-empty the renderer emits 'Used in:' INSTEAD of 'Used by:'
    /// (spec 2026-09-14-use-edges-design.md sec 8.1).</remarks>
    UsedIn          : TArray<TDocFactRef>;
    UsedInSitesTotal: Integer            ;
    /// <summary>Wave 148 UP: the echo rows of a getter/setter routine -- the
    /// property accesses that ran it -- one TDocUsedInVia per property.</summary>
    /// <remarks>Filled for a routine only, from ISymbolStore.FindAccessorEchoUses
    /// on the primary store and (by full qualified name, exactly one match) on
    /// every extra store. Rendered AFTER 'Called from:', which is unchanged.
    /// UsedIn above also takes extra-store moded rows since wave 148.</remarks>
    UsedInVia       : TArray<TDocUsedInVia>;
    // v(ADF T3): ground-truth from the Pascal 'deprecated' DIRECTIVE on the decl
    // (NOT the <deprecated/> doc-comment TAG -- see DRagLint.Parser.DocComments'
    // TParsedDoc.Deprecated for that unrelated concept). Neither Signature nor
    // Modifiers captures the directive (Modifiers is visibility-only, Signature is
    // args+return-type only -- confirmed empirically), so Build falls back to a
    // source-line read at the declaration's StartLine. Deprecated=True whenever the
    // directive is present; DeprecatedMsg holds the optional message string
    // (quotes stripped), '' for a bare 'deprecated;'.
    Deprecated     : Boolean            ;
    DeprecatedMsg  : string             ;
    // v(ADF T4): OPT-IN <seealso> doc-source. The RELATED symbols for the decl,
    // each a REAL indexed qualified name (a resolved outgoing callee UNION a
    // sibling member of the same parent type), deduped, sorted, and capped at
    // SEEALSO_CAP. Populated ONLY when Build's AIncludeSeeAlso is True (the
    // --seealso opt-in); empty otherwise, so RenderFactsBlock emits no <seealso>
    // lines by default. NEVER holds a '?'-tagged/unverified/fabricated name --
    // "related" is a heuristic, but every entry is ground-truth.
    SeeAlso        : TArray<string>     ;
    // v(ADF T5): OPT-IN <since> doc-source. The git commit date (YYYY-MM-DD) of
    // the declaration line, derived via TGitSince.FirstCommitDate. Populated ONLY
    // when Build's AIncludeSince is True (the --since opt-in) AND git CONFIDENTLY
    // attributes the line; '' in every failure mode (no git, untracked file,
    // non-zero exit, unparseable output, exception). NEVER a guessed/stale date
    // -- absence over a wrong fact. Empty by default, so RenderFactsBlock emits no
    // <since> line unless --since was passed and git succeeded.
    Since          : string             ;
    // v(ADP1 T3): cheap fact group -- overrides / overridden-by / implements /
    // overload / virtual+abstract markers. Gathered UNCONDITIONALLY (no opt-in
    // flag, like Deprecated) whenever ASym is method-like (skMethod/
    // skConstructor/skDestructor) with a parent (ASym.ParentId > 0); empty/False
    // for everything else (free routines, types, fields, ...).
    //
    // Overrides: the QUALIFIED NAME of the same-named method on the NEAREST
    // resolved CLASS ancestor (via GetTransitiveAncestors + FindChildSymbolByName
    // -- the same helpers PropTree's ResolveInheritedType uses), or '' when ASym
    // does not override an ancestor method.
    Overrides        : string           ;
    // Overridden by: QUALIFIED NAMES of same-named methods on TRANSITIVE
    // DESCENDANT classes (via FindDescendantNames), capped at OVERRIDDENBY_CAP;
    // OverriddenByTotal carries the true distinct count for the renderer's
    // '(+N more)' suffix (mirrors CalledFrom/CalledFromTotal). Empty when no
    // descendant redeclares the method.
    OverriddenBy     : TArray<string>   ;
    OverriddenByTotal: Integer          ;
    // Implemented by / Extended by: the REVERSE of Implements, and populated
    // ONLY when ASym is itself an INTERFACE. ImplementedBy holds the CLASSES
    // that implement it; ExtendedBy holds the INTERFACES that extend it. Both
    // come from FindDescendantNamesOfKind (NOT FindDescendantNames, which bars
    // interfaces from the walk for the class-picker contract and so cannot see
    // an interface hierarchy at all), capped at OVERRIDDENBY_CAP with the
    // *Total fields carrying the true distinct count for the '(+N more)'
    // suffix -- the same shape as OverriddenBy/OverriddenByTotal above.
    //
    // THE TWO ARE SEPARATE FIELDS, NOT ONE LIST, and that is a decision. A
    // descendant of an interface is either a class you can instantiate or an
    // interface you cannot; merging them would report ISuperWorker as an
    // implementation. Pinned by
    // DLTester DLT.T4fs2.HoverInterfaceImplementors (T3/T3b).
    //
    // ABSENCE IS THE DEFAULT: both stay empty for a non-interface symbol, and
    // for an interface nothing implements. An empty list renders no line at
    // all -- never "Implemented by: (none)", which would read as a measured
    // claim about a corpus the index may simply not cover.
    ImplementedBy     : TArray<string>  ;
    ImplementedByTotal: Integer         ;
    ExtendedBy        : TArray<string>  ;
    ExtendedByTotal   : Integer         ;
    // Implements: the QUALIFIED NAME of a same-named member on a resolved
    // INTERFACE ancestor (NAME-BASED ONLY -- no signature-match helper exists in
    // the index, so this is a heuristic, not a verified interface-method proof;
    // see DetectMethodDirectives'/the gather block's header comment). '' when
    // ASym's class implements no interface declaring the same member name.
    Implements       : string           ;
    // Overload k of n: ASym's 1-based position (by declaration StartLine order)
    // among its same-named siblings under the same parent (via
    // FindAllChildSymbols -- the same helper SeeAlso's sibling walk already
    // uses), and the sibling-set size. OverloadCount stays 0/1 (never rendered,
    // RenderFactsBlock requires > 1) when ASym has no same-named sibling.
    OverloadOrdinal  : Integer          ;
    OverloadCount    : Integer          ;
    // virtual / abstract directive markers: GROUND-TRUTH from a bounded SOURCE
    // PROBE (see DetectMethodDirectives) -- the index has NO abstract signal at
    // all, and TSymbol.IsVirtual (Model.pas) COLLAPSES virtual/dynamic/override
    // into one flag, so neither can be read back from stored symbol data. IsVirtual
    // here is True only for a ROOT virtual/dynamic declaration (the override
    // directive is ALSO present -> Overrides is populated instead, so the two
    // lines are never both emitted for the same decl). IsAbstract is True
    // whenever the 'abstract' directive is present, independent of override.
    IsAbstract       : Boolean          ;
    IsVirtual        : Boolean          ;
    // v(2026-08-10, owner ruling): True when the declaration is a CONSTRUCTOR.
    // Derived from the declaration TEXT via SignatureIsConstructor (see
    // DetectMethodDirectives), NOT from ASym.Kind -- the parser indexes a
    // constructor as skMethod, so the kind cannot answer it.
    //
    // Drives the bare `constructor` marker line in the managed facts block
    // (RenderFactsBlock), which exists because doc-drift no longer demands a
    // <returns> tag a constructor can never have. Writer and checker read this
    // one fact through one function, so they cannot disagree about what a
    // constructor is.
    IsConstructor    : Boolean          ;
    // v(ADP2 T3): the routine's McCabe cyclomatic complexity and implementation
    // body line count, read back verbatim from the index-time symbol_facts row
    // (ISymbolStore.GetSymbolFacts -- see DRagLint.Doc.SymbolFacts.
    // TSymbolFactsAnalyzer.Analyze for how they were computed at index time).
    // RAW values, UNTHRESHOLDED here: Build never drops/zeroes Cyclomatic based
    // on docs.complexity_min -- RenderFactsBlock applies that threshold at
    // RENDER time (see its own comment), so changing complexity_min needs no
    // reindex. Cyclomatic = 0 when the symbol has no symbol_facts row (older
    // index, pre-Phase-2) or the analyzer found no matching defProc; either
    // way RenderFactsBlock's >= threshold naturally omits the line (0 is never
    // >= a positive complexity_min) -- absence over a wrong number.
    Cyclomatic       : Integer          ;
    BodyLoc          : Integer          ;
    // v(ADP2 T4): which of the owning class's OWN (non-inherited) instance
    // fields this routine reads vs. writes, read back verbatim from the
    // index-time symbol_facts row (ISymbolStore.GetSymbolFacts -- see
    // DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze /
    // AnalyzeReadsWrites for the classification rules). RAW PASSTHROUGH, like
    // Cyclomatic/BodyLoc above: the value is ALREADY display-ready (', '-
    // joined, capped at 8 entries, a ' (+N more)' suffix appended when
    // truncated -- see JoinCappedDisplay) because these two columns carry no
    // companion *Total field to defer the cap decision to render time. '' for
    // a free routine (no owning class), an owning class/record with no field
    // children, or an older index with no symbol_facts row -- RenderFactsBlock
    // omits the corresponding side (or the whole line) exactly as it does for
    // every other absent fact.
    ReadsFields      : string           ;
    WritesFields     : string           ;
    /// <summary>v(ADP3 T11): the var/out parameters the routine writes THROUGH,
    /// display-ready as 'AList (var), AReason (out)'. '' when it mutates none,
    /// which is what makes the renderer omit the whole Mutates: line.</summary>
    /// <remarks>RAW PASSTHROUGH of symbol_facts.mutates_params, the same
    /// contract as ReadsFields/WritesFields above -- already ', '-joined, capped
    /// at 8 with a ' (+N more)' suffix (JoinCappedDisplay), so nothing is
    /// re-decided at render time. Complements ReadsFields/WritesFields rather
    /// than overlapping them: those resolve identifiers against the OWNING
    /// CLASS's fields, this one against the routine's own parameter list, so a
    /// free routine is covered too. See DRagLint.Doc.SymbolFacts'
    /// WalkMutatedParams for exactly which write shapes are claimed and which
    /// are deliberately not (an ordinary call's var argument, e.g. SetLength,
    /// and a dot LHS are both absent by design).</remarks>
    MutatesParams    : string           ;
    /// <summary>1.56 B5: what the routine writes on EVERY path that returns normally --
    /// <c>Result</c>, var / out parameters and own fields by name, comma separated in
    /// first-write order. '' when nothing is proven or the index predates 1.56.</summary>
    /// <remarks>RAW PASSTHROUGH of symbol_facts.must_writes (TSymbolFacts.MustWrites). A PROOF
    /// fact, not a display string: uncapped, and absent whenever DRagLint.Doc.SymbolFacts'
    /// AnalyzeMustWrites could not prove the write (a nil write, a partial write, a call's
    /// var argument and a write under <c>with</c> are all left out by design). Not rendered
    /// into the doc comment.</remarks>
    MustWrites       : string           ;
    /// <summary>Purity v2: the stored interprocedural verdict, RAW PASSTHROUGH
    /// of symbol_facts.effect_free (-1 not computed / 0 not proven / 1 proven),
    /// effect_summary and effect_witness. The renderer prints
    /// 'Effect-free (proven)' on 1 and nothing otherwise -- absence is not a
    /// claim (spec 2026-09-15 section 11).</summary>
    /// <remarks>Written by the `purity` resolve stage, never by PutSymbolFacts,
    /// so a per-file reindex that rewrites the row leaves EffectFree at -1 until
    /// the stage runs again. Nothing here re-derives it: the render-time guess
    /// this replaced could not see past the routine's own body, and called a
    /// routine that writes a unit-level global -- or one that merely CALLS such
    /// a routine -- 'Pure'.</remarks>
    EffectFree       : Integer          ;
    /// <summary>The machine-readable effect summary ('g', 'h', 's', 'p&lt;k&gt;',
    /// '?', comma-joined; '' = writes nothing outside itself). Passthrough of
    /// symbol_facts.effect_summary; NULL reads back ''.</summary>
    EffectSummary    : string           ;
    /// <summary>The FIRST blocker, display-ready and translated through the call
    /// site. '' when proven. Passthrough of symbol_facts.effect_witness.</summary>
    EffectWitness    : string           ;
    /// <summary>v22: the routine's declared directives, exactly as
    /// symbols.directives stores them -- canonical lowercase, declaration order,
    /// space-joined ('virtual overload stdcall'). '' when the routine declares
    /// none.</summary>
    /// <remarks>A straight passthrough of the indexed column, NOT a source
    /// probe: that is the whole point of the v22 work. The regex probes that
    /// DetectDeprecated and DetectMethodDirectives run read the declaration
    /// LINE, so they cannot see a directive on a wrapped declaration. Rendered
    /// by FormatPhase2FactLines with '; ' separators, which is the display form
    /// rather than the stored one.</remarks>
    Directives       : string           ;
    /// <summary>v(ADP3 T12): the UI controls/globals the routine touches,
    /// display-ready as 'FPanel, Application'. '' when none was DETECTED.</summary>
    /// <remarks>POSITIVE FINDINGS ONLY. An empty value means "no UI touch was
    /// detected", never "this routine is thread-safe", and no surface may
    /// render it as the latter: the curated base-type list in
    /// DRagLint.Doc.SymbolFacts under-reports by construction, so a
    /// thread-safety claim built on it would be false exactly when it mattered.
    /// RAW PASSTHROUGH of symbol_facts.ui_affinity, the same contract as
    /// ReadsFields/MutatesParams above.</remarks>
    UiAffinity       : string           ;
    /// <summary>v(ADP3 T13): the external surfaces and transaction verbs the
    /// routine reaches, as the stored wire string 'resources|transactions' --
    /// e.g. 'file system, registry|starts, commits'. Either side may be empty
    /// ('file system|', '|starts, commits'); '' when nothing was detected.</summary>
    /// <remarks>CATEGORIES, NEVER CALL SITES: the call site is already in
    /// Calls:, and repeating it here would be two facts that can disagree. RAW
    /// PASSTHROUGH of symbol_facts.touches -- the renderer splits on '|' and
    /// omits an empty side, so the two display lines stay independent while the
    /// column stays single. Positive findings only, like UiAffinity above: '' is
    /// "nothing detected", not "no side effects". It is ALSO one of the five
    /// inputs to the derived Pure line -- see
    /// TDocRegions.FormatPhase2FactLines.</remarks>
    Touches          : string           ;
    /// <summary>v(ADP3 T14): DI/ORM wiring -- '; '-joined 'di:'/'ds:' entries,
    /// e.g. 'di:IFolderService (singleton)'. '' when the symbol is neither
    /// registered nor linked to a relation.</summary>
    /// <remarks>CONTROLLER OVERRIDE, exactly like CoveredBy above: computed
    /// LAZILY here in Build via DRagLint.Doc.SymbolFacts.ComputeWiring, NOT read
    /// back from symbol_facts.wiring, which stays unwritten/reserved. orm_links
    /// is produced by a separate post-index pass, so an index-time value would
    /// be empty on every first index and would afterwards point at symbol ids
    /// that no longer exist -- see ComputeWiring's own header. A pure join over
    /// already-indexed tables; no AST analysis, so a failed parse cannot
    /// suppress it.</remarks>
    Wiring           : string           ;
    // The tests that reach the routine, computed when the facts are built, never read from
    // symbol_facts.covered_by (that column stays empty). Ready to show; '' when none is known.
    // See DRagLint.Doc.CoveredBy.ComputeCoveredBy.
    CoveredBy        : string           ;
    // v(ADP2 T6): DFM event-wiring -- 'ObjectName.EventProp' (e.g.
    // 'Button1.OnClick') when ASym is a published method wired as an event
    // handler in its OWN .pas file's paired .dfm sibling, read back verbatim
    // from the index-time symbol_facts row (ISymbolStore.GetSymbolFacts --
    // see DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze /
    // AnalyzeDfmEvent for how it was computed at index time: a focused
    // extractor, DRagLint.Parser.DFM.ExtractDfmEventBindings, parses the
    // paired .dfm and matches ASym.Name against its (object, event-property,
    // handler) triples). RAW PASSTHROUGH, like Cyclomatic/BodyLoc/
    // ReadsFields/WritesFields above -- already the final display string, no
    // cap/threshold logic needed. '' when ASym has no owning class, has no
    // paired .dfm on disk, is not wired to any On*-property in it, or the
    // index predates Phase 2 Task 6 (no symbol_facts row / older column) --
    // absence over a guessed fact.
    DfmEvent         : string           ;
    // INBOX-report-exceptions-raised-and-handled gap 3: the exceptions this
    // routine HANDLES, one entry per (class, disposition), e.g.
    // 'EConvertError (dialog: ShowMessage); Exception (re-raise)'. Mined
    // from SOURCE at doc time by MineHandlers on the raise miners' own scan
    // state (NOT an index-time symbol_facts column, so no re-parse and no
    // silently-stale rows -- see Doc.SymbolFacts for why that route bites),
    // and rendered by RenderCatches under the caller's TDocHandlesOptions.
    // DISPLAY-READY like DfmEvent: sorted, deduped, capped with a visible
    // '(+N more)'. '' when the body has no try..except at all -- and, as for
    // every mined fact here, '' also when the body could not be read, which
    // is "never looked", not "handles nothing".
    Catches          : string           ;
    // v(ADP2 T7): SQL tables touched -- which tables a routine that builds
    // SQL (string literals) reads (FROM/JOIN) vs. writes (INSERT INTO/
    // UPDATE/'UPDATE OR INSERT INTO'/DELETE FROM), read back verbatim from
    // the index-time symbol_facts row (ISymbolStore.GetSymbolFacts -- see
    // DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze/
    // AnalyzeSqlTables for the extraction pipeline: a NET-NEW, deliberately-
    // not-a-parser literal-concatenation + keyword-anchored table scan --
    // NOT DRagLint.Parser.Sql, which is Firebird DDL over *.sql schema-
    // migration files only and never parses a trigger/procedure body for
    // DML references). RAW PASSTHROUGH, like Cyclomatic/BodyLoc/
    // ReadsFields/WritesFields/DfmEvent above -- already the final display
    // CSVs (', '-joined, capped at 8, a ' (+N more)' suffix when
    // truncated), no cap/threshold logic needed here. '' for either/both
    // when the routine builds no recognizable SQL, its SQL is dynamically
    // assembled (a non-literal operand anywhere in a '+' concatenation), or
    // the index predates Phase 2 Task 7 -- absence over a guessed table.
    SqlReads         : string           ;
    SqlWrites        : string           ;
    // v(ADP2 T8): returned-object ownership -- 'new' (a freshly-constructed
    // object the caller must free), 'borrowed' (a reference the routine does
    // NOT own -- an own-class field or a parameter), 'self', or '' (ABSENCE
    // OVER A WRONG VERDICT: no return site, a disposed Result, ANY
    // unresolved/'unknown' site, a mix of categories across sites, or a
    // 'borrowed'/'self' verdict on a non-reference return type all yield '')
    // -- read back verbatim from the index-time symbol_facts row
    // (ISymbolStore.GetSymbolFacts -- see DRagLint.Doc.SymbolFacts.
    // TSymbolFactsAnalyzer.Analyze/AnalyzeReturnsOwner for the full
    // site-collection + unanimity + object-type-gate ruleset). RAW
    // PASSTHROUGH, like Cyclomatic/BodyLoc/ReadsFields/WritesFields/
    // DfmEvent/SqlReads/SqlWrites above -- already the final stored word, no
    // cap/threshold logic needed; RenderFactsBlock maps 'new' to the fuller
    // 'new (caller owns)' display text at render time.
    ReturnsOwner     : string           ;
    // True when the routine calls ITSELF -- a call_edges self-loop, i.e. an
    // edge out of this symbol whose target is this same symbol id.
    //
    // This is the one caller/callee fact the Calls list DELIBERATELY throws
    // away. That list drops the symbol's own name, for two good reasons stated
    // at its own site: the impl span includes the routine header, whose
    // `Name(` reads as a call to itself, and "Calls: self" says nothing useful
    // anyway. The consequence was that genuine recursion -- which a reader
    // very much wants to know about, because it bounds stack depth and
    // termination -- was invisible in the docs. Stating it as its own fact
    // gives the reader the information without putting a meaningless entry in
    // a list of collaborators.
    //
    // SELF-loops only. MUTUAL recursion (A calls B calls A) needs a cycle walk
    // over call_edges and is deliberately out of scope: this fact is exactly
    // as strong as one edge lookup, and claiming more than that is the kind of
    // over-reach the "absence over wrong" policy exists to prevent.
    //
    // Trustworthy only because B1 landed first. Before arity-aware overload
    // resolution a 2-arg delegator calling its own 3-arg overload produced an
    // edge to ITSELF, so a self-loop meant "recursive OR an overload pair" and
    // this fact would have been wrong on every such pair.
    IsRecursive      : Boolean          ;
    // v(ADP3 T3): the harvested summary text (Task 7 fills this in by mining
    // an adjacent hand-written // comment; until then it is ALWAYS ''). Added
    // in T3 so MergeComment's omit-when-empty guards are real and compile
    // against a genuine field rather than a placeholder -- a fresh/managed
    // <summary> is emitted ONLY when this is non-empty; '' means "nothing to
    // say", so the tag is omitted entirely rather than emitted blank.
    HarvestedSummary : string           ;
    // v(ADP3 T7): the harvested comment's SECOND and later paragraphs, joined
    // by a blank line, already XML-escaped by HarvestText. '' when the source
    // comment was a single paragraph, which is the common case.
    //
    // Rendered inside <remarks> and ABOVE the AUTO_BEGIN facts fence, with
    // AUTO_MARK on its first line so --strip and the drift check can identify
    // exactly these lines. Above the fence, not inside it: the fence is
    // regenerated wholesale every run, and prose sitting inside it would be
    // destroyed by the next regeneration.
    HarvestedRemarks : string           ;
    // v(PHASE A3, ruling D-3): per-parameter MEANING mined from comments inside
    // the declaration's own parameter list. Sparse -- a parameter the source
    // says nothing about simply has no entry, and the emitter then writes its
    // <param> tag with an empty body. See TDocParamNote and MineParamNotes.
    ParamNotes       : TArray<TDocParamNote>;
    // v(2026-08-10, owner ruling): per-parameter DECLARED TYPE, from the indexed
    // signature -- 'const string', 'Boolean = True', 'var TShape'. Text is the
    // rendered qualifier+type, VERBATIM (see TParamDecl in DRagLint.Refactor.
    // DocStub for why it is never re-formatted).
    //
    // Unlike ParamNotes this is DENSE: every declared parameter has an entry,
    // because every declared parameter HAS a type. It is the baseline body of an
    // otherwise-undocumented <param>, so the tag reflects the current situation
    // instead of being an empty shell.
    //
    // The ruling that put it here: "We document all params and documentation has
    // to be current, i.e. delete docs on deleted params, insert on new params
    // with correct types. If any additional prose is present we can include it,
    // but at least we must reflect the current situation." -- and the reason the
    // type is NOT redundant with the declaration one line below is that these
    // comments are also generated into doc/HTML help files, where the parameter
    // table is the deliverable and the signature is not adjacent.
    //
    // ParamNotes still WINS where it has an entry: a human's mined meaning is
    // never replaced by a type name (ruling D-3's "meaning only where the source
    // states it").
    ParamTypes       : TArray<TDocParamNote>;
    // v(ADP3 T4): the documented symbol's OWN kind, copied verbatim from
    // ASym.Kind by Build. Exactly ONE consumer: RenderFactsBlock selects the
    // reference line's VERB from it, via DRagLint.Core.Model.CanBeCallTarget --
    // a callable reads 'Called from:', everything else reads 'Used by:',
    // because a record/class/interface/constant is USED, not called. Nothing
    // else keys off this field, and nothing here restates the kind set: which
    // kinds are callable is owned by CanBeCallTarget's header, the same
    // declaration the CalledFrom gather below already reads.
    //
    // It has to travel on TDocFacts because the renderer is handed AFacts and
    // nothing else -- RenderFactsBlock has no TSymbol, and giving it one would
    // widen a signature four call sites deep for a single enum.
    SymbolKind       : TSymbolKind      ;
  end;

  /// <summary>The options a managed facts block is RENDERED under -- carried as
  /// one value so the documenter that writes a block and the drift checker that
  /// rebuilds it to compare cannot be given different ones.</summary>
  /// <remarks>
  /// WHY A RECORD AND NOT MORE ARGUMENTS. Drift compares a REBUILT block against
  /// the written one byte-for-byte, so any option the two paths do not share is
  /// measured as drift. That has now happened twice. In v(2026-08-14) it was the
  /// caps: `document` wrote a Returns: list capped at the manifest's 6 while the
  /// checker rebuilt one capped at the default 20, called it stale, and
  /// `document` re-rendered the same 6 -- a finding no command could clear. The
  /// caps were threaded, and AExtraStores was left behind, which is the same bug
  /// with a different field: a block documented from two stores is reported as
  /// drifted forever by a checker that only ever opened one.
  /// Passing them as one record is what makes that class of divergence a
  /// compile-time question instead of a per-call-site habit.
  /// A ZEROED RECORD IS NOT A VALID ONE. `Default(TDocFactsRenderOptions)` gives
  /// MaxReturnCases=0 and MaxCallers=0, and 0 means "enumerate nothing" rather
  /// than "use the default" -- so it would silently render an EMPTY block and
  /// call every real one stale. Construct with Make or Defaults, never with
  /// Default(); Normalized() is the backstop for anything that slips through.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]declaration (DRagLint.Doc.Drift.pas) ?, [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]declaration (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.ScanDocs (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DocRenderOptionsFor (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Doc.Drift.StaleEngineTags (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/3 (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc (DRagLint.Lint.DocRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintJobs, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Lint.DocRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocFactsRenderOptions = record
    /// <summary>Compute the &lt;seealso&gt; related set.</summary>
    IncludeSeeAlso: Boolean;
    /// <summary>Additional open stores searched for cross-DB callers; not owned.</summary>
    ExtraStores   : TArray<ISymbolStore>;
    /// <summary>Cap on mined return cases. 0/negative disables enumeration.</summary>
    MaxReturnCases: Integer;
    /// <summary>Cap on listed callers. 0/negative lists none.</summary>
    MaxCallers    : Integer;
    /// <summary>Mine what resolved callees raise, and widen Raises with it.
    /// OFF by default.</summary>
    /// <remarks>Only the WRITER wants this. doc-drift already walks up to three
    /// hops of its own, lazily and only for a cref the own body failed to match, so
    /// turning this on for the checker would move that cost onto every
    /// declaration in every lint-all instead of the few that need it. False is
    /// therefore the safe default in the literal sense: it is the behaviour
    /// every existing caller already had.</remarks>
    IncludeCalleeRaises: Boolean;
    /// <summary>The 'Catches:' knob the block is graded under. Threaded here
    /// for the same reason the caps are: the checker must grade with the
    /// dialog list `document` wrote with, or a configured project reports a
    /// drift no command can clear.</summary>
    Handles: TDocHandlesOptions;
    /// <summary>The documented defaults: seealso on, no extra stores, 20 and 5,
    /// the built-in dialog set.</summary>
    /// <returns><!-- drag-lint:auto type -->TDocFactsRenderOptions</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/3 (DRagLint.Doc.Drift.pas)</para>
    /// <para>Calls: DRagLint.Core.Model.TDocHandlesOptions.Defaults</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Model.TDocHandlesOptions.Defaults"/>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsRenderOptions.Make"/>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsRenderOptions.Normalized"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Defaults: TDocFactsRenderOptions; static;
    /// <summary>Builds an explicit set.</summary>
    /// <param name="AIncludeSeeAlso"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AExtraStores"><!-- drag-lint:auto type -->const TArray&lt;ISymbolStore&gt;</param>
    /// <param name="AMaxReturnCases"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AMaxCallers"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AHandles">The 'Catches:' knob; see the Handles field.</param>
    /// <returns><!-- drag-lint:auto type -->TDocFactsRenderOptions</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DocRenderOptionsFor (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsRenderOptions.Defaults"/>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsRenderOptions.Normalized"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Make(AIncludeSeeAlso: Boolean; const AExtraStores: TArray<ISymbolStore>;
                        AMaxReturnCases, AMaxCallers: Integer;
                        const AHandles: TDocHandlesOptions): TDocFactsRenderOptions; static;
    /// <summary>Self with non-positive caps replaced by the documented defaults,
    /// so a zero-initialised record cannot silently mean "render nothing".</summary>
    /// <returns><!-- drag-lint:auto -->TDocFactsRenderOptions -- Observed: Self.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsRenderOptions.Defaults"/>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsRenderOptions.Make"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Normalized: TDocFactsRenderOptions;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Drift.CallbackArgumentRaises (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.DirectCalleeRaises (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.LibraryRaisedClasses (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.StaleEngineTags (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas), [drag-lint]DRagLint.Query.ProjectNotes.FillBuildFacts (DRagLint.Query.ProjectNotes.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.Doc.Document, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.Query.HoverModel, [drag-lint]DRagLint.Query.ProjectNotes</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocFactsBuilder = class  // dl:ok high-response@3252 -- REVIEWED 2026-11-22 SLZ-S07: high-response measured a response set of 96 (>50), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  public
    /// <summary>Builds the grounded facts for ASym from the index. When
    /// AIncludeSeeAlso is True (the --seealso opt-in), also populates
    /// Result.SeeAlso with the capped related-symbol crefs (resolved callees +
    /// siblings); when False, SeeAlso is left empty. When AIncludeSince is True
    /// (the --since opt-in), populates Result.Since with the git commit date of
    /// the declaration line (via TGitSince, using ABaseDir as the repo root);
    /// '' when git is absent / the line can't be attributed. NO git subprocess
    /// runs unless AIncludeSince is True. Also UNCONDITIONALLY populates the
    /// cheap Overrides/OverriddenBy/Implements/Overload/IsAbstract/IsVirtual
    /// fact group (v(ADP1 T3)) whenever ASym is method-like (skMethod/
    /// skConstructor/skDestructor) with a parent; see each TDocFacts field's own
    /// comment for how it is derived.</summary>
    /// <param name="AStore">Open symbol store to query; not owned. Must not be nil.</param>
    /// <param name="ASym">The symbol to document.</param>
    /// <param name="AHandles">The 'Catches:' knob (docs.dialog_routines /
    /// docs.max_handles), resolved by the CALLER from the manifest. REQUIRED and
    /// placed before the defaulted parameters on purpose: a renderer that could
    /// omit it would silently render with a different dialog list than
    /// `document` wrote with, and that is exactly the writer/checker divergence
    /// the shared walk in MineCalleeRaises exists to prevent.</param>
    /// <param name="AIncludeSeeAlso">Opt-in: compute the &lt;seealso&gt; related set. Default False.</param>
    /// <param name="AIncludeSince">Opt-in: derive the git &lt;since&gt; date. Default False.</param>
    /// <param name="ABaseDir">Repo root for the git &lt;since&gt; lookup; '' -&gt; the file's own directory. Default ''.</param>
    /// <param name="AExtraStores">Additional index stores searched ONLY for name-based
    /// callers/used-in units, so cross-DB callers surface; nil/empty = single-store. Default nil.</param>
    /// <param name="AMaxReturnCases">Cap on Result.ReturnCases (v(item1 T8)): at most
    /// this many distinct mined return expressions are kept (first-seen order,
    /// truncated). 0 or negative disables enumeration entirely (ReturnCases stays
    /// empty). Default 20.</param>
    /// <param name="AMaxCallers">Cap on Result.CalledFrom (v(ADP1 T1)): at most
    /// this many distinct resolved/unverified callers are kept (same first-seen
    /// order as the underlying dedupe), truncated; Result.CalledFromTotal always
    /// carries the true distinct count so the renderer can add '(+N more)'. 0 or
    /// negative shows no callers (CalledFrom stays empty, total unaffected).
    /// Default 5.</param>
    /// <param name="AIncludeCalleeRaises"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <param name="AWholeInboundLists">True renders the INBOUND lists (CalledFrom,
    /// UsedInUnits) whole -- neither AMaxCallers nor the Used-in-units display cap
    /// applies -- exactly as a unit marked `dl:shared` always is. The writer and the
    /// checker pass TSharedFacts.WantsWholeInboundLists here, so a block that is
    /// reconciled across projects is never built from a window. Default False.</param>
    /// <returns><!-- drag-lint:auto -->TDocFacts -- Observed: Default(TDocFacts).</returns>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), DRagLint.Doc.Drift.StaleEngineTags (DRagLint.Doc.Drift.pas), DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas) (+1 more)</para>
    /// <para>Calls: Copy, Default, DRagLint.Core.Interfaces.ISymbolStore.FindAccessorEchoUses, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNamesOfKind, DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.FindUnresolvedNameCallers, DRagLint.Core.Interfaces.ISymbolStore.GetCallEdgesFromSymbol (+83 more)</para>
    /// <para>Complexity: 97 (cyclomatic, outer body), 1262 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAccessorEchoUses"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNamesOfKind"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const AStore: ISymbolStore; const ASym: TSymbol;
      const AHandles: TDocHandlesOptions;
      AIncludeSeeAlso: Boolean = False; AIncludeSince: Boolean = False;
      const ABaseDir: string = ''; const AExtraStores: TArray<ISymbolStore> = nil;
      AMaxReturnCases: Integer = 20; AMaxCallers: Integer = 5;
      AIncludeCalleeRaises: Boolean = False; AWholeInboundLists: Boolean = False): TDocFacts;

    /// <summary>Mines every exception HANDLER in ASym's own body -- each `on`
    /// clause, each `else` arm (as Exception) and each bare `except` block with
    /// no `on` at all (also as Exception, the implicit catch-all) -- with what
    /// its body does: whether it re-raises, what it raises instead, and which
    /// routines it calls. INBOX-report-exceptions-raised-and-handled gap 3.</summary>
    /// <param name="AStore">Open symbol store, used only to resolve ASym's file path. Must not be nil.</param>
    /// <param name="ASym">The routine whose implementation body is scanned.</param>
    /// <returns>One entry per handler in source order, NOT deduped and NOT
    /// sorted -- RenderCatches does both. Empty when ASym has no body, or when
    /// its source cannot be read: "never looked", never "handles nothing".</returns>
    /// <remarks>
    /// A TEXT scan on the same TBodyScanState the raise miners use, so the
    /// three cannot disagree about what is a comment, a string literal or a
    /// wrapped `on E:` binding. It is NOT lifted from
    /// TAstChecker.CheckSwallowedExcept, which was read first: that one runs
    /// over the tree-sitter AST of a whole FILE at lint time and yields
    /// findings, not per-routine facts, and the doc pipeline has no tree at
    /// doc time -- only the memoised source lines. Two detectors, stated.
    /// WHAT IT WILL NOT CLAIM: a handler inside a nested routine (a different
    /// symbol); a handler whose `try` opens inside a comment; anything at all
    /// about a try..finally. A nested try..except INSIDE a handler contributes
    /// its own handlers at the same level; its statements are attributed to
    /// the INNERMOST open handler only, and the rendering does not nest.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Facts.CloseTopHandler, DRagLint.Doc.Facts.CollectHandlers, DRagLint.Doc.Facts.MakeRaiseFactoryClassResolver, DRagLint.Doc.Facts.MakeRaiseNameKindResolver, DRagLint.Doc.Facts.SourceLines, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.Math.Min/2</para>
    /// <para>Returns: nil; Acc.ToArray</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Facts.CloseTopHandler"/>
    /// <seealso cref="DRagLint.Doc.Facts.CollectHandlers"/>
    /// <seealso cref="DRagLint.Doc.Facts.MakeRaiseFactoryClassResolver"/>
    /// <seealso cref="DRagLint.Doc.Facts.MakeRaiseNameKindResolver"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MineHandlers(const AStore: ISymbolStore; const ASym: TSymbol): TArray<TDocHandlerFact>;

    /// <summary>Renders MineHandlers' output as the 'Catches:' display string:
    /// one entry per (class, disposition), ordered by class name then
    /// disposition (case-insensitive), capped at AOpts.MaxHandles with a visible
    /// '(+N more)'. '' when there is nothing to say.</summary>
    /// <param name="AHandlers">The mined handlers, any order.</param>
    /// <param name="AOpts">The dialog list and the cap; see TDocHandlesOptions.</param>
    /// <returns>e.g. 'EConvertError (dialog: ShowMessage); Exception (re-raise)'.</returns>
    /// <remarks>
    /// One disposition per handler, first match wins, in this order:
    /// 're-raise' (a bare `raise;` or `raise` of the handler's own variable);
    /// 'raises X' (the handler raises a DIFFERENT class -- a translation, which
    /// the plan's four dispositions did not cover and which "swallowed" would
    /// misdescribe); 'dialog: name' (a call whose last dotted segment is on
    /// AOpts.DialogRoutines, the witness spelled as the source spells it);
    /// 'empty' (no statement); else 'swallowed'.
    /// SORTED AND DEDUPED, not incidentally: the line lands in the doc-drift
    /// population, and an order that could change between runs would make
    /// `document --apply` rewrite the same file forever.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
    /// <para>Calls: DRagLint.Doc.Facts.TDocFactsBuilder.RenderCatches.DispositionOf, LastDottedSegment, SameText, System.Generics.Collections.TArray.Sort/2, System.SysUtils.CompareText/2, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsBuilder.RenderCatches.DispositionOf"/>
    /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
    /// <seealso cref="System.SysUtils.CompareText"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RenderCatches(const AHandlers: TArray<TDocHandlerFact>;
      const AOpts: TDocHandlesOptions): string;

    /// <summary>Mines the exception class names raised directly in ASym's own
    /// body, deduped and case-insensitive. This is the same miner Build uses to
    /// populate TDocFacts.Raises, exposed so the doc-drift rule can ask the same
    /// question of a CALLEE without building that callee's whole fact set.</summary>
    /// <param name="AStore">Open symbol store, used only to resolve ASym's file path. Must not be nil.</param>
    /// <param name="ASym">The symbol whose body is scanned.</param>
    /// <returns>Raised class names; empty when ASym has no body, or when its
    /// source cannot be read.</returns>
    /// <remarks>
    /// Deliberately ONE routine, not two: Build and the transitive
    /// exception-cref check must never disagree about what "the body raises"
    /// means. Costs a memoised source read plus a line scan of the body.
    /// A re-raise through the handler variable (`on E: EFoo do raise E`)
    /// names the handler's declared TYPE; a bare `raise Var` with no such
    /// binding names nothing; `raise Unit.Class.Create` names the class.
    /// See ResolveRaiseClass in the implementation for the four shapes.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.CallbackArgumentRaises (DRagLint.Doc.Drift.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Facts.CollectRaiseClass, DRagLint.Doc.Facts.MakeRaiseFactoryClassResolver, DRagLint.Doc.Facts.MakeRaiseNameKindResolver, DRagLint.Doc.Facts.SourceLines, System.Classes.TStringList.Create/0, System.Classes.TStringList.SetCaseSensitive, System.Classes.TStringList.SetSorted, System.Classes.TStrings.ToStringArray, System.Math.Min/2</para>
    /// <para>Returns: nil; RaiseSet.ToStringArray</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Facts.CollectRaiseClass"/>
    /// <seealso cref="DRagLint.Doc.Facts.MakeRaiseFactoryClassResolver"/>
    /// <seealso cref="DRagLint.Doc.Facts.MakeRaiseNameKindResolver"/>
    /// <seealso cref="DRagLint.Doc.Facts.SourceLines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MineRaises(const AStore: ISymbolStore; const ASym: TSymbol): TArray<string>;
    /// <summary>The same body scan as MineRaises, but keeping the message
    /// literal each raise was constructed with.</summary>
    /// <param name="AStore">Store used to resolve the symbol's file path.</param>
    /// <param name="ASym">The routine whose implementation body is scanned.</param>
    /// <returns>One entry per `raise` site, in source order, NOT deduped.
    /// Empty when the symbol has no body -- the same "never looked" state
    /// MineRaises returns, and callers must not read it as "raises nothing".</returns>
    /// <remarks>
    /// PARALLEL TO MineRaises, NOT A WIDENING OF IT. Doc.Drift.BodyRaises and
    /// ddExceptionNotRaised consume MineRaises as a deduped, case-insensitive
    /// SET of class names; changing that shape would change which findings
    /// those rules produce. This routine exists so the message can be mined
    /// without touching them.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.LibraryRaisedClasses (DRagLint.Doc.Drift.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises.Harvest (DRagLint.Doc.Facts.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Facts.CollectRaiseDetail, DRagLint.Doc.Facts.MakeRaiseFactoryClassResolver, DRagLint.Doc.Facts.MakeRaiseNameKindResolver, DRagLint.Doc.Facts.SourceLines, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.Math.Min/2</para>
    /// <para>Returns: nil; Acc.ToArray</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Facts.CollectRaiseDetail"/>
    /// <seealso cref="DRagLint.Doc.Facts.MakeRaiseFactoryClassResolver"/>
    /// <seealso cref="DRagLint.Doc.Facts.MakeRaiseNameKindResolver"/>
    /// <seealso cref="DRagLint.Doc.Facts.SourceLines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MineRaisesDetailed(const AStore: ISymbolStore; const ASym: TSymbol): TArray<TRaiseDetail>;
    /// <summary>What ASym's resolved callees raise, EXCEPTION_VIA_DEPTH hops
    /// away, attributed to the callee that raises each one.</summary>
    /// <param name="AStore">Open store; used to resolve edge targets and read
    /// callee bodies.</param>
    /// <param name="ASym">The calling symbol.</param>
    /// <param name="AEdges">ASym's outbound call edges, already loaded by the
    /// caller. Passed in rather than queried here so the two callers can each
    /// keep the load they already do -- the checker loads lazily, Build loads
    /// once -- instead of this adding a third query per symbol.</param>
    /// <param name="ASkipCaught">True (the WRITER) leaves out a raise whose
    /// call site sits in the protected part of a try-except of ASym that
    /// swallows it: a bare `except`, an `else` arm, `on [E:] Exception`, or
    /// `on` the exact class, with no `raise` anywhere in the except part.
    /// False (the default; the CHECKER) keeps every callee raise, so doc-drift
    /// still accepts a hand-written cref the callee justifies.</param>
    /// <returns>Callee-attributed raises, sorted by class then callee qualified
    /// name; empty when nothing resolves. Empty means "found nothing", and as
    /// everywhere else in this unit it must not be read as "raises nothing".</returns>
    /// <remarks>
    /// THE SHARED WALK. This is the same traversal Doc.Drift.CalleeRaisesType
    /// used to implement privately, extracted so the WRITER and the CHECKER
    /// cannot drift apart: before this existed, doc-drift accepted a
    /// callee-justified cref that `document` would never write, and the two
    /// halves of one feature disagreed silently for months.
    /// FAIL-SAFE IN ONE DIRECTION ONLY, unchanged from the checker's original:
    /// an unresolved edge (TargetSymbolId = 0, i.e. RTL or cross-DB), a
    /// vanished row, and a bodyless callee all contribute NOTHING rather than
    /// contributing "raises nothing". Absence of information is never evidence.
    /// ONE EXCEPTION, by contract rather than by absence (owner ruling D2,
    /// 2026-10-25): an unresolved call whose text names RaiseLastOSError,
    /// RaiseLastWin32Error, Win32Check or CheckOSError (bare or qualified by
    /// System.SysUtils) contributes EOSError via that RTL routine. Abort and
    /// OleCheck are deliberately NOT in the table.
    /// A self-edge contributes nothing -- a routine cannot justify its own cref
    /// by recursing -- but is not discarded, because it is also how a call to
    /// an overload SIBLING presents. The overload arm is bounded to the same
    /// ParentId AND FileId: it is the one place this walk can attribute a raise
    /// to a routine that did not make it, so it must not reach across units and
    /// collect unrelated routines that merely share a name.
    /// SORTED, and not incidentally: GetCallEdgesFromSymbol has no ORDER BY, so
    /// an unsorted result would reorder between runs and `document --apply`
    /// would rewrite the same file forever.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Drift.DirectCalleeRaises (DRagLint.Doc.Drift.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
    /// <para>Calls: CatchSpansOf, CaughtAt, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetUnresolvedCallsFromSymbol, DRagLint.Doc.Facts.KnownOsRaiser, DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises.AddRaise, DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises.EnsureSites, DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises.Harvest, Int64 (+8 more)</para>
    /// <para>Returns: nil; Acc.ToArray</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 120 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnresolvedCallsFromSymbol"/>
    /// <seealso cref="DRagLint.Doc.Facts.KnownOsRaiser"/>
    /// <seealso cref="DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises.AddRaise"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MineCalleeRaises(const AStore: ISymbolStore; const ASym: TSymbol;
      const AEdges: TArray<TCallEdge>; ASkipCaught: Boolean = False): TArray<TCalleeRaise>;
    /// <summary>True when the RTL routine raises the class by its contract: RaiseLastOSError and the others of that table, EOSError.</summary>
    /// <param name="AQualifiedName">Qualified name of the called routine.</param>
    /// <param name="AExcClass">Exception class without its unit.</param>
    /// <returns>False for every other routine or class.</returns>
    /// <remarks>For a project that has the RTL units in its own index, where such a call is resolved. Pure.</remarks>
    class function RaisesByContract(const AQualifiedName, AExcClass: string): Boolean;
  end;

/// <summary>Per-section cost of every TDocFactsBuilder.Build call so far, as two
/// printable lines. Diagnostic only; read by the DRAGLINT_PROFILE doc-drift
/// breakdown and (v152 HOVERCAP) by `hover --format md|json` under DRAGLINT_PROFILE.</summary>
/// <returns><!-- drag-lint:auto type -->string</returns>
/// <remarks>
/// Build runs once per declaration and dominates both `document` and
/// the doc-drift rule, and its cost is NOT where two successive guesses put it
/// -- hence per-section accumulation rather than argument.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Hover.DoHover (DRagLint.CLI.Hover.pas), DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas)</para>
/// <para>Calls: DRagLint.Doc.Facts.DocFactsBuildProfile.Per, DRagLint.Doc.Facts.DocFactsBuildProfile.S, System.SysUtils.Format/2</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Doc.Facts.DocFactsBuildProfile.Per"/>
/// <seealso cref="DRagLint.Doc.Facts.DocFactsBuildProfile.S"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DocFactsBuildProfile: string;

/// <summary>Forgets every run-level memo TDocFactsBuilder.Build keeps per (store
/// instance, id): the overload tag, the see-also sibling lists, the routine name
/// counts and the C14 receiver lookups.</summary>
/// <remarks>
/// 151 CF; 1.66 INPROC. The memo keys carry the store's identity (a generation number
/// held through a [Weak] reference), not its address, so a store opened where a freed one
/// lived never reads the old one's answers, and a dead store's memos are dropped when the
/// next store is first seen. This call is now only for memory: DRagLint.CLI.Run calls it
/// after every command, and a long-lived host (the LSP) may call it when it reopens its
/// stores. Not thread-safe: call it from the thread that runs Build.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.DoDocument (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.RunAndCleanUp (DRagLint.CLI.pas), DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.IndexStateFor (DRagLint.LSP.Server.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Doc.Facts.ClearMemoTables, System.Generics.Collections.TList.Clear</para>
/// <seealso cref="DRagLint.Doc.Facts.ClearMemoTables"/>
/// <seealso cref="System.Generics.Collections.TList.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ClearDocFactsMemos;

/// <summary>Starts a fresh record of the source files the fact builders read
/// (every path SourceLines is asked for, cache hits included).</summary>
/// <remarks>
/// 152b DOCU. The facts of one declaration are mined from OTHER files too -- a
/// callee's body for its exception tags -- at that file's INDEXED line range,
/// read from the file AS IT IS NOW. When an earlier `document --apply` rewrote
/// that file and the index was not refreshed, the range lands on other text.
/// The `document` verbs call this before building, then compare
/// SourceFilesRead with the files the index reports changed. Not thread-safe:
/// call it from the thread that runs Build.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.DoDocument (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), DRagLint.Doc.Drift.Kept (DRagLint.Doc.Drift.pas) (+2 more)</para>
/// <para>Calls: System.Classes.TStringList.Clear</para>
/// <seealso cref="System.Classes.TStringList.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ResetSourceFilesRead;

/// <summary>The distinct source paths read since the last ResetSourceFilesRead,
/// in the stored form the store handed out, sorted case-insensitively.</summary>
/// <returns>Empty when nothing was read since the reset.</returns>
/// <remarks>
/// Not thread-safe, as ResetSourceFilesRead.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.RescanTamperedFacts (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.StaleFactSources (DRagLint.CLI.DocVerbs.pas), DRagLint.Doc.Drift.Kept (DRagLint.Doc.Drift.pas), DRagLint.Lint.DocRules.StaleCalleeReads (DRagLint.Lint.DocRules.pas)</para>
/// <para>Calls: System.Classes.TStrings.ToStringArray</para>
/// <para>Returns: GSrcFilesRead.ToStringArray</para>
/// <seealso cref="System.Classes.TStrings.ToStringArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SourceFilesRead: TArray<string>;

/// <summary>Counts APaths as read since the last ResetSourceFilesRead (2.0 LINTSPEED): a caller that answers from
/// a kept result instead of mining again passes the files that result was read from.</summary>
/// <param name="APaths">Paths as SourceFilesRead returned them.</param>
/// <remarks>Not thread-safe, as ResetSourceFilesRead.</remarks>
procedure NoteSourceFilesRead(const APaths: TArray<string>);

/// <summary>Opens a facts run memo on this thread (2.2 PERF22A): until EndFactsRunMemo the raise miners'
/// name lookups (is `raise F(..)` a cast or a factory call, and which class does a factory return) read each
/// name from a store once and keep what they need of the answer, and Build's class-relation reads (a method's
/// parent, its ancestors, siblings and descendant classes) are read once per store and class. Whether a routine
/// name is unique in a store is read once per store and name (2.6 LINTPERF26).</summary>
/// <remarks>The store must not change while the memo is open; TDocDrift.BeginRunMemo opens it for one
/// doc-drift run, where the index is read-only. Without an open memo every lookup reads the store, as before.
/// Per thread; a second Begin drops what the first kept.</remarks>
procedure BeginFactsRunMemo;

/// <summary>Closes the facts run memo of this thread and frees what it kept; harmless when none is open.</summary>
procedure EndFactsRunMemo;

/// <summary>Store reads made by the raise miners' name lookups on this thread since ResetRaiseNameLookups
/// (a test seam, 2.2 PERF22A).</summary>
/// <returns>The number of FindSymbolsByExactName calls the two raise-name resolvers issued.</returns>
function RaiseNameLookups: Integer;

/// <summary>Sets RaiseNameLookups of this thread back to zero.</summary>
procedure ResetRaiseNameLookups;

/// <summary>Store reads made by Build's class-relation group (parent, ancestors, siblings, descendant names and
/// their symbols) on this thread since ResetClassRelationReads (a test seam, 2.2 PERF22A).</summary>
/// <returns>The number of those reads that went to a store, not to the facts run memo.</returns>
function ClassRelationReads: Integer;

/// <summary>Sets ClassRelationReads of this thread back to zero.</summary>
procedure ResetClassRelationReads;

/// <summary>Store reads made on this thread by Build's "is this routine name unique?" test (the gate of the
/// unresolved-name callers) since ResetLeafNameReads (a test seam, 2.6 LINTPERF26).</summary>
/// <returns>The number of those reads that went to a store, not to the facts run memo.</returns>
function LeafNameReads: Integer;  // dl:ok unused-public-symbol@482f -- REVIEWED 2026-12-24 FPMERGE26: test seam of the run memo, called by DLT.V260lintperf26.RunMemos

/// <summary>Sets LeafNameReads of this thread back to zero.</summary>
procedure ResetLeafNameReads;  // dl:ok unused-public-symbol@3efa -- REVIEWED 2026-12-24 FPMERGE26: test seam of the run memo, called by DLT.V260lintperf26.RunMemos

/// <summary>True when pSym is the signature-less `external` completion clause of a routine declared in
/// full just before it (`function InitializeAcl; external advapi32 name 'InitializeAcl';`).</summary>
/// <param name="pSym">An indexed symbol; any kind.</param>
/// <returns>True for a function/procedure whose indexed Signature is empty and whose directives name
/// `external` but not `overload`; False otherwise.</returns>
/// <remarks>
/// The clause is the SAME routine as its declaration, not an overload, and carries no parameter
/// list or result type of its own: the contract is documented once, on the full declaration. The doc
/// writer therefore does not count it in "Overload k of n" (nor in a caller's /arity tag), and doc-drift
/// does not demand a &lt;returns&gt; on it (1.70.1 DOCFIX, ORM3 COMMON uPipesBase). A real overload
/// carries the `overload` directive, and a parameterless function still has its `: T` result in the
/// Signature, so neither matches. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), DRagLint.Doc.Facts.RoutineNameCount (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
/// <para>Calls: System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/2</para>
/// <para>Returns: False; HasExternal</para>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsExternalCompletionClause(const pSym: TSymbol): Boolean;

  /// <summary>Applies the display cap: a list of ATotal items shows all of them
  /// UNLESS ATotal > 15, in which case only the first 10 are kept and the caller
  /// appends '(+N more)' with N = ATotal - 10. Returns how many to display.</summary>
  /// <param name="ATotal"><!-- drag-lint:auto type -->Integer</param>
  /// <returns><!-- drag-lint:auto -->Integer -- Observed: if ATotal &gt; 15 then 10.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Doc.Facts.SetCallNames (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
  /// <para>Effect-free (proven)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function DocDisplayCount(ATotal: Integer): Integer;

  /// <summary>Sets the callees of a facts record: the whole list, the part 'Calls:' shows and the total.</summary>
  /// <param name="AFacts">Changed: CallNames, Calls, CallsTotal.</param>
  /// <param name="ANames">The names in the order they are shown.</param>
  procedure SetCallNames(var AFacts: TDocFacts; const ANames: TArray<string>);

  /// <summary>THE one indent decision for a managed doc block: the leading
  /// whitespace every `///` line the engine writes for a declaration carries.
  /// The writer (Doc.Document) and the checker (Doc.Drift) both call this, so
  /// they cannot disagree about where a block sits -- if they did, doc-drift
  /// would never settle (the 1.20.5 lesson).</summary>
  /// <param name="ALines">The whole source file, one entry per physical line
  /// (1-based line numbers index it as ALines[N - 1]).</param>
  /// <param name="ADeclLine">The declaration's 1-based line.</param>
  /// <param name="ADocStart">The existing doc block's first 1-based line; 0 when
  /// there is none.</param>
  /// <param name="ADocEnd">The existing doc block's last 1-based line.</param>
  /// <returns>The block's own first-line indent when the block sits DIRECTLY on
  /// the declaration (ADocEnd = ADeclLine - 1, no gap), every line of it carries
  /// that same indent, and it is DEEPER than the declaration's; otherwise the
  /// declaration line's own leading whitespace ('' for a blank or missing
  /// line). Owner ruling 2026-09-30.</returns>
  /// <remarks>
  /// Pure. A mixed-indent block is not "kept": the declaration wins,
  /// which keeps a block with one stray line at a fixed point. Spaces and tabs
  /// only, each one character.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), DRagLint.Doc.Drift.EffectiveIndentWidth (DRagLint.Doc.Drift.pas)</para>
  /// <para>Calls: CharInSet, Copy, DRagLint.Doc.Facts.EffectiveDocIndent.Lead, System.SysUtils.Trim</para>
  /// <para>Returns: ''; Lead(ALines[ADeclLine - 1]); First</para>
  /// <para>Complexity: 10 (cyclomatic, outer body), 25 lines (full implementation)</para>
  /// <para>Effect-free (proven)</para>
  /// <seealso cref="DRagLint.Doc.Facts.EffectiveDocIndent.Lead"/>
  /// <seealso cref="System.SysUtils.Trim"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function EffectiveDocIndent(const ALines: TArray<string>; ADeclLine, ADocStart, ADocEnd: Integer): string;

  /// <summary>The hover card's 'Called from:' line: the routine's inbound callers, as plain text
  /// (no XML escaping, no &lt;para&gt;), in the order and with the '(+N more)' suffix and the
  /// mixed-list ' ?' marker the managed doc block uses.</summary>
  /// <param name="AFacts">Facts from TDocFactsBuilder.Build for the hovered symbol.</param>
  /// <param name="ADocText">The symbol's own doc-comment text (raw block and remarks); when it
  /// already carries a 'Called from:' line (written by document --apply) the card shows that one,
  /// so this returns ''.</param>
  /// <returns>'Called from: A.X (a.pas), B.Y (b.pas) (+N more)', or '' when there are no callers,
  /// the symbol is not callable (CanBeCallTarget), it has resolved 'Used in:' uses (that line
  /// speaks for it, as in the doc block), or ADocText already holds the line.</returns>
  /// <remarks>
  /// Pure. Wave 150 LX2 item 1: every hover surface rendered only FormatPhase2FactLines,
  /// and 'Called from:' is a Phase-1 line only the doc-block writer emitted, so the card named the
  /// callers only after document --apply. Used by textDocument/hover and `hover --format md`; NOT
  /// by draglint/hoverBundle model facts (the RAD Studio popup renders resolvedCallers).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas), DRagLint.Query.ProjectNotes.FillBuildFacts (DRagLint.Query.ProjectNotes.pas)</para>
  /// <para>Calls: DRagLint.Core.Model.CanBeCallTarget, DRagLint.Doc.SharedFacts.TSharedFacts.CompareInboundEntries, System.Generics.Collections.TArray.Sort/2, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Join/2</para>
  /// <para>Complexity: 13 (cyclomatic, outer body), 32 lines (full implementation)</para>
  /// <seealso cref="DRagLint.Core.Model.CanBeCallTarget"/>
  /// <seealso cref="DRagLint.Doc.SharedFacts.TSharedFacts.CompareInboundEntries"/>
  /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
  /// <seealso cref="System.SysUtils.Format"/>
  /// <seealso cref="System.SysUtils.SameText"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function FormatHoverCalledFromLine(const AFacts: TDocFacts; const ADocText: string): string;

  /// <summary>Length of the leading `[...]` attribute group of a declaration line.</summary>
  /// <param name="S">The line, starting at the `[` (S[1] = '[').</param>
  /// <returns>Index of the closing `]` of the outermost group, 0 when the group does not close on
  /// this line. Pascal string literals (with '' escapes) and nested [] are skipped.</returns>
  /// <remarks>
  /// Shared by ReadDeclLine here and the Doc.Drift declaration-line fallback (152b DOC / DF),
  /// so doc facts and doc-drift read past `[Test] [Ignore('...')]` the same way. Pure.
  /// <!-- drag-lint:auto -->Same function ParseUsesFromContent and ParseDprUses scrub with -- one
  /// implementation. This is the family whose every previous instance came from a site growing its
  /// own half-scanner. 152b DOC handover; declared in the interface (Doc.Drift calls it too).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: DRagLint.Doc.Batch.DeclarationNames (DRagLint.Doc.Batch.pas), DRagLint.Doc.Drift.ReadDeclLine (DRagLint.Doc.Drift.pas), DRagLint.Doc.Facts.ReadDeclLine (DRagLint.Doc.Facts.pas)</para>
  /// <para>Returns: 0</para>
  /// <para>Effect-free (proven)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  function SkipDeclAttributeGroup(const S: string): Integer;

implementation

uses
  System.Math,
  DRagLint.Core.FileTime, // KeptSourceStampOf
  DRagLint.Doc.GitSince, // uses-movable: only the implementation reads it (SLZ-S07 owed, INT-W2b)
  DRagLint.Hover.Returns,
  DRagLint.Core.Encoding, // 1.52 EXTGAPS2: Utf8ByteColToCharCol -- handler spans meet refs' CHARACTER columns
  System.Diagnostics, // TStopwatch -- DocFactsBuildProfile's per-section counters
  // StripPasCommentsKeepLayout only, for ReadDeclLine -- see its header. A pure
  // leaf despite the unit name (its interface pulls in nothing but System.*), so
  // no cycle and no lint machinery enters the doc engine.
  DRagLint.Lint.ProjectChecks.Parse,
  DRagLint.Doc.SymbolFacts,
  DRagLint.Doc.CoveredBy,
  // v(ADP3 T7): HarvestScan / HarvestText, called from Build via
  // HarvestInterfaceComment. IMPLEMENTATION-side because Doc.Harvest reaches
  // Doc.Regions, which uses THIS unit in its interface -- the cycle is legal
  // only while at least one hop goes through an implementation section.
  DRagLint.Doc.Harvest,
  // v(PHASE A3): ExtractParamList only -- MineParamNotes parses the SAME
  // parameter-list text ParseParamNames already splits for the emitter, so both
  // read one extraction rather than two that can disagree about where the list
  // begins and ends.
  DRagLint.Refactor.DocStub,
  // PHASE C B2: SignatureArityRange only. The declared parameter count is
  // already parsed there for B1's overload resolution, and a second parser here
  // would be a second answer to one question -- the drift channel this repo
  // keeps paying for. CallResolver reaches only Core.Model / Core.Interfaces,
  // so this adds no cycle.
  DRagLint.Index.CallResolver,
  DRagLint.Index.CallSites, // LibraryCallsWithoutParentheses -- 'Calls:'
  // 1.52 BK-USEEDGES: NewUseDirections only, so 'Used in:' gives an Inc/Dec or var/out
  // argument the direction `usages --rw` gives it. Query.Callers' interface reaches
  // only Core.Model / Core.Interfaces: no cycle.
  DRagLint.Query.Callers,
  // v(Q0, 2026-08-14): TSharedUnit.IsShared -- the `dl:shared` marker decides
  // whether an INBOUND list may be truncated (see UnitIsShared below and the two
  // cap sites in Build). Reaches only System units and Lint.ReviewMarker, so no
  // cycle. DELIBERATELY the same reader DRagLint.Doc.SharedFacts asks: the
  // checker forgives entries on a marked unit and this decides what the renderer
  // may drop, so a second answer to "is this unit shared" would let the two
  // disagree about the same file.
  DRagLint.Lint.SharedUnit,
  // 1.20.4 #5 (2026-10-28): CatchSpansOf reads the try/except nesting of the
  // caller off the memoised parse tree, so a callee raise caught at the call
  // site is not written as the caller's cref. Doc.SymbolFacts already reaches
  // the same cache, so this adds no cycle.
  TreeSitter,
  DRagLint.Diagnostics.ParseCache,
  // 150 LX2: TSharedFacts.CompareInboundEntries, the doc block's inbound order, for
  // FormatHoverCalledFromLine. Doc.SharedFacts reaches this unit only through
  // Doc.Regions' interface, so this implementation-side edge is the legal half.
  DRagLint.Doc.SharedFacts;

{ PERF ATTRIBUTION for Build, printed by the DRAGLINT_PROFILE doc-drift
  breakdown. Build is called once per declaration and dominated both the
  doc-drift lint phase and `document`; the phase profiler could see the total
  but not which of Build's six sections owned it, and two successive guesses
  (the file reads; the unindexed name lookups) each turned out to be a minority
  share. Accumulate, do not guess. }
var
  GBHarvest, GBResolved, GBUnresolved, GBReturns, GBCalls, GBRaises,
  GBAncestry, GBCoveredBy, GBWiring, GBTotal: Int64;
  { The span between the ancestry block and CoveredBy was left untimed, so
    'build total' minus the parts still hid a remainder. These three close it:
    SeeAlso is NOT free despite reading "opt-in" -- it is on by default now (see
    the TWO SETS comment in its block), and it runs GetCallEdgesFromSymbol plus
    FindAllChildSymbols per declaration. Since/SymFacts are cheap and expected to
    stay near zero; they are here so the sum is provably complete rather than
    assumed complete. }
  GBSeeAlso, GBSince, GBSymFacts: Int64;
  { SESSION 24: the unresolved-name bucket SPLIT, plus a CALL COUNT beside each
    timer.

    GBUnresolved is 269 s of ORM3's 530 s lint-all -- 51% of the run -- and every
    investigation of it so far read that number as "FindUnresolvedNameCallers,
    once per declaration". IT IS NOT. The window this bucket measures also
    contains LeafNameIsUnambiguous (a SECOND store query, reached by
    short-circuit whenever the symbol has no resolved caller) and the
    extra-store LeafNameNotAmbiguous. So the external replays that measured
    ~0.8 ms/call against an in-process ~62 ms/call were not comparing the same
    work, and that discrepancy alone could account for the whole ~80x.

    THE COUNTS ARE NOT DECORATION. "Once per declaration" was assumed, never
    counted, and is the premise three failed explanations rested on; a rate is
    only meaningful next to the number of calls that produced it. Externally
    every query in this window serves in under 1 ms, so if a part shows a high
    per-call figure the cost is not in SQLite and the search moves to FireDAC
    marshalling -- and if instead the COUNT is the surprise, there was never an
    80x per-call gap to explain.

    GBUnresolved itself is unchanged and still spans the whole section, so
    'unattributed' stays the honest remainder it was built to be. }
  GBUnresGate, GBUnresPrimary, GBUnresExtra: Int64;
  GCUnresGate, GCUnresPrimary, GCUnresExtra: Int64;
  { MEASURED ON ORM3 with the split above, and it settles the whole question:
      unresolved-name  257.01 s
        ambiguity-gate    0.01 s (  49 calls, 0.30 ms/call)
        primary-query     2.40 s (4293 calls, 0.56 ms/call)
        rest-of-window  254.60 s   <-- 99.1%
    FindUnresolvedNameCallers costs 2.4 s, not 269. Its 0.56 ms/call AGREES with
    the external replay's 0.78, so the "~80x in-process gap" that three sessions
    chased -- and that a plan pin and an ANALYZE were shipped for -- never
    existed; the timer was simply measuring something else.

    What is left is the loop that turns each returned row into a fact, and
    ToFactRef calls OverloadArityTag PER ROW, which is TWO more store calls, one
    of them FindAllChildSymbols materialising every sibling of the parent class
    to count same-named ones. That is the obvious suspect and is therefore
    exactly what must be measured rather than assumed -- the previous four
    suspects were all obvious too. }
  GBOverloadTag, GCOverloadTag: Int64;
  { PERF3.1 (1.62): the 'calls' bucket SPLIT. It holds four unrelated passes --
    resolved callees (edges + one symbol read per edge + the arity tag), the
    body-text scan, Implemented-by / Extended-by, and Used-in-units -- and was
    716 s of a 1,172 s doc-drift lint-all on drag-lint with no way to tell which.
    Measure, then fix. }
  GBCallsEdges, GBCallsScan, GBCallsIface, GBCallsUsedIn: Int64;
  { 1.52 B42: the 'Used in:' direction pass (AddUseRows) and the setter arg-write echo
    (AddArgWriteEchoes) -- both read source files through IUseDirections, once per
    declaration (BK-USEEDGES left the cost unmeasured). Inside resolved-callers. }
  GBUsedIn, GCUsedIn: Int64;
  { MEMO for OverloadArityTag, and the reason it exists is the measurement above:
    255.48 s of a 572 s ORM3 lint-all, 10.52 ms x 24,286 calls.

    The tag is a PURE FUNCTION of (store, symbol id) -- it reads the symbol and
    its parent's children, neither of which changes while a run holds the store
    open -- and caller rows repeat the same enclosing routines constantly, so
    the same id is asked for over and over.

    THE KEY INCLUDES THE STORE, NOT JUST THE ID. Symbol ids are per-DB: two
    stores in one multi-DB run both number from 1, so a bare id key would return
    one DB's answer for another DB's symbol. The store's interface pointer
    identifies the instance, and every store consulted during a run is held
    alive by the caller for the whole run, so the pointer cannot be recycled
    underneath the memo.

    Never invalidated, deliberately: nothing in the doc-facts path writes to a
    store, and the process is short-lived. If a future caller ever mutates a
    store mid-run, this memo must be cleared at that point. }
  GOverloadMemo: TDictionary<string, string>;

  { SESSION 25 A1: the SEEALSO window split, and it exists to answer a question
    the bucket name cannot -- WHICH of the block's two store loops owns its
    17.57 s, and whether a memo would hit anything at all.

    `seealso` is the largest remaining doc-drift sub-item and the plan proposed
    the same run-level memo that took OverloadArityTag from 255 s to 8 s. But
    that memo works because ToFactRef asks about the SAME symbol id 24,286
    times, whereas Build is called ONCE PER DECLARATION -- so a memo keyed on
    the declaration's own id would hit zero times. The repetition, if there is
    any, has to be in what the block looks UP: callee target ids (shared by
    every declaration that calls the same routine) and PARENT ids (shared by
    every method of the same class).

    Hence three counts per window, not one: ROWS (what was materialised),
    DISTINCT KEYS (what a memo would have to store), and their ratio (the memo
    hit rate, measured rather than assumed). A high row count with a low
    distinct count is exactly the shape a memo fixes; equal counts mean it
    would be pure overhead.

    The two dictionaries are DIAGNOSTIC ONLY -- they are what decides the fix,
    not part of it. }
  GBSeeCallees, GBSeeSibs: Int64;
  GCSeeDecl, GCSeeCalleeRows, GCSeeSibRows, GCSeeSibIter: Int64;
  GSeeTargetSeen, GSeeParentSeen: TDictionary<string, Boolean>;

  { MEASURED ON ORM3, and it refutes the fix that was planned for this block.

      seealso                18.57 s
        callees               1.23 s (    146 edge rows,     58 distinct targets)
        siblings             17.24 s (913,357 sibling rows,  322 distinct parents)
        rest-of-window        0.09 s

    93% is the SIBLING half, and the shape is unmistakable: 913,357 TSymbol rows
    materialised out of 322 DISTINCT PARENTS. Every method of a class asks for
    that class's children again, and ORM3's forms and data modules carry hundreds
    of members each.

    THE PLANNED KEY WOULD HAVE HIT ZERO TIMES. The plan said to copy the
    OverloadArityTag memo "keyed (store pointer, symbol id)". That memo works
    because ToFactRef asks about the same symbol 24,286 times -- but Build is
    called ONCE PER DECLARATION, so a memo keyed on the declaration's own id can
    never hit. The repetition is in what the block LOOKS UP, not in what it is
    called with, and only the distinct-key count made that visible. The key here
    is therefore the PARENT id.

    WHAT IS CACHED IS THE FILTERED LIST, NOT THE ROWS. Caching
    TArray<TSymbol> for 322 parents would hold ~900k TSymbol records with their
    strings; what this block actually needs is (id, qualified name) for the
    ROUTINE-kind children, which is a fraction of that and is also the filtering
    the loop would redo per declaration anyway.

    Per-declaration state stays OUT of the memo: `Sib.Id <> ASym.Id` and the
    CalleeSet exclusion differ for every declaration under the same parent, so
    they are applied at the use site.

    Never invalidated, for the same reason as GOverloadMemo: nothing in this path
    writes to a store. }
type
  TSeeSibling = record
    Id           : Int64 ;
    QualifiedName: string;
  end;
var
  GSiblingMemo: TDictionary<string, TArray<TSeeSibling>>;
  { 151 CF (LX-5): (store, parent id) -> lowercase routine name -> how many
    ROUTINE-kind children carry it. Owns its inner dictionaries. Same lifetime
    and the same never-invalidated reasoning as GOverloadMemo above. }
  GRoutineNameCounts: TObjectDictionary<string, TDictionary<string, Integer>>;
  { 151 CF (LX-5): C14 receiver memos -- see ScopeMember and ForeignReceiverType.
    Same lifetime and reasoning as GOverloadMemo. }
  GScopeMemberMemo : TDictionary<string, TSymbol>;
  GForeignKnownMemo: TDictionary<string, Boolean>;

function BTick: Int64; inline;
begin
  Result:= TStopwatch.GetTimeStamp;
end;

type
  { 1.66 INPROC: one store the memos have seen. Store is a [Weak] reference, so it reads nil
    once that store is destroyed -- which is how a NEW store at a freed address is told apart
    from the old one. Gen is the identity the memo keys carry instead of the address. }
  TDocMemoStore = class
  strict private
    [Weak] FStore: ISymbolStore;
    FGen: Integer;
  public
    constructor Create(const AStore: ISymbolStore; AGen: Integer);
    { The store's interface pointer, nil once that store is destroyed. }
    function StorePtr: Pointer;
    property Gen: Integer read FGen;
  end;

constructor TDocMemoStore.Create(const AStore: ISymbolStore; AGen: Integer);
begin
  inherited Create;
  FStore:= AStore;
  FGen  := AGen;
end;

function TDocMemoStore.StorePtr: Pointer;
begin
  Result:= Pointer(FStore);
end;

var
  GMemoStores: TObjectList<TDocMemoStore>;
  GMemoGen   : Integer;

procedure ClearMemoTables;
begin
  GOverloadMemo     .Clear;
  GSiblingMemo      .Clear;
  GRoutineNameCounts.Clear;
  GScopeMemberMemo  .Clear;
  GForeignKnownMemo .Clear;
  ClearCoveredByMemos; // 152b O6: Doc.CoveredBy's memos, keyed by store pointer
end;

{ The identity of AStore for the memo keys: the same number for as long as that store lives, a
  new one for every other store -- also for one the allocator placed at a freed store's address.
  When a store the memos had seen has died, every memo is dropped: Doc.CoveredBy's
  memos are keyed by the bare pointer and cannot tell the two apart. }
function StoreGen(const AStore: ISymbolStore): Integer;
begin
  for var E: TDocMemoStore in GMemoStores do
    if E.StorePtr = Pointer(AStore) then Exit(E.Gen);
  var Died: Boolean:= False;
  for var I: Integer:= GMemoStores.Count - 1 downto 0 do
    if GMemoStores[I].StorePtr = nil then
    begin
      GMemoStores.Delete(I);
      Died:= True;
    end;
  if Died then ClearMemoTables;
  Inc(GMemoGen);
  GMemoStores.Add(TDocMemoStore.Create(AStore, GMemoGen));
  Result:= GMemoGen;
end;

{ Run-level cache key for anything keyed on a STORE plus a per-DB id. The store
  is part of the key because symbol ids are numbered per database: two stores in
  one multi-DB run both number from 1, so a bare id would return one DB's answer
  for another DB's symbol. 1.66 INPROC: the store part is its StoreGen identity, not
  its address -- an in-process host (DLTester, LSP, MCP) frees stores and the next
  one may sit at the same address over different ids (FIX165b's leak). }
function StoreKey(const AStore: ISymbolStore; AId: Int64): string;
begin
  Result:= IntToStr(StoreGen(AStore)) + ':' + IntToStr(AId);
end;

{ The ROUTINE-kind children of one container type, memoised per (store, parent
  id). Empty when the parent is not a class/interface/record -- which is the same
  answer the caller wants for "no siblings", so the two cases need not be
  distinguished. See GSiblingMemo for the measurement that motivated this. }
function MemoSiblingRoutines(const AStore: ISymbolStore; AParentId: Int64): TArray<TSeeSibling>;
const
  ROUTINE_KINDS = [skMethod, skProcedure, skFunction, skConstructor, skDestructor];
begin
  var Key: string:= StoreKey(AStore, AParentId);
  if GSiblingMemo.TryGetValue(Key, Result) then Exit;
  Result:= nil;
  { Both store calls are inside the memo: the parent lookup that decides whether
    this is a type at all, and the child materialisation. Before this, each was
    repeated once per member of the same class. }
  var Parent: TSymbol:= AStore.GetSymbolById(AParentId);
  if Parent.Kind in [skClass, skInterface, skRecord] then
  begin
    var Sibs: TArray<TSymbol>:= AStore.FindAllChildSymbols(AParentId);
    Inc(GCSeeSibRows, Length(Sibs)); { rows actually materialised, i.e. memo MISSES }
    for var S in Sibs do
      if (S.QualifiedName <> '') and (S.Kind in ROUTINE_KINDS) then
      begin
        var E: TSeeSibling;
        E.Id           := S.Id;
        E.QualifiedName:= S.QualifiedName;
        Result:= Result + [E];
      end;
  end;
  GSiblingMemo.AddOrSetValue(Key, Result);
end;

{ 151 CF: how many ROUTINE-kind children of AParentId are named AName (no case),
  from one FindAllChildSymbols per (store, parent) -- GRoutineNameCounts. The
  count OverloadArityTag compared against 1 used to be recomputed by materialising
  every sibling once per CALLER ROW. Lowercase keys fold exactly what SameText
  folds (ASCII letters), so the count is the same. }
function RoutineNameCount(const AStore: ISymbolStore; AParentId: Int64; const AName: string): Integer;
const
  ROUTINE_KINDS = [skMethod, skConstructor, skDestructor, skFunction, skProcedure];
var
  Counts: TDictionary<string, Integer>;
begin
  var Key: string:= StoreKey(AStore, AParentId);
  if not GRoutineNameCounts.TryGetValue(Key, Counts) then
  begin
    Counts:= TDictionary<string, Integer>.Create;
    GRoutineNameCounts.Add(Key, Counts);
    for var S in AStore.FindAllChildSymbols(AParentId) do
      if (S.Kind in ROUTINE_KINDS) and not IsExternalCompletionClause(S) then { 1.70.1 DOCFIX: not an overload }
      begin
        var N: Integer:= 0;
        var Lower: string:= LowerCase(S.Name);
        Counts.TryGetValue(Lower, N);
        Counts.AddOrSetValue(Lower, N + 1);
      end;
  end;
  if not Counts.TryGetValue(LowerCase(AName), Result) then Result:= 0;
end;

function IsExternalCompletionClause(const pSym: TSymbol): Boolean;
begin
  Result:= False;
  if (pSym.Kind not in [skFunction, skProcedure]) or (Trim(pSym.Signature) <> '') then Exit;
  var HasExternal: Boolean:= False;
  for var W: string in LowerCase(pSym.Directives).Split([';', ' ', ','], TStringSplitOptions.ExcludeEmpty) do
    if W = 'overload' then Exit
    else if W = 'external' then HasExternal:= True;
  Result:= HasExternal;
end;

procedure ClearDocFactsMemos;
begin
  ClearMemoTables;
  GMemoStores.Clear;
end;


function DocFactsBuildProfile: string;
  function S(ATicks: Int64): string;
  begin
    Result:= Format('%8.2f s', [ATicks / TStopwatch.Frequency]);
  end;
  { ms PER CALL. The whole point of the split: an external replay of every query
    in this window serves in under 1 ms, so a per-call figure far above that says
    the cost is not in SQLite -- while a surprising CALL COUNT would say there was
    never a per-call gap to explain. '--' rather than a division by zero. }
  function Per(ATicks, ACalls: Int64): string;
  begin
    if ACalls <= 0 then Exit('-- ms/call');
    Result:= Format('%.2f ms/call', [ATicks * 1000 / (TStopwatch.Frequency * ACalls)]);
  end;
begin
  // 'unattributed' is total minus the nine sections. It is printed rather than
  // left to the reader's arithmetic because that remainder is the whole point of
  // this profiler: a non-trivial value means a section is still unmeasured, which
  // is exactly the state that cost two wrong guesses.
  var Parts: Int64:= GBHarvest + GBResolved + GBUnresolved + GBReturns + GBCalls +
                     GBRaises + GBAncestry + GBSeeAlso + GBSince + GBSymFacts +
                     GBCoveredBy + GBWiring;
  Result:= Format('      harvest %s | resolved-callers %s | unresolved-name %s'#13#10 +
                  '      return-cases %s | calls %s | raises %s | ancestry %s'#13#10 +
                  '      seealso %s | since %s | symbol-facts %s'#13#10 +
                  '      covered-by %s | wiring %s | unattributed %s | build total %s'#13#10 +
                  '        unresolved-name SPLIT -- ambiguity-gate %s (%d call(s), %s)'#13#10 +
                  '                                 primary-query  %s (%d call(s), %s)'#13#10 +
                  '                                 extra-stores   %s (%d call(s), %s)'#13#10 +
                  '                                 rest-of-window %s'#13#10 +
                  '        calls SPLIT -- resolved-callees %s | body-scan %s | implemented-by %s | used-in-units %s'#13#10 +
                  '        overload-arity-tag %s (%d call(s), %s) -- inside ToFactRef,'#13#10 +
                  '          so it is charged to BOTH resolved-callers and rest-of-window'#13#10 +
                  '        used-in directions %s (%d call(s), %s) -- inside resolved-callers'#13#10 +
                  '        seealso SPLIT -- %d declaration(s) entered the block'#13#10 +
                  '                         callees  %s (%d edge row(s), %d distinct target(s), %s)'#13#10 +
                  '                         siblings %s (%d row(s) MATERIALISED for %d distinct parent(s),'#13#10 +
                  '                                       %d iterated, %s)'#13#10 +
                  '                         rest-of-window %s',
    [S(GBHarvest), S(GBResolved), S(GBUnresolved), S(GBReturns), S(GBCalls), S(GBRaises),
     S(GBAncestry), S(GBSeeAlso), S(GBSince), S(GBSymFacts),
     S(GBCoveredBy), S(GBWiring), S(GBTotal - Parts), S(GBTotal),
     S(GBUnresGate   ), GCUnresGate   , Per(GBUnresGate   , GCUnresGate   ),
     S(GBUnresPrimary), GCUnresPrimary, Per(GBUnresPrimary, GCUnresPrimary),
     S(GBUnresExtra  ), GCUnresExtra  , Per(GBUnresExtra  , GCUnresExtra  ),
     S(GBUnresolved - GBUnresGate - GBUnresPrimary - GBUnresExtra),
     S(GBCallsEdges), S(GBCallsScan), S(GBCallsIface), S(GBCallsUsedIn),
     S(GBOverloadTag), GCOverloadTag, Per(GBOverloadTag, GCOverloadTag),
     S(GBUsedIn), GCUsedIn, Per(GBUsedIn, GCUsedIn),
     GCSeeDecl,
     S(GBSeeCallees), GCSeeCalleeRows, GSeeTargetSeen.Count, Per(GBSeeCallees, GCSeeCalleeRows),
     S(GBSeeSibs   ), GCSeeSibRows   , GSeeParentSeen.Count, GCSeeSibIter, Per(GBSeeSibs, GCSeeSibIter),
     S(GBSeeAlso - GBSeeCallees - GBSeeSibs)]);
end;

// PHASE C B2: '/N' when ASymbolId is one of several routines that share a name
// under the same parent -- i.e. an OVERLOAD SET -- where N is its DECLARED
// parameter count. '' otherwise, so every non-overloaded edge renders exactly
// as before and the tag appears only where it settles a real ambiguity.
//
// The count is the DECLARED one, not the required one: a reader matching this
// against a signature on screen is counting the parameters they can see.
function OverloadArityTag(const AStore: ISymbolStore; ASymbolId: Int64): string;
const
  ROUTINE_KINDS = [skMethod, skConstructor, skDestructor, skFunction, skProcedure];
var
  Sym    : TSymbol;
  Same   : Integer;
  Lo, Hi : Integer;
begin
  Result:= '';
  if (AStore = nil) or (ASymbolId <= 0) then Exit;
  { Timed and COUNTED: called once per rendered caller row, from ToFactRef, in
    both the resolved and the unresolved bucket. The early Exits are inside the
    window on purpose -- a cheap call is still a call, and the count is what
    distinguishes "expensive per call" from "called far more often than anyone
    thought", which is the mistake this whole investigation has already made
    once. }
  var TO0: Int64:= BTick;
  Inc(GCOverloadTag);
  var MemoKey: string:= StoreKey(AStore, ASymbolId);
  try
    if GOverloadMemo.TryGetValue(MemoKey, Result) then Exit;
    Sym:= AStore.GetSymbolById(ASymbolId);
    if (Sym.Id <= 0) or (Sym.Kind not in ROUTINE_KINDS) then Exit;
    { Same container, same name -- the sibling test 'Overload k of n' already uses
      (FindAllChildSymbols scopes to a class for methods and to the unit symbol for
      free routines), so the two facts cannot disagree about what an overload is. }
    { 151 CF (LX-5 hover cost): the per-NAME routine counts of one container are
      memoised per (store, parent id) -- see GRoutineNameCounts. Measured on the
      drag-lint DB, 100 hovers: 1,637 calls, 1.45 ms each, almost all of it this
      sibling materialisation repeated for every caller of the same class. Same
      count as the loop it replaces (ROUTINE_KINDS children whose name matches
      without case), so the tag cannot change. }
    Same:= RoutineNameCount(AStore, Sym.ParentId, Sym.Name);
    if Same <= 1 then Exit;
    if not SignatureArityRange(Sym.Signature, Lo, Hi) then Exit;
    Result:= '/' + IntToStr(Hi);
  finally
    { One exit point, so every path -- including the early "not a routine kind"
      one, whose answer really is '' -- is memoised. Re-storing on a memo HIT
      writes the same value back and is not worth a branch to avoid. }
    GOverloadMemo.AddOrSetValue(MemoKey, Result);
    Inc(GBOverloadTag, BTick - TO0);
  end;
end;

function DocDisplayCount(ATotal: Integer): Integer;
begin
  Result:= if ATotal > 15 then 10 else ATotal;
end;

procedure SetCallNames(var AFacts: TDocFacts; const ANames: TArray<string>);
begin
  AFacts.CallNames := ANames;
  AFacts.CallsTotal:= Length(ANames);
  AFacts.Calls     := Copy(ANames, 0, DocDisplayCount(Length(ANames)));
end;

function EffectiveDocIndent(const ALines: TArray<string>; ADeclLine, ADocStart, ADocEnd: Integer): string;
  function Lead(const S: string): string;
  var N: Integer;
  begin
    N:= 0;
    while (N < Length(S)) and CharInSet(S[N + 1], [' ', #9]) do Inc(N);
    Result:= Copy(S, 1, N);
  end;
var
  Decl, First, Cur: string;
  I: Integer;
begin
  Result:= '';
  if (ADeclLine < 1) or (ADeclLine > Length(ALines)) then Exit;
  if Trim(ALines[ADeclLine - 1]) <> '' then Result:= Lead(ALines[ADeclLine - 1]);
  Decl:= Result;
  if (ADocStart < 1) or (ADocEnd <> ADeclLine - 1) or (ADocStart > ADocEnd) then Exit;
  First:= Lead(ALines[ADocStart - 1]);
  if Length(First) <= Length(Decl) then Exit;
  for I:= ADocStart + 1 to ADocEnd do
  begin
    Cur:= Lead(ALines[I - 1]);
    if Cur <> First then Exit;
  end;
  Result:= First;
end;

function LastSeg(const S: string): string;
var P: Integer;
begin
  P:= S.LastDelimiter('.');
  Result:= if P >= 0 then Copy(S, P + 2, MaxInt) else S;
end;

{ v20: the leaf name of the TYPE that owns AKind/AQualifiedName, or '' when the
  symbol is not owned by a type. It feeds FindUnresolvedNameCallers' receiver
  filter, which uses '' to mean "do not filter".

  Derived from the qualified name rather than a store round-trip, and GATED ON
  KIND because the second-to-last segment is only a type for a MEMBER. For a
  free routine 'receiver_bucket.MakeOne' that segment is the UNIT name, and
  handing 'receiver_bucket' to the filter as a type would drop every caller of
  every free routine -- the filter would be comparing a receiver against a unit
  name that no call site can ever match. }
function OwnerTypeLeaf(AKind: TSymbolKind; const AQualifiedName: string): string;
var Head: string; P: Integer;
begin
  Result:= '';
  if (AKind not in [skMethod, skConstructor, skDestructor]) then Exit;
  P:= AQualifiedName.LastDelimiter('.');
  if P < 0 then Exit;
  Head:= Copy(AQualifiedName, 1, P); { drop the member leaf }
  Result:= LastSeg(Head);
end;

{ C14: the bare type name a field / local / param / var declaration's stored
  Signature names -- 'TListView' from 'TListView', ': TListView' or
  'const TListView'; the last segment of a dotted name. '' for anything that is
  not one plain identifier (an array, a pointer, an inline record, a generic
  instance), which the caller treats as "type unknown". }
function DeclaredTypeName(const ASignature: string): string;
var
  S: string;
  P: Integer;
begin
  Result:= '';
  S:= Trim(ASignature);
  if S.StartsWith(':') then S:= Trim(Copy(S, 2, MaxInt));
  for var Q in ['const ', 'var ', 'out ', 'in '] do
    if S.ToLower.StartsWith(Q) then S:= Trim(Copy(S, Length(Q) + 1, MaxInt));
  P:= S.IndexOfAny([';', '=', ' ']);
  if P >= 0 then S:= Copy(S, 1, P);
  S:= LastSeg(S);
  if IsValidIdent(S) then Result:= S;
end;

{ C14 -- THE FOREIGN-RECEIVER GATE on the unverified NAME bucket.

  The bucket holds call sites the resolver could NOT bind, matched to this symbol
  by leaf name. The store's receiver filter (FindUnresolvedNameCallers) keeps
  every receiver that names a VALUE, because a value's name says nothing about
  its type. But the value's DECLARED type is in the index, and it can say a
  great deal: `FUnitList.ClearSelection` with `FUnitList: TListView` cannot be
  a call of TWorkingSet.ClearSelection, and attributing it there is how
  `doc-drift --fix` wrote a VCL list view's call into another unit's managed
  block (INBOX 2026-09-30, doc-drift wrong caller edge).

  Answers the receiver's declared type name when it is KNOWN and is neither
  AOwnerLeaf nor a descendant of it -- the caller drops the edge and reports it
  skipped. Answers '' (keep the edge, as before) whenever the type cannot be
  established: no receiver, Self, a dotted / indexed / cast receiver, a name
  not declared in scope, a declaration with no plain type, a generic
  parameter, an interface (dispatch is not decidable here), a name this
  index declares in some other shape (an alias, say), or TObject -- the
  implicit root of every class, so an ancestor of the owner even when the
  owner's declaration names none and no index declares it (1.28.3: a TObject
  receiver is UNTYPABLE, not foreign; dropping it emptied the bucket).

  "Known" includes a type this index does not declare at all, and that is a
  deliberate inference, not a lookup: a project DB holds the project's compile
  closure, so a type absent from it is declared in a library -- and a library
  type cannot descend from a project class. AOwnerLeaf is the target's own
  class in THIS store, so the inference holds for every symbol the builder
  documents.

  Scope walk: the enclosing routine (locals/params), then each enclosing
  container upward (class -> unit), checking a class's resolved ancestors for an
  inherited field. Read-time only -- the index is not touched. }
{ C14: the declaration the bare identifier ARcv names in the scope of routine
  AEnclosingId -- the routine (locals/params), then each enclosing container
  upward (class -> unit), with a class's resolved ancestors checked for an
  inherited field. Default(TSymbol) when not found. AGenerics collects every
  generic parameter list met on the way, for ForeignReceiverType. }
{ 151 CF (LX-5 hover cost): ARcv declared directly in scope ACur, else -- for a
  class or record -- in the first resolved ancestor that declares it; Default(TSymbol)
  when neither does. Memoised per (store, scope id, exact name) in GScopeMemberMemo:
  the class and unit hops of ReceiverDeclaration repeat for every caller routine of
  the same class (measured on the drag-lint DB, 100 hovers: ForeignReceiverType
  2.44 s over 1,340 calls). Same queries in the same order on a miss, so the same
  answer. }
function ScopeMember(const AStore: ISymbolStore; const ACur: TSymbol; const ARcv: string): TSymbol;
begin
  var Key: string:= StoreKey(AStore, ACur.Id) + '|' + ARcv;
  if GScopeMemberMemo.TryGetValue(Key, Result) then Exit;
  Result:= AStore.FindChildSymbolByName(ACur.Id, ARcv);
  if (Result.Id = 0) and (ACur.Kind in [skClass, skRecord]) then
    for var Anc in AStore.GetTransitiveAncestors(ACur.Id) do
      if (Result.Id = 0) and Anc.Resolved and (Anc.SymbolId > 0) then
        Result:= AStore.FindChildSymbolByName(Anc.SymbolId, ARcv);
  GScopeMemberMemo.Add(Key, Result);
end;

function ReceiverDeclaration(const AStore: ISymbolStore; AEnclosingId: Int64;
  const ARcv: string; out AGenerics: string): TSymbol;
const
  MAX_SCOPE_HOPS = 16; { routine -> class -> (nested class) -> unit; a cap, not a depth }
var
  Cur : TSymbol;
  Hops: Integer;
begin
  Result   := Default(TSymbol);
  AGenerics:= '';
  Cur      := AStore.GetSymbolById(AEnclosingId);
  Hops     := 0;
  while (Cur.Id > 0) and (Result.Id = 0) and (Hops < MAX_SCOPE_HOPS) do
  begin
    AGenerics:= AGenerics + ',' + Cur.GenericParams;
    Result:= ScopeMember(AStore, Cur, ARcv);  { 151 CF: memoised per (store, scope, name) }
    Cur:= if Cur.ParentId > 0 then AStore.GetSymbolById(Cur.ParentId) else Default(TSymbol);
    Inc(Hops);
  end;
end;

{ C14: True when ATypeName is one of the generic parameters in AGenerics
  (TBox<T>.FItem: T) -- a placeholder, not a type. }
function IsGenericParam(const ATypeName, AGenerics: string): Boolean;
begin
  Result:= False;
  for var G in AGenerics.Split([',', ';', ' ', '<', '>', ':']) do
    if SameText(Trim(G), ATypeName) then Result:= True;
end;

{ C14: the Delphi convention for an interface name -- 'I' then an upper-case
  letter (IUnknown, IInterface, IFooService). Used only where the index cannot
  say what kind of type a name is. }
function LooksLikeInterfaceName(const ATypeName: string): Boolean;
begin
  Result:= (Length(ATypeName) >= 2) and (ATypeName[1] = 'I') and CharInSet(ATypeName[2], ['A'..'Z']);
end;

{ C14: True when the owner class AOwnerLeaf (resolved index-wide) lists ATypeName anywhere in its ancestor closure, resolved
  or name-only (a library interface it implements, say). }
function OwnerNamesAncestor(const AStore: ISymbolStore; const AOwnerLeaf, ATypeName: string): Boolean;
var
  Owner: TSymbol;
begin
  Result:= False;
  Owner:= AStore.ResolveTypeNameToClass(AOwnerLeaf, 0);
  if Owner.Id > 0 then
    for var Anc in AStore.GetTransitiveAncestors(Owner.Id) do
      if SameText(LastSeg(Anc.Name), ATypeName) then Result:= True;
end;

function ForeignReceiverType(const AStore: ISymbolStore; const ARC: TResolvedCaller;
  const AOwnerLeaf: string): string;
const
  ROOT_CLASS = 'TObject'; { every class's implicit ancestor -- never foreign }
var
  Rcv     : string;
  Decl    : TSymbol;
  Generics: string;
  TypeName: string;
  TypeSym : TSymbol;
  Known   : Boolean;
begin
  Result:= '';
  Rcv:= Trim(ARC.ReceiverText);
  if (AOwnerLeaf = '') or (ARC.EnclosingSymbolId <= 0) or (not IsValidIdent(Rcv))
     or SameText(Rcv, 'Self') then Exit;
  Decl:= ReceiverDeclaration(AStore, ARC.EnclosingSymbolId, Rcv, Generics);
  TypeName:= '';
  if (Decl.Id > 0) and (Decl.Kind in [skField, skLocalVar, skParam, skVarDecl]) then
    TypeName:= DeclaredTypeName(Decl.Signature);
  if (TypeName = '') or SameText(TypeName, AOwnerLeaf) or IsGenericParam(TypeName, Generics)
     or SameText(TypeName, ROOT_CLASS) then Exit;
  { 151 CF (LX-5): the verdict below reads only (store, TypeName, Decl.FileId,
    AOwnerLeaf), and a type name repeats across receivers; memoised in
    GForeignKnownMemo. }
  var KnownKey: string:= StoreKey(AStore, Decl.FileId) + '|' + TypeName + '|' + AOwnerLeaf;
  if not GForeignKnownMemo.TryGetValue(KnownKey, Known) then
  begin
    TypeSym:= AStore.ResolveTypeNameToClass(TypeName, Decl.FileId);
    { In this index: unrelated unless an interface (dispatch undecidable here) or a
      descendant of the owner. Not a class here: known-foreign only if this index
      declares the name in no shape at all (an alias or enum would be found), it does
      not LOOK like an interface (a library interface can be implemented by the owner
      or a descendant, so a call through it may well dispatch here), and the owner
      does not name it among its own ancestors. }
    Known:= if TypeSym.Id > 0
              then (TypeSym.Kind <> skInterface)
                   and not AStore.IsDescendantOf(TypeSym.Name, AOwnerLeaf, Decl.FileId)
              else (AStore.FindSymbolByExactNameAnywhere(TypeName).Id = 0)
                   and not LooksLikeInterfaceName(TypeName)
                   and not OwnerNamesAncestor(AStore, AOwnerLeaf, TypeName);
    GForeignKnownMemo.Add(KnownKey, Known);
  end;
  if Known then Result:= TypeName;
end;

{ True when ALeaf names exactly ONE call-target symbol in the index, i.e. when an
  unresolved call ref carrying that name can only have meant this one.

  This is the missing precondition of the unresolved-NAME caller bucket. That
  bucket exists so a call the resolver could not bind still shows up somewhere,
  and marks it uncertain -- an honest trade WHEN the name identifies something.
  It does not when the name is shared: `Create` is declared by 35 symbols in
  drag-lint's own index, so attributing an unresolved `Create(` site to any one
  constructor is a 1-in-35 guess repeated across the whole corpus. TQueryRule.
  Create, constructed in exactly ONE place, documented itself with 107 callers.

  The uses-REACHABILITY filter already applied at the call site is necessary and
  was added for this same symptom, but it is not sufficient: within one codebase
  almost everything can reach almost everything through the uses graph, so it
  removed the impossible callers and left the merely-wrong ones.

  UNIQUENESS, not a threshold. 1,501 of this index's callable leaf names are
  unique and 221 are shared, so the bucket keeps working for the large majority
  while the shared names -- exactly the ones a guess cannot distinguish -- stop
  claiming callers. Overload sets count as shared, which is correct: an
  unresolved `Foo(` cannot be attributed to a particular overload either.

  Counts only CALL-TARGET kinds, so a local variable or field that happens to
  share a method's name does not make that method look ambiguous. }
function LeafNameIsUnambiguous(const AStore: ISymbolStore; const ALeaf: string): Boolean;
var
  Cands: TArray<TSymbol>;
  S    : TSymbol        ;
  N    : Integer        ;
begin
  if ALeaf = '' then Exit(False);
  N:= 0;
  Cands:= AStore.FindSymbolsByExactName(ALeaf);
  for S in Cands do
  begin
    if CanBeCallTarget(S.Kind) then
    begin
      Inc(N);
      if N > 1 then Exit(False);
    end
    { v(2026-08-16): A NAME-SHAPED COLLISION IS AMBIGUITY TOO.

      This used to count only call targets, which answers "is there exactly one
      routine with this name" -- but the question the bucket actually needs
      answered is "could an unresolved ref carrying this name be something other
      than a call to me". A variable binder makes it ambiguous just as surely as
      a second method does, and far more often.

      Measured: TreeSitter.TTSNodeHelper.Child is declared ONCE as a method, so
      the old test said "unambiguous" -- while 23 distinct local variables named
      Child exist in the same index. `find-callers --name Child --resolved`
      returns 0, yet the generated `Called from:` list carried 59 entries. Those
      are overwhelmingly uses of the locals, not calls to the helper.

      Only skLocalVar / skParam / skField are counted: those are the binders that
      put a bare identifier into expression position where the extractor sees the
      same shape as a call. Types and constants are deliberately NOT counted --
      they collide far less and gating on them would delete legitimate buckets.

      This tightens ONLY the wholly-unresolved case. The resolved-anchor escape
      at the call site still wins first: when even one caller resolved, the
      bucket is still added and the ' ?' marker tells the reader which entries
      are weak. That honest-mixed-list trade is unchanged. }
    else if S.Kind in [skLocalVar, skParam, skField] then
      Exit(False);
  end;
  Result:= N = 1;
end;

{ The EXTRA-STORE form of the same gate, and the difference is load-bearing.

  LeafNameIsUnambiguous asks "does this name identify exactly ONE call target
  here?", which is right for the PRIMARY store -- the symbol being documented is
  declared there, so exactly one means the name is unique.

  It is WRONG for an extra store, where N = 0 is the NORMAL case: an extra DB is
  consulted for CALLERS, not for the declaration. `Compute` declared in uLib's DB
  and called from uApp's DB is the whole point of multi-db, and it has zero
  `Compute` declarations in uApp's store. Requiring exactly one there skipped the
  cross-DB bucket entirely and silently dropped every cross-DB caller.

  Absent is not ambiguous. Ambiguous is TWO OR MORE, so the extra-store test is
  N <= 1. Regression introduced with the leaf-name uniqueness gate (the fix for
  a constructor claiming 107 callers) and caught by tests/autotest/
  DLTester DLT.D2b3.Multidb the next time the full battery ran -- which is the argument
  for running it before shipping, not after. }
function LeafNameNotAmbiguous(const AStore: ISymbolStore; const ALeaf: string): Boolean;
var
  Cands: TArray<TSymbol>;
  S    : TSymbol        ;
  N    : Integer        ;
begin
  if ALeaf = '' then Exit(False);
  N:= 0;
  Cands:= AStore.FindSymbolsByExactName(ALeaf);
  for S in Cands do
    if CanBeCallTarget(S.Kind) then
    begin
      Inc(N);
      if N > 1 then Exit(False);
    end;
  Result:= True; { 0 = not declared here (normal for an extra store); 1 = unique }
end;

// v(ADP1 Bug D): True when ARef is a class's OWN self-reference -- a qualified
// implementation header (e.g. 'function TThing.Add: Integer;') emits a
// type_use ref of NameText='TThing' whose EnclosingSymbolId is the method
// itself (TThing.Add). Such a ref is not a genuine "TThing is used here"
// site; it is the class referencing its own name in its own member header.
// Only the "Used in units" gather (below) calls this -- it is a LOCAL
// post-filter, not a change to the shared FindCallersByName query (see that
// block's comment for why FindCallersByName itself must keep matching
// self-refs).
//
// CRITICAL (carried from the twin Bug C fix): a ref with EnclosingSymbolId
// <= 0 is OUTSIDE any routine body (e.g. a unit-scope 'var GThing: TThing;')
// and is NOT a self-reference -- it must be KEPT. Only a ref enclosed by a
// MEMBER of a type SAME-NAMED as ATypeName is a self-reference. AStore.
// GetSymbolById returns a zero/empty TSymbol (Id=0, ParentId=0) for a
// not-found id, so the ParentId<=0 guard also fails safe (keeps the ref)
// when a lookup can't find the enclosing symbol.
function RefIsOwnMemberSelfRef(const AStore: ISymbolStore; const ARef: TReference;
  const ATypeName: string): Boolean;
var Encl, Parent: TSymbol;
begin
  Result:= False;
  if ARef.EnclosingSymbolId <= 0 then Exit;
  Encl:= AStore.GetSymbolById(ARef.EnclosingSymbolId);
  if Encl.ParentId <= 0 then Exit;
  Parent:= AStore.GetSymbolById(Encl.ParentId);
  Result:= SameText(Parent.Name, ATypeName) and (Parent.Kind in [skClass, skInterface, skRecord]);
end;

{ 1.61 DOCDRIFT perf: the `Used in units:` gather for one type. Adds the unit
  of every ref in ARefs that is not one of the type's own member self-refs.
  Same answer as screening each ref with RefIsOwnMemberSelfRef, but a ref whose
  FILE already contributed its unit is skipped before any store call, and the
  self-ref answer is memoised per enclosing symbol (it depends on nothing else).
  Each GetFilePath / GetSymbolById is a fresh query, and a widely used type
  (TSymbol on drag-lint: ~10 s) paid three per ref. }
procedure AddUsedInUnits(const AStore: ISymbolStore; const ARefs: TArray<TReference>;
  const ATypeName: string; AUnitSet: TStringList);
var
  AddedFile: TDictionary<Int64, Boolean>;
  SelfMemo : TDictionary<Int64, Boolean>;
  IsSelf   : Boolean;
begin
  AddedFile:= TDictionary<Int64, Boolean>.Create;
  SelfMemo := TDictionary<Int64, Boolean>.Create;
  try
    for var R in ARefs do
    begin
      if AddedFile.ContainsKey(R.FileId) then Continue;
      if not SelfMemo.TryGetValue(R.EnclosingSymbolId, IsSelf) then
      begin
        IsSelf:= RefIsOwnMemberSelfRef(AStore, R, ATypeName);
        SelfMemo.Add(R.EnclosingSymbolId, IsSelf);
      end;
      if IsSelf then Continue;
      AUnitSet.Add(ChangeFileExt(ExtractFileName(AStore.GetFilePath(R.FileId)), ''));
      AddedFile.Add(R.FileId, True);
    end;
  finally
    SelfMemo.Free;
    AddedFile.Free;
  end;
end;

// v(ADP3 T3i review round 2): can a symbol of this kind ever BE a call target?
// Only a routine can: TCallResolver resolves a call ref to a routine symbol, so
// call_edges.target_symbol_id is always a routine and FindResolvedCallers can
// never return a row for anything else.
//
// v(ADP3 T3i review round 4): THIS HEADER IS THE SINGLE SOURCE for "which kinds
// are exempt from the call-site restriction, and why". The two CalledFrom call
// sites below, the ISymbolStore declaration in DRagLint.Core.Interfaces and the
// store implementation in DRagLint.Storage.SQLite all POINT HERE and write no
// kind list of their own -- because every hand-written enumeration of this set
// has so far been WRONG: once as a code literal (round 1, below) and twice as a
// five-kind paraphrase in comments, retired by round 4.
//
// THE EXEMPT SET IS THE WHOLE COMPLEMENT, NOT A SHORTLIST OF TYPE KINDS. Do not
// write the complement out. Build (this unit) has four callers -- the `document`
// path, doc drift, the CLI `hover` verb and the LSP hover -- and the CalledFrom
// gather has no kind gate of its own, so the two hover callers reach the exempt
// branch with whatever kind the cursor resolved to: skProperty, skField,
// skVarDecl, skConstDecl, skEnumValue, skForm, skUnit, the skSql* kinds and even
// skLocalVar / skParam, not merely the five documentable type kinds
// Doc.Batch.IsDocumentableKind admits.
//
// This -- not a list of "type-like" kinds -- is the correct gate for the
// CalledFrom gather's call-sites-only restriction. For a NON-routine symbol the
// unresolved bucket has never held call sites at all: it holds plain references
// to the symbol's NAME, which the renderer then labels "Called from:". The label
// is the defect; relabelling it (the planned "Used by:" for types) is owned by
// the render workstream. Restricting a non-routine to call sites therefore does
// not correct a caller list, it DELETES a reference list -- so we restrict
// exactly when the symbol could genuinely have callers, and the non-routine path
// stays byte-identical to pre-T3i for EVERY kind.
//
// ROUND 1 GOT THIS WRONG, and the way it was wrong is the lesson: the gate was a
// literal [skClass, skInterface, skRecord], which is the set
// DLTester DLT.D2b3.NoSelfCaller happens to pin -- the boundary was drawn by what a
// test covered rather than by the semantics. skEnum and skTypeAlias are equally
// documentable (see Doc.Batch.IsDocumentableKind) and silently lost their line.
// PINNED BY DLTester DLT.D2b3.NoSelfCaller (a class, including the
// NULL-enclosing unit-scope reference a Bug C regression once dropped) and
// tests/callresolve/run_callsite_kind_universe.ps1 (a class AND an enum).
//
// v(ADP3 T3k, Group 2c item 1): THE DECLARATION MOVED. It now lives in
// DRagLint.Core.Model, exported, and its full rationale lives on its DocInsight
// header there -- do not restate it here or anywhere else. T3i left this open on
// purpose: the covered-by walk held a literal copy of the
// same five kinds asking the same question, and collapsing it needed a code
// change that a comments-only round could not make. Both sites now read the one
// declaration. Core.Model rather than this unit because this unit already uses
// Doc.SymbolFacts in its implementation section, so exporting from here would
// have made the dependency mutual.

// Parses the return type from a signature: the text after the LAST ':' that is
// outside the parameter parentheses. '' when none (a procedure).
function ParseReturnType(const ASig: string): string;
var CloseP, Colon: Integer;
begin
  Result:= '';
  CloseP:= ASig.LastDelimiter(')');
  Colon := ASig.LastDelimiter(':');
  if (Colon > CloseP) and (Colon >= 0) then
    Result:= Trim(Copy(ASig, Colon + 2, MaxInt)).TrimRight([';']);
end;

// True for identifiers that appear as 'Word(' but are Pascal reserved words /
// control-flow / typecasts, not real call targets. Kept out of the Calls list.
//
// v(ADP3 T4f, register K24): the four ROUTINE keywords are here now. The Calls
// body-scan matches `Identifier(`, and an anonymous method or a procedural type
// writes exactly that -- `F := function(A: Integer): Integer` -- so every
// routine holding one rendered a callee literally named 'function'. Visible in
// T4b's own fixture output: AnonHost and InlineProcVar both emitted
// `/// Calls: F, function`. A word that is a reserved word cannot be a call
// target, which is the same reason the other fourteen are here; these four were
// simply never added because nothing in the corpora that built this list had an
// anonymous method in it.
type
  { Comment state the body scanners carry BETWEEN lines.

    Both scanners below used to declare their brace depth as a LOCAL, reset to
    zero on every line, so a block comment opened on an EARLIER line was
    invisible and its prose was read as code. Since the call scan matches
    "Identifier" followed by an open paren, ordinary English does match it: a
    comment reading "the defect (2026-08-14) was ..." yields a callee named
    `defect`, and ", so (in this case) ..." yields `so`. Measured 150 such
    entries across this repo's own committed documentation -- `constantly`,
    `unreferenced`, `untouched`, `until`, `yet` -- and that count is a FLOOR,
    since it only counted all-lowercase single tokens.

    Worse than noise: the block then ASSERTS A CALL THAT DOES NOT EXIST, the
    class this repo treats as more serious than an absent fact (the reason
    doc-param-not-in-signature was split out and raised to error). And it is
    self-reinforcing, because the rendered fact becomes prose the next
    extraction reads -- `defect` was harvested from a comment written in the
    same session by the pass that rendered it.

    Star-paren comments were not handled at all, on any line.

    Third unit to hit "a text scan cannot tell code from comment"; see
    DRagLint.Lint.SharedUnit's header, which argues it at length for dl:shared. }

  /// <summary>What the INDEX knows a bare name to be, for the one raise shape
  /// a text scanner cannot settle.</summary>
  /// <remarks>rnkUnknown is a real third answer and must not be folded into
  /// either other value: the RTL's own exception classes are absent from a
  /// project-scoped index, so "not found" has to keep the cast reading rather
  /// than suppress the tag.</remarks>
  TRaiseNameKind = (rnkUnknown, rnkType, rnkRoutine);

  /// <summary>Answers <see cref="TRaiseNameKind"/> for one bare name.</summary>
  TRaiseNameKindFunc = reference to function(const AName: string): TRaiseNameKind;

  /// <summary>The declared result type of the routine named AName, or '' when the index
  /// does not show ONE such type (no function of that name, or two that disagree). AOwner is the
  /// class a dotted call names (`raise TFoo.MakeError(..)` asks (TFoo, MakeError)); '' for a bare
  /// unit-level call.</summary>
  TRaiseFactoryClassFunc = reference to function(const AOwner, AName: string): string;

  TBodyScanState = record
    InBrace    : Integer; { brace-comment depth }
    InStarParen: Boolean; { star-paren comment  }
    { v(2026-09-15, PLAN-autofix-campaign 4.2 defect 1): the `on <Var>: <Type>
      do` handler bindings seen so far in this body, in source order, parallel
      arrays. `raise E` names the handler VARIABLE, and the scanner used to take
      that identifier as the class -- BASICSF.CopyRecords was documented with
      <exception cref="E">, a link to a class that does not exist. A bare
      `raise <Ident>` can never be a class (a class reference is not an object;
      `raise EFoo;` does not compile), so it is resolved through these bindings
      to the declared type, most recent binding first. Both raise scanners
      carry this state, so MineRaises and MineRaisesDetailed cannot disagree
      about what a re-raise names. }
    HandlerVars : TArray<string>;
    HandlerTypes: TArray<string>;
    { v(2026-09-15, INBOX-doc-raise-shapes-still-unresolved shape 3): a handler
      whose binding is WRAPPED --

          on E:
            Exception do

      -- was read on one line only, so it bound nothing and the `raise E` that
      followed then emitted no tag at all. These three fields make the binder
      resumable across lines, the same pending-state pattern CollectRaiseDetail
      already uses for a wrapped constructor, budget included. OnStage: 0 none,
      1 awaiting the variable, 2 awaiting the ':', 3 awaiting the type. }
    OnStage : Integer;
    OnVar   : string ;
    OnBudget: Integer;
    { v(2026-09-15, shape 2): the ONE question this text scanner cannot answer
      from text. `raise Ident(...)` is either a CAST to a type
      (`raise Exception(AcquireExceptionObject)`) or a CALL to a factory
      (`raise MakeError(42)`), and the two are syntactically identical. The
      index can tell them apart and MineRaises already holds a store, so the
      lookup is handed in here rather than the scanner growing a store
      dependency. nil (the Default state, and every non-doc caller of the
      shared scan) means "cannot ask", which keeps the historical cast reading
      -- see ResolveRaiseClass for why unknown must NOT become silence. }
    NameKind: TRaiseNameKindFunc;
    { 2.1 TAILS21A (D06): for a name NameKind calls a routine, the class that routine
      returns -- `raise RefusalOf(42)` with `function RefusalOf(..): EDfmWriteRefusal`
      raises an EDfmWriteRefusal. nil, or '' from it, keeps the historical silence. }
    FactoryClass: TRaiseFactoryClassFunc;
  end;

function IsCallSkipWord(const AWord: string): Boolean;
const
  { RESERVED WORDS ONLY. A reserved word cannot name a routine in Object Pascal,
    so skipping one can never hide a real callee -- which is why this list may be
    exhaustive while IsCompilerIntrinsic must stay deliberately narrow (Copy,
    Insert and Delete are absent from THAT list precisely because a project may
    define them). DIRECTIVES are therefore excluded here too: `name`, `index`,
    `read`, `write`, `message`, `out` and friends are legal identifiers.

    The list was 18 entries and the tail was missing, which showed up in the
    corpus sweep for comment-harvested callees: after the comment-state fix took
    that count from 150 to 1, the single survivor was `until` -- from a real
    `repeat ... until (cond)` in code, where `until (` matches the
    "Identifier followed by an open paren" call shape exactly. Every reserved
    word that can precede a parenthesis has the same problem. }
  SKIP: array[0..62] of string = (
    'and', 'array', 'as', 'asm', 'begin', 'case', 'class', 'const',
    'constructor', 'destructor', 'dispinterface', 'div', 'do', 'downto',
    'else', 'end', 'except', 'exports', 'file', 'finalization', 'finally',
    'for', 'function', 'goto', 'if', 'implementation', 'in', 'inherited',
    'initialization', 'inline', 'interface', 'is', 'label', 'library', 'mod',
    'nil', 'not', 'object', 'of', 'or', 'packed', 'procedure', 'program',
    'raise', 'record', 'repeat', 'resourcestring', 'set', 'shl', 'shr',
    'string', 'then', 'threadvar', 'to', 'try', 'type', 'unit', 'until',
    'uses', 'var', 'while', 'with', 'xor');
var W: string;
begin
  W:= LowerCase(AWord);
  for var S in SKIP do
    if W = S then Exit(True);
  Result:= False;
end;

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

// Scans ONE source line for call sites: an identifier immediately followed by
// '(' (allowing spaces before the paren). Adds each captured name to AAcc.
// Lexer-aware within the single line: skips '...' string literals (Pascal
// doubles '' for an embedded quote), stops at a // line comment, and tracks
// { } brace-comment depth. LIMITATION: a { } comment that OPENS on an earlier
// line is not seen here (we scan one line at a time) -- accepted best-effort
// for Chunk 1. Reserved words (if/while/etc.) are dropped via IsCallSkipWord.
procedure CollectCallIdents(const ALine: string; AAcc: TStringList; var AState: TBodyScanState);
var
  I, N, J, K   : Integer;
  Ident        : string ;
begin
  I:= 1;
  N:= Length(ALine);
  while I <= N do
  begin
    if AState.InBrace > 0 then
    begin
      if ALine[I] = '}' then Dec(AState.InBrace);
      Inc(I);
      Continue;
    end;
    if AState.InStarParen then
    begin
      if (ALine[I] = '*') and (I < N) and (ALine[I + 1] = ')') then
      begin
        AState.InStarParen:= False;
        Inc(I, 2);
        Continue;
      end;
      Inc(I);
      Continue;
    end;
    if ALine[I] = '{' then
    begin
      Inc(AState.InBrace);
      Inc(I);
      Continue;
    end;
    if (ALine[I] = '(') and (I < N) and (ALine[I + 1] = '*') then
    begin
      AState.InStarParen:= True;
      Inc(I, 2);
      Continue;
    end;
    if (ALine[I] = '/') and (I < N) and (ALine[I + 1] = '/') then Break; // line comment
    if ALine[I] = '''' then
    begin
      // Skip a single-quoted string; '' inside stays in-string.
      Inc(I);
      while I <= N do
      begin
        if ALine[I] = '''' then
        begin
          if (I < N) and (ALine[I + 1] = '''') then Inc(I, 2) // escaped quote
          else
          begin
            Inc(I);
            Break;
          end;
        end
        else Inc(I);
      end;
      Continue;
    end;
    if IsIdentStart(ALine[I]) then
    begin
      J:= I;
      while (J <= N) and IsIdentPart(ALine[J]) do Inc(J);
      Ident:= Copy(ALine, I, J - I);
      // Peek past spaces for a '(' -> this is a call site.
      K:= J;
      while (K <= N) and (ALine[K] = ' ') do Inc(K);
      // A DOTTED call contributes NOTHING to the bare-name bucket. This scan
      // matches `Identifier(`, so it captured only the LAST SEGMENT of a dotted
      // call: `raise EFreshError.Create('boom')` produced a callee literally
      // named `Create`, and every `Obj.Free` / `Q.Open` in the corpus did the
      // same. Those entries are not merely useless, they are WRONG -- a bare
      // `Create` in a Calls list reads as a call to some routine named Create,
      // when what the source says is "a method named Create on some type".
      //
      // The bucket exists for calls the RESOLVER could not bind. For a dotted
      // call the resolver had a receiver and failed to type it, so the honest
      // answer is silence, not a method name detached from its receiver -- the
      // same "absence over wrong" rule the resolver itself follows when it
      // refuses to bind a dotted call to a unit-level routine. A dotted call
      // that DOES resolve is unaffected: it is added, qualified, by the
      // call_edges pass before this fallback runs.
      var PrevCh: Char:= ' ';
      if I > 1 then PrevCh:= ALine[I - 1];
      if (K <= N) and (ALine[K] = '(') and (PrevCh <> '.') and not IsCallSkipWord(Ident) then
        AAcc.Add(Ident);
      I:= J;
      Continue;
    end;
    Inc(I);
  end;
end;

// Scans ONE source line for 'raise <Ident>' -- the whole-word keyword 'raise'
// followed by an identifier (the exception class). Adds the class name to AAcc.
// Shares CollectCallIdents' string handling and its CROSS-LINE comment state:
// prose is even likelier to fool this one, since "we raise EFoo when ..." inside
// a block comment names a class that is never raised, and the result is not a
// noisy fact line but a FABRICATED <exception cref> tag.
{ THE COMMENT STATE MACHINE, shared by both raise scanners.

  It was copied into CollectRaiseDetail when that was written, and the linter
  said so immediately: a 189-token duplicate-code finding against this very
  block, plus too-many-exit-points on the copy. Both are fixed by having ONE
  copy and calling it twice, which is what duplicate-code is for.

  CONTRACT: returns True when it CONSUMED characters, so the caller re-enters
  its loop with AIdx advanced. Returns False when the position is ordinary code
  -- and ALSO when a `//` ends the line, with ALineEnded set, because a `//`
  consumes nothing.

  THAT LAST CASE IS LOAD-BEARING. Returning True for `//` advances AIdx by
  nothing and sends the caller straight back to the same index forever: a
  lint-all spun at 100% CPU on 15 MB for ten minutes before it was killed.
  Stating the contract in terms of CONSUMPTION rather than "did I handle it"
  is what makes the right answer obvious.

  SINGLE EXIT by construction (an if/else chain, no Exit at all) -- the copy
  this replaces had six and tripped too-many-exit-points. }
function AdvanceCommentState(const ALine: string; var AIdx: Integer;
  var AScan: TBodyScanState; out ALineEnded: Boolean): Boolean;
var N: Integer;
begin
  N := Length(ALine);
  ALineEnded := False;
  Result := True;
  if AScan.InBrace > 0 then
  begin
    if ALine[AIdx] = '}' then Dec(AScan.InBrace);
    Inc(AIdx);
  end
  else if AScan.InStarParen then
  begin
    if (ALine[AIdx] = '*') and (AIdx < N) and (ALine[AIdx + 1] = ')') then
    begin
      AScan.InStarParen := False;
      Inc(AIdx, 2);
    end
    else Inc(AIdx);
  end
  else if ALine[AIdx] = '{' then
  begin
    Inc(AScan.InBrace);
    Inc(AIdx);
  end
  else if (ALine[AIdx] = '(') and (AIdx < N) and (ALine[AIdx + 1] = '*') then
  begin
    AScan.InStarParen := True;
    Inc(AIdx, 2);
  end
  else if (ALine[AIdx] = '/') and (AIdx < N) and (ALine[AIdx + 1] = '/') then
  begin
    ALineEnded := True;
    Result := False; { consumed nothing -- see the header }
  end
  else
    Result := False;
end;

{ Reads a dotted identifier chain (`A`, `A.B`, `A.B.C`) starting at AIdx, which
  must be an identifier start. Returns the segments and leaves AIdx just past
  the last one. No blanks are tolerated around the dots -- `raise E . Create`
  is legal Pascal and vanishingly rare, and tolerating it would make `raise E
  .` on a wrapped line read the next statement's first word as a member. }
function ReadIdentChain(const ALine: string; var AIdx: Integer): TArray<string>;
var
  N, S: Integer;
begin
  Result:= nil;
  N:= Length(ALine);
  while (AIdx <= N) and IsIdentStart(ALine[AIdx]) do
  begin
    S:= AIdx;
    while (AIdx <= N) and IsIdentPart(ALine[AIdx]) do Inc(AIdx);
    Result:= Result + [Copy(ALine, S, AIdx - S)];
    if (AIdx < N) and (ALine[AIdx] = '.') and IsIdentStart(ALine[AIdx + 1]) then Inc(AIdx)
    else Break;
  end;
end;

{ `on <Var>: <Type> do` -- records the binding Var -> Type (last segment of a
  dotted type) in AScan. AIdx is the position just past the word `on`. A
  type-only handler (`on Exception do`) binds nothing. Bindings are appended,
  so a name bound twice (`on E: EAbort do ... on E: EInOutError do ...`) is
  resolved to whichever binding is most recent at the raise -- which, in
  source order, is the enclosing handler's. }
const
  { A wrapped handler is one line of wrap in practice, and the budget exists for
    the same reason RAISE_DETAIL_BUDGET_LINES does: without it an `on` that
    never completes -- the last line of a body, a branch the preprocessor took
    away -- stays armed and binds whatever identifier turns up pages later. }
  HANDLER_WRAP_BUDGET_LINES = 2;

  { The binder's stages, named rather than spelled as case labels: `2` on its own
    does not say "we have the variable and are waiting for the colon", and this
    state is read in three places. ON_STAGE_NONE is also the Default() value, so
    a zeroed TBodyScanState is correctly "not mid-binding". }
  ON_STAGE_NONE  = 0;
  ON_STAGE_VAR   = 1;
  ON_STAGE_COLON = 2;
  ON_STAGE_TYPE  = 3;

{ The resumable half of `on <Var>: <Type> do`. Consumes as much of the binding
  as this line carries, starting at AIdx, and leaves AScan.OnStage non-zero when
  the line ran out mid-binding so the next line can finish it.

  Every path that is NOT "the line ended" disarms: a type-only handler
  (`on Exception do`, no colon), a dotted variable, an unparseable follow. That
  matters more than it looks -- staying armed on a shape that will never
  complete is how a bounded repair turns into a scanner that binds nonsense. }
procedure AdvanceHandlerBinding(const ALine: string; var AIdx: Integer; var AScan: TBodyScanState);
var
  N: Integer;
  C: TArray<string>;
begin
  N:= Length(ALine);
  while AScan.OnStage <> ON_STAGE_NONE do
  begin
    while (AIdx <= N) and (ALine[AIdx] = ' ') do Inc(AIdx);
    if AIdx > N then Exit; { the line ran out -- stay armed, see ResumeHandlerBinding }
    case AScan.OnStage of
      ON_STAGE_VAR: { awaiting the handler VARIABLE }
        begin
          if not IsIdentStart(ALine[AIdx]) then
          begin
            AScan.OnStage:= ON_STAGE_NONE;
            Continue;
          end;
          C:= ReadIdentChain(ALine, AIdx);
          if Length(C) <> 1 then
          begin
            AScan.OnStage:= ON_STAGE_NONE;
            Continue;
          end;
          AScan.OnVar  := C[0];
          AScan.OnStage:= ON_STAGE_COLON;
        end;
      ON_STAGE_COLON: { awaiting the ':' -- `on Exception do` binds nothing }
        begin
          if ALine[AIdx] <> ':' then
          begin
            AScan.OnStage:= ON_STAGE_NONE;
            Continue;
          end;
          Inc(AIdx);
          AScan.OnStage:= ON_STAGE_TYPE;
        end;
    else { awaiting the TYPE (last segment of a dotted one) }
      begin
        if not IsIdentStart(ALine[AIdx]) then
        begin
          AScan.OnStage:= ON_STAGE_NONE;
          Continue;
        end;
        C:= ReadIdentChain(ALine, AIdx);
        AScan.OnStage:= ON_STAGE_NONE;
        if Length(C) = 0 then Continue;
        AScan.HandlerVars := AScan.HandlerVars  + [AScan.OnVar];
        AScan.HandlerTypes:= AScan.HandlerTypes + [C[High(C)]];
      end;
    end; // case
  end; // while
end;

{ Called at the START of every body line by BOTH raise scanners, so MineRaises
  and MineRaisesDetailed cannot disagree about a wrapped handler any more than
  they can about a re-raise. Ages the budget first, so it counts LINES SINCE the
  `on` rather than lines scanned.

  KNOWN LIMIT, stated rather than hidden: this runs before the line's comment
  state is advanced, so a binding wrapped ACROSS a brace comment could read the
  comment's first word as the type. The budget bounds it to two lines and the
  shape is vanishingly rare; a fix would mean interleaving the binder with
  AdvanceCommentState, which is a bigger change than the defect. }
procedure ResumeHandlerBinding(const ALine: string; var AScan: TBodyScanState);
var
  Idx: Integer;
begin
  if AScan.OnStage = ON_STAGE_NONE then Exit;
  Dec(AScan.OnBudget);
  if AScan.OnBudget < 0 then
  begin
    AScan.OnStage:= ON_STAGE_NONE;
    Exit;
  end;
  Idx:= 1;
  AdvanceHandlerBinding(ALine, Idx, AScan);
end;

procedure RecordHandlerBinding(const ALine: string; AIdx: Integer; var AScan: TBodyScanState);
var
  Idx: Integer;
begin
  AScan.OnStage := ON_STAGE_VAR;
  AScan.OnVar   := '';
  AScan.OnBudget:= HANDLER_WRAP_BUDGET_LINES;
  Idx:= AIdx; { a LOCAL copy -- the callers step past the word `on` themselves }
  AdvanceHandlerBinding(ALine, Idx, AScan);
end;

{ The CLASS a `raise` names, or '' when the source does not say. AIdx is the
  identifier start after `raise` and is NOT advanced -- this is a peek, so both
  scanners keep their own stepping (CollectRaiseDetail needs to see the
  `.Ctor(` again to arm its message capture).

    raise EFoo.Create(...)                 -> EFoo      (segment before the ctor)
    raise System.SysUtils.Exception.Create -> Exception (was: System)
    raise Self.FErr;                       -> ''        (was: Self)
    raise Exception(AcquireExceptionObject) -> Exception (a cast; unchanged)
    raise MakeError(42);                   -> ''        (was: MakeError)
    raise TFoo.MakeError(42);              -> the result class MakeError declares (2.1; was: TFoo)
    raise E;   with `on E: EConvertError`  -> EConvertError (was: E)
    raise Err; no binding                  -> ''        (was: Err)

  The '' arms are "absence over wrong" -- a generated <exception cref> naming a
  class that does not exist is a FABRICATION, and this repo treats that as worse
  than silence.

  THE DOTTED ARM NEEDS THE `(`. `raise EFoo.Create(...)` and `raise Self.FErr`
  are the same chain shape and only the parenthesis separates them: the first
  ends in a CONSTRUCTOR (so the segment before it is the class), the second ends
  in a FIELD (so the whole chain is a variable and its class is stated nowhere
  the scanner can see). Taking the second-to-last segment unconditionally is
  what emitted cref="Self".

  COST OF THAT, STATED: `raise EFoo.Create;` -- a parameterless constructor
  written without parentheses -- now yields '' where it used to yield EFoo.
  Measured before choosing this rule: this repo has 49 dotted raises and ALL 49
  carry the parenthesis, so the shape is unobserved here. It is the honest
  direction anyway (a missing tag, not a wrong one), and it is what the filed
  note prescribes.

  THE SINGLE-SEGMENT-WITH-PAREN ARM NEEDS THE INDEX. `raise Ident(...)` is a
  cast or a factory call and text cannot say which, so the store answers when
  one was handed in. UNKNOWN KEEPS THE CAST READING, deliberately: a
  project-scoped index does not contain System.SysUtils.Exception, and turning
  "I have never heard of it" into silence would delete the correct tag from
  every `raise Exception(AcquireExceptionObject)` in the corpus. Only a name the
  index positively knows as a ROUTINE, and not as a type, suppresses. }
function ResolveRaiseClass(const ALine: string; AIdx: Integer; const AScan: TBodyScanState): string;
var
  Segs: TArray<string>;
  N   : Integer;
begin
  Result:= '';
  N:= Length(ALine);
  Segs:= ReadIdentChain(ALine, AIdx);
  if Length(Segs) = 0 then Exit;
  while (AIdx <= N) and (ALine[AIdx] = ' ') do Inc(AIdx);
  { The ONE peek the whole function turns on: a constructor call and a cast are
    parenthesised, a field chain and a bare variable are not. }
  var Parenthesised: Boolean:= (AIdx <= N) and (ALine[AIdx] = '(');
  if Length(Segs) >= 2 then
  begin
    { ...and with no paren the chain ends in a field, so it is a variable. }
    if Parenthesised then
    begin
      Result:= Segs[High(Segs) - 1];
      { 2.1 TAILS21H: a class-method FACTORY (TFoo.MakeError(..)) raises its declared result class,
        not TFoo; a constructor answers '' from the resolver and keeps the owner as before. }
      if Assigned(AScan.FactoryClass) then
      begin
        var Made: string:= AScan.FactoryClass(Result, Segs[High(Segs)]);
        if Made <> '' then Result:= Made;
      end;
    end;
    Exit;
  end;
  if Parenthesised then
  begin
    if not (Assigned(AScan.NameKind) and (AScan.NameKind(Segs[0]) = rnkRoutine)) then
      Result:= Segs[0]
    else if Assigned(AScan.FactoryClass) then
      Result:= AScan.FactoryClass('', Segs[0]); { 2.1 TAILS21A: the class the factory returns }
    Exit;
  end;
  for var B:= High(AScan.HandlerVars) downto 0 do
    if SameText(AScan.HandlerVars[B], Segs[0]) then Exit(AScan.HandlerTypes[B]);
end;

procedure CollectRaiseClass(const ALine: string; AAcc: TStringList; var AState: TBodyScanState);
var
  I, N, J, K : Integer;
  Ident      : string ;
  LineEnded  : Boolean;
begin
  { A handler binding left half-read at the end of the previous line finishes
    here, before anything else on this line is looked at -- so `on E:` /
    `Exception do` / `raise E` binds before the raise is resolved. }
  ResumeHandlerBinding(ALine, AState);

  I:= 1;
  N:= Length(ALine);
  while I <= N do
  begin
    { Was five inlined comment branches here; they are now AdvanceCommentState,
      shared with CollectRaiseDetail. Behaviour is unchanged -- same tests, same
      order of checks -- and the gate is that this repo's own lint report keeps
      the SAME doc-drift count, since ddExceptionNotRaised is downstream of this
      scanner. }
    if AdvanceCommentState(ALine, I, AState, LineEnded) then Continue;
    if LineEnded then Break;
    if ALine[I] = '''' then
    begin
      Inc(I);
      while I <= N do
      begin
        if ALine[I] = '''' then
        begin
          if (I < N) and (ALine[I + 1] = '''') then Inc(I, 2)
          else
          begin
            Inc(I);
            Break;
          end;
        end
        else Inc(I);
      end;
      Continue;
    end;
    if IsIdentStart(ALine[I]) then
    begin
      J:= I;
      while (J <= N) and IsIdentPart(ALine[J]) do Inc(J);
      Ident:= Copy(ALine, I, J - I);
      if SameText(Ident, 'on') then RecordHandlerBinding(ALine, J, AState);
      if SameText(Ident, 'raise') then
      begin
        // Skip spaces, then resolve the raised CLASS from what follows -- see
        // ResolveRaiseClass for the four shapes and why a bare variable is not
        // taken as a class name.
        K := J;
        while (K <= N) and (ALine[K] = ' ') do Inc(K);
        if (K <= N) and IsIdentStart(ALine[K]) then
        begin
          var E: Integer:= K;
          while (E <= N) and IsIdentPart(ALine[E]) do Inc(E);
          var Cls: string:= ResolveRaiseClass(ALine, K, AState);
          if Cls <> '' then AAcc.Add(Cls);
          I:= E;
          Continue;
        end;
      end;
      I:= J;
      Continue;
    end;
    Inc(I);
  end;
end;

{ THE MESSAGE HALF OF THE RAISE SCAN (INBOX-report-exceptions-raised-and-handled,
  ask 1). Deliberately a SECOND scanner rather than a widening of
  CollectRaiseClass: that one feeds Doc.Drift's ddExceptionNotRaised through a
  deduped, case-insensitive SET of class names, and this one must keep source
  order and duplicates so a class raised twice with two messages stays two
  facts.

  WHY IT NEEDS STATE ACROSS LINES. The raise it exists to describe is routinely
  wrapped:

      raise Exception.CreateFmt('CreateProcessW failed: %d',
                                [GetLastError]);

  so the literal can sit on a later line than the `raise`. The comment state was
  already carried across lines for exactly this reason; this adds the pending
  raise beside it.

  WHAT IT WILL NOT CLAIM, and why each is deliberate:
    * a literal that does not follow `.Ident(` -- so `raise EFoo;` never adopts
      the string from whatever statement comes next. SawCtorParen gates it.
    * anything past the statement's `;` -- Pending is dropped there.
    * anything more than BUDGET_LINES beyond the raise. A wrapped constructor is
      one or two lines; a literal further away is somebody else's.
    * a concatenated or computed message. The FIRST literal is taken verbatim,
      so `'a' + Foo` yields 'a'. That is a partial answer rather than a wrong
      one, and the guard pins it as observed behaviour rather than aspiration. }
const
  RAISE_DETAIL_BUDGET_LINES = 3;

type
  TRaiseDetailState = record
    Scan        : TBodyScanState; { comment depth, exactly as CollectRaiseClass }
    Pending     : Integer;        { index in AAcc awaiting a message; -1 = none }
    SawCtorParen: Boolean;        { passed `.Ident(` for that pending raise }
    Budget      : Integer;        { lines left in which the literal may appear }
  end;

// Reads one Pascal string literal starting at AIdx (which must be the opening
// quote) and returns its VALUE with doubled '' collapsed to a single quote.
// AIdx is advanced past the closing quote.
function ReadPascalLiteral(const ALine: string; var AIdx: Integer): string;
var N: Integer; Sb: TStringBuilder;
begin
  N := Length(ALine);
  Sb := TStringBuilder.Create;
  try
    Inc(AIdx); { past the opening quote }
    while AIdx <= N do
    begin
      if ALine[AIdx] = '''' then
      begin
        if (AIdx < N) and (ALine[AIdx + 1] = '''') then
        begin
          Sb.Append('''');
          Inc(AIdx, 2);
        end
        else
        begin
          Inc(AIdx);
          Break;
        end;
      end
      else
      begin
        Sb.Append(ALine[AIdx]);
        Inc(AIdx);
      end;
    end;
    Result := Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ The comment half of the scan, lifted out of CollectRaiseDetail.

  EXTRACTED FOR COMPLEXITY, and the linter is the reason it is stated: with
  these branches inline, CollectRaiseDetail measured cyclomatic 39 (max 30) and
  cognitive 77 (max 65) -- new code is held to the whole rule set, so the fix is
  to extract rather than to annotate.

  Returns True when it CONSUMED characters and the caller should re-enter its
  loop; AIdx is advanced. Returns False when the position is ordinary code, or
  when a `//` ends the line -- in that case ALineEnded is set and the caller
  must stop scanning the line.

  THE `//` CASE MUST RETURN FALSE, and this is not a style point: a `//` advances
  AIdx by nothing, so a True there sends the caller straight back into its loop
  at the same index forever. That is exactly what happened -- a lint-all spun at
  100% CPU on 15 MB for ten minutes before it was killed. `Result := True` as the
  default plus an early Exit is what made it easy to write; the contract is now
  stated in terms of CONSUMPTION, which is the property the caller depends on. }
procedure CollectRaiseDetail(const ALine: string; AAcc: TList<TRaiseDetail>;
  var AState: TRaiseDetailState);
var
  I, N, J, K: Integer;
  Ident     : string ;
  LineEnded : Boolean;

  procedure DropPending;
  begin
    AState.Pending := -1;
    AState.SawCtorParen := False;
  end;

  procedure SetPendingMessage(const AMsg: string);
  var D: TRaiseDetail;
  begin
    if (AState.Pending < 0) or (AState.Pending >= AAcc.Count) then Exit;
    D := AAcc[AState.Pending];          { TList<T> hands back a COPY for a record }
    D.Message := AMsg;
    AAcc[AState.Pending] := D;
    DropPending;
  end;

  { Opens a pending raise for the class named at AIdx. The SAME resolution
    CollectRaiseClass applies -- a re-raise through the handler variable names
    the handler's type, an unresolvable bare variable names nothing -- and an
    entry is added only when a class is known, so the two miners agree entry
    for entry. Extracted so the scanner body stays under the cognitive limit. }
  procedure OpenPendingRaiseAt(AIdx: Integer);
  var D: TRaiseDetail;
  begin
    D.ExcClass := ResolveRaiseClass(ALine, AIdx, AState.Scan);
    if D.ExcClass = '' then Exit;
    D.Message  := '';
    AAcc.Add(D);
    AState.Pending      := AAcc.Count - 1;
    AState.SawCtorParen := False;
    AState.Budget       := RAISE_DETAIL_BUDGET_LINES;
  end;

begin
  { A pending raise ages by one line at the START of each new line, so the
    budget counts LINES SINCE the raise rather than lines scanned. }
  if AState.Pending >= 0 then
  begin
    Dec(AState.Budget);
    if AState.Budget < 0 then DropPending;
  end;
  { ...and so does a handler binding left half-read, for the same reason and by
    the same rule as CollectRaiseClass. }
  ResumeHandlerBinding(ALine, AState.Scan);

  I := 1;
  N := Length(ALine);
  while I <= N do
  begin
    if AdvanceCommentState(ALine, I, AState.Scan, LineEnded) then Continue;
    if LineEnded then Break;
    if ALine[I] = '''' then
    begin
      var Lit: string := ReadPascalLiteral(ALine, I);
      if (AState.Pending >= 0) and AState.SawCtorParen then SetPendingMessage(Lit);
      Continue;
    end;
    { End of statement: whatever the pending raise was going to say, it is not
      in the next statement. }
    if ALine[I] = ';' then
    begin
      if AState.Pending >= 0 then DropPending;
      Inc(I);
      Continue;
    end;
    if IsIdentStart(ALine[I]) then
    begin
      J := I;
      while (J <= N) and IsIdentPart(ALine[J]) do Inc(J);
      Ident := Copy(ALine, I, J - I);
      if SameText(Ident, 'on') then RecordHandlerBinding(ALine, J, AState.Scan);
      if SameText(Ident, 'raise') then
      begin
        { A new raise abandons any pending one -- `raise A; raise B.Create('x')`
          must not give A the message that belongs to B. }
        DropPending;
        K := J;
        while (K <= N) and (ALine[K] = ' ') do Inc(K);
        if (K <= N) and IsIdentStart(ALine[K]) then
        begin
          var E: Integer := K;
          while (E <= N) and IsIdentPart(ALine[E]) do Inc(E);
          OpenPendingRaiseAt(K);
          I := E;
          Continue;
        end;
        { `raise;` -- a bare re-raise. Nothing to name, nothing to describe. }
        I := J;
        Continue;
      end;
      { `.Ident(` after a pending raise opens the constructor whose first
        literal we are willing to take. }
      if AState.Pending >= 0 then
      begin
        K := J;
        while (K <= N) and (ALine[K] = ' ') do Inc(K);
        if (K <= N) and (ALine[K] = '(') and (I > 1) and (ALine[I - 1] = '.') then
          AState.SawCtorParen := True;
      end;
      I := J;
      Continue;
    end;
    Inc(I);
  end;
end;

{ THE HANDLER HALF OF THE EXCEPTION SCAN (INBOX-report-exceptions-raised-and-
  handled, gap 3). A third pass over the same body lines, on the same
  TBodyScanState as the two raise miners, so the three agree about comments
  and string literals by construction.

  WHAT IT TRACKS, and no more: a stack of block frames (what the next `end`
  closes -- begin/case/asm/record or a try in one of its three phases), the
  handlers currently open inside except frames, and a resumable reader for
  the `on [Var:] Type do` clause, which wraps across lines in real code
  exactly as the raise binder found it does.

  WHERE THE HARD PART IS: `else`. Inside an except block it opens the
  catch-all arm, but inside a handler's single-statement body it may belong
  to an `if` (`on E: EFoo do if a then b else c;`). The disambiguation is a
  count of `if`s seen at the handler's own depth: an `else` while that count
  is positive is the if's; otherwise it is the except's. A `case` pushes a
  frame, so its `else` never reaches this test.

  A BARE `except ... end` WITH NO `on` IS A HANDLER: the implicit catch-all,
  reported as Exception. It is opened at `except` and deleted again the
  moment an `on` arrives before any statement -- the two shapes are
  exclusive in the grammar, and this is how the scanner tells them apart
  without lookahead.

  KEYWORDS ARE NOT KEYWORDS AFTER A DOT OR AN AMPERSAND. `X.Object`,
  `&End`: a member or an escaped identifier is never a frame. }
const
  BF_BLOCK   = 0; { begin / case / asm / record: a plain `end` }
  BF_TRY     = 1; { try, before its except or finally }
  BF_EXCEPT  = 2; { the except half: handlers live here }
  BF_FINALLY = 3;

  OC_NONE  = 0; { the on-clause reader's stages }
  OC_FIRST = 1; { after `on`: a variable, or the type itself }
  OC_TYPE  = 2; { after `Var:` -- the type }
  OC_DO    = 3; { after the type -- `do` }

  { The tokens after which a bare identifier chain followed by `;` is a
    procedure statement (`Abort;`) rather than an operand. }
  STMT_START: array[0..9] of string = (
    ';', 'do', 'then', 'else', 'begin', 'except', 'try', 'finally', 'repeat', ':');

type
  TOpenHandler = record
    Idx     : Integer; { into the accumulator }
    Depth   : Integer; { Length(Frames) when the body began -- inside the except frame }
    VarName : string ; { `on E:` -- '' for a type-only, else- or implicit handler }
    OpenIfs : Integer; { `if`s at Depth whose `else` is still owed }
    Implicit: Boolean; { the bare-except catch-all; closes only with its `end` }
    SawStmt : Boolean; { any statement token yet -- IsEmpty is its negation }
  end;

  THandlersScanState = record
    Scan    : TBodyScanState;
    Frames  : TArray<Integer>;
    Handlers: TArray<TOpenHandler>; { open handlers, innermost last }
    OcStage : Integer;
    OcVar   : string ;
    OcType  : string ;
    OcBudget: Integer;
    PrevTok : string ; { previous significant token, lowercased -- statement-position test }
  end;

function LastDottedSegment(const AName: string): string;
begin
  var P: Integer:= LastDelimiter('.', AName);
  Result:= if P > 0 then Copy(AName, P + 1, MaxInt) else AName;
end;

function IsStatementStart(const ATok: string): Boolean;
begin
  for var S in STMT_START do
    if ATok = S then Exit(True);
  Result:= False;
end;

{ Innermost open handler, or -1. }
function TopHandler(const AState: THandlersScanState): Integer;
begin
  Result:= High(AState.Handlers);
end;

{ True when an open handler's body is at the current frame depth -- the only
  place `;`, `else`, `on` and `if` mean anything to this scanner. }
function HandlerAtDepth(const AState: THandlersScanState): Boolean;
begin
  Result:= (Length(AState.Handlers) > 0)
       and (AState.Handlers[High(AState.Handlers)].Depth = Length(AState.Frames));
end;

function TopFrame(const AState: THandlersScanState): Integer;
begin
  Result:= if Length(AState.Frames) = 0 then -1 else AState.Frames[High(AState.Frames)];
end;

procedure MarkStatement(var AState: THandlersScanState);
begin
  if Length(AState.Handlers) > 0 then
    AState.Handlers[High(AState.Handlers)].SawStmt:= True;
end;

procedure OpenHandler(AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState;
  const AExcClass, AVarName: string; AImplicit: Boolean);
begin
  var H: TDocHandlerFact:= Default(TDocHandlerFact);
  H.ExcClass:= AExcClass;
  AAcc.Add(H);
  var O: TOpenHandler:= Default(TOpenHandler);
  O.Idx     := AAcc.Count - 1;
  O.Depth   := Length(AState.Frames);
  O.VarName := AVarName;
  O.Implicit:= AImplicit;
  AState.Handlers:= AState.Handlers + [O];
end;

{ Records the body's emptiness and forgets the handler. The fact itself was
  added when the handler opened; only IsEmpty is decided at close. }
procedure CloseTopHandler(AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState);
begin
  var O: TOpenHandler:= AState.Handlers[High(AState.Handlers)];
  var H: TDocHandlerFact:= AAcc[O.Idx];
  H.IsEmpty:= not O.SawStmt;
  AAcc[O.Idx]:= H;
  SetLength(AState.Handlers, Length(AState.Handlers) - 1);
end;

procedure PopFrame(AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState);
begin
  if Length(AState.Frames) = 0 then Exit;
  SetLength(AState.Frames, Length(AState.Frames) - 1);
  { Anything open deeper than the stack now reaches was inside the block that
    just closed -- the except block's own `end` is how its last handler ends. }
  while (Length(AState.Handlers) > 0)
    and (AState.Handlers[High(AState.Handlers)].Depth > Length(AState.Frames)) do
    CloseTopHandler(AAcc, AState);
end;

{ Consumes as much of `[Var:] Type do` as this line carries from AIdx. Leaves
  OcStage non-zero when the line ran out; every non-continuation shape
  disarms, for the reason AdvanceHandlerBinding states: an armed reader that
  cannot complete binds nonsense pages later. On `do` it opens the handler.
  The same three-stage skeleton as AdvanceHandlerBinding on purpose -- it is
  reading the same clause -- but it must also keep the TYPE of a type-only
  handler, which the binder has no reason to.
  REVIEWED 2026-09-17, dl:ok duplicate-code. The stage loop mirrors
  AdvanceHandlerBinding by design; folding the two would hand the raise
  miners a handler list they do not want and this reader a binder that
  drops type-only handlers. Two readers of one clause, stated. }
procedure AdvanceOnClause(const ALine: string; var AIdx: Integer;
  AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState);
var
  N: Integer;
  C: TArray<string>;
begin
  N:= Length(ALine);
  while AState.OcStage <> OC_NONE do
  begin
    while (AIdx <= N) and (ALine[AIdx] = ' ') do Inc(AIdx);
    if AIdx > N then Exit; { the line ran out -- stay armed }
    if (AState.OcStage <> OC_DO) and (not IsIdentStart(ALine[AIdx])) then
    begin
      AState.OcStage:= OC_NONE;
      Continue;
    end;
    case AState.OcStage of
      OC_FIRST:
        begin
          C:= ReadIdentChain(ALine, AIdx);
          while (AIdx <= N) and (ALine[AIdx] = ' ') do Inc(AIdx);
          if (AIdx <= N) and (ALine[AIdx] = ':') and (Length(C) = 1) then
          begin
            AState.OcVar  := C[0];
            AState.OcStage:= OC_TYPE;
            Inc(AIdx);
          end
          else
          begin
            AState.OcType := C[High(C)];
            AState.OcStage:= OC_DO;
          end;
        end;
      OC_TYPE:
        begin
          C:= ReadIdentChain(ALine, AIdx);
          AState.OcType := C[High(C)];
          AState.OcStage:= OC_DO;
          { The binding the raise miners keep, kept here too, so a `raise E`
            through an OUTER handler's variable still resolves to its type. }
          AState.Scan.HandlerVars := AState.Scan.HandlerVars  + [AState.OcVar];
          AState.Scan.HandlerTypes:= AState.Scan.HandlerTypes + [AState.OcType];
        end;
    else { OC_DO }
      begin
        AState.OcStage:= OC_NONE;
        if not IsIdentStart(ALine[AIdx]) then Continue;
        C:= ReadIdentChain(ALine, AIdx);
        if (Length(C) = 1) and SameText(C[0], 'do') then
        begin
          OpenHandler(AAcc, AState, AState.OcType, AState.OcVar, {AImplicit=}False);
          AState.PrevTok:= 'do';
        end;
      end;
    end; // case
  end; // while
end;

{ `on` inside an except frame: whatever handler was open at this depth is
  over, and the reader is armed for the clause that follows AIdx. }
procedure BeginOnClause(const ALine: string; var AIdx: Integer;
  AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState);
begin
  if HandlerAtDepth(AState) then
  begin
    var Top: TOpenHandler:= AState.Handlers[High(AState.Handlers)];
    if Top.Implicit and (not Top.SawStmt) then
    begin
      { `except on ...`: the catch-all opened at `except` was never one. }
      AAcc.Delete(Top.Idx);
      SetLength(AState.Handlers, Length(AState.Handlers) - 1);
    end
    else CloseTopHandler(AAcc, AState);
  end;
  AState.OcStage := OC_FIRST;
  AState.OcVar   := '';
  AState.OcType  := '';
  AState.OcBudget:= HANDLER_WRAP_BUDGET_LINES;
  AdvanceOnClause(ALine, AIdx, AAcc, AState);
end;

{ `else` inside an except frame: the if's, if one is owed; otherwise the
  catch-all arm, which ends whatever handler was open. }
procedure HandleExceptElse(AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState);
begin
  if HandlerAtDepth(AState) and (AState.Handlers[TopHandler(AState)].OpenIfs > 0) then
  begin
    Dec(AState.Handlers[TopHandler(AState)].OpenIfs);
    Exit;
  end;
  if HandlerAtDepth(AState) then CloseTopHandler(AAcc, AState);
  OpenHandler(AAcc, AState, 'Exception', '', {AImplicit=}False);
end;

{ The structural keywords: frames and handler boundaries. Returns True when
  AWord (already lowercased, already known not to be escaped) was one. }
function HandleStructureWord(const ALine, AWord: string; var AIdx: Integer;
  AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState): Boolean;
begin
  Result:= True;
  if AWord = 'try' then
    AState.Frames:= AState.Frames + [BF_TRY]
  else if (AWord = 'begin') or (AWord = 'case') or (AWord = 'asm') or (AWord = 'record') then
    AState.Frames:= AState.Frames + [BF_BLOCK]
  else if AWord = 'end' then
    PopFrame(AAcc, AState)
  else if AWord = 'except' then
  begin
    if TopFrame(AState) = BF_TRY then
    begin
      AState.Frames[High(AState.Frames)]:= BF_EXCEPT;
      OpenHandler(AAcc, AState, 'Exception', '', {AImplicit=}True);
    end;
  end
  else if AWord = 'finally' then
  begin
    if TopFrame(AState) = BF_TRY then AState.Frames[High(AState.Frames)]:= BF_FINALLY;
  end
  else if (AWord = 'on') and (TopFrame(AState) = BF_EXCEPT) then
    BeginOnClause(ALine, AIdx, AAcc, AState)
  else if (AWord = 'else') and (TopFrame(AState) = BF_EXCEPT) then
    HandleExceptElse(AAcc, AState)
  else
    Result:= False;
end;

{ `raise` inside a handler body. AIdx is just past the word; it is moved past
  the operand when there is one. }
procedure RecordRaise(const ALine: string; var AIdx: Integer;
  AAcc: TList<TDocHandlerFact>; const AState: THandlersScanState);
var
  N, K: Integer;
begin
  N:= Length(ALine);
  var Top: TOpenHandler:= AState.Handlers[TopHandler(AState)];
  var H: TDocHandlerFact:= AAcc[Top.Idx];
  K:= AIdx;
  while (K <= N) and (ALine[K] = ' ') do Inc(K);
  if (K > N) or (not IsIdentStart(ALine[K])) then
    H.Reraises:= True { `raise;` -- and `raise` at the end of a line, as CollectRaiseDetail reads it }
  else
  begin
    var E: Integer:= K;
    var Segs: TArray<string>:= ReadIdentChain(ALine, E);
    if (Length(Segs) = 1) and (Top.VarName <> '') and SameText(Segs[0], Top.VarName) then
      H.Reraises:= True
    else
    begin
      var Cls: string:= ResolveRaiseClass(ALine, K, AState.Scan);
      if Cls = '' then H.RaisesUnnamed:= True
      else if H.RaisesCls = '' then H.RaisesCls:= Cls;
    end;
    AIdx:= E;
  end;
  AAcc[Top.Idx]:= H;
end;

{ An identifier chain inside a handler body, read from AStart. It is a CALL
  when a `(` follows, or when it stands in statement position and a `;` (or
  the line end) follows -- `Abort;`. AIdx is moved past the chain. }
procedure RecordCall(const ALine: string; AStart: Integer; out AIdx: Integer;
  AAcc: TList<TDocHandlerFact>; const AState: THandlersScanState);
var
  N, K: Integer;
begin
  N:= Length(ALine);
  var E: Integer:= AStart;
  var Chain: TArray<string>:= ReadIdentChain(ALine, E);
  K:= E;
  while (K <= N) and (ALine[K] = ' ') do Inc(K);
  var IsCall: Boolean:= (K <= N) and (ALine[K] = '(');
  if not IsCall then
    IsCall:= ((K > N) or (ALine[K] = ';')) and IsStatementStart(AState.PrevTok);
  AIdx:= E;
  if not IsCall then Exit;
  var Idx: Integer:= AState.Handlers[TopHandler(AState)].Idx;
  var H: TDocHandlerFact:= AAcc[Idx];
  var Name: string:= string.Join('.', Chain);
  for var Known in H.Calls do
    if SameText(Known, Name) then Exit;
  H.Calls:= H.Calls + [Name];
  AAcc[Idx]:= H;
end;

{ One keyword or identifier, of a handler body or of the surrounding code.
  AIdx is just past the word; AStart is where it began (to see the char
  before it). Moves AIdx past whatever else it consumed -- a raise operand, a
  dotted chain, an on-clause. Owns AState.PrevTok. }
procedure HandleBodyWord(const ALine: string; const AWord: string; AStart: Integer;
  var AIdx: Integer; AAcc: TList<TDocHandlerFact>; var AState: THandlersScanState);
begin
  var W: string:= LowerCase(AWord);
  AState.PrevTok:= W;
  { A member name or an escaped identifier is never a keyword, and its chain
    was already read from its head. }
  if (AStart > 1) and CharInSet(ALine[AStart - 1], ['.', '&']) then Exit;
  { A nested try or case IS a statement of the handler it sits in; a plain
    begin..end is not -- `on E: EFoo do begin end` is the empty shape. }
  if (W = 'try') or (W = 'case') or (W = 'asm') then MarkStatement(AState);
  if HandleStructureWord(ALine, W, AIdx, AAcc, AState) then Exit;
  { From here on the word is a statement token of whichever handler is open. }
  if Length(AState.Handlers) = 0 then Exit;
  MarkStatement(AState);
  if (W = 'if') and HandlerAtDepth(AState) then
    Inc(AState.Handlers[TopHandler(AState)].OpenIfs)
  else if W = 'raise' then
    RecordRaise(ALine, AIdx, AAcc, AState)
  else if not IsCallSkipWord(W) then
    RecordCall(ALine, AStart, AIdx, AAcc, AState);
end;

procedure CollectHandlers(const ALine: string; AAcc: TList<TDocHandlerFact>;
  var AState: THandlersScanState);
var
  I, N, J  : Integer;
  Ident    : string ;
  LineEnded: Boolean;
begin
  I:= 1;
  N:= Length(ALine);
  { An on-clause left half-read on the previous line finishes here, aged by
    the same budget rule as the raise binder, and the scan CONTINUES from
    where the reader stopped -- restarting at column 1 would re-read the
    clause's own words as the new handler's first statement. }
  if AState.OcStage <> OC_NONE then
  begin
    Dec(AState.OcBudget);
    if AState.OcBudget < 0 then AState.OcStage:= OC_NONE
    else AdvanceOnClause(ALine, I, AAcc, AState);
  end;
  while I <= N do
  begin
    if AdvanceCommentState(ALine, I, AState.Scan, LineEnded) then Continue;
    if LineEnded then Break;
    if ALine[I] = '''' then
    begin
      ReadPascalLiteral(ALine, I);
      MarkStatement(AState);
      AState.PrevTok:= '''';
      Continue;
    end;
    if IsIdentStart(ALine[I]) then
    begin
      J:= I;
      while (J <= N) and IsIdentPart(ALine[J]) do Inc(J);
      Ident:= Copy(ALine, I, J - I);
      HandleBodyWord(ALine, Ident, I, J, AAcc, AState); { owns PrevTok; may move J }
      I:= J;
      Continue;
    end;
    if ALine[I] = ';' then
    begin
      if HandlerAtDepth(AState) and (not AState.Handlers[TopHandler(AState)].Implicit) then
        CloseTopHandler(AAcc, AState);
      AState.PrevTok:= ';';
      Inc(I);
      Continue;
    end;
    { Any other character is a statement token of the open handler: `:=`,
      `(`, a digit. Whitespace is not. }
    if ALine[I] > ' ' then
    begin
      MarkStatement(AState);
      AState.PrevTok:= if ALine[I] = ':' then ':' else '';
    end;
    Inc(I);
  end;
end;

{ PERF -- one whole-file read per file instead of five per DECLARATION.

  Build reads the source with TFile.ReadAllLines in four separate places (the
  interface-comment harvest, the return-case miner, the Calls scan and the
  Raises scan), plus ReadDeclLine below, and each read decodes the whole file
  from ANSI and splits it into lines. Build runs ONCE PER DECLARATION -- in
  `document` and again in the doc-drift lint rule -- so a unit with N documented
  decls re-read and re-split itself on the order of 5N times. On YADF, 8 files
  and 188 decls, that was 18.3 s of a 20.1 s doc-drift phase; the same work sits
  under `document --project`.

  Single-entry, which is the right size rather than merely the easy one: the
  four reads WITHIN one Build call are always the same file, so even in the
  worst interleaving this collapses 5 reads to 1, and when decls arrive grouped
  by file (the common case) it collapses the whole file's decls to 1. A
  dictionary would add unbounded memory for the remainder.

  KEYED ON LAST-WRITE-TIME, not just path, because `document --apply` REWRITES
  the files this cache describes. A path-only key would serve pre-edit lines to
  a post-edit run and quietly produce facts for source that no longer exists.
  Cost is one stat per call against a full read and decode. }
{ 2.0 LINTSPEED: SRC_CACHE_FILES entries instead of one, replaced in turn. Since the raise miners follow calls
  into callees, consecutive reads alternate between the units of those callees; with a single entry each
  alternation read, decoded and split a whole unit again. Still bounded, still keyed on the write time. }
const
  SRC_CACHE_FILES = 16;

type
  TSrcCacheEntry = record
    Path : string         ;
    Stamp: TSourceStamp   ;
    Lines: TArray<string> ;
  end;

var
  GSrcCache     : array[0..SRC_CACHE_FILES - 1] of TSrcCacheEntry;
  GSrcCacheNext : Integer        ; { the entry the next new file replaces }
  GSrcFilesRead : TStringList    ; { 152b DOCU: see ResetSourceFilesRead }

procedure ResetSourceFilesRead;
begin
  GSrcFilesRead.Clear;
end;

function SourceFilesRead: TArray<string>;
begin
  Result:= GSrcFilesRead.ToStringArray;
end;

procedure NoteSourceFilesRead(const APaths: TArray<string>);
begin
  for var P: string in APaths do GSrcFilesRead.Add(P);
end;

function SourceLines(const AFilePath: string): TArray<string>;
var
  Stamp: TSourceStamp;
  Slot : Integer  ;
begin
  Result:= nil;
  if AFilePath = '' then Exit;
  GSrcFilesRead.Add(AFilePath); { asked for = depended on, whether or not the read succeeds }
  Stamp:= KeptSourceStampOf(AFilePath); { 2.12: one question to the system for each file of a run }
  if not Stamp.Valid then Exit; { missing/unreadable -- same tolerant contract as the reads it replaces }
  Slot:= -1;
  for var I: Integer:= 0 to High(GSrcCache) do
    if GSrcCache[I].Path = AFilePath then
    begin
      if (GSrcCache[I].Stamp.Written = Stamp.Written) and (GSrcCache[I].Stamp.Size = Stamp.Size) then Exit(GSrcCache[I].Lines);
      Slot:= I; { the file was rewritten: its entry is replaced }
      Break;
    end;
  if Slot < 0 then
  begin
    Slot:= GSrcCacheNext;
    GSrcCacheNext:= (GSrcCacheNext + 1) mod SRC_CACHE_FILES;
  end;
  try
    Result:= ReadSourceFileLines(AFilePath);
  except  // dl:ok bare-except@a5b1 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller; REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
    GSrcCache[Slot].Path:= '';
    Exit(nil);
  end;
  GSrcCache[Slot].Path := AFilePath;
  GSrcCache[Slot].Stamp:= Stamp;
  GSrcCache[Slot].Lines:= Result;
end;

// Reads the 1-based ALine of AFilePath, trimmed. '' on any error (missing
// file, out-of-range line) -- same tolerant pattern the Calls/Raises sections
// above use for their own reads (source is strict ANSI/CRLF per repo
// convention). Now served from SourceLines' memo.
{ The declaration line, WITH ITS COMMENTS BLANKED.

  Every consumer of this line regex-matches it for DIRECTIVES -- virtual,
  dynamic, abstract, override, deprecated, and the constructor test -- so comment
  text on the line was being read as part of the declaration:

    procedure Foo; // override in subclasses     -> documented as override
    procedure Bar; // deprecated;                -> a fabricated <deprecated> tag

  Both write a FALSE CLAIM into generated documentation, which this repo treats
  as worse than an absent fact. Fixed HERE rather than in each detector because
  this is the one function they all read through -- DetectDeprecated,
  DetectMethodDirectives, and DRagLint.Doc.Drift's own decl-line read -- so a
  fifth consumer cannot reintroduce it.

  StripPasCommentsKeepLayout blanks comments to spaces and PRESERVES STRING
  LITERAL CONTENT (it tracks string state only so that a slash-slash or brace
  inside a literal opens nothing). That distinction is load-bearing: masking
  strings would destroy the message in `deprecated 'use Bar instead'`, which
  DetectDeprecated extracts. Layout is preserved, so the Trim below and any
  column arithmetic behave as before.

  Same function ParseUsesFromContent and ParseDprUses scrub with -- one
  implementation. This is the family whose every previous instance came from a
  site growing its own half-scanner. }
// 152b DOC handover; declared in the interface (Doc.Drift calls it too).
function SkipDeclAttributeGroup(const S: string): Integer;
var
  I, Depth: Integer;
  InStr   : Boolean;
begin
  Result:= 0;
  Depth := 0;
  InStr := False;
  for I:= 1 to Length(S) do
  begin
    if S[I] = '''' then InStr:= not InStr
    else if not InStr then
    begin
      if S[I] = '[' then Inc(Depth)
      else if S[I] = ']' then
      begin
        Dec(Depth);
        if Depth = 0 then Exit(I);
      end;
    end;
  end;
end;

// 152b DOC handover: an attribute group `[Test] [Ignore('why: x')]` sits on the
// symbol's index start line, so the line read here could be attribute text, not the
// heading (its argument was then read as the signature). Leading `[...]` groups are
// dropped, quote- and nesting-aware; an attribute-only line moves on to the next
// one, up to MAX_ATTR_LINES. An unbalanced group (multi-line attribute) -> ''.
// Pinned by DLTester DLT.D2b2.DocAttrDeclApply152b (lane DOC).
function ReadDeclLine(const AFilePath: string; ALine: Integer): string;
const
  MAX_ATTR_LINES = 8; // attribute-only lines skipped above the heading
var
  Lines: TArray<string>;
  I, L : Integer      ;
  S    : string       ;
begin
  Result:= '';
  if (AFilePath = '') or (ALine <= 0) then Exit;
  Lines:= SourceLines(AFilePath);
  for I:= ALine - 1 to Min(ALine - 1 + MAX_ATTR_LINES, Length(Lines)) - 1 do
  begin
    S:= Trim(StripPasCommentsKeepLayout(Lines[I]));
    while (S <> '') and (S[1] = '[') do
    begin
      L:= SkipDeclAttributeGroup(S);
      if L = 0 then Exit; // unbalanced (multi-line attribute): nothing reliable to read
      S:= Trim(Copy(S, L + 1, MaxInt));
    end;
    if S <> '' then Exit(S);
  end;
end;

{ v(Q0, 2026-08-14): is the declaring unit marked `dl:shared`?

  Asked once per Build, i.e. once per DECLARATION, so it gets the same
  single-entry stamp-keyed memo as SourceLines above and for the same two
  reasons: decls arrive grouped by file, and `document --apply` rewrites these
  files mid-run, so a path-only key would answer for the pre-edit text.

  NOT built on SourceLines' line array. TSharedUnit.IsSharedText runs a
  comment/string state machine over the raw text, and that machine is the whole
  point of it -- it is what stops `dl:shared` inside a string literal counting as
  a marker and what lets a marker on the second line of a braced header block
  count as one. Rejoining split lines to feed it would be a second encoding of
  the file's structure sitting next to the audited one. }
var
  GShrCachePath : string    ;
  GShrCacheStamp: TSourceStamp;
  GShrCacheValue: Boolean   ;

function UnitIsShared(const AFilePath: string): Boolean;
begin
  Result:= False;
  if AFilePath = '' then Exit;
  var Stamp: TSourceStamp:= KeptSourceStampOf(AFilePath);
  if not Stamp.Valid then Exit; { missing/unreadable -- unmarked, which is the no-change answer }
  if (GShrCachePath = AFilePath) and (GShrCacheStamp.Written = Stamp.Written) and (GShrCacheStamp.Size = Stamp.Size) then Exit(GShrCacheValue);
  GShrCacheValue:= TSharedUnit.IsShared(AFilePath);
  GShrCachePath := AFilePath;
  GShrCacheStamp:= Stamp;
  Result        := GShrCacheValue;
end;

// v(ADP3 T7): fills AFacts.HarvestedSummary / .HarvestedRemarks from the
// hand-written comment above ASym's INTERFACE declaration, or leaves both '' when
// there is nothing acceptable there. Never raises: an unreadable file, a stale
// line number, or a rejected block all mean "no harvested text", which is the
// same absent-not-wrong stance the rest of this unit takes.
//
// See the call site in Build for WHY the scan starts above the existing doc
// region rather than at the declaration line.
// The line a harvest scan should actually start from, given a 1-based
// declaration/definition line: walk UP over any doc region already sitting
// there, so the candidate is the comment ABOVE it.
//
// Load-bearing for idempotency, and it is the T7 fix: MergeComment writes its
// `///` block immediately above the declaration, i.e. BETWEEN the harvested
// comment and the declaration. A second run scanning from the declaration would
// meet `///` first, get hrNone (Task 6's already-DocInsight rule), find
// HarvestedSummary empty, and DROP the summary the first run wrote.
function HarvestStartLine(const ALines: TArray<string>; ADeclLine: Integer): Integer;
var i: Integer;
begin
  Result:= ADeclLine;
  i     := Result - 2;                                     // 0-based, the line above
  if (i >= 0) and (Trim(ALines[i]) = '') then Dec(i);      // FindDocRegionAbove's AllowGap = 1
  while (i >= 0) and Trim(ALines[i]).StartsWith('///') do
  begin
    Result:= i + 1;
    Dec(i);
  end;
end;

// v(PHASE A3, ruling D-3): mines each parameter's MEANING from comments written
// inside the declaration's own parameter list.
//
// WHERE THE TEXT COMES FROM, and why no file is read. The INDEXED signature
// preserves the parameter list VERBATIM, comments and all -- confirmed against a
// real index:
//
//   "(AFirst: Integer { how many times to repeat }; ASecond: string): Integer"
//
// so the meaning is already in hand wherever the author wrote it, with no second
// source read and no dependency on line numbers that go stale.
//
// THE ATTACHMENT RULE, from D-3's own words -- a comment "sitting next to that
// parameter inside the parameter list, between the commas / parentheses that
// separate it from its neighbours":
//
//   * a comment beside ONE NAME belongs to that name alone
//         (ALeft { the left edge }, ARight: Integer)
//   * a comment after the shared TYPE belongs to every name in that group
//         (ALeft, ARight: Integer { a coordinate, in pixels })
//   * a name's own comment WINS over its group's, being the more specific of
//     the two statements about it.
//
// Never invents: a parameter the source says nothing about yields no entry at
// all, which is what leaves its emitted <param> body empty.
// Strips a leading const/var/out/in qualifier from one name chunk.
function StripParamQualifier(const AChunk: string): string;
const
  QUALIFIERS: array[0..3] of string = ('const ', 'var ', 'out ', 'in ');
var
  Q: string;
begin
  Result:= Trim(AChunk);
  for Q in QUALIFIERS do
    if LowerCase(Result).StartsWith(Q) then
    begin
      Result:= Trim(Copy(Result, Length(Q) + 1, MaxInt));
      Break;
    end;
end;

// Splits AText on ASep at bracket depth 0. Braces are deliberately NOT depth --
// ExtractPascalComments removes every comment from a part before any name is read.
function SplitTopLevel(const AText: string; ASep: Char): TArray<string>;
var
  J, D: Integer;
  Acc : string ;
begin
  Result:= nil;
  Acc   := '';
  D     := 0;
  for J:= 1 to Length(AText) do
  begin
    if CharInSet(AText[J], ['(', '[']) then Inc(D)
    else if CharInSet(AText[J], [')', ']']) then Dec(D);
    if (AText[J] = ASep) and (D <= 0) then
    begin
      Result:= Result + [Acc];
      Acc   := '';
    end
    else Acc:= Acc + AText[J];
  end;
  Result:= Result + [Acc];
end;

// v(2026-08-10): the DENSE companion to MineParamNotes -- every declared
// parameter's qualifier+type, rendered for a <param> body. Reads the SAME
// ExtractParamList text MineParamNotes reads and delegates the split to
// ParseParamDecls, so the meaning half and the type half cannot disagree about
// where a parameter ends.
//
// A parameter with no ': Type' at all (untyped var/const) yields NO entry rather
// than an empty one: the emitter must fall through to leaving the tag empty, and
// a blank string here would look like a type that rendered to nothing.
function MineParamTypes(const ASig: string): TArray<TDocParamNote>;
var
  D  : TParamDecl   ;
  Ent: TDocParamNote;
  Txt: string       ;
begin
  Result:= nil;
  for D in ParseParamDecls(ExtractParamList(ASig)) do
  begin
    if Trim(D.TypeText) = '' then Continue;
    Txt:= if D.Qualifier <> '' then D.Qualifier + ' ' + D.TypeText else D.TypeText;
    Ent.Name:= D.Name;
    Ent.Text:= Txt;
    Result:= Result + [Ent];
  end;
end;

type
  { Scanner state of JoinParamListSource. }
  THeadingScan = (hsCode, hsBrace, hsStar, hsString);

// One step of JoinParamListSource over ALine[AIdx] in code or a string literal.
// Appends what the char contributes to AOut, opens a comment or string, and
// tracks the paren depth. Returns the number of chars consumed.
function HeadingCodeStep(const ALine: string; AIdx: Integer; var AState: THeadingScan;
  var ADirective: Boolean; var ADepth: Integer; AOut: TStringBuilder): Integer;
var
  Ch  : Char;
  Next: Char;
begin
  Result:= 1;
  Ch    := ALine[AIdx];
  Next  := (if AIdx < Length(ALine) then ALine[AIdx + 1] else #0);
  if AState = hsString then
  begin
    AOut.Append(Ch);
    if Ch = '''' then AState:= hsCode;
    Exit;
  end;
  if Ch = '{' then
  begin
    AState    := hsBrace;
    ADirective:= Next = '$';
    if not ADirective then AOut.Append(Ch);
  end
  else if (Ch = '(') and (Next = '*') then
  begin
    AState    := hsStar;
    ADirective:= (AIdx + 1 < Length(ALine)) and (ALine[AIdx + 2] = '$');
    if not ADirective then AOut.Append('(*');
    Result:= 2;
  end
  else if (Ch = '/') and (Next = '/') then
  begin
    // bounded at its line break: a joined text would otherwise lose the end
    AOut.Append('{').Append(StringReplace(Copy(ALine, AIdx + 2, MaxInt), '}', ' ', [rfReplaceAll])).Append('}');
    Result:= Length(ALine) - AIdx + 1;
  end
  else
  begin
    if Ch = '''' then AState:= hsString
    else if Ch = '(' then Inc(ADepth)
    else if Ch = ')' then Dec(ADepth);
    AOut.Append(Ch);
  end;
end;

// One step of JoinParamListSource over ALine[AIdx] inside a { } or (* *)
// comment. A directive's text is dropped whole. Returns the chars consumed.
function HeadingCommentStep(const ALine: string; AIdx: Integer; var AState: THeadingScan;
  ADirective: Boolean; AOut: TStringBuilder): Integer;
var
  Closes: Boolean;
begin
  Result:= 1;
  if AState = hsBrace then Closes:= ALine[AIdx] = '}'
  else
  begin
    Closes:= (ALine[AIdx] = '*') and (AIdx < Length(ALine)) and (ALine[AIdx + 1] = ')');
    if Closes then Result:= 2;
  end;
  if not ADirective then AOut.Append(Copy(ALine, AIdx, Result));
  if Closes then AState:= hsCode;
end;

// The source text of a parameter list, from the '(' at column AFirstCol of
// line ADeclLine to its matching ')', lines joined with a space, comments kept,
// // comments rewritten as { } comments, compiler directives dropped. '' when
// the list does not close within MAX_HEADING_LINES lines.
function JoinParamListSource(const ALines: TArray<string>; ADeclLine, AFirstCol: Integer): string;
const
  MAX_HEADING_LINES = 64; { a heading longer than this is not worth the scan }
var
  Acc   : TStringBuilder;
  State : THeadingScan  ;
  IsDir : Boolean       ;
  Depth : Integer       ;
  LineNo: Integer       ;
  Idx   : Integer       ;
begin
  Result:= '';
  Acc   := TStringBuilder.Create;
  try
    State := hsCode;
    IsDir := False;
    Depth := 0;
    Idx   := AFirstCol;
    for LineNo:= ADeclLine to Min(ADeclLine + MAX_HEADING_LINES - 1, Length(ALines)) do
    begin
      if State = hsString then State:= hsCode; { a string literal ends with its line }
      while Idx <= Length(ALines[LineNo - 1]) do
      begin
        if State in [hsBrace, hsStar] then
          Inc(Idx, HeadingCommentStep(ALines[LineNo - 1], Idx, State, IsDir, Acc))
        else
        begin
          Inc(Idx, HeadingCodeStep(ALines[LineNo - 1], Idx, State, IsDir, Depth, Acc));
          if (State = hsCode) and (Depth = 0) then Exit(Acc.ToString);
        end;
      end;
      Acc.Append(' ');
      Idx:= 1;
    end;
  finally
    Acc.Free;
  end;
end;

// The parameter list of the routine declared at ADeclLine of ALines, WITH the
// comments the author wrote inside it, as '(...)' -- or '' when the source
// cannot be trusted to be the declaration ASig was indexed from.
//
// WHY: since EXT-E1 (07b5334d, extractor 1.37) the indexer strips comment nodes
// from symbols.signature, so the comments ruling D-3 harvests per-parameter
// meaning from are no longer in the index. They are still in the source.
//
// The source supplies the COMMENTS only; whether it is the right text is decided
// against the index: the list with every comment blanked must equal the indexed
// parameter list, whitespace aside. A moved line, a stale index, an overload on
// the same line or a {$IFDEF} branch the indexer dropped all fail that test and
// yield ''.
function SourceParamListWithComments(const ALines: TArray<string>; ADeclLine: Integer;
  const AName, ASig: string): string;
var
  M     : TMatch;
  Joined: string;
  Bare  : string;
begin
  Result:= '';
  if (ADeclLine < 1) or (ADeclLine > Length(ALines)) or (AName = '') then Exit;
  M:= TRegEx.Match(ALines[ADeclLine - 1],
        '(^|[^A-Za-z0-9_])' + TRegEx.Escape(AName) + '\s*(<[^>]*>)?\s*\(', [roIgnoreCase]);
  if not M.Success then Exit;
  Joined:= JoinParamListSource(ALines, ADeclLine, M.Index + M.Length - 1);
  if Joined = '' then Exit;
  ExtractPascalComments(Joined, Bare);
  if TRegEx.Replace(ExtractParamList(Bare), '\s', '') =
     TRegEx.Replace(ExtractParamList(ASig), '\s', '') then
    Result:= Joined;
end;

function MineParamNotes(const ASig: string): TArray<TDocParamNote>;
var
  ParamList: string        ;
  Grp      : string        ;
  NamesPart: string        ;
  TypePart : string        ;
  GroupNote: string        ;
  OwnNote  : string        ;
  NameText : string        ;
  Chunk    : string        ;
  Discard  : string        ;
  Note     : TDocParamNote ;
  i, Depth, ColonAt: Integer;
begin
  Result   := nil;
  ParamList:= ExtractParamList(ASig);
  if Trim(ParamList) = '' then Exit;
  for Grp in SplitTopLevel(ParamList, ';') do
  begin
    if Trim(Grp) = '' then Continue;
    // Names / type split at the first top-level ':'. An untyped parameter
    // (`var X`) has none, and then the whole group is names.
    Depth  := 0;
    ColonAt:= 0;
    for i:= 1 to Length(Grp) do
    begin
      if CharInSet(Grp[i], ['(', '[']) then Inc(Depth)
      else if CharInSet(Grp[i], [')', ']']) then Dec(Depth)
      else if (Grp[i] = ':') and (Depth <= 0) then
      begin
        ColonAt:= i;
        Break;
      end;
    end;
    if ColonAt > 0 then
    begin
      NamesPart:= Copy(Grp, 1, ColonAt - 1);
      TypePart := Copy(Grp, ColonAt + 1, MaxInt);
    end
    else
    begin
      NamesPart:= Grp;
      TypePart := '';
    end;
    GroupNote:= ExtractPascalComments(TypePart, Discard);
    for Chunk in SplitTopLevel(NamesPart, ',') do
    begin
      OwnNote := ExtractPascalComments(Chunk, NameText);
      NameText:= StripParamQualifier(NameText);
      if NameText = '' then Continue;
      if OwnNote = '' then OwnNote:= GroupNote;   // the name's own statement wins
      if OwnNote = '' then Continue;              // structure only: nothing to say
      Note.Name:= NameText;
      Note.Text:= OwnNote;
      Result   := Result + [Note];
    end;
  end;
end;

// v(A1, ruling D-5): a harvested summary whose FIRST SENTENCE names a FOREIGN
// symbol is DEMOTED into the remarks, never discarded.
//
// THE SHAPE, from a real corpus (INBOX-datacopy-2026-08-06, defect 8). An orphan
// note documenting a REMOVAL --
//
//   // SourceStampString used to live here. It MOVED to uFileUtils ...
//
// sat above the next declaration, `TZEISSTransfer.Create`, and the harvester made
// it that constructor's <summary>. The prose is TRUE, just not about this
// declaration; what makes it harmful is that the <summary> is the ONE line a
// Help Insight tooltip shows. So it is moved to <remarks>, where it is still
// available to a reader and no longer claims to be the symbol's contract.
//
// THREE CONDITIONS, all narrow on purpose -- a false demotion loses a good
// summary, and "the summary mentions a helper it calls" is an extremely common
// and entirely legitimate shape:
//
//   1. the identifier must LOOK LIKE a symbol reference, not an English word.
//      The test is a compound-case spelling (an uppercase letter somewhere after
//      the first character, plus at least one lowercase) or a dotted qualifier:
//      SourceStampString, uFileUtils, CSVRoutines.BackupFile all pass; Register,
//      Create, HTML, "the" do not. Without this filter every capitalised English
//      word that happens to be a method name somewhere in a 1.5M-symbol index
//      would demote a perfectly good summary.
//   2. it must RESOLVE in the index. An identifier that names nothing is prose.
//   3. it must be FOREIGN -- EVERY declaration of that name lives in another
//      FILE. A name declared in this unit (or naming this very declaration) is
//      the ordinary "summary mentions its neighbours" case and stays put.
//
// Only the first sentence is inspected: a summary that OPENS on another symbol
// is about that symbol, whereas a later mention is a cross-reference.
function LooksLikeSymbolRef(const AWord: string): Boolean;
var
  i       : Integer;
  HasUpper: Boolean;
  HasLower: Boolean;
begin
  Result:= False;
  if Length(AWord) < 3 then Exit;
  HasUpper:= False;
  HasLower:= False;
  for i:= 2 to Length(AWord) do
    if CharInSet(AWord[i], ['A'..'Z']) then
    begin
      HasUpper:= True;
      Break;
    end;
  for i:= 1 to Length(AWord) do
    if CharInSet(AWord[i], ['a'..'z']) then
    begin
      HasLower:= True;
      Break;
    end;
  Result:= HasUpper and HasLower;
end;

// The candidate identifiers of ASummary's first sentence, in order, capped so a
// pathological comment cannot turn one harvest into hundreds of index queries.
// A sentence ends at '. ' (or a terminal '.'); dotted qualifiers are split on
// the dot and each segment offered separately, which is what makes
// 'uFileUtils.SourceStampString' resolvable segment by segment.
function FirstSentenceIdents(const ASummary: string): TArray<string>;
const
  MAX_CANDIDATES = 8;
var
  i, N, J: Integer;
  Sent   : string ;
  Word   : string ;
begin
  Result:= nil;
  N     := Length(ASummary);
  // Terminate the sentence at the first '.' that is followed by whitespace or
  // end-of-string -- so 'uFileUtils.SourceStampString' does not end it.
  Sent:= ASummary;
  for i:= 1 to N do
    if (ASummary[i] = '.') and ((i = N) or CharInSet(ASummary[i + 1], [' ', #9])) then
    begin
      Sent:= Copy(ASummary, 1, i - 1);
      Break;
    end;
  i:= 1;
  N:= Length(Sent);
  while i <= N do
  begin
    if not IsIdentStart(Sent[i]) then
    begin
      Inc(i);
      Continue;
    end;
    J:= i;
    while (J <= N) and IsIdentPart(Sent[J]) do Inc(J);
    Word:= Copy(Sent, i, J - i);
    i   := J;
    if not LooksLikeSymbolRef(Word) then Continue;
    if Length(Result) >= MAX_CANDIDATES then Break;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)]:= Word;
  end;
end;

// True when AName resolves in the index and EVERY declaration of it sits in a
// file other than ASym's. Unresolvable -> False (prose, not a symbol reference);
// declared here as well as elsewhere -> False (not foreign).
function NamesForeignSymbol(const AStore: ISymbolStore; const ASym: TSymbol;
  const AName: string): Boolean;
var
  Hits: TArray<TSymbol>;
  H   : TSymbol        ;
begin
  Result:= False;
  if SameText(AName, ASym.Name) or SameText(AName, LastSeg(ASym.QualifiedName)) then Exit;
  Hits:= AStore.FindSymbolsByExactName(AName);
  if Length(Hits) = 0 then Exit;
  for H in Hits do
    if H.FileId = ASym.FileId then Exit;
  Result:= True;
end;

procedure DemoteForeignSummary(const AStore: ISymbolStore; const ASym: TSymbol;
  var AFacts: TDocFacts);
var
  Cand: string;
begin
  if AFacts.HarvestedSummary = '' then Exit;
  { 1.51.1 Y10 (DOC-10): not on a `dl:shared` unit. Condition 2 below -- "the
    name RESOLVES in the index" -- asks the CURRENT project's index, and a shared
    unit is rendered by several. YADF.Options.SharedAppDataIniPath's comment
    opens "... used by YADF.exe, YADFOT.bpl, and YADFSetup.exe": `YADFSetup`
    resolves (to the program) only in YADFSetup's index, so YADFSetup demoted the
    summary that YADF and YADFOT promoted, and every run undid the last one.
    There is no project-independent answer to "is this name foreign", so on a
    shared unit the harvested summary is kept by every project (the
    SharedFacts rule: fail toward PRESERVING). The cost: a misplaced comment on
    a shared unit is no longer demoted. }
  if TSharedUnit.IsShared(AStore.GetFilePath(ASym.FileId)) then Exit;
  for Cand in FirstSentenceIdents(AFacts.HarvestedSummary) do
  begin
    if not NamesForeignSymbol(AStore, ASym, Cand) then Continue;
    // Demote, never discard. The prose keeps its provenance marker via
    // EmitHarvestedRemarks, so a later run re-promotes it automatically once the
    // comment or the declaration changes -- nothing here is a one-way door.
    AFacts.HarvestedRemarks:= if AFacts.HarvestedRemarks = '' then AFacts.HarvestedSummary else AFacts.HarvestedSummary + #10#10 + AFacts.HarvestedRemarks;
    AFacts.HarvestedSummary:= '';
    Exit;
  end;
end;

procedure HarvestInterfaceComment(const AStore: ISymbolStore; const ASym: TSymbol;
  var AFacts: TDocFacts);
var
  Lines: TArray<string>;
  Res  : THarvestResult;
begin
  if ASym.StartLine <= 0 then Exit;
  // Memoised (see SourceLines): unreadable yields nil, exactly as the previous
  // swallowed-exception path did -> no harvested text, as if there were no comment.
  Lines:= SourceLines(AStore.GetFilePath(ASym.FileId));
  if ASym.StartLine > Length(Lines) then Exit;

  // v(ADP3 T8): search order -- INTERFACE declaration first, then the
  // IMPLEMENTATION definition; the first ACCEPTED hit wins and the search stops.
  //
  // Interface-side is preferred because a comment there is unambiguously about
  // the declaration. Implementation-side is where the VOLUME is: on the YADF
  // corpus 120 of 121 harvestable comments sit above the BODY, because authors
  // comment the code they are writing while DocInsight renders the declaration.
  // Promoting onto the declaration is the whole point -- the original comment
  // stays exactly where it is (COPY, never move).
  Res:= HarvestScan(Lines, HarvestStartLine(Lines, ASym.StartLine));

  // Only when the interface side declined, and only when there is a DISTINCT
  // body to look at: for an implementation-only routine the two lines coincide
  // and re-scanning is wasted work rather than wrong.
  if (Res.Reason <> hrAccepted) and (ASym.ImplStartLine > 0) and
     (ASym.ImplStartLine <> ASym.StartLine) and (ASym.ImplStartLine <= Length(Lines)) then
    Res:= HarvestScan(Lines, HarvestStartLine(Lines, ASym.ImplStartLine));

  if Res.Reason <> hrAccepted then Exit;
  HarvestText(Res, AFacts.HarvestedSummary, AFacts.HarvestedRemarks);
  // v(PHASE A1, ruling D-5): last, and on the TEXT rather than on the scan -- the
  // question "is this prose about another symbol" is only answerable once the
  // block has become a summary and a remainder.
  DemoteForeignSummary(AStore, ASym, AFacts);
end;

// Detects a Pascal 'deprecated' DIRECTIVE on ASym's declaration and, when
// present, extracts its optional trailing message string literal. This is
// GROUND-TRUTH ONLY: called just once per Build and the caller sets
// Result.Deprecated/DeprecatedMsg strictly from what this function finds --
// no fabrication when the directive is absent.
//
// SOURCE: empirically confirmed (probe fixture, 'query --name X --json' on a
// scratch DB) that NEITHER TSymbol.Signature (args+return-type only) NOR
// TSymbol.Modifiers (visibility only, e.g. 'public') captures the directive --
// both are '' for a routine regardless of a trailing 'deprecated' clause. The
// parser (DRagLint.Parser.Delphi13.EmitProc et al.) never inspects the
// procAttribute directive nodes for 'deprecated' at all. Fallback: read the
// raw declaration line at ASym.StartLine (ReadDeclLine, above -- the same
// tolerant ANSI-read idiom this unit already uses for Calls/Raises) and
// regex-match the directive there.
//
// Matches (case-insensitive, whole-word 'deprecated'):
//   procedure OldWay; deprecated 'use NewWay';   -> Deprecated=True,  Msg='use NewWay'
//   procedure OldBare; deprecated;               -> Deprecated=True,  Msg=''
//   procedure Fine;                              -> Deprecated=False, Msg=''
function DetectDeprecated(const AStore: ISymbolStore; const ASym: TSymbol; out AMsg: string): Boolean;
var
  Line : string;
  M    : TMatch;
begin
  Result:= False;
  AMsg  := '';
  { v22: the INDEXED column decides whether the routine is deprecated; the line
    probe below now runs only to mine the deprecation MESSAGE, which is a
    payload the column deliberately does not store.
    This closes a real false negative rather than tidying: the regex reads
    ASym.StartLine ONLY, so `deprecated` on a wrapped declaration -- the second
    line of a long parameter list -- was invisible, and the routine documented
    itself as current. The column is built from the AST and has no such bound.
    The probe is still attempted afterwards even when the column already said
    True, because failing to find a message is not a reason to un-deprecate. }
  Result:= ASym.Directives.Contains('deprecated');
  if ASym.StartLine <= 0 then Exit;
  Line:= ReadDeclLine(AStore.GetFilePath(ASym.FileId), ASym.StartLine);
  if Line = '' then Exit;
  // 'deprecated' as a whole word, optionally followed by a single-quoted
  // message string, up to the terminating ';'. The message capture tolerates
  // a Pascal-escaped '' (embedded quote) via the non-greedy .*? + literal ''.
  M:= TRegEx.Match(Line, '\bdeprecated\b\s*(?:''(.*?)'')?\s*;', [roIgnoreCase]);
  if not M.Success then Exit; { v22: leaves Result as the column decided it }
  Result:= True;
  if (M.Groups.Count > 1) and (M.Groups[1].Success) then AMsg:= StringReplace(M.Groups[1].Value, '''''', '''', [rfReplaceAll]);
end;

// v(ADP1 T3): detects the virtual / abstract / override / dynamic DIRECTIVES on
// ASym's declaration line. SOURCE PROBE, mirroring DetectDeprecated above --
// the index has NO abstract signal at all (never persisted anywhere), and
// TSymbol.IsVirtual (Model.pas) COLLAPSES virtual/dynamic/override into a
// single flag (cannot tell WHICH directive is present), so the declaration
// TEXT is the only ground truth for these three. Reuses ReadDeclLine (the same
// tolerant ANSI-read idiom DetectDeprecated already uses).
//
// KNOWN BOUND (same as DetectDeprecated): reads ONLY ASym.StartLine. A
// directive written on a LATER line of a WRAPPED multi-line signature (e.g. a
// long param list with 'virtual;' on the line after the closing paren) is
// MISSED -- Phase 1 does not expand to multi-line scanning; single-line
// declarations (as produced by this repo's formatting conventions and the
// task's test fixtures) are the supported case.
//
// Matches whole-word, case-insensitive; a bare declaration with none of these
// words yields all three False (never fabricated).
// v(2026-08-10): ACONSTRUCTOR rides along on the SAME declaration-line read
// rather than getting a probe of its own, because the index cannot answer the
// question: the parser stores a constructor as kind `method` (verified against
// a live DB -- `TThing.Create` indexes as "kind": "method"), so ASym.Kind is
// NOT a constructor test and every kind-based attempt at one is dead code.
// The declaration TEXT is the only ground truth available here, exactly as it
// already is for virtual/abstract/override above -- and folding it in costs no
// extra file read.
procedure DetectMethodDirectives(const AStore: ISymbolStore; const ASym: TSymbol;
  out AVirtual, AAbstract, AOverride, AConstructor: Boolean);
var
  Line: string;
begin
  AVirtual    := False;
  AAbstract   := False;
  AOverride   := False;
  AConstructor:= ASym.Kind = skConstructor; // honoured if the parser ever sets it
  if ASym.StartLine <= 0 then Exit;
  Line:= ReadDeclLine(AStore.GetFilePath(ASym.FileId), ASym.StartLine);
  if Line = '' then Exit;
  AVirtual := TRegEx.IsMatch(Line, '\b(virtual|dynamic)\b', [roIgnoreCase]);
  AAbstract:= TRegEx.IsMatch(Line, '\babstract\b', [roIgnoreCase]);
  AOverride:= TRegEx.IsMatch(Line, '\boverride\b', [roIgnoreCase]);
  // SignatureIsConstructor, not a local regex: the doc-drift checker asks the
  // same question through the same function, and a second spelling of "is this
  // a constructor" is precisely how a checker and a writer drift apart.
  AConstructor:= AConstructor or SignatureIsConstructor(Line);
end;

{ The store lookup ResolveRaiseClass needs for `raise Ident(...)`, wrapped so
  both miners hand in the SAME answer and cannot drift.

  A TYPE WINS OVER A ROUTINE when a name is both, because the cast reading is
  the one that yields a usable cref. FindSymbolsByExactName, not a kind-filtered
  query, so one call answers both halves. }
threadvar
  GRaiseNameLookups: Integer; { RaiseNameLookups }
  GClassRelationReads: Integer; { ClassRelationReads }
  GLeafNameReads: Integer; { LeafNameReads }

function LeafNameReads: Integer;
begin
  Result:= GLeafNameReads;
end;

procedure ResetLeafNameReads;
begin
  GLeafNameReads:= 0;
end;

function ClassRelationReads: Integer;
begin
  Result:= GClassRelationReads;
end;

procedure ResetClassRelationReads;
begin
  GClassRelationReads:= 0;
end;

function RaiseNameLookups: Integer;
begin
  Result:= GRaiseNameLookups;
end;

procedure ResetRaiseNameLookups;
begin
  GRaiseNameLookups:= 0;
end;

{ 2.2 PERF22A: what the two resolvers below need of FindSymbolsByExactName(AName) -- whether a type and a
  routine carry the name, and the routines themselves in store order. `raise EFoo.Create(..)` asks for every
  routine named Create, once per raise: on this repo's own lint-all a third of the doc-drift phase. Inside a
  run memo each name is read from a store once; the answers are derived from the same rows in the same order,
  so they are the answers a fresh read gives. }
type
  TRaiseNameEntry = record
    HasType   : Boolean        ;
    HasRoutine: Boolean        ;
    Routines  : TArray<TSymbol>; { the procedure / function / method rows, store order }
  end;

  TFactsRunMemo = class
  public
    Stores: TList<ISymbolStore>                    ; { keeps them alive; the position is their key part }
    Names : TDictionary<string, TRaiseNameEntry>   ;
    { 2.2 PERF22A: the class-relation reads of Build's cheap fact group, asked again for every method of a class }
    Syms     : TDictionary<string, TSymbol>              ;
    Ancestors: TDictionary<string, TArray<TTypeAncestor>>;
    Children : TDictionary<string, TArray<TSymbol>>      ;
    DescNames: TDictionary<string, TArray<string>>       ;
    Exact    : TDictionary<string, TArray<TSymbol>>      ;
    UniqueLeaf: TDictionary<string, Boolean>             ; { LeafNameIsUnambiguous answers }
    function Key(const AStore: ISymbolStore; const AWhat: string): string;
    constructor Create;
    destructor Destroy; override;
  end;

threadvar
  GFactsMemo: TFactsRunMemo;

constructor TFactsRunMemo.Create;
begin
  inherited Create;
  Stores:= TList<ISymbolStore>.Create;
  Names := TDictionary<string, TRaiseNameEntry>.Create;
  Syms     := TDictionary<string, TSymbol>.Create;
  Ancestors:= TDictionary<string, TArray<TTypeAncestor>>.Create;
  Children := TDictionary<string, TArray<TSymbol>>.Create;
  DescNames:= TDictionary<string, TArray<string>>.Create;
  Exact    := TDictionary<string, TArray<TSymbol>>.Create;
  UniqueLeaf:= TDictionary<string, Boolean>.Create;
end;

destructor TFactsRunMemo.Destroy;
begin
  UniqueLeaf.Free;
  Exact.Free;
  DescNames.Free;
  Children.Free;
  Ancestors.Free;
  Syms.Free;
  Names.Free;
  Stores.Free;
  inherited Destroy;
end;

{ AWhat of AStore as a memo key: the store's position in Stores, then AWhat as written. }
function TFactsRunMemo.Key(const AStore: ISymbolStore; const AWhat: string): string;
begin
  var N: NativeInt:= Stores.IndexOf(AStore);
  if N < 0 then N:= Stores.Add(AStore);
  Result:= IntToStr(N) + '|' + AWhat;
end;

{ 2.2 PERF22A: the store reads of Build's cheap fact group (Overrides / Implements / Overridden by / Overload k
  of n). They ask about the method's PARENT and its relatives, so every method of one class asked the same
  questions again. Inside a facts run memo each answer is read once per store; the arrays handed out are the
  kept ones and the callers below only read them. Outside a memo each call reads the store, as before. }
function MemoSymbolById(const AStore: ISymbolStore; AId: Int64): TSymbol;
begin
  if not Assigned(GFactsMemo) then
  begin
    Inc(GClassRelationReads);
    Exit(AStore.GetSymbolById(AId));
  end;
  var K: string:= GFactsMemo.Key(AStore, IntToStr(AId));
  if GFactsMemo.Syms.TryGetValue(K, Result) then Exit;
  Inc(GClassRelationReads);
  Result:= AStore.GetSymbolById(AId);
  GFactsMemo.Syms.Add(K, Result);
end;

function MemoTransitiveAncestors(const AStore: ISymbolStore; AId: Int64): TArray<TTypeAncestor>;
begin
  if not Assigned(GFactsMemo) then
  begin
    Inc(GClassRelationReads);
    Exit(AStore.GetTransitiveAncestors(AId));
  end;
  var K: string:= GFactsMemo.Key(AStore, IntToStr(AId));
  if GFactsMemo.Ancestors.TryGetValue(K, Result) then Exit;
  Inc(GClassRelationReads);
  Result:= AStore.GetTransitiveAncestors(AId);
  GFactsMemo.Ancestors.Add(K, Result);
end;

function MemoAllChildSymbols(const AStore: ISymbolStore; AId: Int64): TArray<TSymbol>;
begin
  if not Assigned(GFactsMemo) then
  begin
    Inc(GClassRelationReads);
    Exit(AStore.FindAllChildSymbols(AId));
  end;
  var K: string:= GFactsMemo.Key(AStore, IntToStr(AId));
  if GFactsMemo.Children.TryGetValue(K, Result) then Exit;
  Inc(GClassRelationReads);
  Result:= AStore.FindAllChildSymbols(AId);
  GFactsMemo.Children.Add(K, Result);
end;

function MemoDescendantNames(const AStore: ISymbolStore; const AName: string): TArray<string>;
begin
  if not Assigned(GFactsMemo) then
  begin
    Inc(GClassRelationReads);
    Exit(AStore.FindDescendantNames(AName));
  end;
  var K: string:= GFactsMemo.Key(AStore, AName);
  if GFactsMemo.DescNames.TryGetValue(K, Result) then Exit;
  Inc(GClassRelationReads);
  Result:= AStore.FindDescendantNames(AName);
  GFactsMemo.DescNames.Add(K, Result);
end;

function MemoSymbolsByExactName(const AStore: ISymbolStore; const AName: string): TArray<TSymbol>;
begin
  if not Assigned(GFactsMemo) then
  begin
    Inc(GClassRelationReads);
    Exit(AStore.FindSymbolsByExactName(AName));
  end;
  var K: string:= GFactsMemo.Key(AStore, AName);
  if GFactsMemo.Exact.TryGetValue(K, Result) then Exit;
  Inc(GClassRelationReads);
  Result:= AStore.FindSymbolsByExactName(AName);
  GFactsMemo.Exact.Add(K, Result);
end;

{ LeafNameIsUnambiguous, read once per store and name inside a facts run memo: it reads every symbol of the name,
  and each routine that shares a common name (Create, Add) asked it again. Only the answer is kept. }
function MemoLeafNameIsUnambiguous(const AStore: ISymbolStore; const ALeaf: string): Boolean;
begin
  var K: string:= '';
  if Assigned(GFactsMemo) then
  begin
    K:= GFactsMemo.Key(AStore, ALeaf);
    if GFactsMemo.UniqueLeaf.TryGetValue(K, Result) then Exit;
  end;
  Inc(GLeafNameReads);
  Result:= LeafNameIsUnambiguous(AStore, ALeaf);
  if K <> '' then GFactsMemo.UniqueLeaf.Add(K, Result);
end;

procedure BeginFactsRunMemo;
begin
  EndFactsRunMemo;
  GFactsMemo:= TFactsRunMemo.Create;
end;

procedure EndFactsRunMemo;
begin
  var Memo: TFactsRunMemo:= GFactsMemo;
  GFactsMemo:= nil;
  Memo.Free;
end;

{ FindSymbolsByExactName(AName) reduced to what the raise resolvers below read; counted (RaiseNameLookups),
  and kept per store and name while a facts run memo is open. The key is the name as written: a lookup
  spelled in another case is read once more, never answered from a different spelling. }
function RaiseNameEntry(const AStore: ISymbolStore; const AName: string): TRaiseNameEntry;
begin
  var Key: string:= '';
  if Assigned(GFactsMemo) then
  begin
    Key:= GFactsMemo.Key(AStore, AName);
    if GFactsMemo.Names.TryGetValue(Key, Result) then Exit;
  end;
  Result:= Default(TRaiseNameEntry);
  Inc(GRaiseNameLookups);
  for var S: TSymbol in AStore.FindSymbolsByExactName(AName) do
    if S.Kind in [skClass, skInterface, skRecord, skTypeAlias] then Result.HasType:= True
    else if S.Kind in [skProcedure, skFunction, skMethod] then
    begin
      Result.HasRoutine:= True;
      Result.Routines  := Result.Routines + [S];
    end;
  if Key <> '' then GFactsMemo.Names.Add(Key, Result);
end;

function MakeRaiseNameKindResolver(const AStore: ISymbolStore): TRaiseNameKindFunc;
begin
  if AStore = nil then Exit(nil);
  Result:=
    function(const AName: string): TRaiseNameKind
    begin
      var E: TRaiseNameEntry:= RaiseNameEntry(AStore, AName);
      Result:= if E.HasType then rnkType else if E.HasRoutine then rnkRoutine else rnkUnknown;
    end;
end;

{ 2.1 TAILS21A (D06): the class a factory routine returns, for `raise F(..)` once
  MakeRaiseNameKindResolver has called F a routine. Every function named AName in
  the index must declare the SAME result type (ParseReturnType of its signature; for a dotted
  `raise TFoo.MakeError(..)` only the routines declared in TFoo count);
  none, a procedure among them, or two that disagree answer '' -- absence over a
  wrong cref, as ResolveRaiseClass's '' arms. }
function MakeRaiseFactoryClassResolver(const AStore: ISymbolStore): TRaiseFactoryClassFunc;
begin
  if AStore = nil then Exit(nil);
  Result:=
    function(const AOwner, AName: string): string
    begin
      Result:= '';
      for var S in RaiseNameEntry(AStore, AName).Routines do { the procedure / function / method rows only }
        if (AOwner = '') or S.QualifiedName.EndsWith('.' + AOwner + '.' + AName, True) then
        begin
          var Ret: string:= ParseReturnType(S.Signature);
          if Ret = '' then Exit('');
          if Result = '' then Result:= Ret
          else if not SameText(Result, Ret) then Exit('');
        end;
    end;
end;

class function TDocFactsBuilder.MineRaises(const AStore: ISymbolStore;
  const ASym: TSymbol): TArray<string>;
begin
  Result:= nil;
  // No body -> nothing was ever looked at. Returning empty here is the SAME
  // "never looked" state the bodyless carve-out in Doc.Drift already reasons
  // about; callers must not read empty as "provably raises nothing".
  if (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine < ASym.ImplStartLine) then Exit;
  var RaiseSet: TStringList:= TStringList.Create;
  try
    RaiseSet.Sorted:= True;
    RaiseSet.Duplicates:= dupIgnore;
    RaiseSet.CaseSensitive:= False;
    var Src2: TArray<string>:= SourceLines(AStore.GetFilePath(ASym.FileId)); { memoised; nil on any read error }
    var RaiseState: TBodyScanState:= Default(TBodyScanState); { see TBodyScanState }
    RaiseState.NameKind:= MakeRaiseNameKindResolver(AStore);  { cast vs factory call }
    RaiseState.FactoryClass:= MakeRaiseFactoryClassResolver(AStore); { what a factory call returns }
    for var Ln2:= ASym.ImplStartLine to Min(ASym.ImplEndLine, Length(Src2)) do
      CollectRaiseClass(Src2[Ln2 - 1], RaiseSet, RaiseState);
    Result:= RaiseSet.ToStringArray;
  finally
    RaiseSet.Free;
  end;
end;

class function TDocFactsBuilder.MineRaisesDetailed(const AStore: ISymbolStore;
  const ASym: TSymbol): TArray<TRaiseDetail>;
begin
  Result:= nil;
  { Same bodyless carve-out as MineRaises, and for the same reason: empty here
    means "never looked", not "provably raises nothing". }
  if (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine < ASym.ImplStartLine) then Exit;
  var Acc: TList<TRaiseDetail>:= TList<TRaiseDetail>.Create;
  try
    var Src: TArray<string>:= SourceLines(AStore.GetFilePath(ASym.FileId)); { memoised; nil on any read error }
    var State: TRaiseDetailState:= Default(TRaiseDetailState);
    State.Pending:= -1; { Default() would leave 0, which names a real entry }
    State.Scan.NameKind:= MakeRaiseNameKindResolver(AStore); { as MineRaises -- the two must agree }
    State.Scan.FactoryClass:= MakeRaiseFactoryClassResolver(AStore);
    for var Ln:= ASym.ImplStartLine to Min(ASym.ImplEndLine, Length(Src)) do
      CollectRaiseDetail(Src[Ln - 1], Acc, State);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

{ REVIEWED 2026-09-17 (marker on the header line). The bodyless carve-out, the
  memoised read and the line loop are MineRaisesDetailed's on purpose: the
  plan for this fact requires the three miners to walk the same lines under
  the same comment state, and a generic walker over three state types would
  cost more than the twelve lines it saves. }
class function TDocFactsBuilder.MineHandlers(const AStore: ISymbolStore;
  const ASym: TSymbol): TArray<TDocHandlerFact>;
begin
  Result:= nil;
  { Same bodyless carve-out as the raise miners, for the same reason: empty
    means "never looked", not "provably handles nothing". }
  if (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine < ASym.ImplStartLine) then Exit;
  var Acc: TList<TDocHandlerFact>:= TList<TDocHandlerFact>.Create;
  try
    var Src: TArray<string>:= SourceLines(AStore.GetFilePath(ASym.FileId)); { memoised; nil on any read error }
    var State: THandlersScanState:= Default(THandlersScanState);
    State.Scan.NameKind:= MakeRaiseNameKindResolver(AStore); { as the raise miners -- `raise X(..)` must resolve alike }
    State.Scan.FactoryClass:= MakeRaiseFactoryClassResolver(AStore);
    for var Ln:= ASym.ImplStartLine to Min(ASym.ImplEndLine, Length(Src)) do
      CollectHandlers(Src[Ln - 1], Acc, State);
    { A handler still open at the last line is a body the scanner lost track
      of -- close it as the file did, so its emptiness is decided, not zeroed. }
    while Length(State.Handlers) > 0 do CloseTopHandler(Acc, State);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

class function TDocFactsBuilder.RenderCatches(const AHandlers: TArray<TDocHandlerFact>;
  const AOpts: TDocHandlesOptions): string;

  function DispositionOf(const AH: TDocHandlerFact): string;
  begin
    if AH.Reraises then Exit('re-raise');
    if AH.RaisesCls <> '' then Exit('raises ' + AH.RaisesCls);
    if AH.RaisesUnnamed then Exit('raises');
    for var C in AH.Calls do
      for var D in AOpts.DialogRoutines do
        if SameText(LastDottedSegment(C), LastDottedSegment(D)) then Exit('dialog: ' + C);
    if AH.IsEmpty then Exit('empty');
    Result:= 'swallowed';
  end;

var
  Entries: TArray<string>;
  Cap    : Integer;
begin
  Result:= '';
  if Length(AHandlers) = 0 then Exit;
  Entries:= nil;
  for var H in AHandlers do
    if H.ExcClass <> '' then
      Entries:= Entries + [H.ExcClass + ' (' + DispositionOf(H) + ')'];
  { Ordinal, case-insensitive, and NOT the locale collation: the text lands in
    files that other machines compare. }
  TArray.Sort<string>(Entries, TComparer<string>.Construct(
    function(const L, R: string): Integer begin Result:= CompareText(L, R); end));
  var Kept: TArray<string>:= nil;
  for var E in Entries do
    if (Length(Kept) = 0) or (CompareText(Kept[High(Kept)], E) <> 0) then
      Kept:= Kept + [E];
  Cap:= AOpts.MaxHandles;
  if Cap <= 0 then Cap:= DOC_HANDLES_DEFAULT_CAP;
  var Total: Integer:= Length(Kept);
  if Total > Cap then SetLength(Kept, Cap);
  Result:= string.Join('; ', Kept);
  if Total > Cap then Result:= Result + Format(' (+%d more)', [Total - Cap]);
end;

{ This walk implements EXACTLY ONE hop, and the constant is checked at COMPILE
  time rather than trusted. Raising EXCEPTION_VIA_DEPTH is a real piece of work --
  widen this traversal -- not a constant edit, so the build stopping is the correct
  outcome. Doc.Drift checks the other half (writer depth <= checker depth). }
{$IF EXCEPTION_VIA_DEPTH <> 1}
  {$MESSAGE ERROR 'MineCalleeRaises implements one hop. Widen the walk (and Doc.Drift) before raising EXCEPTION_VIA_DEPTH.'}
{$IFEND}

const
  { The unit that declares every KNOWN_OS_RAISERS routine. }
  KNOWN_RAISER_UNIT = 'System.SysUtils';
  { The exception every KNOWN_OS_RAISERS routine raises. }
  KNOWN_RAISER_EXC  = 'EOSError';
  { Owner ruling D2 "a-narrow" (2026-10-25): RTL routines whose body is never
    mined (unresolved in a project DB) but whose contract is to raise EOSError.
    NARROW ON PURPOSE: Abort (EAbort, the silent exception, common in VCL code)
    and OleCheck stay out -- adding them rewrites many doc blocks and was not
    ruled. Win32Check and CheckOSError raise only on failure; a conditional
    raise is still "may raise", the meaning of <exception cref>. }
  KNOWN_OS_RAISERS: array[0..3] of string =
    ('RaiseLastOSError', 'RaiseLastWin32Error', 'Win32Check', 'CheckOSError');

{ The qualified name of the known raiser an UNRESOLVED call names, or '' when it
  names none. Matches on the call's text: the bare name, or the name qualified
  by its declaring unit (`System.SysUtils.X`, `SysUtils.X`). Any other receiver
  (`Obj.Win32Check`) is some other routine and does not match. }
function KnownOsRaiser(const ARef: TReference): string;
begin
  Result:= '';
  var Nm: string:= LastDottedSegment(ARef.NameText);
  var Rcv: string:= ARef.ReceiverText;
  if Length(Nm) < Length(ARef.NameText) then { name stored dotted: split it }
    Rcv:= Copy(ARef.NameText, 1, Length(ARef.NameText) - Length(Nm) - 1);
  if (Rcv <> '') and not SameText(Rcv, KNOWN_RAISER_UNIT)
     and not SameText(Rcv, LastDottedSegment(KNOWN_RAISER_UNIT)) then Exit;
  for var K in KNOWN_OS_RAISERS do
    if SameText(Nm, K) then Exit(KNOWN_RAISER_UNIT + '.' + K);
end;

const
  { Packs a call site as Line * SITE_SCALE + Column; a column never reaches it. }
  SITE_SCALE = 100000;

type
  { The protected part of one `try .. except` whose handlers SWALLOW: positions
    are 1-based (line, column), the column as the index stores a ref's. }
  TCatchSpan = record
    FromLine, FromCol, ToLine, ToCol: Integer;
    CatchAll: Boolean;          { bare except, an `else` arm, or `on [E:] Exception` }
    Classes : TArray<string>;   { last dotted segment of each `on` type }
  end;

{ The source text of one node. }
function NodeText(const ANode: TTSNode; const ASrc: TBytes): string;
begin
  var B: Integer:= Integer(ANode.StartByte);
  var L: Integer:= Integer(ANode.EndByte) - B;
  if (L <= 0) or (B + L > Length(ASrc)) then Exit('');
  Result:= TEncoding.UTF8.GetString(ASrc, B, L);
end;

{ True when ANode or any descendant is a `raise` statement. }
function HasRaiseNode(const ANode: TTSNode): Boolean;
begin
  if ANode.NodeType = 'raise' then Exit(True);
  for var I:= 0 to ANode.NamedChildCount - 1 do
    if HasRaiseNode(ANode.NamedChild(I)) then Exit(True);
  Result:= False;
end;

{ Every swallowing try-except span inside lines AFromLine..AToLine of APath.
  CONSERVATIVE by construction -- a span is left out (so the raise stays
  documented) when the except part holds ANY `raise` (a re-raise or a
  translation: either way something leaves), when it is a try-finally, or when
  the file does not parse. A handler for an ancestor class other than Exception
  is not matched: the class hierarchy is not consulted here. }
function CatchSpansOf(const APath: string; AFromLine, AToLine: Integer): TArray<TCatchSpan>;
var
  Acc: TArray<TCatchSpan>;
  Src: TBytes;

  procedure AddTry(const ATry: TTSNode);
  begin
    var Body: TTSNode;
    var SawExcept: Boolean:= False;
    var HasBody: Boolean:= False;
    var Span: TCatchSpan:= Default(TCatchSpan);
    var HandlerSeen: Boolean:= False;
    for var I:= 0 to ATry.ChildCount - 1 do
    begin
      var C: TTSNode:= ATry.Child(I);
      var T: string:= C.NodeType;
      if T = 'kFinally' then Exit;
      if T = 'kExcept' then SawExcept:= True
      else if not SawExcept then
      begin
        if T = 'statements' then
        begin
          Body:= C;
          HasBody:= True;
        end;
      end
      else if T = 'kEnd' then Break
      else if HasRaiseNode(C) then Exit
      else if T = 'exceptionHandler' then
      begin
        HandlerSeen:= True;
        var Cls: string:= LastDottedSegment(Trim(NodeText(C.ChildByField('exception'), Src)));
        if SameText(Cls, 'Exception') then Span.CatchAll:= True
        else Span.Classes:= Span.Classes + [Cls];
      end
      else if (T = 'exceptionElse') or (T = 'statements') then
      begin
        HandlerSeen:= True;
        Span.CatchAll:= True;
      end;
    end; // for
    if not (SawExcept and HasBody) then Exit;
    if not HandlerSeen then Span.CatchAll:= True; { `except end` swallows everything }
    Span.FromLine:= Integer(Body.StartPoint.Row) + 1;
    Span.FromCol := Utf8ByteColToCharCol(Src, Body.StartByte, Body.StartPoint.Column) + 1;
    Span.ToLine  := Integer(Body.EndPoint.Row) + 1;
    Span.ToCol   := Utf8ByteColToCharCol(Src, Body.EndByte, Body.EndPoint.Column) + 1;
    Acc:= Acc + [Span];
  end;

  procedure Walk(const ANode: TTSNode);
  begin
    if (Integer(ANode.EndPoint.Row) + 1 < AFromLine)
       or (Integer(ANode.StartPoint.Row) + 1 > AToLine) then Exit;
    if ANode.NodeType = 'try' then AddTry(ANode);
    for var I:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I));
  end;

begin
  Acc:= nil;
  var PF: TParsedFile:= TAstParseCache.Get(APath);
  if PF.Tree = nil then Exit(nil);
  Src:= PF.Src;
  Walk(PF.Tree.RootNode);
  Result:= Acc;
end;

{ True when a call at (ALine, ACol) sits in the protected part of a span whose
  handlers swallow AExcClass. }
function CaughtAt(const ASpans: TArray<TCatchSpan>; ALine, ACol: Integer;
  const AExcClass: string): Boolean;
begin
  for var S in ASpans do
  begin
    if (ALine < S.FromLine) or ((ALine = S.FromLine) and (ACol < S.FromCol)) then Continue;
    if (ALine > S.ToLine) or ((ALine = S.ToLine) and (ACol >= S.ToCol)) then Continue;
    if S.CatchAll then Exit(True);
    for var C in S.Classes do
      if SameText(C, AExcClass) then Exit(True);
  end;
  Result:= False;
end;

class function TDocFactsBuilder.RaisesByContract(const AQualifiedName, AExcClass: string): Boolean;
begin
  Result:= False;
  if not SameText(AExcClass, KNOWN_RAISER_EXC) then Exit;
  for var Known: string in KNOWN_OS_RAISERS do
    if SameText(AQualifiedName, KNOWN_RAISER_UNIT + '.' + Known) then Exit(True);
end;

class function TDocFactsBuilder.MineCalleeRaises(const AStore: ISymbolStore;
  const ASym: TSymbol; const AEdges: TArray<TCallEdge>; ASkipCaught: Boolean): TArray<TCalleeRaise>;
var
  Acc    : TList<TCalleeRaise>;
  Spans  : TArray<TCatchSpan>;
  RefPos : TDictionary<Int64, Int64>; { ref id -> StartLine * SITE_SCALE + StartCol; nil until needed }
  SiteLn : Integer;                    { the call site being harvested; 0 = unknown }
  SiteCol: Integer;

  { Loads the caller's swallowing spans and its call-site positions, once. }
  procedure EnsureSites;
  begin
    if RefPos <> nil then Exit;
    RefPos:= TDictionary<Int64, Int64>.Create;
    Spans:= CatchSpansOf(AStore.GetFilePath(ASym.FileId), ASym.ImplStartLine, ASym.ImplEndLine);
    if Length(Spans) = 0 then Exit;
    for var R in AStore.GetReferencesFromFile(ASym.FileId) do
      if R.EnclosingSymbolId = ASym.Id then RefPos.AddOrSetValue(R.Id, Int64(R.StartLine) * SITE_SCALE + R.StartCol);
  end;

  { Dedupe on the whole triple. One callee raising a class twice with the
    same message is one fact, not two; with DIFFERENT messages it is two,
    which matches how MineRaisesDetailed treats the own-body case. A raise the
    caller swallows at the current site is dropped when ASkipCaught. }
  procedure AddRaise(const AExcClass, AViaQName, AMessage: string);
  begin
    if ASkipCaught and (SiteLn > 0) and CaughtAt(Spans, SiteLn, SiteCol, AExcClass) then Exit;
    for var Have in Acc do
      if SameText(Have.ExcClass, AExcClass) and SameText(Have.ViaQName, AViaQName)
         and (Have.Message = AMessage) then Exit;
    var CR: TCalleeRaise;
    CR.ExcClass:= AExcClass;
    CR.ViaQName:= AViaQName;
    CR.Message := AMessage;
    Acc.Add(CR);
  end;

  { Everything ACand raises, attributed to ACand. Bodyless is skipped for the
    same reason as everywhere else in this unit: never looked at is not the
    same fact as looked and found nothing. }
  procedure Harvest(const ACand: TSymbol);
  begin
    if ACand.ImplStartLine <= 0 then Exit;
    var QN: string:= ACand.QualifiedName;
    if QN = '' then QN:= ACand.Name;
    for var D in MineRaisesDetailed(AStore, ACand) do
      AddRaise(D.ExcClass, QN, D.Message);
  end;

begin
  Result:= nil;
  RefPos:= nil;
  Spans := nil;
  SiteLn:= 0;
  SiteCol:= 0;
  Acc:= TList<TCalleeRaise>.Create;
  try
    for var E in AEdges do
    begin
      if E.TargetSymbolId <= 0 then Continue; { unresolved / external -> fail safe }
      var Callee: TSymbol:= AStore.GetSymbolById(E.TargetSymbolId);
      if Callee.Id <= 0 then Continue;        { vanished row -> fail safe }

      SiteLn:= 0; { an unknown site is never "caught": the raise is kept }
      if ASkipCaught then
      begin
        EnsureSites;
        var Site: Int64;
        if RefPos.TryGetValue(E.RefId, Site) then
        begin
          SiteLn := Integer(Site div SITE_SCALE);
          SiteCol:= Integer(Site mod SITE_SCALE);
        end;
      end;

      if Callee.Id <> ASym.Id then Harvest(Callee);

      { The overload arm. See the declaration's remarks for why a self-edge is
        kept rather than skipped, and why this is bounded to one scope. }
      if (Callee.Id = ASym.Id) or SameText(E.Confidence, 'ambiguous') then
        for var Cand in AStore.FindSymbolsByExactName(Callee.Name) do
        begin
          if Cand.Id = ASym.Id then Continue; { never attribute a decl to itself }
          if (Cand.ParentId <> Callee.ParentId) or (Cand.FileId <> Callee.FileId) then Continue;
          Harvest(Cand);
        end;
    end;

    { The ONE exception to "unresolved contributes nothing": a call whose text
      names a KNOWN_OS_RAISERS routine is positive evidence by contract, not by
      absence. A resolved same-name routine never reaches here (it has an edge). }
    for var R in AStore.GetUnresolvedCallsFromSymbol(ASym.Id) do
    begin
      var Via: string:= KnownOsRaiser(R);
      if Via = '' then Continue;
      SiteLn:= 0;
      if ASkipCaught then
      begin
        EnsureSites;
        SiteLn := R.StartLine;
        SiteCol:= R.StartCol;
      end;
      AddRaise(KNOWN_RAISER_EXC, Via, '');
    end;

    Result:= Acc.ToArray;
  finally
    Acc.Free;
    RefPos.Free;
  end;

  { Stable order: class, then callee. Insertion order here is edge-row order,
    which the store does not promise. }
  TArray.Sort<TCalleeRaise>(Result, TComparer<TCalleeRaise>.Construct(
    function(const L, R: TCalleeRaise): Integer
    begin
      Result:= CompareText(L.ExcClass, R.ExcClass);
      if Result = 0 then Result:= CompareText(L.ViaQName, R.ViaQName);
      if Result = 0 then Result:= CompareText(L.Message, R.Message);
    end));
end;

{ The literals here are the SAME defaults Build declares on its own parameters
  (20 return cases, 5 callers). They are repeated rather than shared because
  Build's are part of its published signature; if either moves, both move. }
class function TDocFactsRenderOptions.Defaults: TDocFactsRenderOptions;
begin
  Result.IncludeSeeAlso := True;
  Result.ExtraStores    := nil;
  Result.MaxReturnCases := 20;
  Result.MaxCallers     := 5;
  { OFF: the writer is the only caller that wants the callee walk, and it opts
    in explicitly. Defaults must stay the behaviour every existing caller had. }
  Result.IncludeCalleeRaises := False;
  Result.Handles := TDocHandlesOptions.Defaults;
end;

class function TDocFactsRenderOptions.Make(AIncludeSeeAlso: Boolean;
  const AExtraStores: TArray<ISymbolStore>;
  AMaxReturnCases, AMaxCallers: Integer;
  const AHandles: TDocHandlesOptions): TDocFactsRenderOptions;
begin
  Result.IncludeSeeAlso := AIncludeSeeAlso;
  Result.ExtraStores    := AExtraStores;
  Result.MaxReturnCases := AMaxReturnCases;
  Result.MaxCallers     := AMaxCallers;
  Result.Handles        := AHandles;
  { Not a parameter: adding one would change a published signature every call
    site already uses, to express something only `document` ever sets. It sets
    the field directly. }
  Result.IncludeCalleeRaises := False;
end;

{ A caller that zero-initialised the record would otherwise render a block with
  no return cases and no callers, and then every genuine block would compare as
  drifted. Rather than trust every call site, repair it here: a non-positive cap
  becomes the documented default. Note this deliberately makes 0 unreachable as
  an explicit "enumerate nothing" through this record -- Build still honours a
  literal 0 when called positionally, which is where that intent belongs. }
function TDocFactsRenderOptions.Normalized: TDocFactsRenderOptions;
begin
  Result:= Self;
  if Result.MaxReturnCases <= 0 then Result.MaxReturnCases := 20;
  if Result.MaxCallers     <= 0 then Result.MaxCallers     := 5;
  { The cap only. An empty DialogRoutines is a legitimate explicit value (the
    off switch) and cannot be told from a zeroed one, so it is left alone. }
  if Result.Handles.MaxHandles <= 0 then Result.Handles.MaxHandles := DOC_HANDLES_DEFAULT_CAP;
end;

{ Wave 148 UP: the per-routine fold of 'Used in' rows, shared by the property
  list (UsedIn) and the accessor echo lists (UsedInVia). Each row carries Mode
  'r' or 'w'; rows with the same Display|Location become ONE entry whose Mode is
  'rw' when both occurred. First-seen order is kept (primary-store rows are added
  before extra-store rows). ATotal = distinct entries; at most ACap are returned,
  every one when ACap < 0. }
function FoldUseRows(const ARows: TList<TDocFactRef>; ACap: Integer; out ATotal: Integer): TArray<TDocFactRef>;
var
  Folded: TList<TDocFactRef>;
  At    : TDictionary<string, Integer>;
  Idx   : Integer;
begin
  Folded:= TList<TDocFactRef>.Create;
  At    := TDictionary<string, Integer>.Create;
  try
    for var Row in ARows do
    begin
      var Key: string:= Row.Display + '|' + Row.Location;
      if At.TryGetValue(Key, Idx) then
      begin
        var Old: TDocFactRef:= Folded[Idx];
        if not Old.Mode.Contains(Row.Mode) then Old.Mode:= 'rw';
        Folded[Idx]:= Old;
      end
      else
      begin
        At.Add(Key, Folded.Count);
        Folded.Add(Row);
      end;
    end;
    ATotal:= Folded.Count;
    var Shown: Integer:= if (ACap < 0) or (ACap > Folded.Count) then Folded.Count else ACap;
    Result:= Copy(Folded.ToArray, 0, Shown);
  finally
    At.Free;
    Folded.Free;
  end;
end;

class function TDocFactsBuilder.Build(const AStore: ISymbolStore; const ASym: TSymbol;  // dl:ok cognitive-complexity@f66c, cyclomatic-complexity@4bcc, method-too-long@429d, too-many-parameters@2a0c -- REVIEWED 2026-12-26 SELFLZ29: grown to method-too-long 1110, the reason stands; REVIEWED 2026-12-21 v210 INTLINT (SLZ-S07, SELFLINT2): pre-existing shape; one flat dispatch over the rule/fact kinds, splitting adds no clarity
  const AHandles: TDocHandlesOptions;
  AIncludeSeeAlso: Boolean; AIncludeSince: Boolean; const ABaseDir: string;
  const AExtraStores: TArray<ISymbolStore>; AMaxReturnCases: Integer; AMaxCallers: Integer;
  AIncludeCalleeRaises: Boolean; AWholeInboundLists: Boolean): TDocFacts;
var
  ResCallers: TArray<TResolvedCaller>;
  RC        : TResolvedCaller        ;
  FR        : TDocFactRef            ;
  Distinct  : TList<TDocFactRef>     ;
  Seen      : TDictionary<string, Boolean>;
  Shown     : Integer                ;
  I         : Integer                ;
  Skipped   : TArray<string>         ; { C14 -- Result.SkippedCallers, see SkipForeignReceiver }
  UseRows   : TList<TDocFactRef>     ; { wave 148 UP: 'Used in:' rows, every store }
  EchoRows  : TObjectDictionary<string, TList<TDocFactRef>>; { property name -> echo rows }
  EchoOrder : TList<string>          ; { EchoRows' keys, first-seen }

  // Map one resolved-caller row to a display ref. Display is the enclosing
  // routine's qualified name (or the same fallback the name-based path used when
  // the ref has no enclosing symbol); Location is already file-name-only.
  { AOwningStore is THE STORE ARC CAME FROM, and it is a parameter rather than a
    closure over AStore because those are not always the same store.

    ARC.EnclosingSymbolId is a per-DB key. This function used to read AStore --
    the PRIMARY store -- unconditionally, including for rows produced by the
    extra-store fan-out below, whose ids belong to an ExStore. Symbol ids are
    numbered per database, so that id names a DIFFERENT symbol in the primary
    store, and OverloadArityTag would happily answer about it: a cross-DB caller
    could be rendered with an overload tag ('/3') computed from an unrelated
    routine, or lose a tag it should have had.

    Silent by construction -- the id is always valid in SOME store, so nothing
    fails; the suffix is just wrong. Found 2026-08-16 while measuring
    OverloadArityTag, which is what made the cross-store call visible at all. }
  function ToFactRef(const AOwningStore: ISymbolStore; const ARC: TResolvedCaller): TDocFactRef;
  begin
    Result:= Default(TDocFactRef);
    Result.Display:= ARC.EnclosingQName;
    // PHASE C B11: a ref with NO enclosing routine is a DECLARATION-position
    // mention -- a field's type, a parameter type, a return type. It used to be
    // rendered as '<TypeName> caller', which names a symbol that does not exist
    // and conveys nothing: 'Used by: TYadfEncoding caller (YADF.Options.pas)'
    // was the WHOLE fact for a type whose every use is a declaration. Say what
    // it is instead. The file is already carried in Location, so the entry reads
    // 'declaration (YADF.Options.pas)' -- and several declaration-position refs
    // in one file now fold into that single honest entry rather than repeating a
    // fabricated one.
    // Wave 1.31.6 lane B: that reading holds for a TYPE only. A CALL row (the
    // target is a call target and the row has no read/write Mode) with no
    // enclosing routine is a call from a program's main block or from a unit's
    // initialization / finalization section -- labelling it 'declaration' read
    // as a caller of that name ('Called from: declaration (drag-lint.dpr)').
    // Guard: DLTester DLT.D2b2.DocBodyCallSiteLabel.
    if Result.Display = '' then
    begin
      if CanBeCallTarget(ASym.Kind) and (ARC.Mode = '') then
        Result.Display:= if SameText(ExtractFileExt(ARC.Location), '.dpr')
                           then 'main block' else 'initialization/finalization'
      else
        Result.Display:= 'declaration';
    end
    // PHASE C B2: an overload set shares ONE qualified name, so a rendered edge
    // that names only that name cannot say WHICH overload -- and on a delegating
    // pair (the shape B1 fixes) it reads as self-recursion.
    else
      Result.Display:= Result.Display + OverloadArityTag(AOwningStore, ARC.EnclosingSymbolId);
    Result.Location  := ARC.Location;
    Result.Confidence:= ARC.Confidence;
  end;

  // Add FR to Distinct unless a caller with the SAME 'Display|Location' key has
  // already been added. First-seen wins -> resolved bucket (added first) beats a
  // later unverified name-match for the same caller, so a caller that DID resolve
  // to this symbol is never re-marked '?'.
  procedure AddDistinct(const AFR: TDocFactRef);
  begin
    var Key: string:= AFR.Display + '|' + AFR.Location;
    if Seen.ContainsKey(Key) then Exit;
    Seen.Add(Key, True);
    Distinct.Add(AFR);
  end;

  // Wave 148 UP: the moded rows of ARows (member accesses, bound usages) as
  // 'Used in:' rows, Mode 'w' for a write and 'r' otherwise. AOwningStore is the
  // store the rows came from (ToFactRef's rule).
  // 1.52 BK-USEEDGES: a stored read that is the whole argument of Inc/Dec or of an
  // out parameter is a 'w', of a var parameter an 'rw' -- the directions `usages --rw`
  // gives the same site (one TArgClassifier decides both).
  // Guard: tests\autotest\run_v152_BK-USEEDGES_used_in_args.ps1.
  procedure AddUseRows(const AOwningStore: ISymbolStore; const ARows: TArray<TResolvedCaller>);
  var
    URow: TDocFactRef;
  begin
    var T0: Int64:= BTick;
    var Dirs: IUseDirections:= NewUseDirections(AOwningStore);
    for var Row in ARows do
    begin
      if Row.Mode = '' then Continue;
      var Modes: TArray<string>:= Dirs.ModesOf(Row);
      URow:= ToFactRef(AOwningStore, Row);
      URow.Mode:= if Length(Modes) > 1 then 'rw' else if SameText(Modes[0], 'write') then 'w' else 'r';
      UseRows.Add(URow);
    end;
    Inc(GBUsedIn, BTick - T0);
    Inc(GCUsedIn);
  end;

  // Wave 148 UP: accessor echo rows, bucketed by the accessed property's name.
  procedure AddEchoRows(const AOwningStore: ISymbolStore; const AEchoes: TArray<TAccessorEchoUse>);
  var
    Bucket: TList<TDocFactRef>;
    ERow  : TDocFactRef;
  begin
    for var Echo in AEchoes do
    begin
      if not EchoRows.TryGetValue(Echo.MemberName, Bucket) then
      begin
        Bucket:= TList<TDocFactRef>.Create;
        EchoRows.Add(Echo.MemberName, Bucket);
        EchoOrder.Add(Echo.MemberName);
      end;
      ERow:= ToFactRef(AOwningStore, Echo.Caller);
      ERow.Mode:= if SameText(Echo.Caller.Mode, 'write') then 'w' else 'r';
      Bucket.Add(ERow);
    end;
  end;

  // 1.52 B42: a setter's echo rows the index stores against the READ accessor -- an
  // Inc/Dec or out / var argument of a property whose read accessor is a field.
  // Guard: tests\autotest\run_v152_BK-TAILS-LSP.ps1 (A1, A2).
  procedure AddArgWriteEchoes(const AOwningStore: ISymbolStore; const ASetter: TSymbol);
  begin
    var T0: Int64:= BTick;
    AddEchoRows(AOwningStore, SetterArgWriteEchoes(AOwningStore, ASetter, NewUseDirections(AOwningStore),
      function(AFile: string): TArray<string> begin Result:= SourceLines(AFile); end));
    Inc(GBUsedIn, BTick - T0);
    Inc(GCUsedIn);
  end;

  // C14: True when ARC's receiver has a known type unrelated to ASym's class;
  // the edge is then recorded in Result.SkippedCallers instead of being added.
  // AOwningStore is the store ARC came from -- its ids are meaningful only there.
  function SkipForeignReceiver(const AOwningStore: ISymbolStore; const ARC: TResolvedCaller): Boolean;
  var
    Foreign: string;
  begin
    { The store's item-4 type filter MARKS a receiver_type_text it proved foreign (see
      CALLER_CONFIDENCE_FOREIGN_TYPED) so that it is skipped AND reported here, like every C14 skip. }
    Foreign:= (if ARC.Confidence.StartsWith(CALLER_CONFIDENCE_FOREIGN_TYPED)
               then Copy(ARC.Confidence, Length(CALLER_CONFIDENCE_FOREIGN_TYPED) + 1, MaxInt)
               else ForeignReceiverType(AOwningStore, ARC, OwnerTypeLeaf(ASym.Kind, ASym.QualifiedName)));
    Result := Foreign <> '';
    if Result then
      Skipped:= Skipped + [Format('%s (%s): receiver %s is a %s, not %s or a descendant',
        [ARC.EnclosingQName, ARC.Location, Trim(ARC.ReceiverText), Foreign,
         OwnerTypeLeaf(ASym.Kind, ASym.QualifiedName)])];
  end;

begin
  Result:= Default(TDocFacts);
  { 1.66 INPROC: register AStore first, so a dead store's pointer-keyed covered-by memos are
    dropped before ComputeCoveredBy below can read them (StoreGen). }
  if AStore <> nil then StoreGen(AStore);

  // v(ADP3 T4): carry the symbol's OWN kind to the renderer, which selects the
  // reference line's verb from it (see TDocFacts.SymbolKind). Set FIRST, before
  // any early-exit path can be added below it: Default(TDocFacts) leaves this at
  // Ord 0, and a wrong kind renders a wrong CLAIM rather than an absent one.
  //
  // v(ADP3 T4f, register K16): the failure mode stated here until 2026-07-29 was
  // backwards, and the identical wrong premise reached T4's brief AND its review
  // prompt because all three inherited it instead of reading the enum. Ord 0 is
  // skUnit (DRagLint.Core.Model.TSymbolKind), which is NOT a call target, so
  // CanBeCallTarget is False for it: an unset field renders 'Used by:' ON A
  // ROUTINE -- not "'Called from:' about a record". The mitigation is unchanged
  // and the field is provably always assigned; only the stated consequence was
  // wrong. Ord 0 being the harmless-looking skUnit is exactly why: the wrong
  // verb appears on the callable half, where it reads most like a bug in the
  // resolver rather than an unset field.
  Result.SymbolKind:= ASym.Kind;

  // v(ADP3 T7): HARVEST the hand-written comment above this symbol's INTERFACE
  // declaration into HarvestedSummary / HarvestedRemarks. Copy, never move --
  // nothing here edits the source; MergeComment writes a separate /// region and
  // the original // comment stays exactly where its author put it.
  //
  // THE SCAN DOES NOT START AT THE DECLARATION LINE, and that is load-bearing.
  // MergeComment writes its /// region immediately ABOVE the declaration, i.e.
  // BETWEEN the harvested comment and the declaration. A second run scanning up
  // from ASym.StartLine would therefore meet /// first, get hrNone (Task 6's
  // already-DocInsight rule), find HarvestedSummary empty, and DROP the summary
  // the first run had just written -- `document --apply` would rewrite the file
  // on every run. So the existing doc region is skipped and the candidate is
  // whatever sits above IT. Anchored on run_doc_p3_harvest_text.ps1's
  // idempotency pair; the blank-line tolerance matches FindDocRegionAbove's own
  // AllowGap=1, so both agree on where a region begins.
  //
  // A HAND-WRITTEN /// block is skipped by the same walk, so a // comment above
  // one is harvested while the hand-written tags are preserved by MergeComment's
  // existing precedence. Which of the two wins when they disagree is Task 8's
  // question, not this call site's.
  var TB0: Int64:= BTick;
  var TBAll: Int64:= TB0;
  HarvestInterfaceComment(AStore, ASym, Result);
  Inc(GBHarvest, BTick - TB0);

  // v(PHASE A3, ruling D-3): per-parameter MEANING, mined from the comments the
  // author wrote inside the parameter list. STRUCTURE is the emitter's job and
  // does not depend on this: a parameter with no note still gets a <param> tag,
  // with an empty body.
  Result.ParamNotes:= MineParamNotes(ASym.Signature);
  // v(b138): an index built since EXT-E1 carries no comments in the signature,
  // so the notes come from the declaration's source lines, checked against it.
  if (Result.ParamNotes = nil) and ASym.Signature.Contains('(') then
  begin
    var SrcParams: string:= SourceParamListWithComments(SourceLines(AStore.GetFilePath(ASym.FileId)),
                                                        ASym.StartLine, ASym.Name, ASym.Signature);
    if SrcParams <> '' then Result.ParamNotes:= MineParamNotes(SrcParams);
  end;
  Result.ParamTypes:= MineParamTypes(ASym.Signature);

  // Called from: RESOLVED caller refs -> display 'EnclosingQName (file)'.
  // v14 (D5) -- THE BUG FIX. Previously this was name-based
  // (FindCallersByName(LastSeg)), so it listed callers of EVERY same-named method
  // in the codebase. It is now grounded in call_edges (per-site resolved targets):
  //   1. FindResolvedCallers(ASym.Id) -- callers whose resolved call target IS
  //      this symbol. Confidence 'certain' -> plain; 'ambiguous' (>1 candidate on
  //      the type chain) -> ' ?'. A caller resolved CERTAIN to a DIFFERENT symbol
  //      is simply absent here -- that is the exclusion, automatic.
  //   2. FindUnresolvedNameCallers(LastSeg) -- name-matching refs with NO
  //      call_edges row (receiver untypable). These are 'unverified' -> ' ?'
  //      (honest: might or might not be this symbol).
  // The renderer (JoinRefs) appends ' ?' to any Confidence not 'certain'/''.
  //
  // IDEMPOTENCY: the Location is the caller FILE NAME ONLY -- deliberately NO
  // ':line'. A line number is VOLATILE: applying this managed comment inserts N
  // lines above every caller that sits below the insertion point, so on the next
  // index+run the caller's StartLine has shifted and the regenerated facts block
  // would differ from what is on disk -- 'document' would re-write the file every
  // run, breaking the managed-region idempotency promise. TResolvedCaller.Location
  // is already ExtractFileName'd, preserving this invariant on the resolved path.
  //
  // DEDUPE: a caller routine that references the target 2+ times yields multiple
  // rows that -- now that the volatile ':line' is dropped -- collapse to IDENTICAL
  // (Display, Location) pairs. AddDistinct folds them to a single entry keyed on
  // 'Display|Location' (both line-free). Resolved rows are added BEFORE unverified
  // rows, so first-seen dedupe also keeps a caller in the STRONGER bucket (a
  // resolved caller never re-appears as an unverified '?' for the same site).
  // CalledFromTotal is the DISTINCT count and the display cap applies to it.
  //
  // ORDER: FindResolvedCallers orders 'certain' before 'ambiguous', so plain
  // entries precede ' ?' entries within the resolved bucket; the unverified '?'
  // bucket follows -- overall plain-before-'?' as the spec requires.
  Distinct:= TList<TDocFactRef>.Create;
  Seen    := TDictionary<string, Boolean>.Create;
  { E-USE-EDGES-PHASE2 'Used in:' rows (property / field) and, wave 148 UP, the
    accessor echo rows of a getter/setter keyed by property name. Collected from
    the primary store here and from every extra store in the fan-out below, then
    folded per routine (FoldUseRows) after it. }
  UseRows  := TList<TDocFactRef>.Create;
  EchoRows := TObjectDictionary<string, TList<TDocFactRef>>.Create([doOwnsValues]);
  EchoOrder:= TList<string>.Create;
  try
    TB0:= BTick;
    ResCallers:= MemoResolvedCallers(AStore, ASym.Id); { 152b O6: same store call, memoised -- ComputeCoveredBy's first hop reuses it }
    for RC in ResCallers do
    begin
      FR:= ToFactRef(AStore, RC); { primary store's rows -> primary store's ids }
      AddDistinct(FR);
    end;
    { E-USE-EDGES-PHASE2: the 'Used in:' list of a property / field, from the
      SAME resolved rows -- only the moded ones (a member access or a bound
      usage). A routine that reads and writes the member folds to one '[rw]'. }
    if ASym.Kind in [skProperty, skField] then
      AddUseRows(AStore, ResCallers);
    { Wave 148 UP (spec sec 8.1 bullet 2): a getter/setter's echo rows -- the
      property accesses that ran it. 'Called from:' is not changed by them. }
    if CanBeCallTarget(ASym.Kind) then
    begin
      AddEchoRows(AStore, AStore.FindAccessorEchoUses(ASym.Id));
      AddArgWriteEchoes(AStore, ASym);
    end;
    Inc(GBResolved, BTick - TB0);
    TB0:= BTick;
    // Unverified name-match bucket: CALL-SITE refs whose name matches but that
    // have no call_edges row (untypable receiver). v(ADP3 T3i, register E1):
    // until this bucket was restricted to call-site refs it also collected the
    // co-located 'member-access' ref every dotted call emits since 9d7e641 --
    // so a caller that resolved CERTAIN to a DIFFERENT same-named method still
    // appeared here with a ' ?'.
    //
    // NON-ROUTINE KINDS ARE DELIBERATELY EXEMPT, and this is a scope boundary,
    // not an oversight. WHICH kinds and WHY are stated once, on
    // CanBeCallTarget's own header above; the parameter's contract is stated
    // once, on the ISymbolStore declaration in DRagLint.Core.Interfaces.
    // v(ADP3 T3i review round 4): neither is paraphrased here, and no kind list
    // is written here -- the paraphrase that used to sit at this spot named five
    // type kinds and was narrower than the predicate it described.
    //
    // USES-SCOPE (INBOX-datacopy 2026-08-06 section 7): ASym.FileId scopes the
    // bucket to refs made from a file that can REACH this declaration through
    // the uses graph. A bare name is not evidence on its own -- 'Create' matched
    // 28 unresolved call refs in one small project and every constructor in the
    // index claimed all of them, naming routines whose units cannot use the
    // target at all. Reachability is a Delphi rule, not a guess, so what it
    // removes is not merely improbable but impossible. Contract + the
    // NULL-target and per-DB-file-id caveats: the ISymbolStore declaration.
    //
    // AMBIGUOUS LEAF NAME -> NO BUCKET AT ALL. Reachability (above) removes the
    // callers that are IMPOSSIBLE; it cannot remove the ones that are merely
    // WRONG, and within a single codebase almost everything reaches almost
    // everything. `Create` is declared by 35 symbols here, so every unresolved
    // `Create(` site was being claimed by every constructor in the index --
    // TQueryRule.Create, constructed in ONE place, listed 107 callers.
    // See LeafNameIsUnambiguous for why the test is uniqueness and not a
    // threshold.
    //
    // THE GATE APPLIES TO CALL TARGETS ONLY. For a TYPE (class/record/enum/
    // alias) this bucket is not a fallback -- it is the ONLY source of the
    // "Used in units:" / "Used by:" facts, because a type is never a call target
    // and so has no resolved edges to fall back to. Gating it there does not
    // remove a guess, it deletes the fact outright: three suites said so
    // immediately (a RECORD stopped rendering "Used by:" at all).
    //
    // CanBeCallTarget is the same predicate already passed to
    // FindUnresolvedNameCallers below to choose the ref-kind restriction, so the
    // two halves of this decision cannot drift apart.
    // AND THE GATE NEEDS A RESOLVED-ANCHOR ESCAPE. Ambiguity alone is not the
    // danger; ambiguity with NOTHING to compare against is. When at least one
    // caller resolved, adding a guess makes the list MIXED -- and the ' ?'
    // marker renders on a mixed list, so the reader is told which entries are
    // weak. That is the honest trade the bucket was designed for, and
    // calledfrom.pas exercises it deliberately (TAlpha.Run / TBeta.Run share a
    // name; the untypable U.Run site must still surface, marked).
    //
    // The 107-caller case had NO resolved caller, so every entry was uncertain,
    // the marker was suppressed as uniform, and a wholly-guessed list rendered
    // exactly like a verified one. That is the combination this suppresses:
    // ambiguous name AND no resolved anchor.
    { SPLIT FOR MEASUREMENT ONLY -- the SHORT-CIRCUIT IS PRESERVED EXACTLY. The
      two cheap terms are evaluated first and the store query runs only if both
      are false, which is what the single `or` chain did. Written this way
      because a timer wrapped around the whole expression would have charged the
      gate for declarations that never called it. }
    var NameUnambiguous: Boolean:=
      (not CanBeCallTarget(ASym.Kind))
      or (Distinct.Count > 0);
    if not NameUnambiguous then
    begin
      var TG0: Int64:= BTick;
      NameUnambiguous:= MemoLeafNameIsUnambiguous(AStore, LastSeg(ASym.QualifiedName));
      Inc(GBUnresGate, BTick - TG0);
      Inc(GCUnresGate);
    end;
    if NameUnambiguous then
    begin
      var TP0: Int64:= BTick;
      ResCallers:= AStore.FindUnresolvedNameCallers(LastSeg(ASym.QualifiedName),
                                                   CanBeCallTarget(ASym.Kind),
                                                   ASym.FileId,
                                                   OwnerTypeLeaf(ASym.Kind, ASym.QualifiedName));
      Inc(GBUnresPrimary, BTick - TP0);
      Inc(GCUnresPrimary);
      for RC in ResCallers do
      begin
        if SkipForeignReceiver(AStore, RC) then Continue; { C14 -- see ForeignReceiverType }
        FR:= ToFactRef(AStore, RC); { primary store's rows -> primary store's ids }
        FR.Confidence:= 'unverified'; // enforce the '?' marker regardless of store value
        AddDistinct(FR);
      end;
    end;

    // Extra stores (multi-DB fan-out): NAME-BASED bucket only. ASym.Id is a
    // PRIMARY-store-only key -- in an extra store the same symbol has a
    // different Id (or isn't defined there at all), so FindResolvedCallers
    // would be meaningless there. FindUnresolvedNameCallers is Id-independent
    // (keys on the qualified name's last segment), so it is exactly how a
    // cross-DB caller (e.g. a COMMON reference) surfaces. Every extra-store hit
    // is marked 'unverified' -- AddDistinct's Display|Location dedupe folds a
    // caller seen in both the primary and an extra store into one entry.
    { Timed as a WHOLE LOOP -- it holds the qname translation, the gate and the
      name fan-out, and a run may configure no extra store at all, so a per-query
      split here would report on a path that is often empty. GCUnresExtra counts
      the NAME fan-out calls that actually ran; the resolved translation below
      shares this window rather than adding a profile row for a path whose cost
      is one indexed qname lookup per store. }
    var TE0: Int64:= BTick;
    for var ExStore in AExtraStores do
    begin
      if ExStore = nil then Continue;

      { CROSS-DB RESOLVED CALLERS. The name bucket below cannot see a dotted call
        on a typed receiver: the extra store's own resolver TYPED that receiver
        and emitted a call_edges row, so the ref is not in the unresolved bucket
        at all. `Compute(21)` surfaced; `T.DoIt` did not, and the fact was simply
        missing with no sign that anything had been dropped.

        The note below is right that ASym.Id is a PRIMARY-store key and that ids
        are numbered per database -- but the answer is to TRANSLATE the id, not
        to abandon the resolved edges. Look the target up in THIS store by its
        FULL qualified name and ask that store about its OWN id.

        THREE CONDITIONS, and each one closes a different half of the 2026-08-13
        junk-facts channel (dxXMLWriter / FireDAC / Spring / System.JSON written
        into YADF's source from a library-index fan-out):

          FULL qname, not LastSeg -- that channel was a leaf-name match, and a
            leaf name is shared by every same-named method in every project.
          EXACTLY ONE match in this store -- two symbols carrying one qualified
            name means the store cannot say which was called, and a fact must
            never depend on which DB a reference happened to live in.
          A RESOLVED EDGE -- the row exists because that store's resolver
            attributed the call, not because a name appeared somewhere.

        So this needs no uses-scope filter and no ambiguity gate: it is not
        guessing. What it cannot rule out is two DIFFERENT codebases declaring
        the same unit.class.method -- genuinely possible for a shared unit
        indexed by several projects, which is the common case here and the one
        where the answer is RIGHT. The residual risk is a same-named unit in an
        unrelated project, so the rows are marked 'unverified' like every other
        extra-store hit. Note what that marking does and does not buy: it puts
        the row in the weaker dedupe bucket and renders ' ?' on a MIXED list,
        but the renderer suppresses a UNIFORM marker, so a caller list made
        entirely of cross-DB rows renders plain -- exactly as the existing
        name-based extras path already does. AddDistinct adds resolved primary
        rows FIRST, so a caller already seen with stronger evidence keeps it.

        Guard: DLTester DLT.D2b2.DocCrossdbMemberCallers, whose two
        positive controls are a same-leaf-name decoy (must NOT be attributed)
        and a symbol nothing calls (must render no caller list at all). }
      var ExSyms: TArray<TSymbol>:= ExStore.FindSymbolsByQualifiedName(ASym.QualifiedName);
      if Length(ExSyms) = 1 then
      begin
        ResCallers:= ResolvedCallsOnly(ExStore.FindResolvedCallers(ExSyms[0].Id)); { 1.68: "Called from:" lists calls }
        for RC in ResCallers do
        begin
          { ExStore, not AStore: these rows' EnclosingSymbolId is meaningful only
            in the store that produced them -- the same trap run_doc_multidb_
            overload_tag.ps1 was written for. }
          FR:= ToFactRef(ExStore, RC);
          FR.Confidence:= 'unverified';
          AddDistinct(FR);
        end;
        { Wave 148 UP: the same translated id feeds 'Used in:' (a property or
          field used only in another project's DB) and the accessor echo rows.
          Same three conditions as above, so no new guessing channel. }
        if ASym.Kind in [skProperty, skField] then
          AddUseRows(ExStore, ResCallers);
        if CanBeCallTarget(ASym.Kind) then
        begin
          AddEchoRows(ExStore, ExStore.FindAccessorEchoUses(ExSyms[0].Id));
          AddArgWriteEchoes(ExStore, ExSyms[0]);
        end;
      end;

      // AMBIGUITY GATE, and it matters MORE here than on the primary store: the
      // note below records that this path has no uses-scope filter at all, so
      // this is the one bucket where section 7's noise could still arrive. The
      // name must identify one call target in BOTH stores -- shared in either
      // means an unresolved ref naming it cannot be attributed to this symbol,
      // and a fact must not depend on which DB a reference happened to live in.
      if not (NameUnambiguous and LeafNameNotAmbiguous(ExStore, LastSeg(ASym.QualifiedName))) then Continue;
      // Same kind gate as the primary store above -- the two must agree, or a
      // symbol's fact would depend on which DB a reference happened to live in.
      // The expression is repeated because it is CODE; the reasoning is not, and
      // lives on CanBeCallTarget's header.
      // NO uses-scope here, and that is not an oversight: ASym.FileId is a
      // PRIMARY-store key, and file ids are per-DB, so handing it to another
      // store would seed the reachable set from an unrelated file (or none) and
      // silently drop every cross-DB caller. The scope filter is only sound
      // where the id and the uses graph come from the same DB. The consequence
      // is that section 7's noise can still arrive from an EXTRA store; fixing
      // that needs the target unit resolved BY NAME inside each extra store,
      // which is a separate change.
      { Same receiver filter on the cross-DB fan-out. It matters MORE here: this
        path has no uses-scope filter at all (ASym.FileId is a primary-store key
        and file ids are per-DB), so the receiver is the only thing standing
        between this bucket and every same-named call site in another project. }
      ResCallers:= ExStore.FindUnresolvedNameCallers(LastSeg(ASym.QualifiedName),
                                                    CanBeCallTarget(ASym.Kind),
                                                    0,
                                                    OwnerTypeLeaf(ASym.Kind, ASym.QualifiedName));
      Inc(GCUnresExtra);
      for RC in ResCallers do
      begin
        if SkipForeignReceiver(ExStore, RC) then Continue; { C14 -- the row's ids belong to ExStore }
        { THE FIX: ExStore, not AStore. These rows came from the extra store, so
          their EnclosingSymbolId is only meaningful there -- handing the primary
          store that id had OverloadArityTag answer about whichever unrelated
          symbol happened to hold the same number. }
        FR:= ToFactRef(ExStore, RC);
        FR.Confidence:= 'unverified';
        AddDistinct(FR);
      end;
    end;
    Inc(GBUnresExtra, BTick - TE0);

    { Wave 148 UP: fold the 'Used in' rows of every store. Same cap rule as
      CalledFrom below (docs.max_callers; whole on a dl:shared unit). }
    var UseCap: Integer:= if AWholeInboundLists or UnitIsShared(AStore.GetFilePath(ASym.FileId))
                            then -1 else Max(AMaxCallers, 0);
    if UseRows.Count > 0 then
      Result.UsedIn:= FoldUseRows(UseRows, UseCap, Result.UsedInSitesTotal);
    SetLength(Result.UsedInVia, EchoOrder.Count);
    for I:= 0 to EchoOrder.Count - 1 do
    begin
      Result.UsedInVia[I].PropertyName:= EchoOrder[I];
      Result.UsedInVia[I].Entries:= FoldUseRows(EchoRows[EchoOrder[I]], UseCap, Result.UsedInVia[I].EntriesTotal);
    end;

    // v(ADP1 T1): CalledFrom's display cap is the CONFIG-DRIVEN AMaxCallers
    // (manifest docs.max_callers, default 5 -- see LoadDocMaxCallers), NOT the
    // shared DocDisplayCount helper (that >15-total-\>10-shown rule still
    // governs Calls:/Used in units: below, unchanged). Simple threshold: show
    // AMaxCallers when the distinct count exceeds it, else show all; the
    // renderer's MoreSuffix appends '(+N more)' from CalledFromTotal.
    Inc(GBUnresolved, BTick - TB0);
    Result.CalledFromTotal:= Distinct.Count;
    Result.SkippedCallers := Skipped;
    Shown:= if Distinct.Count > AMaxCallers then AMaxCallers else Distinct.Count;
    // v(Q0, 2026-08-14): NO CAP ON A `dl:shared` UNIT. This is an INBOUND fact --
    // its entries come from OUTSIDE the unit, so each project that compiles the
    // unit computes a DIFFERENT set, and the several projects have to agree on one
    // line in one shared file. DRagLint.Doc.SharedFacts makes them agree by
    // reconciling the sets, and it can only do that on a WHOLE list: a '(+N more)'
    // window cannot be set-differenced soundly in either direction (an entry can
    // leave the window because the cap fell differently, and a real deletion can
    // hide inside the count), so TSharedFacts.BlockDrifted withholds forgiveness
    // on a truncated line and the block drifts forever. Measured 2026-08-13: every
    // remaining doc-drift finding on YADFOT/YADFSetup was a truncated line.
    //
    // RAISING THE CAP IS NOT THE SAME FIX and was declined: any finite cap only
    // moves the cliff, and it lengthens every line in every project to buy a
    // shared unit's convergence. Only marked units pay, and only they benefit.
    //
    // THE PRICE, which is real and is the reason this is opt-in: a marked unit's
    // reference line grows without bound, and units get marked precisely because
    // several projects call them. Attribution (WHICH project sees a caller) is a
    // separate want that no union can serve -- see the per-project attributed
    // segments item in docs\BACKLOG-shared-unit-attribution.md.
    if AWholeInboundLists or UnitIsShared(AStore.GetFilePath(ASym.FileId)) then Shown:= Distinct.Count;
    if Shown < 0 then Shown:= 0;
    SetLength(Result.CalledFrom, Shown);
    for I:= 0 to Shown - 1 do Result.CalledFrom[I]:= Distinct[I];
  finally
    EchoOrder.Free;
    EchoRows.Free;
    UseRows.Free;
    Seen.Free;
    Distinct.Free;
  end;

  // Returns: type from the signature, else '' (procedures).
  TB0:= BTick;
  Result.ReturnType:= ParseReturnType(ASym.Signature);

  // ReturnCases: v(item1 T8) -- enumerate distinct return cases for a function's
  // <returns> doc (Task 9 emits them). Reuses MineReturnExpressions (DRagLint.
  // Hover.Returns) -- the SAME pure miner the hover popup already uses, so hover
  // and autodoc agree on what a routine returns. Guarded so PROCEDURES (no
  // return type) never get ReturnCases, AMaxReturnCases <= 0 disables mining
  // entirely (bare TODO at emit), and only a valid impl-line span is scanned.
  // The body is re-read here (tolerant ANSI read, same idiom as Calls/Raises
  // below) rather than reusing their Src arrays, since this block runs before
  // either of those reads and keeping it self-contained avoids coupling three
  // unrelated Result fields to one shared local.
  if (Result.ReturnType <> '') and (AMaxReturnCases > 0)
     and (ASym.ImplStartLine > 0) and (ASym.ImplEndLine >= ASym.ImplStartLine) then
  begin
    var RSrc: TArray<string>:= SourceLines(AStore.GetFilePath(ASym.FileId)); { memoised; nil on any read error, as before }
    if Length(RSrc) > 0 then
    begin
      var BodyLines: TArray<string>; SetLength(BodyLines, 0);
      for var Ln:= ASym.ImplStartLine to Min(ASym.ImplEndLine, Length(RSrc)) do
        BodyLines:= BodyLines + [RSrc[Ln - 1]];
      // ASym.QualifiedName is passed so the miner can tell "this span starts a
      // line early at MY header" from "this span starts inside SOMEBODY ELSE'S
      // routine" -- a stale index produces both, and only the first is
      // recoverable. The QUALIFIED name, because the simple one cannot separate
      // TAlpha.Same from TBeta.Same and such pairs are adjacent in the
      // implementation section, which is where a stale span lands.
      var Mined: TArray<string>:= MineReturnExpressions(BodyLines, ASym.QualifiedName);
      if Length(Mined) > AMaxReturnCases then SetLength(Mined, AMaxReturnCases);
      Result.ReturnCases:= Mined;
    end;
  end;

  Inc(GBReturns, BTick - TB0);
  TB0:= BTick;
  // Calls (outgoing): v14 (D5 T10) -- PREFER RESOLVED callees, body-scan FALLBACK.
  // T3's original decision (t3-calls-spike-decision.md) still holds for sites
  // call_edges cannot resolve: there is no store method filtering refs by
  // enclosing_symbol_id, and GetReferencesFromFile emits EVERY identifier ref
  // (locals, params, Result, Exit) with ref.Kind not discriminating calls, so a
  // bounded body TEXT-SCAN ('Identifier(' call sites, lexer-skipping strings/
  // comments) is still how UNRESOLVED sites are found. But now that
  // ResolveCallTargets (T5/T6) populates call_edges, resolved sites can show the
  // QUALIFIED callee (e.g. 'receivers.TAlpha.Run') instead of the bare, possibly
  // ambiguous identifier ('Run').
  //
  // UNION WITHOUT DOUBLE-LISTING: a naive union of (resolved qualified names) +
  // (body-scan bare names) would list the SAME call twice (once qualified, once
  // bare) whenever a site resolved. Instead:
  //   1. Pull GetCallEdgesFromSymbol(ASym.Id); for each edge with a resolved
  //      target, add the target's QualifiedName to the final set AND record its
  //      LAST SEGMENT (leaf, e.g. 'Run') in ResolvedLeaves (case-insensitive).
  //   2. Run the existing body-scan into a bare-name set, as before.
  //   3. Add each bare name to the final set UNLESS its leaf is already covered
  //      by ResolvedLeaves -- that bare mention is the SAME call site already
  //      shown qualified, so it is suppressed (not lost: still counted via the
  //      qualified entry). A bare name whose leaf was never resolved (SetLength,
  //      a typecast, an unresolved receiver) still appears -- nothing is lost.
  // Example: TCaller calls TAlpha.Run (resolves) and TBeta.Run (resolves) and a
  // bare 'B.Free' (does not resolve) in the same body -> final set shows BOTH
  // qualified Run callees plus bare 'Free'; the bare 'Run' text is suppressed.
  //
  // IDEMPOTENCY: the final set is built into a Sorted/CaseInsensitive/dupIgnore
  // TStringList (same discipline as the old CallSet), so the displayed order is
  // deterministic regardless of GetCallEdgesFromSymbol's row order or body-scan
  // encounter order. Qualified names carry no line numbers, so re-running
  // document --apply after a reindex reproduces the identical list.
  if (ASym.ImplStartLine > 0) and (ASym.ImplEndLine >= ASym.ImplStartLine) then
  begin
    var FinalSet: TStringList:= TStringList.Create;
    var ResolvedLeaves: TStringList:= TStringList.Create;
    try
      FinalSet.Sorted:= True;
      FinalSet.Duplicates:= dupIgnore;
      FinalSet.CaseSensitive:= False;
      ResolvedLeaves.Sorted:= True;
      ResolvedLeaves.Duplicates:= dupIgnore;
      ResolvedLeaves.CaseSensitive:= False;

      // 1. Resolved callees (qualified), via call_edges.
      var TCe: Int64:= BTick;
      var Edges: TArray<TCallEdge>:= CallEdgesOnly(AStore.GetCallEdgesFromSymbol(ASym.Id)); { 1.68: "Calls:" lists calls, not address takes }
      for var Edge in Edges do
        if Edge.TargetSymbolId > 0 then
        begin
          // The self-loop IS the recursion fact. Detected on the edge set that
          // is already being walked, so it costs nothing extra, and detected on
          // the SYMBOL ID rather than the name -- a name test would call an
          // overload pair recursive, which is precisely the shape B1 had to fix
          // in the resolver.
          if Edge.TargetSymbolId = ASym.Id then Result.IsRecursive:= True;
          var TargetQName: string:= AStore.GetSymbolById(Edge.TargetSymbolId).QualifiedName;
          if TargetQName <> '' then
          begin
            // PHASE C B2: tag the ARITY when this name is shared by an overload
            // set. Before B1 the edge itself was wrong (a 3-arg call bound to
            // the 2-arg overload); now that it is right, the RENDERING is what
            // still hides it -- 'Calls: YADF.Layout.FormatSource' on a routine
            // of that very name is a correct edge that reads as recursion.
            //
            // ResolvedLeaves keeps the UNSUFFIXED leaf on purpose: it exists to
            // suppress the body-scan's bare-name duplicate, and the body scan
            // sees 'FormatSource', not 'FormatSource/3'. Tagging it here would
            // have re-admitted every resolved callee a second time as a bare
            // name.
            FinalSet.Add(TargetQName + OverloadArityTag(AStore, Edge.TargetSymbolId));
            ResolvedLeaves.Add(LastSeg(TargetQName));
          end;
        end;

      Inc(GBCallsEdges, BTick - TCe);
      TCe:= BTick;
      // 2. Body-scan fallback (bare names), unchanged mechanism.
      var CallSet: TStringList:= TStringList.Create;
      try
        CallSet.Sorted:= True;
        CallSet.Duplicates:= dupIgnore;
        CallSet.CaseSensitive:= False;
        var Src: TArray<string>:= SourceLines(AStore.GetFilePath(ASym.FileId)); { memoised; nil on any read error, as before }
        { Comment state initialised ONCE, then carried across the body's lines --
          see TBodyScanState. Starting "not in a comment" is right because the
          span begins at the implementation header, and the routine's own
          doc-comment sits ABOVE that line and is therefore not scanned. }
        var ScanState: TBodyScanState:= Default(TBodyScanState);
        for var Ln:= ASym.ImplStartLine to Min(ASym.ImplEndLine, Length(Src)) do
          CollectCallIdents(Src[Ln - 1], CallSet, ScanState);

        // 3. Add a bare name only when its leaf is NOT already covered by a
        // resolved qualified callee (suppress the duplicate, keep the unresolved).
        // Also drop the symbol's OWN name: the impl span includes the routine
        // header line (`Name(...)`), whose `Name(` reads as a call to itself --
        // a spurious self-`Calls:` (seen on free-function overloads). Genuine
        // self-recursion renders nothing useful as "Calls: self" either.
        //
        // COMPILER INTRINSICS are dropped here too. A routine that increments a
        // counter and measures an array rendered
        // `Calls: Assigned, High, Inc, intr.Helper, Low, SetLength` -- five of
        // six entries carrying no information about what the routine does, with
        // the one real callee buried among them. Inc and SetLength are not
        // collaborators; they are syntax.
        //
        // It is safe even though a project MAY declare a routine named High or
        // Abs: a real project routine resolves through call_edges and is added
        // QUALIFIED by step 1, so only the unresolved bare-name fallback is
        // filtered. The unit-level rung widened that safety further -- a bare
        // call to a project routine now resolves across a uses edge as well.
        // The name list itself (DRagLint.Core.Model.IsCompilerIntrinsic) is
        // deliberately restricted to names virtually never user-defined, which
        // is why Copy / Insert / Delete are absent from it.
        for var LItem in CallSet do
          if (ResolvedLeaves.IndexOf(LItem) < 0) and (not SameText(LItem, ASym.Name))
             and (not IsCompilerIntrinsic(LItem)) then
            FinalSet.Add(LItem);

        // 4. 2.8: the scan finds a name by its '(' only. A library routine called without one inside an
        // expression (`T:= Now;`) is a call the index proves. Dotted calls stay out, as in the scan.
        for var Site: TReference in LibraryCallsWithoutParentheses(AStore, ASym.Id) do
          if (Site.ReceiverText = '') and (FinalSet.IndexOf(Site.NameText) < 0) and
             (ResolvedLeaves.IndexOf(Site.NameText) < 0) and not IsCompilerIntrinsic(Site.NameText) then
          begin
            FinalSet.Add(Site.NameText);
            Result.BareLibraryCalls:= Result.BareLibraryCalls + [Site.NameText];
          end;
      finally
        CallSet.Free;
      end;

      Inc(GBCallsScan, BTick - TCe);
      SetCallNames(Result, FinalSet.ToStringArray);
    finally
      ResolvedLeaves.Free;
      FinalSet.Free;
    end;
  end;

  // Used in units: only for type-like kinds. Distinct owning units of refs to
  // the type name (FindCallersByName over its last segment), EXCLUDING each
  // type's own self-references (see RefIsOwnMemberSelfRef, below the fix note).
  // v14 (D5) NOTE -- DELIBERATELY still name-based (NOT call_edges resolved). This
  // counts distinct units that reference a TYPE NAME; those are TYPE references,
  // not method call sites, so they are NOT in call_edges at all (call_edges only
  // holds resolved METHOD calls). The Called-from name-collision bug that D5 fixes
  // does not exist here in the same form -- a type-name collision is far rarer and
  // out of this milestone's scope -- so resolving UsedIn via call_edges does not
  // apply and would break a working feature for zero bug-fix benefit.
  // v(ADP1 Bug D) NOTE -- SELF-REFERENCE FIX (twin of Bug C's Called-from fix,
  // different fact + different function): FindCallersByName is SHARED by
  // rename/refactor, dead-code/unused lint, the context bundler, LSP/MCP
  // references, and `query find-callers` -- all of them STRUCTURALLY need it
  // to keep matching a class's own qualified impl-header refs (e.g.
  // 'function TThing.Add' must resolve as a TThing self-reference for rename
  // to rewrite it to 'TRenamed.Add'), so self-refs must stay in
  // FindCallersByName itself. Excluding them there would break those callers.
  // Instead each ref returned here is screened LOCALLY via
  // RefIsOwnMemberSelfRef before being added to UnitSet: previously every
  // class with an implemented method acquired a spurious "Used in units:
  // <own unit>" fact purely from its own method headers (the class always
  // "uses itself"), so EVERY such class was wrongly "documented" under the
  // facts-only gate. A ref with no enclosing symbol (a unit-scope 'var G: T;')
  // is NOT a self-reference and is always kept -- see RefIsOwnMemberSelfRef's
  // header comment for the NULL-enclosing lesson carried from Bug C.
  // v(ADP3 T3i review round 2): DELIBERATELY ITS OWN SET, NOT CanBeCallTarget's
  // complement, and round 1's attempt to share one declaration between this gate
  // and the CalledFrom gate was the error that hid the skEnum/skTypeAlias bug.
  // The two decisions look alike but their correct sets DIFFER: "which kinds are
  // exempt from the call-site restriction" is every non-routine kind, whereas
  // "which kinds get a Used in units: fact" is these three and always has been.
  // Widening this one to match would ADD a brand-new fact line to every enum and
  // alias -- a behaviour change nobody asked for, in the opposite direction to
  // the one being fixed. Sharing is only safe when two sites answer the SAME
  // question; here they do not, so they get one declaration each.
  //
  // The identical set also appears in RefIsOwnMemberSelfRef above, and is
  // deliberately NOT folded in with this one either: that one asks "is the
  // ENCLOSING symbol's parent a named type, so this ref is a self-reference",
  // which is a property of the ref's neighbourhood rather than of the symbol
  // being documented. Three coincident literals would be worth collapsing; two
  // sites answering two different questions is the same trap in miniature.
  // Implemented by / Extended by: the REVERSE of Implements, asked of the
  // INTERFACE rather than of a member. Implements (gathered above, per method)
  // answers "which interface declares this member"; this answers "what satisfies
  // this contract", which is the question a reader hovering `var X: IFoo` is
  // actually asking and which no surface carried before 2026-09-16.
  //
  // FindDescendantNamesOfKind, NOT FindDescendantNames: the latter bars
  // interfaces from the WALK (its class-picker contract), so it cannot traverse
  // IDerived -> IBase and returns nothing for an interface hierarchy. See that
  // routine's own header for the measurement.
  //
  // TWO QUERIES, TWO FIELDS -- a class that implements the contract and an
  // interface that extends it are different claims, and one merged list would
  // present ISuperWorker as instantiable.
  //
  // Cost: two indexed CTE lookups, and ONLY for interface symbols -- the fact
  // gather for every class, record and routine is untouched.
  var TCi: Int64:= BTick;
  if ASym.Kind = skInterface then
  begin
    var IfaceName: string:= LastSeg(ASym.QualifiedName);

    var ImplNames: TArray<string>:= AStore.FindDescendantNamesOfKind(IfaceName, 'class');
    Result.ImplementedByTotal:= Length(ImplNames);
    var ShownIB: Integer:= Length(ImplNames);
    if ShownIB > OVERRIDDENBY_CAP then ShownIB:= OVERRIDDENBY_CAP;
    SetLength(Result.ImplementedBy, ShownIB);
    for var K:= 0 to ShownIB - 1 do Result.ImplementedBy[K]:= ImplNames[K];

    var ExtNames: TArray<string>:= AStore.FindDescendantNamesOfKind(IfaceName, 'interface');
    Result.ExtendedByTotal:= Length(ExtNames);
    var ShownEB: Integer:= Length(ExtNames);
    if ShownEB > OVERRIDDENBY_CAP then ShownEB:= OVERRIDDENBY_CAP;
    SetLength(Result.ExtendedBy, ShownEB);
    for var K:= 0 to ShownEB - 1 do Result.ExtendedBy[K]:= ExtNames[K];
  end;

  Inc(GBCallsIface, BTick - TCi);
  TCi:= BTick;
  if ASym.Kind in [skClass, skInterface, skRecord] then
  begin
    var URefs: TArray<TReference>:= AStore.FindCallersByName(LastSeg(ASym.QualifiedName));
    var UnitSet: TStringList:= TStringList.Create;
    try
      UnitSet.Sorted:= True;
      UnitSet.Duplicates:= dupIgnore;
      UnitSet.CaseSensitive:= False;
      AddUsedInUnits(AStore, URefs, LastSeg(ASym.QualifiedName), UnitSet);
      // Extra stores (multi-DB fan-out): same name-based query, but resolve
      // each ref's file path -- and screen self-refs -- via the EXTRA store's
      // OWN FileId/symbol-id maps (ExStore.GetFilePath / ExStore passed into
      // RefIsOwnMemberSelfRef) -- FileIds AND symbol ids are per-DB, so using
      // AStore for an extra store's ref would read the wrong (or a
      // coincidentally valid but wrong) path/symbol. UnitSet is
      // case-insensitive dupIgnore, so a unit name seen in both stores
      // collapses to one entry.
      for var ExStore in AExtraStores do
      begin
        if ExStore = nil then Continue;
        AddUsedInUnits(ExStore, ExStore.FindCallersByName(LastSeg(ASym.QualifiedName)),
                       LastSeg(ASym.QualifiedName), UnitSet);
      end;
      Result.UsedInTotal:= UnitSet.Count;
      var ShownU: Integer:= DocDisplayCount(UnitSet.Count);
      // v(Q0, 2026-08-14): the SECOND capped inbound site -- see the long note on
      // CalledFrom's cap above for why a marked unit is never truncated. Capped by
      // a DIFFERENT rule (DocDisplayCount's >15-total->10-shown, not
      // docs.max_callers), which is exactly why it needs its own exemption and its
      // own fixture: fixing one label and leaving the other converges routines and
      // leaves every shared TYPE drifting, which is the same bug wearing a
      // different label. `Calls:` shares DocDisplayCount and is deliberately NOT
      // exempted -- it is derived from this unit's OWN code, so every project that
      // compiles the unit computes the same set and there is nothing to reconcile.
      if AWholeInboundLists or UnitIsShared(AStore.GetFilePath(ASym.FileId)) then ShownU:= UnitSet.Count;
      SetLength(Result.UsedInUnits, ShownU);
      for var K:= 0 to ShownU - 1 do Result.UsedInUnits[K]:= UnitSet[K];
    finally
      UnitSet.Free;
    end;
  end;

  Inc(GBCallsUsedIn, BTick - TCi);
  Inc(GBCalls, BTick - TB0);
  TB0:= BTick;
  // Raises: 'raise <Ident>' exception class names in the body, deduped.
  // v(2026-08-16): the scan itself moved to MineRaises so the transitive
  // <exception cref> check in Doc.Drift can ask the same question of a CALLEE
  // without building that callee's whole fact set. One miner, not two.
  Result.Raises:= MineRaises(AStore, ASym);
  { Ask 1 of INBOX-report-exceptions-raised-and-handled: the same sites again,
    keeping the message. Two scans rather than one because the two consumers
    want different shapes -- see MineRaisesDetailed's remarks. }
  Result.RaisesDetailed:= MineRaisesDetailed(AStore, ASym);
  { Gap 3 of the same note: what the body HANDLES. Third scan of the same
    lines on the same comment state; rendered here, not in Regions, so the
    string every consumer sees was made under the SAME AHandles. }
  Result.Catches:= RenderCatches(MineHandlers(AStore, ASym), AHandles);

  { TRANSITIVE RAISES, WRITER ONLY (INBOX-exception-cref-transitive-raise, gap 2).

    doc-drift has ACCEPTED a cref justified by a one-hop callee since session
    47, but the writer only ever mined the routine's own body -- so `document`
    would never write the tag the checker was already willing to take. Two
    halves of one feature, disagreeing in silence because each half's guard
    only ever tested its own half.

    OFF unless asked, and the flag is not timidity. doc-drift runs Build for
    every declaration in a lint-all; this walk reads OTHER symbols' bodies, so
    doing it unconditionally would move a cross-file read onto ~1600
    declarations to serve the few that need it. The checker keeps its own lazy
    walk, which runs only when a cref failed to match the own body.

    The edge query is repeated here rather than shared with the Calls section
    above: Edges there is scoped inside that section's own `if`, and widening
    its scope to save one indexed lookup on a path that is not hot would be a
    worse trade than the lookup. }
  if AIncludeCalleeRaises then
  begin
    Result.CalleeRaises:= MineCalleeRaises(AStore, ASym,
                                           CallEdgesOnly(AStore.GetCallEdgesFromSymbol(ASym.Id)),
                                           True { the writer: a raise caught at the site is not ASym's });
    { Widen Raises to own UNION callee classes. Both emit loops and the repair
      reconciliation in Doc.Regions iterate Raises, so a class that only a
      callee raises has to be IN that set or no tag is emitted for it -- and,
      just as importantly, a class that is no longer raised anywhere must fall
      OUT of it, which is what reaps a stale via tag on the next run. }
    var Widen: TStringList:= TStringList.Create;
    try
      Widen.Sorted:= True;
      Widen.Duplicates:= dupIgnore;
      Widen.CaseSensitive:= False;
      for var Own in Result.Raises do Widen.Add(Own);
      for var CR in Result.CalleeRaises do Widen.Add(CR.ExcClass);
      Result.Raises:= Widen.ToStringArray;
    finally
      Widen.Free;
    end;
  end;

  // Deprecated: ground-truth 'deprecated' directive detection (see
  // DetectDeprecated's header comment for the source/probe rationale).
  var DepMsg: string;
  Result.Deprecated:= DetectDeprecated(AStore, ASym, DepMsg);
  Result.DeprecatedMsg:= DepMsg;

  // v(ADP1 T3): cheap fact group -- overrides / overridden-by / implements /
  // overload / virtual+abstract markers. GROUND-TRUTH via the SAME mapped
  // ancestry/descendant/sibling helpers already used elsewhere in this unit and
  // in PropTree (GetTransitiveAncestors, FindDescendantNames,
  // FindChildSymbolByName, FindAllChildSymbols) -- not reinvented. virtual/
  // abstract have no index signal at all, so they come from the bounded source
  // probe DetectMethodDirectives (see its header comment for the rationale and
  // the known StartLine-only bound).
  //
  Inc(GBRaises, BTick - TB0);
  TB0:= BTick;
  // CHEAP EARLY-OUT: only routine-like symbols with a parent (ASym.ParentId > 0)
  // can carry any of these facts -- a type, a field, a const, etc. has none, so
  // the whole block is skipped for every other kind/parentless symbol. Free
  // (unit-level) functions/procedures ARE included because they can be OVERLOADED
  // (the Overload k of n line below); the method-only facts (Overrides /
  // Implements / Overridden by / virtual+abstract) naturally resolve to EMPTY for
  // them -- a unit parent has no class ancestry/descendants and a free routine
  // carries no virtual/abstract directive -- so including them is correct, not
  // just harmless.
  if (ASym.Kind in [skMethod, skConstructor, skDestructor, skFunction, skProcedure]) and (ASym.ParentId > 0) then
  begin
    var ParentSym: TSymbol:= MemoSymbolById(AStore, ASym.ParentId); { 2.2 PERF22A: run-memoised }
    if ParentSym.Id > 0 then
    begin
      // Overrides / Implements: walk the parent's TRANSITIVE ancestor closure
      // (GetTransitiveAncestors -- BFS, nearest-first, resolved edges only).
      // A 'class' ancestor declaring the SAME method name -> Overrides (first/
      // nearest match wins, mirrors PropTree's ResolveInheritedType). An
      // 'interface' ancestor declaring the same member name -> Implements
      // (NAME-BASED ONLY: no signature-match helper exists in the index, so an
      // unrelated same-named method that happens to sit under an implemented
      // interface would also match here -- accepted as a documented heuristic
      // for this cheap fact group, not a verified interface-implementation
      // proof).
      var Ancestors: TArray<TTypeAncestor>:= MemoTransitiveAncestors(AStore, ParentSym.Id);
      for var Anc in Ancestors do
      begin
        if not (Anc.Resolved and (Anc.SymbolId > 0)) then Continue;
        if SameText(Anc.Kind, 'class') and (Result.Overrides = '') then
        begin
          var BaseMethod: TSymbol:= AStore.FindChildSymbolByName(Anc.SymbolId, ASym.Name);
          if (BaseMethod.Id > 0) and (BaseMethod.Kind in [skMethod, skConstructor, skDestructor]) then
            Result.Overrides:= BaseMethod.QualifiedName;
        end
        else if SameText(Anc.Kind, 'interface') and (Result.Implements = '') then
        begin
          var IfaceMember: TSymbol:= AStore.FindChildSymbolByName(Anc.SymbolId, ASym.Name);
          if IfaceMember.Id > 0 then
            Result.Implements:= IfaceMember.QualifiedName;
        end;
      end;

      // Overridden by: every TRANSITIVE DESCENDANT class of the parent
      // (FindDescendantNames -- distinct, sorted class NAMES only) that
      // redeclares the same method name. Each name is re-resolved to a symbol
      // via FindSymbolsByExactName, trying candidates in order and keeping the
      // FIRST one that actually owns a same-named method-like child -- guards
      // against an unrelated same-named class in a different unit shadowing the
      // real descendant. Capped at OVERRIDDENBY_CAP; OverriddenByTotal carries
      // the true distinct count (mirrors CalledFrom's cap discipline).
      if ParentSym.Kind = skClass then
      begin
        var DescNames: TArray<string>:= MemoDescendantNames(AStore, ParentSym.Name);
        var OB: TStringList:= TStringList.Create;
        try
          for var DName in DescNames do
          begin
            var Cands: TArray<TSymbol>:= MemoSymbolsByExactName(AStore, DName);
            for var Cand in Cands do
            begin
              if Cand.Kind <> skClass then Continue;
              var DescMethod: TSymbol:= AStore.FindChildSymbolByName(Cand.Id, ASym.Name);
              if (DescMethod.Id > 0) and (DescMethod.Kind in [skMethod, skConstructor, skDestructor]) then
              begin
                OB.Add(DescMethod.QualifiedName);
                Break; // first candidate that owns the method wins; stop scanning this name
              end;
            end;
          end;
          Result.OverriddenByTotal:= OB.Count;
          var ShownOB: Integer:= OB.Count;
          if ShownOB > OVERRIDDENBY_CAP then ShownOB:= OVERRIDDENBY_CAP;
          SetLength(Result.OverriddenBy, ShownOB);
          for var K:= 0 to ShownOB - 1 do Result.OverriddenBy[K]:= OB[K];
        finally
          OB.Free;
        end;
      end;
    end;

    // Overload k of n: siblings under the SAME parent (FindAllChildSymbols --
    // the same helper SeeAlso's sibling walk above already uses) sharing
    // ASym's Name, in the query's start_line order. ASym's own 1-based
    // position within that same-named subset is its ordinal; the subset size
    // is the count. A lone (non-overloaded) method yields Count <= 1 (never
    // rendered -- RenderFactsBlock requires > 1).
    var Siblings: TArray<TSymbol>:= MemoAllChildSymbols(AStore, ASym.ParentId);
    var SameName: TList<TSymbol>:= TList<TSymbol>.Create;
    try
      for var Sib in Siblings do
        // Include free (unit-level) functions/procedures, not just methods:
        // FindAllChildSymbols(ParentId) already scopes to the right container
        // (a class for methods, the unit symbol for free routines), so an
        // overloaded free function -- e.g. two `Combine`s at unit scope -- gets
        // its "Overload k of n" line too.
        // 1.70.1 DOCFIX: a signature-less `external` completion clause is its declaration's own body, not an
        // overload -- neither it nor its declaration is numbered (IsExternalCompletionClause).
        if (Sib.Kind in [skMethod, skConstructor, skDestructor, skFunction, skProcedure]) and SameText(Sib.Name, ASym.Name)
           and not IsExternalCompletionClause(Sib) then
          SameName.Add(Sib);
      if (SameName.Count > 1) and not IsExternalCompletionClause(ASym) then
      begin
        Result.OverloadCount:= SameName.Count;
        for var OI:= 0 to SameName.Count - 1 do
          if SameName[OI].Id = ASym.Id then
          begin
            Result.OverloadOrdinal:= OI + 1;
            Break;
          end;
      end;
    finally
      SameName.Free;
    end;

    // virtual / abstract / override directive markers (source probe). IsVirtual
    // is suppressed when AOverride is also present -- an override is already
    // (implicitly) virtual, and Overrides is the more informative line, so the
    // two are never both rendered for the same decl (per the task's design
    // decision).
    var DVirtual, DAbstract, DOverride, DCtor: Boolean;
    DetectMethodDirectives(AStore, ASym, DVirtual, DAbstract, DOverride, DCtor);
    Result.IsAbstract   := DAbstract;
    Result.IsVirtual    := DVirtual and not DOverride;
    Result.IsConstructor:= DCtor;
  end;
  Inc(GBAncestry, BTick - TB0);
  TB0:= BTick;

  // SeeAlso (opt-in): related-symbol crefs for the <seealso> doc-source. Only
  // computed when AIncludeSeeAlso (the --seealso flag) -- otherwise SeeAlso stays
  // empty and RenderFactsBlock emits nothing, so the default (no --seealso) facts
  // block is byte-for-byte what it was before this doc-source existed.
  //
  // "Related" = RESOLVED outgoing callees UNION sibling members of the same parent
  // type. GROUND-TRUTH: every entry is a REAL indexed qualified name --
  //   1. Resolved callees: GetCallEdgesFromSymbol -> each edge's target
  //      QualifiedName. This is the call_edges truth (D5), so it is NEVER a
  //      '?'-tagged/unverified guess and NEVER a bare body-scan name -- an
  //      UNRESOLVED site (TargetSymbolId <= 0) is simply skipped, so no unverified
  //      name can leak in. (Result.Calls deliberately mixes in body-scan bare
  //      names for the human 'Calls:' line; SeeAlso must not, hence we re-read the
  //      edges here rather than reuse Result.Calls.)
  //   2. Siblings: FindAllChildSymbols(ASym.ParentId) -- other members of the same
  //      parent type -- EXCLUDING ASym itself (by Id). Each contributes its own
  //      QualifiedName. ParentId <= 0 (a unit-level routine, no parent) yields no
  //      siblings; that is fine, the callees still stand.
  // DEDUPE + SORT + CAP: fold into a Sorted/CaseInsensitive/dupIgnore TStringList
  // (deterministic order regardless of edge/sibling encounter order), then take
  // the first SEEALSO_CAP entries. Qualified names carry no line numbers, so a
  // re-run after reindex reproduces the identical list (idempotent).
  if AIncludeSeeAlso then
  begin
    // TWO SETS, NOT ONE, AND CALLEES WIN THE CAP.
    //
    // These were a single sorted set, which meant the cap was decided
    // ALPHABETICALLY across both categories -- and siblings outnumber callees,
    // so on a class with many members the genuinely useful entries (what this
    // routine actually calls) were crowded out by whichever member names happen
    // to sort first. Both defects were invisible while <seealso> was opt-in;
    // turning it on by default is what surfaced them.
    var CalleeSet : TStringList:= TStringList.Create;
    var SiblingSet: TStringList:= TStringList.Create;
    try
      for var L in [CalleeSet, SiblingSet] do
      begin
        L.Sorted:= True;
        L.Duplicates:= dupIgnore;
        L.CaseSensitive:= False;
      end;

      // 1. Resolved callees (qualified, ground-truth via call_edges).
      Inc(GCSeeDecl);
      var TS0: Int64:= BTick;
      var SeeEdges: TArray<TCallEdge>:= CallEdgesOnly(AStore.GetCallEdgesFromSymbol(ASym.Id));
      for var SE in SeeEdges do
        if (SE.TargetSymbolId > 0) and (SE.TargetSymbolId <> ASym.Id) then
        begin
          Inc(GCSeeCalleeRows);
          GSeeTargetSeen.AddOrSetValue(StoreKey(AStore, SE.TargetSymbolId), True);
          var CalleeQName: string:= AStore.GetSymbolById(SE.TargetSymbolId).QualifiedName;
          if CalleeQName <> '' then CalleeSet.Add(CalleeQName);
        end;
      Inc(GBSeeCallees, BTick - TS0);

      // 2. Sibling members of the same parent TYPE (excluding ASym itself).
      //
      // "Type" is now enforced rather than assumed. The previous comment here
      // read "ParentId <= 0 (a unit-level routine, no parent) yields no
      // siblings" -- that premise is FALSE: a unit-level routine's parent is the
      // UNIT symbol, so this harvested every other routine in the file and
      // called them related. On this repo's own fixture that produced five
      // alphabetically-first unit-mates with no relationship to the documented
      // routine whatsoever.
      //
      // A class's other methods ARE a defensible "see also"; a unit's other
      // routines are just a file listing.
      if ASym.ParentId > 0 then
      begin
        GSeeParentSeen.AddOrSetValue(StoreKey(AStore, ASym.ParentId), True);
        TS0:= BTick;
        { ROUTINE siblings only. A class's children include its FIELDS, and the
          first run with <seealso> on by default emitted
          `<seealso cref="...FEnabled"/>` and `...FExcludeAncestors` -- a
          cross-reference to a private field is not somewhere a reader can
          usefully be sent, and because the list is capped those entries
          displaced real ones. "See also" means another CALLABLE.

          That filter, and the parent's own kind test, now live inside
          MemoSiblingRoutines: they depend only on the PARENT, so they were being
          recomputed once per member of the same class. What remains here is what
          genuinely varies per declaration -- excluding the symbol itself, and
          not repeating something already listed as a callee. }
        var Siblings: TArray<TSeeSibling>:= MemoSiblingRoutines(AStore, ASym.ParentId);
        Inc(GCSeeSibIter, Length(Siblings)); { rows ITERATED -- memo hits included }
        for var Sib in Siblings do
          if (Sib.Id <> ASym.Id) and (CalleeSet.IndexOf(Sib.QualifiedName) < 0) then
            SiblingSet.Add(Sib.QualifiedName);
        Inc(GBSeeSibs, BTick - TS0);
      end;

      // Callees first, then siblings; each category sorted, so the whole list is
      // still deterministic and therefore still idempotent across re-runs.
      var Merged: TArray<string>:= nil;
      for var LItem in CalleeSet do Merged:= Merged + [LItem];
      for var LItem in SiblingSet do Merged:= Merged + [LItem];
      var ShownS: Integer:= Min(Length(Merged), SEEALSO_CAP);
      SetLength(Result.SeeAlso, ShownS);
      for var S:= 0 to ShownS - 1 do Result.SeeAlso[S]:= Merged[S];
    finally
      SiblingSet.Free;
      CalleeSet .Free;
    end;
  end;
  Inc(GBSeeAlso, BTick - TB0);
  TB0:= BTick;

  // Since (opt-in): git commit date of the declaration line. Computed ONLY when
  // AIncludeSince (the --since flag) -- so a batch run WITHOUT --since never
  // spawns git per decl (TGitSince.FirstCommitDate is the only git subprocess and
  // it is behind this guard). GROUND-TRUTH: TGitSince returns 'YYYY-MM-DD' only on
  // a confident git attribution and '' in every failure mode (no git, untracked,
  // non-zero exit, unparseable, exception), so Result.Since is either a real
  // commit date or '' -- never a guessed/stale date. Set only when non-empty, so
  // RenderFactsBlock emits a <since> line only for a real date. ABaseDir is the
  // repo root (TDocBatchOptions.BaseDir); '' -> the file's own directory.
  if AIncludeSince then
  begin
    var SinceDate: string:= TGitSince.FirstCommitDate(
      ABaseDir, AStore.GetFilePath(ASym.FileId), ASym.StartLine);
    if SinceDate <> '' then Result.Since:= SinceDate;
  end;
  Inc(GBSince, BTick - TB0);
  TB0:= BTick;

  // v(ADP2 T3): Complexity fact -- the RAW index-time symbol_facts values,
  // read back verbatim (no threshold applied here: RenderFactsBlock gates the
  // 'Complexity:' line on docs.complexity_min at RENDER time -- see
  // TDocFacts.Cyclomatic's field comment for why). Unconditional, like
  // Deprecated above: a symbol with no symbol_facts row (a non-routine kind,
  // or an index built before Phase 2) reads back Present=False with both
  // fields already zeroed by Default(TSymbolFacts) -- exactly the "no fact"
  // state, never fabricated.
  var SFacts: TSymbolFacts:= AStore.GetSymbolFacts(ASym.Id);
  Result.Cyclomatic:= SFacts.Cyclomatic;
  Result.BodyLoc   := SFacts.BodyLoc;
  // v(ADP2 T4): Reads/Writes fields -- same raw-passthrough contract as
  // Cyclomatic/BodyLoc above (already capped/formatted at analysis time).
  Result.ReadsFields := SFacts.ReadsFields;
  Result.WritesFields:= SFacts.WritesFields;
  // v(ADP3 T11): var/out parameter writes -- same raw-passthrough contract
  // again (capped and formatted at analysis time by AnalyzeMutatesParams).
  Result.MutatesParams:= SFacts.MutatesParams;
  // 1.56 B5: must-write facts -- raw passthrough, never re-derived here.
  Result.MustWrites:= SFacts.MustWrites;
  // Purity v2: the stored verdict, same passthrough contract. SFacts.EffectFree
  // is -1 when the row is absent or the column is NULL (GetSymbolFacts maps
  // both), so a pre-purity index renders no effect line at all rather than
  // claiming "not proven" about a routine nothing ever judged.
  Result.EffectFree   := SFacts.EffectFree;
  Result.EffectSummary:= SFacts.EffectSummary;
  Result.EffectWitness:= SFacts.EffectWitness;
  { v22: straight from the indexed symbol, no probe. On a pre-v22 index this is
    '' for every routine, so the Directives line simply does not render until
    that index is re-parsed -- the same degradation every other v-column has. }
  Result.Directives:= ASym.Directives;
  // v(ADP3 T12): UI affinity -- same raw-passthrough contract.
  Result.UiAffinity:= SFacts.UiAffinity;
  // v(ADP3 T13): external surfaces + transaction verbs -- same contract.
  Result.Touches:= SFacts.Touches;
  // v(ADP2 T6): DFM event-wiring -- same raw-passthrough contract as
  // Cyclomatic/BodyLoc/ReadsFields/WritesFields above (already the final
  // display string, computed at index time by DRagLint.Doc.SymbolFacts.
  // TSymbolFactsAnalyzer.Analyze/AnalyzeDfmEvent -- see TDocFacts.DfmEvent's
  // own field comment).
  Result.DfmEvent:= SFacts.DfmEvent;
  // v(ADP2 T7): SQL tables touched -- same raw-passthrough contract as
  // Cyclomatic/BodyLoc/ReadsFields/WritesFields/DfmEvent above (already the
  // final display CSVs, computed at index time by DRagLint.Doc.SymbolFacts.
  // TSymbolFactsAnalyzer.Analyze/AnalyzeSqlTables).
  // 2.1 N29: the index stores every table now; the doc line keeps the cap of 8.
  Result.SqlReads := SqlTablesDisplay(SFacts.SqlReads);
  Result.SqlWrites:= SqlTablesDisplay(SFacts.SqlWrites);
  // v(ADP2 T8): returned-object ownership -- same raw-passthrough contract
  // as Cyclomatic/BodyLoc/ReadsFields/WritesFields/DfmEvent/SqlReads/
  // SqlWrites above (already the final stored word, computed at index time
  // by DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze/
  // AnalyzeReturnsOwner).
  Result.ReturnsOwner:= SFacts.ReturnsOwner;
  // 152b O7 (was 150 X2 ReturnsValueTypeNow): the index stores 'borrowed' /
  // 'self' unless the return type is CERTAINLY a value type without asking another
  // file (Doc.SymbolFacts.IsDefiniteValueTypeName); the reference-type gate runs
  // HERE, against the complete store (AFileId 0 = any file), so a non-T/I class
  // from another unit is shown, a record / enum / HWND-like alias is not, and the
  // answer cannot depend on index order. 'new' needs no gate (T.Create is
  // object-certain).
  if ((Result.ReturnsOwner = 'borrowed') or (Result.ReturnsOwner = 'self'))
     and not IsReferenceTypeName(AStore, Result.ReturnType, 0) then
    Result.ReturnsOwner:= '';
  Inc(GBSymFacts, BTick - TB0);

  // The tests that reach the routine: a walk up the resolved calls, '' for any other kind.
  TB0:= BTick;
  Result.CoveredBy:= ComputeCoveredBy(AStore, ASym);
  Inc(GBCoveredBy, BTick - TB0);

  // v(ADP3 T14): DI/ORM wiring -- the SECOND controller override, for the same
  // class of reason as CoveredBy above (the data is not in place when the facts
  // loop runs). A pure join over di_bindings/orm_links/fb_relations/fb_columns;
  // symbol_facts.wiring stays unwritten/reserved. See ComputeWiring's header.
  TB0:= BTick;
  Result.Wiring:= ComputeWiring(AStore, ASym);
  Inc(GBWiring, BTick - TB0);
  Inc(GBTotal, BTick - TBAll);
end;

function FormatHoverCalledFromLine(const AFacts: TDocFacts; const ADocText: string): string;
{ The doc block's JoinRefs (Doc.Regions RenderFactsBlock) minus EscXml: same entry text, same
  mixed-only ' ?' marker, same sort AFTER the cap, same suffix. A plain-text twin because that one
  is a nested routine emitting XML, and the hover surfaces render markdown literally. }
const
  CALLED_FROM_LABEL = 'Called from:';
begin
  Result:= '';
  if (Length(AFacts.CalledFrom) = 0) or (not CanBeCallTarget(AFacts.SymbolKind)) or
     (Length(AFacts.UsedIn) > 0) or ADocText.Contains(CALLED_FROM_LABEL) then Exit;
  var AnyCertain: Boolean:= False;
  var AnyUncertain: Boolean:= False;
  for var R: TDocFactRef in AFacts.CalledFrom do
    if (R.Confidence = '') or SameText(R.Confidence, 'certain') then AnyCertain:= True
    else AnyUncertain:= True;
  var Rendered: TArray<string>;
  SetLength(Rendered, Length(AFacts.CalledFrom));
  for var I:= 0 to High(AFacts.CalledFrom) do
  begin
    var R: TDocFactRef:= AFacts.CalledFrom[I];
    Rendered[I]:= R.Display + ' (' + R.Location + ')';
    if AnyCertain and AnyUncertain and not ((R.Confidence = '') or SameText(R.Confidence, 'certain')) then
      Rendered[I]:= Rendered[I] + ' ?';
  end;
  TArray.Sort<string>(Rendered, TComparer<string>.Construct(
    function(const X, Y: string): Integer
    begin
      Result:= TSharedFacts.CompareInboundEntries(X, Y);
    end));
  Result:= CALLED_FROM_LABEL + ' ' + string.Join(', ', Rendered);
  if AFacts.CalledFromTotal > Length(AFacts.CalledFrom) then
    Result:= Result + Format(' (+%d more)', [AFacts.CalledFromTotal - Length(AFacts.CalledFrom)]);
end;

initialization
  GOverloadMemo:= TDictionary<string, string>.Create;
  GSeeTargetSeen:= TDictionary<string, Boolean>.Create;
  GSeeParentSeen:= TDictionary<string, Boolean>.Create;
  GSiblingMemo  := TDictionary<string, TArray<TSeeSibling>>.Create;
  GRoutineNameCounts:= TObjectDictionary<string, TDictionary<string, Integer>>.Create([doOwnsValues]);
  GScopeMemberMemo  := TDictionary<string, TSymbol>.Create;
  GForeignKnownMemo := TDictionary<string, Boolean>.Create;
  GMemoStores       := TObjectList<TDocMemoStore>.Create(True);
  GSrcFilesRead     := TStringList.Create;
  GSrcFilesRead.Sorted       := True;
  GSrcFilesRead.Duplicates   := dupIgnore;
  GSrcFilesRead.CaseSensitive:= False;

finalization
  GMemoStores.Free;
  GSrcFilesRead.Free;
  GSiblingMemo  .Free;
  GRoutineNameCounts.Free;
  GScopeMemberMemo  .Free;
  GForeignKnownMemo .Free;
  GSeeParentSeen.Free;
  GSeeTargetSeen.Free;
  GOverloadMemo.Free;

end.
