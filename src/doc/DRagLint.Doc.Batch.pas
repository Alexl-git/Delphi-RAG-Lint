unit DRagLint.Doc.Batch;

{ AutoDocument -- whole-unit batch engine. Drives the single-declaration
  orchestrator (TDocumenter.BuildFor) across every PUBLIC (interface-section)
  documentable declaration in one unit, aggregating the per-declaration edits
  into one set the caller applies via TTextEditApplier.

  Facts-only default (AOptions.Stubs = False): a declaration that would produce
  ONLY a fresh all-TODO comment (no prior doc, no index-grounded facts) is
  SKIPPED, so batch documentation never floods a unit with empty TODO stubs.
  A declaration with a managed facts block (AUTO_BEGIN) -- or one that already
  had a doc-comment (daExtended) -- is kept. Set Stubs = True to keep every
  fresh TODO create as well (wired in a later task; the field gates the filter
  here). IncludeSeeAlso (ADF T4) and IncludeSince / BaseDir (ADF T5) are threaded
  into TDocumenter.BuildFor so the --seealso and --since opt-ins reach the facts
  builder (BaseDir is the git repo root for the <since> lookup). IncludeDeprecated
  is threaded for forward compatibility and is a no-op here.

  Trivial-accessor filter (ADP1 T2, ON BY DEFAULT): a Get*/Set* method whose
  impl body spans <= AOptions.AccessorTrivialMaxLines lines (default 2, from
  the manifest's docs.accessor_trivial_max_lines) is skipped entirely -- see
  IsTrivialAccessor -- so a one-line getter/setter does not clutter the unit
  with a doc comment. AOptions.IncludeAccessors (CLI --include-accessors)
  disables this for one run. This filter applies ONLY to the batch engine
  here; the single-symbol document --qname path (TDocumenter.BuildFor called
  directly by the CLI) never runs through this unit and is never filtered. }

interface

uses
  System.SysUtils, { TFunc, for TDocBatchOptions.IsExcluded }
  DRagLint.Core.Model, DRagLint.Core.Interfaces,
  DRagLint.Refactor.TextEdit;

type
  /// <summary>Batch-documentation options. Stubs=False (default) is the
  /// facts-only policy: drop pure all-TODO creates, keep facts-backed or
  /// previously-documented decls. The remaining flags are threaded for later
  /// doc-source tasks and are inert here.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.Doc.Batch.AggregateOverFiles (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.DocumentOneUnit (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.FilterToOwnRoots (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentAll (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentProject (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentUnit (DRagLint.Doc.Batch.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.Doc.Batch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocBatchOptions = record
    Stubs            : Boolean; // opt-in TODO summaries; default False = facts-only
    /// <summary>v(ADP3 T2): --strip. When True the batch REMOVES engine output
    /// (every AUTO_MARK-carrying tag and every AUTO_BEGIN..AUTO_END region)
    /// instead of generating it. Hand-written tags, code and ordinary comments
    /// are untouched. Mutually exclusive with Stubs.</summary>
    Strip: Boolean;
    IncludeSeeAlso   : Boolean;
    IncludeDeprecated: Boolean;
    IncludeSince     : Boolean;
    BaseDir          : string ; // repo root for git <since>; '' = cwd
    /// <summary>Additional open index stores searched (name-based only) for
    /// Called-from/Used-in facts, alongside the primary AStore. Nil/empty
    /// preserves single-store behavior.</summary>
    ExtraStores      : TArray<ISymbolStore>;
    /// <summary>Cap on mined &lt;returns&gt; enumeration cases, forwarded to
    /// BuildFor/TDocFactsBuilder.Build. NOTE: Default(TDocBatchOptions) zero-fills
    /// this to 0 (enumeration disabled) -- every caller MUST set it explicitly
    /// (from the manifest's Docs.MaxReturnCases, default 20) rather than relying
    /// on the record default.</summary>
    MaxReturnCases   : Integer;
    /// <summary>Cap on the "Called from:" list, forwarded to
    /// BuildFor/TDocFactsBuilder.Build (v(ADP1 T1)). NOTE: Default(TDocBatchOptions)
    /// zero-fills this to 0 (no callers shown) -- every caller MUST set it
    /// explicitly (from the manifest's Docs.MaxCallers, default 5) rather than
    /// relying on the record default.</summary>
    MaxCallers       : Integer;
    /// <summary>ADP1 T2: threshold (impl body line count) at or under which a
    /// Get*/Set* method is skipped as a trivial property accessor (see
    /// IsTrivialAccessor). NOTE: Default(TDocBatchOptions) zero-fills this to
    /// 0 -- every caller MUST set it explicitly (from the manifest's
    /// Docs.AccessorTrivialMaxLines, default 2 -- the filter is ON BY
    /// DEFAULT, unlike MaxReturnCases/MaxCallers) rather than relying on the
    /// record default.</summary>
    AccessorTrivialMaxLines: Integer;
    /// <summary>ADP1 T2: --include-accessors. True disables the trivial-
    /// accessor skip for this run (every accessor is documented like any
    /// other public method, regardless of AccessorTrivialMaxLines).</summary>
    IncludeAccessors: Boolean;
    /// <summary>v(ADP2 T3): threshold for the 'Complexity:' render line,
    /// forwarded to BuildForSymbol/TDocRegions.RenderFactsBlock as-is (docs.
    /// complexity_min, default 10). NOTE: Default(TDocBatchOptions) zero-fills
    /// this to 0 -- every caller MUST set it explicitly (from the manifest's
    /// Docs.ComplexityMin) rather than relying on the record default, same
    /// discipline as MaxReturnCases/MaxCallers above. UNLIKE those two, a
    /// stray 0 here is still SAFE (RenderFactsBlock's own Cyclomatic &gt; 0
    /// guard means threshold 0 shows every real routine's complexity rather
    /// than mis-rendering an absent fact -- see its remarks), but callers
    /// should still set the real configured value for the intended default
    /// (10, not "show everything").</summary>
    ComplexityMin: Integer;
    /// <summary>The 'Catches:' knob (docs.dialog_routines / docs.max_handles),
    /// forwarded to BuildForSymbol as-is. Same discipline as ComplexityMin:
    /// every caller sets it from the manifest (LoadDocHandlesOptions); a
    /// zeroed record means "no dialog detection", which is a legitimate
    /// configured state, so nothing here can tell a forgotten set from an
    /// explicit off switch -- set it.</summary>
    Handles: TDocHandlesOptions;
    /// <summary>True documents the project's WHOLE compile closure, including
    /// vendored third-party source. False (the default, and what
    /// Default(TDocBatchOptions) gives) restricts DocumentProject to the roots
    /// the project declares as its own.</summary>
    /// <remarks>`document --project` used to write wherever the closure reached.
    /// On 2026-08-12 a YADF run applied its only two edits to
    /// C:\Projects\DelphiAST -- a vendored parser in its own repository -- for a
    /// 4,287-line diff, while nothing under the project changed. `lint-all`
    /// already refuses to REPORT on code a project does not own; writing to it
    /// is strictly worse than reporting on it, so the same declaration governs
    /// both. Mirrors --lint-third-party as --document-third-party.</remarks>
    DocumentThirdParty: Boolean;
    /// <summary>"Is this file excluded from all drag-lint processing?" --
    /// normally TLintConfig.IsPathExcluded, supplied by the caller. Nil means no
    /// exclusions, which is what Default(TDocBatchOptions) gives.</summary>
    /// <remarks>OWNERSHIP IS TWO SETTINGS AND ONLY ONE WAS THREADED HERE. On
    /// 2026-08-14 an autodoc pass over drag-lint's OWN source left 2,300
    /// generated lines in third_party\delphi-tree-sitter, vendored upstream
    /// bindings the repo explicitly declines to restyle. Its ownRoots is the
    /// REPO ROOT on purpose (the .dproj sits in src\cli, so defaulting to the
    /// project folder would classify the rest of the repo as third-party), and
    /// the vendored-code exclusion therefore lives entirely in
    /// drag-lint-lint.json's exclude_paths -- which was a LINT-ONLY concept.
    /// TOwnRoots reached the writers; its neighbour did not. The two checks sit
    /// on ADJACENT LINES in lint-all's file loop (DRagLint.CLI.pas, around the
    /// Cfg.IsPathExcluded / Own.IsOurs pair) and only the second was propagated.
    ///
    /// Passed as a PREDICATE rather than as the glob list, so the one
    /// implementation of the match answers for both commands instead of a second
    /// copy of the glob logic drifting from the first. Passed rather than loaded
    /// here for two reasons: TOwnRoots is deliberately standalone (its own header
    /// explains that the LSP and the IDE plugin must not drag in the lint
    /// configuration machinery), and config DISCOVERY is CWD-sensitive -- the
    /// caller already resolved --config correctly, and re-deriving it here from
    /// the current directory would silently find nothing on exactly the runs
    /// that matter.
    ///
    /// Applied UNCONDITIONALLY, before the DocumentThirdParty escape hatch,
    /// mirroring lint-all: exclude_paths means "never touch these", while
    /// ownRoots means "mine versus third-party" and is what the flag opens up.
    /// --lint-third-party does not defeat exclude_paths, so
    /// --document-third-party must not either.</remarks>
    IsExcluded: TFunc<string, Boolean>;
    /// <summary>1.52 FINDOC: the folder whose _D-RAG\drag-lint-project.json
    /// declares ownRoots / excludeRoots for the entry points that have no
    /// project file -- DocumentAll and DocumentUnit. The caller resolves it from
    /// the index (AnchorDirForDb). '' (the Default) means no anchor: filtering
    /// off, every file ours, exactly as before.</summary>
    /// <remarks>DocumentProject ignores it and anchors on its project file.
    /// DocumentThirdParty opens it up, as it does for --project; IsExcluded
    /// still applies on top.</remarks>
    OwnAnchorDir: string;
    /// <summary>2.2 DOCREFRESH: --only-stale. When True the batch only REFRESHES managed facts blocks that already
    /// exist: for each declaration it keeps, of the full merge, nothing but the lines strictly between the existing
    /// AUTO_BEGIN and AUTO_END markers (see FenceOnlyEdits). No block is created or removed, and no line outside a
    /// fence -- hand-written /// text, engine tags outside the fence, code -- is touched.</summary>
    /// <remarks>A declaration whose full merge changes anything else is counted in TDocBatchResult.OnlyStaleWithheld
    /// (the fence part, if any, is still written). Mutually exclusive with Stubs and Strip (the CLI refuses).</remarks>
    OnlyStale: Boolean;
  end;

  /// <summary>Aggregated batch result. Edits is the union of every kept
  /// declaration's edits, ordered by line DESCENDING so applying an earlier
  /// edit does not shift a later declaration's line numbers. DeclCount is the
  /// number of public interface-section documentable declarations considered;
  /// DocCount is how many of them contributed at least one edit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.ReportDocBatch (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.Doc.Batch.AggregateOverFiles (DRagLint.Doc.Batch.pas), [drag-lint]DRagLint.Doc.Batch.DocumentOneUnit (DRagLint.Doc.Batch.pas), [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentAll (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentProject (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentUnit (DRagLint.Doc.Batch.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.Doc.Batch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocBatchResult = record
    Edits    : TArray<TTextEdit>;
    DeclCount: Integer;
    DocCount : Integer;
    /// <summary>ADP1 T2: count of public Get*/Set* methods skipped as trivial
    /// property accessors (not counted in DeclCount -- see IsTrivialAccessor).
    /// Always 0 when AOptions.IncludeAccessors was True for the run.</summary>
    AccessorsSkipped: Integer;
    /// <summary>E-DOC-REFUSE: declarations left untouched because rewriting their
    /// block would have deleted facts the chosen index cannot see (each one is
    /// explained on stderr as it happens).</summary>
    Refused: Integer;
    /// <summary>v(ADP3 T2): --strip. Count of marked tags dropped
    /// (TDocStripper.TagsRemoved, summed across every file the batch
    /// touched). 0 unless AOptions.Strip was True for this run.</summary>
    TagsRemoved: Integer;
    /// <summary>v(ADP3 T2): --strip. Count of AUTO_BEGIN..AUTO_END facts
    /// regions dropped (TDocStripper.BlocksRemoved, summed across every file
    /// the batch touched). 0 unless AOptions.Strip was True for this
    /// run.</summary>
    BlocksRemoved: Integer;
    /// <summary>2.2 DOCREFRESH: --only-stale. Declarations whose full merge would change something --only-stale does
    /// not write (a new block, a removed block, or any line outside an existing fence). 0 unless
    /// AOptions.OnlyStale.</summary>
    OnlyStaleWithheld: Integer;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas)</para>
  /// <para>Used in units: DRagLint.CLI.DocVerbs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocBatch = class
  public
    /// <summary>Documents every public (interface-section) declaration in
    /// AUnitFile: routines, methods, ctors/dtors and type declarations (private
    /// fields/consts are skipped). ADP1 T2: a Get*/Set* method whose impl body
    /// spans &lt;= AOptions.AccessorTrivialMaxLines lines is also skipped as a
    /// trivial property accessor (see IsTrivialAccessor), unless
    /// AOptions.IncludeAccessors is True. For each remaining decl, computes
    /// the DocInsight edits via TDocumenter.BuildFor and, under the facts-only
    /// default (AOptions.Stubs=False), keeps the edit only when the merged
    /// comment carries a managed facts block or the declaration already had a
    /// doc-comment. Returns the aggregated, line-descending edit set plus the
    /// decl/doc/accessors-skipped counts. Does not write files; the caller
    /// applies the edits.</summary>
    /// <param name="AStore">Open symbol store to query; not owned. Must not be nil.</param>
    /// <param name="AUnitFile">Path (relative or absolute) to the unit's source file, as stored/resolvable in the index.</param>
    /// <param name="AOptions">Batch options; Stubs gates the facts-only filter, AccessorTrivialMaxLines/IncludeAccessors gate the trivial-accessor filter.</param>
    /// <returns>Aggregated edits + DeclCount (public decls seen, after the accessor filter) + DocCount (decls contributing an edit) + AccessorsSkipped.
    /// An empty result (and a 'doc: ... third-party' line on stderr) when
    /// AOptions.OwnAnchorDir declares ownRoots that do not hold AUnitFile and
    /// AOptions.DocumentThirdParty is False (1.52 FINDOC).</returns>
    /// <remarks>
    /// Not thread-safe; call from the owning thread only.
    /// Every entry point (this one, DocumentProject, DocumentAll) ends by
    /// clearing TAstParseCache and the symbol-facts memos (1.51.1 Y10): the
    /// caller applies the edits to the very files whose trees the pass cached,
    /// and an in-process reindex must parse the edited text, not the cached one.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas)</para>
    /// <para>Calls: Default, DRagLint.Doc.Batch.DocumentOneUnit, DRagLint.Doc.Batch.ReleaseDocParseCaches, DRagLint.Doc.Batch.WithoutProjectCopies, DRagLint.Project.OwnRoots.TOwnRoots.IsOurs, DRagLint.Project.OwnRoots.TOwnRoots.Load, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, Writeln</para>
    /// <para>Returns: Default(TDocBatchResult); DocumentOneUnit(AStore, AUnitFile, AOptions)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Doc.Batch.DocumentOneUnit"/>
    /// <seealso cref="DRagLint.Doc.Batch.ReleaseDocParseCaches"/>
    /// <seealso cref="DRagLint.Doc.Batch.WithoutProjectCopies"/>
    /// <seealso cref="DRagLint.Project.OwnRoots.TOwnRoots.IsOurs"/>
    /// <seealso cref="DRagLint.Project.OwnRoots.TOwnRoots.Load"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function DocumentUnit(const AStore: ISymbolStore; const AUnitFile: string;
      const AOptions: TDocBatchOptions): TDocBatchResult;

    /// <summary>Documents every public interface-section decl across the whole
    /// compile closure of AProjectFile (.dpr/.dproj). Resolves the project-local
    /// file set via TClosureResolver.Resolve, calls DocumentUnit per file, and
    /// aggregates the edits and DeclCount/DocCount sums. Library-path files are
    /// excluded by the closure. The same facts-only default applies per file
    /// (AOptions.Stubs gates it). Does not write files; the caller applies the
    /// per-file edits (each edit's file path identifies its target).</summary>
    /// <param name="AStore">Open symbol store to query; not owned. Must not be nil.</param>
    /// <param name="AProjectFile">Path to the .dpr or .dproj whose closure to document.</param>
    /// <param name="AOptions">Batch options; Stubs gates the facts-only filter.</param>
    /// <returns>Aggregated edits over the closure + summed DeclCount/DocCount.</returns>
    /// <exception cref="EFileNotFoundException"><!-- drag-lint:auto exc -->via DRagLint.Index.Closure.TClosureResolver.Resolve: Project file not found: %s</exception>
    /// <remarks>
    /// Not thread-safe; call from the owning thread only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas)</para>
    /// <para>Calls: DRagLint.Doc.Batch.AggregateOverFiles, DRagLint.Doc.Batch.FilterToOwnRoots, DRagLint.Doc.Batch.WithoutProjectCopies, DRagLint.Index.Closure.TClosureResolver.Create, DRagLint.Index.Closure.TClosureResolver.Resolve, DRagLint.Project.Resolver.TProjectResolver.MembershipLibraryRoots, DRagLint.Project.TargetStudio.ResolveTargetStudio, DRagLint.Project.TargetStudio.TTargetStudio.OpenResolver, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFilePath</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Doc.Batch.AggregateOverFiles"/>
    /// <seealso cref="DRagLint.Doc.Batch.FilterToOwnRoots"/>
    /// <seealso cref="DRagLint.Doc.Batch.WithoutProjectCopies"/>
    /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
    /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Resolve"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function DocumentProject(const AStore: ISymbolStore; const AProjectFile: string;
      const AOptions: TDocBatchOptions): TDocBatchResult;

    /// <summary>Documents every public interface-section decl across EVERY
    /// distinct file in the index (no project scope). Enumerates the store's
    /// file ids, resolves each to a path, calls DocumentUnit per file, and
    /// aggregates. Same facts-only default per file (AOptions.Stubs gates it).
    /// Does not write files; the caller applies the per-file edits.</summary>
    /// <param name="AStore">Open symbol store to query; not owned. Must not be nil.</param>
    /// <param name="AOptions">Batch options; Stubs gates the facts-only filter.</param>
    /// <returns>Aggregated edits over the whole index + summed DeclCount/DocCount.
    /// Files outside the ownRoots declared at AOptions.OwnAnchorDir are left out
    /// (each skipped root named once on stderr) unless
    /// AOptions.DocumentThirdParty is True (1.52 FINDOC).</returns>
    /// <remarks>
    /// Not thread-safe; call from the owning thread only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Batch.AggregateOverFiles, DRagLint.Doc.Batch.FilterToOwnRoots, DRagLint.Doc.Batch.WithoutProjectCopies, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: AggregateOverFiles(AStore, FilterToOwnRoots(WithoutProjectCopies(AStore, Paths.ToArray), AOptions.OwnAnchorDir, AOptions), AOptions)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Batch.AggregateOverFiles"/>
    /// <seealso cref="DRagLint.Doc.Batch.FilterToOwnRoots"/>
    /// <seealso cref="DRagLint.Doc.Batch.WithoutProjectCopies"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function DocumentAll(const AStore: ISymbolStore;
      const AOptions: TDocBatchOptions): TDocBatchResult;
  end;

