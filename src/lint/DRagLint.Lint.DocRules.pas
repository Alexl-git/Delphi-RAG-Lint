unit DRagLint.Lint.DocRules;

{ Report-only lint rules over the DocInsight doc-comment layer (ADF milestone).
  Both rules read the whole symbol/doc graph via ISymbolStore rather than a
  single file's AST -- the store-backed complement to the per-file `lint`
  command, run only where a store is open (`lint-all` / `lint-project`).

  missing-doc (Task 7, ships ON by default) flags a public/published
  declaration with NO doc-comment at all. doc-drift (Task 8, also ON by default)
  owns the complementary "your doc is stale" case -- a declaration that already
  HAS a doc-comment (including a drag-lint managed TODO stub) is "documented" for
  missing-doc's purposes and is never double-reported here; doc-drift instead
  diffs that existing doc against the live signature/body facts.

  doc-drift is ALSO --fix-capable, but only for its mechanically-safe subset
  (the findings TDocDrift.Analyze marks Fixable: ddFactsBlockStale EXCEPT where
  the repair would delete facts this index cannot vouch for -- a closure project
  index can never hold a test caller, and deleting on that basis destroys true
  information; see TSharedFacts.RegenerationDropsUnvouchable -- and
  ddValueButNoReturns ONLY on the instances a fix can actually satisfy --
  v(ADP3 T3d) made that flag per-finding rather than per-kind, so a function
  with no minable return case now reports ddValueButNoReturns as report-only;
  see DRagLint.Doc.Drift's own call-site comment for D2/D3). The FIXABLE
  subset is read from the flag, never inferred from the kind.
  The fix is produced by TDocumenter.BuildFor, whose merge
  refreshes the managed facts block AND adds a missing <returns> stub (when a
  mined return case exists) while PRESERVING all hand-written prose (a renamed
  <param> is kept + flagged, never deleted). Report-only signals (renamed/
  removed param, spurious <returns>, never-raised <exception>, ...) emit NO
  edit -- a human decides. v(ADP3 T3): ddParamMissing moved from Fixable to
  report-only here too -- MergeComment's omit-when-empty rule forbids ever
  adding a marker-only <param> stub (no harvester for param descriptions
  exists), so the old "adds missing <param> stub" fix action for this signal
  no longer exists; see DRagLint.Doc.Drift's own MakeFinding call site
  comment for the full rationale. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Doc.Facts        { TDocFactsRenderOptions -- the shared render contract }
  , DRagLint.Refactor.TextEdit
  ;

const
  /// <summary>Rule id for engine-written doc text (a managed facts block, a
  /// marked &lt;summary&gt;) that a fresh render would write differently.</summary>
  /// <remarks>Split out of doc-drift in 1.61: doc-drift now means a
  /// human-written doc disagrees with the code; this id means "re-run --fix /
  /// document --apply". Severity info, ON by default, fixable.</remarks>
  DOC_ENGINE_REFRESH_RULE = 'doc-engine-refresh';

type
  /// <summary>What part of an index the documentation rules ask a comment for; missing-doc and doc-coverage share it.</summary>
  /// <remarks>Holds what it read of the forms and attributes, so one instance serves one pass over one index. Not thread-safe.</remarks>
  TDocSurface = class
  strict private
    FStore: ISymbolStore;
    FHandlers: TDictionary<string, Boolean>;
    FAttributesRead: TDictionary<Int64, Boolean>;
    FTestMethods: TDictionary<Int64, Boolean>;
    FLines: TStringList;  { of FLinesPath: the declarations come file by file }
    FLinesPath: string;
    function LinesOf(const APath: string): TStringList;
    function RoutineNeedsDoc(const ASymbol: TSymbol): Boolean;
  public
    /// <summary>Starts a pass; reads nothing yet.</summary>
    /// <param name="AStore">The project index; must not be nil.</param>
    constructor Create(const AStore: ISymbolStore);
    /// <summary>Frees what was read.</summary>
    destructor Destroy; override;
    /// <summary>Whether a public declaration needs a doc comment.</summary>
    /// <param name="ASymbol">A declaration of the index that is public by its visibility.</param>
    /// <returns>False for a kind nobody documents, the implementation section, an accessor of a property, an override, a
    /// test method and an event handler of a form.</returns>
    function NeedsDoc(const ASymbol: TSymbol): Boolean;
    /// <summary>Whether a declaration belongs to the public surface, whether or not it needs a comment.</summary>
    /// <param name="ASymbol">Any declaration of the index.</param>
    /// <returns>True for a documentable kind of the interface section that is neither private nor protected.</returns>
    class function IsPublicDeclaration(const ASymbol: TSymbol): Boolean; static;
  end;

  /// <summary>What doc-drift found on some of the declarations.</summary>
  TDocDriftPart = record
    /// <summary>The findings, in the order of the declarations.</summary>
    Findings: TArray<TLintFinding>;
    /// <summary>Changed files whose facts were not used, each once.</summary>
    StaleFiles: TArray<string>;
    /// <summary>Declarations that were not graded because of them.</summary>
    StaleDecls: Integer;
  end;

  /// <summary>Doc-comment-aware lint rules (missing-doc + doc-drift).</summary>
  /// <remarks>
  /// Stateless; reads the supplied open store. Never raises.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.DoLintProject (DRagLint.CLI.pas), DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
  /// <para>Used in units: DRagLint.CLI</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocLintRules = class
  public
    /// <summary>Flags every public/published declaration in AStore that has
    /// no doc-comment of any kind.</summary>
    /// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64 = 0</param>
    /// <returns>'missing-doc' findings, one per undocumented public/published
    /// declaration; empty if none.</returns>
    /// <remarks>
    /// Backed by ISymbolStore.FindUndocumented(kind, PublicOnly:=True),
    /// which already excludes private/protected members (public-surface-only,
    /// per the CDD scope rule) AND excludes any declaration that has a
    /// symbol_docs row -- including a drag-lint managed "TODO: describe." stub,
    /// which counts as "documented" here (doc-drift owns stale-stub reporting,
    /// so the two rules never double-report the same declaration). Restricted
    /// to the kinds CDD requires doc-comments on: types (class/interface/
    /// record/enum), routines (procedure/function/method/constructor/
    /// destructor), and properties. A symbol declared in the IMPLEMENTATION
    /// section (unit-level helper routines and types no other unit can use)
    /// is not public surface and is skipped. Also skipped: accessors of a property,
    /// overrides, an EMPTY .dfm-bound handler, and (1.69 FPORM-B, owner ruling
    /// 2026-12-14) every event handler of a PUBLISHED section -- explicit `published`,
    /// or the unlabelled first section of a component class -- whose first parameter
    /// is `Sender: TObject` or that the .dfm binds, with or without code. Its note
    /// belongs in the optional handler-notes block (DRagLint.Query.HandlerNotes).
    /// A public / protected handler-shaped method still fires. Never raises.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.DoLintProject (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindUndocumented, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Lint.DocRules.DeclIsOverride, DRagLint.Lint.DocRules.DfmBoundHandlers, DRagLint.Lint.DocRules.IsAccessorOfDocumentedProperty, DRagLint.Lint.DocRules.IsAccessorOfUndocumentedProperty, DRagLint.Lint.DocRules.IsDocumentableKind, DRagLint.Lint.DocRules.IsPublishedEventHandler, DRagLint.Lint.DocRules.IsRoutineKind (+10 more)</para>
    /// <para>Returns: nil; Findings.ToArray</para>
    /// <para>Pure</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 53 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindUndocumented"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Lint.DocRules.DeclIsOverride"/>
    /// <seealso cref="DRagLint.Lint.DocRules.DfmBoundHandlers"/>
    /// <seealso cref="DRagLint.Lint.DocRules.IsAccessorOfDocumentedProperty"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RunMissingDoc(const AStore: ISymbolStore; AFileId: Int64 = 0): TArray<TLintFinding>;  // dl:ok compiler-magic-comments@6c48 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

    /// <summary>Reports deterministic doc-vs-code drift for every DOCUMENTED
    /// public/published declaration in AStore -- one finding per TDocDrift
    /// signal: 'doc-drift' for human-written text that disagrees with the code
    /// (missing param, spurious/absent &lt;returns&gt;, never-raised
    /// &lt;exception&gt;, ...); 'doc-engine-refresh' (info) for a stale managed
    /// facts block or marked &lt;summary&gt;; the two doc-param-* ids for the
    /// param cases.</summary>
    /// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
    /// <param name="AOpts">The render options the DOCUMENTER used. Anything the
    /// checker does not share with it is measured as drift -- see
    /// TDocFactsRenderOptions.</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64 = 0</param>
    /// <returns>'doc-drift' findings, in stable per-symbol/per-signal order; empty
    /// if every documented decl is structurally current.</returns>
    /// <remarks>
    /// Store-backed (needs the symbol/doc graph + Raises facts), so it
    /// runs only on the store-backed lint-all/lint-project path -- never the bare
    /// per-file `lint`. Each finding's Message is the signal's Detail; its severity
    /// is 'warning'. The fixable subset is applied via FixEditsForDocDrift, NOT by
    /// re-parsing the message: a finding is merely a report here. Never raises;
    /// per-symbol failures are swallowed so one bad decl cannot abort the sweep.
    /// 152b DOCU2: a decl whose facts were read from ANOTHER file changed since
    /// indexing (a callee rewritten, index not refreshed) gets no ddExceptionNotRaised
    /// or ddFactsBlockStale finding -- the callee's indexed line range no longer
    /// matches its text -- and one stderr note names the files and the reindex.
    /// Its other kinds are still reported.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.DoLintProject (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Document.ExistingDocFileReads, DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol, DRagLint.Doc.Drift.TDocDrift.Analyze/4, DRagLint.Doc.Drift.TDocDrift.FactsBuildTicks, DRagLint.Doc.Facts.DocFactsBuildProfile, DRagLint.Doc.Facts.ResetSourceFilesRead, DRagLint.Lint.DocRules.DocumentedPublicDecls, DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift.SkipCalleeFacts (+11 more)</para>
    /// <para>Returns: nil; Findings.ToArray</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 207 lines (full implementation)</para>
    /// <para>Catches: Exception (empty)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Document.ExistingDocFileReads"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.Analyze"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.FactsBuildTicks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RunDocDrift(const AStore: ISymbolStore;
      const AOpts: TDocFactsRenderOptions; AFileId: Int64 = 0): TArray<TLintFinding>;

    /// <summary>RunDocDrift for some of the declarations (2.9 lint-all --jobs): the parts one after the other are what RunDocDrift
    /// reports for all.</summary>
    /// <param name="AStore">An open store.</param>
    /// <param name="AOpts">As for RunDocDrift.</param>
    /// <param name="ADecls">Neighbours in DocumentedPublicDecls of the store.</param>
    /// <returns>Their findings, and what NoteNotGraded needs.</returns>
    /// <remarks>Between TDocDrift.BeginRunMemo and EndRunMemo. A failure of one declaration is swallowed.</remarks>
    class function DocDriftPart(const AStore: ISymbolStore; const AOpts: TDocFactsRenderOptions; const ADecls: TArray<TSymbol>): TDocDriftPart; static;

    /// <summary>Writes the stderr note about declarations whose facts come from files changed since indexing.</summary>
    /// <param name="ADecls">How many; 0 writes nothing.</param>
    /// <param name="AFiles">The changed files, each once.</param>
    class procedure NoteNotGraded(ADecls: Integer; const AFiles: TArray<string>); static;
    /// <summary>Builds the MergeComment-based text edits that repair the
    /// mechanically-safe subset of doc-drift on AStore's documented public decls.
    /// For each such decl that carries at least one FIXABLE drift signal, delegates
    /// to TDocumenter.BuildFor to regenerate the managed facts block and add a
    /// missing &lt;returns&gt; stub when one is minable -- ONCE per declaration, no
    /// matter how many fixable signals it has. v(ADP3 T3): ddParamMissing is no
    /// longer one of the FIXABLE signals (see DRagLint.Doc.Drift), so a decl whose
    /// ONLY drift is a missing &lt;param&gt; now contributes no edit here at
    /// all -- report-only, same as a renamed/removed param.</summary>
    /// <param name="AStore">An open, migrated symbol store; nil yields no edits.</param>
    /// <param name="ATargeted">The findings this repair was asked for. Only decls
    /// carrying a reported doc-drift-family finding here are repaired; an empty
    /// array yields no edits. See the remarks -- this parameter is the whole
    /// point of the 2026-08-13 fix and must not be defaulted away.</param>
    /// <param name="AOpts">MUST be the options the checker just graded under, or
    /// the repairer regenerates a block the checker calls stale again.</param>
    /// <param name="AOnlyRules">The rule ids the run was narrowed to (--rule
    /// or --fix-rule); empty = a blanket run, nothing is held back. When set, a decl is
    /// repaired only if EVERY fixable drift signal it carries belongs to one of these
    /// rules: the repair regenerates the whole comment (facts block AND stubs), so a
    /// decl that also carries another rule's fixable drift would receive that rule's
    /// edit too -- it is left alone instead (LINTFIX22).</param>
    /// <param name="ASkippedForRule">Out: one "Decl (rule, rule)" entry per decl left
    /// alone for that reason, naming the other rules; empty on a blanket run.</param>
    /// <returns>The repair edits (a delete+insert pair per repaired doc span);
    /// empty when nothing fixable drifted.</returns>
    /// <remarks>
    /// LINTFIX22: the rule a drift kind reports under is DocDriftRuleId, the same
    /// mapping RunDocDrift uses; AOnlyRules is compared against it.
    /// 152b DOCU2: a decl whose facts were read from another file changed since
    /// indexing gets NO edit -- regenerating its block would write facts mined
    /// from text the index no longer describes (see RunDocDrift).
    /// SCOPED TO ATargeted, and that is load-bearing. This used to take the store
    /// alone and walk every documented public decl in the database, which made
    /// `lint-all --project X --fix` plan repairs into files X does not own: on
    /// YADF it emitted 22 edits into C:\Projects\DelphiAST, a vendored root the
    /// SAME command had just reported as skipped, and wrote .bak files into that
    /// third-party repo. It is the identical defect `document --project` was
    /// fixed for on 2026-08-12 (see
    /// docs\INBOX-document-project-ignores-ownroots-and-writes-into-third-party.md),
    /// reached by the other entry point. Scoping to the findings inherits the
    /// ownership and --project filters for free, because those already narrowed
    /// the finding set before it got here.
    /// It also ends a skip that could never clear: those DelphiAST rows are
    /// ghosts the indexer neither re-parses nor evicts, so their line numbers
    /// were frozen ~150 lines stale and AnchorIsValid refused every edit, forever
    /// (the eviction defect itself is
    /// docs\INBOX-ignored-files-already-indexed-are-never-evicted.md).
    /// The match is (file, short name) and it fails CLOSED -- a decl whose
    /// finding cannot be matched is left alone. Dropping a repair costs a re-run;
    /// writing outside the project corrupts someone else's source tree.
    /// NEVER rewrites hand-written prose: BuildFor's MergeComment preserves
    /// Summary/Remarks prose and hand-typed param descriptions, adds managed
    /// param/returns stubs, and merely FLAGS a hand-typed param no longer in the
    /// signature (keeps its prose + appends a "param no longer exists" comment).
    /// Report-only signals contribute no edit. Idempotent: on an already-repaired
    /// doc BuildFor returns daUnchanged (no edits), so a second --fix is a no-op.
    /// Never raises; per-symbol failures are swallowed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Document.TDocumenter.BuildForSymbol, DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol, DRagLint.Doc.Drift.TDocDrift.Analyze/4, DRagLint.Doc.Facts.ResetSourceFilesRead, DRagLint.Lint.DocRules.DocumentedPublicDecls, DRagLint.Lint.DocRules.IsDocDriftFamily, DRagLint.Lint.DocRules.StaleCalleeReads, DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift.ReportTrace, System.Generics.Collections.TDictionary.Add (+11 more)</para>
    /// <para>Returns: nil; Edits.ToArray</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 149 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildForSymbol"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol"/>
    /// <seealso cref="DRagLint.Doc.Drift.TDocDrift.Analyze"/>
    /// <seealso cref="DRagLint.Doc.Facts.ResetSourceFilesRead"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FixEditsForDocDrift(const AStore: ISymbolStore;
      const ATargeted: TArray<TLintFinding>;
      const AOpts: TDocFactsRenderOptions;
      const AOnlyRules: TArray<string>;
      out ASkippedForRule: TArray<string>): TArray<TTextEdit>;

    /// <summary>Builds the DocInsight comment insert edits for a set of TARGETED
    /// missing-doc findings -- the SINGLE-FIX "Fix it" on an undocumented public
    /// decl. For each finding, resolves the symbol by (file, start-line) and
    /// delegates to TDocumenter.BuildFor to generate the exact comment
    /// `document --qname` produces (summary/param/returns skeleton + managed facts
    /// block), then aggregates every finding's Edits.</summary>
    /// <param name="AStore">An open, migrated symbol store; nil yields no edits.</param>
    /// <param name="ATargeted">The already-narrowed missing-doc findings to fix
    /// (each carries FilePath + StartLine; a non-missing-doc finding is ignored).</param>
    /// <returns>The insert edits (one span per resolved decl); empty when nothing
    /// resolves.</returns>
    /// <remarks>
    /// SINGLE-FIX-ONLY: the caller (FinalizeAndOutput) invokes this only
    /// on a targeted single-fix (--fix-line/--fix-rule), NEVER the blanket batch --
    /// batch-documenting a whole project is `document --project`'s job. missing-doc
    /// findings carry no qname, so the symbol is re-resolved here via
    /// AStore.FindSymbolsByFile matched on StartLine AND on the decl's short name
    /// (TLintFinding.SymbolName, recorded by RunMissingDoc) -- line alone cannot
    /// distinguish two decls sharing a line, and cannot detect an anchor gone
    /// stale, either of which would document the WRONG declaration. A finding
    /// carrying no name resolves to nothing and contributes no edit.
    /// Idempotent: a decl that
    /// already has a doc yields daUnchanged (no edits) -- but such a decl no longer
    /// produces a missing-doc finding either. Never raises; per-finding failures are
    /// swallowed so one bad decl cannot abort the fix.
    /// <!-- drag-lint:auto BEGIN -->
    /// Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)
    /// Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Doc.Document.TDocumenter.BuildFor/2, LowerCase, SameText
    /// Returns: nil; Edits.ToArray
    /// Pure
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildFor"/>
    /// <seealso cref="DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift"/>
    /// <seealso cref="DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift"/>
    /// <seealso cref="DRagLint.Lint.DocRules.TDocLintRules.RunMissingDoc"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    { AMaxReturnCases / AMaxCallers must be the SAME caps the doc-drift checker
      will later grade this block with. They are passed rather than defaulted for
      the reason spelled out in FixEditsForDocDrift: a block generated under
      different caps is one the checker immediately calls stale, and no command
      can repair it because each side keeps regenerating its own version. That
      applies just as much to a block being CREATED here as to one being
      repaired. Defaults match TDocumenter.BuildFor's own. }
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="ATargeted"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <param name="AOpts">The options a CREATED block is written under. It must
    /// match what doc-drift will grade it by, or a block is stale the moment it
    /// is written. NOTE: this path deliberately keeps IncludeSeeAlso=False in the
    /// body below, which is a pre-existing divergence from the checker's default
    /// True and is NOT what this record changed -- see the call site.</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TTextEdit&gt; -- Observed: nil;
    /// Edits.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Doc.Document.TDocumenter.BuildForSymbol, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Catches: Exception (empty)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildForSymbol"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FixEditsForMissingDoc(const AStore: ISymbolStore; const ATargeted: TArray<TLintFinding>;
      const AOpts: TDocFactsRenderOptions): TArray<TTextEdit>;
  end;

