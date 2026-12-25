unit DRagLint.Doc.SymbolFacts;  // dl:ok unit-too-large@d456 -- REVIEWED 2026-11-22 SLZ-S07: unit-too-large measured 4116 lines (limit 2000), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)

// v(ADP3 T11-T14): FOUR MORE ANALYSES, and one rule that governs all of them.
//
//   Mutates      (T11, column mutates_params) -- the var/out PARAMETERS a
//                routine writes through. Closes the Phase-2 T4 gap, which
//                resolved against the owning class's FIELDS only, so a free
//                procedure that existed solely to fill an `out` parameter said
//                nothing at all. Parameter MODES come from TRoutineVarTable,
//                the one place that already parses var/out/const off a declArg.
//   UI affinity  (T12, column ui_affinity) -- identifiers whose declared type
//                is, or descends from, a curated VCL/DevExpress base type, plus
//                the curated globals Application/Screen.
//   Touches      (T13, column touches) -- external surfaces (file system /
//                registry / network) and transaction verbs, as CATEGORIES, not
//                call sites; the call site is already in 'Calls:'.
//   Wiring       (T14, column wiring, RESERVED) -- DI registrations and
//                dataset->relation links. A pure JOIN over already-indexed
//                tables, no AST at all, and computed at RENDER time like
//                ComputeCoveredBy -- see ComputeWiring's own header for why an
//                index-time value could only ever be empty or wrong.
//
// THE CURATED LISTS (UI_BASE_TYPES / UI_GLOBALS for T12, the TOUCH_* family for
// T13) ARE ENGINE KNOWLEDGE, NOT USER CONFIGURATION. They live here, beside the
// analysis that consumes them, and never in the manifest. The property that
// makes that safe is asymmetric and is the reason these facts are stated as
// POSITIVE FINDINGS ONLY: a STALE LIST UNDER-REPORTS -- the fact is simply
// omitted -- IT NEVER EMITS A FALSE CLAIM. Growing a list later is therefore
// always safe and never breaking. The corollary is binding on every consumer:
// an empty ui_affinity means "no UI touch was DETECTED", never "this routine is
// thread-safe", and nothing may render it as the latter.
//
// The T13 lists are additionally split BY MATCH SHAPE, not just by category
// (type receiver / bare intrinsic with arguments / dot member), because Reset
// and Commit are among the commonest method names in any Delphi codebase and a
// bare name match would manufacture a false claim on both. See the const block.
//
// Auto-Document Phase 2, Task 1: the analysis-facts layer. TSymbolFacts
// itself lives in DRagLint.Core.Model (so ISymbolStore.Get/PutSymbolFacts can
// reference it without a circular interface-uses -- see Core.Interfaces).
// This unit holds the record<->DB-column serialize helpers for symbol_facts'
// CSV TEXT columns (reads_fields, writes_fields, sql_reads, sql_writes,
// covered_by); Storage.SQLite stores/reads those columns verbatim as plain
// text, and callers (T2's analyzer, later renderers) use these helpers to
// move between a TArray<string> and that stored CSV form.
//
// Task 2 adds TSymbolFactsAnalyzer, the index-time entry point that produces
// one TSymbolFacts row per routine symbol. Its Analyze signature is final as
// of Task 2 -- Tasks 3-8 each fill in one group of fields inside the SAME
// function body (Cyclomatic/BodyLoc, ReadsFields/WritesFields, ReturnsOwner,
// DfmEvent, SqlReads/SqlWrites, CoveredBy respectively) without ever changing
// the signature, so the indexer's call site (DRagLint.Core.Indexer.IndexFile)
// is written once, here, and never touched again. This unit intentionally
// does NOT uses DRagLint.Core.Indexer: the Indexer uses THIS unit, so a
// back-reference would be a circular unit dependency.
//
// TASK 5 OVERRIDE (CoveredBy): unlike every other fact group listed above,
// CoveredBy is NOT filled by Analyze/the indexer -- Analyze never touches
// Result.CoveredBy, so symbol_facts.covered_by stays RESERVED/UNWRITTEN
// ('' as read back from storage, always). Covered-by is a REVERSE edge (a
// TEST calls the target), so index-time population would be ORDER-DEPENDENT/
// non-deterministic: if Foo.pas is indexed before FooTests.pas (the usual
// alphabetical order), the test->code call edge is not yet in call_edges
// when Foo's row is written, so CoveredBy comes out empty; index the other
// order and it is populated -- a real determinism violation the design's
// "same DB -> same facts" mandate cannot tolerate. Instead ComputeCoveredBy
// (below) computes it LAZILY at doc/hover RENDER time, exactly how Phase 1's
// 'Called from:' fact already works (DRagLint.Doc.Facts.TDocFactsBuilder.
// Build calls it directly, not through symbol_facts), which is always
// correct because it queries the full CURRENT call graph.
//
// IMPLEMENTATION NOTE -- NOT DRagLint.Report.RCallTree: the design brief
// suggested reusing TRCallTree's BuildReverseCallTree for the bounded reverse
// closure, but that walks ONLY AStore.FindResolvedCallers (certain call_edges
// rows). EMPIRICALLY CONFIRMED (a live RED/GREEN cycle against this Task's
// own fixtures) that this is NOT sufficient: DRagLint.Index.CallResolver's
// TCallResolver.TypeReceiver types every BARE (non-dotted) call site to the
// CALLING routine's OWN enclosing class/unit (kind 1: 'bare M / Self.M ->
// the enclosing routine's owning class') -- it never considers a target in a
// DIFFERENT unit. A DUnitX '[Test]'-style method calling a free-function (or
// another class's method) under test is exactly this bare-call shape, so
// that call NEVER gets a call_edges row, resolved or not -- it only ever
// surfaces via the NAME-based FindUnresolvedNameCallers bucket. A reverse
// walk built purely on FindResolvedCallers would therefore see the target's
// SAME-UNIT/SAME-CLASS callers only and silently miss essentially every real
// test caller. ComputeCoveredBy instead hand-rolls a bounded BFS that unions
// FindResolvedCallers + FindUnresolvedNameCallers at EVERY hop -- the exact
// two-bucket union DRagLint.Doc.Facts' own 'Called from:' gather already
// uses for the SAME reason -- per the task brief's own documented fallback
// ("if TRCallTree doesn't expose a bounded reverse walk cleanly, fall back
// to direct callers ... plus one or two manual reverse hops").
//
// Task 4 (ADP2) implements the ReadsFields/WritesFields group: a focused,
// single-pass AST walk (WalkFieldRW, implementation section) over the
// routine's OWN body -- deliberately NOT the shared TDataFlowSolver/
// IDataFlowAnalysis lattice machinery (DRagLint.Analysis.DataFlow/
// .Flow.Lattices) that Cyclomatic's neighboring CFG walk might suggest:
// field read/write is a bounded classification, not a fixpoint dataflow
// property. It DOES reuse DRagLint.Analysis.Flow.Lattices' TRoutineVarTable,
// purely to know which bare names are the routine's OWN locals/params/Result
// (so a same-named one SHADOWS an owning-class field, never misclassified as
// a read/write of it). See AnalyzeReadsWrites' header comment for the full
// field-set + classification ruleset (bare ':=' lhs / Inc-Dec first-arg =
// write; every other occurrence = read), and JoinCappedDisplay for the
// storage format -- already display-ready (', '-joined, capped at 8, a
// ' (+N more)' suffix when truncated), since these two columns have no
// companion *Total field to defer the cap decision to render time.
//
// Task 6 (ADP2) implements the DfmEvent group: which control/event a
// published method is wired to as a handler (e.g. 'Button1.OnClick'),
// mined from the .pas file's OWN paired .dfm sibling (ChangeFileExt(
// AFilePath, '.dfm')). Unlike ReturnsOwner/SqlReads/SqlWrites (still
// unimplemented placeholders as of this task) and UNLIKE Task 5's CoveredBy
// override above, DfmEvent IS filled by Analyze/stored in symbol_facts --
// the .dfm is a deterministic, same-file-pair sibling (no reverse-edge
// ordering problem the way a test->target call is), so index-time
// computation is safe and matches Cyclomatic/ReadsFields/WritesFields'
// discipline exactly (see the TASK 5 OVERRIDE comment above for the
// contrast). The existing 'event-binding' Reference DRagLint.Parser.DFM's
// WalkProperty already emits (consumed by DRagLint.Wiring's
// FindEventHandlersForForm) carries ONLY the handler's bare name -- it
// cannot answer "which object/property is THIS handler wired to" -- so this
// task adds a second, focused extractor (DRagLint.Parser.DFM.
// ExtractDfmEventBindings) that reuses the SAME WalkObject/WalkProperty tree
// walk but also threads the enclosing object's own name down to the
// property scan, yielding the full (ObjectName, EventProp, HandlerName)
// triple. See TSymbolFactsScope.LoadDfm's header comment (implementation section) for
// the per-.dfm memoization (mirrors TAstParseCache's per-file memoization,
// but deliberately a SINGLE-entry cache, not a growing dictionary -- see
// its own comment for why that is both sufficient and safe) and
// AnalyzeDfmEvent for how a routine's own Name is looked up against it.
//
// Task 7 (ADP2) implements the SqlReads/SqlWrites group: for a routine that
// builds a SQL statement via string literals (a common FireDAC/BDE pattern),
// which tables it READS (FROM/JOIN) vs. WRITES (INSERT INTO/UPDATE/DELETE
// FROM), mined purely from those literals. CONTROLLER CORRECTION to the
// original task brief: DRagLint.Parser.Sql is NOT reused here -- it is
// TFirebirdSqlParser, a DDL parser for *.sql SCHEMA-MIGRATION files (CREATE
// TABLE/PROCEDURE/TRIGGER/...); its own header comment states plainly that a
// trigger/procedure BODY is never parsed for INSERT/UPDATE/SELECT references
// in this repo's current version, so it has nothing a .pas routine's DML
// string could reuse. This task instead adds a small, NET-NEW, deliberately-
// NOT-a-SQL-parser extractor, entirely local to this unit: WalkSqlLiterals
// walks the SAME matched defProc/body node Cyclomatic/AnalyzeReadsWrites
// already found (no 2nd AST scan), finding each maximal string-literal
// CONCATENATION RUN exactly once; CollectConcatRun best-effort folds a run of
// adjacent '...' + '...' literals into one string, marking the WHOLE run
// DYNAMIC (dropped, never guessed at) the moment any operand is not itself a
// literal/'+'/parens; ClassifySqlText keeps only a run whose trimmed text
// starts with SELECT/INSERT/UPDATE/DELETE/WITH; ExtractSqlTables then runs a
// small, bounded, keyword-anchored scan for exactly the four clause shapes
// the task brief specifies (see its own header comment) -- deliberately NOT
// a SQL grammar: a subquery, a derived table, or a WITH's own CTE body
// contribute nothing, ever (absence over a wrong table). See
// AnalyzeSqlTables' header comment (this unit's implementation section, just
// above TSymbolFactsAnalyzer.Analyze) for the full pipeline and how the
// final CSVs are capped/deduped/sorted.
//
// Task 8 (ADP2) implements the ReturnsOwner group: does a function return a
// freshly-constructed object the caller must free ('new'), a borrowed
// reference ('borrowed'), or Self ('self') -- '' (never guessed) whenever
// there is ANY doubt. THE GOVERNING PRINCIPLE (per the task brief, the
// highest-stakes fact this phase adds): ABSENCE OVER A WRONG VERDICT -- a
// wrong 'new' tells a reader to Free the result; if it was actually
// borrowed, that is a double-free / freeing-what-you-do-not-own, a crash.
// So AnalyzeReturnsOwner (this unit's implementation section, just above
// TSymbolFactsAnalyzer.Analyze) emits a verdict ONLY when EVERY 'Result :='
// / 'Exit(<rhs>)' return site in the routine's OWN body -- collected by
// WalkReturnsOwnerSites, a single-pass walk over the SAME matched Proc/Body
// node Cyclomatic/AnalyzeReadsWrites/AnalyzeSqlTables already found, no 2nd
// AST scan -- unanimously classifies (ClassifyReturnSite) into the SAME one
// of {new, borrowed, self}; a single 'unknown' site (a call to another
// function, a local var, an index/deref expression, a with-block var, a
// ternary, ...) or ANY mix of categories omits the fact entirely, and so
// does a body that disposes of Result anywhere (Result.Free/DisposeOf/
// FreeAndNil(Result), detected by reusing DRagLint.Analysis.Flow.Lattices'
// DetectFreedVar -- the SAME '.Free'/'.DisposeOf'/'FreeAndNil' shape-matcher
// the double-free lattice (TFreedState) already relies on). 'new' is
// detected via that SAME unit's ExprIsConstructor (a 'T.Create'/'T.Create()'
// member-access call, reused as-is from the object-leak escape analysis
// (TEscape) this codebase already ships -- NOT reinvented here; it already
// handles BOTH the paren-less and parenthesized constructor-call shapes).
// 'borrowed' is a bare identifier resolving to a routine PARAMETER (any
// mode) or an OWN-CLASS field (the SAME FindAllChildSymbols(ASym.ParentId)
// field-name resolver AnalyzeReadsWrites, above, already builds) -- a LOCAL
// variable of the same name is explicitly NOT borrowed (Pascal scoping
// shadows the field, and the task brief names a local var as an 'unknown'
// example directly). 'self' is a bare 'Self' or 'Self as <Type>'. A
// 'borrowed'/'self' verdict is ADDITIONALLY gated (IsReferenceTypeName) on
// the function's OWN return type actually being a reference (class/
// interface) type -- else 'function Count: Integer; begin Result := FCount;
// end;' would nonsensically render 'borrowed' for a plain Integer; 'new'
// needs no such gate ('T.Create' already guarantees an object).
//
// GATE (function-shaped only): unlike every fact group above, this one is
// Kind-SENSITIVE (a procedure has nothing to return) -- but ASym.Kind ALONE
// cannot tell a function-method from a procedure-method: a CLASS method
// always carries Kind=skMethod regardless of the function/procedure keyword
// (confirmed by DRagLint.Doc.Document's own "class functions carry kind
// skMethod, not skFunction" comment, and by DRagLint.Parser.Delphi13.
// WalkDeclProc's unconditional 'if AAsMethod then Kind:= skMethod') -- so a
// literal 'ASym.Kind = skFunction' gate (the task brief's own literal
// wording) would silently exclude EVERY function declared as a class
// method, i.e. almost every real-world case, including this task's own
// fixture. AnalyzeReturnsOwner instead mirrors TDocFactsBuilder.Build's OWN
// Kind-agnostic approach: parse the return type straight from
// ASym.Signature (ParseReturnType, duplicated locally in this unit's
// implementation section -- Doc.Facts already `uses` THIS unit for
// ComputeCoveredBy, so the reverse direction would be a real circular unit
// dependency, the SAME reason FieldNodeStr/LastSegment above are duplicated
// rather than shared) -- '' for a procedure (whether Kind=skProcedure or a
// procedure declared as a method, Kind=skMethod) or a constructor/destructor
// (neither ever carries a ': Type' suffix in its signature), so the
// Kind-agnostic empty-check alone already excludes every non-function
// routine correctly; ASym.Kind in [skFunction, skMethod] is still checked
// FIRST as a cheap defensive pre-filter.
//
// FIX WAVE (Phase 2 T8 review, both EMPIRICALLY reproduced against the built
// exe): two gaps in the classification ruleset above, both tightening in the
// SAME safe direction this fact's own governing principle already demands
// (absence over a wrong verdict) -- neither touches the unanimity/site-
// collection machinery, only two of the per-site/per-type CLASSIFICATION
// checks:
//   Fix 1 -- 'new' no longer accepts ExprIsConstructor's verdict blindly.
//     ExprIsConstructor (DRagLint.Analysis.Flow.Lattices) matches PURELY on
//     the member-access text 'create', never the RECEIVER it is called ON,
//     so a plain instance method merely NAMED Create (e.g. a pool object's
//     own non-allocating 'function Create: TWidget' that just returns a
//     shared field) used to read back as 'new' from any caller doing
//     'Result := APool.Create;'. ClassifyReturnSite now additionally
//     requires the call's own receiver (ConstructorReceiverNode, below) to
//     pass ConstructorReceiverIsTypeName -- confidently a bare/qualified
//     TYPE reference, never a var/param/field/Self the routine already
//     holds an instance of -- see that function's own header comment for
//     the full rule and its accepted recall-narrowing tradeoff.
//   Fix 2 -- IsReferenceTypeName's tier-1 store-resolved loop now rejects a
//     resolved skRecord/skEnum OUTRIGHT (Exit(False)) instead of silently
//     falling through to the tier-2 T/I-prefix heuristic, which would
//     otherwise wrongly accept an indexed value-type record/enum whose name
//     happens to start with 'T'/'I' (e.g. 'TMyRec = record ... end;') as a
//     reference type, letting a record-returning getter render a nonsense
//     'borrowed'/'self' line.

interface

uses
  System.Generics.Collections       { ADP2 T4: TDictionary/TList for the field-name set + ordered read/write lists; v23: TList<string> in JoinCappedDisplay's signature }
  , System.SysUtils                 { taint T1: TBytes in TSymbolFactsAst }
  , TreeSitter                       { taint T1: TTSNode in TSymbolFactsAst }
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>ADP2 T4: display cap for the Reads:/Writes: fields fact -- 8 names
  /// shown, then a ' (+N more)' suffix (the Phase 1 cap convention
  /// DRagLint.Doc.Regions' MoreSuffix already uses for Calls/CalledFrom/etc.).
  /// Unlike those fields, ReadsFields/WritesFields have no companion *Total
  /// column (see TSymbolFacts, DRagLint.Core.Model), so the cap decision is
  /// made ONCE at analysis time and the resulting string is stored -- and later
  /// rendered -- verbatim. v23: public so TIndexer.ApplyInheritedFieldFacts
  /// re-joins with the SAME cap.</summary>
  FIELD_RW_CAP = 8;

/// <summary>Joins up to ACap entries of AItems with ', ', appending the Phase 1
/// ' (+N more)' suffix when AItems holds more than ACap. This IS the final,
/// display-ready string stored verbatim in symbol_facts.reads_fields /
/// writes_fields (and the other capped display columns).</summary>
/// <param name="AItems">The names in display order; nil is treated as empty.</param>
/// <param name="ACap">Maximum names shown before the suffix.</param>
/// <returns>The joined string; '' for an empty or nil AItems.</returns>
/// <remarks>
/// Pure string joining, no escaping. v23: promoted to the interface so
/// TIndexer.ApplyInheritedFieldFacts re-joins with the same rule.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.Merge (DRagLint.Core.Indexer.pas), DRagLint.Doc.SymbolFacts.AnalyzeMutatesParams (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.AnalyzeReadsWrites (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.AnalyzeSqlTables (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.CompleteSymbolFacts (DRagLint.Doc.SymbolFacts.pas) (+1 more)</para>
/// <para>Calls: System.Generics.Collections.TList.GetItem, System.SysUtils.Format/2</para>
/// <para>Pure</para>
/// <seealso cref="System.Generics.Collections.TList.GetItem"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JoinCappedDisplay(AItems: TList<string>; ACap: Integer): string;

/// <summary>Joins AItems into the CSV text form stored in one of
/// symbol_facts' TEXT columns (ReadsFields, WritesFields, SqlReads,
/// SqlWrites, CoveredBy). Returns '' for an empty array. No escaping is
/// applied: entries are Pascal identifiers / qualified names, which never
/// contain a comma.</summary>
/// <param name="AItems">Field/table/test qualified names, in display order.</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: string.Join(',', AItems).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DoDocFactsSelfTest (DRagLint.CLI.pas)</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SymbolFactsCsvJoin(const AItems: TArray<string>): string;

/// <summary>Splits a symbol_facts CSV TEXT column back into its entries.
/// Inverse of SymbolFactsCsvJoin. '' (or a blank/whitespace-only string)
/// yields an empty array (never a 1-element array holding '').</summary>
/// <param name="ACsv">A raw symbol_facts TEXT column value, e.g. as returned
/// by ISymbolStore.GetSymbolFacts.</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: SplitString(ACsv,
/// ',').</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: System.StrUtils.SplitString, System.SysUtils.Trim</para>
/// <para>Pure</para>
/// <seealso cref="System.StrUtils.SplitString"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SymbolFactsCsvSplit(const ACsv: string): TArray<string>;

/// <summary>LAZILY computes the 'Covered by:' fact for ASym at DOC/HOVER
/// RENDER time -- Phase 2 Task 5's CONTROLLER OVERRIDE to the index-time
/// brief (see this unit's banner comment, "TASK 5 OVERRIDE", for why a
/// reverse test-&gt;target edge cannot be filled deterministically at index
/// time). NEVER called from TSymbolFactsAnalyzer.Analyze; symbol_facts.
/// covered_by stays unwritten/reserved. Shared by DRagLint.Doc.Facts'
/// TDocFactsBuilder.Build and (Phase 2 Task 9) the hover renderer, so both
/// surfaces agree on the same fact.</summary>
/// <param name="AStore">Open symbol store to query; not owned.</param>
/// <param name="ASym">The routine whose test coverage is being reported.
/// Non-routine kinds (types/fields/consts/units/...) always yield ''.</param>
/// <returns>Already DISPLAY-READY (', '-joined, capped at COVERED_BY_CAP
/// entries, a ' (+N more)' suffix when truncated -- the SAME passthrough
/// contract as ReadsFields/WritesFields, see JoinCappedDisplay) CSV of
/// qualified TEST-method names that call ASym, directly or transitively
/// within COVERED_BY_DEPTH reverse call-graph hops. Walked via a bounded,
/// hand-rolled BFS over ISymbolStore.FindResolvedCallers +
/// FindUnresolvedNameCallers (NOT DRagLint.Report.RCallTree -- see this
/// unit's banner "IMPLEMENTATION NOTE" for the empirically-confirmed reason
/// a resolved-only reverse tree misses the realistic DUnitX case). '' when
/// ASym.Id &lt;= 0, ASym is not routine-like, or no caller (at any hop) is
/// detected as a test -- see IsTestRoutine for the two detection rules.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
/// <para>Calls: CbKey, DRagLint.Core.Interfaces.ISymbolStore.HasTestRoutineMarkers, DRagLint.Core.Model.CanBeCallTarget, DRagLint.Doc.SymbolFacts.ComputeCoveredBy.Walk, DRagLint.Doc.SymbolFacts.JoinCappedDisplay, IntToStr, LastSegment, MemoIsTestRoutine, MemoNameCallers, MemoResolvedCallers (+14 more)</para>
/// <para>Returns: ''; JoinCappedDisplay(Capped, COVERED_BY_CAP)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.HasTestRoutineMarkers"/>
/// <seealso cref="DRagLint.Core.Model.CanBeCallTarget"/>
/// <seealso cref="DRagLint.Doc.SymbolFacts.ComputeCoveredBy.Walk"/>
/// <seealso cref="DRagLint.Doc.SymbolFacts.JoinCappedDisplay"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComputeCoveredBy(const AStore: ISymbolStore; const ASym: TSymbol): string;

/// <summary>True when ATypeName names a reference type (class or interface),
/// the object-type gate of the 'borrowed' / 'self' returns-owner verdicts.</summary>
/// <param name="AStore">Open symbol store; not owned. Must not be nil.</param>
/// <param name="ATypeName">Return type text; a unit qualifier is stripped.</param>
/// <param name="AFileId">Only declarations in this file are trusted by the store
/// tier (index time: the routine's own file, stored before its facts pass in every
/// order). 0 or less = any file (read time, against the complete store).</param>
/// <returns>True for a store-resolved class / interface; False for a resolved
/// record / enum or a built-in value type; otherwise the T/I naming convention.
/// '' -> False.</returns>
/// <remarks>
/// Pure. 152b O7: Doc.Facts asks it at READ time with AFileId = 0, so a
/// non-T/I class declared in another unit (Widget) is accepted and a
/// HWND / DWORD-like alias is not. Guard: DLTester DLT.T4as3.ReturnsOwnerOrder.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Doc.SymbolFacts.IsBuiltinValueTypeName, System.SysUtils.CharInSet/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.LastDelimiter/1</para>
/// <para>Returns: False; (Length(Bare) &gt;= 2) and CharInSet(Bare[1], ['T', 'I'])</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 31 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
/// <seealso cref="DRagLint.Doc.SymbolFacts.IsBuiltinValueTypeName"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.LastDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsReferenceTypeName(const AStore: ISymbolStore; const ATypeName: string;
  const AFileId: Int64): Boolean;

/// <summary>Drops ComputeCoveredBy's run-level store-lookup memos (152b O6).</summary>
/// <remarks>
/// The memos are keyed by the store's interface pointer and never expire on
/// their own (nothing on the doc-facts path writes to a store). Call it whenever a
/// store is freed or reopened while the process lives on -- Doc.Facts
/// ClearDocFactsMemos does, so every caller of that clears these too. Not
/// thread-safe: the doc-facts path runs on one thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Facts.ClearMemoTables (DRagLint.Doc.Facts.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.Clear</para>
/// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ClearCoveredByMemos;

/// <summary>AStore.FindResolvedCallers(ASymbolId) through ComputeCoveredBy's run-level
/// memo (152b O6): the first call asks the store, later calls for the same store and id
/// return the identical array.</summary>
/// <param name="AStore">Open symbol store; not owned. Must not be nil.</param>
/// <param name="ASymbolId">Target symbol id in AStore.</param>
/// <returns>The store's answer, unchanged.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Doc.Facts TDocFactsBuilder.Build asks it for the declaration's own
/// 'Called from:' rows, so ComputeCoveredBy's first hop for the same symbol is a memo hit.
/// Cleared by ClearCoveredByMemos. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.Doc.SymbolFacts.ComputeCoveredBy.Walk (DRagLint.Doc.SymbolFacts.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, DRagLint.Doc.SymbolFacts.CbKey, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IntToStr/1</para>
/// <para>Returns: AStore.FindResolvedCallers(ASymbolId)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
/// <seealso cref="DRagLint.Doc.SymbolFacts.CbKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MemoResolvedCallers(const AStore: ISymbolStore; ASymbolId: Int64): TArray<TResolvedCaller>;

/// <summary>v(ADP3 T14): the DI/ORM wiring string for ASym -- '; '-joined
/// entries, each &lt;c&gt;di:&lt;interface&gt; (&lt;lifetime&gt;)&lt;/c&gt; or
/// &lt;c&gt;ds:&lt;symbol&gt; -&gt; &lt;RELATION&gt; (&lt;COL&gt;, &lt;COL&gt;)&lt;/c&gt;. '' when the
/// symbol is neither registered nor linked. An identical registration repeated is one entry; when
/// the units that register it differ, the entry ends &lt;c&gt; in &lt;unit&gt;, &lt;unit&gt;&lt;/c&gt; (N04).</summary>
/// <param name="AStore">Open symbol store; not owned. Must not be nil.</param>
/// <param name="ASym">The symbol to describe. A method is wired through its
/// owning class, so ASym.ParentId is followed for the DI lookup.</param>
/// <returns>The stored wire string, or ''.</returns>
/// <remarks>
/// A pure JOIN over already-indexed tables -- no AST analysis at all,
/// so a failed parse cannot suppress it. CONTROLLER OVERRIDE, computed lazily
/// at render time like ComputeCoveredBy and for the same class of reason:
/// orm_links is written by a separate post-index pass, so an index-time column
/// would be empty on every first index and stale-by-dead-id afterwards. See the
/// implementation's own header for the full argument.
/// <!-- drag-lint:auto -->COMPUTED AT RENDER TIME, NOT INDEX TIME -- a deliberate deviation from
/// the plan, and the SECOND fact to need it after ADP2 T5's CoveredBy, for the same class of
/// reason: the data does not exist yet when the facts loop runs. * orm_links is written by a
/// SEPARATE pass (DRagLint.Sql.OrmLinker, the `orm-link` command), which starts with `DELETE FROM
/// orm_links` and rebuilds. It is not part of `index` at all. An index-time wiring column would
/// therefore be EMPTY on every first index, and could only pick the links up on a later reindex --
/// which re-inserts the Delphi symbols with NEW ids, leaving the orm_links rows (whose
/// delphi_symbol_id has no FK and so is never cascaded) pointing at symbols that no longer exist.
/// The fact would be reliably wrong rather than occasionally stale. * di_bindings IS written during
/// the same index pass, so that half could have been index-time; splitting one fact across two
/// computation times to save one query would be a worse trade than the query. symbol_facts.wiring
/// therefore stays UNWRITTEN/RESERVED, exactly as symbol_facts.covered_by does -- see
/// TDocFacts.CoveredBy's own field comment.
///
/// A METHOD IS WIRED THROUGH ITS CLASS. `Registered as:` is a property of the registered type, so
/// for a method the lookup uses the owning class's name (ASym.ParentId); for a class symbol it uses
/// its own. The dataset link is looked up for both the symbol and its parent, since orm-link may
/// attach either.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindDiBindingsForImpl, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Doc.SymbolFacts.ComputeWiring.AddDatasetLinks, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStringList.IndexOf, System.Classes.TStrings.GetCount, System.Classes.TStrings.ToStringArray, System.SysUtils.Format/2, System.SysUtils.Trim</para>
/// <para>Returns: ''; string.Join('; ', Entries.ToStringArray)</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 71 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDiBindingsForImpl"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
/// <seealso cref="DRagLint.Doc.SymbolFacts.ComputeWiring.AddDatasetLinks"/>
/// <seealso cref="System.Classes.TStringList.Add"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComputeWiring(const AStore: ISymbolStore; const ASym: TSymbol): string;