/// <summary>OQ5 (v151 DOCU5): the files among AFiles whose stored facts disagree
/// with the source although the stamp (mtime + size) says they are unchanged.</summary>
/// <param name="AStore">The index the facts were read from; nil returns nil.</param>
/// <param name="AFiles">Candidate paths: the documented file plus every file its
/// facts were read from. Files the index does not hold are ignored.</param>
/// <returns>Paths (as given) where an interface-section symbol's stored name is not
/// on its stored start line (past that line's attribute groups, when it is decorated). Files whose stamp already changed are NOT returned:
/// the stale-fact refusal and the stale-anchor retry own that case.</returns>
/// <remarks>
/// Read-only. A same-size edit with the mtime put back (tampering, a
/// restore, a sync tool) is the case this exists for. Caller rescans and warns.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.RescanTamperedFacts (DRagLint.CLI.DocVerbs.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllLines/1, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Doc.Batch.DeclarationNames, DRagLint.Index.Freshness.ChangedFilePaths, System.SysUtils.ExpandFileName, System.SysUtils.SameText/2</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 29 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
/// <seealso cref="DRagLint.Doc.Batch.DeclarationNames"/>
/// <seealso cref="DRagLint.Index.Freshness.ChangedFilePaths"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DocFilesDisagreeingWithSource(const AStore: ISymbolStore;
  const AFiles: TArray<string>): TArray<string>;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  { System.SysUtils is in the INTERFACE uses now -- TDocBatchOptions.IsExcluded
    needs TFunc there -- so repeating it here is E2004. }
  System.StrUtils, System.Math, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Doc.Facts, { SkipDeclAttributeGroup }
  DRagLint.Doc.Document, DRagLint.Doc.Regions, DRagLint.Doc.Strip, // dl:unit DRagLint.Doc.Regions accepted -- AUTO_BEGIN/AUTO_END/AUTO_MARK are the managed-block fence TDocRegions writes and parses; every reader and writer of a block must share them (B-33 item 1)
  DRagLint.Index.Closure, DRagLint.Project.Resolver, DRagLint.Project.TargetStudio,
  { Ownership for DocumentProject -- the same declaration lint-all reads, so the
    two commands cannot disagree about which files belong to the project. }
  DRagLint.Project.OwnRoots,
  System.IOUtils, DRagLint.Index.Freshness,
  { 1.51.1 Y10: ReleaseDocParseCaches -- the batch's parse trees must not outlive it. }
  DRagLint.Diagnostics.ParseCache, DRagLint.Doc.SymbolFacts;

{ 1.51.1 Y10 (DOC-10, "autodoc oscillates between two projects that share a
  unit"): every batch entry point ends by dropping the process-global parse
  caches it filled. The document pass reads the trees of the units it renders
  (exception facts: TAstParseCache.Get), and TAstParseCache is keyed on the PATH
  alone. The CLI then APPLIES the edits -- rewriting exactly those files -- and
  `--reindex` (or the DOCU5 tamper rescan) re-indexes them IN THE SAME PROCESS:
  the indexer's facts pass got the PRE-EDIT tree back, matched no routine's
  ImplStartLine, and wrote every symbol_facts row of the file empty (measured:
  45/45 rows of YADF.Options.pas under YADFOT). The next dry run of that project
  rendered blocks without the Touches/Mutates/Complexity lines the other
  project's index holds, and each project rewrote what the other just wrote.
  The cost is a re-parse on the next use, once per batch. }
procedure ReleaseDocParseCaches;
begin
  TAstParseCache.Clear;
  ResetSymbolFactsFileCaches;
end;

// A declaration whose doc-comment we generate: routines/methods/ctors/dtors and
// declared types. Fields, consts, vars, enum values, unit/program markers and
// SQL symbols are NOT documented in the whole-unit batch.
function IsDocumentableKind(AKind: TSymbolKind): Boolean;
begin
  Result := AKind in
    [skProcedure, skFunction, skMethod, skConstructor, skDestructor,
     skClass, skInterface, skRecord, skEnum, skTypeAlias];
end;

// True when the result's edits carry INDEX-GROUNDED content -- something mined
// from the code, as opposed to a pure all-TODO create.
//
// The facts fence (AUTO_BEGIN) was the only thing this looked for, which was
// complete only while the fence was the ONLY place mined content could appear.
// It no longer is: a mined raise becomes an engine-owned <exception cref>, and
// a mined return becomes an engine-owned <returns>, both of which sit OUTSIDE
// the fence. A routine whose one fact was a raise therefore produced a perfectly
// good comment and had it dropped here -- invisible in `document --unit` and
// `--project` while `--qname` emitted it, which is the same
// two-halves-disagree shape this file has been bitten by before.
//
// <param> is deliberately NOT counted even though it carries the same ownership
// marker. It is emitted STRUCTURALLY for every parameter of every routine (ruling
// D-3) and mines nothing, so counting it would admit exactly the empty-skeleton
// create this gate exists to drop -- and would do it for nearly every routine in
// a codebase.
function HasManagedBlock(const ARes: TDocumentResult): Boolean;
var
  E: TTextEdit;
begin
  for E in ARes.Edits do
  begin
    if System.Pos(AUTO_BEGIN, E.Text) > 0 then Exit(True);
    if System.Pos('<exception cref="', E.Text) > 0 then Exit(True);
    if System.Pos('<returns>' + AUTO_MARK, E.Text) > 0 then Exit(True);
  end;
  Result := False;
end;

// ADP1 T2: is ASym a TRIVIAL property accessor? The index does not store a
// method<->property linkage (a property's stored PropAccess is its ro/rw/wo
// MODE, not the read/write accessor's method id -- see the task report for
// the schema check), so this is a deliberate, spec-sanctioned FALLBACK
// heuristic: a class method (Kind = skMethod; free skProcedure/skFunction
// routines are never accessors) whose Name starts with 'Get' or 'Set' AND
// whose recorded impl body span (ImplEndLine - ImplStartLine) is <=
// AMaxLines. KNOWN LIMITATION: a trivial non-accessor method that happens to
// be named Get*/Set* (e.g. a one-line 'procedure SetupDefaults;' -- 'Set'
// prefix) is also skipped in batch modes; --include-accessors and
// document --qname both bypass this filter entirely.
function IsTrivialAccessor(const ASym: TSymbol; AMaxLines: Integer): Boolean;
begin
  Result := False;
  if ASym.Kind <> skMethod then Exit;
  if not (StartsText('Get', ASym.Name) or StartsText('Set', ASym.Name)) then Exit;
  if ASym.ImplStartLine <= 0 then Exit; // no recorded body span (abstract/interface method) -- never trivial
  Result := (ASym.ImplEndLine - ASym.ImplStartLine) <= AMaxLines;
end;

{ 2.2 DOCREFRESH: the lines of a text, CR / LF / CRLF alike -- the split
  Doc.Document's ExtractSourceSpan uses, so line numbers agree with its edits. }
function SplitDocLines(const AText: string): TArray<string>;
begin
  Result:= AText.Replace(#13#10, #10, [rfReplaceAll]).Replace(#13, #10, [rfReplaceAll]).Split([#10]);
end;

{ 2.2 DOCREFRESH: the 0-based index of the only line of ALines[AFrom..ATo] holding
  AUTO_BEGIN, with the first AUTO_END after it in AEnd; -1 when there is none,
  more than one, or no END after it -- an ambiguous fence is never refreshed. }
function SoleFence(const ALines: TArray<string>; AFrom, ATo: Integer; out AEnd: Integer): Integer;
begin
  Result:= -1;
  AEnd:= -1;
  for var I: Integer:= Max(AFrom, 0) to Min(ATo, High(ALines)) do
    if ContainsStr(ALines[I], AUTO_BEGIN) then
    begin
      if Result >= 0 then Exit(-1);
      Result:= I;
    end;
  if Result < 0 then Exit;
  for var I: Integer:= Result + 1 to Min(ATo, High(ALines)) do
    if ContainsStr(ALines[I], AUTO_END) then
    begin
      AEnd:= I;
      Exit;
    end;
  Result:= -1;
end;

{ 2.2 DOCREFRESH -- THE PROVENANCE CONTRACT of `document --only-stale`.
  AEdits is one declaration's full merge from TDocumenter.BuildForSymbol. The
  only shape refreshed is the repair pair (delete the old comment [L..E], insert
  the merged one after L-1) where the OLD comment holds exactly one
  AUTO_BEGIN..AUTO_END fence and the merged one does too. The result then
  replaces ONLY the old fence's interior lines with the merged fence's interior
  (re-indented to the old fence's prefix): the marker lines and every line
  outside them are never in an edit's range, so they are byte-identical by
  construction, not by comparison. A create (no old comment), a removal, an old
  comment without a fence or with two, or a merge that drops the fence yields
  no edit. AWithheld is True when the full merge changes anything the result
  does not write -- the caller counts it, so a skipped change is named, not
  silent. AFileLines is the declaration's file, split by SplitDocLines. }
function FenceOnlyEdits(const AEdits: TArray<TTextEdit>; const AFileLines: TArray<string>;
  out AWithheld: Boolean): TArray<TTextEdit>;
var
  Del, Ins: TTextEdit;
  OldB, OldE, NewB, NewE: Integer;
  NewLines, NewInner, OldInner: TArray<string>;
  OldPrefix, NewPrefix: string;
begin
  Result:= nil;
  AWithheld:= Length(AEdits) > 0;
  if Length(AEdits) <> 2 then Exit;
  Del:= AEdits[0];
  Ins:= AEdits[1];
  if (Del.Kind <> tekDeleteLines) or (Ins.Kind <> tekInsertLines) or (Ins.Line <> Del.Line - 1) then Exit;
  OldB:= SoleFence(AFileLines, Del.Line - 1, Del.EndLine - 1, OldE);
  if OldB < 0 then Exit;
  NewLines:= SplitDocLines(Ins.Text);
  { a trailing line break leaves one empty tail element; it is not a line }
  if (Length(NewLines) > 0) and (NewLines[High(NewLines)] = '') then SetLength(NewLines, Length(NewLines) - 1);
  NewB:= SoleFence(NewLines, 0, High(NewLines), NewE);
  if NewB < 0 then Exit;

  OldPrefix:= Copy(AFileLines[OldB], 1, Pos('///', AFileLines[OldB]) - 1);
  NewPrefix:= Copy(NewLines[NewB], 1, Pos('///', NewLines[NewB]) - 1);
  NewInner:= Copy(NewLines, NewB + 1, NewE - NewB - 1);
  for var I: Integer:= 0 to High(NewInner) do
    if (OldPrefix <> NewPrefix) and StartsStr(NewPrefix, NewInner[I]) then
      NewInner[I]:= OldPrefix + Copy(NewInner[I], Length(NewPrefix) + 1, MaxInt);
  OldInner:= Copy(AFileLines, OldB + 1, OldE - OldB - 1);

  { Withheld = the full merge differs from "old comment with only the interior swapped". }
  var Spliced: TArray<string>:= Copy(AFileLines, Del.Line - 1, OldB - (Del.Line - 1) + 1) + NewInner +
    Copy(AFileLines, OldE, Del.EndLine - OldE);
  AWithheld:= string.Join(#10, Spliced) <> string.Join(#10, NewLines);

  if string.Join(#10, OldInner) = string.Join(#10, NewInner) then Exit;

  if Length(OldInner) > 0 then
  begin
    var D: TTextEdit:= Del;
    D.Line:= OldB + 2;    { 1-based first interior line }
    D.EndLine:= OldE;     { 1-based last interior line (0-based OldE - 1) }
    Result:= Result + [D];
  end;
  if Length(NewInner) > 0 then
  begin
    var N: TTextEdit:= Ins;
    N.Line:= OldB + 1;    { insert AFTER the 1-based BEGIN line }
    N.Text:= string.Join(sLineBreak, NewInner);
    Result:= Result + [N];
  end;
end;

{ The body of TDocBatch.DocumentUnit, without the cache release, so a batch over
  many files (AggregateOverFiles) keeps the trees shared between units and
  releases them once, at its end. }
function DocumentOneUnit(const AStore: ISymbolStore;
  const AUnitFile: string; const AOptions: TDocBatchOptions): TDocBatchResult;
var
  Syms   : TArray<TSymbol>   ;
  Sym    : TSymbol           ;
  Res    : TDocumentResult   ;
  Collected: TList<TTextEdit>;
  Keep   : Boolean           ;
  Cmp    : IComparer<TTextEdit>;
  E      : TTextEdit         ;
  FileLines: TArray<string>  ; { --only-stale: AUnitFile's lines, read on first need }
begin
  Result := Default(TDocBatchResult);
  FileLines := nil;

  { THE ONE PLACE exclude_paths is enforced, because this is the one place every
    entry point funnels through: `document --project` and `document-all` arrive
    via AggregateOverFiles, and `document --unit` calls straight in here, never
    touching AggregateOverFiles or FilterToOwnRoots. Putting the check beside
    ownRoots -- the intuitive home -- would have missed --unit and would have
    been defeated by --document-third-party, which is exactly the "fixed it per
    COMMAND" mistake this defect's own predecessor note closed with.
    Before --strip too: stripping engine output from vendored source is still
    writing to it.
    AggregateOverFiles counts these and reports once for the batch, so the
    message below is only reached on the direct --unit path. }
  if Assigned(AOptions.IsExcluded) and AOptions.IsExcluded(AUnitFile) then
  begin
    Writeln(ErrOutput, Format('doc: %s skipped by exclude_paths.', [AUnitFile]));
    Exit;
  end;

  // v(ADP3 T2): --strip bypasses the whole per-symbol facts pipeline below --
  // it never queries AStore at all, just scans AUnitFile's raw lines for
  // engine-owned markers and computes their removal (TDocStripper.StripFile
  // works on raw source, not the parsed doc model, and does not depend on
  // the file being indexed). Mutually exclusive with Stubs; the CLI rejects
  // that combination before either reaches here.
  if AOptions.Strip then
  begin
    var StripRes: TStripResult := TDocStripper.StripFile(AUnitFile);
    Result.Edits        := StripRes.Edits;
    Result.TagsRemoved  := StripRes.TagsRemoved;
    Result.BlocksRemoved:= StripRes.BlocksRemoved;
    Exit;
  end;

  Syms := AStore.FindSymbolsByFile(AUnitFile);

  Collected := TList<TTextEdit>.Create;
  try
    for Sym in Syms do
    begin
      // Public surface = interface-section, documentable kind. The private
      // FLast-style fields (Section='implementation' / not interface) and
      // non-routine/type kinds are excluded from both DeclCount and the edits.
      if not SameText(Sym.Section, 'interface') then Continue;
      if not IsDocumentableKind(Sym.Kind) then Continue;

      // ADP1 T2: batch modes (document --unit/--project, document-all) skip
      // TRIVIAL property accessors -- see IsTrivialAccessor. Not counted in
      // DeclCount (treated as never a candidate, like a private field or a
      // non-documentable kind above), counted separately in AccessorsSkipped
      // for the run summary. --include-accessors (AOptions.IncludeAccessors)
      // disables this for the whole run. document --qname (BuildFor, called
      // directly by the CLI) never goes through this loop, so it is
      // unaffected by this filter.
      if (not AOptions.IncludeAccessors) and IsTrivialAccessor(Sym, AOptions.AccessorTrivialMaxLines) then
      begin
        Inc(Result.AccessorsSkipped);
        Continue;
      end;

      Inc(Result.DeclCount);

      // Pass the ROW's own resolved Sym (not just its qualified_name) so an
      // overloaded method -- multiple TSymbol rows sharing one qualified_name
      // -- documents each row's OWN declaration. BuildFor(Sym.QualifiedName)
      // would re-resolve every call to Syms[0], stacking duplicate blocks
      // above the first overload and never documenting the others (Bug A).
      Res := TDocumenter.BuildForSymbol(AStore, Sym, AOptions.Handles, AOptions.IncludeSeeAlso,
        AOptions.IncludeSince, AOptions.BaseDir, AOptions.ExtraStores, AOptions.MaxReturnCases,
        AOptions.MaxCallers, AOptions.ComplexityMin);
      if Res.Refused <> '' then
      begin
        Inc(Result.Refused);
        Writeln(ErrOutput, 'doc: ' + Res.Refused);
      end;
      if Length(Res.Edits) = 0 then Continue; // daUnchanged / daNotFound: nothing to do

      // 2.2 DOCREFRESH: --only-stale keeps only the interior of an existing fence (FenceOnlyEdits).
      if AOptions.OnlyStale then
      begin
        if not Assigned(FileLines) then FileLines:= SplitDocLines(TSourceFile.ReadAllText(AUnitFile));
        var Withheld: Boolean;
        Res.Edits:= FenceOnlyEdits(Res.Edits, FileLines, Withheld);
        if Withheld then Inc(Result.OnlyStaleWithheld);
        if Length(Res.Edits) = 0 then Continue;
        Inc(Result.DocCount);
        for E in Res.Edits do Collected.Add(E);
        Continue;
      end;

      // Facts-only filter (Stubs=False, the default): keep the edit when the
      // merged comment has a managed facts block, OR the decl already had a
      // doc-comment (daExtended / daRemoved). Drop a pure fresh
      // all-TODO-no-facts create.
      // Stubs=True keeps every create too (wired fully in a later task).
      //
      // v(ADP3 T3k, register D1): daRemoved MUST be admitted here and it is not
      // cosmetic. It is the pure-deletion action, which used to be reported as
      // daExtended -- so before D1 this test caught it by accident. A deletion
      // edit carries NO text, hence no AUTO_BEGIN fence, so HasManagedBlock is
      // False for it; had daRemoved been added without touching this line, a
      // project-wide `document --project --apply` would have silently STOPPED
      // removing decayed engine blocks while --qname kept doing it. Splitting an
      // enum value is only safe when every site that tested the old value is
      // re-decided, and this was the site where "no change needed" was wrong.
      Keep := if AOptions.Stubs then True else HasManagedBlock(Res) or (Res.Action in [daExtended, daRemoved]);

      if not Keep then Continue;

      Inc(Result.DocCount);
      for E in Res.Edits do Collected.Add(E);
    end;

    // Order aggregated edits by line DESCENDING so applying an earlier edit does
    // not shift a later declaration's line numbers. TTextEditApplier.Apply also
    // sorts back-to-front per file, so this is belt-and-suspenders determinism
    // (it also gives a stable dry-run order top-to-bottom of the file, reversed).
    Cmp := TComparer<TTextEdit>.Construct(
      function(const A, B: TTextEdit): Integer
      begin
        if A.Line < B.Line then Result := 1
        else if A.Line > B.Line then Result := -1
        else Result := 0;
      end);
    Collected.Sort(Cmp);

    Result.Edits := Collected.ToArray;
  finally
    Collected.Free;
  end;
end;

{ 1.67 COND-SEL (SPEC-COND-INDEX 4.1): a library unit the project index holds as a
  conditional copy (project_copies) is vendor source indexed with the project's
  defines. It is never documented -- not even under --document-third-party: its
  facts are shown live (hover), never written into the vendor file. Names what it
  drops, as FilterToOwnRoots does. }
function WithoutProjectCopies(const AStore: ISymbolStore; const AFiles: TArray<string>): TArray<string>;
var
  Copies : TArray<string>;
  Dropped: Integer;
begin
  Result:= AFiles;
  if (AStore = nil) or not AStore.HasProjectCopies then Exit;
  Copies:= nil;
  for var R: TProjectCopyRow in AStore.GetProjectCopies do Copies:= Copies + [ExpandFileName(R.Path)];
  if Length(Copies) = 0 then Exit;
  Result := nil;
  Dropped:= 0;
  for var F: string in AFiles do
    if MatchText(ExpandFileName(F), Copies) then Inc(Dropped)
    else Result:= Result + [F];
  if Dropped > 0 then
    Writeln(ErrOutput, Format('doc: skipped %d conditional copy(ies) of library units (project_copies): ' +
      'vendor source is never documented; hover shows their facts.', [Dropped]));
end;

class function TDocBatch.DocumentUnit(const AStore: ISymbolStore;
  const AUnitFile: string; const AOptions: TDocBatchOptions): TDocBatchResult;
begin
  try
    if Length(WithoutProjectCopies(AStore, [AUnitFile])) = 0 then Exit(Default(TDocBatchResult)); { 1.67 COND-SEL }
    { 1.52 FINDOC: `document --unit` never went through FilterToOwnRoots, so a
      vendored unit named on the command line was written although --project
      skips it (DOCAPPLY FOUND: 212/300 decls on the YADF copy). Same declaration,
      same escape hatch; the anchor comes from the index, as for lint-all. }
    if (not AOptions.DocumentThirdParty) and (AOptions.OwnAnchorDir <> '') then
    begin
      var Own: TOwnRoots:= TOwnRoots.Load(AOptions.OwnAnchorDir);
      if Own.Active and not Own.IsOurs(ExpandFileName(AUnitFile)) then
      begin
        Writeln(ErrOutput, Format('doc: %s skipped: outside the project''s ownRoots (third-party). ' +
          'Use --document-third-party to include it.', [AUnitFile]));
        Exit(Default(TDocBatchResult));
      end;
    end;
    Result:= DocumentOneUnit(AStore, AUnitFile, AOptions);
  finally
    ReleaseDocParseCaches; { Y10: see ReleaseDocParseCaches }
  end; // try
end;

// Document each file in AFiles (via DocumentUnit) and aggregate the per-file
// edits + DeclCount/DocCount sums into one TDocBatchResult. Each edit already
// carries its own file path (edits target multiple files), so the aggregate
// Edits array simply concatenates them; the caller's TTextEditApplier groups
// and sorts per file at apply time.
function AggregateOverFiles(const AStore: ISymbolStore;
  const AFiles: TArray<string>; const AOptions: TDocBatchOptions): TDocBatchResult;
var
  F            : string;
  Sub          : TDocBatchResult;
  Collected    : TList<TTextEdit>;
  E            : TTextEdit;
  ExcludedCount: Integer;
begin
  Result := Default(TDocBatchResult);
  Collected := TList<TTextEdit>.Create;
  ExcludedCount := 0;
  try
    for F in AFiles do
    begin
      // Only Delphi sources carry documentable decls; skip include files and
      // any non-.pas closure member so DocumentUnit is not asked to parse them.
      if not SameText(ExtractFileExt(F), '.pas') then Continue;
      { Counted and reported ONCE for the batch. DocumentUnit refuses an excluded
        file on its own too -- that is the guarantee, and it covers `document
        --unit`, which never comes through here -- but its per-file message would
        repeat a hundred times on a whole-project run. }
      if Assigned(AOptions.IsExcluded) and AOptions.IsExcluded(F) then
      begin
        Inc(ExcludedCount);
        Continue;
      end;
      Sub := DocumentOneUnit(AStore, F, AOptions);
      Inc(Result.DeclCount, Sub.DeclCount);
      Inc(Result.DocCount , Sub.DocCount );
      Inc(Result.AccessorsSkipped, Sub.AccessorsSkipped); // ADP1 T2
      Inc(Result.Refused, Sub.Refused); // E-DOC-REFUSE
      Inc(Result.TagsRemoved  , Sub.TagsRemoved  ); // v(ADP3 T2): --strip
      Inc(Result.BlocksRemoved, Sub.BlocksRemoved); // v(ADP3 T2): --strip
      Inc(Result.OnlyStaleWithheld, Sub.OnlyStaleWithheld); // 2.2 DOCREFRESH: --only-stale
      for E in Sub.Edits do Collected.Add(E);
    end;
    Result.Edits := Collected.ToArray;
    { Named, not silent, for the same reason FilterToOwnRoots names its skipped
      roots: a silent drop is indistinguishable from "there was nothing there",
      which is exactly how 2,300 generated lines reached vendored source without
      anyone noticing. }
    if ExcludedCount > 0 then
      Writeln(ErrOutput, Format('doc: %d file(s) skipped by exclude_paths.', [ExcludedCount]));
  finally
    Collected.Free;
    ReleaseDocParseCaches; { Y10: one release per batch, after the last unit }
  end;
end;

{ Keeps only the files the project declares as its own, and NAMES what it drops.
  A silent drop is indistinguishable from "there was nothing there", which is the
  failure shape that let the DelphiAST writes go unnoticed across several
  sessions -- so the skipped roots are reported with their file counts, exactly
  as lint-all reports them. Returns AFiles unchanged when the caller opted into
  third-party or when no declaration is active (an undeclared project keeps the
  pre-existing behaviour of its own folder, via TOwnRoots.Load's default). }
function FilterToOwnRoots(const AFiles: TArray<string>; const AAnchorDir: string;
  const AOptions: TDocBatchOptions): TArray<string>;
var
  Own    : TOwnRoots               ;
  Kept   : TList<string>           ;
  Skipped: TDictionary<string, Integer>;
  Root, F: string                  ;
  N      : Integer                 ;
begin
  Result:= AFiles;
  if AOptions.DocumentThirdParty then Exit;

  { '' = no anchor: TOwnRoots.Load reads it as inactive, every file ours. The
    callers pass an absolute folder (DocumentProject: see the Y9 note there). }
  Own:= TOwnRoots.Load(AAnchorDir);
  if not Own.Active then Exit;

  { exclude_paths is deliberately NOT checked here. It is not an ownership
    question and it must hold even when this filter bails out early (under
    --document-third-party, or with no declaration active), so it lives at the
    one place every entry point funnels through -- DocumentUnit -- rather than
    beside ownRoots. See TDocBatchOptions.IsExcluded. }
  Kept   := TList<string>.Create;
  Skipped:= TDictionary<string, Integer>.Create;
  try
    for F in AFiles do
      if Own.IsOurs(F) then
        Kept.Add(F)
      else
      begin
        { Group by the immediate parent directory so the report names a place a
          reader recognises ("C:\Projects\DelphiAST\Source -- 8 file(s)") rather
          than listing every file. }
        Root:= ExcludeTrailingPathDelimiter(ExtractFilePath(F));
        if not Skipped.TryGetValue(Root, N) then N:= 0;
        Skipped.AddOrSetValue(Root, N + 1);
      end;

    for Root in Skipped.Keys do
      Writeln(ErrOutput, Format('doc: skipped third-party root %s -- %d file(s). Use --document-third-party to include it.',
        [Root, Skipped[Root]]));

    Result:= Kept.ToArray;
  finally
    Skipped.Free;
    Kept.Free;
  end; // try
end; // function

class function TDocBatch.DocumentProject(const AStore: ISymbolStore;
  const AProjectFile: string; const AOptions: TDocBatchOptions): TDocBatchResult;
var
  ProjResolver: TProjectResolver;
  LibRoots    : TArray<string>  ;
  Resolver    : TClosureResolver;
  CR          : TClosureResult  ;
begin
  // Mirror the CLI's closure construction (selftest closure / lint-all): build
  // the library-root exclusion set from TProjectResolver, then resolve the
  // project-local compile closure. The default TClosureResolver keeps the
  // all-branch uses-scan (no per-config preprocessing needed to find the files
  // to document).
  ProjResolver := ResolveTargetStudio(AProjectFile).OpenResolver;
  try
    LibRoots := ProjResolver.MembershipLibraryRoots;
  finally
    ProjResolver.Free;
  end;

  Resolver := TClosureResolver.Create(LibRoots);
  try
    CR := Resolver.Resolve(AProjectFile, []);
  finally
    Resolver.Free;
  end;

  { OWNERSHIP, not just closure. The closure is the right answer to "what does
    this project compile" and the WRONG answer to "what may this command
    rewrite": it legitimately contains vendored third-party source. The library
    path already removes dependencies installed as libraries, but a vendored
    checkout that is merely `uses`d is not on it, so it stays in the closure and
    was being edited. `lint-all` refuses to REPORT on such code; writing to it is
    strictly worse, so both read the same declaration. }
  { ExpandFileName FIRST (1.51.1 Y9): a RELATIVE --project ("YADF.dproj", run
    from the project folder) has ExtractFilePath = '', which TOwnRoots.Load
    reads as "no anchor" -- inactive, every file ours, excludeRoots ignored,
    and vendored source written. }
  Result := AggregateOverFiles(AStore,
    FilterToOwnRoots(WithoutProjectCopies(AStore, CR.Files), ExtractFilePath(ExpandFileName(AProjectFile)), AOptions), AOptions);
end;

class function TDocBatch.DocumentAll(const AStore: ISymbolStore;
  const AOptions: TDocBatchOptions): TDocBatchResult;
var
  FileIds: TArray<Int64>;
  Id     : Int64        ;
  Path   : string       ;
  Paths  : TList<string>;
begin
  // Every distinct file in the index: enumerate file ids, resolve each to its
  // stored path (same idiom as the selftest files verb). No project scope.
  Paths := TList<string>.Create;
  try
    FileIds := AStore.GetAllFileIds;
    for Id in FileIds do
    begin
      Path := AStore.GetFilePath(Id);
      if Path <> '' then Paths.Add(Path);
    end;
    { 1.52 FINDOC: the same ownership filter as DocumentProject, anchored on
      the index's own project folder (no project file here). }
    Result := AggregateOverFiles(AStore, FilterToOwnRoots(WithoutProjectCopies(AStore, Paths.ToArray), AOptions.OwnAnchorDir, AOptions), AOptions);
  finally
    Paths.Free;
  end;
end;

{ INBOX-orm3-server-153 item 3: is AName on the declaration that starts on ALine (1-based)? A decorated
  declaration's indexed start line is its ATTRIBUTE line (`[Inject]` above `constructor Create`), so the
  attribute groups -- and the comment lines between them and the heading -- are read past first. Taking the
  attribute line for the declaration made every unit with such a member read as tampered, for ever. A
  multi-line attribute cannot be judged and counts as agreeing: no rescan on a guess. }
function DeclarationNames(const ALines: TArray<string>; ALine: Integer; const AName: string): Boolean;
const
  MAX_ATTR_LINES = 8; { as Doc.Facts.ReadDeclLine }
begin
  Result:= True;
  if not Trim(ALines[ALine - 1]).StartsWith('[') then Exit(ContainsText(ALines[ALine - 1], AName));
  var Open: string:= ''; { closer of a comment that runs over a line end }
  for var I: Integer:= ALine - 1 to Min(ALine - 1 + MAX_ATTR_LINES, High(ALines)) do
  begin
    var S: string:= SkipLeadingComments(ALines[I], Open);
    while S.StartsWith('[') do
    begin
      var GroupEnd: Integer:= SkipDeclAttributeGroup(S);
      if GroupEnd = 0 then Exit;
      S:= SkipLeadingComments(Copy(S, GroupEnd + 1, MaxInt), Open);
    end;
    if S <> '' then Exit(ContainsText(S, AName));
  end;
end;

function DocFilesDisagreeingWithSource(const AStore: ISymbolStore;
  const AFiles: TArray<string>): TArray<string>;
var
  Changed: TArray<string>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Changed:= ChangedFilePaths(AStore);
  for var F: string in AFiles do
  begin
    var Skip: Boolean:= False;
    for var C: string in Changed do
      if SameText(ExpandFileName(C), ExpandFileName(F)) then Skip:= True;
    if Skip then Continue;
    var Syms: TArray<TSymbol>:= AStore.FindSymbolsByFile(F);
    if Length(Syms) = 0 then Continue; { not indexed, or nothing public: no facts to disagree }
    if not TFile.Exists(F) then Continue; { gone from disk: no source text to compare }
    var Lines: TArray<string>:= TSourceFile.ReadAllLines(F);
    for var S: TSymbol in Syms do
    begin
      if not SameText(S.Section, 'interface') then Continue;
      if (S.Name = '') or (S.StartLine < 1) then Continue;
      if (S.StartLine > Length(Lines)) or not DeclarationNames(Lines, S.StartLine, S.Name) then
      begin
        Result:= Result + [F];
        Break;
      end;
    end;
  end;
end; // function

end.