/// <summary>The declarations doc-drift looks at, in its order.</summary>
/// <param name="AStore">An open store.</param>
/// <param name="AFileId">A file; 0 or less = the whole store.</param>
/// <returns>Public declarations with a doc comment.</returns>
function DocumentedPublicDecls(const AStore: ISymbolStore; AFileId: Int64 = 0): TArray<TSymbol>;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.Diagnostics, { TStopwatch -- DRAGLINT_PROFILE doc-drift attribution }
  System.Math,        { Min -- the stale-callee note }
  System.StrUtils,    { MatchText -- LINTFIX22 rule-narrowed repair }
  { DRagLint.Doc.Facts is in the INTERFACE uses -- TDocFactsRenderOptions appears
    in the signatures below, and it also supplies DocFactsBuildProfile here. }
  System.IOUtils,
  DRagLint.Doc.Drift, DRagLint.Doc.Document,
  DRagLint.Index.Freshness, { ChangedFilePaths -- see StaleCalleeReads }
  DRagLint.V152.DOCPOL.Support; { MethodImplHasCode -- v1.52 B2 bound-handler policy }

const
  { 1.69 FPORM-B: ancestor names that make a class a TComponent descendant for
    IsPublishedEventHandler (a project index usually holds them as unresolved
    name-only leaves, so the check is by name). }
  COMPONENT_ANCESTORS: array[0..11] of string = (
    'TComponent', 'TControl', 'TWinControl', 'TCustomControl', 'TGraphicControl',
    'TScrollingWinControl', 'TCustomForm', 'TForm', 'TCustomFrame', 'TFrame',
    'TDataModule', 'TCustomDataModule'
  );
  { ... and these name endings cover third-party and project bases (TdxRibbonForm,
    TfrmBase, TBaseFrame, TMyDataModule) whose own chain the index cannot climb. }
  COMPONENT_NAME_ENDINGS: array[0..2] of string = ('Form', 'Frame', 'DataModule');