type
  /// <summary>The AST location Analyze matched for a routine (taint T1, 2026-10-27):
  /// handed back so the indexer's data_flows pass (TDataFlowFacts.Collect) reuses the
  /// SAME defProc/body/source instead of a second lookup.</summary>
  /// <remarks>
  /// Valid only while the TAstParseCache entry of the file is alive -- the
  /// indexer uses it immediately, inside the same per-file loop. Found = False (and
  /// null nodes) when no defProc starts at ASym.ImplStartLine or the file did not parse.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.SymbolFacts.pas) ?, DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas) ?, DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Doc.SymbolFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolFactsAst = record
    /// <summary>True when a defProc was matched.</summary>
    Found: Boolean;
    /// <summary>The matched defProc node.</summary>
    Proc : TTSNode;
    /// <summary>Its body (ChildByField('body')).</summary>
    Body : TTSNode;
    /// <summary>The file's UTF-8 source bytes the nodes index into.</summary>
    Src  : TBytes;
  end;

  /// <summary>One identifier a routine body touches whose UI affinity is still to be decided
  /// (see TSymbolFactsPending).</summary>
  /// <remarks>
  /// A value type.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.AnalyzeUiAffinity (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.CompleteSymbolFacts (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.WalkUiTouches (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.WalkUiTouches.Add (DRagLint.Doc.SymbolFacts.pas)</para>
  /// <para>Used in units: DRagLint.Doc.SymbolFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUiTouch = record
    /// <summary>The identifier as declared; a curated global (Application / Screen) as written.</summary>
    Display : string ;
    /// <summary>The declared type text; '' for a curated global.</summary>
    TypeName: string ;
    /// <summary>True for a curated global: a UI touch whatever the index holds.</summary>
    IsGlobal: Boolean;
  end;

  /// <summary>The two questions one routine's facts ask of OTHER files. Analyze records them
  /// instead of reading the index, so it is a function of its own file alone; CompleteSymbolFacts
  /// answers them while the file is stored.</summary>
  /// <remarks>
  /// A value type. Both answers depend on which files are already stored.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.SymbolFacts.pas) ?, DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas) ?, DRagLint.Doc.SymbolFacts.CompleteSymbolFacts (DRagLint.Doc.SymbolFacts.pas) ?, DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Doc.SymbolFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolFactsPending = record
    /// <summary>The candidates for TSymbolFacts.UiAffinity, distinct, in body order.</summary>
    UiTouches     : TArray<TUiTouch>;
    /// <summary>The function's return type text when ReturnsOwner is 'borrowed' / 'self' and must
    /// be dropped for a certain value type; '' = nothing to check.</summary>
    ReturnTypeGate: string          ;
  end;

  /// <summary>What the facts analyses of one file keep between its routines: the fields of a class by
  /// lowercased name (from the symbols the file's parse emitted), the tree's defProc nodes, the event
  /// bindings of the form file beside it, and the time each analysis took.</summary>
  /// <remarks>
  /// The fields are what ISymbolStore.FindAllChildSymbols(class) would answer once the file is stored: the
  /// same rows in the same order (start line, start column, emission order). Owned by the caller,
  /// one per file; not thread-safe, so one per worker.
  /// </remarks>
  TSymbolFactsScope = class
    strict private
      const PROFILE_ROWS = 12; { one per FP_* row of this unit }
    strict private
      FSymbols    : TArray<TSymbol>                           ;
      FFieldIdx   : TObjectDictionary<Int64, TList<Integer>>  ; { class id -> its fields' indices }
      FNamesParent: Int64                                     ;
      FNames      : TDictionary<string, string>               ; { lower name -> declared name }
      FTypesParent: Int64                                     ;
      FTypes      : TDictionary<string, TPair<string, string>>; { lower name -> (declared name, type text) }
      FProcsTree  : TTSTree                                   ; { the tree FProcs was collected from }
      FProcs      : TArray<TTSNode>                           ;
      FDfmFor     : string                                    ; { the source file FDfmMap answers for; '' = none yet }
      FDfmMap     : TDictionary<string, string>               ; { nil = no form file }
      FDfmRoot    : string                                    ; { EXT-DFMEV: the form file's root object class }
      FProfile    : array[0..PROFILE_ROWS - 1] of Int64       ;
      procedure LoadDfm(const ADfmPath: string);
    public
      /// <summary>Builds the class -> fields map of one file.</summary>
      /// <param name="AFileSymbols">The parse's symbols; ParentId is an index into this array.</param>
      /// <param name="AIds">Array index -> the id Analyze is given for that symbol. An index without
      /// an entry is a symbol the store does not get, and is left out.</param>
      constructor Create(const AFileSymbols: TArray<TSymbol>; const AIds: TDictionary<Integer, Int64>);
      /// <summary>Frees the maps and adds the file's times to the process totals (FACTS PROFILE).</summary>
      destructor Destroy; override;
      /// <summary>The fields of one class: lowercased name -> declared name; the first spelling wins.</summary>
      /// <param name="AParentId">The class's id (an AIds value); 0 or less gives an empty map.</param>
      /// <returns>A map this object owns, valid until the next call. Never nil; read only.</returns>
      function FieldNames(AParentId: Int64): TDictionary<string, string>;
      /// <summary>The fields of one class: lowercased name -> (declared name, type text).</summary>
      /// <param name="AParentId">The class's id (an AIds value); 0 or less gives an empty map.</param>
      /// <returns>A map this object owns, valid until the next call. Never nil; read only.</returns>
      function FieldTypes(AParentId: Int64): TDictionary<string, TPair<string, string>>;
      /// <summary>Every defProc node of the file's tree; collected once per tree.</summary>
      /// <param name="ATree">The file's tree; not nil, not owned. The nodes live as long as it does.</param>
      /// <returns>The nodes, in the order CfgFindProcs gives them.</returns>
      function Procs(ATree: TTSTree): TArray<TTSNode>;
      /// <summary>The event bindings of the form file beside a source file (.dfm, else .fmx). The disk
      /// is asked once per file.</summary>
      /// <param name="AFilePath">The source file.</param>
      /// <param name="ARootClass">Receives the form file's root object class; '' without bindings.</param>
      /// <returns>Lowercased handler name -> its wirings; a map this object owns. nil without a form file.</returns>
      function DfmEvents(const AFilePath: string; out ARootClass: string): TDictionary<string, string>;
      /// <summary>Adds the time since AMark to one FACTS PROFILE row and restarts AMark.</summary>
      /// <param name="ARow">The row (an FP_* index of this unit).</param>
      /// <param name="AMark">TStopwatch time stamp of the start; receives the current one.</param>
      procedure Clock(ARow: Integer; var AMark: Int64);
  end;

  /// <summary>Index-time analyzer that derives a TSymbolFacts row for one
  /// routine symbol -- the single call site the indexer uses for every fact
  /// group Phase 2 will ever add (see the unit banner comment).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolFactsAnalyzer = class
    public
      /// <summary>Analyzes ASym's body and returns the TSymbolFacts row to
      /// persist for it. Task 2 returned an EMPTY-but-Present record; Task 3
      /// (ADP2) filled in Cyclomatic/BodyLoc; Task 4 (ADP2) fills in
      /// ReadsFields/WritesFields (see below); Task 6 (ADP2) fills in
      /// DfmEvent (see below); Tasks 7-8 populate the remaining groups one
      /// at a time. Never returns Present=False (the indexer only calls
      /// this for a symbol it is about to write a row for).</summary>
      /// <param name="ASym">The routine symbol being analyzed. ADP2 T4 fix
      /// wave: the caller (the indexer's facts loop) now resolves ASym's real
      /// identity BEFORE calling Analyze -- Id/FileId are the just-inserted DB
      /// values and ParentId is already translated to the real owning
      /// symbol's id (or -1 for a free routine / unresolved parent), never a
      /// pre-insert in-array index or placeholder. Result.SymbolId is seeded
      /// from ASym.Id and the caller still overwrites it with the same
      /// just-inserted DB id afterward, defensively.</param>
      /// <param name="AFilePath">Path to ASym's source file (ADP2 T3) -- the
      /// indexer's own IndexFile parameter, passed through unchanged. Needed
      /// because the indexer's TParseResult carries no tree-sitter tree (only
      /// extracted symbols/refs); this is how Analyze reaches the AST (via
      /// TAstParseCache.Get, memoized per file) for Cyclomatic.</param>
      /// <param name="ABody">The routine's implementation body, one source
      /// line per array entry (ASym.ImplStartLine..ImplEndLine, 1-based),
      /// already bounds-clipped by the caller. Unused by Task 3 (BodyLoc is
      /// pure symbol-range arithmetic, not a text scan); a later fact group
      /// may use it.</param>
      /// <param name="AScope">The file's own-class field lookups; not nil, not owned.</param>
      /// <param name="APending">Receives the questions only the index can answer. UiAffinity is ''
      /// and ReturnsOwner is provisional until CompleteSymbolFacts has run.</param>
      /// <param name="AAst">taint T1: receives the matched defProc / body / source (Found = False when none),
      /// for the indexer's data_flows pass.</param>
      /// <param name="AFileSymbols">EXT-DFMEV (1.65): every symbol the parser emitted for AFilePath, ParentId still
      /// an INDEX into this array (TParseResult.Symbols as the indexer holds it). DfmEvent uses it to bind a DFM
      /// handler to the DFM root class or the nearest same-unit ancestor that declares the method; nil binds to the
      /// root class alone.</param>
      /// <returns>A TSymbolFacts record with Present=True.</returns>
      /// <remarks>
      /// ADP2 T3: Cyclomatic is 0 when no defProc in AFilePath's tree
      /// starts at ASym.ImplStartLine (e.g. AFilePath unreadable/unparseable) --
      /// absence over a wrong number, never fabricated. BodyLoc is always
      /// ImplEndLine - ImplStartLine (clamped to >= 0), independent of the AST.
      /// ADP2 T4: ReadsFields/WritesFields are '' under the SAME no-defProc
      /// condition, plus whenever ASym has no owning class or that owning
      /// class has no field children -- see AnalyzeReadsWrites' header
      /// comment (this unit's implementation section) for the full field-set
      /// + read/write classification rules. ADP2 T6: DfmEvent is '' whenever
      /// ASym has no owning class (a free routine can never be a DFM event
      /// handler), the paired .dfm (ChangeFileExt(AFilePath, '.dfm')) does
      /// not exist on disk (most units are not forms), or no On*-property in
      /// that .dfm is wired to ASym.Name, or (EXT-DFMEV, 1.65) ASym's owning class is not the .dfm root
      /// class nor the nearest same-unit ancestor of it declaring that method -- see AnalyzeDfmEvent/
      /// TSymbolFactsScope.LoadDfm (this unit's implementation section) for the
      /// memoized per-.dfm parse and the first-wiring-wins tie-break
      /// rule. ADP2 T7: SqlReads/SqlWrites are '' under the SAME no-defProc
      /// condition, plus whenever the routine builds no string that looks
      /// like SQL, or every SQL-shaped literal run it builds turns out to be
      /// dynamically assembled (a non-literal operand inside a '+'
      /// concatenation) -- see AnalyzeSqlTables/WalkSqlLiterals/
      /// ExtractSqlTables (this unit's implementation section) for the full
      /// extraction pipeline; DRagLint.Parser.Sql is deliberately NOT reused
      /// (Firebird DDL over *.sql files only -- it never parses a routine
      /// body). ADP2 T8: ReturnsOwner is '' under the SAME no-defProc
      /// condition, plus whenever ASym is not function-shaped (a procedure,
      /// constructor, or destructor -- see AnalyzeReturnsOwner's own header
      /// comment for why this is decided from the parsed return type, not
      /// ASym.Kind alone), the body has no 'Result :='/'Exit(&lt;rhs&gt;)'
      /// site at all, Result is disposed anywhere in the body (Result.Free/
      /// DisposeOf/FreeAndNil(Result)), any site's RHS is not confidently
      /// one of {new, borrowed, self}, or the sites disagree with each other
      /// -- ABSENCE OVER A WRONG VERDICT, this fact's own governing
      /// principle (a wrong 'new' invites a double-free) -- see
      /// AnalyzeReturnsOwner/WalkReturnsOwnerSites/ClassifyReturnSite (this
      /// unit's implementation section) for the full site-collection +
      /// unanimity + object-type-gate ruleset.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: Default, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build, DRagLint.Diagnostics.AstChecks.TAstChecker.CyclomaticOf, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Doc.SymbolFacts.AnalyzeDfmEvent, DRagLint.Doc.SymbolFacts.AnalyzeMustWrites, DRagLint.Doc.SymbolFacts.AnalyzeMutatesParams, DRagLint.Doc.SymbolFacts.AnalyzeReadsWrites, DRagLint.Doc.SymbolFacts.AnalyzeReturnsOwner, DRagLint.Doc.SymbolFacts.AnalyzeSqlTables (+9 more)</para>
      /// <para>Returns: Default(TSymbolFacts)</para>
      /// <para>Pure</para>
      /// <para>Mutates: APending (out), AAst (out)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CyclomaticOf"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="DRagLint.Doc.SymbolFacts.AnalyzeDfmEvent"/>
      /// <seealso cref="DRagLint.Doc.SymbolFacts.AnalyzeMustWrites"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Analyze(const ASym: TSymbol; const AFilePath: string; const ABody: TArray<string>; AScope: TSymbolFactsScope;
                             out APending: TSymbolFactsPending; out AAst: TSymbolFactsAst; const AFileSymbols: TArray<TSymbol> = nil): TSymbolFacts; static;
  end;

/// <summary>Finishes one routine's facts with the answers that need the index: which touched
/// identifiers are UI-typed (UiAffinity), and whether a 'borrowed' / 'self' ReturnsOwner belongs to a
/// certain value type and is dropped.</summary>
/// <param name="AStore">Open symbol store that already holds the routine's own file; not owned.</param>
/// <param name="AFileId">files.id of the routine's file.</param>
/// <param name="APending">What Analyze left open for the routine.</param>
/// <param name="AUiTypes">Type name -> is-UI memo of ONE file; not nil, not owned. Must not outlive
/// the file: a later file can make an unresolvable type name resolvable.</param>
/// <param name="AFacts">The routine's facts; UiAffinity and ReturnsOwner are updated.</param>
/// <remarks>
/// Reads the store; call from the store's thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas)</para>
/// <para>Calls: AtomicIncrement, DRagLint.Doc.SymbolFacts.IsDefiniteValueTypeName, DRagLint.Doc.SymbolFacts.IsUiTypeName, DRagLint.Doc.SymbolFacts.JoinCappedDisplay, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.IndexOf</para>
/// <seealso cref="DRagLint.Doc.SymbolFacts.IsDefiniteValueTypeName"/>
/// <seealso cref="DRagLint.Doc.SymbolFacts.IsUiTypeName"/>
/// <seealso cref="DRagLint.Doc.SymbolFacts.JoinCappedDisplay"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CompleteSymbolFacts(const AStore: ISymbolStore; AFileId: Int64; const APending: TSymbolFactsPending;
  AUiTypes: TDictionary<string, Boolean>; var AFacts: TSymbolFacts);

/// <summary>Does nothing since 1.71: the memos the facts analyses keep between the routines of one
/// file belong to that file's TSymbolFactsScope and end with it. Kept for its two callers.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas), DRagLint.Doc.Batch.ReleaseDocParseCaches (DRagLint.Doc.Batch.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ResetSymbolFactsFileCaches;

const
  /// <summary>1.67 L6-SQLJOIN: string_literals.kind of a row that holds the JOINED
  /// text of one SQL build (see HarvestJoinedSqlTexts). Its source is 'pas'.</summary>
  SQL_JOINED_LITERAL_KIND = 'sql-joined';

/// <summary>1.67 L6-SQLJOIN: the JOINED text of every SQL statement a file builds
/// over several statements or several concatenated literals, as extra
/// string_literals rows, so `query --text` finds a phrase that spans them.</summary>
/// <param name="ARoot">Root of the file's tree-sitter parse; a null node yields
/// no rows.</param>
/// <param name="ASrc">The byte buffer ARoot was parsed from (UTF-8).</param>
/// <returns>One row per joined segment of 2+ non-blank literal fragments,
/// kind SQL_JOINED_LITERAL_KIND, source 'pas', ordered by start position. Text
/// has every whitespace run collapsed to one space and is trimmed; the span
/// runs from the first fragment's start to the last fragment's end.</returns>
/// <remarks>
/// What is joined, per statement list: consecutive `<recv>.Add(arg)` on one
/// SQL-text receiver (the D18 rule of WalkSqlAddRuns: SQL, CommandText,
/// SelectSQL ..., keyed per receiver so interleaved queries stay apart; a bare
/// Add inside a SQL-text `with`), each Add adding one space; an assignment to
/// `<recv>.Text` or to the receiver itself, which starts that receiver's run
/// anew (a later Add continues it); and the '+' operands of each such argument.
/// Any other statement (Clear, Open, ExecSQL, an if ...) ends every open run; a
/// comment or directive does not. A dynamic operand (variable, call, number)
/// ends the current segment and starts a new one: nothing is glued across it.
/// A single literal is never repeated here -- it keeps its own 'literal' row.
/// Pure function of the tree; thread-safe.
/// </remarks>
function HarvestJoinedSqlTexts(const ARoot: TTSNode; const ASrc: TBytes): TArray<TStringLiteral>;

const
  /// <summary>1.69 EXT-PARAMBYNAME: string_literals.kind of a row that records an
  /// IDENTIFIER naming a parameter or field (see HarvestNameRefArgs). Its source is
  /// 'pas'; its text is the bare identifier, not a value.</summary>
  NAME_REF_LITERAL_KIND = 'name-ref';

/// <summary>1.69 EXT-PARAMBYNAME (INBOX-query-text-multiline-sqladd part 2): every
/// parameter or field a file names through an identifier -- `Q.ParamByName(FLD_X)`
/// -- as extra string_literals rows, so `query --text` can answer the constant's
/// VALUE with the call site (ISymbolStore.SearchText expands const hits by name).</summary>
/// <param name="ARoot">Root of the file's tree-sitter parse; a null node yields
/// no rows.</param>
/// <param name="ASrc">The byte buffer ARoot was parsed from (UTF-8).</param>
/// <returns>One row per call of ParamByName, FindParam, FieldByName or FindField
/// (bare, or on any receiver) whose single argument is an identifier or a dotted
/// name ending in one: kind NAME_REF_LITERAL_KIND, source 'pas', text = that
/// identifier (the LAST segment of a dotted name), span = the identifier's own
/// character span. In tree order (start position).</returns>
/// <remarks>
/// A literal argument stores nothing here -- it keeps its own 'literal' row. An
/// indexed, called or computed argument (`Cols[K]`, `F(x)`, `'A' + S`) stores
/// nothing. Whether the identifier is a constant, a variable or a parameter is not
/// decided here: a row whose name no constant carries is simply never expanded.
/// Pure function of the tree; thread-safe.
/// </remarks>
function HarvestNameRefArgs(const ARoot: TTSNode; const ASrc: TBytes): TArray<TStringLiteral>;

implementation

