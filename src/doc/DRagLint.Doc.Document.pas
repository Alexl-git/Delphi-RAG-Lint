unit DRagLint.Doc.Document;

interface

uses
  System.SysUtils,
  DRagLint.Core.Model, DRagLint.Core.Interfaces,
  DRagLint.Refactor.TextEdit;

type
  /// <summary>How BuildFor/BuildForSymbol classified what it wants to do to the
  /// declaration's doc comment. daCreated = there was none, write one.
  /// daExtended = there was one and it needs repairing (delete + reinsert).
  /// daUnchanged = there is one and it is already correct (no edits).
  /// daNotFound = the symbol or its file could not be resolved.
  /// daRemoved = there was one, it was entirely engine-owned, and everything
  /// that fed it is now gone, so the right edit is a pure DELETE with nothing
  /// reinserted.</summary>
  /// <remarks>
  /// v(ADP3 T3k, register D1): daRemoved is new. A pure deletion used
  /// to report daExtended, so `document --apply` printed "extended -- 1 edit(s)"
  /// and --json said "action":"extended" for an operation that REMOVES a
  /// comment. A consumer could not tell a repair from a removal -- the two have
  /// opposite meanings for anyone deciding whether to review the diff.
  /// APPENDED, not inserted: every existing member keeps its ordinal, so
  /// nothing that persisted or compared an ordinal can shift underneath. This
  /// follows the convention T3d2 set for --strip's JSON -- additive, and stated
  /// in the contract note at the emitting site.
  /// CONTRACT CHANGE, and it is the sanctioned one for this task: the emitted
  /// action string for a deletion changes from "extended" to "removed" on both
  /// the --json and the text path. Exactly one runner pinned the old value for a
  /// genuine deletion (tests\autodoc\run_doc_p3_factsdecay.ps1, whose own header
  /// already called it "a single delete"); that expectation moved as part of
  /// this fix. Every other "extended" pin in the suite is a real repair and is
  /// untouched.
  /// EVERY consumer that tests for daExtended must decide about daRemoved
  /// explicitly. There are three, all updated: the two report sites in
  /// DRagLint.CLI.pas, and DRagLint.Doc.Batch.pas's Keep filter -- which had to
  /// admit daRemoved, because a deletion edit carries no text and therefore no
  /// managed fence, so HasManagedBlock is False for it and a batch run would
  /// otherwise have silently STOPPED removing decayed blocks.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Doc.Document.pas), DRagLint.CLI.DocActionWord (DRagLint.CLI.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocumentAction = (daCreated, daExtended, daUnchanged, daNotFound, daRemoved);

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.CLI.DoDocument (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.Doc.Batch.DocumentOneUnit (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.HasManagedBlock (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildFor/10 (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildFor/2 (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc (DRagLint.Lint.DocRules.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Doc.Batch, DRagLint.Doc.Document, DRagLint.Lint.DocRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocumentResult = record
    Action  : TDocumentAction   ;
    QName   : string            ;
    FilePath: string            ;
    Line    : Integer           ;
    Edits   : TArray<TTextEdit> ;
    /// <summary>E-DOC-REFUSE: non-empty when the declaration was left UNTOUCHED
    /// (Action = daUnchanged, no edits) because rewriting its block would have
    /// deleted `Calls:` entries the chosen index cannot see. The text names the
    /// declaration, the lost entries and the remedy.</summary>
    Refused : string            ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.DoDocDrift (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.DoDocument (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.Doc.Batch.DocumentOneUnit (DRagLint.Doc.Batch.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Doc.Batch, DRagLint.Lint.DocRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocumenter = class  // dl:ok high-response@c502 -- REVIEWED 2026-11-22 SLZ-S07: high-response measured a response set of 61 (>50), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  public
    /// <summary>Resolves AQName in the index and computes the DocInsight
    /// comment edits for its declaration. Reads the source file (ANSI) and the
    /// existing doc-comment above the decl, derives params + return from the
    /// signature, builds index-grounded facts, and merges into a managed-region
    /// comment. Action is daCreated (no prior comment), daExtended (prior
    /// comment changed), daRemoved (prior comment was entirely engine-owned and
    /// has decayed to nothing -- a pure delete), daUnchanged (identical -- no
    /// edits), or daNotFound (symbol/file missing). Edits are dry-run data; the
    /// caller applies them.</summary>
    /// <param name="AStore">Open symbol store to query; not owned. Must not be nil.</param>
    /// <param name="AQName">Fully qualified symbol name, e.g. Unit.TType.Method.</param>
    /// <param name="AHandles">The 'Catches:' knob (docs.dialog_routines / docs.max_handles), forwarded to TDocFactsBuilder.Build as-is. Required, and before the defaulted parameters, so no caller can silently render under a different dialog list than the checker grades with.</param>
    /// <param name="AIncludeSeeAlso"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AIncludeSince"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <param name="ABaseDir"><!-- drag-lint:auto type -->const string = ''</param>
    /// <param name="AExtraStores"><!-- drag-lint:auto type -->const TArray&lt;ISymbolStore&gt; = nil</param>
    /// <param name="AMaxReturnCases"><!-- drag-lint:auto type -->Integer = 20</param>
    /// <param name="AMaxCallers"><!-- drag-lint:auto type -->Integer = 5</param>
    /// <param name="AComplexityMin"><!-- drag-lint:auto type -->Integer = 10</param>
    /// <returns>The classified action plus file/line and the computed edits.</returns>
    /// <remarks>
    /// Does not write files; TTextEditApplier.Apply performs any I/O.
    /// AIncludeSeeAlso threads the --seealso opt-in into the facts builder; when
    /// False (the default overload) no &lt;seealso&gt; crefs are generated.
    /// AIncludeSince / ABaseDir thread the --since opt-in (git &lt;since&gt;
    /// date, ABaseDir = repo root); no git spawn when AIncludeSince is False.
    /// AExtraStores threads additional open index stores (e.g. other resolved
    /// --db's) into the facts builder so name-based Called-from/Used-in facts
    /// can span multiple DBs; nil/empty preserves single-store behavior.
    /// AMaxReturnCases caps the mined &lt;returns&gt; enumeration (forwarded to
    /// TDocFactsBuilder.Build as-is); default 20 matches the manifest default.
    /// AMaxCallers caps the "Called from:" list (forwarded to
    /// TDocFactsBuilder.Build as-is); default 5 matches the manifest
    /// default (v(ADP1 T1)). AComplexityMin (v(ADP2 T3)) gates the
    /// 'Complexity:' render line (forwarded to TDocRegions.MergeComment
    /// as-is, NOT to Build -- see RenderFactsBlock's remarks for why the
    /// threshold is applied at render, not compute); default 10 matches the
    /// manifest default (docs.complexity_min). Resolves AQName to Syms[0] and
    /// delegates to BuildForSymbol; when AQName is ambiguous (an overloaded
    /// method, all sharing one qualified_name) this still documents only the
    /// first-declared overload -- unchanged, existing behavior. Callers
    /// iterating actual resolved rows (e.g. one per overload) should call
    /// BuildForSymbol directly instead (see its remarks).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoDocument (DRagLint.CLI.pas), DRagLint.Doc.Document.TDocumenter.BuildFor/2 (DRagLint.Doc.Document.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Doc.Document.TDocumenter.BuildForSymbol</para>
    /// <para>Returns: Default(TDocumentResult)</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildForSymbol"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildFor"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.ExistingDocFor"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BuildFor(const AStore: ISymbolStore; const AQName: string;
      const AHandles: TDocHandlesOptions;
      AIncludeSeeAlso: Boolean; AIncludeSince: Boolean = False;
      const ABaseDir: string = ''; const AExtraStores: TArray<ISymbolStore> = nil;
      AMaxReturnCases: Integer = 20; AMaxCallers: Integer = 5; AComplexityMin: Integer = 10): TDocumentResult; overload;
    /// <summary>Back-compat overload: BuildFor with no doc-source opt-ins
    /// (AIncludeSeeAlso = False, AIncludeSince = False) and the BUILT-IN
    /// 'Catches:' options -- no production caller uses it; a manifest-driven
    /// verb must call the full overload.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TDocumentResult -- Observed: BuildFor(AStore,
    /// AQName, TDocHandlesOptions.Defaults, False).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Core.Model.TDocHandlesOptions.Defaults, DRagLint.Doc.Document.TDocumenter.BuildFor/10</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Core.Model.TDocHandlesOptions.Defaults"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildFor"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildForSymbol"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.ExistingDocFor"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BuildFor(const AStore: ISymbolStore; const AQName: string): TDocumentResult; overload;
    /// <summary>Computes the DocInsight comment edits for an ALREADY-RESOLVED
    /// symbol ASym: builds index-grounded facts, scans the existing doc-comment
    /// above ASym's OWN declaration line, and merges into a managed-region
    /// comment -- the same logic BuildFor(AQName) runs after it resolves a
    /// qualified name to Syms[0]. Public so a caller iterating actual TSymbol
    /// ROWS (e.g. TDocBatch.DocumentUnit, once per overload) can document each
    /// row's own declaration; calling BuildFor(Sym.QualifiedName) instead would
    /// re-resolve every overload back onto the SAME first-declared symbol
    /// (they all share one qualified_name), stacking duplicate blocks above it
    /// and documenting the others never -- see adp1-bugA-brief.md.</summary>
    /// <param name="AStore">Open symbol store to query; not owned. Must not be nil.</param>
    /// <param name="ASym">The already-resolved symbol to document (its own file/line).</param>
    /// <param name="AHandles">The 'Catches:' knob; same meaning as on BuildFor's full overload.</param>
    /// <param name="AIncludeSeeAlso"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <param name="AIncludeSince"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <param name="ABaseDir"><!-- drag-lint:auto type -->const string = ''</param>
    /// <param name="AExtraStores"><!-- drag-lint:auto type -->const TArray&lt;ISymbolStore&gt; = nil</param>
    /// <param name="AMaxReturnCases"><!-- drag-lint:auto type -->Integer = 20</param>
    /// <param name="AMaxCallers"><!-- drag-lint:auto type -->Integer = 5</param>
    /// <param name="AComplexityMin"><!-- drag-lint:auto type -->Integer = 10</param>
    /// <returns>The classified action plus file/line and the computed edits.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// Does not write files; TTextEditApplier.Apply performs any I/O.
    /// AIncludeSeeAlso / AIncludeSince / ABaseDir / AExtraStores /
    /// AMaxReturnCases / AMaxCallers / AComplexityMin have the same meaning as
    /// on BuildFor's full overload (see its remarks). Result.QName is
    /// ASym.QualifiedName.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Batch.DocumentOneUnit (DRagLint.Doc.Batch.pas), DRagLint.Doc.Document.TDocumenter.BuildFor/10 (DRagLint.Doc.Document.pas), DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas), DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc (DRagLint.Lint.DocRules.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Document.CommentLinesContain, DRagLint.Doc.Document.CommentLinesEqual, DRagLint.Doc.Document.CommentLinesIndentEqual, DRagLint.Doc.Document.CommentRunStartAbove, DRagLint.Doc.Document.DlMarkerRunStart, DRagLint.Doc.Document.ExtractSourceSpan, DRagLint.Doc.Document.FindDocRegionAbove (+38 more)</para>
    /// <para>Returns: Default(TDocumentResult)</para>
    /// <para>Complexity: 38 (cyclomatic, outer body), 611 lines (full implementation)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Document.CommentLinesContain"/>
    /// <seealso cref="DRagLint.Doc.Document.CommentLinesEqual"/>
    /// <seealso cref="DRagLint.Doc.Document.CommentLinesIndentEqual"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BuildForSymbol(const AStore: ISymbolStore; const ASym: TSymbol;
      const AHandles: TDocHandlesOptions;
      AIncludeSeeAlso: Boolean = False; AIncludeSince: Boolean = False;
      const ABaseDir: string = ''; const AExtraStores: TArray<ISymbolStore> = nil;
      AMaxReturnCases: Integer = 20; AMaxCallers: Integer = 5; AComplexityMin: Integer = 10): TDocumentResult;
    /// <summary>Resolves AQName and returns the DocInsight comment CURRENTLY on
    /// its declaration (scanned live from the source file, ANSI), plus the
    /// resolved symbol. AFound is False (and the outputs are Default) when the
    /// symbol is not in the index or its file is missing; AHasDoc is False when
    /// no comment sits above the decl. Used by the doc-drift diagnostic to feed
    /// TDocDrift.Analyze with the on-disk doc. Reads only; writes nothing.</summary>
    /// <param name="AStore">Open symbol store; not owned. Must not be nil.</param>
    /// <param name="AQName">Fully qualified symbol name.</param>
    /// <param name="ASym">OUT: the resolved symbol (Default when not found).</param>
    /// <param name="AFound">OUT: True when the symbol + its file were resolved.</param>
    /// <param name="AHasDoc">OUT: True when a doc-comment was found above the decl.</param>
    /// <returns>The parsed on-disk doc (Default/empty when AHasDoc is False).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoDocDrift (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol</para>
    /// <para>Returns: Default(TParsedDoc); ExistingDocForSymbol(AStore, ASym, AFound, AHasDoc)</para>
    /// <para>Mutates: ASym (out), AFound (out), AHasDoc (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildFor"/>
    /// <seealso cref="DRagLint.Doc.Document.TDocumenter.BuildForSymbol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ExistingDocFor(const AStore: ISymbolStore; const AQName: string;
      out ASym: TSymbol; out AFound: Boolean; out AHasDoc: Boolean): TParsedDoc;
    /// <summary>ExistingDocFor for an ALREADY-RESOLVED symbol row: the doc-comment
    /// currently above ASym's OWN declaration line.</summary>
    /// <param name="AStore">Open symbol store; not owned. Must not be nil.</param>
    /// <param name="ASym">The symbol row whose declaration to read above.</param>
    /// <param name="AFound">OUT: True when ASym's file exists on disk.</param>
    /// <param name="AHasDoc">OUT: True when a doc-comment was found above the decl.</param>
    /// <returns>The parsed on-disk doc (Default/empty when AHasDoc is False).</returns>
    /// <remarks>
    /// Use this, not ExistingDocFor, whenever the caller already holds
    /// the row. A name lookup returns the FIRST row, and overloads share one
    /// qualified name: doc-drift's --fix resolved both overloads of a pair to
    /// overload 1, emitted two delete+insert pairs over its span, and the second
    /// delete removed overload 1's DECLARATION (9 lines lost on the
    /// convrules-editor, 2026-09-29). BuildForSymbol is the matching writer.
    /// Reads only; writes nothing.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Document.TDocumenter.ExistingDocFor (DRagLint.Doc.Document.pas), DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas), DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Doc.Document.FindDocRegionAbove, DRagLint.Doc.Document.LoadExistingDocFile, DRagLint.Doc.Document.RegionGluedToCode, DRagLint.Doc.Document.SharesDeclLine, DRagLint.Parser.DocComments.TDocCommentParser.Dispatch, TDocCommentKind</para>
    /// <para>Returns: Default(TParsedDoc); TDocCommentParser.Dispatch(Region)</para>
    /// <para>Mutates: AFound (out), AHasDoc (out)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Doc.Document.FindDocRegionAbove"/>
    /// <seealso cref="DRagLint.Doc.Document.LoadExistingDocFile"/>
    /// <seealso cref="DRagLint.Doc.Document.RegionGluedToCode"/>
    /// <seealso cref="DRagLint.Doc.Document.SharesDeclLine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ExistingDocForSymbol(const AStore: ISymbolStore; const ASym: TSymbol;
      out AFound: Boolean; out AHasDoc: Boolean): TParsedDoc;
  end;

/// <summary>How often TDocumenter.ExistingDocForSymbol read a file, for the DRAGLINT_PROFILE
/// doc-drift breakdown (PERF3.1, 1.62).</summary>
/// <returns>'&lt;reads&gt; file read(s) for &lt;calls&gt; decl(s)' since the process started.</returns>
/// <remarks>
/// Diagnostic only; thread-safe (reads the two counters under the memo lock).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: Format('%d file read(s) for %d decl(s)', [GExistingDocReads, GExistingDocCalls])</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExistingDocFileReads: string;

/// <summary>Forgets the one-file existing-doc memo, keyed by the store's address, path and stamp.</summary>
/// <remarks>
/// 1.66 INPROC: a store of another index at the same address read the old store's symbol lines; DRagLint.CLI.Run calls this after every command. Thread-safe (GExistingDocLock).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Run (DRagLint.CLI.pas)</para>
/// <para>Calls: System.SysUtils.FreeAndNil</para>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ResetExistingDocMemo;

/// <summary>Writes the one stderr summary of the caller edges skipped since the last call (an unverified
/// edge whose receiver has an unrelated type), then forgets them; no output when none was skipped.</summary>
/// <remarks>
/// 1.66 TAILS166-D: called at the end of every DRagLint.CLI.Run (and still at finalization, which then
/// finds nothing). It used to run ONLY at finalization, so an in-process host (DLTester) got the note at its own
/// exit instead of in the Run's stderr. Not thread-safe against a Run in flight (one Run at a time).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Run (DRagLint.CLI.pas), DRagLint.Doc.Document.finalization (DRagLint.Doc.Document.pas)</para>
/// <para>Calls: System.SysUtils.Format/2, Writeln</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReportSkippedCallers;

implementation

uses
  System.Math,
  System.IOUtils, System.Generics.Collections,
  DRagLint.Doc.Facts, DRagLint.Doc.Regions, // dl:unit DRagLint.Doc.Regions accepted -- AUTO_BEGIN/AUTO_END/AUTO_MARK are the managed-block fence TDocRegions writes and parses; every reader and writer of a block must share them (B-33 item 1)
  DRagLint.Parser.DocComments, DRagLint.Refactor.DocStub,
  DRagLint.Doc.SharedFacts, DRagLint.Doc.SharedWiring, DRagLint.Doc.Harvest;

{ C14: the caller edges TDocFactsBuilder refused this RUN (see
  TDocFacts.SkippedCallers), reported as ONE stderr line when the unit
  finalizes -- not one line per edge, which flooded `document` and
  `doc-drift --fix` (and `lint`, whose doc rules build the same facts) on a
  large unit. Only the count and the first few are kept. Guarded by a monitor:
  the doc lint rules may run on several threads. }
const
  SKIPPED_CALLER_SAMPLES = 3; { how many refused edges the summary names }
var
  GSkippedLock   : TObject;
  GSkippedCount  : Integer;
  GSkippedSamples: TArray<string>;

procedure NoteSkippedCallers(const AQName: string; const ASkips: TArray<string>);
begin
  if Length(ASkips) = 0 then Exit;
  TMonitor.Enter(GSkippedLock);
  try
    for var Skip in ASkips do
    begin
      Inc(GSkippedCount);
      if Length(GSkippedSamples) < SKIPPED_CALLER_SAMPLES then
        GSkippedSamples:= GSkippedSamples + [AQName + ' <- ' + Skip];
    end;
  finally
    TMonitor.Exit(GSkippedLock);
  end;
end;

procedure ReportSkippedCallers;
var
  More: string;
begin
  if GSkippedCount = 0 then Exit;
  More:= if GSkippedCount > Length(GSkippedSamples) then Format('; (+%d more)', [GSkippedCount - Length(GSkippedSamples)]) else '';
  Writeln(ErrOutput, Format('drag-lint: note: skipped %d unverified caller edge(s) whose receiver has an unrelated type: %s%s',
    [GSkippedCount, string.Join('; ', GSkippedSamples), More]));
  GSkippedCount  := 0;
  GSkippedSamples:= nil;
end;

// Splits S into lines (normalizing CRLF/CR -> LF first), Trims each line, and
// drops trailing empty lines. Used to compare the current source-comment span
// against the merged comment apples-to-apples: BOTH sides are /// -prefixed
// source lines, so a per-line Trim neutralizes source indentation vs the
// prefix's trailing space and leaves the identical /// bodies aligned. Interior
// blank lines are preserved (only TRAILING empties are dropped) so a genuine
// structural difference is not masked.
function NormalizeCommentLines(const S: string): TArray<string>;
var
  Norm : string        ;
  Parts: TArray<string>;
  Last : Integer       ;
  I    : Integer       ;
begin
  Norm := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  Norm := StringReplace(Norm, #13, #10, [rfReplaceAll]);
  Parts:= Norm.Split([#10]);
  for I:= 0 to High(Parts) do
    Parts[I]:= Trim(Parts[I]);
  // Drop trailing empty lines (do NOT drop interior blanks).
  Last:= High(Parts);
  while (Last >= 0) and (Parts[Last] = '') do Dec(Last);
  SetLength(Result, Last + 1);
  for I:= 0 to Last do Result[I]:= Parts[I];
end;

// v(ADP3 T3g): the SAME line splitting and trailing-blank drop as
// NormalizeCommentLines, but every retained line is returned RAW (untrimmed),
// so leading whitespace is readable. Pairs with NormalizeCommentLines INDEX
// FOR INDEX -- same input gives the same count, because the drop rule is
// character-identical (a whitespace-only trailing line is dropped by BOTH; it
// is Trim(...) = '' either way). That pairing is what lets the indentation
// compare below be read as a refinement of the body compare rather than as a
// second, differently-shaped notion of "the lines" that could disagree about
// which line is which.
//
// v(ADP3 T3d2, item 6 -- EVALUATED, DECLINED): this body provably equals
// NormalizeCommentLines(S) = Map(Trim, RawCommentLines(S)) -- same #13#10/#13
// normalization, same Split, same Trim(line)='' trailing-blank predicate,
// differing only in whether the KEPT lines come back trimmed or raw. A
// collapse is intentionally NOT done here: the only way to share the split +
// trailing-blank-index logic is to change NormalizeCommentLines's own body
// (e.g. split it into "compute Parts/Last" + "trim and return"), and this
// file regressed three consecutive review rounds on exactly this kind of
// shared-helper change. The T3g reviewer who first flagged the duplication
// called touching NormalizeCommentLines here "a defensible thing to
// decline" -- the blast radius of leaving it duplicated is bounded, because
// every comparator call site below feeds BOTH its arguments through the SAME
// one of these two functions, never a mix: CommentLinesEqual and
// CommentLinesContain always get a NormalizeCommentLines(...) pair,
// CommentLinesIndentEqual always gets a RawCommentLines(...) pair. A drift
// between the two helpers would show an equality check silently agreeing
// with itself on both sides, never a cross-function mismatch that could
// point a repair or fresh-insert guard at the wrong verdict. If a future
// change needs to touch NormalizeCommentLines anyway, collapsing this one
// into it then is fine -- just don't do it FOR this reason alone.
function RawCommentLines(const S: string): TArray<string>;
var
  Norm : string        ;
  Parts: TArray<string>;
  Last : Integer       ;
  I    : Integer       ;
begin
  Norm := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  Norm := StringReplace(Norm, #13, #10, [rfReplaceAll]);
  Parts:= Norm.Split([#10]);
  Last := High(Parts);
  while (Last >= 0) and (Trim(Parts[Last]) = '') do Dec(Last);
  SetLength(Result, Last + 1);
  for I:= 0 to Last do Result[I]:= Parts[I];
end;

// v(ADP3 T3g): the leading whitespace run of S -- spaces and TABS only, in
// the order they appear, copied verbatim. Not Length(S) - Length(TrimLeft(S)):
// that would count any whitespace character, and it answers with a LENGTH,
// which cannot tell one tab from one space. A project indented with tabs must
// still be indented with tabs after `document --apply` touches it, so the
// characters themselves are the answer, never a width.
function LeadingWhitespace(const S: string): string;
var
  I: Integer;
begin
  I:= 1;
  while (I <= Length(S)) and ((S[I] = ' ') or (S[I] = #9)) do Inc(I);
  Result:= Copy(S, 1, I - 1);
end;

// True when the normalized line sequences are identical (same count, each line
// exactly equal). Exact '=' (not SameText): Merged is deterministic and both
// sides come from /// -prefixed source, so casing never varies -- exact compare
// gives the tighter idempotency guarantee.
function CommentLinesEqual(const A, B: TArray<string>): Boolean;
var
  I: Integer;
begin
  if Length(A) <> Length(B) then Exit(False);
  for I:= 0 to High(A) do
    if A[I] <> B[I] then Exit(False);
  Result:= True;
end;

// v(ADP3 T3g): True when A and B agree, line for line, on the LEADING
// WHITESPACE run alone -- the exact characters, so one tab and one space are
// DIFFERENT indentation, never interchangeable. Deliberately narrower than a
// raw string compare: it is called only once CommentLinesEqual has already
// established that the trimmed bodies match, and at that point the only
// difference a raw compare could still find is per-line leading OR TRAILING
// whitespace. Trailing whitespace is not this task's business -- rewriting a
// file to strip a stray trailing space is churn `document --strip` can never
// undo (there is no marker saying the engine did it), and the same argument
// the single-line-remarks fix already makes applies here. So the compare is
// scoped to exactly the thing that is wrong: the indentation.
//
// A length mismatch answers False, which routes the caller to the replace.
// Unreachable in practice -- CommentLinesEqual has already matched the counts
// and RawCommentLines drops the same trailing lines NormalizeCommentLines does
// -- but the safe direction for an impossible input is to re-emit the block
// the engine can prove correct, not to declare an unexamined one already fine.
function CommentLinesIndentEqual(const A, B: TArray<string>): Boolean;
var
  I: Integer;
begin
  if Length(A) <> Length(B) then Exit(False);
  for I:= 0 to High(A) do
    if LeadingWhitespace(A[I]) <> LeadingWhitespace(B[I]) then Exit(False);
  Result:= True;
end;

// v(ADP3 T3b review round 4, CRITICAL): True when AInner's line sequence
// occurs as a CONTIGUOUS run anywhere inside AOuter's. Deliberately
// CONTAINMENT rather than CommentLinesEqual's whole-sequence equality -- the
// shape this answers for is a comment region that holds the author's OWN
// line(s) PLUS an already-written, verbatim copy of exactly what the engine is
// about to insert below them, so the two sequences can NEVER be equal, only
// nested. Both sides come from NormalizeCommentLines, so both are per-line
// Trimmed /// source lines and the compare is exact (never SameText -- see
// CommentLinesEqual's own comment for why). An empty AInner answers False
// (fail OPEN: "not already present", so the caller inserts) -- unreachable in
// practice, since an empty Merged exits BuildForSymbol long before either
// branch, but the safe default is to preserve the pre-guard behaviour rather
// than to suppress an edit on a degenerate input.
function CommentLinesContain(const AOuter, AInner: TArray<string>): Boolean;
var
  I: Integer;
  J: Integer;
begin
  if Length(AInner) = 0 then Exit(False);
  if Length(AInner) > Length(AOuter) then Exit(False);
  for I:= 0 to Length(AOuter) - Length(AInner) do
  begin
    Result:= True;
    for J:= 0 to High(AInner) do
      if AOuter[I + J] <> AInner[J] then
      begin
        Result:= False;
        Break;
      end;
    if Result then Exit;
  end;
  Result:= False;
end;

// v(ADP3 T3b review round 4, CRITICAL): the source lines of the 1-based,
// inclusive span [AStartLine..AEndLine] of ASrc, joined with #10, clamped so
// an EndLine past EOF cannot index out of range. Lifted verbatim out of the
// repair branch's own inline loop so BOTH idempotency guards -- the repair
// path's long-standing CommentLinesEqual compare and round 4's new
// fresh-path CommentLinesContain compare -- read the current on-disk comment
// through the SAME extraction. Two independent copies of this could drift and
// leave one of the two guards silently wrong about what is already on disk,
// which is precisely the "agrees only by convention" class of defect this
// task's earlier rounds were pulled up on. Semantics preserved exactly,
// including the leading-blank-line quirk: the #10 separator is only prepended
// once Result is non-empty, so a span whose FIRST line is blank drops that
// blank rather than emitting a leading separator.
function ExtractSourceSpan(const ASrc: string; AStartLine, AEndLine: Integer): string;
var
  Lines: TArray<string>;
  Ix   : Integer       ;
begin
  Result:= '';
  Lines := ASrc.Replace(#13#10, #10, [rfReplaceAll]).Replace(#13, #10, [rfReplaceAll]).Split([#10]);
  for Ix:= AStartLine to AEndLine do
    if InRange(Ix, 1, Length(Lines)) then
    begin
      if Result <> '' then Result:= Result + #10;
      Result:= Result + Lines[Ix - 1];
    end;
end;

// v(2026-08-13): first line of the contiguous COMMENT-or-BLANK run immediately
// above ADeclLine; ADeclLine itself when the line above is neither.
//
// Exists for ONE caller: the duplicate-insert guard. FindDocRegionAbove
// associates a comment with a declaration through DocRegionInGapWindow, whose
// AAllowGap is 1 "everywhere today" -- so the window is
// [DeclLine-2, DeclLine-1] and a block separated from its declaration by TWO
// blank lines is invisible.
//
// MEASURED on real committed source (YADF.Groups.pas): the facts block ends at
// line 62, `TGroup = class` is at 65, window = [63,64]. FindDocRegionAbove
// returns nothing, Existing.StartLine stays 0, the CommentLinesContain guard
// below is skipped for want of a region, and the block is inserted AGAIN. That
// file already carries TWO identical <remarks> blocks in committed source, and
// a dry run proposes a THIRD ("insert after line 64"). Every run adds one --
// this is the mechanism behind INBOX-autodoc-not-idempotent-on-yadf's
// "54 pending edits after a full apply".
//
// Deliberately NOT fixed by raising AAllowGap: that constant is shared by the
// indexer, harvest, facts and strip, and widening it changes which declaration
// a comment BELONGS to everywhere at once -- a semantic change, with the
// obvious risk of attaching a comment to the wrong declaration. Widening only
// the guard changes nothing about association: it can only ever SUPPRESS a
// duplicate insert, never move, delete or re-target a comment.
function CommentRunStartAbove(const ASrc: string; ADeclLine: Integer): Integer;
var
  L: Integer;
  T: string;
begin
  Result:= ADeclLine;
  L     := ADeclLine - 1;
  while L >= 1 do
  begin
    T:= Trim(ExtractSourceSpan(ASrc, L, L));
    if (T = '') or (Copy(T, 1, 2) = '//') or (Copy(T, 1, 1) = '{')
       or (Copy(T, 1, 2) = '(*') then
    begin
      Result:= L;
      Dec(L);
    end
    else Break;
  end;
end;

// First line of the run of own-line `// dl:` markers directly above ADeclLine
// (ADeclLine itself when there is none). A generated doc block is inserted
// ABOVE this run so a marker stays adjacent to its method (defect B).
function DlMarkerRunStart(const ASrc: string; ADeclLine: Integer): Integer;
var
  L: Integer;
begin
  Result:= ADeclLine;
  L     := ADeclLine - 1;
  while (L >= 1) and IsDlMarkerLine(ExtractSourceSpan(ASrc, L, L)) do
  begin
    Result:= L;
    Dec(L);
  end;
end;

// v(1.20.6 T5): Src split into physical lines for EffectiveDocIndent. The
// documenter runs once per symbol over the SAME unit text, so the split is
// cached per thread and reused while the text is identical (a string compare:
// pointer, length, then one memcmp -- far cheaper than re-splitting and
// re-allocating every line per symbol). A different text, e.g. after an apply
// rewrote the file, never matches, so the cache cannot go stale.
threadvar
  GSplitSrc  : string;  // dl:ok threadvar-managed@28cb -- v167 LOOPZERO-DL: bounded per-thread split cache (one source text per thread, replaced on the next call); see the comment above the threadvar block
  GSplitLines: TArray<string>;  // dl:ok threadvar-managed@f1e6 -- v167 LOOPZERO-DL: bounded per-thread split cache (one source text per thread, replaced on the next call); see the comment above the threadvar block

function SourceLines(const ASrc: string): TArray<string>;
begin
  if (GSplitLines = nil) or (GSplitSrc <> ASrc) then
  begin
    GSplitLines:= ASrc.Split([#10]);
    GSplitSrc  := ASrc;
  end;
  Result:= GSplitLines;
end;
// v(PHASE A2): arms TTextEditApplier's stale-anchor guard on one doc edit.
//
// EVERY coordinate in a doc edit is derived from ASym.StartLine, and that number
// comes from the STORE -- a snapshot that goes stale the moment anything writes
// to the file. Two `document --qname --apply` runs against two members of one
// class is enough: the first insert pushes the second declaration down, the
// store still says where it USED to be, and that coordinate now points into the
// middle of the block just written. Filed as
// docs\INBOX-document-qname-second-apply-nests-block-on-stale-anchor.md; the
// result was two <remarks> opens, one member's facts inside the other's block,
// the second member left undocumented, and exit 0.
//
// The anchor is the DECLARATION line, and the name is what must still be on it.
// Both edits of the repair pair (the delete of the old span and the insert of
// the merged one) get the SAME anchor deliberately: the applier validates the
// whole file's edits against one pre-mutation snapshot, so a stale pair is
// dropped together and can never half-apply into a delete with no replacement.
//
// NOT a second verification path -- the check itself lives in
// TTextEditApplier.AnchorIsValid, beside the tekReplaceInLine guard that already
// fixed this same root cause for the `unused-local` and naming fixers. This
// function only supplies what to verify.
procedure StampAnchor(var AEdit: TTextEdit; const ASym: TSymbol);
begin
  AEdit.ExpectLine:= ASym.StartLine;
  AEdit.ExpectText:= ASym.Name;
  // A symbol with no short name (never observed, but the store is external
  // input) would arm a guard that can never pass and would silently stop the
  // verb writing anything. Leave it unguarded instead -- exactly the historic
  // behaviour -- rather than fail closed on a case that is not the defect.
  if Trim(AEdit.ExpectText) = '' then AEdit.ExpectLine:= 0;
end;

// v(ADP3 T3 review round 3, Regression 2): looks ahead from AOpenIx (which
// Lines[AOpenIx] trims to exactly '<remarks>') for a matching '</remarks>'
// line. Returns True (with ACloseIx set to that line's index) only when the
// span strictly between them contains nothing but blank lines plus one or
// more well-formed, SEQUENTIAL AUTO_BEGIN..AUTO_END fences (each fully
// closed before the next opens) -- the shape(s) TDocRegions.MergeComment
// emits for a facts-only remarks (no hand prose; see its own remarks-
// emission comment). Returns False (ACloseIx = -1) for anything else: no
// closing tag found in the region at all, no fence found, a nested or
// overlapping BEGIN (a second BEGIN before the first's END), OR any other
// non-blank content alongside the fence -- a <remarks> that mixes
// hand-written prose in with the facts fence must NOT be swept up by this
// exemption (that prose line still has to earn ownership on its own merits
// via RegionFullyEngineOwned's ordinary per-line AUTO_MARK check). A bare
// hand-written empty '<remarks></remarks>' (no fence at all) also correctly
// returns False here: SawFence never becomes True, so there is nothing
// engine-authored to justify exempting the wrapper -- fail CLOSED when
// there is nothing to prove ownership, the same principle Regression 3
// applies to a malformed fence below.
//
// v(ADP3 T3d2 D10): this header used to say the span must hold "exactly
// one" fence, which underclaimed what the loop below actually accepts; the
// code was already correct; only the header was not.
function IsFenceOnlyRemarksSpan(const Lines: TArray<string>; AOpenIx: Integer;
  out ACloseIx: Integer): Boolean;
var
  J       : Integer;
  SawFence: Boolean;
  SawOther: Boolean;
  InFence : Boolean;
begin
  SawFence:= False;
  SawOther:= False;
  InFence := False;
  J:= AOpenIx + 1;
  while J <= High(Lines) do
  begin
    if Trim(Lines[J]) = '</remarks>' then
    begin
      ACloseIx:= J;
      Exit((not InFence) and SawFence and (not SawOther));
    end;
    if Trim(Lines[J]) = '' then
    begin
      Inc(J);
      Continue;
    end;
    if Pos(AUTO_BEGIN, Lines[J]) > 0 then
    begin
      if InFence then SawOther:= True; // nested/duplicate BEGIN -- ambiguous, do not exempt
      InFence := True;
      SawFence:= True;
      Inc(J);
      Continue;
    end;
    if Pos(AUTO_END, Lines[J]) > 0 then
    begin
      InFence:= False;
      Inc(J);
      Continue;
    end;
    if not InFence then SawOther:= True; // hand-written prose alongside the fence
    Inc(J);
  end;
  ACloseIx:= -1;
  Result:= False; // no closing '</remarks>' found anywhere in the region
end;

// v(ADP3 T3 review round 2, Finding 3; round 3, Regressions 2 and 3): true
// when EVERY line of ARawText (the EXISTING doc region's raw content -- one
// entry per source /// line, /// prefix already stripped by
// TDocCommentScanner) is engine-owned: it carries AUTO_MARK, it lies within a
// well-formed AUTO_BEGIN..AUTO_END fence (inclusive of the fence lines
// themselves), or it is one half of a fence-only '<remarks>'/'</remarks>'
// wrapper (IsFenceOnlyRemarksSpan); a blank interior line carries no content
// either way and is skipped. Gates BuildForSymbol's empty-merge delete branch
// over the RAW region instead of a field-by-field TParsedDoc whitelist
// (Exceptions/ExampleText/SeeAlso/SinceText/Deprecated): a whitelist is
// correct only by ENUMERATION -- any tag type the PARSER does not even model
// (<value>, <typeparam>, <para>, <code>, <list>, <permission>,
// <inheritdoc/>, ...) would still be silently destroyed. Testing the raw
// text directly needs no such list and no future maintenance as new tag
// types appear: an unrecognized, unmarked, non-fence line is by definition
// NOT engine-owned, so it correctly blocks the delete, regardless of whether
// the parser has ever heard of the tag it came from.
//
// Round 3, Regression 2: the engine's own '<remarks>'/'</remarks>' wrapper
// line (TDocRegions.MergeComment's remarks emission -- see its comment)
// carries no AUTO_MARK of its own and is NOT inside the fence it encloses
// (the fence starts on the line AFTER '<remarks>' and ends on the line
// BEFORE '</remarks>'), so the pre-round-3 per-line loop below always
// rejected a WHOLLY engine-authored, facts-only remarks region on its own
// wrapper tags -- meaning such a region could never satisfy this guard, so a
// DECAYED one (source changed, the fact it asserts is now false) was never
// refreshed or deleted and sat on disk asserting a stale fact permanently.
// IsFenceOnlyRemarksSpan resolves this narrowly: only a '<remarks>' whose
// span encloses NOTHING but one or more well-formed, sequential fences is
// exempted (both wrapper lines skipped as a unit); a '<remarks>' sharing its
// span with hand-written prose is NOT exempted, and that prose line still
// fails the ordinary AUTO_MARK check on its own, so the overall verdict is
// unaffected there -- this exemption only changes the answer for the
// fence-only case. (v(ADP3 T3d2 D10): "one" corrected to "one or more,
// sequential" here to match the same fix at IsFenceOnlyRemarksSpan's own
// header above -- see that comment for the full trace of why.)
//
// Round 3, Regression 3: an AUTO_BEGIN that never reaches a matching
// AUTO_END within the region now FAILS CLOSED (Exit(False) immediately)
// instead of the old fail-OPEN behaviour, where a bare InFence flag was set
// and never reset, silently treating every remaining line through EOF --
// including real hand-written prose -- as "fenced" and therefore engine-
// owned. Mirrors DRagLint.Doc.Strip.pas's StripRegion, which already treats
// this exact malformed shape (BEGIN with no END in the searched range) as
// "leave alone" rather than guessing; a stray AUTO_END with no opening
// AUTO_BEGIN is symmetrically ambiguous and also fails closed. A guard whose
// entire purpose is protecting hand-written source must fail closed on
// anything ambiguous, not open.
function RegionFullyEngineOwned(const ARawText: string): Boolean;
var
  Lines  : TArray<string>;
  L      : string        ;
  I, J   : Integer        ;
  CloseIx: Integer        ;
begin
  Lines:= ARawText.Split([sLineBreak, #10, #13]);
  I:= 0;
  while I <= High(Lines) do
  begin
    L:= Lines[I];
    if Trim(L) = '' then
    begin
      Inc(I);
      Continue;
    end;
    if (Trim(L) = '<remarks>') and IsFenceOnlyRemarksSpan(Lines, I, CloseIx) then
    begin
      I:= CloseIx + 1; // fence-only remarks wrapper, consumed as a unit
      Continue;
    end;
    if L.Contains(AUTO_BEGIN) then
    begin
      J:= I;
      while (J <= High(Lines)) and (Pos(AUTO_END, Lines[J]) = 0) do Inc(J);
      if J > High(Lines) then Exit(False); // unterminated fence -- fail closed, see header comment
      I:= J + 1; // whole fence, inclusive
      Continue;
    end;
    if L.Contains(AUTO_END) then Exit(False); // stray END with no opening BEGIN -- ambiguous, fail closed
    { AUTO_EXC counts as engine-owned here, and it has to be searched for
      EXPLICITLY: it is deliberately not a superstring of AUTO_MARK, so a line
      carrying only the mined-raise marker scores Pos(AUTO_MARK) = 0 and would
      fail the region closed. That is precisely the trap AUTO_TYPE's own header
      records ("without this, every typed <param> survived --strip"), and it
      showed up here as a comment whose ONLY content was a mined <exception>
      surviving after its `raise` was deleted -- the tag froze instead of being
      removed, which is the behaviour ruling D-4's emptiness test used to give
      for free. }
    { AUTO_SUM (v(SESSION 74)) joins the list for exactly the reason the block
      above gives for AUTO_EXC: it is deliberately not a superstring of
      AUTO_MARK either, so a comment whose only content is a harvested
      <summary> would otherwise score Pos(AUTO_MARK) = 0 and fail closed. }
    if (not L.Contains(AUTO_MARK)) and (not L.Contains(AUTO_EXC))
       and (not L.Contains(AUTO_SUM)) then Exit(False);
    Inc(I);
  end;
  Result:= True;
end;

// Returns the TDocCommentRegion immediately preceding ASymStartLine (EndLine in
// [SymStartLine - 1 - AllowGap, SymStartLine - 1]), REJECTING that candidate
// when another declaration's StartLine sits strictly BETWEEN the region and
// ASymStartLine (Best.EndLine < L < ASymStartLine for some L in
// ASymStartLines) -- such a region belongs to the INTERVENING declaration,
// not this one. Without this check, two back-to-back declarations with no
// blank line between them (A documented, B immediately after) both matched
// A's doc-comment against the line-distance window alone, so `document
// --apply` treated A's block as B's *existing* doc and rewrote/duplicated it
// -- corrupting A's comment and stamping A's prose onto B (see
// adp2-docregion-fix-report.md). ASymStartLines must be sorted ascending
// (every symbol's StartLine in the file, including ASymStartLine's own); the
// scan below early-exits once L >= ASymStartLine, keeping the cost bounded
// even on files with many symbols. A region separated from ASymStartLine by
// only blank lines (no intervening declaration) is unaffected -- blank lines
// are never symbol start-lines. When ACaptureLoose is False, loose regions
// are skipped. Sentinel: Result.Kind = TDocCommentKind(-1) means none found.
// Mirrors DRagLint.Core.Indexer.FindDocRegionAbove (which is implementation-
// only there); kept local so this unit does not pull in Indexer.
// v(ADP3 T3j review round 1): the two copies are no longer independent
// reimplementations -- both now delegate the actual decision to
// DRagLint.Core.Model's DocRegionInGapWindow + NoDeclarationInGap, which
// DRagLint.Doc.Strip's `--strip` path reads as well. Only the region-selection
// loop is duplicated; the PREDICATE has a single declaration. That is the point:
// the T3j defect (register S1) was a third copy of this window that omitted the
// guard while a comment claimed it matched.
// v(session 73): narrows a STACKED region to its TRAILING doc block.
//
// TDocCommentScanner merges every run of adjacent /// lines into ONE region
// (MergeAdjacentSameKind), so two complete doc blocks written back to back with
// no blank line between them arrive here as a single region. Attributing all of
// it to the declaration below means regenerating DELETES the other block: that
// is the 128-authored-lines-across-20-files data loss measured in
// docs\INBOX-autodoc-strips-authored-prose-from-a-record.md. The shape exists
// in this repo's own src\ -- e.g. CheckMutableGlobalVars' block sits above
// CheckWithHiding's, because its own declaration is BELOW both.
//
// The block boundary is a top-level <summary>: a well-formed DocInsight block
// opens with one, so a region carrying TWO or more has more than one block in
// it and only the LAST belongs to this declaration. Everything above the last
// <summary> is left exactly as it is -- not deleted, not re-emitted, not
// re-attributed. The engine cannot know which declaration that text belongs to,
// and preserving it is the only safe answer.
//
// Deliberately NOT fixed in the scanner. DRagLint.Parser.DocComments is on the
// extractor hash surface (src\parser), so splitting regions there bumps
// DRAGLINT_EXTRACTOR_VERSION and re-parses EVERY database -- hours -- to change
// something only the doc WRITE path gets wrong. Index-time attribution is NOT
// narrowed either: the index attributes the whole merged region to the declaration
// below it and ParseXmlDoc takes the FIRST <summary> of that region (RxSummary.Match),
// i.e. the other block's, not this declaration's own. That read-side
// mis-attribution is not shared by the write path here; it is left for the next
// extractor bump.
//
// Fires only at count >= 2. A single-block region is untouched, which keeps
// blocks that legitimately open with something other than <summary> (a bare
// <remarks>, an <inheritdoc/>) on exactly their historic path.
//
// RawText carries one entry per source line, joined by sLineBreak by
// MergeAdjacentSameKind, so dropping N leading entries advances StartLine by
// exactly N. EndLine is untouched.
function NarrowToTrailingDocBlock(const ARegion: TDocCommentRegion): TDocCommentRegion;
var
  Lines : TArray<string>;
  I     : Integer       ;
  Count : Integer       ;
  LastIx: Integer       ;
  Buf   : string        ;
begin
  Result:= ARegion;
  if ARegion.Kind <> dckTripleSlash then Exit;

  Lines := RawCommentLines(ARegion.RawText);
  Count := 0;
  LastIx:= -1;
  for I:= 0 to High(Lines) do
    // '</summary>' cannot match: the substring sought has 's' immediately
    // after '<', so only an OPENING tag is counted. LowerCase rather than
    // ContainsText so this unit does not take a System.StrUtils dependency for
    // one comparison.
    if LowerCase(Lines[I]).Contains('<summary') then
    begin
      Inc(Count);
      LastIx:= I;
    end;

  if (Count < 2) or (LastIx <= 0) then Exit;

  Buf:= '';
  for I:= LastIx to High(Lines) do
    Buf:= if Buf = '' then Lines[I] else Buf + sLineBreak + Lines[I];

  Result.RawText  := Buf;
  Result.StartLine:= ARegion.StartLine + LastIx;
end;

{ INBOX-orm3-server-153 item 1: TDocCommentScanner.Scan's regions with every banner line
  (four or more slashes) taken out of the /// ones. The scanner types such a line as a /// doc line and
  folds it into the run around it, so the repair path DELETED the banner and wrote its slashes back as a
  <summary>. A run is split at each banner line; the real /// lines between banners stay regions of their
  own. Not fixed in the scanner: src\parser is extraction surface (see NarrowToTrailingDocBlock).
  The caller frees the list. }
function ScanDocRegions(const ASrc: string): System.Generics.Collections.TList<TDocCommentRegion>;
const
  DOC_SLASHES = '///';
var
  Lines: TArray<string>;
  Piece: TDocCommentRegion;
  Open : Boolean;

  procedure ClosePiece;
  begin
    if Open then Result.Add(Piece);
    Open:= False;
  end;

  function HasBanner: Boolean;
  begin
    Result:= False;
    for var Line: string in Lines do
      if IsBannerSlashLine(DOC_SLASHES + Line) then Exit(True);
  end;

begin
  Result:= System.Generics.Collections.TList<TDocCommentRegion>.Create;
  var Scanned: System.Generics.Collections.TList<TDocCommentRegion>:= TDocCommentScanner.Scan(ASrc);
  try
    for var Region: TDocCommentRegion in Scanned do
    begin
      Lines:= Region.RawText.Split([sLineBreak]); { one entry per source line, its /// already stripped }
      if (Region.Kind <> dckTripleSlash) or not HasBanner then
      begin
        Result.Add(Region);
        Continue;
      end;
      Open:= False;
      for var I: Integer:= 0 to High(Lines) do
        if IsBannerSlashLine(DOC_SLASHES + Lines[I]) then ClosePiece
        else if Open then
        begin
          Piece.RawText:= Piece.RawText + sLineBreak + Lines[I];
          Piece.EndLine:= Region.StartLine + I;
        end
        else
        begin
          Piece:= Region;
          Piece.StartLine:= Region.StartLine + I;
          Piece.EndLine  := Piece.StartLine;
          Piece.RawText  := Lines[I];
          Open:= True;
        end;
      ClosePiece;
    end;
  finally
    Scanned.Free;
  end;
end;

function FindDocRegionAbove(ADocRegions: System.Generics.Collections.TList<TDocCommentRegion>;
  ASymStartLine: Integer; AAllowGap: Integer; ACaptureLoose: Boolean;
  const ASymStartLines: TArray<Integer>; const ALines: TArray<string>): TDocCommentRegion;
var
  I      : Integer          ;
  Best   : TDocCommentRegion;
  HasBest: Boolean          ;
begin
  HasBest:= False;
  // ADocRegions is sorted by StartLine ascending.
  for I:= 0 to ADocRegions.Count - 1 do
  begin
    if (not ACaptureLoose) and (ADocRegions[I].Kind in [dckLooseLine, dckLooseBlock]) then Continue;
    // v(ADP3 T3j review round 1): the window is now the SHARED
    // DocRegionInGapWindow (DRagLint.Core.Model) -- same arithmetic, one
    // declaration. Control flow deliberately unchanged: pick the last region
    // satisfying the window, THEN apply the declaration guard to it below.
    if DocRegionInGapWindow(EndPastBanners(ALines, ADocRegions[I].EndLine), ASymStartLine, AAllowGap) then
    begin
      Best:= ADocRegions[I];
      HasBest:= True;
    end;
    if ADocRegions[I].StartLine > ASymStartLine then Break;
  end;
  // Intervening-declaration check: reject Best when some OTHER symbol starts
  // strictly between Best.EndLine and ASymStartLine. v(ADP3 T3j review round 1):
  // now the SHARED NoDeclarationInGap, which `document --strip` reads too, so
  // the apply and strip paths can no longer drift apart -- the T3j defect was
  // Doc.Strip copying the window above WITHOUT this guard.
  if HasBest and (not NoDeclarationInGap(Best.EndLine, ASymStartLine, ASymStartLines)) then
    HasBest:= False;
  // v(session 73): a merged run of /// lines can hold MORE THAN ONE doc block.
  // Only the trailing one is this declaration's; see NarrowToTrailingDocBlock.
  if HasBest then Result:= NarrowToTrailingDocBlock(Best)
  else
  begin
    FillChar(Result, SizeOf(Result), 0);
    Result.Kind:= TDocCommentKind(-1);
  end;
end;

class function TDocumenter.BuildFor(const AStore: ISymbolStore; const AQName: string): TDocumentResult;
begin
  // Back-compat: no doc-source opt-ins, built-in 'Catches:' options.
  Result:= BuildFor(AStore, AQName, TDocHandlesOptions.Defaults, False);
end;

class function TDocumenter.ExistingDocFor(const AStore: ISymbolStore; const AQName: string;
  out ASym: TSymbol; out AFound: Boolean; out AHasDoc: Boolean): TParsedDoc;
var
  Syms: TArray<TSymbol>;
begin
  Result := Default(TParsedDoc);
  ASym   := Default(TSymbol);
  AFound := False;
  AHasDoc:= False;

  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then Exit;
  ASym:= Syms[0];
  Result:= ExistingDocForSymbol(AStore, ASym, AFound, AHasDoc);
end;

{ N-17: True when another type or routine declaration of the same file starts on
  ASym's own line, so a /// block above that line cannot be attributed to one of
  them. Params, fields and locals are not counted: a parameter always shares its
  routine's line, and a field list documents as one. }
function SharesDeclLine(const ASym: TSymbol; const AFileSyms: TArray<TSymbol>): Boolean;
const
  DOCUMENTABLE = [skClass, skInterface, skRecord, skProcedure, skFunction, skMethod, skConstructor, skDestructor,
                  skProperty];
var
  Other: TSymbol;
begin
  Result:= False;
  if (ASym.Kind not in DOCUMENTABLE) then Exit;
  for Other in AFileSyms do
    if (Other.Id <> ASym.Id) and (Other.StartLine = ASym.StartLine) and (Other.Kind in DOCUMENTABLE) then
      Exit(True);
end;

{ DOC-APPLY-GLUED: True when the FIRST source line of a /// region carries code
  before its `///` (`procedure Alpha;  /// <summary>Beta ...`). The scanner starts
  such a region ON that code line, so the delete range of a rewrite would begin on
  code. The apply path's guard refuses the write (nothing is lost) but the unit
  then cannot be documented at all; the documenter skips the declaration instead
  and says why. Only line-style /// regions can be glued; other kinds are False. }
function RegionGluedToCode(const ASrc: string; const ARegion: TDocCommentRegion): Boolean;
var
  Lines: TArray<string>;
begin
  Result:= False;
  if ARegion.Kind <> dckTripleSlash then Exit;
  Lines:= SourceLines(ASrc);
  if (ARegion.StartLine < 1) or (ARegion.StartLine > Length(Lines)) then Exit;
  Result:= Pos('///', TrimLeft(Lines[ARegion.StartLine - 1])) <> 1;
end;
{ PERF3.1 (1.62): ExistingDocForSymbol is called once per documented decl and
  re-derived everything from the decl's FILE each time -- read the bytes, every
  symbol of the file (a store query), sort their lines, scan the doc regions,
  split the lines. MEASURED: 198 s of a 612 s doc-drift lint-all on drag-lint
  (6,620 decls in 610 files); the DocRules note puts it at 454.9 s of
  ORM3-Micronite2027's 732.3 s doc phase. Callers walk the decls file by file,
  so ONE remembered file removes the repetition. The key is (store, path,
  last-write time): a writer between two calls (document --apply) changes the
  time and forces a re-read, and another store answers FindSymbolsByFile
  differently. Read and replaced under GExistingDocLock, held for the call. }
var
  GExistingDocLock   : TObject = nil;
  GExistingDocStore  : Pointer = nil;
  GExistingDocPath   : string;
  GExistingDocStamp  : TDateTime;
  GExistingDocSrc    : string;
  GExistingDocSyms   : TArray<TSymbol>;
  GExistingDocStarts : TArray<Integer>;
  GExistingDocRegions: System.Generics.Collections.TList<TDocCommentRegion> = nil;
  GExistingDocLines  : TArray<string>;
  GExistingDocCalls  : Int64 = 0;
  GExistingDocReads  : Int64 = 0;

function ExistingDocFileReads: string;
begin
  TMonitor.Enter(GExistingDocLock);
  try
    Result:= Format('%d file read(s) for %d decl(s)', [GExistingDocReads, GExistingDocCalls]);
  finally
    TMonitor.Exit(GExistingDocLock);
  end;
end;

procedure ResetExistingDocMemo;
begin
  if GExistingDocLock = nil then Exit;
  TMonitor.Enter(GExistingDocLock);
  try
    FreeAndNil(GExistingDocRegions);
    GExistingDocStore:= nil;
  finally
    TMonitor.Exit(GExistingDocLock);
  end;
end;

{ Fills the one-file memo for (AStore, APath, AStamp) unless it already holds
  it. Caller holds GExistingDocLock. }
procedure LoadExistingDocFile(const AStore: ISymbolStore; const APath: string; AStamp: TDateTime);
var
  Src  : string;
  Syms : TArray<TSymbol>;
  Lines: TArray<Integer>;
begin
  Inc(GExistingDocCalls);
  if (GExistingDocRegions <> nil) and (GExistingDocStore = Pointer(AStore)) and
     SameText(GExistingDocPath, APath) and (GExistingDocStamp = AStamp) then Exit;  // dl:ok float-equality-comparison@b2ba -- REVIEWED 2026-12-01 PERF3.1: exact equality is the point -- both stamps come from TFile.GetLastWriteTime on the same path, any difference must invalidate the memo; an epsilon would hide a write
  Inc(GExistingDocReads);
  Src:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(APath));
  // adp2-docregion-fix: every symbol's StartLine in this file, sorted
  // ascending, so FindDocRegionAbove can reject a region separated from ASym
  // by an intervening declaration (see its header comment).
  Syms:= AStore.FindSymbolsByFile(APath);
  SetLength(Lines, Length(Syms));
  for var I:= 0 to High(Syms) do Lines[I]:= Syms[I].StartLine;
  TArray.Sort<Integer>(Lines);
  FreeAndNil(GExistingDocRegions);
  GExistingDocStore  := nil;   { invalid until every field below is set }
  GExistingDocRegions:= ScanDocRegions(Src);
  GExistingDocLines  := SourceLines(Src);
  GExistingDocSrc    := Src;
  GExistingDocSyms   := Syms;
  GExistingDocStarts := Lines;
  GExistingDocPath   := APath;
  GExistingDocStamp  := AStamp;
  GExistingDocStore  := Pointer(AStore);
end;

class function TDocumenter.ExistingDocForSymbol(const AStore: ISymbolStore; const ASym: TSymbol;
  out AFound: Boolean; out AHasDoc: Boolean): TParsedDoc;
var
  Path  : string           ;
  Region: TDocCommentRegion;
begin
  Result := Default(TParsedDoc);
  AFound := False;
  AHasDoc:= False;

  Path:= AStore.GetFilePath(ASym.FileId);
  if (Path = '') or (not TFile.Exists(Path)) then Exit;
  AFound:= True;

  TMonitor.Enter(GExistingDocLock);
  try
    LoadExistingDocFile(AStore, Path, TFile.GetLastWriteTime(Path));

    // N-17: a block above a line holding two declarations belongs to neither --
    // BuildForSymbol skips them, so the checker must not grade it either (else
    // doc-drift reports a block no command can clear).
    if SharesDeclLine(ASym, GExistingDocSyms) then Exit;

    // Same live-scan the Documenter uses: nearest doc-comment above the decl,
    // allow a 1-line gap, skip loose regions. Kind = TDocCommentKind(-1) = none.
    // v(ADP3 T3j review round 2, Important 2): DOC_ALLOW_GAP, not a literal 1.
    // The constant existed to close the literal-drift channel between the apply
    // and strip paths, but only Doc.Strip actually read it -- so setting it to 2
    // would have widened `--strip` alone, silently recreating the very
    // apply/strip asymmetry this task exists to prevent.
    Region:= FindDocRegionAbove(GExistingDocRegions, ASym.StartLine, DOC_ALLOW_GAP, False,
      GExistingDocStarts, GExistingDocLines);
    if (Region.Kind <> TDocCommentKind(-1)) and (not RegionGluedToCode(GExistingDocSrc, Region)) then
    begin
      Result := TDocCommentParser.Dispatch(Region);
      AHasDoc:= True;
    end;
  finally
    TMonitor.Exit(GExistingDocLock);
  end;
end;

class function TDocumenter.BuildFor(const AStore: ISymbolStore; const AQName: string;  // dl:ok too-many-parameters@5916 -- REVIEWED 2026-11-22 SLZ-S07: too-many-parameters measured 10 parameters (max 7), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  const AHandles: TDocHandlesOptions;
  AIncludeSeeAlso: Boolean; AIncludeSince: Boolean; const ABaseDir: string;
  const AExtraStores: TArray<ISymbolStore>; AMaxReturnCases: Integer; AMaxCallers: Integer;
  AComplexityMin: Integer): TDocumentResult;
var
  Syms: TArray<TSymbol>;
begin
  Result:= Default(TDocumentResult);
  Result.QName := AQName;
  Result.Action:= daNotFound;

  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then Exit;

  Result:= BuildForSymbol(AStore, Syms[0], AHandles, AIncludeSeeAlso, AIncludeSince, ABaseDir,
    AExtraStores, AMaxReturnCases, AMaxCallers, AComplexityMin);
  // N-12: overloads share one qualified name and have no qname form of their
  // own, so taking Syms[0] alone left every later overload unreachable from
  // --qname. Their edits sit on different declaration lines of the same unit and
  // are applied as one set, exactly as --unit applies a whole file's.
  for var I:= 1 to High(Syms) do
  begin
    var More: TDocumentResult:= BuildForSymbol(AStore, Syms[I], AHandles, AIncludeSeeAlso, AIncludeSince,
      ABaseDir, AExtraStores, AMaxReturnCases, AMaxCallers, AComplexityMin);
    if Length(More.Edits) = 0 then Continue;
    if Length(Result.Edits) = 0 then Result.Action:= More.Action;
    Result.Edits:= Result.Edits + More.Edits;
  end;
end;

{ v(2026-09-23): the repair branch's no-change test with the legacy `Pure` line
  taken out of the stored comment and the `Effect-free (proven)` line out of
  the fresh one -- the SAME body-and-indent equality the branch applies to the
  whole comments. False when there is no legacy line or `--migrate-pure` is
  set, so the ordinary test alone decides. See BuildForSymbol's call site. }
function SameButForLegacyPure(const ACur, AMerged: string): Boolean;
var
  PureStored, PureFresh: string;
begin
  Result:= TSharedFacts.LegacyPureViews(ACur, AMerged, PureStored, PureFresh)
           and CommentLinesEqual(NormalizeCommentLines(PureStored), NormalizeCommentLines(PureFresh))
           and CommentLinesIndentEqual(RawCommentLines(PureStored), RawCommentLines(PureFresh));
end;

{ 1.70 SMALLROWS: a rendered /// comment as the next run reads it back -- every line without its
  indent and `///`, joined by line breaks -- so TSharedFacts can judge (and reconcile against) the
  block this run is about to write. Only the fenced body is read from it (StoredBlockBody). }
function RenderedAsStoredRemarks(const AComment: string): string;
const
  DOC_SLASHES = '///';
var
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    for var Line in AComment.Split([#13#10, #10]) do
    begin
      var T: string:= TrimLeft(Line);
      if T.StartsWith(DOC_SLASHES) then Delete(T, 1, Length(DOC_SLASHES));
      Sb.AppendLine(T);
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;
class function TDocumenter.BuildForSymbol(const AStore: ISymbolStore; const ASym: TSymbol;  // dl:ok cyclomatic-complexity@ab71, method-too-long@ce5c, too-many-exit-points@de8c, too-many-parameters@4df8 -- REVIEWED 2026-11-22 SLZ-S07: cyclomatic-complexity measured cyclomatic complexity 35 (max 30), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); method-too-long measured 599 lines (max 250), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); too-many-exit-points measured 11 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); too-many-parameters measured 10 parameters (max 7), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a); REVIEWED 2026-12-15 v169 INT-ROLL7: +1 call, ReconcileWiring (Q21); deferral stands; REVIEWED 2026-12-20 v210 DOCAPPLY: +1 guard (two hand <remarks>); REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
  const AHandles: TDocHandlesOptions;
  AIncludeSeeAlso: Boolean; AIncludeSince: Boolean; const ABaseDir: string;
  const AExtraStores: TArray<ISymbolStore>; AMaxReturnCases: Integer; AMaxCallers: Integer;
  AComplexityMin: Integer): TDocumentResult;
var
  Path         : string                                            ;
  Src          : string                                            ;
  Regions      : System.Generics.Collections.TList<TDocCommentRegion>;
  Region       : TDocCommentRegion                                 ;
  Existing     : TParsedDoc                                        ;
  SigParams    : TArray<string>                                    ;
  HasRet       : Boolean                                           ;
  Facts        : TDocFacts                                         ;
  Merged       : string                                            ;
  Prefix       : string                                            ;
  Sig          : string                                            ;
  CurBlock     : string                                            ;
  E            : TTextEdit                                         ;
  FileSyms     : TArray<TSymbol>                                   ;
  SymStartLines: TArray<Integer>                                   ;
  I            : Integer                                           ;
begin
  Result:= Default(TDocumentResult);
  Result.QName := ASym.QualifiedName;
  Result.Action:= daNotFound;

  Path:= AStore.GetFilePath(ASym.FileId);
  Result.FilePath:= Path;
  Result.Line    := ASym.StartLine;
  if (Path = '') or (not TFile.Exists(Path)) then Exit;

  Src:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path));

  // adp2-docregion-fix: every symbol's StartLine in this file, sorted
  // ascending, so FindDocRegionAbove can reject a region separated from ASym
  // by an intervening declaration (see its header comment) -- prevents
  // stacking/duplicating a doc block onto the very next back-to-back
  // declaration when there is no blank line between them.
  FileSyms:= AStore.FindSymbolsByFile(Path);
  SetLength(SymStartLines, Length(FileSyms));
  for I:= 0 to High(FileSyms) do SymStartLines[I]:= FileSyms[I].StartLine;
  TArray.Sort<Integer>(SymStartLines);

  // N-17: two documentable declarations on ONE line (`TC = class class
  // function Go; end;`) share every comment line above it, and DocInsight cannot
  // say which one a block belongs to. Writing both stacked them into one run, and
  // the next pass planned two overlapping deletes of that run (refused), while a
  // drift fix rewrote it for one declaration and deleted the other's remarks.
  // Skip both, loudly; the remedy is one declaration per line.
  if SharesDeclLine(ASym, FileSyms) then
  begin
    Writeln(ErrOutput, Format('doc: skipped %s at %s:%d -- two declarations on one line share one doc block; ' +
      'put each on its own line to document it', [ASym.QualifiedName, ExtractFileName(Path), ASym.StartLine]));
    Result.Action:= daUnchanged;
    Exit;
  end;

  // Existing doc-comment above the declaration (allow a 1-line gap; skip loose).
  // FindDocRegionAbove signals "not found" with Kind = TDocCommentKind(-1).
  Existing:= Default(TParsedDoc);
  Regions := ScanDocRegions(Src);
  try
    // v(ADP3 T3j review round 2, Important 2): DOC_ALLOW_GAP, not a literal 1.
    // The constant existed to close the literal-drift channel between the apply
    // and strip paths, but only Doc.Strip actually read it -- so setting it to 2
    // would have widened `--strip` alone, silently recreating the very
    // apply/strip asymmetry this task exists to prevent.
    Region:= FindDocRegionAbove(Regions, ASym.StartLine, DOC_ALLOW_GAP, False, SymStartLines, SourceLines(Src));
    if Region.Kind <> TDocCommentKind(-1) then
    begin
      if RegionGluedToCode(Src, Region) then
      begin
        Writeln(ErrOutput, Format('doc: skipped %s at %s:%d -- its doc block starts on a line that also holds code ' +
          '(line %d); put the /// block on its own line to document it',
          [ASym.QualifiedName, ExtractFileName(Path), ASym.StartLine, Region.StartLine]));
        Result.Action:= daUnchanged;
        Exit;
      end;
      Existing:= TDocCommentParser.Dispatch(Region);
      // v210 DOCAPPLY: the merge keeps one <remarks> body; MergeComment leaves
      // such a region alone (CountAuthorRemarks) -- say so instead of silently.
      if TDocRegions.CountAuthorRemarks(Existing.RawBlock) > 1 then
      begin
        Writeln(ErrOutput, Format('doc: skipped %s at %s:%d -- its doc block holds more than one hand-written <remarks>; ' +
          'merge them into one <remarks> to document it', [ASym.QualifiedName, ExtractFileName(Path), ASym.StartLine]));
        Result.Action:= daUnchanged;
        Exit;
      end;
    end;
  finally
    Regions.Free;
  end;

  // Signature-derived params.
  // C14: comments inside a (split) parameter list are not parameter text --
  // the same helper the checker (TDocDrift.Analyze) parses with.
  Sig      := SignatureWithoutComments(Trim(ASym.Signature), ASym.Name, Path, ASym.StartLine);
  SigParams:= ParseParamNames(ExtractParamList(Sig));

  { AIncludeCalleeRaises = True, and only here. This is the WRITER: it is the
    one caller that has to know what a one-hop callee raises, because it is the
    one that emits the <exception cref> doc-drift has been willing to accept
    since session 47. Hover and doc-drift pass False and keep the behaviour they
    already had -- see TDocFacts.CalleeRaises for why that is not merely
    caution. }
  { v(2026-09-23): a block reconciled across projects is built from WHOLE
    inbound lists -- TDocDrift.Analyze asks the same question for the same
    block, so the checker and the writer never compare a window with a list. }
  var WholeLists: Boolean:= TSharedFacts.WantsWholeInboundLists(
                              TSharedFacts.StoredBlockBody(Existing.Remarks), AStore, Path);
  Facts := TDocFactsBuilder.Build(AStore, ASym, AHandles, AIncludeSeeAlso, AIncludeSince, ABaseDir, AExtraStores, AMaxReturnCases, AMaxCallers,
                                  {AIncludeCalleeRaises=}True, WholeLists);
  { Q21 (1.54.1): the DI registrations of the other projects that compile this
    unit are put back BEFORE the render, so a block whose only fact is another
    project's registration renders at all. TDocDrift.Analyze does the same. }
  Facts.Wiring:= ReconcileWiring(Facts.Wiring, TSharedFacts.StoredBlockBody(Existing.Remarks), AStore, Path);
  // C14: say which unverified caller edges were refused, and why -- on stderr,
  // so stdout (the proposed block, or --json) keeps its shape; one summary line
  // per run, see ReportSkippedCallers.
  NoteSkippedCallers(ASym.QualifiedName, Facts.SkippedCallers);

  // Has a return value? The indexed Signature holds only '(params): RetType'
  // (no leading 'function' keyword), so SignatureHasReturn misses it, and class
  // functions carry kind skMethod (not skFunction). Facts.ReturnType is the
  // index-grounded truth -- the type text after the trailing ':', '' for a
  // procedure -- so use it first; keep the signature/kind checks as a fallback.
  HasRet := (Facts.ReturnType <> '')
            or SignatureHasReturn(Sig)
            or (ASym.Kind = skFunction)
            or ((ASym.Kind = skConstructor) and not ASym.IsClassMethod); { 1.40: a class constructor returns nothing }

  // v(ADP3 T3g): the prefix carries the DECLARATION's own indentation, copied
  // verbatim. It was the hardcoded literal '/// ' from 26b986c (one of the
  // first commits of the whole `document` feature) until now, so every emitted
  // line landed at column 0 -- invisible for a unit-level routine, but for a
  // class member it silently de-indented the author's documentation on the
  // first --apply, and BOTH idempotency compares run through
  // NormalizeCommentLines, which Trims per line, so nothing could see it.
  //
  // The DECLARATION's indentation, not the existing comment's: the comment
  // documents the declaration, so the declaration is the anchor, and that is
  // the only choice that answers the gapped shape (a doc region separated from
  // its decl by a blank line, which FindDocRegionAbove tolerates via
  // AAllowGap = 1) without asking which of two lines wins.
  //
  // TDocRegions.MergeComment derives its residual LinePrefix as
  // TrimRight(APrefix) (see its own comment), so the v(ADP3 T3f) verbatim
  // carry-through picks the indentation up from here too, with no second
  // notion of "the indent" to keep in sync: an author line comes back as
  // <indent> + '///' + <everything the scanner left after the slashes>, so its
  // INTERIOR whitespace is still byte-exact while the line as a whole sits
  // where its indented siblings do.
  //
  // OWNER RULING 2026-09-30 (1.20.6 T5), the ONE exception: a block that sits
  // DIRECTLY on its declaration (no gap) and is indented DEEPER than it keeps
  // its own indent -- the author put it there, and the old rule pulled it back
  // to the declaration on every apply. A gapped block, a damaged column-0 block
  // and a mixed-indent block all still take the declaration's indent.
  // EffectiveDocIndent is shared with Doc.Drift's width check, so the writer
  // and the checker cannot disagree.
  Prefix:= EffectiveDocIndent(SourceLines(Src), ASym.StartLine, Existing.StartLine, Existing.EndLine) + '/// ';
  // v(ADP3 T3 review round 2, Finding 4): a SEPARATE, LOCAL signal for the
  // repair-vs-fresh decision only -- NOT a widening of TParsedDoc.HasContent
  // itself (that stays narrower, exactly as before v(ADP3 T3): the indexer's
  // symbol_docs write, context bundling, TypeAt, MCP, and LSP hover all read
  // HasContent directly and correctly treat a blank-slot-only comment as
  // "not documented"). A comment consisting ONLY of a human's blank
  // <summary></summary>/<returns></returns> slot (no <param>, so
  // Existing.HasContent itself stays False) must still route MergeComment
  // through its REPAIR path, not the fresh-insert path, or it stacks a
  // second, separate comment block below the human's untouched line.
  //
  // v(ADP3 T3 review round 3, Regression 1): the OR-term this round-2 comment
  // originally added here -- (Trim(Region.RawText) <> '') -- is DELETED. It
  // routed ANY existing region with non-blank raw text into the repair
  // branch below, which deletes [Existing.StartLine..EndLine] and inserts
  // Merged -- but Merged, by construction, can only carry Summary/Params/
  // Returns/Remarks-prose (see MergeComment). A region holding a tag type
  // Merged cannot represent at all (<value>, <example>, ...) was therefore
  // deleted outright with NO gate protecting it (RegionFullyEngineOwned only
  // guards the Merged='' branch above, not this one). No committed test
  // requires the term: run_doc_p3_summaryonly is covered by HasSummaryTag,
  // the HasValueTag case by HasReturnsTag (its <returns> tag is marked and
  // empty), the other two unhandledtags cases by HasContent. Dropping it
  // restores the additive (non-destructive) behaviour those untracked tags
  // relied on before this round: when none of the OTHER disjuncts fire, the
  // region is treated as "no prior comment" and Merged is inserted as a
  // PLAIN ADDITIONAL block above the declaration (fresh-insert branch,
  // below) -- the existing lines are left completely alone, merely
  // shadowed by a second block, rather than being destroyed. Gating the
  // repair-branch delete itself the way the Merged='' branch is gated
  // (RegionFullyEngineOwned) was considered and rejected: a region with a
  // genuine hand-written <summary> PLUS facts is legitimately not fully
  // engine-owned yet still must be repairable, so that gate would block real
  // repairs, not just unsafe ones. Additive-insert stacking is the correct
  // INTERIM behaviour for a region Merged cannot model; Task 3b (tag round-
  // tripping) is where Merged learns to carry these tags, at which point the
  // repair path can handle them precisely instead of stacking.
  // v(ADP3 T9): HasRemarksTag JOINS the chain, and this is the fix the user's
  // 2026-08-02 ruling asked for (docs/lint/TRIAGE-the-22-harvest-repair.md,
  // "THE RULING"). It is NOT the round-3 widening the comment above records as
  // deleted -- that one was (Trim(Region.RawText) <> ''), which swept in ANY
  // non-blank region including ones holding tags Merged could not represent.
  // This term adds exactly one thing: a <remarks> TAG being literally present.
  // The parameter is documented as "True when the EXISTING doc region carries
  // any tag at all", so its absence was a plain omission in the enumeration,
  // not a policy.
  //
  // WHY IT IS THE NON-DESTRUCTIVE FIX, measured rather than argued. A comment
  // whose only tag is an empty <remarks></remarks> has HasContent False and no
  // summary/returns/param, so it took the FRESH-INSERT branch, which leaves the
  // author's line alone and stacks a second block below it. Cycle 2 then sees
  // one region holding both, takes the REPAIR branch, and re-emits a single
  // <remarks> -- silently dropping the author's now-surplus empty one. Measured
  // on fixtures/docp3/idempotency_shapes.EmptyRemarksOnly:
  //   7502 -> 9481 -> 9456 -> 9456 bytes, actions created/1 extended/2
  // The 25-byte cycle-2 SHRINK is exactly '/// <remarks></remarks>' + CRLF.
  //
  // Routing it to repair on cycle 1 does not MOVE that deletion earlier (the
  // trap the triage warned about); it removes the deletion entirely, because
  // repair ADOPTS the author's <remarks> as the container for its own facts
  // instead of stacking a rival one for a later cycle to reconcile. The proof
  // was already in the fixture: the six *PlusEmptyRemarks symbols each carry an
  // empty <remarks> beside a tag that DOES set this flag, so they already took
  // repair on cycle 1 -- and every one of them converges at cycle 1 with its
  // empty <remarks> intact. The only three symbols that lost content were the
  // only three that took fresh-insert.
  //
  // The round-3 comment above defers this to "Task 3b ... at which point the
  // repair path can handle them precisely instead of stacking". That
  // precondition is MET: T3f's verbatim carry-through (SplitResidualLines)
  // ships, and run_doc_p3_idempotency_sweep's own NON-DESTRUCTIVE checks prove
  // an unmodeled hand-written <value> now survives all three cycles THROUGH the
  // repair path. Stacking was the interim; it is now the thing doing the damage.
  var ExistingHasAnyTag: Boolean:=
    Existing.HasSummaryTag or Existing.HasReturnsTag or (Length(Existing.Params) > 0)
    or Existing.HasRemarksTag or Existing.HasContent;
  Merged:= TDocRegions.MergeComment(Existing, SigParams, Facts, HasRet, Prefix, AComplexityMin, ExistingHasAnyTag);

  { v0.95 Task 4: on a unit marked `dl:shared`, the managed block is the UNION of
    what every project that compiles it can see -- not just what THIS index can.

    MergeComment renders from Facts, and Facts come from one store, so a write
    from a narrow project replaces the wide project's caller entries with its
    own. That is what made YADFOT/YADFSetup and YADF rewrite the same blocks past
    each other: 31 and 34 doc-drift findings against YADF's 0, on the same files.
    Forgiving the difference in the CHECKER alone does not fix it -- an entry
    present in FRESH and absent from STORED is still drift, correctly, so the
    wide project re-adds what the narrow one just deleted and the cycle has no
    fixed point. The writer has to preserve what it cannot see.

    A no-op on every unmarked unit, so nothing changes for anyone who has not
    opted in. Placed AFTER MergeComment rather than inside it because the store
    and the declaring path live here and MergeComment takes neither -- giving it
    two more parameters to reach one line would put a store dependency through
    the whole rendering layer. }
  Merged:= TSharedFacts.MergeInboundFacts(Merged, Existing.Remarks, AStore, Path);

  { 1.70 SMALLROWS (doc-drift fixpoint): participation is decided on the STORED block, so a
    block that does not take part yet -- none stored, or one whose entries this index vouches
    for -- is rendered capped and untagged. When the block about to be WRITTEN would take part
    (an entry this build may hide in an inactive branch), the next run reads it back, renders
    the lists whole, tags them and rewrites it: pass 2 was never a fixed point (ORM3
    MStreams.TABZMemoryStream.Read, 93 -> 2,583 doc-drift after one autodoc round). So that
    second run is made HERE: rebuild with whole lists and reconcile against the block this
    run would otherwise have written -- exactly what the next run would do. }
  if (Merged <> '') and not WholeLists then
  begin
    var Rendered: string:= RenderedAsStoredRemarks(Merged);
    if TSharedFacts.WantsWholeInboundLists(TSharedFacts.StoredBlockBody(Rendered), AStore, Path) then
    begin
      Facts:= TDocFactsBuilder.Build(AStore, ASym, AHandles, AIncludeSeeAlso, AIncludeSince, ABaseDir, AExtraStores,
                                     AMaxReturnCases, AMaxCallers, {AIncludeCalleeRaises=}True, {AWholeInboundLists=}True);
      Facts.Wiring:= ReconcileWiring(Facts.Wiring, TSharedFacts.StoredBlockBody(Existing.Remarks), AStore, Path);
      Merged:= TDocRegions.MergeComment(Existing, SigParams, Facts, HasRet, Prefix, AComplexityMin, ExistingHasAnyTag);
      Merged:= TSharedFacts.MergeInboundFacts(Merged, Rendered, AStore, Path);
    end;
  end;

  { v(1.31.5, B-07): the legacy `Pure` line survives a regeneration made for
    ANY other reason, unless `--migrate-pure` asks for the migration or the
    render proves `Effect-free (proven)` in its place. The checker already
    treats the line as current (TSharedFacts.BlockDrifted); without this the
    writer dropped it on every block it had to touch, and the two disagreed
    (run_doc_fix_keeps_legacy_pure). SameButForLegacyPure below stays as the
    no-change test for a block that differs in nothing else. }
  Merged:= TSharedFacts.KeepLegacyPure(Merged, Existing.Remarks);

  { X-24 (owner ruling 3, 2026-10-25): the stored-only `Used in classes:` line
    survives every regeneration, and a class name the stored `Used in units:`
    list held is moved onto it -- MergeInboundFacts no longer keeps it in the
    unit list. BlockDrifted ignores the line, so the two agree. }
  Merged:= TSharedFacts.KeepUsedInClasses(Merged, Existing.Remarks, AStore);

  { v(2026-08-14) THE STALE-ANCHOR ROOT CAUSE. One line, and it is the cause of
    INBOX-autodoc-not-idempotent-on-yadf, INBOX-document-qname-second-apply-nests-
    block-on-stale-anchor, and the "unexplained" block duplication -- all three.

    TTextEditApplier splits an insert's Text on CRLF/LF and inserts each part as
    its own line (Refactor.TextEdit:423). A Text ending in a line break therefore
    splits to a trailing EMPTY part, and every replace wrote one blank line more
    than it deleted.

    MEASURED on committed YADF at b65b2f9, ONE `document --project YADFOT --apply`:

        blank lines between the block and its declaration   1  ->  2
        TYadfOptions declaration line                      42  ->  43
        YADF.Options.pas                                 1044  ->  1046 lines

    That single extra blank is what makes the damage PERMANENT and SELF-
    INFLICTED. FindDocRegionAbove associates through DocRegionInGapWindow with
    AAllowGap = 1 -- window [DeclLine-2, DeclLine-1] -- so at a gap of 2 the
    block is invisible to its own declaration FOREVER AFTER. The next run finds
    no region, Existing.StartLine stays 0, the replace path is skipped, and
    control reaches the unconditional insert at the bottom of this routine. A
    second block appears; the gap grows again; repeat once per run. That is the
    "54 pending edits after a full apply", and it needs no second project -- the
    shared-unit case merely makes the two blocks differ, so the duplicate-insert
    guard cannot recognise them and the corruption becomes visible.

    Fixed HERE, at the single point where Merged is final, so the replace path
    and the fresh-insert path below cannot diverge -- they took the same Text and
    only one of them was ever examined.

    NOT fixed by widening AAllowGap (shared by the indexer, harvest, facts and
    strip -- it decides which declaration a comment BELONGS to) and not by
    widening the duplicate guard again: CommentRunStartAbove was already added
    for this symptom on 2026-08-13 and could only ever suppress the second
    insert, never stop the gap from growing. }
  while (Merged <> '') and CharInSet(Merged[Length(Merged)], [#13, #10]) do
    SetLength(Merged, Length(Merged) - 1);

  // v(ADP3 T3): MergeComment returns '' when omit-when-empty suppression
  // leaves NOTHING to say (no summary/param/returns content and no facts to
  // render) -- see its own comment. A fresh symbol then gets NO edit at all
  // (never an insert of an empty comment); an existing comment that has
  // decayed to nothing (every tag was engine-owned and the harvest/facts that
  // fed it are now empty too) is deleted outright rather than left as -- or
  // replaced by -- a blank stub, so the file ends up with no comment there
  // either way. A second run then sees the same absence and Merged is still
  // '', so this is a stable fixed point (daUnchanged), not a re-triggering edit.
  { v(2026-08-14): NEVER delete another project's contribution.

    A project that COMPILES a `dl:shared` unit but CALLS nothing in it renders
    an empty block, so Merged is '' and control arrives at the one place the
    engine emits a pure deletion (below). It would then strip a block whose
    every entry was written by a project that CAN see those callers, and the
    wide project rewrites it on its next run: the unbounded rewrite loop
    `dl:shared` exists to end.

    Neither half of TSharedFacts could prevent this on its own.
    MergeInboundFacts ran a few lines above and could not help -- it merges
    INTO a rendered block and there is no block to merge into -- and the
    checker exits on its residual compare before any inbound label is
    consulted. Both now ask HoldsForeignInboundEntries first.

    Reported as daUnchanged, not daRemoved: nothing was removed, and D1's
    whole point is that a deletion must stay distinguishable from a repair. }
  { v(2026-09-23): nor is a block whose ONLY fact is the legacy `Pure` line
    decayed -- that line is exempt until the owner's one-time migration
    (`--migrate-pure`), and doc-drift calls such a block current. }
  { v(1.31.5, B-05): the SAME rule whenever the regenerated comment has NO
    managed fence, not only when it is empty. A hand-written <summary> above
    a block whose every entry lives in a project this index does not hold (a
    test-only helper under a closure index, DataCopy's shape) leaves Merged
    holding the summary and no fence; MergeInboundFacts had no fence to merge
    into, and the replace below wrote the summary alone: `Called from:` and
    `Covered by:` were deleted whole, silently. Measured 2026-10-18 on
    run_doc_apply_keeps_unseen_entries CASE-SUMMARY. The guard used to sit
    inside the empty-comment branch behind RegionFullyEngineOwned; it now
    runs before it, without that gate -- daUnchanged touches nothing, so a
    human's text is at no risk either way, and the writer that cannot see
    those facts keeps them. }
  if Existing.HasContent and (not Merged.Contains(AUTO_BEGIN))
     and (TSharedFacts.HoldsForeignInboundEntries(TSharedFacts.StoredBlockBody(Existing.Remarks), AStore)
          or TSharedFacts.IsLegacyPureOnlyBody(TSharedFacts.StoredBlockBody(Existing.Remarks))) then
  begin
    Result.Action:= daUnchanged;
    Exit;
  end;
  { E-DOC-REFUSE: the outbound half of the guard above. A `Calls:` entry naming a
    unit this index does not hold cannot be re-derived from it, so the regeneration
    would delete a true fact. REFUSE the declaration and say why; never delete. }
  if Existing.HasContent then
  begin
    var Lost: string:= TSharedFacts.CallsLostUnseen(AStore,
      TSharedFacts.StoredBlockBody(Existing.Remarks), TSharedFacts.StoredBlockBody(Merged), Path, ASym.QualifiedName);
    if Lost <> '' then
    begin
      Result.Action := daUnchanged;
      Result.Refused:= Format('REFUSED %s (%s:%d): the stored block names %s, which the chosen --db cannot see; ' +
        'writing it would delete the fact. Document with a --db that indexes that unit, or edit the block by hand.',
        [ASym.QualifiedName, ExtractFileName(Path), ASym.StartLine, Lost]);
      Exit;
    end;
  end;
  if Trim(Merged) = '' then
  begin
    // v(ADP3 T3 review round 2, Finding 3): CONSERVATIVE guard over the RAW
    // existing region, not a field-by-field TParsedDoc whitelist -- see
    // RegionFullyEngineOwned's own comment for why a whitelist is only
    // correct by enumeration (an unmodeled tag type like <value> would still
    // be silently destroyed) where the raw-region check needs no future
    // maintenance as new tag types appear.
    if Existing.HasContent and RegionFullyEngineOwned(Region.RawText) then
    begin
      E:= Default(TTextEdit);
      E.FilePath:= Path;
      E.Kind    := tekDeleteLines;
      E.Line    := Existing.StartLine;
      E.EndLine := Existing.EndLine;
      // v(2026-08-16, store-backed fix-path audit): stamp the anchor here too,
      // for CONSISTENCY -- not because a defect was reproduced. Every other edit
      // this unit emits was stamped and this one, the only pure deletion, was
      // not. MEASURED before adding it: with the stamp removed and the index
      // deliberately stale, all three entry points already refuse without ever
      // reaching this branch -- `document --unit` says "nothing to document",
      // `document --qname` says "up to date", `lint-all --fix --apply` says "no
      // fixable findings". The reason is that `Existing` is recomputed from the
      // CURRENT file text, so a store line that no longer holds the declaration
      // yields no engine-owned region and no edit at all.
      //
      // So this line is defence in depth against a FUTURE caller that resolves
      // the span from store coordinates directly, and it is deliberately not
      // guarded by a regression test: a test asserting "the stale case is
      // refused" passes with or without it, which is the vacuous-guard trap this
      // repo has been bitten by before.
      StampAnchor(E, ASym);
      Result.Edits:= Result.Edits + [E];
      // v(ADP3 T3k, register D1): this is the ONE place the engine emits a pure
      // deletion -- a tekDeleteLines with no matching insert. It reported
      // daExtended, which made a removal indistinguishable from a repair in both
      // the CLI text output and --json. See TDocumentAction's own remarks.
      Result.Action:= daRemoved;
    end
    else
      Result.Action:= daUnchanged;
    Exit;
  end;

  // v(ADP3 T3 review round 2, Finding 4): ExistingHasAnyTag (not just
  // Existing.HasContent) decides repair-vs-fresh here too -- a comment
  // consisting ONLY of a human's blank <summary></summary> slot must be
  // REPLACED (delete old span + insert the new Merged text that preserves
  // it) via the repair branch below, not left untouched while a SECOND,
  // separate block is inserted above the declaration by the fresh branch's
  // plain insert (which does not touch the existing lines at all).
  // ExistingHasAnyTag already subsumes Existing.HasContent (see its own
  // computation above), so testing it alone suffices.
  if ExistingHasAnyTag then
  begin
    // Idempotency: a re-run on an already-current comment makes no edit.
    // Compare the MERGED comment (the /// -prefixed lines drag-lint WOULD write)
    // against the ACTUAL current comment lines in the source file -- both are
    // /// -prefixed, so per-line-Trim aligns them. This round-trips: on apply we
    // write Merged into the file; on the next run the scanner reads those exact
    // lines back, MergeComment is idempotent (StripManagedBlock re-emits an
    // identical fence, prose preserved per-line), so run 2's Merged equals what
    // is on disk -> the normalized line sequences match -> daUnchanged, 0 edits.
    // (The old SameText(Trim(RawBlock), Trim(Merged)) could NEVER match: RawBlock
    // has the /// stripped and Merged does not, and outer Trim never aligns
    // per-line indentation -- so document always re-wrote the file.)
    // The current comment's source lines [StartLine..EndLine] (1-based ->
    // 0-based), clamped so an EndLine past EOF cannot index out of range.
    // v(ADP3 T3b review round 4): the inline loop that used to live here is
    // now ExtractSourceSpan, shared with the fresh path's own guard below --
    // see its comment for why both guards must read the on-disk comment
    // through one extraction. Behaviour identical.
    //
    // v(ADP3 T3g): the compare above is indentation-BLIND (NormalizeCommentLines
    // Trims every line -- deliberately, see its own comment), so on its own it
    // would answer daUnchanged for a block whose body is already right but
    // whose lines sit at column 0 because an earlier build put them there. That
    // is every class member in every file any pre-v(ADP3 T3g) `--apply` ever
    // touched, the 2026-07-24 YADF run included: indenting on write alone
    // repairs nothing already damaged, because nothing ever reaches the replace.
    //
    // So the guard is now BODY-equal AND INDENT-equal. When the bodies agree
    // and the indentation does not, the replace below is emitted deliberately:
    // a one-time re-indent that leaves the file's doc content byte-identical.
    // It still CONVERGES, and provably so rather than by hope -- the replace
    // writes exactly Merged's lines, so the next run's CurBlock IS Merged, both
    // compares hold, and the run after that makes no edit. The 3-cycle sweep in
    // tests\autodoc\run_doc_p3_indent.ps1 pins that, including for a block the
    // runner flattens by hand between cycles.
    //
    // Scope note: this touches ONLY the repair branch's own guard. The
    // fresh-insert branch's CommentLinesContain guard below stays exactly as it
    // is -- indentation-blind, which is CORRECT there: it exists to stop an
    // already-present block being inserted a second time, and an indentation
    // difference is no reason at all to let that unbounded growth back in.
    CurBlock:= ExtractSourceSpan(Src, Existing.StartLine, Existing.EndLine);
    if CommentLinesEqual(NormalizeCommentLines(CurBlock), NormalizeCommentLines(Merged))
       and CommentLinesIndentEqual(RawCommentLines(CurBlock), RawCommentLines(Merged)) then
    begin
      Result.Action:= daUnchanged;
      Exit;
    end;
    { v(2026-09-23): THE LEGACY `Pure` LINE ALONE IS NOT A CHANGE. Purity v2
      relabels it `Effect-free (proven)` or retracts it, and the owner deferred
      that migration to one explicit regeneration (`document --migrate-pure`).
      Without this, every stored `Pure` block was rewritten by any `document`
      run over untouched code -- measured on a two-routine fixture: 2 blocks,
      4 edits, Pure -> Effect-free, while nothing else in either block moved.
      The same equality, with the one line taken out of each side; anything
      else different and the block is regenerated in full as before. }
    if SameButForLegacyPure(CurBlock, Merged) then
    begin
      Result.Action:= daUnchanged;
      Exit;
    end;
    // Replace the old comment span. Emit the delete over [StartLine, EndLine],
    // then an insert of the merged comment AFTER (StartLine - 1) so it lands at
    // the same spot. The applier sorts back-to-front by top-line, so the delete
    // (key = its EndLine, the larger) is processed before the insert (key =
    // StartLine - 1), keeping both line ranges valid against the original text.
    E:= Default(TTextEdit);
    E.FilePath:= Path;
    E.Kind    := tekDeleteLines;
    E.Line    := Existing.StartLine;
    E.EndLine := Existing.EndLine;
    StampAnchor(E, ASym);
    Result.Edits:= Result.Edits + [E];

    E:= Default(TTextEdit);
    E.FilePath:= Path;
    E.Kind    := tekInsertLines;
    E.Line    := Existing.StartLine - 1; // insert AFTER (StartLine-1) => at StartLine
    E.Text    := Merged;
    StampAnchor(E, ASym);
    Result.Edits:= Result.Edits + [E];

    Result.Action:= daExtended;
  end
  else
  begin
    // v(ADP3 T3b review round 4, CRITICAL -- unbounded per-run growth): this
    // branch is reached when ExistingHasAnyTag is False, which is NOT the same
    // thing as "there is no comment here". A comment CAN exist above the
    // declaration and still leave every disjunct of ExistingHasAnyTag False --
    // the measured case is one whose only HasContent-bearing tag is an EMPTY or
    // WHITESPACE-ONLY <remarks>: HasSummaryTag/HasReturnsTag/Params are all
    // empty, and HasContent tests Remarks <> '' while RxRemarks.Match is
    // SINGULAR and takes the FIRST match -- which is the author's own empty tag,
    // forever, however many facts blocks accumulate below it. So control landed
    // here and inserted UNCONDITIONALLY: `document --apply` appended another
    // identical facts block on EVERY run, never reaching a fixed point
    // (measured over four applies with a reindex before each: 364 -> 517 -> 670
    // -> 823 bytes, "action":"created","edits":1 every cycle). Three
    // pre-existing siblings grew the same way for the same reason -- a
    // hand-written <since>/<example>/<seealso> (none of them in
    // ExistingHasAnyTag's OR-chain) alongside an empty <remarks> -- as does an
    // UNMODELED tag such as <value> in that company. This violates the binding
    // acceptance criterion (a second --apply must be a zero-byte diff) and
    // silently corrupts files under `document --project` or the IDE's
    // whole-project action.
    //
    // The guard: never insert a block whose lines are ALREADY sitting above
    // this declaration, verbatim. The repair branch above has had a
    // CommentLinesEqual idempotency compare since it was written; this branch
    // had none at all. Equality is the wrong test HERE, though -- the existing
    // region holds the author's own line(s) PLUS the previously-inserted copy,
    // so the two sequences are never equal, only nested (verified: a plain
    // equality guard leaves the growth completely unfixed). Hence
    // CommentLinesContain.
    //
    // Why a guard and NOT the other candidate fix (widening ExistingHasAnyTag
    // so these shapes route to the repair branch instead): the repair branch
    // DELETES [StartLine..EndLine] and re-inserts Merged, and Merged cannot
    // represent a tag type it has no field for. Widening the routing term would
    // therefore have "converged" the <value> + empty-<remarks> shape by
    // DESTROYING the author's <value> -- exactly the regression the comment on
    // ExistingHasAnyTag's own computation records being reverted once already.
    // Suppressing a duplicate INSERT deletes nothing, so every shape above
    // converges non-destructively and the hand-written tag survives intact.
    //
    // Existing.StartLine is 0 when FindDocRegionAbove found nothing at all
    // (Existing stays Default(TParsedDoc)), so the genuinely-fresh symbol skips
    // the compare entirely and inserts exactly as before.
    if (Existing.StartLine >= 1) and (Existing.EndLine >= Existing.StartLine)
       and CommentLinesContain(
             NormalizeCommentLines(ExtractSourceSpan(Src, Existing.StartLine, Existing.EndLine)),
             NormalizeCommentLines(Merged)) then
    begin
      Result.Action:= daUnchanged;
      Exit;
    end;

    // v(2026-08-13): the same guard, over the WHOLE comment/blank run above the
    // declaration rather than over FindDocRegionAbove's association window.
    // The guard above is only reachable when a region was ASSOCIATED, and
    // association tolerates a gap of 1 -- so two blank lines between a facts
    // block and its declaration made the block invisible and it was inserted
    // again on every run. See CommentRunStartAbove for the measured case.
    //
    // Suppression only. It cannot move or delete a comment, so the
    // non-destructive argument the guard above makes for itself holds here
    // unchanged.
    var RunStart: Integer := CommentRunStartAbove(Src, ASym.StartLine);
    if (RunStart < ASym.StartLine)
       and CommentLinesContain(
             NormalizeCommentLines(ExtractSourceSpan(Src, RunStart, ASym.StartLine - 1)),
             NormalizeCommentLines(Merged)) then
    begin
      Result.Action:= daUnchanged;
      Exit;
    end;

    // No prior comment: one insert above the declaration.
    E:= Default(TTextEdit);
    E.FilePath:= Path;
    E.Kind    := tekInsertLines;
    E.Line    := DlMarkerRunStart(Src, ASym.StartLine) - 1; // insert AFTER (n-1) => at n, above any dl: marker run
    E.Text    := Merged;
    StampAnchor(E, ASym);
    Result.Edits:= Result.Edits + [E];

    Result.Action:= daCreated;
  end;
end;

initialization
  GSkippedLock:= TObject.Create;
  GExistingDocLock:= TObject.Create;

finalization
  ReportSkippedCallers;
  FreeAndNil(GExistingDocRegions);
  GExistingDocLock.Free;
  GSkippedLock.Free;

end.