{ Kinds CDD/DocInsight applies to: public/published types + routines +
  properties. Excludes containers (unit/program/package), fields (CDD scopes
  doc-comments to the public API surface -- a field is usually documented via
  its owning property or class remarks), locals/params, and the SQL/DFM/init
  markers that FindUndocumented would otherwise also return under kind=''. }
const
  DOCUMENTABLE_KINDS: array[0..10] of TSymbolKind = (
    skClass, skInterface, skRecord, skEnum,
    skProcedure, skFunction, skMethod, skConstructor, skDestructor,
    skProperty, skTypeAlias
  );

function IsDocumentableKind(AKind: TSymbolKind): Boolean;
var
  K: TSymbolKind;
begin
  Result:= False;
  for K in DOCUMENTABLE_KINDS do
    if K = AKind then Exit(True);
end;

{ doc-drift's scope: a symbol declared in the INTERFACE section, whatever its
  visibility -- the same population the batch writer documents. Until v1.20.1
  this also required modifiers carrying neither 'private' nor 'protected',
  mirroring missing-doc's public-only SQL; see the v1.20.1 note below.

  THE SECTION HALF IS NOT DECORATION -- without it this predicate answered "yes"
  for every unit-level routine in the IMPLEMENTATION section, because such a
  routine has EMPTY modifiers and "empty" trivially contains neither 'private'
  nor 'protected'. Measured on this repo: 118 documented routines live in the
  implementation section, and doc-drift was grading every one of them.

  That is unfixable-by-construction, which is the real tell. `document` writes
  only to the public surface, so the findings it produced could never be
  satisfied by running the documenter -- the checker was reporting drift against
  declarations the writer will not touch. It is the same checker/writer split as
  the <seealso> defect (see TDocDrift.Analyze's AIncludeSeeAlso), reached from a
  different direction: there the two disagreed about OPTIONS, here about SCOPE.

  Interface-side is also where the doc BELONGS -- the codebase already prefers it
  ("a comment there is unambiguously about the declaration", DRagLint.Doc.Facts),
  so a doc-comment on an implementation-only routine is outside CDD's stated
  scope of "public/published types, methods and interfaces" and is optional by
  that rule. Optional prose is not drift.

  v1.20.1 -- THE VISIBILITY HALF IS GONE, for the same reason the section half
  was added: the checker must grade exactly what the WRITER writes. The batch
  writer (DRagLint.Doc.Batch, `document --unit/--project`, document-all) tests
  the SECTION only, so it writes managed facts blocks on private and protected
  members of interface-section classes too -- 194 of them on drag-lint's own
  self-index. This predicate then dropped those members, so their blocks went
  stale with nothing to report it: TConvRulesForm.RefreshUnitList kept a Calls:
  line naming a deleted routine through a whole review
  (INBOX-2026-09-28-converter-to-engine-doc-drift-misses-deleted-nested-callee).
  missing-doc keeps its own public-only SQL (FindUndocumented); this predicate
  scopes only the drift checker and its fixer. Guard:
  tests\autodoc\DLTester DLT.Doc1.DriftPrivateMember. }
function IsDocWriterSurface(const ASym: TSymbol): Boolean;
begin
  Result:= SameText(Trim(ASym.Section), 'interface');
end;

{ v1.51.1 R2: missing-doc is for API a reader must be told about. Three shapes
  are plumbing whose contract is stated elsewhere, and are skipped:
  (1) the getter/setter of a DOCUMENTED property of the same class (the doc sits
      on the property; found by the Get<X>/Set<X> naming convention);
  (2) an `override` (the base declaration owns the contract);
  (3) a method the .dfm binds to an event AND whose body is empty (v1.52 B2: a bound
      handler WITH code is real code and needs a doc comment -- this REVERSES the
      1.51.1 R2c skip for the non-empty case; an empty handler is still skipped).
  (4) 1.69 FPORM-B (owner ruling 2026-12-14, row FP151-2, REVERSES (3)'s "with code
      fires" for the published case): an event handler in a PUBLISHED section, with
      or without code -- see IsPublishedEventHandler. A handler's 1-2 line note lives
      in the optional handler-notes block instead (DRagLint.Query.HandlerNotes).
  Guard: tests\autodoc\run_v1511_DOCLINT_missingdoc.ps1; DLTester area v169fpormb. }
function IsRoutineKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
end;

{ The property a Get<X> / Set<X> of the same class serves; Id = 0 when there is none. 2.11: the property of GetBegin may be
  written &Begin (a reserved word), and its symbol keeps the &. }
function PropertyOfAccessor(const AStore: ISymbolStore; const ASym: TSymbol): TSymbol;
const
  PREFIX_LEN = 3; { 'Get' / 'Set' }
begin
  Result:= Default(TSymbol);
  if (ASym.ParentId <= 0) or (Length(ASym.Name) <= PREFIX_LEN) then Exit;
  if not (SameText(Copy(ASym.Name, 1, PREFIX_LEN), 'Get') or SameText(Copy(ASym.Name, 1, PREFIX_LEN), 'Set')) then Exit;
  for var Escape: string in ['', '&'] do
  begin
    Result:= AStore.FindChildSymbolByName(ASym.ParentId, Escape + Copy(ASym.Name, PREFIX_LEN + 1, MaxInt));
    if (Result.Id > 0) and (Result.Kind = skProperty) then Exit;
  end;
  Result:= Default(TSymbol);
end;

function IsAccessorOfDocumentedProperty(const AStore: ISymbolStore; const ASym: TSymbol): Boolean;
var
  Prop: TSymbol;
begin
  Prop  := PropertyOfAccessor(AStore, ASym);
  Result:= (Prop.Id > 0) and (AStore.GetSymbolDoc(Prop.Id).RawBlock <> '');
end;

/// <summary>FP-DOC (1.62): True when ASym is a Get/Set routine of a class
/// whose same-named property (Get/Set prefix dropped) is itself UNDOCUMENTED, so missing-doc reports the property.</summary>
/// <param name="AStore">Symbol store used to look up the property among the routine's siblings.</param>
/// <param name="ASym">The routine under test.</param>
/// <returns>True when a same-class skProperty with the remainder name exists and has no doc block.</returns>
/// <remarks>The accessor finding would only repeat the property's; documenting the
/// property silences both (IsAccessorOfDocumentedProperty). A Get<X> with no
/// property X, or whose property X is private/protected (so missing-doc never reports it), still fires.</remarks>
function IsAccessorOfUndocumentedProperty(const AStore: ISymbolStore; const ASym: TSymbol): Boolean;
var
  Prop: TSymbol;
begin
  Prop:= PropertyOfAccessor(AStore, ASym);
  { The property must itself be REPORTED: FindUndocumented(public only) hides a private/protected
    property, and skipping the accessor then would lose the only finding. }
  Result:= (Prop.Id > 0) and (AStore.GetSymbolDoc(Prop.Id).RawBlock = '')
    and (not LowerCase(Prop.Modifiers).Contains('private')) and (not LowerCase(Prop.Modifiers).Contains('protected'));
end;

{ ALines: the source file of the declaration; empty when it cannot be read, and then no override can be proven. }
function DeclIsOverride(const ALines: TStringList; ALine: Integer): Boolean;
const
  MAX_DECL_LINES = 6;
var
  Text : string     ;
  I    : Integer    ;
  Depth: Integer    ;
  C    : Char       ;
  Tail : string     ;
  Segs : TArray<string>;
  W    : string     ;
begin
  Result:= False;
  if ALine <= 0 then Exit;
  Text:= '';
  for I:= ALine - 1 to Min(ALines.Count - 1, ALine - 2 + MAX_DECL_LINES) do
    Text:= Text + ' ' + ALines[I];  // dl:ok concat-in-loop@64ed -- six short lines at most (MAX_DECL_LINES)
  Depth:= 0;
  Tail := '';
  for I:= 1 to Length(Text) do
  begin
    C:= Text[I];
    if C = '(' then Inc(Depth)
    else if C = ')' then Dec(Depth)
    else if (C = ';') and (Depth <= 0) then
    begin
      Tail:= Copy(Text, I, MaxInt);
      Break;
    end;
  end;
  { directives follow the first top-level ';': `; override;` }
  if Tail = '' then Exit;
  { Tail = ';' + the text after it. Walk the single-word segments (the directive
    list `; virtual; override;`) and stop at the first segment holding a space --
    that is the NEXT declaration, whose `override` is not this one's. }
  Segs:= Tail.Split([';']);
  for I:= 1 to High(Segs) do
  begin
    W:= Trim(Segs[I]);
    if W = '' then Break;
    if W.Contains(' ') then Break;
    if SameText(W, 'override') then Exit(True);
  end;
end;

function DfmBoundHandlers(const AStore: ISymbolStore): TDictionary<string, Boolean>;
var
  Fid : Int64          ;
  Lit : TStringLiteral ;
  Prop: string         ;
  P   : Integer        ;
  H   : string         ;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for Fid in AStore.GetAllFileIds do
  begin
    if not SameText(ExtractFileExt(AStore.GetFilePath(Fid)), '.dfm') then Continue;
    for Lit in AStore.GetLiteralsByKind(Fid, 'dfm-prop') do
    begin
      Prop:= Lit.OwnerName;
      P   := LastDelimiter('.', Prop);
      if P > 0 then Prop:= Copy(Prop, P + 1, MaxInt);
      if (Length(Prop) <= Length('On')) or not Prop.StartsWith('On') or not CharInSet(Prop[Length('On') + 1], ['A'..'Z']) then Continue;
      H:= Trim(Lit.Text);
      if (H <> '') and not SameText(H, 'nil') then Result.AddOrSetValue(LowerCase(AStore.GetFilePath(Fid)) + '|' + LowerCase(H), True);
    end;
  end;
end;

/// <summary>1.69 FPORM-B: True when a routine signature's FIRST parameter is the event
/// sender -- `Sender: TObject` or `ASender: TObject` (blanks and case ignored).</summary>
/// <param name="ASignature">TSymbol.Signature, e.g. '(Sender: TObject; var Key: Word)'.</param>
/// <returns>False for no parameter list or any other first parameter.</returns>
function FirstParamIsSender(const ASignature: string): Boolean;
var
  S   : string ;
  P   : Integer;
  Name: string ;
begin
  Result:= False;
  S:= Trim(ASignature);
  if (S = '') or (S[1] <> '(') then Exit;
  S:= Copy(S, 2, MaxInt);
  P:= S.IndexOfAny([';', ')']);
  if P >= 0 then S:= Copy(S, 1, P);
  P:= Pos(':', S);
  if P = 0 then Exit;
  Name  := Trim(Copy(S, 1, P - 1));
  Result:= (SameText(Name, 'Sender') or SameText(Name, 'ASender')) and SameText(Trim(Copy(S, P + 1, MaxInt)), 'TObject');
end;

/// <summary>1.69 FPORM-B: True when a class symbol is a TComponent descendant as far as
/// the index can tell: its unit has a sibling .dfm/.fmx, or an ancestor in its closure
/// is a known component root (COMPONENT_ANCESTORS) or ends in Form/Frame/DataModule.</summary>
/// <param name="AStore">The store that holds AClass.</param>
/// <param name="AClass">The class symbol.</param>
/// <returns>True when one of the three signs holds.</returns>
function ClassLooksLikeComponent(const AStore: ISymbolStore; const AClass: TSymbol): Boolean;
var
  Path: string       ;
  A   : TTypeAncestor;
  N   : string       ;
  K   : string       ;
begin
  Path:= AStore.GetFilePath(AClass.FileId);
  if (Path <> '') and (FileExists(ChangeFileExt(Path, '.dfm')) or FileExists(ChangeFileExt(Path, '.fmx'))) then Exit(True);
  for A in AStore.GetTransitiveAncestors(AClass.Id) do
  begin
    N:= A.Name;
    if LastDelimiter('.', N) > 0 then N:= Copy(N, LastDelimiter('.', N) + 1, MaxInt);
    for K in COMPONENT_ANCESTORS do
      if SameText(N, K) then Exit(True);
    for K in COMPONENT_NAME_ENDINGS do
      if N.EndsWith(K, True) then Exit(True);
  end;
  Result:= False;
end;

/// <summary>1.69 FPORM-B (owner ruling 2026-12-14, FP151-2): True when ASym is a form event
/// handler in a PUBLISHED section, which missing-doc no longer asks to document.</summary>
/// <param name="AStore">The store that holds ASym.</param>
/// <param name="ASym">An undocumented routine.</param>
/// <param name="ADfmBound">True when the sibling .dfm assigns ASym to an event.</param>
/// <returns>True when (a) ASym sits in an explicit `published` section, or in the
/// unlabelled first section (VisExplicit False) of a class ClassLooksLikeComponent
/// accepts -- under $M+ that section IS published -- and (b) the .dfm binds it or its
/// first parameter is `Sender: TObject`.</returns>
/// <remarks>An explicit `published` needs no ancestor check (it compiles only into an
/// RTTI class). public / protected / private handler-shaped methods still fire: they are
/// API or plumbing the reader is told about, not designer wiring.</remarks>
function IsPublishedEventHandler(const AStore: ISymbolStore; const ASym: TSymbol; ADfmBound: Boolean): Boolean;
var
  Vis: string;
begin
  Result:= False;
  if not (ADfmBound or FirstParamIsSender(ASym.Signature)) then Exit;
  Vis:= LowerCase(Trim(ASym.Modifiers));
  if Vis.StartsWith('published') then Exit(True);
  if ASym.VisExplicit or not Vis.StartsWith('public') or (ASym.ParentId <= 0) then Exit;
  Result:= ClassLooksLikeComponent(AStore, AStore.GetSymbolById(ASym.ParentId));
end;
/// <summary>FPFIX25-8: True when ASym carries a DUnitX fixture-method attribute ([Test], [TestCase], [Setup],
/// [TearDown], [SetupFixture], [TearDownFixture]; short or dotted spelling, with or without the Attribute suffix).</summary>
/// <param name="AStore">The store that holds ASym.</param>
/// <param name="ASym">An undocumented routine.</param>
/// <param name="ALoaded">Files whose attributes are already in ATestSyms; owned by the caller, one run.</param>
/// <param name="ATestSyms">Symbol ids carrying such an attribute, filled lazily per file; owned by the caller.</param>
/// <returns>True when the fixture method is named by the framework attribute, not called by a reader of the API.</returns>
/// <remarks>A DUnitX runner finds the method by RTTI and its name says what it tests, so a doc-comment there is noise.
/// A public undocumented method WITHOUT the attribute (a helper of the fixture, or any other class) still fires.</remarks>
function IsFixtureTestMethod(const AStore: ISymbolStore; const ASym: TSymbol;
  const ALoaded, ATestSyms: TDictionary<Int64, Boolean>): Boolean;
const
  TEST_ATTRS: array[0..5] of string = ('Test', 'TestCase', 'Setup', 'TearDown', 'SetupFixture', 'TearDownFixture');
begin
  if not AStore.HasAttributes then Exit(False);
  if not ALoaded.ContainsKey(ASym.FileId) then
  begin
    ALoaded.Add(ASym.FileId, True);
    for var Atr: TAttributeRow in AStore.GetAttributes(ASym.FileId) do
    begin
      var AName: string:= Copy(Atr.Name, LastDelimiter('.', Atr.Name) + 1, MaxInt);
      if AName.EndsWith('Attribute', True) then AName:= Copy(AName, 1, Length(AName) - Length('Attribute'));
      for var T: string in TEST_ATTRS do
        if SameText(AName, T) then ATestSyms.AddOrSetValue(Atr.SymbolId, True);
    end;
  end;
  Result:= ATestSyms.ContainsKey(ASym.Id);
end;

{ 2.10 R6: read once per file. Reading it once per routine was two thirds of a lint-all over units of 1 MB. }
function TDocSurface.LinesOf(const APath: string): TStringList;
begin
  Result:= FLines;
  if SameText(APath, FLinesPath) then Exit;
  FLinesPath:= APath;
  FLines.Clear;
  if not FileExists(APath) then Exit;
  try
    TSourceFile.LoadLines(FLines, APath);
  except  // dl:ok bare-except@9e41, try-except-swallowed@9e41 -- REVIEWED 2026-12-27: tolerant probe by contract; an unreadable file means no override can be proven, so the routine is not skipped (never an error)
    FLines.Clear;
  end;
end;

function TDocSurface.RoutineNeedsDoc(const ASymbol: TSymbol): Boolean;
begin
  if IsAccessorOfDocumentedProperty(FStore, ASymbol) or IsAccessorOfUndocumentedProperty(FStore, ASymbol) then Exit(False);
  var LPath: string:= FStore.GetFilePath(ASymbol.FileId);
  if DeclIsOverride(LinesOf(LPath), ASymbol.StartLine) then Exit(False);
  if IsFixtureTestMethod(FStore, ASymbol, FAttributesRead, FTestMethods) then Exit(False);
  if not Assigned(FHandlers) then FHandlers:= DfmBoundHandlers(FStore);
  var LBound: Boolean:= FHandlers.ContainsKey(LowerCase(ChangeFileExt(LPath, '.dfm')) + '|' + LowerCase(ASymbol.Name));
  Result:= not IsPublishedEventHandler(FStore, ASymbol, LBound) and
    not (LBound and not MethodImplHasCode(LPath, ASymbol.Name));
end;

constructor TDocSurface.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FAttributesRead:= TDictionary<Int64, Boolean>.Create;
  FTestMethods:= TDictionary<Int64, Boolean>.Create;
  FLines:= TStringList.Create;
end;

destructor TDocSurface.Destroy;
begin
  FLines.Free;
  FHandlers.Free;
  FTestMethods.Free;
  FAttributesRead.Free;
  inherited Destroy;
end;

function TDocSurface.NeedsDoc(const ASymbol: TSymbol): Boolean;
begin
  if not IsDocumentableKind(ASymbol.Kind) or SameText(Trim(ASymbol.Section), 'implementation') then Exit(False);
  Result:= if IsRoutineKind(ASymbol.Kind) then RoutineNeedsDoc(ASymbol) else True;
end;

class function TDocSurface.IsPublicDeclaration(const ASymbol: TSymbol): Boolean;
begin
  Result:= IsDocumentableKind(ASymbol.Kind) and not SameText(Trim(ASymbol.Section), 'implementation') and
    not ContainsText(ASymbol.Modifiers, 'private') and not ContainsText(ASymbol.Modifiers, 'protected');
end;

class function TDocLintRules.RunMissingDoc(const AStore: ISymbolStore; AFileId: Int64 = 0): TArray<TLintFinding>;
var
  Surface : TDocSurface        ;
  Findings: TList<TLintFinding>;
  Sym     : TSymbol            ;
  F       : TLintFinding        ;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Findings:= TList<TLintFinding>.Create;
  Surface := TDocSurface.Create(AStore);
  try
    { kind='' -> every kind; TDocSurface filters down to the documentable subset so we
      don't ask CDD questions of fields/locals/units/SQL-DDL symbols. }
    for Sym in AStore.FindUndocumented('', True) do
    begin
      { AFileId <= 0 means the whole store (lint-all); a positive id narrows to
        the one unit the per-file verb was asked about. }
      if (AFileId > 0) and (Sym.FileId <> AFileId) then Continue;
      if not Surface.NeedsDoc(Sym) then Continue;
      F:= Default(TLintFinding);
      F.RuleId  := 'missing-doc';
      F.Severity:= 'warning';
      F.Message := Format('Public declaration ''%s'' has no DocInsight doc-comment', [Sym.Name]);
      F.FilePath:= AStore.GetFilePath(Sym.FileId);
      F.StartLine:= Sym.StartLine;
      F.StartCol := Sym.StartCol;
      F.EndLine  := Sym.StartLine;
      F.EndCol   := Sym.StartCol + Length(Sym.Name);
      { Identity for FixEditsForMissingDoc's re-resolution -- (file, line) alone
        cannot tell two decls on one line apart, nor detect a stale anchor. }
      F.SymbolName:= Sym.Name;
      Findings.Add(F);
    end;
    Result:= Findings.ToArray;
  finally
    Surface.Free;
    Findings.Free;
  end;
end;

{ The documented documentable decls doc-drift operates on: every symbol the
  index has a doc for, narrowed to the interface section (IsDocWriterSurface --
  private and protected members included since v1.20.1; the name predates that)
  and the CDD-documentable kinds. Shared by RunDocDrift (report) and
  FixEditsForDocDrift (repair) so both iterate exactly the same population.
  v(2026-08-13): the repair path then NARROWS that population to the decls whose
  findings it was actually handed -- same population, filtered by what the caller
  reported, so it can no longer plan edits into files the caller excluded. See
  FixEditsForDocDrift's remarks.

  v(ADP3 T3d, register D4): "has a doc" is now "has a symbol_docs row" -- the
  exact complement of the FindUndocumented predicate missing-doc uses. It used
  to be "has a NON-NULL symbol_docs.summary", which silently excluded a doc
  made only of <remarks>/<param>/<returns>/<example>/<seealso>/<since>: such a
  decl was reported by NEITHER rule, and `lint-all --fix --apply` could not
  clean a stale facts block on it even though `document --apply` could, so the
  two routes diverged. See DRagLint.Storage.SQLite's FQListDocumentedSymbols. }
function DocumentedPublicDecls(const AStore: ISymbolStore; AFileId: Int64 = 0): TArray<TSymbol>;
var
  Acc: TList<TSymbol>;
  Sym: TSymbol       ;
begin
  Acc:= TList<TSymbol>.Create;
  try
    { AFileId <= 0 means the WHOLE store, which is what lint-all wants. A
      positive id narrows to one file so the per-file `lint` verb can ask the
      same question about the unit in front of the user without paying for the
      project. The filter is applied here, after the query, because the cost
      that matters is the PER-DECL work below (re-reading each doc comment off
      disk and re-analysing it), not the single indexed lookup. }
    for Sym in AStore.ListDocumentedSymbols(MaxInt) do
      if ((AFileId <= 0) or (Sym.FileId = AFileId))
         and IsDocumentableKind(Sym.Kind) and IsDocWriterSurface(Sym) then Acc.Add(Sym);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

const
  { 152b DOCU2: the drift kinds graded from facts mined out of OTHER files (a
    callee's raises, the rendered facts block) -- the ones a stale callee range
    makes wrong. See StaleCalleeReads. }
  CALLEE_FACT_KINDS: set of TDocDriftKind = [ddExceptionNotRaised, ddFactsBlockStale];
  STALE_NOTE_MAX_NAMED = 3; { files named in the stderr note; the count covers the rest }
  { 1.61 DOCDRIFT: the kinds reported as doc-engine-refresh -- engine-written
    text behind the index, not human text that disagrees with the code. }
  ENGINE_REFRESH_KINDS: set of TDocDriftKind = [ddFactsBlockStale, ddHarvestDrift];

{ LINTFIX22: the rule id a drift kind is reported under -- ONE mapping for RunDocDrift (the
  report) and FixEditsForDocDrift (which repairs only what a rule-narrowed run asked for). }
function DocDriftRuleId(AKind: TDocDriftKind): string;
begin
  if AKind = ddParamNoDescription then Result:= 'doc-param-no-description'
  else if AKind = ddParamRenamedOrRemoved then Result:= 'doc-param-not-in-signature'
  else if AKind in ENGINE_REFRESH_KINDS then Result:= DOC_ENGINE_REFRESH_RULE
  else Result:= 'doc-drift';
end;

{ 152b DOCU2: the files the last fact build read (Doc.Facts.SourceFilesRead,
  reset by the caller before TDocDrift.Analyze) that changed since AStore
  indexed them, AOwnFile excluded -- the lint twin of the CLI's
  StaleFactSources. A callee's raises are mined from its file AS IT IS NOW at
  its INDEXED line range; once that file was edited and not reindexed the range
  covers other text, and doc-drift graded the doc against the wrong routine.
  The documented file itself is left out: its staleness moves the decl too and
  is the freshness note's case, not this one. AChanged is
  ChangedFilePaths(AStore), filled on the first call that needs it
  (AChangedKnown), so a sweep pays one stamp scan at most. }
function StaleCalleeReads(const AStore: ISymbolStore; const AOwnFile: string;
  var AChanged: TArray<string>; var AChangedKnown: Boolean): TArray<string>;
begin
  Result:= nil;
  var Own: string:= ExpandFileName(AOwnFile);
  var Others: TArray<string>:= nil;
  for var R: string in SourceFilesRead do
    if not SameText(ExpandFileName(R), Own) then Others:= Others + [ExpandFileName(R)];
  if Length(Others) = 0 then Exit;
  if not AChangedKnown then
  begin
    AChanged     := ChangedFilePaths(AStore);
    AChangedKnown:= True;
  end;
  for var P: string in AChanged do
    for var R: string in Others do
      if SameText(ExpandFileName(P), R) then
      begin
        Result:= Result + [P];
        Break;
      end;
end;

{ DRAGLINT_PROFILE attribution of doc-drift -- it became the dominant lint-all phase (454.9 s of ORM3-Micronite2027's 732.3 s) once
  the project rules were fixed, and the phase profiler cannot see inside it. }
type
  TDocDriftProfile = record
    Decls, Existing, Analyze: Int64;
    DeclCount, DiffCount: Integer;
  end;

var
  GDocDriftProfile: TDocDriftProfile;

class function TDocLintRules.DocDriftPart(const AStore: ISymbolStore; const AOpts: TDocFactsRenderOptions; const ADecls: TArray<TSymbol>): TDocDriftPart;
var
  Findings: TList<TLintFinding> ;
  Sym     : TSymbol             ;
  Live    : TParsedDoc          ;
  ResSym  : TSymbol             ;
  Found   : Boolean             ;
  HasDoc  : Boolean             ;
  Drifts  : TArray<TDocDriftFinding>;
  D       : TDocDriftFinding    ;
  F       : TLintFinding         ;
  Prof    : Boolean             ;
  T0      : Int64               ;
  { 152b DOCU2: see StaleCalleeReads }
  Changed     : TArray<string>  ;
  ChangedKnown: Boolean         ;
  StaleFiles  : TArray<string>  ; { distinct stale callee files, for the note }
  StaleDecls  : Integer         ;

  function Tick: Int64;
  begin
    Result:= if Prof then TStopwatch.GetTimeStamp else 0;
  end;

  { True when ADrifts carries a callee-fact kind AND the facts were read from a
    stale callee file; records the files for the closing note. }
  function SkipCalleeFacts(const ADrifts: TArray<TDocDriftFinding>): Boolean;
  begin
    Result:= False;
    var Wanted: Boolean:= False;
    for var X: TDocDriftFinding in ADrifts do
      if X.Kind in CALLEE_FACT_KINDS then
      begin
        Wanted:= True;
        Break;
      end;
    if not Wanted then Exit;
    var Stale: TArray<string>:= StaleCalleeReads(AStore, AStore.GetFilePath(ResSym.FileId), Changed, ChangedKnown);
    if Length(Stale) = 0 then Exit;
    Result:= True;
    Inc(StaleDecls);
    for var P: string in Stale do
    begin
      var Known: Boolean:= False;
      for var Q: string in StaleFiles do
        if SameText(P, Q) then
        begin
          Known:= True;
          Break;
        end;
      if not Known then StaleFiles:= StaleFiles + [P];
    end;
  end;

begin
  Result:= Default(TDocDriftPart);
  Prof:= GetEnvironmentVariable('DRAGLINT_PROFILE') <> '';
  Changed     := nil;
  ChangedKnown:= False;
  StaleFiles  := nil;
  StaleDecls  := 0;
  Findings:= TList<TLintFinding>.Create;
  try
    for Sym in ADecls do
    begin
      Inc(GDocDriftProfile.DeclCount);
      try
        { Re-scan the on-disk doc (the live comment above the decl, not the
          indexed snapshot) so drift is diffed against the actual source. Skip
          decls whose live comment cannot be re-anchored -- there is nothing to
          diff there. }
        T0:= Tick;
        { By ROW, not by name: overloads share a qualified name, and a name
          lookup graded every overload against the FIRST one's doc. }
        Live:= TDocumenter.ExistingDocForSymbol(AStore, Sym, Found, HasDoc);
        ResSym:= Sym;
        Inc(GDocDriftProfile.Existing, Tick - T0);
        if (not Found) or (not HasDoc) then Continue;
        Inc(GDocDriftProfile.DiffCount);

        T0:= Tick;
        ResetSourceFilesRead; { 152b DOCU2: this decl's reads only -- see StaleCalleeReads }
        Drifts:= TDocDrift.Analyze(AStore, ResSym, Live, AOpts);
        Inc(GDocDriftProfile.Analyze, Tick - T0);
        var SkipFacts: Boolean:= SkipCalleeFacts(Drifts);
        for D in Drifts do
        begin
          if SkipFacts and (D.Kind in CALLEE_FACT_KINDS) then Continue;
          F:= Default(TLintFinding);
          { ddParamNoDescription is NOT doc-drift. doc-drift is a `warning` and
            means the doc and the code moved APART; an empty <param> body is not
            drift -- nothing moved, the description was never written. Folding it
            in would have made every freshly generated file look like it had
            regressed, and at warning severity. Its own id, at `hint`. User
            ruling 2026-08-07; pinned by
            tests\autodoc\run_doc_param_no_description.ps1. }
          if D.Kind = ddParamNoDescription then
          begin
            { USER RULING 2026-08-09: "If method has params and they are not
              documented it should be reported as WARNING." That raises this from
              the `hint` chosen on 2026-08-07.

              The two rulings are consistent once the division of labour is read
              the way the user stated it -- "Autodocument has to produce the param
              section ... Warnings and errors is what Linter produces." The
              DOCUMENTER still writes the tag for every signature parameter
              (structure must reflect the code, ruling D-3); the LINTER is what
              says the description is missing, and it says it at warning, not as
              a hint that is easy to leave forever.

              The rule id stays its own rather than folding into doc-drift: an
              empty body is not drift -- nothing moved apart, the description was
              never written -- and the id is already in the catalogue, in
              baselines, and in consumers' configs. }
            F.RuleId  := DocDriftRuleId(D.Kind);
            F.Severity:= 'warning';
          end
          else if D.Kind = ddParamRenamedOrRemoved then
          begin
            { USER RULING 2026-08-09, stated as three cases:
                - a routine HAS parameters and they are undocumented -> warning
                  (ddParamMissing, the doc-drift arm below -- unchanged);
                - a routine does NOT have a parameter yet one is DOCUMENTED
                  -> ERROR, which is this arm;
                - a routine has no parameters and nothing is reported -> correct,
                  report nothing (no finding is produced, so nothing to do).
              The middle case is stronger than drift and is deliberately not
              spelled `doc-drift`: doc-drift is registered at `warning`, and one
              rule id cannot carry two severities without the catalogue lying
              about it. Same reasoning that gave ddParamNoDescription its own id.

              It earns `error` on its own terms: the other two cases describe
              documentation that is INCOMPLETE, while this one describes
              documentation that is FALSE -- it names a parameter the caller
              cannot pass, so following it produces code that does not compile. }
            F.RuleId  := DocDriftRuleId(D.Kind);
            F.Severity:= 'error';
          end
          else if D.Kind in ENGINE_REFRESH_KINDS then
          begin
            { 1.61 DOCDRIFT (row 14, owner Q161-5 A): the engine's OWN text is
              behind the index -- a managed facts block or a marked <summary>
              that a fresh render would write differently. Nothing a human wrote
              disagrees with the code, so it is not doc-drift: 1.60 FP-NOISE
              sampled 10 ORM3 doc-drift findings and 0 came from a code change.
              One `--fix` (or `document --apply`) clears it, hence `info`. }
            F.RuleId  := DocDriftRuleId(D.Kind);
            F.Severity:= 'info';
          end
          else
          begin
            F.RuleId  := DocDriftRuleId(D.Kind);
            F.Severity:= 'warning';
          end;
          F.Message := D.Detail;
          F.FilePath:= AStore.GetFilePath(ResSym.FileId);
          F.StartLine:= D.Line;
          F.StartCol := ResSym.StartCol;
          F.EndLine  := D.Line;
          F.EndCol   := ResSym.StartCol + Length(ResSym.Name);
          F.SymbolName:= ResSym.Name;
          Findings.Add(F);
        end;
      except
        { A single malformed decl must not abort the whole sweep. }
      end;
    end;
    Result.Findings  := Findings.ToArray;
    Result.StaleFiles:= StaleFiles;
    Result.StaleDecls:= StaleDecls;
  finally
    Findings.Free;
  end;
end;

{ 152b DOCU2: say what was NOT graded -- a silent skip would read as clean. stderr, so --json stays a bare array. }
class procedure TDocLintRules.NoteNotGraded(ADecls: Integer; const AFiles: TArray<string>);
begin
  if ADecls = 0 then Exit;
  var Named: string:= string.Join(', ', Copy(AFiles, 0, STALE_NOTE_MAX_NAMED));
  Writeln(ErrOutput, Format('drag-lint: doc-drift: %d declaration(s) NOT graded for <exception> / facts-block drift -- ' +  // dl:ok writeln-in-source@5bd9 -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
    'their facts are read from %d file(s) changed since indexing (%s), whose indexed line ranges no longer match the text. ' +
    'Reindex first: drag-lint index --project <file.dproj> --db <db>', [ADecls, Length(AFiles), Named]));
end;

class function TDocLintRules.RunDocDrift(const AStore: ISymbolStore;
  const AOpts: TDocFactsRenderOptions; AFileId: Int64 = 0): TArray<TLintFinding>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  GDocDriftProfile:= Default(TDocDriftProfile);
  TDocDrift.BeginRunMemo; { 2.0 LINTSPEED }
  try
    var T0: Int64:= TStopwatch.GetTimeStamp;
    var Decls: TArray<TSymbol>:= DocumentedPublicDecls(AStore, AFileId);
    GDocDriftProfile.Decls:= TStopwatch.GetTimeStamp - T0;
    var Part: TDocDriftPart:= DocDriftPart(AStore, AOpts, Decls);
    NoteNotGraded(Part.StaleDecls, Part.StaleFiles);
    if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
    begin
      Writeln(ErrOutput, Format('  DOC-DRIFT BREAKDOWN (%d decl(s), %d with a live doc)', [GDocDriftProfile.DeclCount, GDocDriftProfile.DiffCount]));  // dl:ok writeln-in-source@b5cc -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
      Writeln(ErrOutput, Format('    %-28s %10.2f s', ['list documented decls', GDocDriftProfile.Decls / TStopwatch.Frequency]));  // dl:ok writeln-in-source@7530 -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
      Writeln(ErrOutput, Format('    %-28s %10.2f s (%s)', ['ExistingDocFor'       , GDocDriftProfile.Existing / TStopwatch.Frequency, ExistingDocFileReads]));  // dl:ok writeln-in-source@1edf -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
      Writeln(ErrOutput, Format('    %-28s %10.2f s', ['TDocDrift.Analyze'    , GDocDriftProfile.Analyze / TStopwatch.Frequency]));  // dl:ok writeln-in-source@9dd0 -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
      Writeln(ErrOutput, Format('    %-28s %10.2f s', ['  of which facts rebuild', TDocDrift.FactsBuildTicks / TStopwatch.Frequency]));
      Writeln(ErrOutput, DocFactsBuildProfile);
      Flush(ErrOutput);
    end;
    Result:= Part.Findings;
  finally
    TDocDrift.EndRunMemo;
  end;
end;
{ The doc-drift FAMILY: every rule id TDocDrift.Analyze's findings are reported
  under (RunDocDrift splits one analysis across three ids so the catalogue does
  not have to carry two severities on one id). A decl named by ANY of them is a
  decl the user was told about, and therefore one this repair may touch. }
function IsDocDriftFamily(const ARuleId: string): Boolean;
begin
  Result:= SameText(ARuleId, 'doc-drift')
        or SameText(ARuleId, DOC_ENGINE_REFRESH_RULE)
        or SameText(ARuleId, 'doc-param-no-description')
        or SameText(ARuleId, 'doc-param-not-in-signature');
end;

class function TDocLintRules.FixEditsForDocDrift(const AStore: ISymbolStore;
  const ATargeted: TArray<TLintFinding>;
  const AOpts: TDocFactsRenderOptions;
  const AOnlyRules: TArray<string>;
  out ASkippedForRule: TArray<string>): TArray<TTextEdit>;
var
  OtherRules: TArray<string>      ; { LINTFIX22: the fixable drift rules of this decl outside AOnlyRules }
  Edits   : TList<TTextEdit>    ;
  Sym     : TSymbol             ;
  Live    : TParsedDoc          ;
  ResSym  : TSymbol             ;
  Found   : Boolean             ;
  HasDoc  : Boolean             ;
  Drifts  : TArray<TDocDriftFinding>;
  D       : TDocDriftFinding    ;
  AnyFix  : Boolean             ;
  Changed     : TArray<string>  ; { 152b DOCU2: see StaleCalleeReads }
  ChangedKnown: Boolean         ;
  DocRes  : TDocumentResult     ;
  E       : TTextEdit           ;
  F       : TLintFinding        ;
  Reported: TDictionary<string, Boolean>;
  PathMemo: TDictionary<Int64, string> ;
  SymPath : string              ;
  Trace   : Boolean             ;

  { Why a decl the user was told about produced no repair. Four gates can drop
    one silently -- including a bare `except` -- and reading the code cannot tell
    you which fired, so this prints it. Off unless DRAGLINT_FIXDOC_TRACE is set;
    goes to ErrOutput so it never pollutes --json. Kept because this seam has
    now cost four separate investigations. }
  procedure ReportTrace(const AWhat, AQName: string);
  begin
    if Trace then Writeln(ErrOutput, Format('  FIXDOC %-22s %s', [AWhat, AQName]));
  end;

begin
  Result:= nil;
  ASkippedForRule:= nil;
  Trace:= GetEnvironmentVariable('DRAGLINT_FIXDOC_TRACE') <> '';
  Changed:= nil;
  ChangedKnown:= False;
  if AStore = nil then Exit;
  if Length(ATargeted) = 0 then Exit;
  Edits:= TList<TTextEdit>.Create;
  { The decls the caller actually reported, keyed (file, short name) -- see the
    interface remarks for why this scope exists. Built once; DocumentedPublicDecls
    is the whole database and ExistingDocFor is the dominant cost of the doc
    phase (454.9 s of ORM3-Micronite2027's 732.3 s), so the gate is applied
    BEFORE that call, not after. }
  Reported:= TDictionary<string, Boolean>.Create;
  { GetFilePath builds, prepares and opens a FRESH TFDQuery per call
    (DRagLint.Storage.SQLite.pas:5589), and the gate below runs on every
    documented decl in the database -- tens of thousands on ORM3, of which the
    gate keeps a handful. Memoising by file id turns that into one query per
    distinct FILE, the same trick the CLI's ownership filter uses on findings for
    the same reason. }
  PathMemo:= TDictionary<Int64, string>.Create;
  try
    for F in ATargeted do
      if IsDocDriftFamily(F.RuleId) and (F.SymbolName <> '') then
        Reported.AddOrSetValue(LowerCase(F.FilePath) + '|' + LowerCase(F.SymbolName), True);
    if Reported.Count = 0 then Exit;

    for Sym in DocumentedPublicDecls(AStore) do
    begin
      try
        if not PathMemo.TryGetValue(Sym.FileId, SymPath) then
        begin
          SymPath:= LowerCase(AStore.GetFilePath(Sym.FileId));
          PathMemo.Add(Sym.FileId, SymPath);
        end;
        if not Reported.ContainsKey(SymPath + '|' + LowerCase(Sym.Name)) then Continue;
        ReportTrace('considering', Sym.QualifiedName);

        { By ROW, never by name -- read AND write. Resolving Sym.QualifiedName
          returned the first overload for BOTH rows of a pair, so each emitted a
          delete+insert over overload 1's doc span and the second delete ran on
          past it, removing overload 1's DECLARATION: 9 declarations lost on the
          convrules-editor, 2026-09-29. Guard:
          tests\autodoc\DLTester DLT.Doc1.DriftFixOverloads. }
        Live:= TDocumenter.ExistingDocForSymbol(AStore, Sym, Found, HasDoc);
        ResSym:= Sym;
        if (not Found) or (not HasDoc) then
        begin
          ReportTrace(Format('DROP not-found=%d no-doc=%d', [Ord(not Found), Ord(not HasDoc)]), Sym.QualifiedName);
          Continue;
        end;

        { Only repair a decl that actually carries a FIXABLE drift signal --
          report-only drift (renamed param, spurious <returns>, never-raised
          <exception>, ...) produces NO edit; a human decides on those. }
        ResetSourceFilesRead; { 152b DOCU2: this decl's reads only }
        Drifts:= TDocDrift.Analyze(AStore, ResSym, Live, AOpts);
        AnyFix:= False;
        for D in Drifts do
          if D.Fixable then begin AnyFix:= True;
          Break; end;
        if not AnyFix then
        begin
          ReportTrace(Format('DROP no-fixable-of-%d', [Length(Drifts)]), ResSym.QualifiedName);
          Continue;
        end;
        { LINTFIX22: a rule-narrowed run repairs a decl only when every fixable signal on it
          belongs to a named rule. The repair below regenerates the WHOLE comment, so a decl that
          also carries another rule's fixable drift would get that rule's edit too. }
        if Length(AOnlyRules) > 0 then
        begin
          OtherRules:= nil;
          for D in Drifts do
            if D.Fixable and (not MatchText(DocDriftRuleId(D.Kind), AOnlyRules))
               and (not MatchText(DocDriftRuleId(D.Kind), OtherRules)) then OtherRules:= OtherRules + [DocDriftRuleId(D.Kind)];
          if Length(OtherRules) > 0 then
          begin
            ReportTrace('DROP other-rule-drift', ResSym.QualifiedName);
            ASkippedForRule:= ASkippedForRule + [Format('%s (%s)', [ResSym.QualifiedName, string.Join(', ', OtherRules)])];
            Continue;
          end;
        end;
        { 152b DOCU2: BuildForSymbol regenerates the WHOLE managed block from the
          same facts, so a decl whose facts read a stale callee file gets no edit
          at all -- the repair would write the wrong routine's raises. RunDocDrift
          already dropped its facts findings and printed the reindex note. }
        if Length(StaleCalleeReads(AStore, SymPath, Changed, ChangedKnown)) > 0 then
        begin
          ReportTrace('DROP stale-callee-file', ResSym.QualifiedName);
          Continue;
        end;

        { One BuildFor per decl regenerates the WHOLE managed comment via
          MergeComment (refresh facts block + add missing <param>/<returns>
          stubs, hand prose preserved), so multiple fixable signals on the same
          decl collapse into a single delete+insert edit pair -- no overlapping
          edits over one doc span. daUnchanged (already current) yields no edits,
          which is what makes a second --fix a no-op. }
        { AIncludeSeeAlso, NOT the two-argument convenience overload. That
          overload hardcodes AIncludeSeeAlso := False (DRagLint.Doc.Document.pas
          :129), so the REPAIRER regenerated a block without <seealso> while the
          CHECKER analysed with it on -- the exact failure DoLintAll's own
          comment warns about: "the staleness compare measures the option
          difference, not drift". The checker took the flag from AArgs.DocSeeAlso
          and this path never did, so on YADF.LineScan.TLineScanState.Reset and
          YADF.Groups.TGroup.Create doc-drift reported "managed facts block is
          out of date" while --fix regenerated something byte-identical to disk
          and reported nothing to do. Unrepairable by any command, and stable
          across reindexes, which is what made it read as an index problem. }
        { The caps must match what the CHECKER just compared against, or the
          repairer regenerates a block the checker will call stale again -- the
          same divergence, one step further along. See TDocDrift.Analyze. }
        DocRes:= TDocumenter.BuildForSymbol(AStore, Sym, AOpts.Handles, AOpts.IncludeSeeAlso,
                                            {AIncludeSince=}False, {ABaseDir=}'',
                                            AOpts.ExtraStores, AOpts.MaxReturnCases, AOpts.MaxCallers);
        if Length(DocRes.Edits) = 0 then ReportTrace('DROP BuildFor-0-edits', ResSym.QualifiedName)
                                     else ReportTrace(Format('OK %d edit(s)', [Length(DocRes.Edits)]), ResSym.QualifiedName);
        for E in DocRes.Edits do Edits.Add(E);
      except
        on Ex: Exception do
          { A single malformed decl must not abort the whole fix sweep -- but a
            swallowed exception looks exactly like "nothing to repair", which is
            how this seam hid for so long. Name it under the trace. }
          ReportTrace('DROP raised ' + Ex.ClassName + ': ' + Ex.Message, Sym.QualifiedName);
      end;
    end;
    Result:= Edits.ToArray;
  finally
    PathMemo.Free;
    Reported.Free;
    Edits.Free;
  end;
end;

class function TDocLintRules.FixEditsForMissingDoc(const AStore: ISymbolStore; const ATargeted: TArray<TLintFinding>;
  const AOpts: TDocFactsRenderOptions): TArray<TTextEdit>;
var
  Edits : TList<TTextEdit>;
  F     : TLintFinding    ;
  Syms  : TArray<TSymbol> ;
  Sym   : TSymbol         ;
  Target: TSymbol         ;
  DeclKey: string         ;
  DocRes: TDocumentResult ;
  E     : TTextEdit       ;
  Seen  : TDictionary<string, Boolean>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Edits:= TList<TTextEdit>.Create;
  Seen := TDictionary<string, Boolean>.Create;
  try
    for F in ATargeted do
    begin
      if not SameText(F.RuleId, 'missing-doc') then Continue;
      try
        { missing-doc findings carry no qname -- re-resolve the symbol from the
          store by (file, start-line) and CONFIRM it by name.

          This used to take the first symbol in the file whose StartLine matched,
          full stop. A line number is not an identity: two documentable decls can
          share a line (a property and its accessor, a multi-decl line), and a
          finding produced before the file changed underneath the index points at
          a line that now holds something else entirely -- so the generated
          DocInsight comment would be attached to the WRONG declaration, silently
          and with exit code 0. That is the same shape as the naming-autofix
          stale-coordinate bug (see DRagLint.Refactor.NamingFix.ResolveSymbolAt);
          it only ever had a milder blast radius here because these edits are
          tekInsertLines, never tekReplaceInLine.

          RunMissingDoc records the decl's short name on the finding, so the
          check is exact and needs neither the message text nor the file on disk
          -- and unlike a column check it is immune to StartCol pointing at the
          `procedure` keyword rather than the identifier. A finding with no name
          resolves to NOTHING: refusing beats guessing. }
        DeclKey:= '';
        Target := Default(TSymbol);
        if F.SymbolName <> '' then
        begin
          Syms := AStore.FindSymbolsByFile(F.FilePath);
          for Sym in Syms do
            if (Sym.StartLine = F.StartLine) and SameText(Sym.Name, F.SymbolName) then
            begin
              Target := Sym;
              DeclKey:= LowerCase(Sym.QualifiedName) + '|' + IntToStr(Sym.StartLine);
              Break;
            end;
        end;
        if DeclKey = '' then Continue;
        { Two findings could resolve to the same decl (defensive) -- build once
          per decl so we never emit overlapping insert edits for one span. Keyed
          by the ROW (name + line): an overload pair shares the name, and keying
          on it alone dropped the second overload. }
        if Seen.ContainsKey(DeclKey) then Continue;
        Seen.Add(DeclKey, True);

        { Explicit caps -- see the declaration's comment. The fully-defaulted
          2-arg overload was used here, so a freshly CREATED block could be
          graded stale by the checker the moment it was written. }
        { AExtraStores IS threaded (v2026-08-24): a CREATED block must be able
          to name the same cross-DB callers the checker will grade it against, or
          it is stale the moment it is written.
          AIncludeSeeAlso stays False. That is a PRE-EXISTING divergence from the
          checker's default True, NOT something this change introduced, and
          flipping it would alter every created block -- left alone deliberately
          and recorded on the declaration. }
        { BuildForSymbol on the confirmed ROW: BuildFor(QName) would re-resolve to
          the FIRST overload and document the wrong declaration. }
        DocRes:= TDocumenter.BuildForSymbol(AStore, Target, AOpts.Handles, {AIncludeSeeAlso=}False,
                                            {AIncludeSince=}False, {ABaseDir=}'',
                                            AOpts.ExtraStores, AOpts.MaxReturnCases, AOpts.MaxCallers);
        for E in DocRes.Edits do Edits.Add(E);
      except
        { A single malformed decl must not abort the whole fix sweep. }
      end;
    end;
    Result:= Edits.ToArray;
  finally
    Seen.Free;
    Edits.Free;
  end;
end;

end.