uses
  System.StrUtils
  , System.IOUtils                    { ADP2 T6: TFile.Exists/ReadAllBytes -- the paired .dfm sibling read }
  , System.Classes                    { ADP2 T5: TStringList for the sorted/deduped test-name set }
  , DRagLint.Diagnostics.ParseCache    { ADP2 T3: TAstParseCache -- memoized per-file tree, owned by the cache }
  , DRagLint.Analysis.Cfg              { ADP2 T3: CfgFindProcs -- collect every defProc in the file's tree }
  , DRagLint.Analysis.Flow.Lattices    { ADP2 T4: TRoutineVarTable -- a same-named local/param/Result shadows a field, never misclassified as one }
  , DRagLint.Diagnostics.AstChecks     { ADP2 T3: TAstChecker.CyclomaticOf -- ONE shared formula with the lint rule }
  , DRagLint.Parser.DFM                { ADP2 T6: TDfmEventBinding/ExtractDfmEventBindings -- the paired-.dfm event-wiring extractor }
  , System.Diagnostics                { TStopwatch -- DRAGLINT_PROFILE per-analysis split of the indexer's facts phase }
  , System.Generics.Defaults          { 1.56 B5: TComparer -- must-writes in first-write order }
  , DRagLint.Core.Encoding            { 1.67 L6-SQLJOIN: Utf8ByteColToCharCol -- joined rows store character columns }
  , DRagLint.Core.FormText  { 2.7: a binary form as its text }
  ;

{ PERF INSTRUMENTATION (2026-09-28) -- the indexer's INDEX PROFILE reports the whole facts pass as one
  number; these rows split the part spent in Analyze / CompleteSymbolFacts per analysis, under the same
  DRAGLINT_PROFILE switch and print-at-exit-on-stderr rule, so a normal run stays byte-identical. The
  REST of 'facts' is not analysis: data_flows, the routine-facts hooks, and the store -- which prints
  its own STORE PROFILE rows (1.71 FACTSPEED: it was two thirds of the phase and no row named it).
  A file counts in its own scope; the scope adds its counts to these process totals when it is freed. }
const
  FP_PARSE = 0; FP_PROCS = 1; FP_DFM = 2; FP_CYCLO = 3; FP_RW = 4; FP_PARAMS = 5;
  FP_UI = 6; FP_TOUCH = 7; FP_SQL = 8; FP_OWNER = 9; FP_MUST = 10; FP_VARS = 11;
  FP_NAMES: array[0..FP_VARS] of string = ('ast re-parse', 'find procs', 'dfm event', 'cyclomatic',
    'reads/writes', 'mutates params', 'ui affinity', 'touches', 'sql tables', 'returns owner', 'must writes', 'var table');
var
  GFactsProf: array[0..FP_VARS] of Int64;

procedure WriteFactsProfile;
var
  K: Integer;
begin
  if GetEnvironmentVariable('DRAGLINT_PROFILE') = '' then Exit;
  if GFactsProf[FP_PARSE] = 0 then Exit;
  Writeln(ErrOutput, 'FACTS PROFILE');
  for K:= 0 to High(GFactsProf) do
    Writeln(ErrOutput, Format('  %-16s %8.2f s', [FP_NAMES[K], GFactsProf[K] / TStopwatch.Frequency]));
end;

{ The owning class's FIELD MAPS. AnalyzeReadsWrites, AnalyzeUiAffinity and AnalyzeReturnsOwner each
  need them once per ROUTINE; they are built once per class (single entry: the routines of one class
  are analysed consecutively). Until 1.71 the rows came from the store (FindAllChildSymbols of the
  class, inside the file's transaction) and the memos were unit globals; they are the file's own
  symbols, so the parse already has them and the facts pass needs no store. }
constructor TSymbolFactsScope.Create(const AFileSymbols: TArray<TSymbol>; const AIds: TDictionary<Integer, Int64>);
var
  Own    : Int64         ;
  ClassId: Int64         ;
  L      : TList<Integer>;
begin
  inherited Create;
  FSymbols    := AFileSymbols;
  FFieldIdx   := TObjectDictionary<Int64, TList<Integer>>.Create([doOwnsValues]);
  FNamesParent:= -1;
  FNames      := TDictionary<string, string>.Create;
  FTypesParent:= -1;
  FTypes      := TDictionary<string, TPair<string, string>>.Create;
  for var I: Integer:= 0 to High(FSymbols) do
  begin
    if (FSymbols[I].Kind <> skField) or (FSymbols[I].ParentId < 0) then Continue;
    if not AIds.TryGetValue(I, Own) or not AIds.TryGetValue(Integer(FSymbols[I].ParentId), ClassId) then Continue;
    if not FFieldIdx.TryGetValue(ClassId, L) then
    begin
      L:= TList<Integer>.Create;
      FFieldIdx.Add(ClassId, L);
    end;
    L.Add(I);
  end;
  { the order of SQL_ALL_CHILDREN: start_line, start_col, id }
  for L in FFieldIdx.Values do
    L.Sort(TComparer<Integer>.Construct(
      function(const A, B: Integer): Integer
      begin
        Result:= FSymbols[A].StartLine - FSymbols[B].StartLine;
        if Result = 0 then Result:= FSymbols[A].StartCol - FSymbols[B].StartCol;
        if Result = 0 then Result:= A - B;
      end));
end;

destructor TSymbolFactsScope.Destroy;
begin
  for var K: Integer:= 0 to High(FProfile) do  // dl:ok index-possibly-out-of-range@12c6 -- REVIEWED 2026-12-20 FACTSPEED: both arrays have one cell per FP_* row
    if FProfile[K] <> 0 then AtomicIncrement(GFactsProf[K], FProfile[K]);
  FDfmMap.Free;
  FTypes.Free;
  FNames.Free;
  FFieldIdx.Free;
  inherited Destroy;
end;

function TSymbolFactsScope.FieldNames(AParentId: Int64): TDictionary<string, string>;
var
  L   : TList<Integer>;
  LKey: string        ;
begin
  Result:= FNames;
  if AParentId = FNamesParent then Exit;
  FNames.Clear;
  FNamesParent:= AParentId;
  if (AParentId <= 0) or not FFieldIdx.TryGetValue(AParentId, L) then Exit;
  for var I: Integer in L do
  begin
    LKey:= LowerCase(FSymbols[I].Name);
    if not FNames.ContainsKey(LKey) then FNames.Add(LKey, FSymbols[I].Name);
  end;
end;

function TSymbolFactsScope.FieldTypes(AParentId: Int64): TDictionary<string, TPair<string, string>>;
var
  L   : TList<Integer>;
  LKey: string        ;
begin
  Result:= FTypes;
  if AParentId = FTypesParent then Exit;
  FTypes.Clear;
  FTypesParent:= AParentId;
  if (AParentId <= 0) or not FFieldIdx.TryGetValue(AParentId, L) then Exit;
  for var I: Integer in L do
  begin
    LKey:= LowerCase(FSymbols[I].Name);
    if not FTypes.ContainsKey(LKey) then
      FTypes.Add(LKey, TPair<string, string>.Create(FSymbols[I].Name, FSymbols[I].Signature));
  end;
end;

procedure ResetSymbolFactsFileCaches;
begin
  { Nothing left to forget: since 1.71 every per-file memo lives in the file's TSymbolFactsScope. The
    routine stays until its two callers (TIndexer.IndexFileBody, ReleaseDocParseCaches) drop the call. }
end;

function SymbolFactsCsvJoin(const AItems: TArray<string>): string;
begin
  if Length(AItems) = 0 then Exit('');
  Result:= string.Join(',', AItems);
end;

function SymbolFactsCsvSplit(const ACsv: string): TArray<string>;
begin
  if Trim(ACsv) = '' then Exit(nil);
  Result:= SplitString(ACsv, ',');
end;

// ADP2 T4: FIELD_RW_CAP (the Reads:/Writes: display cap) is declared in the
// interface section -- v23 promoted it beside JoinCappedDisplay so the
// facts-inherited post-pass re-joins with the same rule.

// Byte-slice text of N out of ASrc (UTF-8), mirroring the private NodeStr
// helper every AST-walking unit (DRagLint.Analysis.Cfg, .Flow.Lattices,
// DRagLint.Diagnostics.AstChecks) keeps its own copy of: none of them export
// it, so it is duplicated here rather than reaching across units for a
// three-line helper.
function FieldNodeStr(const N: TTSNode; const ASrc: TBytes): string;
var S, E, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  L:= E - S;
  if (L <= 0) or (S < 0) or (E > Length(ASrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASrc, S, L);
end;

// True when AEnt is the bare identifier 'Inc' or 'Dec' (case-insensitive) --
// the two mutating RTL intrinsics whose FIRST argument is a WRITE target
// (see WalkFieldRW's header comment for the full classification ruleset).
function IsIncOrDecEntity(const AEnt: TTSNode; const ASrc: TBytes): Boolean;
var T: string;
begin
  Result:= False;
  if AEnt.IsNull or (AEnt.NodeType <> 'identifier') then Exit;
  T:= LowerCase(Trim(FieldNodeStr(AEnt, ASrc)));
  Result:= (T = 'inc') or (T = 'dec');
end;

// Case-insensitive membership by linear scan. The per-routine unresolved list
// holds EVERY distinct bare identifier the walk could not classify (locals,
// params, globals, unit-scoped names ...), so on a long routine it runs to the
// hundreds and this is O(n) per probe. Kept as a list on purpose: the held
// names must keep BODY ORDER for the facts-inherited post-pass (spec F3 -- the
// merge walks them in held order), which a dictionary would not preserve.
function ContainsTextCI(AList: TList<string>; const AText: string): Boolean;
var s: string;
begin
  for s in AList do
    if SameText(s, AText) then Exit(True);
  Result:= False;
end;

// Single-pass classification walk over one routine body (or any subtree of
// it) for the Reads/Writes fields fact. Every bare identifier that resolves
// (case-insensitively) to a key of AFields -- and is NOT shadowed by a
// same-named local/param/Result in AVars (a local declaration shadows a
// field of the same name in Pascal scoping -- AVars is the routine's OWN
// TRoutineVarTable, built once by the caller via DRagLint.Analysis.
// Flow.Lattices' TRoutineVarTable.Build, the exact same var table the
// dataflow lattices themselves use) -- is recorded into AReads/AWrites
// (TList<string>, ORIGINAL-CASE display spelling, first-occurrence order,
// each deduped independently so a field re-read/re-written many times
// appears once per list).
//
// Node-shape rules reuse the SAME grammar knowledge DRagLint.Analysis.
// Flow.Lattices' CollectReadsAndCallDefs / TLiveness.Transfer already encode
// (an 'assignment' node's lhs/rhs fields; 'exprDot' splitting a receiver from
// its member name; 'exprCall' splitting a callee entity from its args) -- see
// this unit's Analyze remarks for the pointer to that reference reading.
// This walk is deliberately NOT the shared TDataFlowSolver/IDataFlowAnalysis
// lattice machinery (field read/write is a focused AST classification here,
// not a fixpoint dataflow property):
//   - 'assignment': a BARE-IDENTIFIER lhs is a WRITE. An INDEXED lhs, with or
//     without one trailing member access -- `a[i] :=`, `a[i][j] :=`,
//     `a[i].f :=`, `a[i][j].f :=` -- is a WRITE of the base identifier `a`
//     (IndexedFieldWriteBase, v(D4)); the lhs subtree is STILL walked as reads,
//     so an indexed write lands on BOTH 'Reads:' and 'Writes:' (indexing reads
//     the array reference, and the index expression may name another field),
//     whereas a bare `FField := X` lands on 'Writes:' only. Any other lhs
//     shape -- a bare dotted write `x.f :=`, a dot BEFORE the index
//     `x.Sub[i] :=`, a dereference `a[i]^ :=`, `Self.F[i] :=` -- is walked as
//     a READ of its own subtree instead: absence over guessing a field write
//     for a shape this fact does not attempt to resolve.
//     WalkMutatedParams applies the same bare/indexed rule to var/out
//     PARAMETERS through its own BaseIdentOfLhs -- a hand-expanded near-twin
//     of IndexedFieldWriteBase, not the same routine: it descends any wrapper
//     up to 8 hops and stops dead at the first exprDot, while this one admits
//     exactly one leading exprDot over an exprSubscript and at most two
//     subscript hops. Same claim, two shapes; see the D4 helper's comment.
//     `@F := X` (a store into a procedural field) is the bare `F := X`.
//   - 'exprCall' whose entity is 'Inc'/'Dec': the first argument, if a bare
//     identifier, is a WRITE (the mutating-intrinsic rule); any further
//     argument (Inc/Dec's optional step N) and the callee identifier itself
//     are reads.
//   - any OTHER 'exprCall': the entity and every argument are reads -- the
//     brief's documented choice. Resolving whether an ordinary callee's
//     parameter is var/out (so a field passed to it might be written) is
//     cross-referenced/expensive and explicitly OPTIONAL/not attempted here;
//     an unresolved possible write is never guessed, so such a field is
//     simply counted as read (absence of a write fact, never a wrong one).
//   - 'exprDot': only the lhs (receiver) is walked. The rhs is the MEMBER
//     NAME, never itself a var/field reference (e.g. in `FLogger.Log(...)`,
//     'Log' must never be checked against the field-name set).
//   - anything else (if/while/for/case/block/binary-expr/statement
//     wrappers/...): recurse into every named child.
//
// KNOWN GRAMMAR GOTCHA (found empirically during T4's own RED/GREEN cycle,
// NOT a bug in this walk): a BARE (no begin/end) `if C then Inc(X) else
// Y := Z;` -- an Inc/Dec call as the un-braced 'then' arm, immediately
// followed by an un-braced assignment 'else' arm -- is misparsed by
// tree-sitter-delphi13: the WHOLE construct comes back as one 'assignment'
// node whose lhs is an 'exprIf' (covering "if C then Inc(X)") and whose rhs
// is the bare identifier Y (with the ':= Z' part orphaned) -- so Y reads
// back as a READ, not a WRITE. Confirmed via temporary AST tracing; wrapping
// EITHER arm in begin/end avoids it entirely (the fixture and this repo's
// own style always brace multi-branch bodies, so it is not expected to bite
// real code, but it is a real, pre-existing parser gap -- out of scope for
// this fact to fix -- worth a grammar-side ticket).

// too-many-parameters, reviewed v23: 8 = the 6 pre-existing plus the two held
// lists, which parallel AReads/AWrites one-to-one; folding the four lists into
// a record would hide WHICH list each of the 8 recursive call sites feeds.
procedure WalkFieldRW(const N: TTSNode; const ASrc: TBytes; AFields: TDictionary<string, string>;  // dl:ok too-many-parameters@1750 -- see the note above
  AVars: TRoutineVarTable; AReads, AWrites: TList<string>; AUnresReads, AUnresWrites: TList<string>);

  // Returns True when AIdent is an OWN field (ADisplay = its declared
  // spelling). When it is a bare identifier that is neither shadowed by a
  // local/param/Result nor an own field, it is appended to AUnres (deduped,
  // as written) for the facts-inherited post-pass -- spec F1. AUnres may be
  // nil, in which case the identifier is simply dropped as before.
  function ResolveField(const AIdent: TTSNode; out ADisplay: string; AUnres: TList<string>): Boolean;
  var
    Key, Raw: string;
  begin
    Result  := False;
    ADisplay:= '';
    if AIdent.IsNull or (AIdent.NodeType <> 'identifier') then Exit;
    Raw:= Trim(FieldNodeStr(AIdent, ASrc));
    Key:= LowerCase(Raw);
    if (AVars <> nil) and (AVars.IndexOf(Key) >= 0) then Exit; // shadowed by a local/param/Result
    Result:= AFields.TryGetValue(Key, ADisplay);
    if ((not Result) and (AUnres <> nil) and (Raw <> '')) and (not ContainsTextCI(AUnres, Raw)) then AUnres.Add(Raw);
  end;

  procedure MarkRead(const AIdent: TTSNode);
  var Disp: string;
  begin
    if ResolveField(AIdent, Disp, AUnresReads) and (AReads.IndexOf(Disp) < 0) then AReads.Add(Disp);
  end;

  procedure MarkWrite(const AIdent: TTSNode);
  var Disp: string;
  begin
    if ResolveField(AIdent, Disp, AUnresWrites) and (AWrites.IndexOf(Disp) < 0) then AWrites.Add(Disp);
  end;

  // v(D4, INBOX-autodoc-pure-mislabel-on-event-handlers): the base identifier
  // of an `Ident[...] := X` / `Ident[...].Member := X` assignment LHS, or a
  // null node when the shape is not exactly that.
  //
  // WHY THIS ONE HOP, AND NO MORE. `Ident[i] := v` cannot execute without
  // writing through Ident -- WalkMutatedParams already trusts that shape for
  // var/out PARAMETERS (see its header). For a FIELD whose declared type is
  // `array of <record>` (a Delphi dynamic array of records stores its
  // elements INLINE, not by reference), `Ident[i].Member := v` is the exact
  // same fact one dot further in: the array's own backing storage changed.
  // `Ident.Member := v` with NO index at all stays excluded (falls through to
  // the existing exprDot-is-a-read handling below) for the reason
  // WalkMutatedParams already states for the analogous case: a class-typed
  // field's dot-write mutates the POINTEE, not the field itself. So this
  // function requires the dot's receiver to be an INDEXING step and declines
  // everything else -- `Ident.Sub[i].Member := v` (dot BEFORE the index) is
  // exactly as ambiguous as the bare-dot case and is declined too.
  //
  // The residual imprecision this accepts: a field whose CLASS type has a
  // DEFAULT INDEXED PROPERTY -- `FList[i] := v` on a TList<T>, `FDict[k] := v`
  // on an IDictionary<K,V> -- is by far the common case, and there `F[i] :=`
  // is a SETTER CALL on the pointee, not a write to the field; the rarer
  // `array of <class>` element write (`FObjs[i].Prop := v`) likewise changes
  // only the pointee. Both are still counted as a write to the field. That is
  // the SAME shape of imprecision WalkMutatedParams's own `AList[0] :=` rule
  // accepts, one hop further, and is absence-over-guessing's boundary
  // condition, not a new risk class: this fact already means "state reachable
  // through this field changed", and that is true either way. Resolving
  // record-vs-class (or array-vs-indexed-property) needs the field's declared
  // type, which is the cross-referenced work this walk has always declined
  // (see WalkMutatedParams' SetLength note) -- accepting the small known
  // imprecision is what keeps the fix local to this file.
  // The grammar node for `A[i]` is 'exprSubscript', NOT 'exprIndex' --
  // verified by a temporary AST trace during this fix (dumping NodeType at
  // each descent step against the real fixture body), per this repo's own
  // standing lesson that the parser's own comments guess node names and are
  // not to be trusted uncross-checked (reference_ast_dumper_and_grammar_
  // node_names.md). Its base child is not reliably field 'entity' either --
  // same fallback chain BaseIdentOfLhs above already uses: 'entity', then
  // 'lhs', then the first named child.
  function SubscriptBase(const AIdx: TTSNode): TTSNode;
  begin
    Result:= AIdx.ChildByField('entity');
    if Result.IsNull then Result:= AIdx.ChildByField('lhs');
    if Result.IsNull and (AIdx.NamedChildCount > 0) then Result:= AIdx.NamedChild(0);
  end;

  function IndexedFieldWriteBase(const ALhs: TTSNode): TTSNode;
  var Inner: TTSNode;
  begin
    Result:= Default(TTSNode);
    if ALhs.IsNull then Exit;
    Inner:= ALhs;
    if Inner.NodeType = 'exprDot' then Inner:= Inner.ChildByField('lhs');
    if Inner.IsNull or (Inner.NodeType <> 'exprSubscript') then Exit; // not an indexed shape -- decline
    Inner:= SubscriptBase(Inner);
    if Inner.IsNull then Exit;
    if Inner.NodeType = 'identifier' then
    begin
      Result:= Inner;
      Exit;
    end;
    if Inner.NodeType = 'exprSubscript' then // A[i][j] / A[i][j].F -- one more hop
    begin
      Inner:= SubscriptBase(Inner);
      if (not Inner.IsNull) and (Inner.NodeType = 'identifier') then Result:= Inner;
    end;
  end;

var
  I         : Integer;
  Lhs, Rhs  : TTSNode ;
  Ent, ArgsN: TTSNode ;
  WriteBase : TTSNode ;
begin
  if N.IsNull then Exit;

  if N.NodeType = 'assignment' then
  begin
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    { 2.6 ATASSIGN26: `@FMethod := @X` stores into FMethod, as `FMethod := X` does }
    if (not Lhs.IsNull) and (Lhs.NodeType = 'exprUnary') and (Lhs.ChildByField('operator').NodeType = 'kAt')
       and (Lhs.ChildByField('operand').NodeType = 'identifier') then Lhs:= Lhs.ChildByField('operand');
    if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then
      MarkWrite(Lhs)
    else
    begin
      WriteBase:= IndexedFieldWriteBase(Lhs);
      if not WriteBase.IsNull then MarkWrite(WriteBase);
      // The LHS subtree is still walked either way -- an index expression can
      // reference another field (`FField[FIndex].Member := v` reads FIndex),
      // and a shape IndexedFieldWriteBase declined still gets its previous
      // read-only treatment (unchanged behaviour when WriteBase is null).
      WalkFieldRW(Lhs, ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites);
    end;
    WalkFieldRW(Rhs, ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites);
    Exit;
  end;

  if N.NodeType = 'identifier' then
  begin
    MarkRead(N);
    Exit;
  end;

  if N.NodeType = 'exprDot' then
  begin
    WalkFieldRW(N.ChildByField('lhs'), ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites);
    Exit; // rhs = member name, never itself a field reference
  end;

  if N.NodeType = 'exprCall' then
  begin
    Ent  := N.ChildByField('entity');
    ArgsN:= N.ChildByField('args');
    if IsIncOrDecEntity(Ent, ASrc) and (not ArgsN.IsNull) and (ArgsN.NamedChildCount > 0) then
    begin
      if ArgsN.NamedChild(0).NodeType = 'identifier' then MarkWrite(ArgsN.NamedChild(0))
      else WalkFieldRW(ArgsN.NamedChild(0), ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites);
      for I:= 1 to ArgsN.NamedChildCount - 1 do
        WalkFieldRW(ArgsN.NamedChild(I), ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites);
    end
    else if not ArgsN.IsNull then
      for I:= 0 to ArgsN.NamedChildCount - 1 do
        WalkFieldRW(ArgsN.NamedChild(I), ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites);
    WalkFieldRW(Ent, ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites); // a field holding a callback (FOnChange()) reads FOnChange
    Exit;
  end;

  for I:= 0 to N.NamedChildCount - 1 do
    WalkFieldRW(N.NamedChild(I), ASrc, AFields, AVars, AReads, AWrites, AUnresReads, AUnresWrites);
end;

// Contract in the interface section; see FIELD_RW_CAP's comment for why the
// cap can't be deferred to render time for reads_fields/writes_fields.
function JoinCappedDisplay(AItems: TList<string>; ACap: Integer): string;
var Shown, I: Integer;
begin
  Result:= '';
  if (AItems = nil) or (AItems.Count = 0) then Exit;
  Shown:= if AItems.Count > ACap then ACap else AItems.Count;
  for I:= 0 to Shown - 1 do
  begin
    if I > 0 then Result:= Result + ', ';
    Result:= Result + AItems[I];
  end;
  if AItems.Count > ACap then
    Result:= Result + Format(' (+%d more)', [AItems.Count - ACap]);
end;

// ADP2 T4: fills AReadsCsv/AWritesCsv (capped, display-ready strings) for one
// routine. AProc/ABody are the SAME defProc/body nodes Analyze already
// matched for Cyclomatic -- no second AST scan.
//
// FINDING THE OWNING CLASS -- ASym.ParentId IS usable here (ADP2 T4 fix wave:
// root-cause identity resolution). It used to NOT be: ASym was the caller's
// PRE-INSERT ParseRes.Symbols[I], so ASym.Id/.FileId were not yet assigned and
// ASym.ParentId was still an untranslated IN-ARRAY INDEX (DRagLint.Core.
// Indexer.IndexFile's symbols loop only translated parent_id to the real
// symbols.id on its OWN local copy, immediately before that loop's own
// FStore.UpsertSymbol call -- the facts loop, which calls Analyze, used to
// re-read the SAME untranslated ParseRes.Symbols[I] afterwards). This
// function used to work around that by re-resolving the routine's ALREADY-
// INSERTED row via AStore.FindFileIdByPath(<the source path, then a parameter
// of this routine; dropped in the v23 sweep once nothing read it>) + AStore.
// FindEnclosingRoutineByImpl(FileId, ASym.ImplStartLine) -- three SQL
// round-trips per routine, always-on, corpus-wide. The indexer's facts loop
// now resolves identity BEFORE calling Analyze instead (Id := the
// just-inserted DB id, FileId := the open file-tx's FileId, ParentId :=
// translated from its in-array index via the same IdxToId map the symbols
// loop uses) -- a pure in-memory fixup, no DB round-trip -- so ASym.ParentId
// (and .Id/.FileId) can be trusted directly here, and by every later fact
// group (T5-T8) that needs the owning symbol's identity: just read
// ASym.ParentId, do not re-resolve it via FindFileIdByPath/
// FindEnclosingRoutineByImpl.
//
// Fields considered are the resolved owning class's DIRECT children
// (AScope, the file's own symbols) filtered to Kind = skField: OWN-CLASS fields
// only. Inherited fields are resolved by TIndexer.ApplyInheritedFieldFacts
// AFTER the ancestry stage (spec F2); this function only HOLDS the
// unclassified names for it (F1): AHeldReads/AHeldWrites carry every bare
// identifier that is neither a local/param/Result nor an own field, as
// written, deduped case-insensitively, in body order. Own fields always win
// a name collision because a name classified here never reaches the held
// list (F4). AOwnReads/AOwnWrites are the UNCAPPED own lists behind the two
// capped CSVs. A free routine (ASym.ParentId <= 0) yields '' for both CSVs
// and empty arrays -- the renderer then omits the whole Reads/Writes line.
procedure AnalyzeReadsWrites(const AProc, ABody: TTSNode; const ASrc: TBytes;  // dl:ok too-many-parameters@3212, unused-parameter@237a -- REVIEWED 2026-11-22 (SLZ-S07 re-read after the layout/if-expression passes changed the body; signature untouched, still 12 parameters): AProc is unused but removing it is a code change in a fingerprint unit, out of scope for a comment-only pass; 12 parameters: the two own + two held out-arrays are the F1 contract with ApplyInheritedFieldFacts; grouping them into a record is a separate refactor
  const ASym: TSymbol; AScope: TSymbolFactsScope; AVars: TRoutineVarTable;
  out AReadsCsv, AWritesCsv: string;
  out AOwnReads, AOwnWrites, AHeldReads, AHeldWrites: TArray<string>);
var
  Fields                 : TDictionary<string, string>;
  Reads, Writes          : TList<string>;
  UnresReads, UnresWrites: TList<string>;
begin
  AReadsCsv := '';
  AWritesCsv:= '';
  SetLength(AOwnReads , 0);
  SetLength(AOwnWrites, 0);
  SetLength(AHeldReads, 0);
  SetLength(AHeldWrites, 0);
  if ABody.IsNull then Exit;
  // ADP2 T4 fix wave: ASym's identity is resolved by the caller (the
  // indexer's facts loop) before Analyze is called -- see this function's
  // header comment above -- so ASym.ParentId is read directly here, no
  // FindFileIdByPath/FindEnclosingRoutineByImpl re-resolution needed.
  if ASym.ParentId <= 0 then Exit; // free routine (no owning class) -- nothing to classify

  Fields     := AScope.FieldNames(ASym.ParentId); { per class, not per routine -- see TSymbolFactsScope }
  Reads      := TList<string>.Create;
  Writes     := TList<string>.Create;
  UnresReads := TList<string>.Create;
  UnresWrites:= TList<string>.Create;
  try
    // v23: no early exit on Fields.Count = 0 -- the owning class may have no
    // own fields and still inherit some; the held lists carry the candidates.
    // AVars: params/locals/Result shadow same-named fields (built once by Analyze).
    WalkFieldRW(ABody, ASrc, Fields, AVars, Reads, Writes, UnresReads, UnresWrites);

    AReadsCsv  := JoinCappedDisplay(Reads, FIELD_RW_CAP);
    AWritesCsv := JoinCappedDisplay(Writes, FIELD_RW_CAP);
    AOwnReads  := Reads.ToArray;
    AOwnWrites := Writes.ToArray;
    AHeldReads := UnresReads.ToArray;
    AHeldWrites:= UnresWrites.ToArray;
  finally
    UnresWrites.Free;
    UnresReads.Free;
    Writes.Free;
    Reads.Free;
  end;
end;

// v(ADP3 T11): the var/out parameters this routine writes THROUGH, as a
// display-ready 'AList (var), AReason (out)' string. '' when the routine
// mutates none, which is what makes the renderer omit the whole line.
//
// This closes the gap ADP2 T4 left open by design: AnalyzeReadsWrites resolves
// identifiers against the owning class's FIELDS, so a free procedure whose
// entire job is to fill an `out` parameter reported nothing at all.
//
// NO SECOND PARSE, NO SECOND VAR TABLE PASS. AProc/ABody are the SAME nodes
// Analyze already matched for Cyclomatic/AnalyzeReadsWrites, and the parameter
// MODES come from DRagLint.Analysis.Flow.Lattices' TRoutineVarTable -- the one
// place in this codebase that already parses `var`/`out`/`const` modifiers off
// a declArg (see its AddArgs). ASym.Signature was the alternative the plan
// offered; it was read and rejected: it is a re-serialized string that would
// need a SECOND modifier parser, and the indexed Signature is empty often
// enough (see AnalyzeReadsWrites' own HasReturn note in Doc.Drift) that the
// fact would silently go missing. The var table is AST-grounded and already
// built for every routine this walk runs on. TRoutineVar.Display -- added by
// this task -- carries the DECLARATION spelling, so the rendered name is the
// one the author wrote, not the (possibly differently-cased) use site.
//
// WHAT COUNTS AS A MUTATION. Deliberately the same shapes WalkFieldRW treats
// as writes:
//   - 'assignment' with a BARE-IDENTIFIER lhs        -> mutation.
//   - 'assignment' with an INDEXED lhs (`AList[0] :=`, `A[i][j] :=`) whose
//     base resolves to a bare identifier -> mutation. Not a guess: `A[i] := v`
//     cannot execute without writing through A. This rule was here FIRST
//     (WalkFieldRW declined every indexed lhs until v(D4), when its
//     IndexedFieldWriteBase adopted the same claim for FIELDS, one dot further:
//     it also takes `F[i].Member :=`). The two are hand-expanded near-twins,
//     not one routine: BaseIdentOfLhs below descends ANY wrapper up to 8 hops
//     and stops dead at the first exprDot, so `A[i].Member :=` is NOT a
//     mutation here, while IndexedFieldWriteBase admits exactly one leading
//     exprDot over an exprSubscript and at most two subscript hops. Here the
//     base must resolve to a var/out parameter of THIS routine or nothing is
//     reported.
//   - 'exprCall' on Inc/Dec, first argument a bare identifier -> mutation.
//
// WHAT IS DELIBERATELY NOT DETECTED, absence over a wrong fact:
//   - an ordinary call's var argument, `SetLength(AList, N)` most notably.
//     Resolving whether an arbitrary callee's parameter is var/out is the
//     cross-referenced work ADP2 T4 explicitly declined, and SetLength is not
//     special-cased because a curated intrinsic list is a maintenance surface
//     that silently under-reports everything not on it. tests\autodoc\
//     fixtures\docp3\mutates.pas carries the SetLength form next to a real
//     indexed write precisely so the case is on file if this is ever revisited.
//   - a DOT lhs, `AObj.Field := X`. For a record parameter that IS a mutation;
//     for a class-typed one it mutates the POINTEE, not the parameter, and the
//     two are indistinguishable here without type resolution. Reporting both
//     would make 'Mutates:' mean two different things.
//
// Capped at FIELD_RW_CAP with the same ' (+N more)' suffix as Reads/Writes, via
// the shared JoinCappedDisplay -- one cap rule for every display-ready column.
procedure WalkMutatedParams(const N: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable; AOut: TList<string>);

  // The bare identifier an assignment LHS ultimately writes through, or a null
  // node when the shape is one this fact does not claim. Descends through
  // indexing/call-shaped wrappers (`A[i]`, `A[i][j]`) via the entity/lhs field
  // or the first named child, and STOPS DEAD at an 'exprDot' -- see the header.
  // The iteration cap is a cheap guard against a pathological/malformed tree,
  // never a semantic limit: real LHS nesting is one or two levels.
  function BaseIdentOfLhs(const ALhs: TTSNode): TTSNode;
  var Cur, Nxt: TTSNode; Guard: Integer;
  begin
    Result:= Default(TTSNode);
    Cur   := ALhs;
    for Guard:= 0 to 7 do
    begin
      if Cur.IsNull then Exit;
      if Cur.NodeType = 'identifier' then Exit(Cur);
      if Cur.NodeType = 'exprDot' then Exit;      // mutates the pointee, not the param
      Nxt:= Cur.ChildByField('entity');
      if Nxt.IsNull then Nxt:= Cur.ChildByField('lhs');
      if Nxt.IsNull and (Cur.NamedChildCount > 0) then Nxt:= Cur.NamedChild(0);
      if Nxt.IsNull then Exit;
      Cur:= Nxt;
    end;
  end;

  // Records AIdent when it resolves to a var/out parameter of this routine.
  // Deduped on the DISPLAY string, so a parameter written many times appears
  // once, in first-write order.
  procedure MarkMutation(const AIdent: TTSNode);
  var Idx: Integer; RV: TRoutineVar; Disp: string;
  begin
    if AIdent.IsNull or (AIdent.NodeType <> 'identifier') or (AVars = nil) then Exit;
    Idx:= AVars.IndexOf(LowerCase(Trim(FieldNodeStr(AIdent, ASrc))));
    if Idx < 0 then Exit;
    RV:= AVars.Get(Idx);
    if (RV.Kind not in [vkParamVar, vkParamOut]) then Exit;
    Disp:= if RV.Kind = vkParamVar then RV.Display + ' (var)' else RV.Display + ' (out)';
    if AOut.IndexOf(Disp) < 0 then AOut.Add(Disp);
  end;

var
  I       : Integer;
  Lhs, Rhs: TTSNode ;
  Ent, Arg: TTSNode ;
begin
  if N.IsNull then Exit;

  if N.NodeType = 'assignment' then
  begin
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then
      MarkMutation(Lhs)
    else
      MarkMutation(BaseIdentOfLhs(Lhs));
    // The LHS subtree is still walked: an index expression can itself contain
    // a nested assignment/Inc in exotic code, and the RHS always can.
    WalkMutatedParams(Lhs, ASrc, AVars, AOut);
    WalkMutatedParams(Rhs, ASrc, AVars, AOut);
    Exit;
  end;

  if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    Arg:= N.ChildByField('args');
    if IsIncOrDecEntity(Ent, ASrc) and (not Arg.IsNull) and (Arg.NamedChildCount > 0) then
      MarkMutation(Arg.NamedChild(0));
    // Fall through to the generic recursion below rather than returning: an
    // ordinary call's arguments can hold assignments (an inline lambda body).
  end;

  for I:= 0 to N.NamedChildCount - 1 do
    WalkMutatedParams(N.NamedChild(I), ASrc, AVars, AOut);
end;

// v(ADP3 T11): fills the display-ready `Mutates:` string for one routine. See
// WalkMutatedParams' header (immediately above) for the derivation rules and
// for what is deliberately not detected. AProc/ABody are the SAME nodes Analyze
// already matched -- no second AST scan.
function AnalyzeMutatesParams(const ABody: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): string;
var
  Hits: TList<string>;
begin
  Result:= '';
  if ABody.IsNull then Exit;
  Hits:= TList<string>.Create;
  try
    WalkMutatedParams(ABody, ASrc, AVars, Hits);
    Result:= JoinCappedDisplay(Hits, FIELD_RW_CAP);
  finally
    Hits.Free;
  end;
end;

// 1.56 B5 (lane EXT-C1): MUST-WRITE FACTS -- column symbol_facts.must_writes.
//
// The names a routine writes on EVERY path that returns normally to its caller,
// comma separated (no blank), in first-write order:
//   Result            -- `Result := v`, `FunctionName := v`, `Exit(v)`
//   a var / out parameter, as declared -- `pOut := v`
//   an OWN field of the routine's class / record, as declared -- `FField := v`,
//                        `Self.FField := v`
// '' = nothing proven (or the routine has no body / its flow graph is skipped).
//
// This is a PROOF fact: the happens-before engine (check-init, spec
// 2026-11-17-happens-before-design.md 5.3 / 5.5, phase 3) reads it as
// "after a normal return of this routine the target has been assigned". So every
// doubt resolves to ABSENCE, never to a claim -- the opposite bias to
// TDefiniteAssignment (DRagLint.Analysis.Flow.Lattices), which exists to keep
// function-result-not-set quiet and therefore counts a variable merely PASSED
// to a call as assigned. That lattice must not be reused here.
//
// HOW. A forward must-analysis over the routine's TCfg (built with
// APruneConstLoops, the same shape check-init's TIntraSolver solves): one bit
// per target and block, meet = AND over the reachable predecessors, entry =
// nothing written. The answer is the AND over the predecessors of the synthetic
// Exit block that are reachable and not TCfgBlock.NoReturn (a `raise`, Abort or
// Halt does not return normally). A routine with no normally-returning path at
// all yields '' (the vacuous "everything" would be a claim about nothing).
//
// WHAT COUNTS AS A WRITE -- one statement-level CFG item, nothing inside it:
//   - an `assignment` whose lhs is a BARE identifier, or `Self.<identifier>`;
//   - a valued `Exit(v)` (Result), through Cfg.IsValuedExit.
// The name is resolved like WalkFieldRW resolves it: the routine's own
// variable table first (IndexOfAt, so an inline `var` re-declaration shadows),
// then the owning type's OWN fields. A local, a value or a const parameter of
// the same name therefore HIDES the field and nothing is reported.
//
// WHAT DELIBERATELY DOES NOT COUNT, absence over a wrong proof:
//   - `X := nil`. check-init separates a counting writer from a nil write
//     (reason code nil-write-only); a fact that listed it could not be told
//     apart from a real initialisation.
//   - a PARTIAL write: `pRec.X := v`, `FArr[i] := v`, `FObj.Prop := v`.
//   - Inc / Dec / a var or out ARGUMENT of a call (`SetLength(FArr, n)`,
//     `TryGet(k, pOut)`): the callee's parameter mode is not known per file.
//     The consumer has the call graph and the callee's own must_writes.
//   - an item inside a `with` body (TCfgItem.Opaque): the bare name may be a
//     member of the with-entity.
//   - anything inside an anonymous method or a nested routine: it is not run by
//     this routine's flow (it is not a CFG item of it).
//   - anything inside the try body of a try..except whose except part is EMPTY.
//     TCfg emits no handler block for it, so the "body raised part-way and the
//     exception was swallowed" path into the code after the try has no edge;
//     counting such a write would prove what the graph cannot see. A try..except
//     WITH a handler is modelled by TCfg (pre-try state -> handler) and needs
//     no special case; try..finally does not swallow.
//   - an INHERITED field: only own fields are known when a file's facts are
//     computed (the ancestry stage runs later; see AnalyzeReadsWrites).
//   - a `Self.X` write when X is also a routine variable: the stored name
//     could not say which of the two was meant.
const
  MUST_RESULT_NAME  = 'Result';
  MUST_RESULT_KEY   = 'result';
  MUST_SELF_KEY     = 'self';
  MUST_NIL_KEY      = 'nil';
  MUST_EXIT_KEY     = 'exit';
  MUST_SEPARATOR    = ',';
  MUST_NODE_ASSIGN  = 'assignment';
  MUST_NODE_IDENT   = 'identifier';
  MUST_NODE_DOT     = 'exprDot';
  MUST_NODE_CALL    = 'exprCall';
  MUST_NODE_TRY     = 'try';
  MUST_NODE_EXCEPT  = 'kExcept';
  MUST_NODE_HANDLER = 'exceptionHandler';
  MUST_NODE_STMTS   = 'statements';
  MUST_NODE_LAMBDA  = 'lambda';
  MUST_NODE_DEFPROC = 'defProc';
  MUST_FIELD_LHS    = 'lhs';
  MUST_FIELD_RHS    = 'rhs';
  MUST_FIELD_TRY    = 'try';
  MUST_FIELD_ENTITY = 'entity';

type
  { One must-write candidate of the routine under analysis. }
  TMustTarget = record
    Name    : string;  // as stored: 'Result', the parameter / field as declared
    FirstPos: Integer; // byte offset of its first counted write (output order)
    AtExit  : Boolean; // written on every normally-returning path
  end;

  { The must-write analysis of ONE routine; see the header above. Not thread-safe;
    created and freed inside AnalyzeMustWrites. Borrows the CFG, the variable
    table and the field map -- owns only its own lists. }
  TMustWriteSolver = class
  strict private
    FCfg    : TCfg;
    FSrc    : TBytes;
    FVars   : TRoutineVarTable;
    FFields : TDictionary<string, string>;
    FTargets: TList<TMustTarget>;
    FIndex  : TDictionary<string, Integer>;       // lower-case stored name -> index in FTargets
    FSwallow: TList<TPair<Integer, Integer>>;     // [start, end) bytes of try bodies with an empty except
    FGen    : TArray<TArray<Integer>>;            // per block: the target indexes its items write
    FReach  : TArray<Boolean>;
    procedure CollectSwallowed(const N: TTSNode);
    function InSwallowed(const N: TTSNode): Boolean;
    function ResolveName(const AIdent: TTSNode; AViaSelf: Boolean): string;
    function TargetOf(const AItem: TCfgItem): string;
    procedure CollectGen;
    procedure ComputeReach;
    procedure Solve;
  public
    constructor Create(ACfg: TCfg; const ASrc: TBytes; AVars: TRoutineVarTable; AFields: TDictionary<string, string>);
    destructor Destroy; override;
    function Run: string;
  end;

constructor TMustWriteSolver.Create(ACfg: TCfg; const ASrc: TBytes; AVars: TRoutineVarTable;
  AFields: TDictionary<string, string>);
begin
  inherited Create;
  FCfg    := ACfg;
  FSrc    := ASrc;
  FVars   := AVars;
  FFields := AFields;
  FTargets:= TList<TMustTarget>.Create;
  FIndex  := TDictionary<string, Integer>.Create;
  FSwallow:= TList<TPair<Integer, Integer>>.Create;
end;

destructor TMustWriteSolver.Destroy;
begin
  FSwallow.Free;
  FIndex.Free;
  FTargets.Free;
  inherited;
end;

{ Records the try body of every try..except with an EMPTY except part under N.
  Nested routines and anonymous methods are their own flow and are not entered. }
procedure TMustWriteSolver.CollectSwallowed(const N: TTSNode);
var
  I                 : Integer;
  C, Body           : TTSNode;
  InExcept, Swallows: Boolean;
begin
  if N.IsNull then Exit;
  if N.NodeType = MUST_NODE_TRY then
  begin
    InExcept:= False;
    Swallows:= False;
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(I);
      if C.NodeType = MUST_NODE_EXCEPT then
      begin
        InExcept:= True;
        Swallows:= True;
      end
      else if InExcept and ((C.NodeType = MUST_NODE_HANDLER) or (C.NodeType = MUST_NODE_STMTS)) then
        Swallows:= False;
    end;
    Body:= N.ChildByField(MUST_FIELD_TRY);
    if Swallows and (not Body.IsNull) then
      FSwallow.Add(TPair<Integer, Integer>.Create(Integer(Body.StartByte), Integer(Body.EndByte)));
  end;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if (C.NodeType <> MUST_NODE_DEFPROC) and (C.NodeType <> MUST_NODE_LAMBDA) then CollectSwallowed(C);
  end;
end;

function TMustWriteSolver.InSwallowed(const N: TTSNode): Boolean;
var
  R: TPair<Integer, Integer>;
begin
  for R in FSwallow do
    if (Integer(N.StartByte) >= R.Key) and (Integer(N.EndByte) <= R.Value) then Exit(True);
  Result:= False;
end;

{ The stored name AIdent writes to, or '' when it is not a must-write target.
  AViaSelf: the identifier is the member of `Self.<member>` -- only a field then. }
function TMustWriteSolver.ResolveName(const AIdent: TTSNode; AViaSelf: Boolean): string;
var
  Key: string;
  Idx: Integer;
  RV : TRoutineVar;
begin
  Result:= '';
  if AIdent.IsNull or (AIdent.NodeType <> MUST_NODE_IDENT) then Exit;
  Key:= LowerCase(Trim(FieldNodeStr(AIdent, FSrc)));
  if Key = '' then Exit;
  Idx:= if FVars <> nil then FVars.IndexOfAt(Key, Integer(AIdent.StartByte)) else -1;
  if Idx < 0 then
  begin
    if (FFields = nil) or (not FFields.TryGetValue(Key, Result)) then Result:= '';
  end
  else if not AViaSelf then // Self.X beside a routine variable X: ambiguous as a stored name
  begin
    RV:= FVars.Get(Idx);
    if RV.Kind = vkResult then Result:= MUST_RESULT_NAME
    else if RV.Kind in [vkParamVar, vkParamOut] then Result:= RV.Display;
    // else a local / value / const parameter hides a same-named field
  end;
end;

function TMustWriteSolver.TargetOf(const AItem: TCfgItem): string;
var
  N, Lhs, Rhs: TTSNode;
begin
  Result:= '';
  N:= AItem.Node;
  if AItem.Opaque or N.IsNull or InSwallowed(N) then Exit;
  if N.NodeType = MUST_NODE_ASSIGN then
  begin
    Lhs:= N.ChildByField(MUST_FIELD_LHS);
    Rhs:= N.ChildByField(MUST_FIELD_RHS);
    if Lhs.IsNull or Rhs.IsNull then Exit;
    if LowerCase(Trim(FieldNodeStr(Rhs, FSrc))) = MUST_NIL_KEY then Exit;
    if Lhs.NodeType = MUST_NODE_IDENT then
      Result:= ResolveName(Lhs, False)
    else if (Lhs.NodeType = MUST_NODE_DOT)
      and (LowerCase(Trim(FieldNodeStr(Lhs.ChildByField(MUST_FIELD_LHS), FSrc))) = MUST_SELF_KEY) then
      Result:= ResolveName(Lhs.ChildByField(MUST_FIELD_RHS), True);
  end
  else if IsValuedExit(N, FSrc) and (FVars <> nil) and (FVars.IndexOf(MUST_RESULT_KEY) >= 0) then
    Result:= MUST_RESULT_NAME;
end;

procedure TMustWriteSolver.CollectGen;
var
  B, I, Idx: Integer;
  Name     : string;
  T        : TMustTarget;
  Pos      : Integer;
begin
  SetLength(FGen, FCfg.Blocks.Count);
  for B:= 0 to FCfg.Blocks.Count - 1 do
    for I:= 0 to FCfg.Blocks[B].Items.Count - 1 do
    begin
      Name:= TargetOf(FCfg.Blocks[B].Items[I]);
      if Name = '' then Continue;
      Pos:= Integer(FCfg.Blocks[B].Items[I].Node.StartByte);
      if FIndex.TryGetValue(LowerCase(Name), Idx) then
      begin
        T:= FTargets[Idx];
        if Pos < T.FirstPos then
        begin
          T.FirstPos:= Pos;
          FTargets[Idx]:= T;
        end;
      end
      else
      begin
        T.Name    := Name;
        T.FirstPos:= Pos;
        T.AtExit  := False;
        Idx:= FTargets.Add(T);
        FIndex.Add(LowerCase(Name), Idx);
      end;
      FGen[B]:= FGen[B] + [Idx];
    end;
end;

procedure TMustWriteSolver.ComputeReach;
var
  Work: TStack<Integer>;
  S   : Integer;
begin
  SetLength(FReach, FCfg.Blocks.Count);
  Work:= TStack<Integer>.Create;
  try
    FReach[FCfg.EntryIdx]:= True;
    Work.Push(FCfg.EntryIdx);
    while Work.Count > 0 do
      for S in FCfg.Blocks[Work.Pop].Succ do  // dl:ok index-possibly-out-of-range@5c77 -- a block index out of TCfg.Succ / Pred, and FReach / OutB are sized to FCfg.Blocks.Count
        if not FReach[S] then
        begin
          FReach[S]:= True;
          Work.Push(S);
        end;
  finally
    Work.Free;
  end;
end;

{ Greatest fixpoint: every reachable block starts at "all written" and only loses bits. }
procedure TMustWriteSolver.Solve;
var
  N, K, B, P, I : Integer;
  OutB          : TArray<TArray<Boolean>>;
  V, Changed    : Boolean;
  AnyExit       : Boolean;
  T             : TMustTarget;
begin
  N:= FCfg.Blocks.Count;
  SetLength(OutB, N, FTargets.Count);
  for B:= 0 to N - 1 do
    for K:= 0 to FTargets.Count - 1 do OutB[B][K]:= FReach[B];
  repeat
    Changed:= False;
    for B:= 0 to N - 1 do
    begin
      if not FReach[B] then Continue;
      for K:= 0 to FTargets.Count - 1 do
      begin
        V:= B <> FCfg.EntryIdx;
        if V then
          for P in FCfg.Blocks[B].Pred do  // dl:ok index-possibly-out-of-range@47f8 -- a block index out of TCfg.Succ / Pred, and FReach / OutB are sized to FCfg.Blocks.Count
            if FReach[P] and (not OutB[P][K]) then
            begin
              V:= False;
              Break;
            end;
        if not V then
          for I in FGen[B] do
            if I = K then
            begin
              V:= True;
              Break;
            end;
        if V <> OutB[B][K] then
        begin
          OutB[B][K]:= V;
          Changed:= True;
        end;
      end;
    end;
  until not Changed;

  for K:= 0 to FTargets.Count - 1 do
  begin
    V      := True;
    AnyExit:= False;
    for P in FCfg.Blocks[FCfg.ExitIdx].Pred do  // dl:ok index-possibly-out-of-range@7884 -- a block index out of TCfg.Succ / Pred, and FReach / OutB are sized to FCfg.Blocks.Count
      if FReach[P] and (not FCfg.Blocks[P].NoReturn) then
      begin
        AnyExit:= True;
        V      := V and OutB[P][K];
      end;
    T       := FTargets[K];
    T.AtExit:= AnyExit and V;
    FTargets[K]:= T;
  end;
end;

function TMustWriteSolver.Run: string;
var
  Body : TTSNode;
  Hits : TList<TMustTarget>;
  T    : TMustTarget;
begin
  Result:= '';
  if FCfg.Skipped then Exit; // goto / asm: no flow graph, nothing proven
  Body:= FCfg.RoutineNode.ChildByField('body');
  if Body.IsNull then Body:= FCfg.RoutineNode;
  CollectSwallowed(Body);
  CollectGen;
  if FTargets.Count = 0 then Exit;
  ComputeReach;
  Solve;
  Hits:= TList<TMustTarget>.Create;
  try
    for T in FTargets do
      if T.AtExit then Hits.Add(T);
    Hits.Sort(TComparer<TMustTarget>.Construct(
      function(const ALeft, ARight: TMustTarget): Integer
      begin
        Result:= ALeft.FirstPos - ARight.FirstPos;
      end));
    for T in Hits do
      Result:= if Result = '' then T.Name else Result + MUST_SEPARATOR + T.Name;
  finally
    Hits.Free;
  end;
end;

{ True when the subtree holds an assignment or an `Exit(...)` call outside any nested routine /
  anonymous method: the cheap gate that keeps AnalyzeMustWrites from building a flow graph for a
  routine that cannot have a must-write. }
function HasMustWriteCandidate(const N: TTSNode; const ASrc: TBytes): Boolean;
var
  I: Integer;
  C: TTSNode;
begin
  Result:= False;
  if N.IsNull then Exit;
  if N.NodeType = MUST_NODE_ASSIGN then Exit(True);
  if (N.NodeType = MUST_NODE_CALL)
    and (LowerCase(Trim(FieldNodeStr(N.ChildByField(MUST_FIELD_ENTITY), ASrc))) = MUST_EXIT_KEY) then Exit(True);
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if (C.NodeType <> MUST_NODE_DEFPROC) and (C.NodeType <> MUST_NODE_LAMBDA) and HasMustWriteCandidate(C, ASrc) then
      Exit(True);
  end;
end;

// 1.56 B5: fills symbol_facts.must_writes for one routine -- see the header above
// TMustWriteSolver for the contract. AProc is the SAME defProc Analyze matched;
// AVars its variable table (nil only with a null body); AFields the owning type's
// own fields by lower-case name (nil for a free or nested routine). All three are
// borrowed. Costs one TCfg build per routine that has a candidate write.
function AnalyzeMustWrites(const AProc: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable;
  AFields: TDictionary<string, string>): string;
var
  Body  : TTSNode;
  Cfg   : TCfg;
  Solver: TMustWriteSolver;
begin
  Result:= '';
  if AProc.IsNull then Exit;
  Body:= AProc.ChildByField('body');
  if Body.IsNull or (not HasMustWriteCandidate(Body, ASrc)) then Exit;
  Cfg:= TCfgBuilder.Build(AProc, ASrc, True);
  try
    Solver:= TMustWriteSolver.Create(Cfg, ASrc, AVars, AFields);
    try
      Result:= Solver.Run;
    finally
      Solver.Free;
    end;
  finally
    Cfg.Free;
  end;
end;

const
  // v(ADP3 T12): curated UI base types + globals. ENGINE KNOWLEDGE, not user
  // configuration -- it lives here, next to the analysis that consumes it, not
  // in the manifest. A STALE list UNDER-reports (the fact is simply omitted),
  // it never emits a false claim, so growing it later is safe and
  // non-breaking. That asymmetry is the whole reason the fact is
  // positive-findings-only: see AnalyzeUiAffinity's header.
  UI_BASE_TYPES: array[0..9] of string = (
    'TControl', 'TWinControl', 'TForm', 'TFrame', 'TCustomForm',
    'TGraphicControl', 'TcxControl', 'TcxCustomGrid', 'TdxBar', 'TCustomPanel');
  UI_GLOBALS: array[0..1] of string = ('Application', 'Screen');

// v(ADP3 T12): strips a unit qualifier and any generic argument list from a
// declared-type text, leaving the bare type name. '' when there is none.
function BareTypeName(const ATypeName: string): string;
var P: Integer;
begin
  Result:= Trim(ATypeName);
  if Result = '' then Exit;
  P:= Pos('<', Result);
  if P > 0 then Result:= Trim(Copy(Result, 1, P - 1));
  P:= Result.LastDelimiter('.'); // Vcl.Forms.TForm -> TForm
  if P >= 0 then Result:= Trim(Copy(Result, P + 2, MaxInt));
end;

// v(ADP3 T12): True when ATypeName is, or descends from, a curated UI base
// type. Two arms, in cost order:
//   1. DIRECT NAME -- the (qualifier-stripped) type name is itself on
//      UI_BASE_TYPES. No store access at all.
//   2. ANCESTRY -- the name resolves to a class symbol whose ancestor CHAIN
//      reaches a curated name. This is what catches the shape real code is
//      actually made of: `TMyPanel = class(TCustomPanel)`, or any generated
//      form class, whose OWN name will never be on any list.
// Unresolvable -> False. Absence over a wrong claim, the same stance
// IsReferenceTypeName takes for its own tier-1 ground truth.
//
// THE CHAIN IS WALKED VIA TSymbol.Heritage, NOT GetTransitiveAncestors, and
// that is a hard requirement of running at INDEX time rather than render time.
// type_ancestors is populated by the RESOLVE pass, which runs AFTER the
// per-file facts loop; re-indexing a file cascades its old rows away first, so
// during Analyze that table is reliably EMPTY for the very file being analyzed.
// Reproduced directly: the direct-name arm passed while the ancestry arm
// returned nothing, on a first index AND on a forced re-index. Heritage is the
// parser's raw ancestor text and is written with the symbol row itself, one
// loop earlier, so it is the only ancestry signal that exists this early.
//
// Consequences, both accepted and both in the "under-report, never mis-report"
// direction: a cross-unit ancestor whose unit has not been indexed yet is
// invisible until the next run, and an ancestor named only through an alias the
// resolve pass would have followed is not followed here.
//
// ACache memoizes per lowercased bare name for the lifetime of ONE routine's
// analysis: a form method touches the same few control types repeatedly.
function IsUiTypeName(const AStore: ISymbolStore; const ATypeName: string;
  ACache: TDictionary<string, Boolean>): Boolean;

  // Walks the Heritage chain upward from a type NAME. Bounded by ADepth and by
  // ASeen (a cycle guard -- malformed/mutually-referencing heritage text must
  // not spin here, since this runs per identifier per routine, corpus-wide).
  function ChainReachesUi(const AName: string; ASeen: TStringList; ADepth: Integer): Boolean;
  var
    Cands: TArray<TSymbol>;
    Cand : TSymbol        ;
    Part : string         ;
    Bare : string         ;
  begin
    Result:= False;
    if (ADepth <= 0) or (AName = '') then Exit;
    if ASeen.IndexOf(LowerCase(AName)) >= 0 then Exit;
    ASeen.Add(LowerCase(AName));
    if MatchText(AName, UI_BASE_TYPES) then Exit(True);

    Cands:= AStore.FindSymbolsByExactName(AName);
    for Cand in Cands do
    begin
      if (Cand.Kind not in [skClass, skInterface]) then Continue;
      if Trim(Cand.Heritage) = '' then Continue;
      // Heritage is a raw 'TBar, IBaz' list: an ancestor class plus any
      // implemented interfaces. Every entry is followed -- a control type can
      // sit behind either position depending on how the class was declared.
      for Part in Cand.Heritage.Split([',']) do
      begin
        Bare:= BareTypeName(Part);
        if Bare = '' then Continue;
        if ChainReachesUi(Bare, ASeen, ADepth - 1) then Exit(True);
      end;
    end;
  end;

var
  Bare : string     ;
  Key  : string     ;
  Seen : TStringList;
begin
  Result:= False;
  Bare:= BareTypeName(ATypeName);
  if Bare = '' then Exit;

  Key:= LowerCase(Bare);
  if (ACache <> nil) and ACache.TryGetValue(Key, Result) then Exit;

  Seen:= TStringList.Create;
  try
    Seen.CaseSensitive:= False;
    Result:= ChainReachesUi(Bare, Seen, 16);
  finally
    Seen.Free;
  end;

  if ACache <> nil then ACache.AddOrSetValue(Key, Result);
end;

// v(ADP3 T12): collects the UI-typed identifiers one routine body touches.
// Node-shape rules are WalkFieldRW's, for the same reasons -- in particular
// 'exprDot' walks its LHS ONLY, because the RHS is a member NAME: without that,
// a method or property called `Application` would be counted as the VCL global.
//
// Resolution order per bare identifier, and the order is Pascal's own scoping:
//   1. a routine-scoped local/parameter (TRoutineVarTable) -> its declared type;
//   2. otherwise an own-class FIELD -> its declared type (a field symbol's
//      Signature column carries it, verified against a scratch index);
//   3. otherwise a curated GLOBAL name (Application/Screen), which a local or
//      field of the same name therefore correctly shadows.
// Anything that resolves to none of those is not reported.
//
// 1.71: whether a declared TYPE is UI-typed depends on classes of other files, so this walk only
// COLLECTS the typed candidates (distinct, in body order); CompleteSymbolFacts decides them.
procedure WalkUiTouches(const N: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable; AFieldTypes: TDictionary<string, TPair<string, string>>;
  ASeen: TDictionary<string, Boolean>; AOut: TList<TUiTouch>);

  procedure Add(const ADisplay, ATypeName: string; AIsGlobal: Boolean);
  var
    T  : TUiTouch;
    Key: string  ;
  begin
    Key:= ADisplay + #1 + ATypeName;
    if ASeen.ContainsKey(Key) then Exit;
    ASeen.Add(Key, True);
    T.Display := ADisplay;
    T.TypeName:= ATypeName;
    T.IsGlobal:= AIsGlobal;
    AOut.Add(T);
  end;

  procedure MarkIdent(const AIdent: TTSNode);
  var
    Raw, Key, Disp, TypeName: string;
    Idx : Integer;
    RV  : TRoutineVar;
    Pair: TPair<string, string>;
  begin
    if AIdent.IsNull or (AIdent.NodeType <> 'identifier') then Exit;
    Raw:= Trim(FieldNodeStr(AIdent, ASrc));
    if Raw = '' then Exit;
    Key:= LowerCase(Raw);

    Disp:= '';
    TypeName:= '';
    if AVars <> nil then
    begin
      Idx:= AVars.IndexOf(Key);
      if Idx >= 0 then
      begin
        RV:= AVars.Get(Idx);
        Disp:= RV.Display;
        TypeName:= RV.TypeText;
      end;
    end;
    if (Disp = '') and (AFieldTypes <> nil) and AFieldTypes.TryGetValue(Key, Pair) then
    begin
      Disp:= Pair.Key;
      TypeName:= Pair.Value;
    end;

    if Disp = '' then
    begin
      // Neither a routine var nor an own-class field: the curated globals are
      // the only remaining way an identifier can be a UI touch.
      if not MatchText(Raw, UI_GLOBALS) then Exit;
      Add(Raw, '', True);
      Exit;
    end;

    if BareTypeName(TypeName) = '' then Exit; { no type text: never UI (IsUiTypeName) }
    Add(Disp, TypeName, False);
  end;

var
  I  : Integer;
  Ent: TTSNode;
begin
  if N.IsNull then Exit;

  if N.NodeType = 'identifier' then
  begin
    MarkIdent(N);
    Exit;
  end;

  if N.NodeType = 'exprDot' then
  begin
    WalkUiTouches(N.ChildByField('lhs'), ASrc, AVars, AFieldTypes, ASeen, AOut);
    Exit; // rhs = member name, never itself a variable reference
  end;

  if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    WalkUiTouches(Ent, ASrc, AVars, AFieldTypes, ASeen, AOut);
    var ArgsN: TTSNode:= N.ChildByField('args');
    if not ArgsN.IsNull then
      for I:= 0 to ArgsN.NamedChildCount - 1 do
        WalkUiTouches(ArgsN.NamedChild(I), ASrc, AVars, AFieldTypes, ASeen, AOut);
    Exit;
  end;

  for I:= 0 to N.NamedChildCount - 1 do
    WalkUiTouches(N.NamedChild(I), ASrc, AVars, AFieldTypes, ASeen, AOut);
end;

// v(ADP3 T12): the candidates of one routine's UI-affinity string -- the controls/globals it
// touches, e.g. 'FPanel, Application'; CompleteSymbolFacts keeps the UI-typed ones and joins them
// ('' when none was detected). AProc/ABody are the SAME nodes Analyze already matched.
//
// POSITIVE FINDINGS ONLY. This fact can say "a UI touch WAS detected"; it can
// never say the converse. An empty result means "nothing was detected", NOT
// "this routine is thread-safe", and no caller may render it as the latter --
// the curated list under-reports by construction (a control type nobody has
// added yet is invisible), so a thread-safety claim built on it would be false
// exactly when it mattered most. tests\autodoc\run_doc_p3_ui.ps1 asserts the
// words 'thread-safe'/'thread safe' appear in no generated block, permanently.
function AnalyzeUiAffinity(const ABody: TTSNode; const ASrc: TBytes;
  const ASym: TSymbol; AScope: TSymbolFactsScope; AVars: TRoutineVarTable): TArray<TUiTouch>;
var
  Seen: TDictionary<string, Boolean>;
  Hits: TList<TUiTouch>             ;
begin
  Result:= nil;
  if ABody.IsNull then Exit;
  Seen:= TDictionary<string, Boolean>.Create;
  Hits:= TList<TUiTouch>.Create;
  try
    // Own-class fields only, the same scope AnalyzeReadsWrites uses (see its
    // header for why inherited fields are out of scope): display name + the
    // declared type text, which for a field symbol lives in Signature. Empty
    // for a free routine (ParentId <= 0). Per class, not per routine -- see
    // TSymbolFactsScope.
    WalkUiTouches(ABody, ASrc, AVars, AScope.FieldTypes(ASym.ParentId), Seen, Hits);
    Result:= Hits.ToArray;
  finally
    Hits.Free;
    Seen.Free;
  end;
end;

const
  // v(ADP3 T13): curated external-surface lists. Same discipline as
  // UI_BASE_TYPES (T12): engine knowledge, positive findings only, a stale list
  // under-reports and never lies.
  //
  // THE LISTS ARE SPLIT BY MATCH SHAPE, not just by category, and that split is
  // load-bearing. A bare name match would manufacture false claims on two of
  // the commonest identifiers in any Delphi codebase:
  //   * TYPE receivers ('TFile', 'TRegistry', ...) are matched ANYWHERE an
  //     identifier appears. They are type names, so a collision is unlikely and
  //     a `TFile` in the body means the RTL type in practice.
  //   * BARE INTRINSICS ('Reset', 'Rewrite', ...) are matched ONLY as the
  //     entity of a call that HAS ARGUMENTS. `Reset` and `CloseFile` are
  //     perfectly ordinary method names; the intrinsics always take a file
  //     variable, so requiring an argument list separates them from a user's
  //     own parameterless `Reset;` without needing type resolution.
  //   * TRANSACTION VERBS ('Commit', 'Rollback', ...) are matched ONLY as a DOT
  //     MEMBER name -- `ATxn.Commit`. A free routine called Commit is not a
  //     transaction, and the verbs are always invoked on a connection object.
  // Residual, accepted, and in the under-report direction: a file variable
  // opened through a helper this list does not name is invisible.
  TOUCH_TYPE_FILE    : array[0..3] of string = ('TFile', 'TDirectory', 'TPath', 'TStreamWriter');
  TOUCH_BARE_FILE    : array[0..3] of string = ('AssignFile', 'Rewrite', 'Reset', 'CloseFile');
  // 2.6 KNOWN26: the SysUtils / Windows routines that change the file system. Matched like the intrinsics (a call
  // WITH arguments), bare or qualified by the unit that declares them; Obj.DeleteFile(..) is the object's own business.
  TOUCH_FILE_WRITER  : array[0..23] of string = ('DeleteFile', 'DeleteFileA', 'DeleteFileW', 'RenameFile', 'CreateDir', 'ForceDirectories',
    'RemoveDir', 'MkDir', 'RmDir', 'FileCreate', 'FileSetDate', 'FileSetAttr', 'FileSetReadOnly', 'CopyFile', 'CopyFileEx', 'CopyFileW', 'MoveFile',
    'MoveFileEx', 'MoveFileW', 'CreateDirectory', 'CreateDirectoryW', 'RemoveDirectory', 'RemoveDirectoryW', 'CreateDirectoryEx');
  TOUCH_WRITER_UNIT  : array[0..5] of string = ('SysUtils', 'System.SysUtils', 'Windows', 'Winapi.Windows', 'FileCtrl', 'Vcl.FileCtrl');
  // 2.5 FPFIX25-6: TPath members that only work on path TEXT (no file, no directory, no environment read): a
  // routine that merely joins or splits a path does not touch the file system. GetTempPath, GetTempFileName,
  // GetHomePath and the like are NOT here -- they read the environment or create a file.
  TOUCH_PATH_TEXT    : array[0..9] of string = ('Combine', 'GetFileName', 'GetFileNameWithoutExtension',
    'GetExtension', 'GetDirectoryName', 'ChangeExtension', 'IsRelativePath', 'IsPathRooted', 'HasExtension',
    'GetPathRoot');
  TOUCH_TYPE_REGISTRY: array[0..1] of string = ('TRegistry', 'TRegistryIniFile');
  TOUCH_TYPE_NETWORK : array[0..3] of string = ('THTTPClient', 'TIdHTTP', 'TNetHTTPClient', 'TIdTCPClient');
  TOUCH_TXN_START    : array[0..0] of string = ('StartTransaction');
  TOUCH_TXN_COMMIT   : array[0..1] of string = ('Commit', 'CommitRetaining');
  TOUCH_TXN_ROLLBACK : array[0..1] of string = ('Rollback', 'RollbackRetaining');

type
  // v(ADP3 T13): what one body was observed to reach. Booleans, not lists: the
  // fact renders CATEGORIES, never call sites -- the call site is already in
  // 'Calls:', and repeating it here would be two facts that can disagree.
  TTouchFlags = record
    FileSys : Boolean;
    Registry: Boolean;
    Network : Boolean;
    TxnStart: Boolean;
    TxnCommit  : Boolean;
    TxnRollback: Boolean;
  end;

// v(ADP3 T13): single classification walk for the Touches fact. See the const
// block above for the match-shape rules, which this function is the executable
// form of. Recurses into every named child; the shape tests are applied at the
// 'exprCall'/'exprDot' nodes where the distinction is actually visible.
procedure WalkTouches(const N: TTSNode; const ASrc: TBytes; var AFlags: TTouchFlags);

  function IdentText(const ANode: TTSNode): string;
  begin
    Result:= '';
    if (not ANode.IsNull) and (ANode.NodeType = 'identifier') then
      Result:= Trim(FieldNodeStr(ANode, ASrc));
  end;

  // A TYPE receiver can appear anywhere; classify on the bare name alone.
  procedure MarkTypeName(const AName: string);
  begin
    if AName = '' then Exit;
    if MatchText(AName, TOUCH_TYPE_FILE    ) then AFlags.FileSys := True;
    if MatchText(AName, TOUCH_TYPE_REGISTRY) then AFlags.Registry:= True;
    if MatchText(AName, TOUCH_TYPE_NETWORK ) then AFlags.Network := True;
  end;

  // DeleteFile / SysUtils.DeleteFile, not SomeObject.DeleteFile.
  function IsFileWriter(const AEntity: TTSNode): Boolean;
  begin
    if AEntity.IsNull or (AEntity.NodeType <> 'exprDot') then Exit(MatchText(IdentText(AEntity), TOUCH_FILE_WRITER));
    Result:= MatchText(IdentText(AEntity.ChildByField('rhs')), TOUCH_FILE_WRITER) and
      MatchText(Trim(FieldNodeStr(AEntity.ChildByField('lhs'), ASrc)), TOUCH_WRITER_UNIT);
  end;

  // A dot MEMBER name -- the only shape a transaction verb is accepted in.
  procedure MarkMember(const AName: string);
  begin
    if AName = '' then Exit;
    if MatchText(AName, TOUCH_TXN_START   ) then AFlags.TxnStart   := True;
    if MatchText(AName, TOUCH_TXN_COMMIT  ) then AFlags.TxnCommit  := True;
    if MatchText(AName, TOUCH_TXN_ROLLBACK) then AFlags.TxnRollback:= True;
  end;

var
  I        : Integer;
  Ent, Args: TTSNode;
begin
  if N.IsNull then Exit;

  if N.NodeType = 'identifier' then
  begin
    MarkTypeName(IdentText(N));
    Exit;
  end;

  if N.NodeType = 'exprDot' then
  begin
    if SameText(IdentText(N.ChildByField('lhs')), 'TPath') and MatchText(IdentText(N.ChildByField('rhs')), TOUCH_PATH_TEXT) then
      Exit; // 2.5 FPFIX25-6: a path-text member is no file-system touch
    MarkMember(IdentText(N.ChildByField('rhs')));
    WalkTouches(N.ChildByField('lhs'), ASrc, AFlags);
    Exit;
  end;

  if N.NodeType = 'exprCall' then
  begin
    Ent := N.ChildByField('entity');
    Args:= N.ChildByField('args');
    // The bare intrinsics, and ONLY with an argument list -- see the const
    // block for why the argument requirement is what keeps `Reset;` out.
    if ((not Args.IsNull) and (Args.NamedChildCount > 0)) and (MatchText(IdentText(Ent), TOUCH_BARE_FILE) or IsFileWriter(Ent)) then AFlags.FileSys:= True;
    WalkTouches(Ent, ASrc, AFlags);
    if not Args.IsNull then
      for I:= 0 to Args.NamedChildCount - 1 do
        WalkTouches(Args.NamedChild(I), ASrc, AFlags);
    Exit;
  end;

  for I:= 0 to N.NamedChildCount - 1 do
    WalkTouches(N.NamedChild(I), ASrc, AFlags);
end;

// v(ADP3 T13): the external surfaces and transaction verbs one routine body
// reaches, as the stored wire string 'resources|transactions' -- for example
// 'file system, registry|starts, commits'. EITHER SIDE MAY BE EMPTY and the
// separator is always present when anything was found ('file system|',
// '|starts, commits'); '' when nothing was. The renderer splits on '|' and
// omits an empty side, so the two display lines stay independent while the
// column stays single. Categories and verbs are emitted in a FIXED order, never
// discovery order, so the same code always produces the same bytes.
function AnalyzeTouches(const ABody: TTSNode; const ASrc: TBytes): string;
var
  Flags: TTouchFlags;
  Res  : string     ;
  Txn  : string     ;

  procedure AddTo(var ATarget: string; const AWord: string);
  begin
    if ATarget <> '' then ATarget:= ATarget + ', ';
    ATarget:= ATarget + AWord;
  end;

begin
  Result:= '';
  if ABody.IsNull then Exit;
  Flags:= Default(TTouchFlags);
  WalkTouches(ABody, ASrc, Flags);

  Res:= '';
  if Flags.FileSys  then AddTo(Res, 'file system');
  if Flags.Registry then AddTo(Res, 'registry');
  if Flags.Network  then AddTo(Res, 'network');

  Txn:= '';
  if Flags.TxnStart    then AddTo(Txn, 'starts');
  if Flags.TxnCommit   then AddTo(Txn, 'commits');
  if Flags.TxnRollback then AddTo(Txn, 'rolls back');

  if (Res = '') and (Txn = '') then Exit;
  Result:= Res + '|' + Txn;
end;

// ADP2 T6: one .dfm's parsed event-binding map: HandlerName (lowercased key) -> display
// 'ObjectName.EventProp'.
//
// Reads the .dfm's bytes directly (TFile.ReadAllBytes, UNTRANSCODED) rather
// than via EnsureUtf8Bytes (DRagLint.Core.Encoding, what the indexer's OWN
// generic IndexFile pipeline applies before handing bytes to ANY IParser,
// including TDFMParser): EnsureUtf8Bytes' UTF-16-BOM sniff treats a leading
// $FF as a (possible) UTF-16LE BOM marker, which would risk mis-transcoding
// -- and so defeating -- a REAL binary DFM's own leading-$FF signature before
// ExtractDfmEventBindings ever gets to check it. This analyzer's .dfm read is
// independent of that pipeline (the .dfm may not even be a walked/indexed
// file in this run at all -- it is read purely as ASym's sibling), so
// reading raw bytes and letting ExtractDfmEventBindings apply its own
// binary-DFM guard on the UNMODIFIED first byte is the safer choice; event-
// binding identifiers are always plain ASCII regardless, so no real-world
// text DFM loses fidelity here.
//
// 1.71 FACTSPEED: the map lives in the file's TSymbolFactsScope (it was a unit-global single entry),
// and so does the answer "this unit has no form file" -- every routine of every plain unit used to ask
// the disk twice (.dfm, then .fmx), which was 97 % of this analysis.
procedure TSymbolFactsScope.LoadDfm(const ADfmPath: string);
var
  Bindings: TArray<TDfmEventBinding>;
  EB      : TDfmEventBinding        ;
  Key     : string                  ;
begin
  FDfmMap := TDictionary<string,string>.Create;
  Bindings:= nil;
  try
    Bindings:= ExtractDfmEventBindings(ReadFormBytes(ADfmPath));
  except  // dl:ok bare-except@fc5a -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
    Bindings:= nil; // unreadable/unparseable .dfm -- absence over a wrong fact
  end;
  for EB in Bindings do
  begin
    Key:= LowerCase(EB.HandlerName);
    FDfmRoot:= EB.RootClass;
    // EVERY wiring, in DOCUMENT order (ExtractDfmEventBindings' order), joined
    // ', ' -- 1.52 EXTGAPS: a handler shared by two controls kept only the first
    // ('btnGo.OnClick'), so check-init could not see btnAgain.OnClick fire it.
    // A repeat of the same Object.Event is not added twice.
    var Wire: string:= EB.ObjectName + '.' + EB.EventProp;
    var Prev: string;
    if not FDfmMap.TryGetValue(Key, Prev) then FDfmMap.Add(Key, Wire)
    else if not MatchText(Wire, Prev.Split([', '])) then FDfmMap[Key]:= Prev + ', ' + Wire;
  end;
end;

function TSymbolFactsScope.DfmEvents(const AFilePath: string; out ARootClass: string): TDictionary<string, string>;
var
  DfmPath: string;
begin
  if FDfmFor <> AFilePath then
  begin
    FreeAndNil(FDfmMap);
    FDfmRoot:= '';
    FDfmFor := AFilePath;
    DfmPath := ChangeFileExt(AFilePath, '.dfm');
    if not TFile.Exists(DfmPath) then DfmPath:= ChangeFileExt(AFilePath, '.fmx'); { 1.69 FWREC-3: an FMX form }
    if TFile.Exists(DfmPath) then LoadDfm(DfmPath);
  end;
  ARootClass:= FDfmRoot;
  Result    := FDfmMap;
end;

function TSymbolFactsScope.Procs(ATree: TTSTree): TArray<TTSNode>;
begin
  { v0.85: CfgFindProcs walks the whole tree, so it runs once per tree, not once per routine }
  if FProcsTree <> ATree then
  begin
    FProcs    := CfgFindProcs(ATree.RootNode);
    FProcsTree:= ATree;
  end;
  Result:= FProcs;
end;

procedure TSymbolFactsScope.Clock(ARow: Integer; var AMark: Int64);
var
  Stamp: Int64;
begin
  Stamp:= TStopwatch.GetTimeStamp;
  Inc(FProfile[ARow], Stamp - AMark);
  AMark:= Stamp;
end;

function LastDotSegment(const AName: string): string;
begin
  Result:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

// EXT-DFMEV (1.65): one step of the handler-class walk over ONE file's parser symbols (ParentId = array index).
// ADeclares: some routine whose parent is the class named AClass (lowercased) is named AHandler.
// AAncestor: that class's first heritage entry, lowercased, unit qualifier and generic args stripped; ''
// when the class is not declared in this file or names no ancestor. A plain scan, not a memo: it runs only
// for a routine whose name the .dfm wires, so it never goes stale across re-parses in a long-lived process.
procedure DfmClassStep(const AFileSymbols: TArray<TSymbol>; const AClass, AHandler: string; out ADeclares: Boolean;
  out AAncestor: string);
var
  I  : Integer;
  P  : Int64  ;
  Anc: string ;
  K  : Integer;
begin
  ADeclares:= False;
  AAncestor:= '';
  for I:= 0 to High(AFileSymbols) do
    if (AFileSymbols[I].Kind = skClass) and SameText(AFileSymbols[I].Name, AClass) then
    begin
      { EXTFIX-165: no Split()[0] -- a class with no heritage list (`TFoo = class`) has Heritage = '' and
        Split returns an EMPTY array, so [0] raised ERangeError and dropped the whole unit from the index. }
      Anc:= AFileSymbols[I].Heritage;
      K:= Pos(',', Anc);
      if K > 0 then Anc:= Copy(Anc, 1, K - 1);
      K:= Pos('<', Anc);
      if K > 0 then Anc:= Copy(Anc, 1, K - 1);
      AAncestor:= LowerCase(LastDotSegment(Trim(Anc)));
    end
    else if (AFileSymbols[I].Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]) and SameText(AFileSymbols[I].Name, AHandler) then
    begin
      P:= AFileSymbols[I].ParentId;
      if (P < 0) or (P > High(AFileSymbols)) then Continue; { a top-level routine: no parent class }
      if (AFileSymbols[P].Kind = skClass) and SameText(AFileSymbols[P].Name, AClass) then ADeclares:= True;
    end;
end;
// The class a DFM handler named AHandler binds to: the root class when it declares the method, else the
// nearest ancestor DECLARED IN THIS FILE that does (Delphi resolves the DFM's method name on the root
// instance's class, most-derived first). '' when no class of the chain in this file declares it -- the
// handler then lives in another unit (an inherited form's base) and no routine of THIS file binds.
// Without a class context (AFileSymbols = nil) the root class itself is the answer.
function DfmHandlerClass(const ARootClass, AHandler: string; const AFileSymbols: TArray<TSymbol>): string;
const
  MAX_CHAIN = 64; { cycle guard for a malformed heritage loop }
var
  C       : string ;
  Next    : string ;
  Declares: Boolean;
  Depth   : Integer;
begin
  Result:= '';
  C:= LowerCase(ARootClass);
  if C = '' then Exit;
  if AFileSymbols = nil then Exit(C);
  for Depth:= 1 to MAX_CHAIN do
  begin
    DfmClassStep(AFileSymbols, C, AHandler, Declares, Next);
    if Declares then Exit(C);
    if Next = '' then Exit;
    C:= Next;
  end;
end;

// ADP2 T6: the DfmEvent fact for ASym -- '' when ASym has no owning class (a
// free routine can never be a DFM event handler: the .dfm always wires a
// handler to a METHOD of the form/frame class), the paired .dfm does not
// exist on disk (most units are not forms), or no On*-property in that .dfm
// happens to be wired to a method named ASym.Name. EXT-DFMEV (1.65): the name
// match alone is no longer enough -- ASym's owning class must be the class
// DfmHandlerClass picks (the .dfm's root object class, or the nearest
// same-file ancestor declaring the method). Before 1.65 two different classes
// in the same unit sharing a method name both read back the same wiring
// (INBOX-dfm-event-by-method-name: TOther.FormCreate got frmFocus.OnCreate).
// 1.68 EXT168-GH22DFMEV (GitHub #22): the map also holds the .dfm's ByValue
// candidates (`Tick = tmrTick`, `DataSet = cds`, `Color = clBtnFace` -- any
// property whose bare identifier value MIGHT name a handler, see
// TDfmEventBinding.ByValue) and the event-named properties without the On
// prefix or behind a dot (`BeforeOpen`, `Properties.OnChange`). The class check
// below IS the layer-2 confirmation: a wire reaches ASym only when ASym, a
// routine of this file named like the value, belongs to the class DfmHandlerClass
// picks (the root class or the nearest same-file ancestor declaring it), so a
// component (`cds`) or a constant (`clBtnFace`) -- never a routine of that
// class -- gets no fact. The text stays '<object>.<full dotted property>'
// (`ed1.Properties.OnChange`, `tmr.Tick`).
function AnalyzeDfmEvent(const ASym: TSymbol; const AFilePath: string; AScope: TSymbolFactsScope; const AFileSymbols: TArray<TSymbol>): string;
var
  RootCls: string;
  Map    : TDictionary<string,string>;
  Wire   : string;
  OwnCls : string;
begin
  Result:= '';
  if ASym.ParentId <= 0 then Exit;
  Map:= AScope.DfmEvents(AFilePath, RootCls);
  if Map = nil then Exit;
  if not Map.TryGetValue(LowerCase(ASym.Name), Wire) then Exit;
  { The owning class is the segment before '.Name' in the qualified name (Unit.TClass.Method). }
  OwnCls:= LowerCase(LastDotSegment(Copy(ASym.QualifiedName, 1, Length(ASym.QualifiedName) - Length(ASym.Name) - 1)));
  if (OwnCls <> '') and (OwnCls = DfmHandlerClass(RootCls, ASym.Name, AFileSymbols)) then Result:= Wire;
end;

// ADP2 T7: SQL tables touched -- for a routine whose body builds a SQL
// statement via string literals (a common FireDAC/BDE pattern: 'SqlText :=
// ''SELECT * FROM OPTRLIST WHERE ...'';' or 'Query.SQL.Add(''UPDATE
// PDF_SCAN SET ...'');'), which tables it READS (FROM/JOIN) vs. WRITES
// (INSERT INTO/UPDATE/DELETE FROM), mined purely from those literals -- no
// SQL index cross-reference, no DRagLint.Parser.Sql (see this unit's
// banner comment's Task 7 paragraph for why that parser cannot be reused:
// it is Firebird DDL over *.sql SCHEMA-MIGRATION files, and its own header
// states plainly that a trigger/procedure BODY is never parsed for INSERT/
// UPDATE/SELECT references). This is instead a small, NET-NEW, entirely
// local extractor -- deliberately NOT a SQL grammar/parser.
//
// PIPELINE (see each function's own header comment for the full rules):
//   1. WalkSqlLiterals -- walks ONE routine's body (the SAME matched
//      defProc/body node Cyclomatic/AnalyzeReadsWrites already found, no
//      2nd AST scan), finding each maximal string-literal CONCATENATION RUN
//      exactly once (IsTopOfConcatRun avoids re-visiting an already-
//      consumed run's own literal children as spurious separate
//      candidates) and folding it into one string via CollectConcatRun.
//   2. CollectConcatRun best-effort concatenates a run of adjacent
//      '...' + '...' + ... string literals (left-to-right, matching '+'
//      itself being left-associative) into one candidate SQL string. ANY
//      non-literal operand anywhere in the run (a variable, a function
//      call, a typecast -- dynamically-built SQL) marks the WHOLE run
//      dynamic; WalkSqlLiterals then discards it entirely rather than
//      guessing at a partial table list -- "absence over a wrong fact" per
//      the task brief, and the single most important discipline of this
//      whole feature.
//   3. ClassifySqlText -- a run is only even CONSIDERED as SQL when its
//      trimmed text starts (case-insensitively) with SELECT/INSERT/UPDATE/
//      DELETE/WITH AND -- FINAL REVIEW FIX WAVE -- (SELECT/INSERT/UPDATE/
//      DELETE only) passes its own statement type's companion-keyword gate
//      (a top-level FROM for SELECT/DELETE, SET/INTO for UPDATE, INTO for
//      INSERT; see SelectFromIsSqlShaped's banner comment); anything else
//      (a caption, a log message, an unrelated literal -- including an
//      English sentence that merely starts with one of these five words)
//      is silently ignored.
//   4. ExtractSqlTables -- a conservative, keyword-anchored scan for
//      EXACTLY the four clause shapes the task brief specifies (see its own
//      header comment) -- deliberately NOT a SQL grammar/parser: a
//      subquery, a derived table, or a WITH's own CTE body contribute
//      nothing, ever (skip rather than guess). FINAL REVIEW FIX WAVE: every
//      extracted name, reads AND writes, is also dropped when it is a
//      common English stopword/article (IsEnglishStopwordTable) -- catches
//      the residual case where prose happens to be shaped just enough to
//      reach a table token (e.g. 'Select a file from the list' passes the
//      FROM gate above, but the word right after FROM is 'THE').
// AnalyzeSqlTables (below) is the entry point that ties the pipeline
// together and produces the final capped/deduped/sorted display CSVs,
// exactly like JoinCappedDisplay already does for ReadsFields/WritesFields/
// CoveredBy.

// 2.1 N29: the SQL reads/writes fact is stored UNCAPPED (it was capped at 8 with
// ' (+N more)', so a table count read from the index came out too low); the
// doc / hover / purity lines cap it at render time with
// DRagLint.Core.Model.SqlTablesDisplay.

// Whole-word SQL clause keywords that can legitimately follow a table
// reference in a FROM/JOIN/UPDATE/INSERT-INTO clause -- used by
// ScanTableRef to tell a genuine bare alias ('FROM OPTRLIST o') apart from
// the START OF THE NEXT CLAUSE ('FROM OPTRLIST WHERE ...', where 'WHERE' is
// never an alias). AWord must already be uppercase (every function in this
// pipeline works on an upper-cased copy of the SQL text throughout -- see
// ExtractSqlTables). Deliberately a small, fixed, deterministic list (no
// attempt at full SQL-keyword coverage) -- mirrors DRagLint.Doc.Facts.
// IsCallSkipWord's own local-const keyword-list pattern: this extractor is
// a bounded heuristic, not a grammar.
function IsSqlClauseStopword(const AWord: string): Boolean;
const
  STOP: array[0..18] of string = (
    'WHERE', 'JOIN', 'INNER', 'LEFT', 'RIGHT', 'OUTER', 'FULL', 'CROSS',
    'ON', 'GROUP', 'ORDER', 'HAVING', 'UNION', 'SET', 'VALUES',
    'RETURNING', 'INTO', 'FOR', 'WITH');
begin
  Result:= False;
  for var W in STOP do
    if AWord = W then Exit(True);
end;

// True when C can continue a SQL identifier token on the ALREADY-UPPERCASED
// text this whole extractor works on (see ExtractSqlTables): letters/
// digits/underscore/dollar -- Firebird's unquoted-identifier alphabet. '$' was
// missing until 2026-10-14, which cut every FIBPlus/system table at it:
// 'INTO FIB$ENUMVALUES' stored the write 'FIB', and a SELECT FROM one was
// rejected outright by SelectFromIsSqlShaped's prose gate ('$ENUMVALUES'
// after the table is not a clause boundary), so its read was lost. Pinned by
// DLTester DLT.T4gs1.SqlDollarIdentifier. '$' is a CONTINUATION
// character only: ScanSqlIdent still requires a letter/underscore first.
// '.' (a schema-qualified name's separator) is handled separately by
// ScanSqlIdent, not here, since it is valid mid-token but never as the first
// character. A double-quoted identifier is not made of these characters at
// all: ScanSqlIdent reads it as one quoted token, and SqlUpperCase (below)
// leaves its text in ORIGINAL case, because a Firebird quoted name is
// case-sensitive.
function IsSqlIdentChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', '0'..'9', '_', '$']);
end;

// The upper-cased working copy every helper in this pipeline scans (see
// ExtractSqlTables), EXCEPT that the text of a double-quoted identifier keeps
// its original case: Firebird compares a quoted name case-sensitively, so
// '"Mixed Case"' must be stored as 'Mixed Case', never 'MIXED CASE'. Same
// length as S, so every offset is shared with a plain UpperCase. A '"' inside
// a single-quoted string literal does not open an identifier; a doubled '""'
// inside an identifier toggles twice and so stays inside it.
function SqlUpperCase(const S: string): string;
var I: Integer; InQuoted, InString: Boolean;
begin
  Result:= S;
  InQuoted:= False;
  InString:= False;
  for I:= 1 to Length(Result) do
  begin
    if (Result[I] = '"') and not InString then
      InQuoted:= not InQuoted
    else if (Result[I] = '''') and not InQuoted then
      InString:= not InString;
    if not InQuoted then Result[I]:= UpCase(Result[I]);
  end;
end;

// Reads one identifier token -- IsSqlIdentChar characters, '.' allowed
// MID-token for a 'schema.table' reference (kept whole; see ExtractSqlTables'
// header comment for why the whole dotted name is the chosen convention) --
// starting at S[APos] after skipping leading spaces; advances APos past it.
// Returns '' (APos left just past any skipped spaces, at the first non-
// identifier-start character) when nothing identifier-shaped is there -- a
// subquery's '(', end of string, a stray comma -- the caller's cue to stop
// rather than guess (absence over a wrong table). A double-quoted identifier
// ('"Mixed Case"', '"He said ""hi"""') is returned as ONE token WITH its
// quotes and any doubled '""' intact, so no caller mistakes it for a keyword
// or an English word; AddSqlTable unquotes it. An unterminated or empty
// quoted token yields '' with APos at the opening quote.
function ScanSqlIdent(const S: string; var APos: Integer): string;
var Start, N: Integer;
begin
  N:= Length(S);
  while (APos <= N) and (S[APos] = ' ') do Inc(APos);
  Result:= '';
  if (APos <= N) and (S[APos] = '"') then
  begin
    Start:= APos + 1;
    while Start <= N do
    begin
      if S[Start] <> '"' then Inc(Start)
      else if (Start < N) and (S[Start + 1] = '"') then Inc(Start, 2)
      else Break;
    end;
    if (Start > N) or (Start = APos + 1) then Exit;
    Result:= Copy(S, APos, Start - APos + 1);
    APos:= Start + 1;
    Exit;
  end;
  if (APos > N) or not ((S[APos] = '_') or ((S[APos] >= 'A') and (S[APos] <= 'Z'))) then Exit;
  Start:= APos;
  while (APos <= N) and (IsSqlIdentChar(S[APos]) or (S[APos] = '.')) do Inc(APos);
  Result:= Copy(S, Start, APos - Start);
end;

// Reads ONE table reference at APos (already positioned right after a
// FROM/JOIN/INTO/UPDATE keyword + whitespace): the identifier itself, plus
// an optional single trailing alias word -- bare ('FROM OPTRLIST o') or
// 'AS'-prefixed ('FROM OPTRLIST AS o') -- consumed and discarded UNLESS
// that word is itself a recognized SQL clause keyword (IsSqlClauseStopword),
// in which case APos is rolled back to just past the table identifier so
// the caller's own clause-boundary scan sees it untouched (it is the START
// of the NEXT clause, e.g. 'WHERE', not an alias). Returns '' (APos
// unchanged from entry, aside from a leading-space skip) when no identifier
// follows at all -- e.g. a derived table '(SELECT ...)' -- the caller
// simply skips this occurrence; never guesses.
function ScanTableRef(const S: string; var APos: Integer): string;
var Saved: Integer; Word1: string;
begin
  Result:= ScanSqlIdent(S, APos);
  if Result = '' then
    Exit;
  Saved:= APos;
  Word1:= ScanSqlIdent(S, APos);
  if Word1 = '' then
  begin
    APos:= Saved;
    Exit;
  end;
  if Word1 = 'AS' then
  begin
    Saved:= APos;
    if ScanSqlIdent(S, APos) = '' then
    begin
      APos:= Saved; // bare 'AS' with nothing after -- harmless no-op
    end;
  end
  else
  begin
    if IsSqlClauseStopword(Word1) then
    begin
      APos:= Saved; // Word1 starts the NEXT clause -- not an alias, leave it unconsumed
    end;
    // else: a bare alias -- ScanSqlIdent already advanced APos past it, nothing more to do
  end;
end;

// Reads a comma-separated list of table refs starting at APos (right after
// a FROM keyword's own whitespace): each entry is ScanTableRef (identifier +
// optional alias). Stops -- keeping whatever was already collected -- at the
// first position that is not a valid table ref, or once no further comma
// follows. AAllowList=False reads AT MOST one entry: a JOIN/INSERT-INTO/
// UPDATE/DELETE-FROM target is always singular; only a FROM clause's
// comma-list shorthand ('FROM A, B') needs more than one.
function ScanTableRefList(const S: string; var APos: Integer; AAllowList: Boolean): TArray<string>;
var Acc: TStringList; Tbl: string; Saved, N: Integer;
begin
  Acc:= TStringList.Create;
  try
    Tbl:= ScanTableRef(S, APos);
    if Tbl <> '' then Acc.Add(Tbl);
    N:= Length(S);
    while AAllowList and (Tbl <> '') do
    begin
      Saved:= APos;
      while (APos <= N) and (S[APos] = ' ') do Inc(APos);
      if (APos <= N) and (S[APos] = ',') then
      begin
        Inc(APos);
        Tbl:= ScanTableRef(S, APos);
        if Tbl <> '' then Acc.Add(Tbl) else
        begin
          APos:= Saved;
          Break;
        end;
      end
      else
      begin
        APos:= Saved;
        Break;
      end;
    end;
    Result:= Acc.ToStringArray;
  finally
    Acc.Free;
  end;
end;

// Finds the next WHOLE-WORD occurrence of AWord (both AText and AWord
// assumed already uppercased by the caller -- see ExtractSqlTables -- so
// this is a plain ordinal search, no case-folding/regex engine involved) in
// AText at or after AFrom (1-based). A match's immediate neighbor
// characters (if any) must NOT themselves be identifier characters, so
// 'FROM' does not match inside 'XFROM' or 'FROMAGE'. Returns 0 when not
// found.
function FindSqlKeyword(const AText, AWord: string; AFrom: Integer): Integer;
var P, L, TL: Integer; Before, After: Char;
begin
  Result:= 0;
  L:= Length(AWord);
  TL:= Length(AText);
  P:= AFrom;
  if P < 1 then P:= 1;
  while P <= TL - L + 1 do
  begin
    if Copy(AText, P, L) = AWord then
    begin
      Before:= if P = 1 then #0 else AText[P - 1];
      After:= if P + L > TL then #0 else AText[P + L];
      if (not IsSqlIdentChar(Before)) and (not IsSqlIdentChar(After)) then Exit(P);
    end;
    Inc(P);
  end;
end;

// FIX (Phase 2 T7 review): returns the parenthesis nesting depth at 1-based
// position APos in AText -- the count of '(' not yet closed by a ')'
// anywhere in AText[1..APos-1]. Used by ExtractSqlTables' SELECT branch and
// SelectFromIsSqlShaped (below) to tell a TOP-LEVEL FROM/JOIN (a real table
// source) apart from one nested inside a function call's argument list --
// Firebird's EXTRACT(part FROM value), SUBSTRING(value FROM start [FOR
// len]), TRIM([...] FROM value) all take a FROM keyword that names an
// EXPRESSION, never a table -- or inside a subquery/derived table. A plain
// left-to-right count, not string-literal-aware: well-formed SQL is always
// paren-balanced, so this is exact for every real query; a malformed/
// unbalanced input is out of scope for this bounded heuristic (best-effort,
// same "absence over a wrong table" discipline as the rest of this unit).
function ParenDepthAt(const AText: string; APos: Integer): Integer;
var I: Integer;
begin
  Result:= 0;
  for I:= 1 to APos - 1 do
  begin
    if AText[I] = '(' then Inc(Result)
    else if AText[I] = ')' then Dec(Result);
  end;
end;

// FIX (Phase 2 T7 review): True when, at 1-based position APos in the
// already-uppercased AText, the remainder is a genuine SQL CLAUSE BOUNDARY:
// end of string, a statement terminator (';'), a closing paren (')' -- a
// derived table/subquery/function-call argument list ending), a list
// separator (','), or a recognized clause keyword (IsSqlClauseStopword) --
// NOT more ordinary words. Used by SelectFromIsSqlShaped's prose gate
// (below) to tell a genuine table reference's tail apart from a sentence
// that merely happens to look SQL-shaped up to that point.
function AtSqlClauseBoundary(const AText: string; APos: Integer): Boolean;
var N, P: Integer; Word: string;
begin
  N:= Length(AText);
  P:= APos;
  while (P <= N) and (AText[P] = ' ') do Inc(P);
  if P > N then Exit(True);
  if (AText[P] = ';') or (AText[P] = ')') or (AText[P] = ',') then Exit(True);
  Word:= ScanSqlIdent(AText, P);
  Result:= (Word <> '') and IsSqlClauseStopword(Word);
end;

// FINAL REVIEW FIX WAVE banner (both gaps EMPIRICALLY reproduced against the
// built exe -- reviewer's own repro strings quoted throughout below): the
// companion-keyword gates SelectFromIsSqlShaped/UpdateIsSqlShaped/
// InsertIntoIsSqlShaped/DeleteFromIsSqlShaped (this function and the three
// immediately after it) are the CLASSIFICATION-time half of a two-part fix;
// IsEnglishStopwordTable (see ExtractSqlTables' own header comment, below)
// is the EXTRACTION-time other half. Symmetric, conservative, per-statement
// -type requirement: a literal is only ever classified as SQL when it ALSO
// contains its statement type's own mandatory companion clause keyword --
// SELECT needs a top-level FROM, UPDATE needs a top-level SET (or, for the
// Firebird 'UPDATE OR INSERT' UPSERT form, a top-level INTO), INSERT needs
// a top-level INTO, DELETE needs a top-level FROM -- exactly the clause
// every REAL Firebird statement of that shape always has. An ordinary
// English sentence that merely starts with one of these five verbs (a UI
// status message/prompt -- e.g. 'Update complete for your profile', 'Delete
// the old record') essentially never also happens to contain its own verb's
// companion keyword, so requiring it rejects the whole literal outright --
// the SAME "absence over a wrong fact" discipline this whole extractor
// already follows, now applied to the CLASSIFICATION step, not just
// extraction. WITH (a CTE) is deliberately UNCHANGED (still a bare leading-
// verb check, see ClassifySqlText below) -- out of scope for this fix wave.
//
// FIX (Phase 2 final review): SELECT's own gate, tightened from the
// original Phase 2 T7 review version -- a MISSING top-level FROM used to be
// treated as "inconclusive, let it through" (see the removed Exit(True) this
// replaces, below). Per the companion-keyword rule above, a SELECT with no
// top-level FROM at all is now a hard REJECT (Firebird's own SELECT syntax
// always requires FROM) -- e.g. an English sentence that starts with
// 'Select' but never contains the word 'from' at all is rejected right
// here, before the table-boundary check even runs. When a top-level FROM
// DOES exist, the ORIGINAL T7-review boundary check still applies
// unchanged: AUpper is an already Trim+UpperCase'd candidate ALREADY
// confirmed to start with SELECT; True when the first top-level FROM's own
// table-ref-list (the SAME ScanTableRefList scan ExtractSqlTables' SELECT
// branch performs) is immediately followed by a genuine SQL clause boundary
// (AtSqlClauseBoundary). False -- REJECT the whole literal as SQL -- when a
// top-level FROM IS found but what follows its target is more prose: e.g.
// 'SELECT AN ITEM FROM THE CATALOG BEFORE CONTINUING' scans 'THE' as the
// table (bare alias 'CATALOG' absorbed, exactly as real SQL's own 'FROM
// OPTRLIST o' would be), and the NEXT word is 'BEFORE' -- neither a clause
// keyword nor end-of-string/punctuation -- so the whole literal is
// rejected.
function SelectFromIsSqlShaped(const AUpper: string): Boolean;
var KwPos, Pos: Integer;
begin
  KwPos:= FindSqlKeyword(AUpper, 'FROM', 1);
  while (KwPos <> 0) and (ParenDepthAt(AUpper, KwPos) <> 0) do
    KwPos:= FindSqlKeyword(AUpper, 'FROM', KwPos + Length('FROM'));
  // FIX (Phase 2 final review): no top-level FROM at all -- SELECT REQUIRES
  // one (see the companion-keyword banner above) -- REJECT. Was Exit(True)
  // ("inconclusive, let it through") under the original T7 review version.
  if KwPos = 0 then Exit(False);
  Pos:= KwPos + Length('FROM');
  ScanTableRefList(AUpper, Pos, True); // advance Pos past the FROM-target(s) -- the names themselves are unused here
  Result:= AtSqlClauseBoundary(AUpper, Pos);
end;

// FIX (Phase 2 final review): UPDATE's own companion-keyword gate -- see the
// banner comment above SelectFromIsSqlShaped for the shared rule. Mirrors
// ExtractSqlTables' own UPDATE branch's UPSERT sniff exactly (the word
// immediately after 'UPDATE'): when it is 'OR' (the Firebird 'UPDATE OR
// INSERT INTO <table> ...' UPSERT form), the companion keyword is a
// top-level INTO instead of SET; otherwise a plain UPDATE requires a
// top-level SET. Unlike SELECT's FROM gate, no further "what follows the
// table" boundary check is layered on top: the companion keyword's mere
// PRESENCE at top level is already a strong enough signal on its own here
// -- a genuine English sentence essentially never contains the bare word
// 'SET' or 'INTO' immediately after an update-shaped opener the way 'FROM'
// can appear in casual prose ('an item FROM the catalog'). Reproduced
// against the real built exe: 'Update complete for your profile' has
// neither SET nor INTO anywhere -- rejected.
function UpdateIsSqlShaped(const AUpper: string): Boolean;
var P, KwPos: Integer; Next1: string;
begin
  P:= 1 + Length('UPDATE');
  Next1:= ScanSqlIdent(AUpper, P); // SAME UPSERT sniff as ExtractSqlTables' UPDATE branch
  if Next1 = 'OR' then
  begin
    KwPos:= FindSqlKeyword(AUpper, 'INTO', 1);
    while (KwPos <> 0) and (ParenDepthAt(AUpper, KwPos) <> 0) do
      KwPos:= FindSqlKeyword(AUpper, 'INTO', KwPos + Length('INTO'));
    Exit(KwPos <> 0);
  end;
  KwPos:= FindSqlKeyword(AUpper, 'SET', 1);
  while (KwPos <> 0) and (ParenDepthAt(AUpper, KwPos) <> 0) do
    KwPos:= FindSqlKeyword(AUpper, 'SET', KwPos + Length('SET'));
  Result:= KwPos <> 0;
end;

// FIX (Phase 2 final review): INSERT's own companion-keyword gate, mirroring
// UpdateIsSqlShaped/SelectFromIsSqlShaped above -- see the shared banner
// comment. A real Firebird INSERT statement always has a top-level INTO
// (there is no bare 'INSERT VALUES (...)' form); its absence rejects the
// literal outright.
function InsertIntoIsSqlShaped(const AUpper: string): Boolean;
var KwPos: Integer;
begin
  KwPos:= FindSqlKeyword(AUpper, 'INTO', 1);
  while (KwPos <> 0) and (ParenDepthAt(AUpper, KwPos) <> 0) do
    KwPos:= FindSqlKeyword(AUpper, 'INTO', KwPos + Length('INTO'));
  Result:= KwPos <> 0;
end;

// FIX (Phase 2 final review): DELETE's own companion-keyword gate, mirroring
// the three gates above -- see the shared banner comment. A real Firebird
// DELETE statement always has a top-level FROM (there is no bare 'DELETE
// <table>' form); its absence rejects the literal outright. Reproduced
// against the real built exe: 'Delete the old record', a UI confirmation
// prompt, has no FROM anywhere.
function DeleteFromIsSqlShaped(const AUpper: string): Boolean;
var KwPos: Integer;
begin
  KwPos:= FindSqlKeyword(AUpper, 'FROM', 1);
  while (KwPos <> 0) and (ParenDepthAt(AUpper, KwPos) <> 0) do
    KwPos:= FindSqlKeyword(AUpper, 'FROM', KwPos + Length('FROM'));
  Result:= KwPos <> 0;
end;

// True when, after trimming, AText (case-insensitively) begins with one of
// the five recognized SQL statement keywords -- the PRIMARY signal used to
// decide "this concatenated literal run is SQL" (task brief item 2). FIX
// (Phase 2 T7 review): a leading SELECT is no longer sufficient on its own
// -- it must additionally pass SelectFromIsSqlShaped's prose gate (above),
// since 'SELECT' also opens an ordinary English sentence (e.g. 'SELECT AN
// ITEM FROM THE CATALOG BEFORE CONTINUING', a UI prompt, not SQL) in a way
// none of the other four verbs realistically do. FIX (Phase 2 final
// review): INSERT/UPDATE/DELETE are NO LONGER a bare start-of-string check
// either -- each now additionally passes its OWN companion-keyword gate
// (InsertIntoIsSqlShaped/UpdateIsSqlShaped/DeleteFromIsSqlShaped, above; see
// their shared banner comment above SelectFromIsSqlShaped) for the SAME
// reason SELECT needed one: an ordinary English sentence can start with
// 'Update'/'Insert'/'Delete' too (e.g. 'Update complete for your profile',
// 'Delete the old record' -- both proven WRONG against the real built exe
// before this fix wave). WITH (a CTE) is the only one of the five still a
// bare start-of-string check -- out of scope for this fix wave (see
// ExtractSqlTables' header comment for why a CTE's own body is skipped
// entirely at the extraction step regardless).
function ClassifySqlText(const AText: string): Boolean;
var T, U: string;
begin
  T:= Trim(AText);
  U:= SqlUpperCase(T);
  Result:= (StartsText('SELECT', T) and SelectFromIsSqlShaped(U)) or  // dl:ok boolean-expression-complexity@0031 -- REVIEWED 2026-11-22 SLZ-S07: boolean-expression-complexity measured 8 and/or/xor operators (limit 4), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
           (StartsText('INSERT', T) and InsertIntoIsSqlShaped(U)) or
           (StartsText('UPDATE', T) and UpdateIsSqlShaped(U)) or
           (StartsText('DELETE', T) and DeleteFromIsSqlShaped(U)) or
           StartsText('WITH', T);
end;

// FIX (Phase 2 final review): the EXTRACTION-time half of the two-part fix
// (see SelectFromIsSqlShaped's banner comment, above, for the CLASSIFICATION
// -time half) -- common English stopwords/articles/prepositions that must
// NEVER be treated as a real table name, even though ScanSqlIdent happily
// returns them as syntactically-valid identifiers (plain A-Z tokens). No
// genuine Firebird table in this codebase is ever named THE, A, IS, etc.
// Reproduced against the real built exe: 'Select a file from the list' has
// a genuine top-level FROM (so SelectFromIsSqlShaped's gate lets it
// through), but the word right after FROM is 'THE' -- an article, not a
// table -- which used to render 'SQL: reads THE'. AWord must already be
// uppercase, matching every other helper in this pipeline. Deliberately a
// small, fixed, deterministic list (no attempt at exhaustive English
// coverage) -- mirrors IsSqlClauseStopword's own local-const pattern above.
function IsEnglishStopwordTable(const AWord: string): Boolean;
const
  STOP: array[0..24] of string = (
    'THE', 'A', 'AN', 'AND', 'OR', 'ALL', 'ANY', 'SOME', 'EACH', 'EVERY',
    'YOUR', 'MY', 'OUR', 'THIS', 'THAT', 'THESE', 'THOSE', 'IT', 'IS',
    'ARE', 'TO', 'OF', 'IN', 'ON', 'FOR');
begin
  Result:= False;
  for var W in STOP do
    if AWord = W then Exit(True);
end;

// FIX (Phase 2 final review): the single choke point every Add call in
// ExtractSqlTables (below) routes through, on BOTH the reads and writes
// side, for EVERY statement type -- drops ATbl instead of adding it to
// AList when IsEnglishStopwordTable (above) says it is a common English
// word, never a real table. Centralizing the check here (rather than
// repeating an 'if not IsEnglishStopwordTable(...) then' six times inline)
// means the drop rule cannot accidentally be applied to some call sites and
// missed on others. A double-quoted token from ScanSqlIdent is added
// VERBATIM -- outer quotes stripped, '""' unescaped to '"', case kept -- and
// is exempt from the English-word drop: quoting a name is deliberate.
procedure AddSqlTable(AList: TStringList; const ATbl: string);
begin
  if ATbl.StartsWith('"') then
    AList.Add(StringReplace(Copy(ATbl, 2, Length(ATbl) - 2), '""', '"', [rfReplaceAll]))
  else if not IsEnglishStopwordTable(ATbl) then
    AList.Add(ATbl);
end;

// ADP2 T7: extracts table references from ASql (an ALREADY-CONFIRMED-SQL
// string, per ClassifySqlText) into AReads/AWrites (UPPERCASED; caller
// dedupes/sorts/caps). Deliberately NOT a SQL grammar: exactly the four
// clause shapes the task brief lists, each a bounded keyword-anchored scan
// -- anything else (a subquery, a CTE body, an identifier this cannot
// resolve) contributes nothing, never a guessed table:
//   FROM <table>[, <table>...] / JOIN <table> -> AReads (a SELECT-like
//     statement), but ONLY at parenthesis depth 0 (FIX, Phase 2 T7 review --
//     see ParenDepthAt's header comment): a FROM/JOIN nested inside a
//     function call's argument list (Firebird's EXTRACT(part FROM value),
//     SUBSTRING(value FROM start [FOR len]), TRIM([...] FROM value)) or
//     inside a subquery/derived table is never treated as a table source.
//     A comma-list after FROM is supported (ScanTableRefList's AAllowList);
//     JOIN never takes one (real SQL doesn't allow it there).
//   INSERT INTO <table> -> AWrites.
//   Firebird 'UPDATE OR INSERT INTO <table>' (the UPSERT statement this
//     Firebird 4.0 codebase's own stack uses -- see C:\Projects\CLAUDE.md)
//     -> AWrites, via the SAME INTO-anchored scan as plain INSERT. Detected
//     by checking whether the WORD IMMEDIATELY after 'UPDATE' is literally
//     'OR' (a precise, adjacent check -- NOT "does the string contain
//     INSERT anywhere", which would misfire on an ordinary UPDATE whose
//     WHERE/SET values happen to mention the word 'insert').
//   UPDATE <table> -> AWrites.
//   DELETE FROM <table> -> AWrites.
//   (UPDATE/INSERT/DELETE, unlike SELECT's FROM/JOIN loop above, are NOT
//     vulnerable to the same nesting issue -- sanity-checked, Phase 2 T7
//     review, not just assumed: each anchors on the FIRST occurrence of its
//     own target keyword, found starting AT/right after the routine's own
//     leading verb -- itself at position 1, i.e. already depth 0 -- then
//     Exits immediately. None of the three ever loops to find EVERY
//     occurrence the way the SELECT branch's FROM/JOIN scan does, so a
//     deeper-nested FROM/INTO elsewhere in the same string, e.g. inside a
//     WHERE/SET clause's own subquery, is never reached.)
// A leading 'WITH' (a CTE) is recognized as SQL by ClassifySqlText but
// deliberately SKIPPED here entirely: a CTE's own named subqueries are not
// real tables, and telling a CTE alias apart from a genuine table reference
// in the statement's trailing body would need real parsing -- out of scope
// for a "simple, conservative" extractor; absence over a wrong table.
// EVERY captured name is kept as the WHOLE matched token (schema.table
// stays dotted, never truncated to its final segment -- the task brief's
// "pick one, be consistent" choice) and normalized upper-case (this
// extractor works entirely on an upper-cased copy of ASql throughout, so
// every captured substring is already upper-case with no separate
// normalization step needed). FIX (Phase 2 final review): every captured
// name, reads AND writes, additionally passes through AddSqlTable (above),
// which silently drops it instead when it is a common English stopword/
// article (IsEnglishStopwordTable) -- see AddSqlTable's own header comment.
procedure ExtractSqlTables(const ASql: string; AReads, AWrites: TStringList);
var
  Upper : string;
  Pos   : Integer;
  KwPos : Integer;
  Tbl   : string;
  P     : Integer;
  Next1 : string;
  Refs  : TArray<string>;
begin
  Upper:= SqlUpperCase(Trim(ASql));
  if Upper = '' then Exit;

  if FindSqlKeyword(Upper, 'WITH', 1) = 1 then Exit; // CTE -- conservative skip, see header comment

  if FindSqlKeyword(Upper, 'UPDATE', 1) = 1 then
  begin
    P:= 1 + Length('UPDATE');
    Next1:= ScanSqlIdent(Upper, P); // may be 'OR' (Firebird UPSERT) or the plain UPDATE target
    if Next1 = 'OR' then
    begin
      KwPos:= FindSqlKeyword(Upper, 'INTO', P);
      if KwPos > 0 then
      begin
        Pos:= KwPos + Length('INTO');
        for Tbl in ScanTableRefList(Upper, Pos, False) do AddSqlTable(AWrites, Tbl);
      end;
    end
    else
    begin
      Pos:= 1 + Length('UPDATE');
      for Tbl in ScanTableRefList(Upper, Pos, False) do AddSqlTable(AWrites, Tbl);
    end;
    Exit;
  end;

  if FindSqlKeyword(Upper, 'INSERT', 1) = 1 then
  begin
    KwPos:= FindSqlKeyword(Upper, 'INTO', 1);
    if KwPos > 0 then
    begin
      Pos:= KwPos + Length('INTO');
      for Tbl in ScanTableRefList(Upper, Pos, False) do AddSqlTable(AWrites, Tbl);
    end;
    Exit;
  end;

  if FindSqlKeyword(Upper, 'DELETE', 1) = 1 then
  begin
    KwPos:= FindSqlKeyword(Upper, 'FROM', 1);
    if KwPos > 0 then
    begin
      Pos:= KwPos + Length('FROM');
      for Tbl in ScanTableRefList(Upper, Pos, False) do AddSqlTable(AWrites, Tbl);
    end;
    Exit;
  end;

  if FindSqlKeyword(Upper, 'SELECT', 1) = 1 then
  begin
    KwPos:= 1;
    repeat
      KwPos:= FindSqlKeyword(Upper, 'FROM', KwPos);
      if KwPos = 0 then Break;
      Pos:= KwPos + Length('FROM');
      Refs:= ScanTableRefList(Upper, Pos, True);
      // FIX (Phase 2 T7 review): only a TOP-LEVEL (paren-depth 0) FROM is a
      // real table source -- see ParenDepthAt's header comment. A nested one
      // (EXTRACT/SUBSTRING/TRIM's own FROM argument, or a subquery's FROM)
      // still advances Pos (above) so the outer search resumes past it, but
      // never contributes a table.
      if ParenDepthAt(Upper, KwPos) = 0 then
        for Tbl in Refs do AddSqlTable(AReads, Tbl);
      KwPos:= Pos; // resume the keyword search right after this FROM's own list
    until False;

    KwPos:= 1;
    repeat
      KwPos:= FindSqlKeyword(Upper, 'JOIN', KwPos);
      if KwPos = 0 then Break;
      Pos:= KwPos + Length('JOIN');
      Refs:= ScanTableRefList(Upper, Pos, False);
      if ParenDepthAt(Upper, KwPos) = 0 then // FIX: same top-level guard as FROM, above
        for Tbl in Refs do AddSqlTable(AReads, Tbl);
      KwPos:= Pos;
    until False;
  end;
end;

// Unescapes a literalString's raw source text (outer quotes stripped,
// doubled '''' unescaped to '). Duplicated from DRagLint.Parser.Delphi13's
// own private HarvestStringLiterals.DecodeLiteral (not exported -- this
// unit already keeps its own small AST-text helpers rather than reaching
// into another unit for a three-line function; see FieldNodeStr's header
// comment for the same "keep this unit standalone" precedent).
// B-35 D18 residue: a control-character literal (#13#10, #$0A -- a
// 'literalChar' node, or the #nn parts of a 'SELECT *'#13#10'FROM T' literal)
// decodes to ONE SPACE per character, which is what the line break means to
// the SQL scanner; a printable #nn decodes to its character. A Delphi 12
// ''' multi-line literal keeps the old strip-and-unescape path.
const
  // A Delphi 12 multi-line literal opens with three quotes and a line break.
  MULTILINE_OPEN = '''''''';

// Appends the quoted segment of ARaw that starts at AIndex (on its opening
// quote) to ASB, unescaping '' to ', and moves AIndex past the closing quote.
procedure AppendQuotedSegment(const ARaw: string; var AIndex: Integer; ASB: TStringBuilder);
begin
  Inc(AIndex);
  while AIndex <= Length(ARaw) do
  begin
    if ARaw[AIndex] <> '''' then
      ASB.Append(ARaw[AIndex])
    else if (AIndex < Length(ARaw)) and (ARaw[AIndex + 1] = '''') then
    begin
      ASB.Append('''');
      Inc(AIndex);
    end
    else
      Break;
    Inc(AIndex);
  end;
  Inc(AIndex); // past the closing quote
end;

// Appends the #nn / #$hh character code that starts at AIndex (on its '#')
// to ASB -- a control character as ONE SPACE -- and moves AIndex past it.
procedure AppendCharCode(const ARaw: string; var AIndex: Integer; ASB: TStringBuilder);
var
  J, Code: Integer;
begin
  J:= AIndex + 1;
  if (J <= Length(ARaw)) and (ARaw[J] = '$') then Inc(J);
  while (J <= Length(ARaw)) and CharInSet(ARaw[J], ['0'..'9', 'A'..'F', 'a'..'f']) do Inc(J);
  if not TryStrToInt(Copy(ARaw, AIndex + 1, J - AIndex - 1), Code) then Code:= Ord(' ');
  ASB.Append(if Code < Ord(' ') then ' ' else Char(Code));
  AIndex:= J;
end;

function DecodeSqlLiteral(const ARaw: string): string;
var
  I : Integer;
  SB: TStringBuilder;
begin
  if StartsStr(MULTILINE_OPEN, ARaw) and (Length(ARaw) > Length(MULTILINE_OPEN))
     and CharInSet(ARaw[Length(MULTILINE_OPEN) + 1], [#13, #10]) then
  begin
    Result:= Copy(ARaw, 2, Length(ARaw) - 2);
    Exit(StringReplace(Result, '''''', '''', [rfReplaceAll]));
  end;
  SB:= TStringBuilder.Create;
  try
    I:= 1;
    while I <= Length(ARaw) do
      if ARaw[I] = '''' then
        AppendQuotedSegment(ARaw, I, SB)
      else if ARaw[I] = '#' then
        AppendCharCode(ARaw, I, SB)
      else
        Inc(I); // whitespace between the parts of one literal
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

// True when N is an 'exprBinary' node whose operator TEXT is literally '+'
// (string/set/number concatenation-or-addition -- this extractor only ever
// keeps the result when it turns out to be pure string literals, via
// CollectConcatRun, so a numeric '+' simply yields ADynamic=True there and
// is harmlessly discarded).
function IsPlusBinary(const N: TTSNode; const ASrc: TBytes): Boolean;
var Op: TTSNode;
begin
  Result:= False;
  if N.IsNull or (N.NodeType <> 'exprBinary') then Exit;
  Op:= N.ChildByField('operator');
  if Op.IsNull then Exit;
  Result:= Trim(FieldNodeStr(Op, ASrc)) = '+';
end;

// True when N is the TOP of a string-literal concatenation run -- the one
// point in the tree WalkSqlLiterals should process it from (see that
// procedure's header comment for why the run's own descendants must not be
// separately re-visited): either a bare 'literalString' whose parent is NOT
// a '+' exprBinary (a standalone literal argument/assignment RHS, e.g.
// Query.SQL.Add('SELECT ...')), or an exprBinary('+') whose parent is NOT
// ALSO a '+' exprBinary (the head of an 'a' + 'b' + 'c' chain -- a NESTED
// '+' node, reached only from inside that same chain, answers False here:
// it is consumed when CollectConcatRun walks down from its parent instead).
function IsTopOfConcatRun(const N: TTSNode; const ASrc: TBytes): Boolean;
var Par: TTSNode;
begin
  Result:= False;
  if N.NodeType = 'literalString' then
  begin
    Par:= N.Parent;
    Result:= Par.IsNull or not IsPlusBinary(Par, ASrc);
    Exit;
  end;
  if IsPlusBinary(N, ASrc) then
  begin
    Par:= N.Parent;
    Result:= Par.IsNull or not IsPlusBinary(Par, ASrc);
  end;
end;

// Recursively collects a string-literal CONCATENATION RUN under N (a
// 'literalString' leaf, an exprBinary('+') chain, or an exprParens wrapping
// either) into AText, IN LEFT-TO-RIGHT ORDER (lhs visited before rhs,
// matching '+''s own left-associative grammar). Sets ADynamic:=True the
// moment ANY operand anywhere in the run is not itself a plain string
// literal, a further '+' node, or a parenthesized wrapper of one -- a
// variable, a function call, a typecast, a number, any other operator --
// "a non-literal operand -> DYNAMIC sql, skip the run, do not guess" per
// the task brief. Recursion does not short-circuit the instant a dynamic
// operand is found (harmless extra work bounded by one routine body's own
// size) -- simpler than plumbing an early-exit through the two-sided
// recursive descent, and AText is only ever consulted by the caller
// (WalkSqlLiterals) once ADynamic comes back False.
procedure CollectConcatRun(const N: TTSNode; const ASrc: TBytes; var AText: string; var ADynamic: Boolean);
begin
  if ADynamic then Exit; // B-35 D18 residue: AText stays the STATIC PREFIX before the first dynamic operand
  if N.IsNull then
    ADynamic:= True
  else if (N.NodeType = 'literalString') or (N.NodeType = 'literalChar') then
    AText:= AText + DecodeSqlLiteral(FieldNodeStr(N, ASrc))
  else if N.NodeType = 'exprParens' then
  begin
    if N.NamedChildCount >= 1 then
      CollectConcatRun(N.NamedChild(0), ASrc, AText, ADynamic)
    else
      ADynamic:= True;
  end
  else if IsPlusBinary(N, ASrc) then
  begin
    CollectConcatRun(N.ChildByField('lhs'), ASrc, AText, ADynamic);
    CollectConcatRun(N.ChildByField('rhs'), ASrc, AText, ADynamic);
  end
  else if (N.NodeType = 'identifier') and SameText(FieldNodeStr(N, ASrc), 'sLineBreak') then
    AText:= AText + ' ' // the RTL line-break constant is whitespace to the SQL scanner
  else
    ADynamic:= True; // an identifier, exprCall, exprDot, a number, a non-'+' exprBinary, ...
end;

// B-35 D18 residue: the part of a dynamic run's static prefix that is safe to
// scan. A dynamic operand glued to a word ('FROM PFX_' + FTable) completes
// that word at run time, so the trailing identifier fragment (letters, digits,
// '_', '.', '$', '"') is cut off; 'FROM PFX_' leaves 'FROM ' and names nothing.
function StaticSqlPrefix(const APrefix: string): string;
var L: Integer;
begin
  L:= Length(APrefix);
  while (L > 0) and CharInSet(APrefix[L], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '$', '"']) do Dec(L);
  Result:= Copy(APrefix, 1, L);
end;

// Walks ABody top-down, finding each maximal string-literal-concatenation
// RUN (IsTopOfConcatRun) exactly once and -- when its assembled text
// (CollectConcatRun) is not dynamic and looks like SQL (ClassifySqlText) --
// extracting its table references (ExtractSqlTables) into AReads/AWrites.
// Never re-descends into an already-processed run's own children (a run is
// handled in full, then this procedure Exits for that subtree) -- so a
// nested literal fragment (e.g. just ' FROM ' on its own, part of a bigger
// run) is never independently mis-treated as a second, unrelated
// candidate. Mirrors DRagLint.Diagnostics.AstChecks.CyclomaticCountDecisions'
// own 'defProc' guard: a NESTED local routine's own body is analyzed
// separately (when IT is indexed as its own symbol), never folded into the
// ENCLOSING routine's SQL facts. Uses ChildCount/Child (ALL children, not
// just named), matching HarvestStringLiterals' (DRagLint.Parser.Delphi13)
// own proven-safe traversal for finding every literalString regardless of
// its ancestor node shape (assignment/exprCall/args/...).
procedure WalkSqlLiterals(const N: TTSNode; const ASrc: TBytes; AReads, AWrites: TStringList);
var
  Text     : string ;
  { Named IsDynamic, not Dynamic. `dynamic` is a Delphi CONTEXT-SENSITIVE
    keyword -- legal as an identifier, and a method directive elsewhere -- and
    the vendored tree-sitter grammar treats it as reserved outright. So this one
    declaration made drag-lint fail to parse its OWN source, and it was the
    source of 2 of the 3 error-severity findings in the entire self-lint.

    This is a WORKAROUND, not the fix. The grammar is the thing that is wrong,
    and it stays wrong for every other codebase that names a variable Dynamic;
    the parser is shipped here as a prebuilt library with no grammar sources in
    the tree, so correcting it needs an upstream regeneration this repo cannot
    currently do. Logged as an `unsupported` gap. Renaming buys drag-lint a
    clean parse of itself and buys nothing for anyone else. }
  IsDynamic: Boolean;
  I        : Integer;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then Exit; // nested routine -- analyzed separately, on its own
  if IsTopOfConcatRun(N, ASrc) then
  begin
    Text:= '';
    IsDynamic:= False;
    CollectConcatRun(N, ASrc, Text, IsDynamic);
    if IsDynamic then Text:= StaticSqlPrefix(Text); // B-35 D18 residue: scan the static prefix only
    if ClassifySqlText(Text) then
      ExtractSqlTables(Text, AReads, AWrites);
    Exit; // never re-descend into an already-consumed run
  end;
  for I:= 0 to N.ChildCount - 1 do
    WalkSqlLiterals(N.Child(I), ASrc, AReads, AWrites);
end;

// D18 (extractor 1.19.0-alpha): SQL ASSEMBLED ACROSS STATEMENTS. The
// FireDAC/DB-RAD pattern that dominates ORM3 SERVER (938 calls in 134 units)
// puts one clause per statement -- an Add of 'SELECT ', an Add of the column
// list, an Add of 'FROM CAUSFAIL' (uCAUSFAIL_SERVER.PAS:108-110).
// WalkSqlLiterals sees three unrelated runs: 'SELECT ' fails the FROM gate and
// 'FROM CAUSFAIL' starts with no verb, so the READER was lost (measured on the
// SERVER index at 1.18.0-alpha: 19 routines with sql_reads vs 148 with
// sql_writes -- writers survived only because 'UPDATE OR INSERT INTO T' names
// its table on the first line).
//
// The rule, all of it deliberately narrow:
//   * a candidate statement is `<recv>.Add(<one argument>)` whose receiver's
//     LAST segment is a dataset SQL-text property (IsSqlTextPropertyName);
//     the receiver's whole source text (whitespace dropped, upper-cased) keys
//     the run, so `A.SQL` and `B.SQL` assemble separately even interleaved;
//   * runs are built only from CONSECUTIVE siblings of ONE statement list; a
//     comment or compiler directive between two Adds is transparent, and ANY
//     other statement (Clear, Open, ExecSQL, an if, ...) ends every open run,
//     so two statements sent one after the other never merge;
//   * a non-literal argument (CollectConcatRun's IsDynamic) CLOSES its run:
//     the static text before it is kept (minus a trailing word the operand
//     may complete, StaticSqlPrefix) and nothing after it is scanned --
//     'FROM ' + FTable must not let the next word be scanned as a table
//     (B-35 D18 residue, 2026-10-26: was "poisons", which lost
//     SELECT / FROM T / 'WHERE ID = ' + IntToStr(N) whole);
//   * `with <recv> do ... Add(<arg>)` keys a bare Add by the with receiver
//     when the RIGHTMOST with entity is a SQL-text property (it shadows the
//     others); an inner with on anything else hides it again;
//   * a run of ONE Add is left to WalkSqlLiterals, which already classified it;
//   * the assembled text (fragments joined by a space, standing in for the
//     line break TStrings.Add inserts) goes through the SAME ClassifySqlText +
//     ExtractSqlTables pipeline, so every prose/stopword/paren-depth guard of
//     the single-literal path applies unchanged.
// A nested routine is skipped exactly as in WalkSqlLiterals.

// True when AName (one identifier) is a dataset property that holds SQL text
// and is filled line by line through TStrings.Add: FireDAC/BDE/ADO `SQL`,
// FireDAC `TFDCommand.CommandText`, and the IBX/FIBPlus update-SQL family.
function IsSqlTextPropertyName(const AName: string): Boolean;
const
  PROPS: array[0..6] of string = (
    'SQL', 'CommandText', 'SelectSQL', 'InsertSQL', 'ModifySQL', 'DeleteSQL', 'RefreshSQL');
begin
  Result:= False;
  for var P in PROPS do
    if SameText(AName, P) then Exit(True);
end;

// The run key of ARecv (its source text, whitespace dropped, upper-cased) when
// its LAST segment is a SQL-text property (IsSqlTextPropertyName), else ''.
function SqlTextReceiverKey(const ARecv: TTSNode; const ASrc: TBytes): string;
var RecvLast: string;
begin
  Result:= '';
  if ARecv.IsNull then Exit;
  if ARecv.NodeType = 'identifier' then RecvLast:= FieldNodeStr(ARecv, ASrc)
  else if ARecv.NodeType = 'exprDot' then RecvLast:= FieldNodeStr(ARecv.ChildByField('rhs'), ASrc)
  else Exit;
  if IsSqlTextPropertyName(Trim(RecvLast)) then
    Result:= UpperCase(StringReplace(StringReplace(StringReplace(FieldNodeStr(ARecv, ASrc),
      ' ', '', [rfReplaceAll]), #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]));
end;

// When AStmt (one named child of a statement list) is `<recv>.Add(<arg>)`
// with a SQL-text-property receiver, returns the run key (the receiver's source
// text, whitespace dropped, upper-cased) and sets AArg to the single argument;
// otherwise returns '' and leaves AArg untouched. Accepts the call either
// wrapped in a 'statement' node or bare (a last statement with no ';'). A bare
// `Add(<arg>)` is a candidate only inside a SQL-text `with` (AWithKey <> '',
// see SqlWithKey) and is keyed by it.
function SqlAddRunKey(const AStmt: TTSNode; const ASrc: TBytes; const AWithKey: string; var AArg: TTSNode): string;
var
  Call, Ent, Args: TTSNode;
  Key            : string ;
begin
  Result:= '';
  Call:= AStmt;
  if (Call.NodeType = 'statement') and (Call.NamedChildCount = 1) then Call:= Call.NamedChild(0);
  if Call.NodeType <> 'exprCall' then Exit;
  Ent := Call.ChildByField('entity');
  Args:= Call.ChildByField('args');
  if Ent.IsNull or Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
  if Ent.NodeType = 'identifier' then
    Key:= if SameText(Trim(FieldNodeStr(Ent, ASrc)), 'Add') then AWithKey else '' // bare Add inside a SQL-text with
  else if (Ent.NodeType = 'exprDot') and SameText(Trim(FieldNodeStr(Ent.ChildByField('rhs'), ASrc)), 'Add') then
    Key:= SqlTextReceiverKey(Ent.ChildByField('lhs'), ASrc)
  else
    Key:= '';
  if Key <> '' then
  begin
    AArg  := Args.NamedChild(0);
    Result:= Key;
  end;
end;

// B-35 D18 residue: for a 'with' node, the run key of its RIGHTMOST entity
// when that entity is a SQL-text receiver (SqlTextReceiverKey), else ''. The
// rightmost entity shadows the others, so `with Q.SQL, Memo.Lines do Add(..)`
// adds to the memo and yields ''. The body and keyword children are skipped
// exactly as DRagLint.Index.CallResolver's with-scope reader skips them.
function SqlWithKey(const AWith: TTSNode; const ASrc: TBytes): string;
var
  Body, C: TTSNode;
  T      : string ;
  I      : Integer;
begin
  Result:= '';
  Body:= AWith.ChildByField('body');
  for I:= 0 to AWith.NamedChildCount - 1 do
  begin
    C:= AWith.NamedChild(I);
    if (not Body.IsNull) and (C.StartByte = Body.StartByte) and (C.EndByte = Body.EndByte) then Continue;
    T:= C.NodeType;
    if (T = 'comment') or ((Length(T) > 1) and (T[1] = 'k') and CharInSet(T[2], ['A'..'Z'])) then Continue;
    Result:= SqlTextReceiverKey(C, ASrc); // the last entity seen wins
  end;
end;

type
  // One receiver's open SQL.Add run (see the D18 banner above WalkSqlAddRuns).
  TSqlAddRun = record
    Text     : string ;
    Count    : Integer;
    IsDynamic: Boolean;
  end;

// Classifies and extracts every open run of ARuns that holds 2+ fragments (a
// dynamic run contributes its static prefix only), then empties ARuns. A nil
// ARuns is a no-op.
procedure FlushSqlAddRuns(ARuns: TDictionary<string, TSqlAddRun>; AReads, AWrites: TStringList);
begin
  if ARuns = nil then Exit;
  for var Run in ARuns.Values do
    if (Run.Count >= 2) and ClassifySqlText(Run.Text) then
      ExtractSqlTables(Run.Text, AReads, AWrites);
  ARuns.Clear;
end;

// D18: walks ABody's statement lists (any node's named children, in source
// order) assembling consecutive SQL.Add runs per receiver -- see the banner
// above IsSqlTextPropertyName for the full rule. The run dictionary is created
// only when a candidate statement is actually met, so the walk over ordinary
// expression nodes allocates nothing.
procedure WalkSqlAddRuns(const N: TTSNode; const ASrc: TBytes; const AWithKey: string; AReads, AWrites: TStringList);
var
  Runs     : TDictionary<string, TSqlAddRun>;
  Run      : TSqlAddRun;
  C, Arg   : TTSNode;
  Key, Text: string ;
  WithKey  : string ;
  IsDynamic: Boolean;
  I        : Integer;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then Exit; // nested routine -- analyzed separately, on its own
  WithKey:= if N.NodeType = 'with' then SqlWithKey(N, ASrc) else AWithKey;
  Runs:= nil;
  try
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(I);
      if (C.NodeType = 'comment') or StartsText('pp', C.NodeType) then Continue; // transparent
      Arg:= C;
      Key:= SqlAddRunKey(C, ASrc, WithKey, Arg);
      if Key = '' then
      begin
        FlushSqlAddRuns(Runs, AReads, AWrites); // any other statement ends every open run
        Continue;
      end;
      if Runs = nil then Runs:= TDictionary<string, TSqlAddRun>.Create;
      if not Runs.TryGetValue(Key, Run) then Run:= Default(TSqlAddRun);
      Inc(Run.Count);
      if not Run.IsDynamic then // a closed (dynamic) run takes no more text
      begin
        Text     := '';
        IsDynamic:= False;
        CollectConcatRun(Arg, ASrc, Text, IsDynamic);
        if IsDynamic then Text:= StaticSqlPrefix(Text);
        Run.Text     := Run.Text + Text + ' ';
        Run.IsDynamic:= IsDynamic;
      end;
      Runs.AddOrSetValue(Key, Run);
    end;
    FlushSqlAddRuns(Runs, AReads, AWrites);
  finally
    Runs.Free;
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    WalkSqlAddRuns(N.NamedChild(I), ASrc, WithKey, AReads, AWrites);
end;

// 1.67 L6-SQLJOIN: when AStmt (one named child of a statement list) assigns a
// SQL-text receiver -- `<recv>.Text := <arg>`, a bare `Text := <arg>` inside a
// SQL-text with (AWithKey), or `<recv> := <arg>` (ADO's string CommandText) --
// returns the receiver's run key (SqlTextReceiverKey) and sets AArg to the
// right-hand side; otherwise returns '' and leaves AArg untouched.
function SqlTextAssignKey(const AStmt: TTSNode; const ASrc: TBytes; const AWithKey: string; var AArg: TTSNode): string;
var
  Asg, Lhs, Rhs: TTSNode;
begin
  Result:= '';
  Asg:= AStmt;
  if (Asg.NodeType = 'statement') and (Asg.NamedChildCount = 1) then Asg:= Asg.NamedChild(0);
  if Asg.NodeType <> 'assignment' then Exit;
  Lhs:= Asg.ChildByField('lhs');
  Rhs:= Asg.ChildByField('rhs');
  if Lhs.IsNull or Rhs.IsNull then Exit;
  if (Lhs.NodeType = 'exprDot') and SameText(Trim(FieldNodeStr(Lhs.ChildByField('rhs'), ASrc)), 'Text') then
    Result:= SqlTextReceiverKey(Lhs.ChildByField('lhs'), ASrc)
  else if (Lhs.NodeType = 'identifier') and SameText(Trim(FieldNodeStr(Lhs, ASrc)), 'Text') then
    Result:= AWithKey
  else
    Result:= SqlTextReceiverKey(Lhs, ASrc);
  if Result <> '' then AArg:= Rhs;
end;

type
  // One joined segment of a SQL build (see HarvestJoinedSqlTexts).
  TSqlJoinSeg = record
    Text     : string ;
    Frags    : Integer; // non-blank literal fragments so far
    StartLine: Integer;
    StartCol : Integer;
    EndLine  : Integer;
    EndCol   : Integer;
  end;

// Every whitespace run (blank, tab, CR, LF) of AText as one space, trimmed.
function CollapseSqlWhitespace(const AText: string): string;
var
  SB     : TStringBuilder;
  InSpace: Boolean;
begin
  SB:= TStringBuilder.Create(Length(AText));
  try
    InSpace:= False;
    for var Ch in AText do
      if CharInSet(Ch, [' ', #9, #10, #13]) then InSpace:= True
      else
      begin
        if InSpace and (SB.Length > 0) then SB.Append(' ');
        InSpace:= False;
        SB.Append(Ch);
      end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

// Adds ASeg to AAcc as a 'sql-joined' row when it joined 2+ fragments, then empties ASeg.
procedure EmitSqlJoinSeg(AAcc: TList<TStringLiteral>; var ASeg: TSqlJoinSeg);
var
  Lit: TStringLiteral;
begin
  if ASeg.Frags >= 2 then
  begin
    Lit:= Default(TStringLiteral);
    Lit.Source   := 'pas';
    Lit.Kind     := SQL_JOINED_LITERAL_KIND;
    Lit.Text     := CollapseSqlWhitespace(ASeg.Text);
    Lit.StartLine:= ASeg.StartLine;
    Lit.StartCol := ASeg.StartCol;
    Lit.EndLine  := ASeg.EndLine;
    Lit.EndCol   := ASeg.EndCol;
    AAcc.Add(Lit);
  end;
  ASeg:= Default(TSqlJoinSeg);
end;

function HarvestJoinedSqlTexts(const ARoot: TTSNode; const ASrc: TBytes): TArray<TStringLiteral>;
var
  Acc: TList<TStringLiteral>;

  // Appends the '+' operands of N to ASeg, left to right; a dynamic operand
  // closes ASeg (EmitSqlJoinSeg) so nothing is glued across it.
  procedure AddOperand(const N: TTSNode; var ASeg: TSqlJoinSeg);
  var
    Dec: string;
  begin
    if N.IsNull then
      EmitSqlJoinSeg(Acc, ASeg)
    else if (N.NodeType = 'literalString') or (N.NodeType = 'literalChar') then
    begin
      Dec:= DecodeSqlLiteral(FieldNodeStr(N, ASrc));
      if Trim(Dec) <> '' then // #13#10 alone is glue, not a fragment
      begin
        if ASeg.Frags = 0 then
        begin
          ASeg.StartLine:= Integer(N.StartPoint.Row) + 1;
          ASeg.StartCol := Utf8ByteColToCharCol(ASrc, N.StartByte, N.StartPoint.Column) + 1;
        end;
        Inc(ASeg.Frags);
        ASeg.EndLine:= Integer(N.EndPoint.Row) + 1;
        ASeg.EndCol := Utf8ByteColToCharCol(ASrc, N.EndByte, N.EndPoint.Column) + 1;
      end;
      ASeg.Text:= ASeg.Text + Dec;
    end
    else if N.NodeType = 'exprParens' then
    begin
      if N.NamedChildCount >= 1 then AddOperand(N.NamedChild(0), ASeg) else EmitSqlJoinSeg(Acc, ASeg);
    end
    else if IsPlusBinary(N, ASrc) then
    begin
      AddOperand(N.ChildByField('lhs'), ASeg);
      AddOperand(N.ChildByField('rhs'), ASeg);
    end
    else if (N.NodeType = 'identifier') and SameText(Trim(FieldNodeStr(N, ASrc)), 'sLineBreak') then
      ASeg.Text:= ASeg.Text + ' '
    else
      EmitSqlJoinSeg(Acc, ASeg); // a variable, call, number, other operator: dynamic
  end;

  // Emits every open run of ARuns (EmitSqlJoinSeg), then empties it. A nil ARuns is a no-op.
  procedure FlushRuns(ARuns: TDictionary<string, TSqlJoinSeg>);
  var
    Seg: TSqlJoinSeg;
  begin
    if ARuns = nil then Exit;
    for var P in ARuns do
    begin
      Seg:= P.Value;
      EmitSqlJoinSeg(Acc, Seg);
    end;
    ARuns.Clear;
  end;

  // One statement list per level, as WalkSqlAddRuns: runs per receiver key.
  procedure Walk(const N: TTSNode; const AWithKey: string);
  var
    Runs        : TDictionary<string, TSqlJoinSeg>;
    Seg         : TSqlJoinSeg;
    C, Arg      : TTSNode;
    Key, WithKey: string ;
    I           : Integer;
    Consumed    : TArray<Boolean>; // children handled here: never walked again
  begin
    if N.IsNull then Exit;
    WithKey:= if N.NodeType = 'with' then SqlWithKey(N, ASrc) else AWithKey;
    Runs:= nil;
    SetLength(Consumed, N.NamedChildCount);
    try
      for I:= 0 to N.NamedChildCount - 1 do
      begin
        C:= N.NamedChild(I);
        if (C.NodeType = 'comment') or StartsText('pp', C.NodeType) then Continue; // transparent
        Arg:= C;
        Key:= SqlAddRunKey(C, ASrc, WithKey, Arg);
        if Key <> '' then
        begin
          Consumed[I]:= True;
          if Runs = nil then Runs:= TDictionary<string, TSqlJoinSeg>.Create;
          if Runs.TryGetValue(Key, Seg) then Seg.Text:= Seg.Text + ' ' // the line break Add inserts
          else Seg:= Default(TSqlJoinSeg);
          AddOperand(Arg, Seg);
          Runs.AddOrSetValue(Key, Seg);
          Continue;
        end;
        Key:= SqlTextAssignKey(C, ASrc, WithKey, Arg);
        FlushRuns(Runs); // any other statement ends every open run
        if Key <> '' then // `<recv>.Text := ..` starts the receiver's run anew
        begin
          Consumed[I]:= True;
          if Runs = nil then Runs:= TDictionary<string, TSqlJoinSeg>.Create;
          Seg:= Default(TSqlJoinSeg);
          AddOperand(Arg, Seg);
          Runs.AddOrSetValue(Key, Seg);
        end;
      end;
      FlushRuns(Runs);
    finally
      Runs.Free;
    end;
    for I:= 0 to N.NamedChildCount - 1 do
      if not Consumed[I] then Walk(N.NamedChild(I), WithKey);
  end;

begin
  Acc:= TList<TStringLiteral>.Create;
  try
    Walk(ARoot, '');
    // Dictionary order is not source order: sort, so the rows are deterministic.
    Acc.Sort(TComparer<TStringLiteral>.Construct(
      function(const L, R: TStringLiteral): Integer
      begin
        Result:= L.StartLine - R.StartLine;
        if Result = 0 then Result:= L.StartCol - R.StartCol;
        if Result = 0 then Result:= CompareStr(L.Text, R.Text);
      end));
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

// 1.69 EXT-PARAMBYNAME: True when AName is a by-name accessor whose single
// argument names a parameter or a field: TFDParams / TParams ParamByName and
// FindParam, TDataSet FieldByName and FindField.
function IsByNameAccessor(const AName: string): Boolean;
const
  NAMES: array[0..3] of string = ('ParamByName', 'FindParam', 'FieldByName', 'FindField');
begin
  Result:= False;
  for var S in NAMES do
    if SameText(AName, S) then Exit(True);
end;

function HarvestNameRefArgs(const ARoot: TTSNode; const ASrc: TBytes): TArray<TStringLiteral>;
var
  Acc: TList<TStringLiteral>;

  // The bare identifier node AArg names: AArg itself, or the last segment of a
  // dotted name (`uNames.FLD`); a null node for anything else.
  function NamedIdent(const AArg: TTSNode): TTSNode;
  begin
    Result:= AArg;
    if AArg.NodeType = 'exprDot' then Result:= AArg.ChildByField('rhs');
    if (not Result.IsNull) and (Result.NodeType <> 'identifier') then Result:= Default(TTSNode);
  end;

  procedure Visit(const N: TTSNode);
  var
    Ent, Args, Id: TTSNode;
    Callee       : string ;
    Lit          : TStringLiteral;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Ent := N.ChildByField('entity');
      Args:= N.ChildByField('args');
      if Ent.IsNull then Callee:= ''
      else if Ent.NodeType = 'identifier' then Callee:= Trim(FieldNodeStr(Ent, ASrc))
      else if Ent.NodeType = 'exprDot' then Callee:= Trim(FieldNodeStr(Ent.ChildByField('rhs'), ASrc));
      if IsByNameAccessor(Callee) and (not Args.IsNull) and (Args.NamedChildCount = 1) then
      begin
        Id:= NamedIdent(Args.NamedChild(0));
        if not Id.IsNull then
        begin
          Lit:= Default(TStringLiteral);
          Lit.Source   := 'pas';
          Lit.Kind     := NAME_REF_LITERAL_KIND;
          Lit.Text     := Trim(FieldNodeStr(Id, ASrc));
          Lit.StartLine:= Integer(Id.StartPoint.Row) + 1;
          Lit.StartCol := Utf8ByteColToCharCol(ASrc, Id.StartByte, Id.StartPoint.Column) + 1;
          Lit.EndLine  := Integer(Id.EndPoint.Row) + 1;
          Lit.EndCol   := Utf8ByteColToCharCol(ASrc, Id.EndByte, Id.EndPoint.Column) + 1;
          Acc.Add(Lit);
        end;
      end;
    end;
    for var I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end;

begin
  Acc:= TList<TStringLiteral>.Create;
  try
    Visit(ARoot);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

// ADP2 T7: fills ASqlReadsCsv/ASqlWritesCsv (', '-joined CSV strings -- the
// SAME JoinCappedDisplay format ReadsFields/WritesFields/CoveredBy already
// use, but since 2.1 N29 with NO cap) for one routine: table names mined from SQL
// string literals built in its OWN body. ABody is the SAME defProc.body
// node Analyze already matched for Cyclomatic/AnalyzeReadsWrites -- no
// second AST scan; ASrc is the file's own byte buffer from TAstParseCache
// (UTF-8, matching every other AST-text helper in this unit).
//
// Deduped + SORTED (TStringList Sorted/CaseInsensitive/dupIgnore, mirroring
// ComputeCoveredBy's Names list) for deterministic output regardless of
// literal encounter order or which run found a table first, then joined
// whole via JoinCappedDisplay (cap = MaxInt). '' for both when ABody is null (no
// matching defProc -- same "absence over a wrong fact" contract Cyclomatic/
// ReadsFields already follow) or the routine simply builds no recognizable
// SQL at all.
procedure AnalyzeSqlTables(const ABody: TTSNode; const ASrc: TBytes; out ASqlReadsCsv, ASqlWritesCsv: string);
var
  ReadSet, WriteSet    : TStringList  ;
  ReadsList, WritesList: TList<string>;
begin
  ASqlReadsCsv := '';
  ASqlWritesCsv:= '';
  if ABody.IsNull then Exit;

  ReadSet := TStringList.Create;
  WriteSet:= TStringList.Create;
  try
    ReadSet.Sorted := True;
    ReadSet.Duplicates := dupIgnore;
    ReadSet.CaseSensitive := False;
    WriteSet.Sorted:= True;
    WriteSet.Duplicates:= dupIgnore;
    WriteSet.CaseSensitive:= False;

    WalkSqlLiterals(ABody, ASrc, ReadSet, WriteSet);
    WalkSqlAddRuns(ABody, ASrc, '', ReadSet, WriteSet); // D18: SQL.Add lines assembled per receiver

    if (ReadSet.Count = 0) and (WriteSet.Count = 0) then Exit;

    ReadsList := TList<string>.Create;
    WritesList:= TList<string>.Create;
    try
      ReadsList.AddRange(ReadSet.ToStringArray);
      WritesList.AddRange(WriteSet.ToStringArray);
      ASqlReadsCsv := JoinCappedDisplay(ReadsList, MaxInt);   { 2.1 N29: every table; SqlTablesDisplay caps for display }
      ASqlWritesCsv:= JoinCappedDisplay(WritesList, MaxInt);
    finally
      WritesList.Free;
      ReadsList.Free;
    end;
  finally
    WriteSet.Free;
    ReadSet.Free;
  end;
end;

// ADP2 T8: returned-object ownership -- see this unit's banner comment
// (Task 8 paragraph) for the full ruleset/rationale. Duplicated locally
// (NOT reused from DRagLint.Doc.Facts' own private ParseReturnType, which
// is the IDENTICAL algorithm): Doc.Facts already `uses` THIS unit (for
// ComputeCoveredBy), so the reverse direction would be a real circular unit
// dependency -- the same "keep this unit standalone" precedent FieldNodeStr/
// LastSegment (above) already follow for the identical reason. Parses the
// return type from a signature of the form '(args): RetType' or ': RetType'
// (ProcSignatureOf's own format, DRagLint.Parser.Delphi13) -- the text after
// the LAST ':' that is outside the parameter parentheses. '' for a
// procedure/constructor/destructor signature (no such trailing ': Type').
function ParseReturnType(const ASig: string): string;
var CloseP, Colon: Integer;
begin
  Result:= '';
  CloseP:= ASig.LastDelimiter(')');
  Colon := ASig.LastDelimiter(':');
  if (Colon > CloseP) and (Colon >= 0) then
    Result:= Trim(Copy(ASig, Colon + 2, MaxInt)).TrimRight([';']);
end;

// 152b O7: the fixed list of well-known VALUE types that the T/I naming
// convention would misread (see IsReferenceTypeName's header, tier 2 and the
// Phase 2 final-review FIX). Shared by IsReferenceTypeName (read and index
// time) and IsDefiniteValueTypeName (index time), so both name the same set.
function IsBuiltinValueTypeName(const ABare: string): Boolean;
begin
  Result:= MatchText(ABare, [
    'Integer', 'Int64', 'UInt64', 'Cardinal', 'Byte', 'Word',
    'SmallInt', 'ShortInt', 'LongInt', 'LongWord', 'NativeInt', 'NativeUInt',
    'Boolean', 'ByteBool', 'WordBool', 'LongBool',
    'string', 'AnsiString', 'WideString', 'UnicodeString', 'ShortString',
    'Char', 'AnsiChar', 'WideChar',
    'Double', 'Single', 'Extended', 'Currency', 'Comp', 'Real', 'Real48',
    'TDateTime', 'TDate', 'TTime', 'TGUID', 'Variant', 'OleVariant',
    'Pointer', 'TBytes',
    // FIX (Phase 2 final review): common RTL VALUE-RECORD names -- see the
    // header comment above for the full rationale.
    'TRect', 'TPoint', 'TSize', 'TRectF', 'TPointF', 'TSizeF', 'TSmallPoint',
    'TValue', 'TColor', 'TGraphicsColor']);
end;

// ADP2 T8: object-type gate for the 'borrowed'/'self' verdicts (task brief
// step 5) -- a wrong 'borrowed'/'self' on a VALUE-returning function (e.g.
// 'function Count: Integer; begin Result := FCount; end;') is nonsense, so
// those two verdicts additionally require the function's OWN return type
// (ATypeName, already parsed via ParseReturnType) to be a REFERENCE type.
// 'new' needs no such gate -- 'T.Create' already guarantees an object.
// TWO-TIER check, per the task brief's own documented conservative
// heuristic:
//   1. STORE-RESOLVED (preferred): ATypeName's bare, unqualified segment
//      names a class or interface symbol somewhere in the index -- ground
//      truth, no guessing. FIX (Phase 2 T8 review, Fix 2): a store-resolved
//      skRecord/skEnum is likewise ground truth, but a NEGATIVE -- a Pascal
//      record/enum is a value type, so 'borrowed'/'self' would be just as
//      nonsensical for it as for Integer. The ORIGINAL loop only ever
//      short-circuited on the POSITIVE match (skClass/skInterface), so a
//      resolved skRecord fell through unnoticed to tier 2's T/I-prefix
//      heuristic below and could be wrongly accepted there (e.g. 'TMyRec =
//      record ... end;' starts with 'T'); the loop now Exits(False)
//      immediately on skRecord/skEnum too, so tier 2 is reached ONLY when
//      the store did not resolve the name to any of these four kinds at all
//      (a genuinely un-indexed type, e.g. a built-in TObject/TStream).
//   2. CHEAP FALLBACK (only when (1) finds nothing at all -- e.g. a
//      built-in/un-indexed system type like TObject/TStream, never declared
//      anywhere in THIS corpus): the Delphi class/interface NAMING
//      CONVENTION (starts with 'T' or 'I') -- EXCLUDING a fixed, documented
//      set of well-known VALUE types that also happen to start with one of
//      those letters (Integer, TDateTime, TGUID, ...), checked FIRST via
//      MatchText so e.g. 'Integer' is never misread as an object merely
//      because it starts with 'I'. Not exhaustive (a conservative, bounded
//      heuristic, exactly per the task brief's own example list) -- just the
//      common cases; an obscure un-indexed value-type name that is not on
//      this list and happens to start with T/I would still be (wrongly)
//      accepted here, an accepted residual imprecision of a "cheap fallback"
//      that only even runs when the store has NOTHING to say about the type.
//      FIX (Phase 2 final review, empirically reproduced against the built
//      exe): the exclusion list originally named only PRIMITIVE value types
//      (Integer/string/TDateTime/...), omitting common RTL VALUE-RECORD
//      names (System.Types/System.UITypes: TRect, TPoint, TSize, TRectF,
//      TPointF, TSizeF, TSmallPoint; System.Rtti: TValue; TColor/
//      TGraphicsColor: device/device-independent color values) -- every one
//      copy-by-value, never a class/interface, yet all start with 'T'. When
//      the unit declaring one of these is NOT itself present in the index
//      (System.Types is RTL, commonly not re-indexed as part of an
//      application corpus), tier 1 finds nothing and falls through to tier
//      2, which used to accept the bare 'T'-prefix and wrongly render e.g.
//      'function TWidget.GetBounds: TRect; begin Result := FBounds; end;'
//      as 'Owns returned: borrowed' -- nonsense for a value type no caller
//      could legitimately Free. Now added to the SAME exclusion list,
//      checked the SAME way (MatchText, before the T/I-prefix fallback) --
//      safe-direction only: this can only ever SUPPRESS a fact (Exit(False)
//      drops 'Owns returned:' entirely, the SAME omission tier 1's
//      skRecord/skEnum ground-truth negative above already produces when
//      the type IS indexed), never fabricate one.
//   151 X2R (index-order independence): tier 1 only trusts a candidate
//      declared in AFileId -- the routine's OWN file, whose symbols are
//      stored before its facts pass in every index order. A candidate from
//      another file was present or absent depending on whether that file was
//      indexed first, so a class named without the T/I prefix (Widget) stored
//      '' on a full index and 'borrowed' after an incremental reindex, and
//      doc-drift flagged the full-index block. Cross-file names now always go
//      to tier 2 (store-free); a record/enum the prefix accepts is still
//      dropped at read time by Doc.Facts ReturnsValueTypeNow (150 X2).
//      Guard: DLTester DLT.T4as3.ReturnsOwnerOrder.
function IsReferenceTypeName(const AStore: ISymbolStore; const ATypeName: string;
  const AFileId: Int64): Boolean;
var
  Bare : string         ;
  P    : Integer        ;
  Cands: TArray<TSymbol>;
  Cand : TSymbol        ;
begin
  Result:= False;
  Bare:= Trim(ATypeName);
  if Bare = '' then Exit;
  P:= Bare.LastDelimiter('.'); // strip a unit qualifier if present (Unit.TFoo -> TFoo)
  if P >= 0 then Bare:= Trim(Copy(Bare, P + 2, MaxInt));
  if Bare = '' then Exit;

  Cands:= AStore.FindSymbolsByExactName(Bare);
  for Cand in Cands do
  begin
    if (AFileId > 0) and (Cand.FileId <> AFileId) then Continue; // 151 X2R: own file only, see header; <= 0 = any file (152b O7 read gate)
    if Cand.Kind in [skClass, skInterface] then Exit(True);
    // FIX (Phase 2 T8 review, Fix 2): ground-truth NEGATIVE -- see this
    // function's header comment, tier 1, for why the ORIGINAL code's
    // silence here (no negative check at all) let a resolved value-typed
    // record/enum fall through to the T/I-prefix heuristic below and be
    // wrongly accepted as a reference type.
    if Cand.Kind in [skRecord, skEnum] then Exit(False);
  end;

  if IsBuiltinValueTypeName(Bare) then Exit(False);

  Result:= (Length(Bare) >= 2) and CharInSet(Bare[1], ['T', 'I']);
end;

// 152b O7 (index half of the read-time owner check): True only when ATypeName
// is CERTAINLY a value type without asking any other file -- a record / enum
// declared in AFileId (the routine's own file, stored before its facts pass in
// every index order) or a built-in value type (IsBuiltinValueTypeName). Anything
// else keeps the 'borrowed' / 'self' verdict in symbol_facts.returns_owner and
// Doc.Facts TDocFactsBuilder.Build decides at READ time with IsReferenceTypeName
// over the complete store: a non-T/I class from another unit (Widget) is then
// shown, a HWND / DWORD-like alias is not. Store-free across files, so the
// stored word cannot depend on index order (151 X2R).
function IsDefiniteValueTypeName(const AStore: ISymbolStore; const ATypeName: string;
  const AFileId: Int64): Boolean;
var
  Bare: string ;
  P   : Integer;
begin
  Result:= False;
  Bare  := Trim(ATypeName);
  P     := Bare.LastDelimiter('.');
  if P >= 0 then Bare:= Trim(Copy(Bare, P + 2, MaxInt));
  if Bare = '' then Exit;
  for var Cand in AStore.FindSymbolsByExactName(Bare) do
  begin
    if Cand.FileId <> AFileId then Continue;
    if Cand.Kind in [skClass, skInterface] then Exit(False);
    if Cand.Kind in [skRecord, skEnum] then Exit(True);
  end;
  Result:= IsBuiltinValueTypeName(Bare);
end;

// FIX (Phase 2 T8 review, Fix 1): the constructor-call's own RECEIVER node --
// the exprDot's 'lhs', i.e. what 'T.Create'/'APool.Create' is CALLED ON. N is
// whichever shape ExprIsConstructor (DRagLint.Analysis.Flow.Lattices) itself
// already matched: a bare 'exprDot' ('T.Create'), or an 'exprCall' whose
// 'entity' is that same 'exprDot' ('T.Create()'). IsNull (Default(TTSNode))
// when N matches neither shape -- defensive only; every real call site is
// guarded by ExprIsConstructor(N, ASrc) having already returned True first
// (see ClassifyReturnSite's 'new' check, below).
function ConstructorReceiverNode(const N: TTSNode): TTSNode;
var DotN: TTSNode;
begin
  Result:= Default(TTSNode);
  DotN  := Default(TTSNode);
  if N.NodeType = 'exprDot' then DotN:= N
  else if N.NodeType = 'exprCall' then DotN:= N.ChildByField('entity');
  if DotN.IsNull or (DotN.NodeType <> 'exprDot') then Exit;
  Result:= DotN.ChildByField('lhs');
end;

// FIX (Phase 2 T8 review, Fix 1): True only when ARecv (a constructor-call's
// receiver expression, from ConstructorReceiverNode) is confidently a
// bare/qualified TYPE reference -- e.g. 'TFoo' in 'TFoo.Create' -- and NOT an
// existing instance. Guards the false 'new' ClassifyReturnSite used to
// accept unconditionally from ExprIsConstructor, which matches PURELY on the
// member-access text 'create' and never inspects the receiver at all -- so a
// plain instance method merely NAMED Create (e.g. 'function TWidgetPool.
// Create: TWidget' that just returns a shared field, never allocating) used
// to read back as 'new' from ANY call site, e.g. 'Result := APool.Create;'.
//
// Walks ARecv's own leftmost/base identifier via the SAME lhs/entity/first-
// named-child descent DRagLint.Analysis.Flow.Lattices' LeftmostBaseVar
// already performs for the identical "find the base var of x / x.f / x.f.g"
// need (the descent shape is reused; LeftmostBaseVar itself is not, since it
// returns an AVars-only index and this needs the identifier's TEXT to
// additionally test against AFields) -- bounded to 32 hops against a
// malformed/cyclic tree, matching LeftmostBaseVar's own guard. The head
// identifier is rejected (Result:=False, i.e. NOT a type reference) when:
//   - no identifier is found at all within the hop bound (a receiver
//     bottoming out in a call result, an index expression, ... -- "cannot be
//     determined to be a type name" -- absence over a wrong verdict);
//   - it is literally 'self' (Self.Create is ambiguous: on a class method
//     Self is a metaclass and .Create allocates fresh, but on an ordinary
//     instance method Self IS the current instance and .Create reinitializes
//     it in place -- indistinguishable here, so never accepted as 'new');
//   - it resolves in AVars (ANY kind: a parameter, a local, Result itself)
//     -- an existing instance the routine already holds a reference to, e.g.
//     'APool.Create' where APool: TWidgetPool is a parameter;
//   - it resolves in AFields (an own-class field) -- e.g. 'FFactory.Create'.
// AVars/AFields are the SAME per-routine var table and own-class field-name
// set ClassifyReturnSite's OTHER branches (borrowed/self) already use.
//
// This narrows RECALL, never precision: a real class-reference-typed
// variable's '.Create' (e.g. 'AFactoryClass: TWidgetPoolClass; ... Result :=
// AFactoryClass.Create;' -- a genuine fresh allocation via a metaclass
// variable) is indistinguishable from an existing-instance receiver here, so
// it is rejected too (falls to 'unknown') -- an accepted, documented SAFE-
// direction imprecision: ABSENCE OVER A WRONG VERDICT, this fact's own
// governing principle, values a missed 'new' far below a wrong one (a wrong
// 'new' invites a double-free; a missed 'new' just omits a line).
function ConstructorReceiverIsTypeName(const ARecv: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable; AFields: TDictionary<string, string>): Boolean;
var Cur, Nxt: TTSNode; Guard: Integer; Head: string;
begin
  Result:= False;
  Head:= '';
  Cur:= ARecv;
  Guard:= 0;
  while (not Cur.IsNull) and (Guard < 32) do
  begin
    Inc(Guard);
    if Cur.NodeType = 'identifier' then
    begin
      Head:= NodeText(Cur, ASrc);
      Break;
    end;
    Nxt:= Cur.ChildByField('lhs');
    if Nxt.IsNull then Nxt:= Cur.ChildByField('entity');
    if Nxt.IsNull and (Cur.NamedChildCount > 0) then Nxt:= Cur.NamedChild(0);
    if Nxt.IsNull then Exit; // bottomed out on something other than an identifier -- undetermined, reject
    Cur:= Nxt;
  end;
  if Head = '' then Exit;                 // not found within the hop bound either -- undetermined, reject
  if Head = 'self' then Exit;             // Self.Create -- ambiguous instance receiver, reject
  if AVars.IndexOf(Head) >= 0 then Exit;  // a param/local/Result -- existing instance
  if AFields.ContainsKey(Head) then Exit; // an own-class field -- existing instance
  Result:= True;
end;

// ADP2 T8: classifies ONE return-site's RHS node N into exactly one of
// {new, borrowed, self, unknown} -- see this unit's banner comment (Task 8
// paragraph) for the full ruleset. AVars/AFields are the SAME per-routine
// var table and own-class field-name set AnalyzeReadsWrites (above)
// already builds (params/locals/Result; own-class field DISPLAY names,
// keyed lowercase) -- reused here for the 'borrowed' classification (a
// parameter or an own-class field), and to correctly EXCLUDE a LOCAL
// variable of the same name (explicitly 'unknown' per the task brief, even
// though it also resolves in AVars) from ever being misread as a field/
// param handle -- Pascal scoping: a local/Result SHADOWS a same-named
// field, the exact same precedence AnalyzeReadsWrites' own ResolveField
// already enforces.
function ClassifyReturnSite(const N: TTSNode; const ASrc: TBytes;  // dl:ok too-many-exit-points@dcff -- REVIEWED 2026-11-22 SLZ-S07: too-many-exit-points measured 7 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  AVars: TRoutineVarTable; AFields: TDictionary<string, string>): string;
var
  Op    : TTSNode;
  Lhs   : TTSNode;
  Key   : string ;
  VarIdx: Integer;
  V     : TRoutineVar;
begin
  Result:= 'unknown';
  if N.IsNull then Exit;

  // new: 'T.Create' (paren-less) / 'T.Create(...)' -- reuses DRagLint.
  // Analysis.Flow.Lattices' ExprIsConstructor AS-IS: the SAME 'exprDot' /
  // 'exprCall'-wrapping-'exprDot' rhs='create' shape-matcher the object-leak
  // escape analysis (TEscape) already relies on -- handles BOTH the
  // paren-less and parenthesized constructor-call shapes identically, so
  // this fact and the leak-detection lattice can never disagree about what
  // "looks like a constructor call". FIX (Phase 2 T8 review, Fix 1):
  // ExprIsConstructor matches PURELY on the member-access text 'create' and
  // NEVER inspects what it is called ON, so a plain instance method simply
  // NAMED Create (e.g. 'function TWidgetPool.Create: TWidget' that just
  // returns a shared field, never allocating) used to read back as 'new'
  // from ANY call site, e.g. 'Result := APool.Create;' where APool is an
  // existing instance. 'new' is now additionally gated on the call's own
  // RECEIVER (ConstructorReceiverNode) confidently being a bare/qualified
  // TYPE reference, not an existing instance -- see
  // ConstructorReceiverIsTypeName's own header comment for the full rule and
  // its accepted recall-narrowing tradeoff.
  if ExprIsConstructor(N, ASrc)
     and ConstructorReceiverIsTypeName(ConstructorReceiverNode(N), ASrc, AVars, AFields) then
    Exit('new');

  // self: bare 'Self', or 'Self as <Type>' (an 'exprBinary' whose operator
  // node-type is literally 'kAs' -- the SAME shape DRagLint.Parser.
  // Delphi13's own is/as ref-gap E check already keys on).
  if (N.NodeType = 'identifier') and (NodeText(N, ASrc) = 'self') then Exit('self');
  if N.NodeType = 'exprBinary' then
  begin
    Op:= N.ChildByField('operator');
    if (not Op.IsNull) and (Op.NodeType = 'kAs') then
    begin
      Lhs:= N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and (NodeText(Lhs, ASrc) = 'self') then
        Exit('self');
    end;
  end;

  // borrowed: a BARE identifier resolving to a routine PARAMETER (any mode)
  // or an own-class FIELD. A var-table hit that is NOT a parameter kind
  // (vkLocal, or vkResult -- e.g. a degenerate 'Result := Result') is
  // 'unknown', full stop -- it is NEVER also looked up in AFields, since a
  // local/Result of the same name as a field SHADOWS the field.
  if N.NodeType = 'identifier' then
  begin
    Key:= NodeText(N, ASrc);
    VarIdx:= AVars.IndexOf(Key);
    if VarIdx >= 0 then
    begin
      V:= AVars.Get(VarIdx);
      if V.Kind in [vkParamVar, vkParamOut, vkParamConst, vkParamValue] then Exit('borrowed');
      Exit('unknown'); // vkLocal / vkResult -- shadows any same-named field
    end;
    if AFields.ContainsKey(Key) then Exit('borrowed');
  end;

  // anything else (a call to another function, a local var that fell
  // through above, an index/deref expression, a with-block var, a ternary,
  // ...) -- never guessed.
  Result:= 'unknown';
end;

// ADP2 T8: single-pass walk collecting every 'Result :=' / 'Exit(<rhs>)'
// return-value site under N into ASites (each entry the site's OWN RHS
// node, for ClassifyReturnSite to inspect later) and detecting whether
// Result is EVER disposed (Result.Free / Result.DisposeOf / FreeAndNil
// (Result)) anywhere in the body (ADisposed) -- reuses DRagLint.Analysis.
// Flow.Lattices' DetectFreedVar (the SAME '.Free'/'.DisposeOf'/'FreeAndNil'
// shape-matcher the double-free lattice (TFreedState) already relies on),
// checked at every node, exactly like TEscape.Transfer's own per-CFG-item
// call. Mirrors WalkFieldRW's traversal shape (assignment/exprCall
// special-cased, everything else a generic named-child recursion) but for a
// DIFFERENT purpose (collecting return sites + a disposal flag, not field
// reads/writes). Skips a NESTED 'defProc' entirely (a local/nested
// routine's own Result belongs to IT, never the enclosing routine being
// analyzed here -- same guard WalkSqlLiterals already applies, for the
// identical reason -- see its own header comment). Stops recursing the
// moment ADisposed becomes True: once Result is known to be disposed
// somewhere, the overall verdict is OMIT regardless of what else is found,
// so there is nothing left worth collecting.
//
// AResultIdx MUST be >= 0 (the caller only calls this after confirming
// AVars.IndexOf('result') resolved) -- an assignment's lhs identifier is
// matched against AResultIdx via AVars.IndexOf too, so if Result were ever
// NOT found in AVars (AResultIdx = -1), an untranslatable/unrelated
// identifier that ALSO fails to resolve (-1) would wrongly compare equal;
// gating AResultIdx >= 0 at the call site avoids that entirely.
procedure WalkReturnsOwnerSites(const N: TTSNode; const ASrc: TBytes;  // dl:ok too-many-exit-points@2ad4 -- REVIEWED 2026-11-22 SLZ-S07: too-many-exit-points measured 6 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  AVars: TRoutineVarTable; AResultIdx: Integer; ASites: TList<TTSNode>; var ADisposed: Boolean);
var
  Lhs, Rhs, Ent, ArgsN: TTSNode;
  I: Integer;
begin
  if N.IsNull or ADisposed then Exit;
  if N.NodeType = 'defProc' then Exit; // nested routine -- its own Result, not this one's

  if DetectFreedVar(N, ASrc, AVars) = AResultIdx then
  begin
    ADisposed:= True;
    Exit;
  end;

  if N.NodeType = 'assignment' then
  begin
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and (AVars.IndexOf(NodeText(Lhs, ASrc)) = AResultIdx) then
      ASites.Add(Rhs) // a 'Result :=' (or aliased '<FunctionName> :=') site -- record the RHS
    else
      WalkReturnsOwnerSites(Lhs, ASrc, AVars, AResultIdx, ASites, ADisposed);
    WalkReturnsOwnerSites(Rhs, ASrc, AVars, AResultIdx, ASites, ADisposed);
    Exit;
  end;

  if N.NodeType = 'exprCall' then
  begin
    Ent  := N.ChildByField('entity');
    ArgsN:= N.ChildByField('args');
    if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and (NodeText(Ent, ASrc) = 'exit')
       and (not ArgsN.IsNull) and (ArgsN.NamedChildCount = 1) then
    begin
      ASites.Add(ArgsN.NamedChild(0)); // value-form 'Exit(<rhs>)' -- record the sole argument
      Exit;
    end;
    WalkReturnsOwnerSites(Ent, ASrc, AVars, AResultIdx, ASites, ADisposed);
    if not ArgsN.IsNull then
      for I:= 0 to ArgsN.NamedChildCount - 1 do
        WalkReturnsOwnerSites(ArgsN.NamedChild(I), ASrc, AVars, AResultIdx, ASites, ADisposed);
    Exit;
  end;

  for I:= 0 to N.NamedChildCount - 1 do
    WalkReturnsOwnerSites(N.NamedChild(I), ASrc, AVars, AResultIdx, ASites, ADisposed);
end;

// ADP2 T8: the ReturnsOwner fact for ASym -- '' (absence over a wrong
// verdict, this fact's own governing principle) unless EVERY return site
// unanimously classifies as the SAME high-confidence category. See this
// unit's banner comment (Task 8 paragraph) for the full rationale; see
// ClassifyReturnSite/WalkReturnsOwnerSites/IsReferenceTypeName (above) for
// each step's own rules. AProc/ABody are the SAME defProc/body nodes
// Analyze already matched for Cyclomatic/AnalyzeReadsWrites/
// AnalyzeSqlTables -- no second AST scan.
function AnalyzeReturnsOwner(const ABody: TTSNode; const ASrc: TBytes;  // dl:ok too-many-exit-points@5bdc -- REVIEWED 2026-11-22 (SLZ-S07 re-read after the layout/if-expression passes; exit count unchanged): the nine guard exits predate the index-throughput change, which only threaded the shared TRoutineVarTable through this signature; REVIEWED 2026-12-20 v200 SELFLINT: now 8 guard exits (one fewer than the nine above), same guard shape
  const ASym: TSymbol; AScope: TSymbolFactsScope; AVars: TRoutineVarTable; out AReturnTypeGate: string): string;
var
  RetTypeName: string             ;
  Vars       : TRoutineVarTable    ;
  ResultIdx  : Integer             ;
  Sites      : TList<TTSNode>      ;
  Disposed   : Boolean             ;
  Fields     : TDictionary<string, string>;
  Verdict    : string              ;
  Cat        : string              ;
begin
  Result:= '';
  AReturnTypeGate:= '';
  if ABody.IsNull then Exit;

  // GATE (function-shaped only) -- see this unit's banner comment (Task 8
  // paragraph, "GATE") for why this is Kind-agnostic (ASym.Kind in
  // [skFunction, skMethod] is a cheap defensive pre-filter only; the REAL
  // signal is the parsed return type, exactly like TDocFactsBuilder.Build's
  // OWN Result.ReturnType). '' here means a procedure (incl. a procedure
  // declared as a method) or a constructor/destructor -- none of them ever
  // carry a ': Type' suffix in their signature.
  if (ASym.Kind not in [skFunction, skMethod]) then Exit;
  RetTypeName:= ParseReturnType(ASym.Signature);
  if RetTypeName = '' then Exit;

  Vars  := AVars; { built once per routine by Analyze }
  Sites := TList<TTSNode>.Create;
  try
    ResultIdx:= Vars.IndexOf('result');
    if ResultIdx < 0 then Exit; // cannot reliably identify Result-sites at all -- abstain

    Disposed:= False;
    WalkReturnsOwnerSites(ABody, ASrc, Vars, ResultIdx, Sites, Disposed);

    if Disposed then Exit;        // Result.Free/DisposeOf/FreeAndNil(Result) seen -- does not cleanly escape
    if Sites.Count = 0 then Exit; // no 'Result :='/'Exit(<rhs>)' site found at all

    // Own-class fields (for the 'borrowed' classification) -- the SAME
    // FindAllChildSymbols(ASym.ParentId) own-class-only field resolver
    // AnalyzeReadsWrites (above) already uses. A free routine (ASym.ParentId
    // <= 0) simply has no fields to borrow from -- every bare-identifier
    // site then classifies 'unknown' (not a field, and if also not a
    // parameter) and the unanimity check below naturally omits. Per class,
    // not per routine -- see TSymbolFactsScope.
    Fields:= AScope.FieldNames(ASym.ParentId);

    // Unanimity: every site must classify to the SAME non-'unknown'
    // category. A single 'unknown' site, or ANY disagreement between two
    // otherwise-confident sites (the task brief's own 'Amb' fixture: one
    // 'new' site + one 'borrowed' site), omits the fact entirely -- never
    // guessed.
    Verdict:= '';
    for var LItem in Sites do
    begin
      Cat:= ClassifyReturnSite(LItem, ASrc, Vars, Fields);
      if Cat = 'unknown' then Exit;
      if Verdict = '' then Verdict:= Cat
      else if Verdict <> Cat then Exit;
    end;

    // Object-type gate (task brief step 5): 'new' is already
    // object-guaranteed ('T.Create'), no gate needed. 'borrowed'/'self'
    // additionally require the FUNCTION'S OWN return type to be a reference
    // type -- else a value-returning function (e.g. Count: Integer above)
    // would wrongly render 'borrowed'/'self' for a plain value type.
    // 152b O7: only a CERTAIN value type is dropped here; the rest is gated at
    // read time (Doc.Facts) against the complete store -- see IsDefiniteValueTypeName.
    // 1.71: asked by CompleteSymbolFacts, while the file is stored.
    if (Verdict = 'borrowed') or (Verdict = 'self') then AReturnTypeGate:= RetTypeName;

    Result:= Verdict;
  finally
    Sites.Free; { Vars and Fields are shared -- Analyze and the class-field cache own them }
  end;
end;

class function TSymbolFactsAnalyzer.Analyze(const ASym: TSymbol; const AFilePath: string; const ABody: TArray<string>; AScope: TSymbolFactsScope;  // dl:ok unused-parameter@054c -- v167 LOOPZERO-DL: reserved by the documented public contract (see the ABody param doc: a later fact group reads the body); callers already pass it; REVIEWED 2026-12-20 v200 SELFLINT: the signature line changed; ABody is still unread and still reserved by the documented contract
  out APending: TSymbolFactsPending; out AAst: TSymbolFactsAst; const AFileSymbols: TArray<TSymbol>): TSymbolFacts;
var
  Mark : Int64           ;
  PF   : TParsedFile     ;
  Procs: TArray<TTSNode> ;
  Proc : TTSNode         ;
  Body : TTSNode         ;
  Vars : TRoutineVarTable;
begin
  // Every fact field starts at Default(TSymbolFacts)'s zero value; Task 3
  // (ADP2) fills in Cyclomatic/BodyLoc below. Tasks 4/6 (ADP2) fill in
  // ReadsFields/WritesFields/DfmEvent (see below); Tasks 7-8 populate the
  // remaining groups -- ABody stays unused until then.
  Result:= Default(TSymbolFacts);
  Result.SymbolId:= ASym.Id;
  Result.Present := True;
  APending:= Default(TSymbolFactsPending);
  AAst:= Default(TSymbolFactsAst);

  // BodyLoc: pure symbol-range arithmetic, no AST needed. Clamped to >= 0 as
  // a defensive guard (mirrors TIndexer.SliceBodyLines' Lo/Hi clip) though
  // ImplEndLine >= ImplStartLine always holds for a real routine body.
  Result.BodyLoc:= ASym.ImplEndLine - ASym.ImplStartLine;
  if Result.BodyLoc < 0 then Result.BodyLoc:= 0;

  // ADP2 T6: DfmEvent -- deliberately computed HERE, independent of the
  // Cyclomatic/ReadsWrites block below: unlike those two, this fact does not
  // need ASym's OWN .pas file AST at all (it needs the SIBLING .dfm's own
  // tree, via AnalyzeDfmEvent), so it must not be skipped
  // just because AFilePath's OWN parse happens to fail (PF.Tree = nil).
  Mark:= TStopwatch.GetTimeStamp;
  Result.DfmEvent:= AnalyzeDfmEvent(ASym, AFilePath, AScope, AFileSymbols);
  AScope.Clock(FP_DFM, Mark);

  // Cyclomatic: find the defProc node whose OWN StartPoint matches
  // ASym.ImplStartLine -- the EXACT provenance the parser used to stamp
  // ImplStartLine in the first place (DRagLint.Parser.Delphi13's defProc walk
  // calls SetRoutineImplRange(..., Integer(ANode.StartPoint.row) + 1, ...)
  // where ANode IS the defProc), so this lookup is guaranteed to find the
  // right routine whenever the same source parses the same way twice.
  // TAstParseCache.Get is memoized per file (see this unit's banner comment
  // and the indexer's facts-pass comment): the FIRST Analyze call for a file
  // parses it; every other routine in the SAME file reuses the cached tree --
  // one extra parse PER FILE (on top of the indexer's own parse), not per
  // routine. CfgFindProcs (DRagLint.Analysis.Cfg) collects every defProc in
  // the tree; an O(routines-in-file) linear scan then matches by line -- no
  // positional (point-based) node lookup is exposed by the TTSNode API, and
  // this walk is accepted as index-time cost (see the Phase 2 design).
  PF:= TAstParseCache.Get(AFilePath);
  AScope.Clock(FP_PARSE, Mark);
  if PF.Tree <> nil then
  begin
    Procs:= AScope.Procs(PF.Tree);
    AScope.Clock(FP_PROCS, Mark);
    for Proc in Procs do
      if Integer(Proc.StartPoint.Row) + 1 = ASym.ImplStartLine then
      begin
        Body:= Proc.ChildByField('body');
        AAst.Found:= True; { taint T1: the data_flows pass reuses this match }
        AAst.Proc := Proc;
        AAst.Body := Body;
        AAst.Src  := PF.Src;
        Result.Cyclomatic:= TAstChecker.CyclomaticOf(Body);
        AScope.Clock(FP_CYCLO, Mark);
        { 2026-09-28 PERF: the routine's var table, built ONCE here and read by
          the four analyses below. Each used to build its own from the same
          Proc -- four identical walks of the declaration section per routine.
          None of them mutates it (they only IndexOf/Get), and every one of them
          exits on a null Body before touching it, which is why it is built only
          for a non-null Body. }
        Vars:= if Body.IsNull then nil else TRoutineVarTable.Build(Proc, PF.Src);
        AScope.Clock(FP_VARS, Mark);
        try
        // ADP2 T4: Reads/Writes fields -- the SAME matched Proc/Body, no 2nd
        // AST scan. See AnalyzeReadsWrites' header comment (above, this
        // unit's implementation section) for the field-set + classification
        // rules.
        AnalyzeReadsWrites(Proc, Body, PF.Src, ASym, AScope, Vars, Result.ReadsFields, Result.WritesFields,
          Result.OwnReads, Result.OwnWrites, Result.HeldReads, Result.HeldWrites);
        AScope.Clock(FP_RW, Mark);
        // v(ADP3 T11): var/out parameter writes -- same matched Proc/Body, no
        // 2nd AST scan. Complements the line above: that one resolves against
        // the owning class's FIELDS, this one against the routine's own
        // parameter list, so a free routine is covered too. See
        // WalkMutatedParams' header for the classification rules.
        Result.MutatesParams:= AnalyzeMutatesParams(Body, PF.Src, Vars);
        AScope.Clock(FP_PARAMS, Mark);
        // 1.56 B5: must-write facts -- what is written on EVERY normally-returning
        // path (Result, var / out parameters, own fields). A proof fact for
        // check-init; see the header above TMustWriteSolver. Own fields only, so
        // a free or nested routine (ParentId <= 0 / a routine parent) passes none.
        Result.MustWrites:= AnalyzeMustWrites(Proc, PF.Src, Vars,
          if ASym.ParentId > 0 then AScope.FieldNames(ASym.ParentId) else nil);
        AScope.Clock(FP_MUST, Mark);
        // v(ADP3 T12): UI affinity -- same matched Proc/Body, no 2nd AST scan.
        // POSITIVE FINDINGS ONLY; see AnalyzeUiAffinity's header for why the
        // empty result must never be rendered as a thread-safety claim.
        APending.UiTouches:= AnalyzeUiAffinity(Body, PF.Src, ASym, AScope, Vars);
        AScope.Clock(FP_UI, Mark);
        // v(ADP3 T13): external surfaces + transaction verbs -- same matched
        // Body, no 2nd AST scan. Stored as 'resources|transactions'; see
        // AnalyzeTouches' header for the wire format and the match-shape rules.
        Result.Touches:= AnalyzeTouches(Body, PF.Src);
        AScope.Clock(FP_TOUCH, Mark);
        // ADP2 T7: SQL tables touched -- same matched Body node, no 2nd AST
        // scan. See AnalyzeSqlTables' header comment (above, this unit's
        // implementation section) for the full literal-concatenation +
        // conservative FROM/JOIN/INSERT/UPDATE/DELETE table-name extraction
        // pipeline.
        AnalyzeSqlTables(Body, PF.Src, Result.SqlReads, Result.SqlWrites);
        AScope.Clock(FP_SQL, Mark);
        // ADP2 T8: returned-object ownership -- same matched Proc/Body, no
        // 2nd AST scan. See AnalyzeReturnsOwner's header comment (above,
        // this unit's implementation section) for the full site-collection
        // + unanimity + object-type-gate ruleset.
        Result.ReturnsOwner:= AnalyzeReturnsOwner(Body, PF.Src, ASym, AScope, Vars, APending.ReturnTypeGate);
        AScope.Clock(FP_OWNER, Mark);
        finally
          Vars.Free;
        end; // try
        Break;
      end;
    // No matching defProc: Cyclomatic stays 0 and Reads/WritesFields/
    // SqlReads/SqlWrites stay '' (absence over a wrong number/fact -- e.g. a
    // stale/mismatched parse, or ASym's file changed between the indexer's
    // own parse and this cache lookup).
  end;
end;

procedure CompleteSymbolFacts(const AStore: ISymbolStore; AFileId: Int64; const APending: TSymbolFactsPending;
  AUiTypes: TDictionary<string, Boolean>; var AFacts: TSymbolFacts);
var
  Hits: TList<string>;
  Mark: Int64        ;
begin
  Mark:= TStopwatch.GetTimeStamp;
  if Length(APending.UiTouches) > 0 then
  begin
    Hits:= TList<string>.Create;
    try
      for var T: TUiTouch in APending.UiTouches do
        if (T.IsGlobal or IsUiTypeName(AStore, T.TypeName, AUiTypes)) and (Hits.IndexOf(T.Display) < 0) then Hits.Add(T.Display);
      AFacts.UiAffinity:= JoinCappedDisplay(Hits, FIELD_RW_CAP);
    finally
      Hits.Free;
    end;
  end;
  var Split: Int64:= TStopwatch.GetTimeStamp;
  AtomicIncrement(GFactsProf[FP_UI], Split - Mark);
  if (APending.ReturnTypeGate <> '') and IsDefiniteValueTypeName(AStore, APending.ReturnTypeGate, AFileId) then AFacts.ReturnsOwner:= '';
  AtomicIncrement(GFactsProf[FP_OWNER], TStopwatch.GetTimeStamp - Split);
end;

// ADP2 T5: display cap + bounded reverse-hop depth/walk-size for the
// Covered-by-tests fact -- see ComputeCoveredBy's own header comment
// (interface section) and this unit's banner "TASK 5 OVERRIDE" +
// "IMPLEMENTATION NOTE" for the full rationale. COVERED_BY_CAP mirrors
// FIELD_RW_CAP's convention (a dedicated const per fact, not shared) but is
// deliberately smaller (5, not 8): CalledFrom's own display cap (DRagLint.
// Doc.Facts, docs.max_callers) already defaults to 5, and Covered-by is
// conceptually a FILTERED view of the same caller set, so matching that
// default keeps the two lines visually consistent.
const
  COVERED_BY_CAP     = 5;   // display cap + '(+N more)' threshold
  COVERED_BY_DEPTH   = 3;   // reverse hops walked (brief's suggested "<= 3")
  COVERED_BY_MAXWALK = 200; // hard cap on distinct caller routines expanded per render (see ComputeCoveredBy's remarks)

// LastSegment: "Unit.TClass.Method" -> "Method"; "Unit.Method" -> "Method";
// a bare name -> itself. Duplicated locally (mirrors DRagLint.Refactor.
// TestStub's own TSG_LastSegment, whose header comment states the same
// "keep this unit standalone" reasoning) rather than reaching into
// DRagLint.Doc.Facts' private, non-exported LastSeg -- which would also
// require Doc.Facts to export it, and Doc.Facts already `uses` THIS unit
// (for ComputeCoveredBy), so pulling the other way would be a real circular
// unit dependency.
function LastSegment(const S: string): string;
var P: Integer;
begin
  P:= S.LastDelimiter('.');
  Result:= if P >= 0 then Copy(S, P + 2, MaxInt) else S;
end;

{ 152b O6F: run-level memos of the walk's symbol lookups. GCbTestCase: rule (b) per FIXTURE
  CLASS -- every method of one class asked GetTransitiveAncestors for the same class again.
  GCbSymbols: the symbol rows IsTestRoutine and TargetIsMethodOf read -- the same caller and its
  owning class were fetched by both, and by every sibling method. Key: store pointer + id (ids
  are per-DB, as for the other covered-by memos); cleared by ClearCoveredByMemos. }
var
  GCbTestCase: TDictionary<string, Boolean>;
  GCbSymbols : TDictionary<string, TSymbol>;

function MemoSymbolById(const AStore: ISymbolStore; AId: Int64): TSymbol;
begin
  var Key: string:= IntToHex(NativeUInt(Pointer(AStore))) + ':' + IntToStr(AId);
  if GCbSymbols.TryGetValue(Key, Result) then Exit;
  Result:= AStore.GetSymbolById(AId);
  GCbSymbols.Add(Key, Result);
end;

function DescendsFromTestCase(const AStore: ISymbolStore; AClassId: Int64): Boolean;
var
  Anc: TTypeAncestor;
begin
  var Key: string:= IntToHex(NativeUInt(Pointer(AStore))) + ':' + IntToStr(AClassId);
  if GCbTestCase.TryGetValue(Key, Result) then Exit;
  Result:= False;
  { An index with no 'TTestCase' name at all cannot answer True (HasTestCaseAncestryNames is
    that proof); asked once per run under the key '<store>:*'. }
  var AnyKey: string:= IntToHex(NativeUInt(Pointer(AStore))) + ':*';
  var Any: Boolean;
  if not GCbTestCase.TryGetValue(AnyKey, Any) then
  begin
    Any:= AStore.HasTestCaseAncestryNames;
    GCbTestCase.Add(AnyKey, Any);
  end;
  if not Any then Exit;
  for Anc in AStore.GetTransitiveAncestors(AClassId) do
    if Anc.MatchesName('TTestCase') then { alias AND its target }
    begin
      Result:= True;
      Break;
    end;
  GCbTestCase.Add(Key, Result);
end;

// True when the caller routine identified by (ASymbolId, AQName, ALocation)
// -- one row of a FindResolvedCallers/FindUnresolvedNameCallers result -- is
// a TEST routine, by either of two GROUND-TRUTH rules:
//   (a) its DECLARING FILE's basename matches the '*Test'/'Test*' naming
//       convention, case-insensitive (the DUnitX corpus-wide convention --
//       e.g. 'UWidgetTests.pas' or 'TestWidget.pas'), AND the routine ITSELF
//       looks like a test by (a1) its own name carrying the 'Test' prefix, or
//       (a2) being a method of a class whose name matches the same '*Test'/
//       '*Tests'/'Test*' fixture convention.
//
//       v(B10): the file check ALONE used to be sufficient, and that was the
//       defect YADF filed. A test file holds helpers as well as tests --
//       `CodeChars` and `Check` in YADF's Test\GuardTest.dpr are plain local
//       helpers, and `CodeChars` was rendered as a coverer of three
//       YADF.LineScan symbols. The file rule is now NECESSARY but not
//       SUFFICIENT. It is still checked first and still query-free.
//
//       (a1) is the load-bearing half and it covers every shape in the corpora
//       this engine is used on: YADF's tests are free `Test*` procedures in a
//       .dpr, drag-lint's own StorageHelperEdgesTests.dpr is the same shape,
//       and DRagLint.Refactor.TestStub GENERATES `Test_<Method>_HappyPath`.
//       (a2) exists for the attribute-driven DUnitX fixture whose methods need
//       NOT carry the prefix (`[Test] procedure RoundTrips` on a TFooTests
//       class); the attribute itself is unreadable here, see the route-(c)
//       note below, so the FIXTURE CLASS's name stands in for it.
//
//       RESIDUAL, disclosed rather than implied: (a2) still admits a non-test
//       HELPER METHOD declared on a fixture class. That is a much narrower
//       leak than the file rule (it must be a method, on a test-named class,
//       in a test-named file) and it is not reachable without the attribute
//       route; a free helper -- the shape actually filed -- is now excluded.
//   (b) INDEPENDENT of both file and routine naming: its ENCLOSING CLASS transitively
//       descends from a class literally named 'TTestCase' (a legacy-DUnit-
//       style fixture) -- AStore.GetTransitiveAncestors, the SAME ancestry
//       walk DRagLint.Doc.Facts' Overrides/Implements gather already uses.
//       ASymbolId is the caller ROUTINE's own id (TResolvedCaller.
//       EnclosingSymbolId, already resolved by the caller), so no further
//       name-based re-resolution is needed here. GetTransitiveAncestors
//       returns UNRESOLVED heritage edges too (name-only leaves -- see its
//       own header comment), so this fires even when TTestCase itself (e.g.
//       DUnit's TestFramework.pas) is outside the indexed corpus, which is
//       the realistic case.
//
// A [Test]/[TestCase] CUSTOM ATTRIBUTE is deliberately NOT checked as a
// third rule (route (c) in the task brief): CONFIRMED by reading
// TIndexer.ResolveEnclosingSymbolId (DRagLint.Core.Indexer) that a
// reference's EnclosingSymbolId is resolved ONLY by testing the reference's
// line against a ROUTINE'S IMPLEMENTATION range (ImplStartLine..
// ImplEndLine). A custom attribute like '[Test]' decorates the BARE
// INTERFACE-SECTION declaration one or more lines above the routine's own
// body -- outside any routine's impl range -- so the 'attribute' reference
// the parser DOES emit (DRagLint.Parser.Delphi13's Walk, NodeType =
// 'attribute') always comes back with EnclosingSymbolId = 0 (unenclosed).
// No store primitive answers "does method M carry attribute X" any other
// way, so route (c) is skipped per the task's own documented contingency
// (route (a)/(b) are the "high-signal core"; attributes would be a bonus
// this index cannot currently support).
function IsTestRoutine(const AStore: ISymbolStore; ASymbolId: Int64; const ALocation: string): Boolean;
var
  BaseName : string;
  Sym      : TSymbol;
  ParentSym: TSymbol;
begin
  Result:= False;
  if ASymbolId <= 0 then Exit;
  Sym:= MemoSymbolById(AStore, ASymbolId);

  // (a) file-name convention -- query-free, and NECESSARY-not-sufficient
  //     (B10). One of (a1)/(a2) must corroborate it.
  BaseName:= ChangeFileExt(ALocation, '');
  if StartsText('Test', BaseName) or EndsText('Test', BaseName) then
  begin
    // (a1) the routine's own name carries the convention.
    if StartsText('Test', Sym.Name) then Exit(True);
    // (a2) or it is a method of a fixture-named class.
    if Sym.ParentId > 0 then
    begin
      ParentSym:= MemoSymbolById(AStore, Sym.ParentId);
      if (ParentSym.Kind = skClass)
         and (StartsText('Test', ParentSym.Name)
              or EndsText('Test', ParentSym.Name)
              or EndsText('Tests', ParentSym.Name)) then Exit(True);
    end;
  end;

  // (b) TTestCase ancestry -- reached whenever (a) did not already conclude.
  if Sym.ParentId <= 0 then Exit;
  ParentSym:= MemoSymbolById(AStore, Sym.ParentId);
  if ParentSym.Kind <> skClass then Exit;
  Result:= DescendsFromTestCase(AStore, ParentSym.Id); // 152b O6F: memo per class
end;

// v(ADP3 T14): DI/ORM wiring for one symbol, as the stored wire string --
// '; '-joined entries, each 'di:<interface> (<lifetime>)' or
// 'ds:<symbol> -> <RELATION> (<COL>, <COL>)'. '' when the symbol is neither
// registered nor linked. NO NEW AST ANALYSIS: this is a pure join over tables
// the index already carries (di_bindings, orm_links, fb_relations, fb_columns).
//
// COMPUTED AT RENDER TIME, NOT INDEX TIME -- a deliberate deviation from the
// plan, and the SECOND fact to need it after ADP2 T5's CoveredBy, for the same
// class of reason: the data does not exist yet when the facts loop runs.
//   * orm_links is written by a SEPARATE pass (DRagLint.Sql.OrmLinker, the
//     `orm-link` command), which starts with `DELETE FROM orm_links` and
//     rebuilds. It is not part of `index` at all. An index-time wiring column
//     would therefore be EMPTY on every first index, and could only pick the
//     links up on a later reindex -- which re-inserts the Delphi symbols with
//     NEW ids, leaving the orm_links rows (whose delphi_symbol_id has no FK and
//     so is never cascaded) pointing at symbols that no longer exist. The fact
//     would be reliably wrong rather than occasionally stale.
//   * di_bindings IS written during the same index pass, so that half could
//     have been index-time; splitting one fact across two computation times to
//     save one query would be a worse trade than the query.
// symbol_facts.wiring therefore stays UNWRITTEN/RESERVED, exactly as
// symbol_facts.covered_by does -- see TDocFacts.CoveredBy's own field comment.
//
// A METHOD IS WIRED THROUGH ITS CLASS. `Registered as:` is a property of the
// registered type, so for a method the lookup uses the owning class's name
// (ASym.ParentId); for a class symbol it uses its own. The dataset link is
// looked up for both the symbol and its parent, since orm-link may attach
// either.
function ComputeWiring(const AStore: ISymbolStore; const ASym: TSymbol): string;
const
  DI_UNIT_SEP = #1;  // joins the unit names of one entry while it is built; never reaches the output
var
  Entries : TStringList        ;
  TypeName: string             ;
  OwnerId : Int64              ;
  Parent  : TSymbol            ;
  B       : TDiBindingRow      ;
  DiUnits : TStringList        ;

  procedure AddDatasetLinks(ASymbolId: Int64; const ADisplay: string);
  var Lk: TOrmDatasetLink; Cols: string; I: Integer;
  begin
    if ASymbolId <= 0 then Exit;
    for Lk in AStore.FindOrmDatasetLinks(ASymbolId) do
    begin
      Cols:= '';
      for I:= 0 to High(Lk.Columns) do
      begin
        if I > 0 then Cols:= Cols + ', ';
        Cols:= Cols + Lk.Columns[I];
      end;
      if Cols <> '' then
        Entries.Add(Format('ds:%s -> %s (%s)', [ADisplay, Lk.RelationName, Cols]))
      else
        Entries.Add(Format('ds:%s -> %s', [ADisplay, Lk.RelationName]));
    end;
  end;

begin
  Result:= '';
  if ASym.Id <= 0 then Exit;

  Entries:= TStringList.Create;
  try
    { the same registration can be reachable twice: dropped below with IndexOf, because
      Duplicates only acts on a SORTED list and this one keeps registration order }
    // --- DI: what is this type registered as? -------------------------------
    TypeName:= '';
    OwnerId := 0;
    if ASym.Kind = skClass then
    begin
      TypeName:= ASym.Name;
      OwnerId := ASym.Id;
    end
    else if ASym.ParentId > 0 then
    begin
      Parent:= AStore.GetSymbolById(ASym.ParentId);
      if Parent.Kind = skClass then
      begin
        TypeName:= Parent.Name;
        OwnerId := Parent.Id;
      end;
    end;
    if TypeName <> '' then
    begin
      { N04: one entry per distinct text; the units that register it are kept beside it (parallel list,
        #1-joined) and named after it only when there is more than one of them }
      DiUnits:= TStringList.Create;
      try
        for B in AStore.FindDiBindingsForImpl(TypeName) do
          if Trim(B.InterfaceName) <> '' then
          begin
            var Entry: string:= if Trim(B.Lifetime) <> '' then Format('di:%s (%s)', [B.InterfaceName, B.Lifetime])
                                 else Format('di:%s', [B.InterfaceName]);
            var RegUnit: string:= ChangeFileExt(ExtractFileName(AStore.GetFilePath(B.FileId)), '');
            var At: Integer:= Entries.IndexOf(Entry);
            if At < 0 then
            begin
              Entries.Add(Entry);
              DiUnits.Add(RegUnit);
            end
            else if (RegUnit <> '') and (DiUnits[At] <> RegUnit) and not DiUnits[At].Contains(DI_UNIT_SEP + RegUnit)
              and not DiUnits[At].StartsWith(RegUnit + DI_UNIT_SEP) then DiUnits[At]:= DiUnits[At] + DI_UNIT_SEP + RegUnit;
          end;
        for var DiAt: Integer:= 0 to DiUnits.Count - 1 do
          if DiUnits[DiAt].Contains(DI_UNIT_SEP) then
            Entries[DiAt]:= Entries[DiAt] + ' in ' + DiUnits[DiAt].Replace(DI_UNIT_SEP, ', ');
      finally
        DiUnits.Free;
      end;
    end;

    // --- ORM: which relation does this symbol read/write? -------------------
    AddDatasetLinks(ASym.Id, ASym.Name);
    if (OwnerId > 0) and (OwnerId <> ASym.Id) then
      AddDatasetLinks(OwnerId, TypeName);

    if Entries.Count = 0 then Exit;
    Result:= string.Join('; ', Entries.ToStringArray);
  finally
    Entries.Free;
  end;
end;

{ 152b O6: run-level memos for ComputeCoveredBy's store lookups.
  Every hover / document Build walks up to COVERED_BY_DEPTH reverse hops, and each
  hop asked the store again for the same answers another walk had already fetched:
  the callers of a shared caller, whether a routine is a test, whether a target is
  a method. Profiled on the microniteTests copy (100 hovers): 7.4 ms per hover in
  ComputeCoveredBy, all of it in those store calls (~1 ms each). The memo holds
  exactly what the store returned, so a hit returns the identical answer (identity:
  the retired hover-cost.ps1 -RequireIdentical).
  KEYED BY THE STORE POINTER, like Doc.Facts' run-level memos and for the same
  reason (ids are per-DB); cleared by ClearCoveredByMemos, which
  Doc.Facts.ClearDocFactsMemos calls wherever a store is reopened. }
var
  GCbCallers: TDictionary<string, TArray<TResolvedCaller>>; // 'r' resolved by id / 'n' unresolved by name
  GCbFlags  : TDictionary<string, Boolean>;                 // 'm' TargetIsMethodOf / 't' IsTestRoutine

function CbKey(const AStore: ISymbolStore; const AKind: Char; const ARest: string): string;
begin
  Result:= AKind + IntToHex(NativeUInt(Pointer(AStore))) + ':' + ARest;
end;

procedure ClearCoveredByMemos;
begin
  if GCbCallers <> nil then GCbCallers.Clear;
  if GCbFlags   <> nil then GCbFlags.Clear;
  if GCbTestCase <> nil then GCbTestCase.Clear;
  if GCbSymbols  <> nil then GCbSymbols.Clear;
end;

function MemoResolvedCallers(const AStore: ISymbolStore; ASymbolId: Int64): TArray<TResolvedCaller>;
begin
  var Key: string:= CbKey(AStore, 'r', IntToStr(ASymbolId));
  if GCbCallers.TryGetValue(Key, Result) then Exit;
  Result:= AStore.FindResolvedCallers(ASymbolId);
  GCbCallers.Add(Key, Result);
end;

// Keyed by the name AS GIVEN (case kept): the memo never assumes how the store
// compares names, so a hit is always the answer the same call returned.
function MemoNameCallers(const AStore: ISymbolStore; const AName: string): TArray<TResolvedCaller>;
begin
  var Key: string:= CbKey(AStore, 'n', AName);
  if GCbCallers.TryGetValue(Key, Result) then Exit;
  Result:= AStore.FindUnresolvedNameCallers(AName);
  GCbCallers.Add(Key, Result);
end;

function MemoIsTestRoutine(const AStore: ISymbolStore; ASymbolId: Int64; const ALocation: string): Boolean;
begin
  var Key: string:= CbKey(AStore, 't', IntToStr(ASymbolId) + ':' + ALocation);
  if GCbFlags.TryGetValue(Key, Result) then Exit;
  Result:= IsTestRoutine(AStore, ASymbolId, ALocation);
  GCbFlags.Add(Key, Result);
end;

function ComputeCoveredBy(const AStore: ISymbolStore; const ASym: TSymbol): string;
var
  Names  : TStringList;
  Visited: TDictionary<Int64, Boolean>; // caller-routine ids already expanded, across the WHOLE walk (cycle guard + the render-size cap)
  { lowercased test qname -> was it reached by at least one VERIFIED path.
    See the classification block inside Walk for what verified means here. }
  VerifiedName: TDictionary<string, Boolean>;

  { True when ASymbolId names a method -- i.e. its parent is a class, interface
    or record rather than a unit. Only for such a target is a MISSING receiver
    evidence of anything; for a free routine an unqualified call is ordinary
    Delphi. Returns False for an unknown id, which keeps an unresolvable target
    on the permissive side. }
  function TargetIsMethodOf(ASymbolId: Int64): Boolean;
  var
    S, P: TSymbol;
  begin
    Result:= False;
    if ASymbolId <= 0 then Exit;
    var Key: string:= CbKey(AStore, 'm', IntToStr(ASymbolId)); // 152b O6
    if GCbFlags.TryGetValue(Key, Result) then Exit;
    S:= MemoSymbolById(AStore, ASymbolId);
    if (S.Id > 0) and (S.ParentId > 0) then
    begin
      P:= MemoSymbolById(AStore, S.ParentId);
      Result:= P.Kind in [skClass, skInterface, skRecord];
    end;
    GCbFlags.Add(Key, Result);
  end;

  // Finds every caller of (ASymbolId as a resolved call_edges target) UNION
  // (AQName's last segment as a NAME match with no call_edges row) -- the
  // SAME two-bucket union DRagLint.Doc.Facts' 'Called from:' gather uses,
  // required here for the identical reason (see this unit's banner
  // "IMPLEMENTATION NOTE"): TCallResolver never resolves a bare call from a
  // method to a DIFFERENT unit's routine, so the DUnitX test->target edge
  // only ever shows up in the unresolved/name-based bucket. Recurses one
  // hop per call, up to ADepth, expanding EVERY newly-discovered caller
  // exactly once (Visited, shared across the whole walk) and stopping once
  // COVERED_BY_MAXWALK distinct callers have been expanded (a render-time
  // safety net against a pathologically hot symbol).
  procedure Walk(ASymbolId: Int64; const AQName: string; ADepth: Integer; AVerified: Boolean);
  var
    RC       : TResolvedCaller;
    Combined : TArray<TResolvedCaller>;
    HopSeen  : TDictionary<Int64, Boolean>; // dedupes a caller seen in BOTH buckets at THIS hop
    NResolved: Integer                    ; // how many of Combined came from the RESOLVED bucket
  begin
    if ADepth <= 0 then Exit;
    Combined:= nil;
    NResolved:= 0;
    if ASymbolId > 0 then
    begin
      Combined:= Combined + MemoResolvedCallers(AStore, ASymbolId);
      NResolved:= Length(Combined);
    end;
    // v(ADP3 T3i, register E1): takes FindUnresolvedNameCallers' DEFAULT
    // (call sites only) DELIBERATELY -- this is a consumer of the
    // "is this call site resolved?" notion, and the default is the right answer
    // for it. It matters more here than for a rendered caller list: a phantom
    // name-match inside a *Test.pas file would make IsTestRoutine below assert
    // "Covered by: <that test>" for a symbol the test never calls.
    // v(ADP3 T3i review round 4): no consumer COUNT is stated here -- the count
    // moved between rounds and this comment would have been the copy left
    // asserting the old one. The parameter's contract, including the list of
    // callers that pass it explicitly, is on the ISymbolStore declaration in
    // DRagLint.Core.Interfaces. ComputeCoveredBy's own early-out at the tail
    // below restricts it to routine kinds, so the non-routine exemption
    // DRagLint.Doc.Facts needs cannot arise here at all.
    if AQName <> '' then
      Combined:= Combined + MemoNameCallers(AStore, LastSegment(AQName));
    if Length(Combined) = 0 then Exit;

    { IS THIS HOP'S TARGET A METHOD? Only then can a missing receiver be evidence
      of anything. Computed once per hop rather than per caller. }
    var TargetIsMethod: Boolean:= TargetIsMethodOf(ASymbolId);

    HopSeen:= TDictionary<Int64, Boolean>.Create;
    try
      var Idx: Integer:= -1;
      for RC in Combined do
      begin
        Inc(Idx);
        if RC.EnclosingSymbolId <= 0 then Continue; // no enclosing routine -- nothing to attribute the call to
        if HopSeen.ContainsKey(RC.EnclosingSymbolId) then Continue;
        HopSeen.Add(RC.EnclosingSymbolId, True);
        if Visited.ContainsKey(RC.EnclosingSymbolId) then Continue; // already expanded (earlier hop, or another branch) -- cycle guard
        if Visited.Count >= COVERED_BY_MAXWALK then Exit; // hard walk-size cap reached
        Visited.Add(RC.EnclosingSymbolId, True);

        { WHEN IS THIS EDGE PROOF, AND WHEN IS IT ONLY A NAME MATCH?

          * RESOLVED bucket (the first NResolved entries): a call_edges row IS
            the resolver's proof that this call reaches THIS symbol. Verified.
          * NAME bucket, target is a FREE ROUTINE: an unqualified call to a
            routine in scope has no receiver and needs none. Verified. Treating
            these as suspect is what turned a real handful of untypable
            receivers into a reported "3,882".
          * NAME bucket, target is a METHOD, receiver recorded: the receiver
            names something, so the match is anchored. Verified. (Typing that
            receiver to the owner is a further tightening, deliberately NOT done
            here -- the ruling was to MARK, not to drop, and a name that types to
            an interface is a genuinely undecidable case, not a bad match.)
          * NAME bucket, target is a METHOD, receiver EMPTY: nothing ties the
            call to this method rather than a same-named one in another class.
            This is the reported defect -- one such site attributed a DPP test to
            all eight TransferFile symbols within three hops.
          * NAME bucket, target is a METHOD, receiver REF_RECEIVER_TOO_LONG (1.61):
            a receiver is there but its text was not kept, so it anchors nothing.
            Unverified, like an empty one.

          Verification does not survive a weak hop: a test reached THROUGH an
          unproven edge is no better established than that edge. }
        var EdgeVerified: Boolean:=
          (Idx < NResolved) or (not TargetIsMethod)
          or ((Trim(RC.ReceiverText) <> '') and (RC.ReceiverText <> REF_RECEIVER_TOO_LONG));
        var PathVerified: Boolean:= AVerified and EdgeVerified;

        if MemoIsTestRoutine(AStore, RC.EnclosingSymbolId, RC.Location) then
        begin
          Names.Add(RC.EnclosingQName);
          { A test reachable by ANY verified path is verified, however many
            unverified paths also reach it. Recording the best evidence, not the
            last seen. }
          var Was: Boolean;
          if not VerifiedName.TryGetValue(LowerCase(RC.EnclosingQName), Was) then Was:= False;
          VerifiedName.AddOrSetValue(LowerCase(RC.EnclosingQName), Was or PathVerified);
        end;
        Walk(RC.EnclosingSymbolId, RC.EnclosingQName, ADepth - 1, PathVerified);
      end;
    finally
      HopSeen.Free;
    end;
  end;

begin
  Result:= '';
  if ASym.Id <= 0 then Exit;
  // Only routine-like symbols can be "covered by tests" -- a type/field/
  // const/unit can never be a call target, so FindResolvedCallers et al.
  // would trivially return nothing for them anyway; this early-out just
  // skips the (otherwise harmless but wasted) walk for `document --project`'s
  // many non-routine symbols.
  //
  // v(ADP3 T3k, Group 2c item 1): this used to be a LITERAL COPY of the same
  // five kinds -- the one real remaining duplicate after T3i's single-source
  // sweep, left open there because collapsing it needed a code change. It now
  // reads DRagLint.Core.Model.CanBeCallTarget, the single declaration the doc
  // facts gate reads too. See that function's header; do not restate the set.
  if not CanBeCallTarget(ASym.Kind) then Exit;

  // SECOND EARLY-OUT, AND THE ONE THAT MATTERS AT SCALE: if the index holds no
  // test markers at all, IsTestRoutine cannot return True for any caller, so the
  // whole reverse walk below is provably incapable of adding a name. Measured on
  // YADF (188 decls, no tests): the walk was 8.76 s of a 15.55 s facts rebuild --
  // 56% of it -- to produce '' every single time. COVERED_BY_MAXWALK is 200 and
  // the walk fires up to two caller queries per expanded node, so the cost is
  // ~decls x nodes x queries; this collapses it to ONE query per run.
  //
  // It is a gate on the WALK, not on the fact: an index that does contain tests
  // takes exactly the path it always took, so no "Covered by:" line can change.
  // Cheap to call per declaration -- the store caches its own answer.
  if not AStore.HasTestRoutineMarkers then Exit;

  Names  := TStringList.Create;
  Visited:= TDictionary<Int64, Boolean>.Create;
  VerifiedName:= TDictionary<string, Boolean>.Create;
  try
    Names.Sorted      := True;      // DETERMINISTIC order regardless of walk/encounter order
    Names.Duplicates  := dupIgnore; // the SAME test can be reached via >1 reverse path/hop
    Names.CaseSensitive:= False;
    Visited.Add(ASym.Id, True); // seed with the root itself -- a (mutually) recursive target must never be re-attributed as its own "covered by" caller
    Walk(ASym.Id, ASym.QualifiedName, COVERED_BY_DEPTH, True);

    if Names.Count = 0 then Exit;

    // JoinCappedDisplay (above, this unit) applies the SAME cap+'(+N more)'
    // convention ReadsFields/WritesFields already use -- reused rather than
    // re-implemented. It wants a TList<string>; Names is a sorted/deduped
    // TStringList, so its (already-ordered) contents are copied across.
    var Capped: TList<string>:= TList<string>.Create;
    try
      { MARK WHAT COULD NOT BE VERIFIED, RATHER THAN DROPPING IT OR ASSERTING IT
        (owner ruling 2026-09-03).

        Dropping was the recommendation and was not taken: an unverified fact is
        still a lead, and the owner wants the underlying question -- how an
        interface-dispatched call should be attributed at all -- brainstormed
        rather than pre-empted by a filter. Asserting it is what produced the
        report: `uMahrRoutines.pas:219` carried a `Covered by:` naming a DPP test
        that never touches it.

        The suffix rides on the ENTRY, so the ', '-joined + capped contract every
        other fact uses is unchanged, and each name carries its own confidence
        even after '(+N more)' truncates the list. }
      var Was: Boolean;
      for var N: string in Names.ToStringArray do
        if VerifiedName.TryGetValue(LowerCase(N), Was) and Was then Capped.Add(N)
        else Capped.Add(N + ' (unverified)');
      Result:= JoinCappedDisplay(Capped, COVERED_BY_CAP);
    finally
      Capped.Free;
    end;
  finally
    VerifiedName.Free;
    Visited.Free;
    Names.Free;
  end;
end;

initialization
  GCbCallers:= TDictionary<string, TArray<TResolvedCaller>>.Create; // 152b O6
  GCbFlags  := TDictionary<string, Boolean>.Create;
  GCbTestCase:= TDictionary<string, Boolean>.Create; // 152b O6F
  GCbSymbols := TDictionary<string, TSymbol>.Create; // 152b O6F

finalization
  WriteFactsProfile;
  GCbCallers.Free;
  GCbFlags.Free;
  GCbTestCase.Free;
  GCbSymbols.Free;

end.
