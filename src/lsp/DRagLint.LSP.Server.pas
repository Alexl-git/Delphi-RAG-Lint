unit DRagLint.LSP.Server;

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Generics.Collections  { v(P7): the per-file source cache in HandleHoverBundle }
  , System.SyncObjs  { LSP-1 CORE: the re-index watcher's lock + stop event }
  , System.JSON
  , System.NetEncoding
  , Winapi.Windows
  , TreeSitter
  , DRagLint.Core    .Model
  , DRagLint.Core    .ControlChannel { W3: the maintenance control channel the lsp host cooperates with in Run }
  , DRagLint.Core    .Interfaces
  , DRagLint.Resolver.TypeAt
  , DRagLint.Lint    .Linter
  , DRagLint.Doc     .Facts     { v(ADP2 T9): TDocFactsBuilder.Build -- hover's Phase-2 facts }
  , DRagLint.Query   .UsageScope{ 1.52 FUSCOPE: the Find Usages scope references honour }
  , DRagLint.LSP     .Context   { S0: ILspServerContext + the feature registry }
  , DRagLint.Query   .ImplementorCounts { the implementors of draglint/callerCounts and codeLens }
  , DRagLint.Project .ContextFile { LSP-1 CORE: .dlcontext.json + central context defaults }
  , DRagLint.Lint    .TargetCompiler { 1.38: the target-compiler gate of each file's diagnostics }
  , DRagLint.Charts  .Index     { 151 CF: FExcIndex -- the Raises: line's open index }
  , DRagLint.LSP     .HeldFindings { 2.15: what is shown of a unit until its new findings are there }
  , DRagLint.LSP     .Deferred  { v152 ASYNC: the deferred-hover slot (fast part now, slow part on the second ask) }
  ;

type
  /// <summary>Everything resolving a hover position produces, so that
  /// `textDocument/hover` and `draglint/hoverBundle` answer from ONE
  /// resolution instead of two that can disagree.</summary>
  /// <remarks>
  /// <para>MdValue is always set when the computation succeeded. The remaining
  /// fields are meaningful only WHILE HasSymbol is True: a compiler intrinsic
  /// renders real markdown but has no indexed symbol behind it, and a bundle
  /// built from Sel in that state would describe symbol id 0.</para>
  /// <para>Store is the store the symbol was found in -- not necessarily
  /// FStores[0], because the type-at resolver may cross into a library index
  /// for an inherited or generic member. Caller queries must run against THIS
  /// store, or they answer about a different symbol that shares the name.</para>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.FillIntrinsicHover (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.ComputeHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THoverComputation = record
    MdValue  : string      ;
    HasSymbol: Boolean     ;
    Sel      : TSymbol     ;
    Store    : ISymbolStore;
    /// <summary>Wave 149 LX: the document the hover was asked for, so hoverBundle can name the
    /// file's extra stores (HoverExtraStores) the same way the markdown did.</summary>
    Path     : string      ;
    /// <summary>Set when the cursor was on a compiler intrinsic. There is no
    /// indexed symbol behind one, so HasSymbol stays False -- but the name and
    /// signature ARE known, and a client that got only markdown had nothing to
    /// render but plain text.</summary>
    /// <remarks>Reported from the live IDE 2026-08-19: hovering Length showed
    /// uncoloured text while every other symbol showed a coloured signature,
    /// because the popup's structured renderer needs a MODEL and intrinsics
    /// were the one case that never produced one.</remarks>
    IsIntrinsic  : Boolean;
    IntrinsicName: string ;
    IntrinsicSig : string ;
    /// <summary>The qualified name of what the cursor is on when HasSymbol is False: a System name, the routine's Result,
    /// or a library symbol no open index holds.</summary>
    UnindexedQName: string;
    /// <summary>v152 ASYNC: True when ComputeHoverAt already built the Phase-2
    /// facts (Facts) and the Raises: lines (ExceptionLines) of the symbol
    /// FactsSymId for the markdown, so hoverBundle reuses them instead of
    /// building both a second time for the model.</summary>
    /// <remarks>Valid only while FactsSymId = Sel.Id; False on the fast first
    /// step of a deferred hover, on the owner-type floor and for overload
    /// lists, where the markdown built no facts for Sel.</remarks>
    FactsReady    : Boolean       ;
    FactsSymId    : Int64         ;
    Facts         : TDocFacts     ;
    ExceptionLines: TArray<string>;
  end;

  /// <summary>Which indexed symbol a cursor position means, before anything
  /// is rendered: the selection half of hover, shared with ResolveSymbolAt so
  /// the two can never pick different symbols for one position.</summary>
  /// <remarks>
  /// <para>Sel and HitStore belong together: further queries about Sel must
  /// run against HitStore. Symbols is every same-named candidate in HitStore.</para>
  /// <para>Narrowed is True when Sel was picked by the cursor itself (on its
  /// declaration, its implementation, a forward stub, or via TTypeAtResolver
  /// at a call site); False when Sel is merely the first candidate.</para>
  /// <para>HaveOwnerFloor: the resolver found the owner TYPE but not the
  /// member; OwnerFloorType is that type and Sel is NOT the hovered symbol.</para>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.ResolveSymbolAt (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.SelectDeclaredAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.SelectSymbolAt (DRagLint.LSP.Server.pas)</para>
  /// <para>Used in units: DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolSelection = record
    Symbols       : TArray<TSymbol>;
    HitStore      : ISymbolStore   ;
    Sel           : TSymbol        ;
    Narrowed      : Boolean        ;
    OnForwardStub : Boolean        ;
    HaveOwnerFloor: Boolean        ;
    OwnerFloorType: TSymbol        ;
    /// <summary>151 CF (LX-5 hover cost): the TTypeAtResolver.Resolve answer SelectSymbolAt
    /// computed for this position, valid only while HasTypeAt is True. The undocumented-symbol
    /// branch of ComputeHoverAt asks the SAME question (same stores, path, line, column), so it
    /// reuses this instead of resolving twice -- measured 135 resolves for 100 hovers on a CLIENT
    /// copy, each one an index round-trip of several queries.</summary>
    HasTypeAt     : Boolean        ;
    TypeAt        : TTypeAtResult  ;
  end;

  /// <summary>Which precedence step decided a file's project context (spec 1b):
  /// startup args, the client/IDE, the owning .dproj, a .dlcontext.json (only
  /// when no .dproj exists), the central defaults, or nothing (placeholder).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Server.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspContextSource = (lcsStartup, lcsClient, lcsDproj, lcsContextFile, lcsDefaults, lcsPlaceholder);

  /// <summary>The resolved build context of one source file -- what the Delphi
  /// IDE would call the active project and platform for it.</summary>
  /// <remarks>
  /// Plain value record. Project = '' means no project is known; the
  /// answer set is then the platform library (plus an ephemeral index of the
  /// file). PlatformDefaulted = the platform came from the central defaults or
  /// the Win64 placeholder, not from the project.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.ComputeFileContext (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ContextNotice (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.DbSetFor (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.FileContext (DRagLint.LSP.Server.pas) ? (+4 more)</para>
  /// <para>Used in units: DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspFileContext = record
    Project, Platform, Config, TargetCompiler: string;
    Source           : TLspContextSource;
    PlatformDefaulted: Boolean;
    /// <summary>`projectDb` / `libraryDb` of the .dlcontext.json that applied, or ''.</summary>
    ProjectDbOverride, LibraryDbOverride: string;
    /// <summary>A .dlcontext.json found stale (its .dproj changed) and bypassed, or ''.</summary>
    StaleContextFile: string;
    /// <summary>The other projects that also hold this file, for display, or ''. The one
    /// in Project is the first in a fixed order (manifest order for an index, nearest
    /// then path order for a project file); this names what it was chosen over.</summary>
    AlsoHeldBy: string;
  end;

  /// <summary>The authoritative DB pair for one (project, platform): the
  /// project's own index and that platform's library index; '' = none.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.CLI.MakeLspContextDbResolver (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.MakeLspLintUnitScope (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.MakeProxyLintUnitScope (DRagLint.CLI.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.ContextFooter (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ContextNotice (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.DbSetFor (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.QueueContextNotification (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.RunFullRulesLint (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.StoreSet (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.StoresForFile (DRagLint.LSP.Server.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspDbSet = record
    ProjectDb, LibraryDb: string;
    /// <summary>152b DBS (O4): the platform's FURTHER library sections, in manifest
    /// order, after LibraryDb (the first). Filled only by the manifest resolver
    /// (TLspContextDbResolver); empty for --db lists, a context file's libraryDb and
    /// the central defaults' library. StoreSet opens them after LibraryDb, so
    /// first-wins on a duplicate name keeps the first library's symbol.</summary>
    ExtraLibraryDbs: TArray<string>;
  end;

  /// <summary>Resolves (project file, platform) to its DB pair with the CLI's
  /// consumer-DB logic (`resolve-dbs --project X --platform P`). AProject = ''
  /// asks for the platform library only.</summary>
  /// <param name="AProject"><!-- drag-lint:auto type -->const string</param>
  /// <param name="APlatform"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->TLspDbSet</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Server.pas), DRagLint.CLI.MakeLspContextDbResolver (DRagLint.CLI.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspContextDbResolver = reference to function(const AProject, APlatform: string): TLspDbSet;

  /// <summary>2.3 G1LSPSRC23: installs the used-unit source of the file being linted (the {$IF} symbol
  /// table of its owning project DB) and returns a guard that restores the previous source when released.</summary>
  /// <param name="APath">The file about to be linted.</param>
  /// <param name="ADbs">Its DB set (TLSPServer.DbSetFor).</param>
  /// <returns>The guard, or nil when the file has no owning project DB (the startup source then stays).</returns>
  TLspLintUnitScope = reference to function(const APath: string; const ADbs: TLspDbSet): IInterface;

  // Language Server Protocol over stdio with Content-Length framing.
  // Implements the subset that's actually useful when backed by a static
  // symbol index: initialize, shutdown, workspace/symbol,
  // textDocument/definition, textDocument/references.
  //
  // v0.6 did NOT implement textDocument/didChange - files are indexed via
  // `drag-lint index` ahead of time, and a re-index is sub-second per file.
  //
  // v(live-buffer) REVISITED, and the distinction the original note missed:
  // that argument is about the INDEX, but didChange is about the CURSOR. A
  // client's position describes its BUFFER, and the buffer diverges from disk
  // on the first keystroke. Without an overlay every position lookup read
  // disk, so a symbol the user could see on screen resolved to '' and hover
  // returned null -- reported 2026-08-18 for `AExceptionInfo.Assign`, typed
  // but unsaved. didChange is now accepted (full sync) and stored in
  // TLiveDocuments; SYMBOL RESOLUTION still comes from the index, so the
  // original reasoning is intact -- only the text under the caret is live.
  /// <summary><!-- drag-lint:auto sum -->Language Server Protocol over stdio with
  /// Content-Length framing. Implements the subset that's actually useful when backed by
  /// a static symbol index: initialize, shutdown, workspace/symbol,
  /// textDocument/definition, textDocument/references.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto -->v0.6 did NOT implement textDocument/didChange - files are indexed via
  /// `drag-lint index` ahead of time, and a re-index is sub-second per file.
  ///
  /// v(live-buffer) REVISITED, and the distinction the original note missed: that argument is about
  /// the INDEX, but didChange is about the CURSOR. A client's position describes its BUFFER, and
  /// the buffer diverges from disk on the first keystroke. Without an overlay every position lookup
  /// read disk, so a symbol the user could see on screen resolved to '' and hover returned null --
  /// reported 2026-08-18 for `AExceptionInfo.Assign`, typed but unsaved. didChange is now accepted
  /// (full sync) and stored in TLiveDocuments; SYMBOL RESOLUTION still comes from the index, so the
  /// original reasoning is intact -- only the text under the caret is live.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]declaration (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.AnnounceOpen (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.Answer (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.AnswerOnWorker (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.BuildScopedDiagnostics (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.ComputeCompletion (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.ComputeDefinition (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.ComputeHover (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.FollowReindex (DRagLint.LSP.Proxy.Merge.pas),
  /// [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.HoverAnswer (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.HoverText (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.LaneServer (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.MergeDiagnostics (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.NavAnswer (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.NoteWatchedFiles (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.OpenServer (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.PickupContext (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.RecordRequest (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.TakeDeferHover (DRagLint.LSP.Proxy.Merge.pas),
  /// [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.TrackDocument (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Server.TLspServerContextAdapter.Create (DRagLint.LSP.Server.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.LSP.Proxy.Merge, DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLSPServer = class;

  /// <summary>One step to run on a server.</summary>
  TLspServerStep = reference to procedure(AServer: TLSPServer);
  /// <summary>Receives a step that brings a second server over the same databases up to date.</summary>
  TLspServerStepSink = reference to procedure(const AStep: TLspServerStep);

  TLSPServer = class  // dl:ok high-coupling@41f2 -- the one object that answers every request of the protocol, so it knows the class behind each answer
    strict private
      FStore       : ISymbolStore        ; { v0.40.3: FStores[0]; kept for legacy single-store callers }
      FStores      : TArray<ISymbolStore>; { v0.40.3: every --db opened, queried + merged across all }
      /// <summary>The path each FStores entry was opened from, same order and
      /// length.</summary>
      /// <remarks>Kept only so caller queries can tell a platform LIBRARY index
      /// from a project one -- scanning the library by name is what made
      /// find-callers take ~20 s, and callers of project code are not in it.
      /// ISymbolStore does not expose its own path, and widening that interface
      /// for one caller-scoping rule would be the larger change.</remarks>
      FStorePaths  : TArray<string>      ;
      { 1.52 FUSCOPE: the Find Usages scope of textDocument/references (client setting
        dragLint.usagesScope, default symbol) and the project group file scope group reads
        (dragLint.usagesGroup). }
      FUsagesScope : TUsageScope         ;
      FUsagesGroup : string              ;
      { GATE-B (1.66): textDocument/rename builds its proved edits on a scratch mirror before it replies (client setting
        dragLint.renameCompileGate, default off). }
      FRenameCompileGate: Boolean;
      { INBOX-lsp-hover-unindexed-file-resolves-library-symbol (2026-08-27).
      An EPHEMERAL, single-unit index for a hovered file that NO configured
      store owns -- a loose unit, another repo, anything open after Close All.

      WHY IT HAS TO EXIST. ComputeHover takes the first store that has the
      NAME, and the call-site safety net (TTypeAtResolver.Resolve) anchors to
      the store that OWNS the hovered file. With no owner there is nothing to
      anchor to, so hovering `Apply` in a loose file rendered
      Bde.DBTables.TDataSetUpdateObject.Apply -- measured 0 hits in DataCopy's
      index, 192 in library-Win64, and the file itself in neither. Confidently
      wrong, with no wording anywhere saying the answer came from a different
      program.

      SCOPE IS ONE UNIT, and that is the owner's ruling, not an optimisation:
      a loose file can sit in a directory of thousands, and hover must stay
      interactive. The store is PREPENDED, never substituted, so every library
      answer a loose file legitimately needs still arrives (guarded as NC1 in
      DLTester DLT.T4fs3.LspHoverUnindexedFile).

      CACHE KEY is path + last-write time, so repeated hovers in the same file
      cost one parse; evicted on didClose and on Destroy. It indexes what is
      ON DISK -- TIndexer reads the file itself and knows nothing of
      TLiveDocuments -- so symbols typed since the last save are not in it.
      The live overlay still supplies the TEXT under the caret, which is the
      half that decides which identifier was hovered. }
      FEphemStore  : ISymbolStore        ;
      FEphemFile   : string              ; { the one path FEphemStore covers }
      FEphemStamp  : TDateTime           ; { its last-write time when indexed }
      FEphemDbPath : string              ; { temp .sqlite to delete on eviction }

      FStdIn       : THandleStream       ;
      FLinter      : TLinter             ;
      FShuttingDown: Boolean             ;
      FControl     : TControlChannel     ; { nil = no channel (every mode but lsp); not owned }
      FFullRules   : Boolean             ; { C1: --full-rules; OFF by default }
      FExceptionFacts: Boolean           ; { D1 (wave 148): Raises: hover line + exception code lens; ON by default, lsp --no-exception-facts }
      { 151 CF (LX-5 hover cost): the last tree IdentifierAtPosition parsed, keyed by the path
        and the PREPROCESSED bytes the parser saw (so a context switch that changes the active
        IFDEF branches, or an edit, is a miss). Owned; freed on replacement and in Destroy.
        Main-thread only, like every hover. See IdentTreeFor. }
      FIdentTree    : TTSTree            ;
      FIdentTreePath: string             ;
      FIdentTreePre : TBytes             ;
      { 151 CF (LX-5 hover cost): the index ExceptionFactLines reads the Raises: line from,
        kept open for the last DB path instead of opened per hover. Owned; dropped when that
        DB is re-indexed (ReindexFinished) and in Destroy. Main thread only. }
      FExcIndex     : TChartsIndex       ;
      FExcIndexPath : string             ;
      { one per index asked so far: each keeps the type tree of its index. Owned; dropped with the stores (ReindexFinished) }
      FImplCounters : TObjectList<TImplementorCounter>;
      { file -> its last callerCounts reply behind the state of the indexes it came from (NotesState) }
      FNotes        : TDictionary<string, string>;
      { index -> its state when IndexStateFor last looked }
      FIndexStates  : TDictionary<string, string>;
      { the request for the notes of a file (callerCounts, codeLens) that is being answered; '' = none }
      FCountId      : string             ;
      FCountUri     : string             ;
      FCountStopped : Boolean            ; { it was cancelled, or its file closed }
      FFullRulesSuperseded: Boolean      ; { the last RunFullRulesLint child was discarded because a newer save, or the closing, of the same file was waiting }
      FReadBehind   : Boolean            ; { 2.15: a full check runs: messages are read on behind the first one that has to wait }
      FFormShown    : TDictionary<string, Boolean>; { 2.16: lower(path) of a unit whose form file has findings at the client }
      FHeld         : TDictionary<string, THeldFindings>; { 2.15: lower(path) of an open file -> the answer of its last full check, shown until the next one }
      FStartProject : string             ; { C15: explicit --project the CLI was started with, or '' }
      FStartPlatform: string             ; { C15: explicit --platform the CLI was started with, or '' }
      FStartupTargetCompiler  : string             ; { 1.38: explicit --target-compiler the CLI was started with, or '' }
      { S0 feature registry: one instance per registered TLspFeature class, owned;
        the method table points into it (not owned). FContext is the adapter
        every feature is handed -- see DRagLint.LSP.Context. }
      FFeatures       : TObjectList<TLspFeature>         ;
      FFeatureByMethod: TDictionary<string, TLspFeature> ;
      FContext        : ILspServerContext                ;
    strict private type
      { LSP-1 CORE: one opened (project DB, library DB) pair; Stores excludes
        the ephemeral index. }
      /// <summary><!-- drag-lint:auto sum -->LSP-1 CORE: one opened (project DB, library
      /// DB) pair; Stores excludes the ephemeral index.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.OpenStoreOf (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.StorePathOf (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.StoreSet (DRagLint.LSP.Server.pas)</para>
      /// <para>Used in units: DRagLint.LSP.Server</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TStoreSet = record
        Key   : string;
        Stores: TArray<ISymbolStore>;
        Paths : TArray<string>;
      end;
      { LSP-1 CORE: one background re-index of a project DB that needs re-resolve. }
      /// <summary><!-- drag-lint:auto sum -->LSP-1 CORE: one background re-index of a
      /// project DB that needs re-resolve.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.LSP.Server.pas)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TReindexState = (risRunning, risDone, risFailed);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.Destroy (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.ProjectDbIncompleteReason (DRagLint.LSP.Server.pas) ?, DRagLint.LSP.Server.TLSPServer.StartReindex (DRagLint.LSP.Server.pas) (+4 more)</para>
      /// <para>Used in units: DRagLint.LSP.Server</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TReindexRun = record
        Db, Dproj, LogPath, Reason: string;
        State  : TReindexState;
        Process: THandle;
      end;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.FileContext (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidOpenOrSave (DRagLint.LSP.Server.pas)</para>
      /// <para>Used in units: DRagLint.LSP.Server</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TCtxEntry = record
        Ctx  : TLspFileContext;
        Stamp: string;   { the .dproj / .dlcontext.json write stamp the entry was resolved against }
        Checked: UInt64; { 148 LS: GetTickCount64 of the last stamp check of a project-less entry }
      end;
    strict private
      { LSP-1 CORE: per-file project context (SPEC.md 1b / 3). }
      FDbResolver    : TLspContextDbResolver;   { nil = the startup store list is the whole universe }
      FExplicitDbs   : Boolean;                 { --db was given: those DBs are the authoritative universe }
      FLintUnitScope : TLspLintUnitScope;       { 2.3 G1LSPSRC23: nil = every file lints with the startup source }
      FClientProject : string;
      FClientPlatform: string;
      FClientConfig  : string;
      FClientCtx     : TProjectContext;         { when the client named a .dlcontext.json }
      FHaveClientCtx : Boolean;
      FDefaults      : TContextDefaults;
      FDefaultsRead  : Boolean;
      FSets          : TList<TStoreSet>;        { LRU, most recent first, at most LSP_STORE_SET_LRU }
      FCtxCache      : TDictionary<string, TCtxEntry>;
      FNoticed       : TDictionary<string, Byte>; { lower(path or folder)|reason already shown }
      FNoticeWarns   : Boolean;                   { the last ContextNotice text holds a warning-level reason }
      FNearProjects  : TDictionary<string, TArray<string>>; { lower(folder) -> project files in and just under it }
      FNearStamps    : TDictionary<string, string>;          { 148 LS: lower(folder) -> the NearStamp its FNearProjects entry was listed at }
      FProjectUnits  : TObjectDictionary<string, TDictionary<string, Byte>>; { lower(project)|stamp -> lower(listed unit paths) }
      FPending       : TObjectList<TJSONObject>;  { notifications queued for the stdio loop }
      FQueueNotices  : Boolean;                   { True only inside Run: proxy mode never writes to stdout }
      FNoticeSink    : TProc<string>;           { proxy mode: where queued notifications go (the relay's client writer); nil = stdout via SendRawNotification }
      FProxyPaths    : TList<string>;           { proxy mode: files announced, re-announced when a re-index finishes }
      FLastOpenPath  : string;
      FResolved      : TDictionary<string, TLspDbSet>; { project|platform -> FDbResolver's answer }
      { LSP-1 CORE (owner ruling 2026-10-28): a project DB that needs re-resolve
        is re-indexed by a SEPARATE engine process, at most one run per DB, never
        retried after a failure. The watcher thread holds FWorkLock while it
        swaps stores, so it never interleaves with a request Run is answering. }
      FWorkLock      : TCriticalSection;
      FStopEvent     : TEvent;
      FReindex       : TDictionary<string, TReindexRun>; { lower(db) -> run }
      FReindexThreads: TObjectList<TThread>;
      FOnReindex     : TLspServerStepSink;
      { CreateLane: this server is one of two in the process. }
      FLane          : Boolean;                          { a line about a store is said once for both }
      FQuick         : Boolean;                          { answers only, never lints: leaves the process-wide lint target alone }
      FOpenDocs      : TDictionary<string, string>;      { lower(path) -> uri of every open document }
      { 1.38 target compiler: the client's targetCompiler (initializationOptions /
        draglint.setContext / didChangeConfiguration), the last gate built (one
        catalog walk per distinct target) and the target each open document's
        diagnostics were last published under. }
      FClientTarget   : string;
      FTargetGate     : TTargetRuleGate;
      FPublishedTarget: TDictionary<string, Integer>;    { lower(path) -> CompilerVersion }
      FFixDiags       : TDictionary<string, string>;     { 1.52 VSFIX: lower(path) -> JSON of the diagnostics last published, for the file-wide fix-all code actions }
      { Yield (INBOX-ide-hang-on-slow-engine section 2): messages read while a
        long request yielded, to be dispatched by Run before its next read, in
        arrival order. FInputEnded: such a read hit EOF / a cancelled read. }
      FDeferred       : TQueue<TJSONObject>              ;
      FInputEnded     : Boolean                          ;
      FYielding       : Boolean                          ;
      { v152 ASYNC: the session's deferred-hover slot (created on first use, see
        DeferredHover) and the switch that makes ComputeHoverAt render the fast
        sections only, with DEFERRED_PLACEHOLDER where the facts go. }
      FDeferredHover  : IDeferredHoverSlot               ;
      FHoverFastOnly  : Boolean                          ;
      { 1.38: resolves APath's target compiler (startup > lint config > context),
        publishes it (SetActiveTargetCompiler) and returns its gate; AError <> ''
        when the winning token is invalid -- the gate is then the default's. }
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ACtx"><!-- drag-lint:auto type -->const TLspFileContext</param>
      /// <param name="AError"><!-- drag-lint:auto type -->out string</param>
      /// <returns><!-- drag-lint:auto -->TTargetRuleGate -- Observed: FTargetGate.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto -->1.38: resolves APath's target compiler (startup &gt; lint config
      /// &gt; context), publishes it (SetActiveTargetCompiler) and returns its gate; AError
      /// &lt;&gt; '' when the winning token is invalid -- the gate is then the default's.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextNotice (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.PublishDiagnostics (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.RepublishRetargeted (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Lint.TargetCompiler.ResolveTargetCompiler, DRagLint.Lint.TargetCompiler.SetActiveTargetCompiler, DRagLint.LSP.Completion.TLspCompletion.BuildTargetGate, DRagLint.LSP.Completion.TLspCompletion.LintConfigTargetCompiler, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2</para>
      /// <para>Reads: FStartupTargetCompiler, FQuick, FTargetGate   Writes: FTargetGate</para>
      /// <seealso cref="DRagLint.Lint.TargetCompiler.ResolveTargetCompiler"/>
      /// <seealso cref="DRagLint.Lint.TargetCompiler.SetActiveTargetCompiler"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildTargetGate"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.LintConfigTargetCompiler"/>
      /// <seealso cref="System.SysUtils.ExtractFileExt"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  TargetGateFor(const APath: string; const ACtx: TLspFileContext; out AError: string): TTargetRuleGate;
      { 1.38: re-publishes every open document whose target changed with the context. }
      /// <summary><!-- drag-lint:auto sum -->1.38: re-publishes every open document whose
      /// target changed with the context.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ApplyClientContext (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.FileContext, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.PublishDiagnostics, DRagLint.LSP.Server.TLSPServer.TargetGateFor, System.Generics.Collections.TDictionary.ToArray, System.Generics.Collections.TDictionary.TryGetValue</para>
      /// <para>Reads: FOpenDocs, FPublishedTarget</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PublishDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.TargetGateFor"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.ToArray"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RepublishRetargeted;
      /// <param name="ADb"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ADproj"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextNotice (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: CloseHandle, CreateFile, Default, DRagLint.CLI.RenewHint.BuildArgsOfDb, DRagLint.CLI.RenewHint.LibraryGoneOfDb, DRagLint.Core.JobObject.CreateProcessOwnHandles, DRagLint.LSP.Server.TLSPServer.ReindexFinished, DRagLint.LSP.Server.TLSPServer.ShareReindexRun, FillChar, GetCurrentProcessId (+18 more)</para>
      /// <para>Complexity: 13 (cyclomatic, outer body), 100 lines (full implementation)</para>
      /// <para>Reads: FReindex, FStopEvent, FWorkLock, FReindexThreads</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.CLI.RenewHint.BuildArgsOfDb"/>
      /// <seealso cref="DRagLint.CLI.RenewHint.LibraryGoneOfDb"/>
      /// <seealso cref="DRagLint.Core.JobObject.CreateProcessOwnHandles"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ReindexFinished"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ShareReindexRun"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure StartReindex(const ADb, ADproj: string);
      /// <param name="AKey"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.StartReindex (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: CloseHandle, DRagLint.LSP.Server.LastLogLine, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.FlushPending, DRagLint.LSP.Server.TLSPServer.PublishDiagnostics, DRagLint.LSP.Server.TLSPServer.QueueContextNotification, DRagLint.LSP.Server.TLSPServer.ReopenDb, DRagLint.LSP.Server.TLSPServer.ShareReindexRun, DRagLint.LSP.Server.TLSPServer.StoresForFile, DRagLint.LSP.Server.TSharedHold.Create (+8 more)</para>
      /// <para>Reads: FReindex, FProxyPaths, FOpenDocs</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.LSP.Server.LastLogLine"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FlushPending"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PublishDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.QueueContextNotification"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ReindexFinished(const AKey: string);
      /// <param name="AUri"><!-- drag-lint:auto type -->const string</param>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleDidOpenOrSave (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.RefreshFileFromDisk (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ReindexFinished (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.RepublishRetargeted (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Lint.TargetCompiler.TTargetRuleGate.Drops, DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics, DRagLint.LSP.Completion.TLspCompletion.DiagnosticsFromLintJson, DRagLint.LSP.Completion.TLspCompletion.FullCheckMissing, DRagLint.LSP.Server.TLSPServer.FileContext, DRagLint.LSP.Server.TLSPServer.OwnFindings, DRagLint.LSP.Server.TLSPServer.RunFullRulesLint, DRagLint.LSP.Server.TLSPServer.SendFindings, DRagLint.LSP.Server.TLSPServer.StoresForFile, DRagLint.LSP.Server.TLSPServer.TargetGateFor (+14 more)</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 60 lines (full implementation)</para>
      /// <para>Reads: FPublishedTarget, FFullRules, FFullRulesSuperseded</para>
      /// <seealso cref="DRagLint.Lint.TargetCompiler.TTargetRuleGate.Drops"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.DiagnosticsFromLintJson"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.FullCheckMissing"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure PublishDiagnostics(const AUri, APath: string);
      { the findings of the server's own rule pass and of the store }
      function OwnFindings(const APath: string; const AGate: TTargetRuleGate): TJSONArray;
      { publishes ADiags, which it takes over, with AMissing in place of its unit-missing-from-uses entries. ALines = the text of the file on disk that
        ADiags belong to, AMissingLines = the text AMissing belongs to: when the editor has a newer one, each goes to its line there or is left out }
      procedure SendFindings(const AUri, APath: string; ADiags, AMissing: TJSONArray; const ALines, AMissingLines: TArray<string>);
      { the text the editor shows: a change that still waits in the queue, else TLiveDocuments, else the disk }
      function EditorLines(const APath: string): TArray<string>;
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.CallerSearchStores (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeExceptionFactsAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeExceptionLenses (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ExceptionFactLines (DRagLint.LSP.Server.pas) (+2 more)</para>
      /// <para>Calls: System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
      /// <para>Reads: FStores, FStorePaths, FSets</para>
      /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  StorePathOf(const AStore: ISymbolStore): string;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;ISymbolStore&gt;</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.IsLibraryPath, DRagLint.LSP.Server.TLSPServer.StorePathOf, DRagLint.LSP.Server.TLSPServer.StoresForFile</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.IsLibraryPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StorePathOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  CallerSearchStores(const APath: string): TArray<ISymbolStore>;
      /// <returns><!-- drag-lint:auto -->TContextDefaults -- Observed: FDefaults.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeFileContext (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.DbSetFor (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.LSP.Server.LibrariesVisibleToThisEngine, DRagLint.LSP.Server.TLSPServer.QueueNotification, DRagLint.Project.ContextFile.TryLoadContextDefaults/2, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, Writeln</para>
      /// <para>Reads: FDefaultsRead, FDefaults   Writes: FDefaultsRead, FDefaults</para>
      /// <seealso cref="DRagLint.LSP.Server.LibrariesVisibleToThisEngine"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.QueueNotification"/>
      /// <seealso cref="DRagLint.Project.ContextFile.TryLoadContextDefaults"/>
      /// <seealso cref="System.JSON.TJSONNumber.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  Defaults: TContextDefaults;
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '';
      /// FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTime(AFile)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.FileContext (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ProjectListsUnit (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: System.SysUtils.FormatDateTime/2</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.SysUtils.FormatDateTime"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function  DprojStamp(const AFile: string): string; static;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TLspFileContext -- Observed:
      /// Default(TLspFileContext).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.FileContext (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.LSP.Server.MarkerlessDprojPlatform, DRagLint.LSP.Server.TLSPServer.Defaults, DRagLint.LSP.Server.TLSPServer.FindListingProject, DRagLint.LSP.Server.TLSPServer.OtherOwningStores, DRagLint.LSP.Server.TLSPServer.StartupLibraryPlatformOf, DRagLint.Project.ContextFile.ContextFileFor, DRagLint.Project.ContextFile.FindProjectContextForUnit, DRagLint.Project.DefineProfile.ReadDelphiLspDefines, DRagLint.Project.DefineProfile.ReadDprojActiveSelection, DRagLint.Project.DefineProfile.TProjectProfileCache.BuildForFile, System.SysUtils.ChangeFileExt, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2</para>
      /// <para>Complexity: 46 (cyclomatic, outer body), 115 lines (full implementation)</para>
      /// <para>Reads: FStartProject, FClientProject, FHaveClientCtx, FClientCtx, FStartPlatform, FClientPlatform, FClientConfig, FClientTarget</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.LSP.Server.MarkerlessDprojPlatform"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.Defaults"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FindListingProject"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.OtherOwningStores"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StartupLibraryPlatformOf"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  ComputeFileContext(const APath: string): TLspFileContext;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
      /// LowerCase(ExtractFileName(APath)).StartsWith('library-').</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.CallerSearchStores (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HoverExtraStores (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.OtherOwningStores (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.OwningStartupProjectDb (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.StartupLibraryPlatformOf (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: System.SysUtils.ExtractFileName, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.StartsWith/1</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.SysUtils.ExtractFileName"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function  IsLibraryPath(const APath: string): Boolean; static;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; FStorePaths[I].</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DbSetFor (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.LSP.Server.TLSPServer.IsLibraryPath</para>
      /// <para>Reads: FStores, FStorePaths</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.IsLibraryPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  OwningStartupProjectDb(const APath: string): string;
      /// <param name="ADir"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.FindListingProject (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.IsProjectSearchSkipped, DRagLint.LSP.Server.NearStamp, DRagLint.LSP.Server.ProjectFilesIn, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.ExtractFileName, System.SysUtils.LowerCase/1, Writeln</para>
      /// <para>Reads: FNearProjects, FNearStamps</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.LSP.Server.IsProjectSearchSkipped"/>
      /// <seealso cref="DRagLint.LSP.Server.NearStamp"/>
      /// <seealso cref="DRagLint.LSP.Server.ProjectFilesIn"/>
      /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  NearProjects(const ADir: string): TArray<string>;
      /// <summary><!-- drag-lint:auto sum -->Does the project file LIST this exact unit
      /// path? A .dproj's DCCReference, a .dpr's `in '...'`, each resolved from the
      /// project's own folder -- so a relocated checkout still matches, and a same-named
      /// unit elsewhere never does. Memoised per project + stamp: the files of one folder
      /// share one read.</summary>
      /// <param name="AProject"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AUnitLower"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False;
      /// Units.ContainsKey(AUnitLower).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.FindListingProject (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.LSP.Server.TLSPServer.DprojStamp, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileExt, System.SysUtils.ExtractFilePath, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, Writeln</para>
      /// <para>Reads: FProjectUnits</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DprojStamp"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  ProjectListsUnit(const AProject, AUnitLower: string): Boolean;
      /// <summary><!-- drag-lint:auto sum -->1.44 lspctx: the project of a unit no index
      /// holds -- a worktree, a copy, a unit not indexed yet, an index mid-rebuild.
      /// Climbs from the unit's folder to the repository root (at most
      /// LSP_PROJECT_SEARCH_LEVELS without one), looking at each level in the folder and
      /// its immediate sub-folders, because a project is often a SIBLING of the unit's
      /// folder (src\cli\drag-lint.dproj, src\report\X.pas), not an ancestor. The nearest
      /// level with a project LISTING the unit wins, then path order; AOthers names the
      /// rest. Only ever a project that lists this exact path: never a guess.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AOthers"><!-- drag-lint:auto type -->out string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; P.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeFileContext (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.DirWalk.ParentDirOrEmpty, DRagLint.LSP.Server.IsRepositoryRoot, DRagLint.LSP.Server.TLSPServer.NearProjects, DRagLint.LSP.Server.TLSPServer.ProjectListsUnit, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileName, System.SysUtils.ExtractFilePath, System.SysUtils.LowerCase/1</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 19 lines (full implementation)</para>
      /// <para>Mutates: AOthers (out)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.DirWalk.ParentDirOrEmpty"/>
      /// <seealso cref="DRagLint.LSP.Server.IsRepositoryRoot"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.NearProjects"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ProjectListsUnit"/>
      /// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  FindListingProject(const APath: string; out AOthers: string): string;
      /// <summary><!-- drag-lint:auto sum -->The startup project stores holding APath
      /// other than AProject's own, by DB file name, or ''. Already-open stores, one
      /// indexed lookup each, once per file (FCtxCache).</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AProject"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeFileContext (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.LSP.Server.TLSPServer.IsLibraryPath, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileName, System.SysUtils.SameText/2</para>
      /// <para>Reads: FStores, FStorePaths</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.IsLibraryPath"/>
      /// <seealso cref="System.SysUtils.ChangeFileExt"/>
      /// <seealso cref="System.SysUtils.ExtractFileName"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  OtherOwningStores(const APath, AProject: string): string;
      /// <summary><!-- drag-lint:auto sum -->The platform of the startup library store
      /// holding APath, or '': a library unit's platform is known even though it has no
      /// project.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '';
      /// Copy(ChangeFileExt(ExtractFileName(FStorePaths[I]), ''), Length(LIBRARY_PREFIX)
      /// + 1, MaxInt).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeFileContext (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.LSP.Server.TLSPServer.IsLibraryPath, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileName</para>
      /// <para>Reads: FStores, FStorePaths</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.IsLibraryPath"/>
      /// <seealso cref="System.SysUtils.ChangeFileExt"/>
      /// <seealso cref="System.SysUtils.ExtractFileName"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  StartupLibraryPlatformOf(const APath: string): string;
      /// <param name="APlatform"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextNotice (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.DbSetFor (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileName, System.SysUtils.SameText/2</para>
      /// <para>Reads: FStorePaths</para>
      /// <seealso cref="System.SysUtils.ChangeFileExt"/>
      /// <seealso cref="System.SysUtils.ExtractFileName"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  StartupLibraryFor(const APlatform: string): string;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ACtx"><!-- drag-lint:auto type -->const TLspFileContext</param>
      /// <returns><!-- drag-lint:auto -->TLspDbSet -- Observed: Default(TLspDbSet).</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextFooter (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.OwnFindings (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ProjectDbFor (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.QueueContextNotification (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.RunFullRulesLint (DRagLint.LSP.Server.pas) (+1 more)</para>
      /// <para>Calls: Default, DRagLint.LSP.Server.DefaultsLibraryDbFor, DRagLint.LSP.Server.TLSPServer.Defaults, DRagLint.LSP.Server.TLSPServer.OwningStartupProjectDb, DRagLint.LSP.Server.TLSPServer.StartupLibraryFor, FDbResolver, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, Writeln</para>
      /// <para>Complexity: 26 (cyclomatic, outer body), 57 lines (full implementation)</para>
      /// <para>Reads: FDbResolver, FExplicitDbs, FResolved</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.LSP.Server.DefaultsLibraryDbFor"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.Defaults"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.OwningStartupProjectDb"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StartupLibraryFor"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  DbSetFor(const APath: string; const ACtx: TLspFileContext): TLspDbSet;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->ISymbolStore -- Observed: nil; S.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ExtraScopeStores (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ReopenDb (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.StoreSet (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.IndexRunState.IndexRunNote, DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue, DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, DRagLint.Doc.Facts.ClearDocFactsMemos, DRagLint.LSP.Server.TLSPServer.OpenReaderStore.Say, DRagLint.LSP.Server.TSharedHold.Create, DRagLint.Storage.Schema.IsSchemaReadable, DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create, System.SysUtils.Format/2, Writeln</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.IndexRunState.IndexRunNote"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent"/>
      /// <seealso cref="DRagLint.Doc.Facts.ClearDocFactsMemos"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.OpenReaderStore.Say"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function  OpenReaderStore(const APath: string; ASayOnce: Boolean = False): ISymbolStore; static;
      { Drops what is held of ADb (cached sets, memos, counters) and opens it again. }
      procedure ReopenDb(const ADb: string);
      { Hands the state of a re-index run to OnReindex. }
      procedure ShareReindexRun(const ARun: TReindexRun);
      { The run another server started or finished; a finished one reopens its database here too. }
      procedure TakeReindexRun(const ARun: TReindexRun);
      /// <param name="ADbs"><!-- drag-lint:auto type -->const TLspDbSet</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;ISymbolStore&gt; -- Observed:
      /// E.Stores.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextFooter (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.StoresForFile (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.OpenReaderStore, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.Insert, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Complexity: 15 (cyclomatic, outer body), 40 lines (full implementation)</para>
      /// <para>Reads: FSets, FStorePaths, FStores, FLane</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.OpenReaderStore"/>
      /// <seealso cref="System.Generics.Collections.TList.Delete"/>
      /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
      /// <seealso cref="System.Generics.Collections.TList.Insert"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  StoreSet(const ADbs: TLspDbSet): TArray<ISymbolStore>;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ACtx"><!-- drag-lint:auto type -->const TLspFileContext</param>
      /// <param name="ADbs"><!-- drag-lint:auto type -->const TLspDbSet</param>
      /// <param name="AQueue"><!-- drag-lint:auto type -->Boolean</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; ContextNotice(APath,
      /// ACtx, ADbs, AQueue); Acc.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextFooter (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ContextNotice (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.QueueContextNotification (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.StoresForFile (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.IndexRunState.IndexRunNote, DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue, DRagLint.Lint.TargetCompiler.CompilerDisplayName, DRagLint.LSP.Server.TLSPServer.ContextNotice, DRagLint.LSP.Server.TLSPServer.ContextNotice.Add, DRagLint.LSP.Server.TLSPServer.ContextNotice.AddAdvice, DRagLint.LSP.Server.TLSPServer.OpenStoreOf, DRagLint.LSP.Server.TLSPServer.ProjectDbIncompleteReason, DRagLint.LSP.Server.TLSPServer.StartReindex, DRagLint.LSP.Server.TLSPServer.StartupLibraryFor (+10 more)</para>
      /// <para>Complexity: 27 (cyclomatic, outer body), 114 lines (full implementation)</para>
      /// <para>Reads: FExplicitDbs, FReindex, FQueueNotices   Writes: FNoticeWarns</para>
      /// <para>Recursive</para>
      /// <seealso cref="DRagLint.Core.IndexRunState.IndexRunNote"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
      /// <seealso cref="DRagLint.Lint.TargetCompiler.CompilerDisplayName"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ContextNotice.Add"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ContextNotice.AddAdvice"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  ContextNotice(const APath: string; const ACtx: TLspFileContext; const ADbs: TLspDbSet; AQueue: Boolean): string;
      /// <summary>The store this server already has open on a database.</summary>
      /// <param name="ADb">Index file path.</param>
      /// <returns>The store of the startup set or of a cached per-context set; nil when the database is not open.</returns>
      function  OpenStoreOf(const ADb: string): ISymbolStore;
      /// <param name="AProjectDb"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextNotice (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue, DRagLint.LSP.Server.JsonStrOf, DRagLint.LSP.Server.TLSPServer.OpenStoreOf, System.Generics.Collections.TDictionary.TryGetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.ExpandFileName, System.SysUtils.GetEnvironmentVariable, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.Trim, TJSONObject</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 37 lines (full implementation)</para>
      /// <para>Reads: FReindex</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
      /// <seealso cref="DRagLint.LSP.Server.JsonStrOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.OpenStoreOf"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
      /// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  ProjectDbIncompleteReason(const AProjectDb: string): string;
      /// <param name="AMethod"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextNotice.Add (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ContextNotice.AddAdvice (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.Defaults (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.QueueContextNotification (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.QueueUnreadFiles (DRagLint.LSP.Server.pas) (+1 more)</para>
      /// <para>Calls: System.Generics.Collections.TList.Add, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Reads: FQueueNotices, FPending</para>
      /// <seealso cref="System.Generics.Collections.TList.Add"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure QueueNotification(const AMethod: string; AParams: TJSONObject);
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ApplyClientContext (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidOpenOrSave (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ReindexFinished (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.ContextNotice, DRagLint.LSP.Server.TLSPServer.DbSetFor, DRagLint.LSP.Server.TLSPServer.FileContext, DRagLint.LSP.Server.TLSPServer.FileToUri, DRagLint.LSP.Server.TLSPServer.QueueNotification, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Reads: FQueueNotices, FNoticeWarns</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ContextNotice"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DbSetFor"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileToUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.QueueNotification"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure QueueContextNotification(const APath: string);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ReindexFinished (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.Run (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.SendRawNotification, FNoticeSink, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.JSON.TJSONAncestor.ToJSON/0</para>
      /// <para>Reads: FPending, FNoticeSink</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendRawNotification"/>
      /// <seealso cref="System.Generics.Collections.TList.Clear"/>
      /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FlushPending;
      /// <param name="AObj"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleDidChangeConfiguration (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleInitialize (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleSetContext (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.LSP.Server.JsonStrOf, DRagLint.LSP.Server.TLSPServer.QueueContextNotification, DRagLint.LSP.Server.TLSPServer.RepublishRetargeted, DRagLint.Project.ContextFile.TryLoadProjectContext, System.Generics.Collections.TDictionary.Clear, System.SysUtils.ExpandFileName, System.SysUtils.TStringHelper.EndsWith/2, Writeln</para>
      /// <para>Reads: FClientCtx, FCtxCache, FLastOpenPath   Writes: FHaveClientCtx, FClientCtx, FClientProject, FClientPlatform, FClientConfig, FClientTarget</para>
      /// <seealso cref="DRagLint.LSP.Server.JsonStrOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.QueueContextNotification"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.RepublishRetargeted"/>
      /// <seealso cref="DRagLint.Project.ContextFile.TryLoadProjectContext"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ApplyClientContext(const AObj: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: JsonStrOf(AParams,
      /// 'command') = LSP_CMD_SET_CONTEXT.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.JsonStrOf, DRagLint.LSP.Server.TLSPServer.ApplyClientContext, DRagLint.LSP.Server.TLSPServer.SendError, DRagLint.LSP.Server.TLSPServer.SendResult, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetValue, System.JSON.TJSONObject.GetValue, TJSONArray, TJSONObject</para>
      /// <seealso cref="DRagLint.LSP.Server.JsonStrOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendError"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendResult"/>
      /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  HandleSetContext(const AId: TJSONValue; const AParams: TJSONObject): Boolean;
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.HasContextKeys, DRagLint.LSP.Server.JsonStrOf, DRagLint.LSP.Server.TLSPServer.ApplyClientContext, DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile, DRagLint.LSP.Server.TLSPServer.ApplyUsageSettings, DRagLint.LSP.Server.TLSPServer.FileFromUri, System.JSON.TJSONObject.GetValue, TJSONObject</para>
      /// <seealso cref="DRagLint.LSP.Server.HasContextKeys"/>
      /// <seealso cref="DRagLint.LSP.Server.JsonStrOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyUsageSettings"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDidChangeConfiguration(const AParams: TJSONObject);
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.WithContextFooter (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.LSP.Server.TLSPServer.ContextNotice, DRagLint.LSP.Server.TLSPServer.DbSetFor, DRagLint.LSP.Server.TLSPServer.FileContext, DRagLint.LSP.Server.TLSPServer.StoreSet, System.SysUtils.ExtractFileName, System.SysUtils.Format/2</para>
      /// <para>Reads: FStores</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ContextNotice"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DbSetFor"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoreSet"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  ContextFooter(const APath: string): string;
      { battery-138: hover and draglint/hoverBundle append the SAME footer, so the
        bundle's markdown stays byte-identical to textDocument/hover (R5). }
      /// <summary><!-- drag-lint:auto sum -->battery-138: hover and draglint/hoverBundle
      /// append the SAME footer, so the bundle's markdown stays byte-identical to
      /// textDocument/hover (R5).</summary>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <param name="AMd"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.ContextFooter, DRagLint.LSP.Server.TLSPServer.PositionParams</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ContextFooter"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PositionParams"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  WithContextFooter(const AParams: TJSONObject; const AMd: string): string;
      /// <summary>Dispatches one JSON-RPC message to its handler.</summary>
      /// <param name="AMsg">The message; not freed here, the caller owns it.</param>
      /// <returns>False for `exit` (the loop must end), True otherwise.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.Run (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.YieldToPendingRequests (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.CLI.Unreadable.NoteRequestError, DRagLint.LSP.Context.TLspFeature.Handle, DRagLint.LSP.Server.TLSPServer.CountBegins, DRagLint.LSP.Server.TLSPServer.HandleCallerCounts, DRagLint.LSP.Server.TLSPServer.HandleCodeAction, DRagLint.LSP.Server.TLSPServer.HandleCompletion, DRagLint.LSP.Server.TLSPServer.HandleDeferHover, DRagLint.LSP.Server.TLSPServer.HandleDefinition, DRagLint.LSP.Server.TLSPServer.HandleDidChange, DRagLint.LSP.Server.TLSPServer.HandleDidChangeConfiguration (+19 more)</para>
      /// <para>Returns: True; False</para>
      /// <para>Complexity: 34 (cyclomatic, outer body), 68 lines (full implementation)</para>
      /// <para>Reads: FFeatureByMethod, FContext</para>
      /// <para>Catches: ECountStopped (swallowed); Exception (swallowed)</para>
      /// <seealso cref="DRagLint.CLI.Unreadable.NoteRequestError"/>
      /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Handle"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.CountBegins"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.HandleCallerCounts"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.HandleCodeAction"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function DispatchMessage(const AMsg: TJSONObject): Boolean;
      /// <summary>True when a whole message can be read from stdin without
      /// blocking: a pipe with bytes waiting (PeekNamedPipe) or a file not at
      /// its end. A console or any other handle answers False -- never yield.</summary>
      /// <returns>True when a read would not block; False after FInputEnded.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.YieldToPendingRequests (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: GetFileType, PeekNamedPipe, System.Classes.TStream.GetPosition, System.Classes.TStream.GetSize</para>
      /// <para>Returns: False; PeekNamedPipe(H, nil, 0, nil, @Avail, nil) and (Avail &gt; 0); FStdIn.Position &lt; FStdIn.Size</para>
      /// <para>Reads: FInputEnded, FStdIn</para>
      /// <seealso cref="System.Classes.TStream.GetPosition"/>
      /// <seealso cref="System.Classes.TStream.GetSize"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function InputPending: Boolean;
      /// <summary>Called by a long request between its batches: reads every
      /// message already waiting and dispatches the hover-class ones at once,
      /// deferring anything else (and everything after it) to Run.</summary>
      /// <remarks>
      /// Single-threaded: it runs INSIDE the long handler, so a served
      /// hover sees the same stores. Order-preserving: once one message is
      /// deferred no later one is served early, so a hover can never overtake
      /// a didChange it was sent after. Not re-entrant (FYielding).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HoverStillWanted (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.WaitFullRulesChild (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.YieldWhileCounting (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.CLI.Unreadable.NoteRequestError, DRagLint.LSP.Server.TLSPServer.DispatchMessage, DRagLint.LSP.Server.TLSPServer.InputPending, DRagLint.LSP.Server.TLSPServer.ReadMessage, DRagLint.LSP.Server.TLSPServer.SendError, System.Generics.Collections.TQueue.Enqueue, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.TryGetValue/2, System.SysUtils.SameText/2, Writeln</para>
      /// <para>Complexity: 23 (cyclomatic, outer body), 62 lines (full implementation)</para>
      /// <para>Reads: FYielding, FDeferred, FCountId, FCountUri   Writes: FYielding, FInputEnded, FCountStopped</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <seealso cref="DRagLint.CLI.Unreadable.NoteRequestError"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DispatchMessage"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.InputPending"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ReadMessage"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendError"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure YieldToPendingRequests;
      /// <summary>YieldToPendingRequests inside a request for the notes of a file.</summary>
      /// <exception cref="ECountStopped">That request was cancelled, or its file was closed.</exception>
      procedure YieldWhileCounting;
      /// <summary>What the notes of a file depend on.</summary>
      /// <param name="AStores">The indexes that know it.</param>
      /// <returns>A line that changes with every write to one of them; '' without an index and if one cannot tell its state.</returns>
      class function NotesState(const AStores: TArray<ISymbolStore>): string; static;
      /// <summary>Names the request for the notes of a file that begins; nil ends it.</summary>
      /// <param name="AId">Its id.</param>
      /// <param name="AParams">`{textDocument:{uri}}`.</param>
      procedure CountBegins(const AId: TJSONValue; const AParams: TJSONObject);
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (FControl &lt;&gt; nil) and
      /// FControl.StandDownRequested.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.Run (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.TControlChannel.StandDownRequested</para>
      /// <para>Reads: FControl</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.StandDownRequested"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StandDownTaken: Boolean;
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: ReadMessage.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.Run (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.TControlChannel.EnterRead, DRagLint.Core.ControlChannel.TControlChannel.LeaveRead, DRagLint.LSP.Server.TLSPServer.ReadMessage</para>
      /// <para>Reads: FControl</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.EnterRead"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.LeaveRead"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ReadMessage"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ReadMessageGuarded: TJSONObject;
      /// <summary>Does any CONFIGURED store hold a files row for this path?</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <remarks>
      /// The same probe TTypeAtResolver.Resolve uses to pick its
      /// Primary store, run against the already-open stores. Deliberately NOT
      /// DRagLint.Storage.FileMembership.DbContainsFile, which opens a second
      /// connection per database and would put a file-open on the hover path
      /// for the common, owned case.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.SendFindings (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath</para>
      /// <para>Reads: FStores</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  AnyStoreOwns(const APath: string): Boolean;
      /// <summary>Release the ephemeral index and delete its temp database.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.Destroy (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidChangeWatchedFiles (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidClose (DRagLint.LSP.Server.pas)</para>
      /// <para>Reads: FEphemDbPath   Writes: FEphemStore, FEphemFile, FEphemStamp, FEphemDbPath</para>
      /// <para>Catches: Exception (empty)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DropEphemeralStore;
      /// <summary>Index APath alone into a fresh ephemeral store.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AStamp"><!-- drag-lint:auto type -->TDateTime</param>
      /// <returns>True when the store now holds a files row for APath.</returns>
      /// <remarks>
      /// Never raises: a failure leaves the caller with the ordinary
      /// store list, i.e. the old behaviour. A wrong hover is a defect; a dead
      /// server is a worse one.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.StoresForFile (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: AssignFile, CloseFile, DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts, DRagLint.Core.Indexer.TIndexer.Create/2, DRagLint.Core.Indexer.TIndexer.IndexFile, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.Migrate, DRagLint.Core.Interfaces.ISymbolStore.ResolveAncestry, DRagLint.Core.Interfaces.ISymbolStore.ResolveHelpers, DRagLint.Core.Interfaces.ISymbolStore.ResolveUnitUseTargets (+12 more)</para>
      /// <para>Returns: False; True</para>
      /// <para>Reads: FEphemDbPath   Writes: FEphemDbPath, FEphemStore, FEphemFile, FEphemStamp</para>
      /// <para>Catches: Exception (empty); Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.Create"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.IndexFile"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.Migrate"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  BuildEphemeralStore(const APath: string; AStamp: TDateTime): Boolean;
    public { proxy notices }
      /// <summary>2.7 LOCK27: queues one window/showMessage warning per file that the requests since the last call could not read (another
      /// program holds it). Such a file is never a diagnostic.</summary>
      /// <remarks>Called after every request; FlushPending sends what it queued.</remarks>
      procedure QueueUnreadFiles;
      /// <summary>Proxy mode: lets this server queue draglint/context and window/showMessage notifications and auto re-index a DB marked needs-re-resolve, delivering every notification through ASink instead of stdout.</summary>
      /// <param name="ASink">Receives the notification as one JSON-RPC text (no framing); called under the work lock, from the announcing worker or a re-index watcher thread. Must be thread-safe.</param>
      /// <remarks>
      /// Direct mode (Run) is unchanged and never calls this. A started re-index is keyed by DB, so it runs at most once per DB and is never retried.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.AnnounceOpen (DRagLint.LSP.Proxy.Merge.pas)</para>
      /// <para>Writes: FNoticeSink, FQueueNotices</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure EnableProxyNotices(const ASink: TProc<string>);
      /// <summary>Proxy mode: announces APath's context (draglint/context with its notice) to the sink and starts the background re-index when its project DB needs one.</summary>
      /// <param name="APath">Full path of the document the client opened.</param>
      /// <remarks>
      /// No-op unless EnableProxyNotices was called. Call from the merge worker, never from the relay pumps.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.AnnounceOpen (DRagLint.LSP.Proxy.Merge.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.FlushPending, DRagLint.LSP.Server.TLSPServer.QueueContextNotification, DRagLint.LSP.Server.TLSPServer.StoresForFile, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains</para>
      /// <para>Reads: FNoticeSink, FWorkLock, FProxyPaths   Writes: FLastOpenPath</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FlushPending"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.QueueContextNotification"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <seealso cref="System.Generics.Collections.TList.Add"/>
      /// <seealso cref="System.Generics.Collections.TList.Contains"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AnnounceProxyOpen(const APath: string);
      /// <summary>Proxy mode: runs AWork while no finished re-index can swap the stores or clear the caches of this server.</summary>
      /// <param name="AWork">The answer to compute; it must not wait for the relay.</param>
      /// <remarks>The plain server holds the same lock for every request (Run). May be nested on one thread.</remarks>
      procedure RunExclusive(const AWork: TProc);
      /// <summary>The state of the indexes that answer for a file. The first call after another process wrote to one of them also
      /// drops what this server keeps from it.</summary>
      /// <param name="APath">The file.</param>
      /// <param name="ADbs">Receives the files of these indexes.</param>
      /// <returns>A line that changes with every write to one of these indexes; '' without one or when one cannot tell its state.</returns>
      /// <remarks>Call inside RunExclusive. Comparable only within one server: the counters belong to its connections.</remarks>
      function  IndexStateFor(const APath: string; out ADbs: TArray<string>): string;
    public { S0: reached by TLspServerContextAdapter; A3 fix 2: and by the merge proxy (DRagLint.LSP.Proxy.Merge), so its completion sees a file no index owns }
      /// <summary>The store list to answer a request about APath with: FStores
      /// unchanged when some store owns the file, else the ephemeral
      /// single-unit store PREPENDED to FStores.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;ISymbolStore&gt;</returns>
      /// <remarks>
      /// NOT thread-safe: building or replacing the ephemeral store mutates
      /// FEphemStore / FEphemFile / FEphemStamp. Call it only from the thread
      /// that owns this server (the stdio loop, or the merge proxy's worker).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.ComputeCompletion (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.CallerSearchStores (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeCallerCounts (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeDefinition (DRagLint.LSP.Server.pas) (+16 more)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore, DRagLint.LSP.Server.TLSPServer.ContextNotice, DRagLint.LSP.Server.TLSPServer.DbSetFor, DRagLint.LSP.Server.TLSPServer.FileContext, DRagLint.LSP.Server.TLSPServer.StoreSet, System.SysUtils.ExtractFileExt, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 41 lines (full implementation)</para>
      /// <para>Reads: FStores, FEphemStore, FEphemFile, FEphemStamp</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ContextNotice"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DbSetFor"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  StoresForFile(const APath: string): TArray<ISymbolStore>;
    strict private
      /// <summary><!-- drag-lint:auto sum -->Callers use it to let the file's OWN
      /// declaration win outright. Accumulating across every store is right for a
      /// multi-DB project, where the same name legitimately lives in several project
      /// databases; it is wrong for a loose file, where the library's namesakes are noise
      /// in front of the declaration the reader is standing on. Scoped deliberately: for
      /// a file some index DOES own, StoresForFile returns FStores unchanged, this
      /// returns False, and every request behaves exactly as it did before.</summary>
      /// <param name="AStores"><!-- drag-lint:auto type -->const TArray&lt;ISymbolStore&gt;</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (FEphemStore &lt;&gt; nil)
      /// and (Length(AStores) &gt; 0) and (AStores[0] = FEphemStore).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeDefinition (DRagLint.LSP.Server.pas)</para>
      /// <para>Reads: FEphemStore</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  EphemeralLeads(const AStores: TArray<ISymbolStore>): Boolean;
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: nil;
      /// TJSONObject(Parsed).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ReadMessageGuarded (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.YieldToPendingRequests (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Char, Copy, System.Classes.THandleStream.Read, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStrings.GetEnumerator, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.StrToIntDef (+8 more)</para>
      /// <para>Complexity: 14 (cyclomatic, outer body), 64 lines (full implementation)</para>
      /// <para>Reads: FStdIn</para>
      /// <para>Pure</para>
      /// <seealso cref="System.Classes.THandleStream.Read"/>
      /// <seealso cref="System.Classes.TStringList.Add"/>
      /// <seealso cref="System.Classes.TStringList.Create"/>
      /// <seealso cref="System.Classes.TStrings.GetEnumerator"/>
      /// <seealso cref="System.Classes.TStringsEnumerator.GetCurrent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ReadMessage: TJSONObject  ;
    private { S0: the send/URI helpers TLspServerContextAdapter forwards to }
      /// <param name="AObj"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleCompletion (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleInitialize (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleShutdown (DRagLint.LSP.Server.pas) (+5 more)</para>
      /// <para>Calls: AnsiString, GetStdHandle, Move, System.JSON.TJSONAncestor.ToJSON/0, System.SysUtils.IntToStr/1, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8, WriteFile</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure SendMessage        (const AObj: TJSONObject); static;
      /// <summary><!-- drag-lint:auto sum -->SendRawNotification sends a notification (no
      /// id) with Content-Length framing. Identical to SendMessage but semantically
      /// distinct -- used for server-pushed notifications such as
      /// textDocument/publishDiagnostics.</summary>
      /// <param name="AObj"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.FlushPending (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.PublishEmptyDiagnostics (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.SendFindings (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLspServerContextAdapter.Notify (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.SendMessage</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendMessage"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SendRawNotification(const AObj: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="ACode"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AMessage"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleCallerCounts (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleSetContext (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HoverStillWanted (DRagLint.LSP.Server.pas) (+3 more)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.SendMessage, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONAncestor.Create, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendMessage"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Create"/>
      /// <seealso cref="System.JSON.TJSONNumber.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SendError(const AId: TJSONValue; ACode: Integer; const AMessage: string);
      /// <summary>GATE-B (1.66): the rename compile gate's switch and the client's project and platform.</summary>
      /// <param name="AProject">Out: the client's project; '' when it named none.</param>
      /// <param name="APlatform">Out: the client's platform; '' = Win64.</param>
      /// <returns>True when the client set renameCompileGate.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLspServerContextAdapter.RenameCompileGate (DRagLint.LSP.Server.pas)</para>
      /// <para>Returns: FRenameCompileGate</para>
      /// <para>Reads: FClientProject, FClientPlatform, FRenameCompileGate</para>
      /// <para>Mutates: AProject (out), APlatform (out)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function RenameCompileGateFor(out AProject, APlatform: string): Boolean;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: PathToFileUri(APath).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.BuildRemoveUnusedSourceAction (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeExceptionFactsAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.LocationFromRef/2 (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/2 (DRagLint.LSP.Server.pas) (+2 more)</para>
      /// <para>Calls: DRagLint.LSP.Completion.PathToFileUri</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.LSP.Completion.PathToFileUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FileToUri  (const APath: string): string; static;
      /// <summary>Sends {jsonrpc, id, result} -- the envelope every request
      /// handler answers with.</summary>
      /// <param name="AId">The request id, cloned; nil omits the id pair (the
      /// shape the handlers have always sent).</param>
      /// <param name="AResult">CONSUMED, also when sending raises; nil sends
      /// result null.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCallerCounts (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDefinition (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleSetContext (DRagLint.LSP.Server.pas) (+2 more)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.SendMessage, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONAncestor.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Catches: Exception (re-raise)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendMessage"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SendResult(const AId: TJSONValue; AResult: TJSONValue);
    strict private
      /// <summary>Reads textDocument.uri and position.line/character.</summary>
      /// <param name="AParams">The request params; may be nil.</param>
      /// <param name="APath">Receives the local path.</param>
      /// <param name="ALine0">Receives the 0-based line (0 when unparsable).</param>
      /// <param name="ACol0">Receives the 0-based column (0 when unparsable).</param>
      /// <returns>False when AParams, textDocument or position is missing.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDeferHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDefinition (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas) (+2 more)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.FileFromUri, System.JSON.TJSONObject.GetValue, System.SysUtils.StrToIntDef</para>
      /// <para>Returns: True</para>
      /// <para>Mutates: APath (out), ALine0 (out), ACol0 (out)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="System.SysUtils.StrToIntDef"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function PositionParams(const AParams: TJSONObject; out APath: string; out ALine0, ACol0: Integer): Boolean;
      /// <summary>The selection half of hover: which symbol APath:ALine0:ACol0
      /// means, given the identifier already read there.</summary>
      /// <param name="AStores">StoresForFile(APath).</param>
      /// <param name="APath">The local path.</param>
      /// <param name="AIdent">IdentifierAtPosition at the position; not an intrinsic.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based column.</param>
      /// <param name="ASel">Receives the selection; valid only on True.</param>
      /// <returns>False when no store has a symbol named AIdent.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ResolveSymbolAt (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4, System.SysUtils.SameText/2</para>
      /// <para>Returns: False; True</para>
      /// <para>Complexity: 24 (cyclomatic, outer body), 120 lines (full implementation)</para>
      /// <para>Mutates: ASel (out)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function SelectSymbolAt(const AStores: TArray<ISymbolStore>; const APath, AIdent: string; ALine0, ACol0: Integer; out ASel: TSymbolSelection): Boolean; static;
      /// <summary>ComputeHover for an already-parsed position.</summary>
      /// <param name="APath">The local path.</param>
      /// <param name="ALine">0-based line.</param>
      /// <param name="ACol">0-based column.</param>
      /// <param name="AOut">As for ComputeHover.</param>
      /// <returns>As for ComputeHover.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverMarkdown (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverMarkdownOf (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.LiveDocs.TLiveDocuments.Readable, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Core.Model.IsCompilerIntrinsic, DRagLint.Doc.Facts.FormatHoverCalledFromLine, DRagLint.Doc.Facts.TDocFactsBuilder.Build, DRagLint.Doc.FromBase.HoverDoc, DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines (+38 more)</para>
      /// <para>Returns: False; True</para>
      /// <para>Complexity: 55 (cyclomatic, outer body), 348 lines (full implementation)</para>
      /// <para>Reads: FStores, FHoverFastOnly</para>
      /// <para>Mutates: AOut (out)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Readable"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
      /// <seealso cref="DRagLint.Core.Model.IsCompilerIntrinsic"/>
      /// <seealso cref="DRagLint.Doc.Facts.FormatHoverCalledFromLine"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      /// <param name="ADeclFile">'' = the symbol the position means to the index (SelectSymbolAt).
      /// Otherwise the local path of the declaration the hover must describe (SelectDeclaredAt); no
      /// indexed symbol there, or more than one, makes the result False.</param>
      /// <param name="ADeclLine">1-based line in ADeclFile; read only with ADeclFile.</param>
      function ComputeHoverAt(const APath: string; ALine, ACol: Integer; out AOut: THoverComputation; const ADeclFile: string = ''; ADeclLine: Integer = 0): Boolean;
      /// <summary>1.71 HOVERLINK: the one symbol named AIdent whose declaration, forward
      /// declaration or implementation starts at a given line of a given file.</summary>
      /// <param name="AStores">Searched in order; the first store with a match decides.</param>
      /// <param name="AIdent">The name under the cursor; case does not matter.</param>
      /// <param name="ADeclFile">Local path of the declaring file.</param>
      /// <param name="ADeclLine">1-based line in ADeclFile.</param>
      /// <param name="ASel">Receives the symbol as a narrowed, single-candidate selection.</param>
      /// <returns>False when no symbol matches, or more than one does.</returns>
      class function SelectDeclaredAt(const AStores: TArray<ISymbolStore>; const AIdent, ADeclFile: string; ADeclLine: Integer; out ASel: TSymbolSelection): Boolean; static;
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Context.TLspFeature.AddCapabilities, DRagLint.LSP.Server.HasContextKeys, DRagLint.LSP.Server.JsonStrOf, DRagLint.LSP.Server.TLSPServer.ApplyClientContext, DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile, DRagLint.LSP.Server.TLSPServer.ApplyUsageSettings, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.SendMessage, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent (+17 more)</para>
      /// <para>Complexity: 16 (cyclomatic, outer body), 99 lines (full implementation)</para>
      /// <para>Reads: FFeatures, FExceptionFacts</para>
      /// <seealso cref="DRagLint.LSP.Context.TLspFeature.AddCapabilities"/>
      /// <seealso cref="DRagLint.LSP.Server.HasContextKeys"/>
      /// <seealso cref="DRagLint.LSP.Server.JsonStrOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleInitialize(const AId: TJSONValue; const AParams: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.SendMessage, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONAncestor.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Writes: FShuttingDown</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendMessage"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleShutdown(const AId: TJSONValue);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.ComputeWorkspaceSymbols, DRagLint.LSP.Server.TLSPServer.SendResult, System.JSON.TJSONObject.GetValue</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeWorkspaceSymbols"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendResult"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleWorkspaceSymbol(const AId: TJSONValue; const AParams: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.ComputeDefinition, DRagLint.LSP.Server.TLSPServer.PositionParams, DRagLint.LSP.Server.TLSPServer.SendResult, System.JSON.TJSONArray.Create/0</para>
      /// <para>Reads: FStores</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeDefinition"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PositionParams"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendResult"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDefinition     (const AId: TJSONValue; const AParams: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.ComputeReferences, DRagLint.LSP.Server.TLSPServer.PositionParams, DRagLint.LSP.Server.TLSPServer.SendResult, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.GetValue, TJSONBool</para>
      /// <para>Reads: FStores</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PositionParams"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendResult"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleReferences     (const AId: TJSONValue; const AParams: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Deferred.HoverKey, DRagLint.LSP.Deferred.IDeferredHoverSlot.BeginComplete, DRagLint.LSP.Deferred.IDeferredHoverSlot.Decide, DRagLint.LSP.Deferred.IDeferredHoverSlot.EndComplete, DRagLint.LSP.Server.TLSPServer.ComputeHover, DRagLint.LSP.Server.TLSPServer.DeferredHover, DRagLint.LSP.Server.TLSPServer.HoverSlowWork, DRagLint.LSP.Server.TLSPServer.HoverStillWanted, DRagLint.LSP.Server.TLSPServer.PositionParams, DRagLint.LSP.Server.TLSPServer.SendResult, DRagLint.LSP.Server.TLSPServer.WithContextFooter, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Pure</para>
      /// <para>Writes: FHoverFastOnly</para>
      /// <seealso cref="DRagLint.LSP.Deferred.HoverKey"/>
      /// <seealso cref="DRagLint.LSP.Deferred.IDeferredHoverSlot.BeginComplete"/>
      /// <seealso cref="DRagLint.LSP.Deferred.IDeferredHoverSlot.Decide"/>
      /// <seealso cref="DRagLint.LSP.Deferred.IDeferredHoverSlot.EndComplete"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeHover"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleHover          (const AId: TJSONValue; const AParams: TJSONObject);
      /// <summary>Resolves a hover position to markdown plus the indexed symbol
      /// behind it, without writing a reply.</summary>
      /// <param name="AParams">The request's params; a textDocument/position pair.</param>
      /// <param name="AOut">Receives the computation; only valid when True is
      /// returned. See THoverComputation for which fields HasSymbol gates.</param>
      /// <returns>True when the position produced hover content. False for every
      /// case that historically answered a null result -- no stores, malformed
      /// params, no identifier under the cursor, or no symbol matching it.</returns>
      /// <remarks>
      /// Extracted verbatim from HandleHover so the bundle cannot
      /// resolve a different symbol than the plain hover does for the same
      /// position. Every former `result: null` exit became `Exit(False)`; no
      /// resolution rule changed.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.LSP.Server.TLSPServer.ComputeHoverAt, DRagLint.LSP.Server.TLSPServer.PositionParams</para>
      /// <para>Returns: False; ComputeHoverAt(Path, Line, Col, AOut)</para>
      /// <para>Reads: FStores</para>
      /// <para>Mutates: AOut (out)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeHoverAt"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PositionParams"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  ComputeHover         (const AParams: TJSONObject; out AOut: THoverComputation): Boolean;
      /// <summary>Answers `draglint/hoverBundle`: hover markdown, the structured
      /// hover model, and both caller row sets, in ONE reply.</summary>
      /// <param name="AId">The request id; the reply is addressed to it.</param>
      /// <param name="AParams">A textDocument/position pair, as for hover.</param>
      /// <remarks>
      /// Exists because the IDE popup previously cost four engine round
      /// trips -- this request plus three drag-lint.exe spawns that re-opened,
      /// from cold, the very indexes this server already holds open. Opens no
      /// database of its own.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.Core.LiveDocs.TLiveDocuments.Readable, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines, DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines, DRagLint.Hover.Renderer.BuildHoverModel, DRagLint.Hover.Renderer.RenderHoverJson/2, DRagLint.Index.Manifest.LoadDocComplexityMin, DRagLint.LSP.Deferred.HoverKey (+42 more)</para>
      /// <para>Complexity: 43 (cyclomatic, outer body), 337 lines (full implementation)</para>
      /// <para>Reads: FStores   Writes: FHoverFastOnly</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Readable"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
      /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
      /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
      /// <seealso cref="DRagLint.Hover.Renderer.BuildHoverModel"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleHoverBundle    (const AId: TJSONValue; const AParams: TJSONObject);
      /// <summary>v152 ASYNC: the session's deferred-hover slot, created on first use.</summary>
      /// <returns>The slot; owned by the server (reference-counted field).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleDeferHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverCancel (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HoverStillWanted (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Deferred.NewDeferredHoverSlot</para>
      /// <para>Returns: FDeferredHover</para>
      /// <para>Reads: FDeferredHover   Writes: FDeferredHover</para>
      /// <para>Owns returned: borrowed</para>
      /// <seealso cref="DRagLint.LSP.Deferred.NewDeferredHoverSlot"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  DeferredHover: IDeferredHoverSlot;
      /// <summary>v152 ASYNC: a checkpoint of a deferred second step. Serves what
      /// arrived meanwhile (YieldToPendingRequests), then answers AId with
      /// RequestCancelled when the run was abandoned.</summary>
      /// <param name="AId">The request being answered.</param>
      /// <param name="ARunSerial">The run's serial; 0 = not a deferred second step (always True, no yield).</param>
      /// <returns>False when the run was abandoned and AId already answered.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HoverSlowWork (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Deferred.IDeferredHoverSlot.Abandoned, DRagLint.LSP.Server.TLSPServer.DeferredHover, DRagLint.LSP.Server.TLSPServer.SendError, DRagLint.LSP.Server.TLSPServer.YieldToPendingRequests</para>
      /// <para>Returns: True; not DeferredHover.Abandoned(ARunSerial)</para>
      /// <seealso cref="DRagLint.LSP.Deferred.IDeferredHoverSlot.Abandoned"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DeferredHover"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendError"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.YieldToPendingRequests"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  HoverStillWanted(const AId: TJSONValue; ARunSerial: Integer): Boolean;
      /// <summary>v152 ASYNC: the test switch's artificial slow section
      /// (DRAGLINT_TEST_HOVER_SLOW_MS), in SLOW_SLICE_MS slices with a
      /// HoverStillWanted checkpoint after each.</summary>
      /// <param name="AId">The request being answered.</param>
      /// <param name="ARunSerial">As for HoverStillWanted.</param>
      /// <returns>False when the run was abandoned and AId already answered.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleHover (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Deferred.InjectedHoverSlowMs, DRagLint.LSP.Server.TLSPServer.HoverStillWanted, Sleep</para>
      /// <para>Returns: True</para>
      /// <seealso cref="DRagLint.LSP.Deferred.InjectedHoverSlowMs"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.HoverStillWanted"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  HoverSlowWork(const AId: TJSONValue; ARunSerial: Integer): Boolean;
      /// <summary>v152 ASYNC: `draglint/deferHover` -- the client will complete
      /// the next hoverBundle at this position in two steps.</summary>
      /// <param name="AParams">A TextDocumentPositionParams.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Deferred.HoverKey, DRagLint.LSP.Deferred.IDeferredHoverSlot.Announce, DRagLint.LSP.Server.TLSPServer.DeferredHover, DRagLint.LSP.Server.TLSPServer.PositionParams</para>
      /// <seealso cref="DRagLint.LSP.Deferred.HoverKey"/>
      /// <seealso cref="DRagLint.LSP.Deferred.IDeferredHoverSlot.Announce"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DeferredHover"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PositionParams"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDeferHover(const AParams: TJSONObject);
      /// <summary>v152 ASYNC: `$/cancelRequest` -- abandons a deferred hover's
      /// running second step, or the running count of a file's notes; other requests are not cancellable.</summary>
      /// <param name="AParams">`{id}` of the cancelled request.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Deferred.IDeferredHoverSlot.CancelRequest, DRagLint.LSP.Server.TLSPServer.DeferredHover, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONObject.GetValue</para>
      /// <para>Reads: FCountId   Writes: FCountStopped</para>
      /// <seealso cref="DRagLint.LSP.Deferred.IDeferredHoverSlot.CancelRequest"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DeferredHover"/>
      /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleHoverCancel(const AParams: TJSONObject);
      /// <summary>Answers `draglint/callerCounts`: the caller count for EVERY
      /// routine in one file, in a single round trip.</summary>
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams">`{textDocument:{uri}}`.</param>
      /// <remarks>
      /// Reply: {counts:[{line,count}], implementors:[{line,count}], exceptions:[{line,title}]},
      /// every line 0-based; `exceptions` (wave 149 LX) carries the exception lens title
      /// ('raises 2 types, handles 1 type') per routine declaration line, [] under
      /// lsp --no-exception-facts -- the RAD Studio lens reads this reply, not textDocument/codeLens.
      /// Replaces one engine SPAWN PER METHOD in the plugin's code-lens
      /// cache. Measured on DataCopy's uMainZeissCopy: 77 methods x 165 ms =
      /// 12.7 s of serial process starts to label one file. Every store consulted
      /// here is already open.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.ComputeCallerCounts, DRagLint.LSP.Server.TLSPServer.ComputeExceptionLenses, DRagLint.LSP.Server.TLSPServer.ComputeImplementorCounts, DRagLint.LSP.Server.TLSPServer.CountBegins, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.NotesState, DRagLint.LSP.Server.TLSPServer.SendError, DRagLint.LSP.Server.TLSPServer.SendResult, DRagLint.LSP.Server.TLSPServer.StoresForFile, System.Generics.Collections.TDictionary.AddOrSetValue (+12 more)</para>
      /// <para>Pure</para>
      /// <para>Reads: FNotes</para>
      /// <para>Catches: ECountStopped (swallowed); Exception (re-raise)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeCallerCounts"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeExceptionLenses"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeImplementorCounts"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.CountBegins"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleCallerCounts   (const AId: TJSONValue; const AParams: TJSONObject);
      /// <summary>Answers `draglint/usages`: the same payload
      /// `usages --format json` prints, built from the stores already open on
      /// this server.</summary>
      /// <param name="AId">JSON-RPC id; nil for a notification.</param>
      /// <param name="AParams">`name` (required), `width`, `depth`.</param>
      /// <remarks>
      /// Replaces a PROCESS SPAWN per user-initiated Find Usages --
      /// measured at 1,678 ms with the library index open versus 163 ms without,
      /// nearly all of it opening databases this server already holds. The reply
      /// shape is deliberately identical to the CLI verb's, and
      /// DLTester DLT.T4fs5.LspUsagesGuard compares the two so they cannot
      /// drift apart.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.CLI.Wiring.ResolvedImpactLevels, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.FindTransitiveCallers, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Model.TSymbolKindHelper.ToText, DRagLint.LSP.Server.TLSPServer.ExtraScopeStores (+34 more)</para>
      /// <para>Complexity: 51 (cyclomatic, outer body), 268 lines (full implementation)</para>
      /// <para>Reads: FUsagesGroup, FStores, FStorePaths</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.CLI.Wiring.ResolvedImpactLevels"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindTransitiveCallers"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleUsages         (const AId: TJSONValue; const AParams: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.SendMessage, DRagLint.LSP.Server.TLSPServer.StoresForFile, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONArray.Create/0, System.JSON.TJSONBool.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONObject.GetValue, System.SysUtils.StrToIntDef</para>
      /// <para>Reads: FStores</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendMessage"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleCompletion     (const AId: TJSONValue; const AParams: TJSONObject);
      /// <param name="AId"><!-- drag-lint:auto type -->const TJSONValue</param>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.SendMessage, System.JSON.TJSONAncestor.Clone, System.JSON.TJSONAncestor.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONObject.GetValue, System.SysUtils.StrToIntDef</para>
      /// <para>Reads: FStore</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendMessage"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Clone"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleSignatureHelp  (const AId: TJSONValue; const AParams: TJSONObject);
      /// <summary>Code actions for a given range. Generates actions to insert
      /// reviewed-markers for drag-lint findings.</summary>
      /// <param name="AId">Request id from the client.</param>
      /// <param name="AParams">textDocument/codeAction request parameters (textDocument, range, context).</param>
      /// <remarks>
      /// Responds with a JSON array of CodeAction objects or null.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.ReadBytes, DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions, DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/3, DRagLint.LSP.Completion.TLspCompletion.BuildFixActions, DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesActions, DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics, DRagLint.LSP.Server.BuildFixAllActions, DRagLint.LSP.Server.CodeActionKindRequested, DRagLint.LSP.Server.MoveDisableRuleActionsLast, DRagLint.LSP.Server.TLSPServer.BuildRemoveUnusedSourceAction (+21 more)</para>
      /// <para>Complexity: 20 (cyclomatic, outer body), 143 lines (full implementation)</para>
      /// <para>Reads: FStore, FFixDiags</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadBytes"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildFixActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesActions"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleCodeAction(const AId: TJSONValue; const AParams: TJSONObject);
      /// <summary>Publishes diagnostics for an opened or saved document. When no store owns the file (AnyStoreOwns false, e.g. another worktree's copy) every drag-lint finding is tagged source "drag-lint (unowned)" instead of "drag-lint", so the reader can see it is not backed by a project index; owned files keep "drag-lint".</summary>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Remove, DRagLint.Core.LiveDocs.TLiveDocuments.SetText, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.PublishDiagnostics, DRagLint.LSP.Server.TLSPServer.QueueContextNotification, DRagLint.LSP.Server.TLSPServer.StoresForFile, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.JSON.TJSONAncestor.Value, System.JSON.TJSONObject.GetValue, System.SysUtils.LowerCase/1</para>
      /// <para>Reads: FCtxCache, FOpenDocs   Writes: FLastOpenPath</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Remove"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.SetText"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PublishDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.QueueContextNotification"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDidOpenOrSave(const AParams: TJSONObject);
      /// <summary>C1: runs `ParamStr(0) lint "AFile" --json` out-of-process and returns its stdout.</summary>
      /// <param name="AFile">Absolute path of the saved file.</param>
      /// <param name="AJson">Receives lint's stdout when the run succeeded.</param>
      /// <param name="ARule">When non-empty, passed as `--rule` so the child computes that rule only
      /// (auto uses on save asks for unused-unit-in-uses alone).</param>
      /// <param name="AMeanwhile">Called once while the child works, for what this process can do itself; nil = nothing.</param>
      /// <returns>True when the child exited 0 or 1 with a JSON array. The budget (LintChildTimeoutMs: 8 s, 16 s for a library-owned file) is a
      /// STALL budget: a child still printing or burning CPU is never killed, however long it takes; False on a spawn failure, a stall
      /// (no output and no CPU for the whole budget; the child is terminated), a child superseded by a newer save of the same file
      /// (terminated, FFullRulesSuperseded) or a bad exit.</returns>
      /// <remarks>
      /// Blocks the calling thread while the child makes progress (hovers are served between slices). The child never inherits the
      /// server's stdin/stdout: its handles are a temp file and NUL.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.BuildRemoveUnusedSourceAction (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.PublishDiagnostics (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: AMeanwhile, CloseHandle, CreateFile, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.JobObject.CreateProcessOwnHandles, DRagLint.Core.LintBudget.LintChildTimeoutMs, DRagLint.LSP.Server.TLSPServer.DbSetFor, DRagLint.LSP.Server.TLSPServer.FileContext, DRagLint.LSP.Server.TLSPServer.WaitFullRulesChild, FillChar (+11 more)</para>
      /// <para>Returns: False; (ExitCode &lt;= LINT_EXIT_INCOMPLETE) and AJson.TrimLeft.StartsWith('[')</para>
      /// <para>Complexity: 22 (cyclomatic, outer body), 107 lines (full implementation)</para>
      /// <para>Reads: FStores, FStorePaths, FStartProject, FStartPlatform</para>
      /// <para>Catches: Exception (empty); Exception (re-raise); Exception (swallowed)</para>
      /// <para>Mutates: AJson (out)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.JobObject.CreateProcessOwnHandles"/>
      /// <seealso cref="DRagLint.Core.LintBudget.LintChildTimeoutMs"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DbSetFor"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function RunFullRulesLint(const AFile: string; out AJson: string; const ARule: string = ''; const AMeanwhile: TProc = nil): Boolean;
      /// <summary>True when a didSave/didOpen of AFile is already waiting in the deferred queue (a NEWER save of the same file), or its didClose (2.15: nobody looks at it any more).</summary>
      /// <param name="AFile">Absolute path of the file whose lint child is running.</param>
      /// <returns>True when that child's result would be stale on arrival.</returns>
      /// <remarks>
      /// Single-threaded: reads FDeferred, which only the stdio loop (and the yield inside it) fills.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.WaitFullRulesChild (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.FileFromUri, System.Generics.Collections.TQueue.GetEnumerator, System.Generics.Collections.TQueue.TEnumerator.GetCurrent, System.Generics.Collections.TQueue.TEnumerator.MoveNext, System.JSON.TJSONObject.GetValue, System.SysUtils.SameText/2</para>
      /// <para>Returns: False</para>
      /// <para>Reads: FDeferred</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="System.Generics.Collections.TQueue.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TQueue.TEnumerator.GetCurrent"/>
      /// <seealso cref="System.Generics.Collections.TQueue.TEnumerator.MoveNext"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NewerSavePending(const AFile: string): Boolean;
      /// <summary>Waits for the lint --json child of --full-rules under a STALL budget (owner ruling 2026-11-01).</summary>
      /// <param name="AProcess">The child process.</param>
      /// <param name="AOut">The child's stdout file handle (its growth is progress).</param>
      /// <param name="ABudget">Stall budget in ms: the child is given up on only after this long with no output and no CPU.</param>
      /// <param name="AFile">The linted file; a newer save or the closing of it supersedes the child.</param>
      /// <param name="ASupersedable">False for rule-scoped runs (code action), which are never superseded.</param>
      /// <returns>True when the child exited by itself; False on a stall or when superseded (FFullRulesSuperseded tells which).
      /// The caller terminates the child on False.</returns>
      /// <remarks>
      /// Between 200 ms slices it serves waiting hovers (YieldToPendingRequests), so a slow child never freezes the editor.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.RunFullRulesLint (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.NewerSavePending, DRagLint.LSP.Server.TLSPServer.YieldToPendingRequests, GetFileSize, GetProcessTimes, GetTickCount64, PInt64, WaitForSingleObject</para>
      /// <para>Returns: False; True</para>
      /// <para>Writes: FFullRulesSuperseded</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.NewerSavePending"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.YieldToPendingRequests"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function WaitFullRulesChild(AProcess, AOut: THandle; ABudget: Cardinal; const AFile: string; ASupersedable: Boolean): Boolean;
      /// <summary>Auto uses on save: the source.removeUnusedImports action for APath, or nil.</summary>
      /// <param name="APath">The file the codeAction request names.</param>
      /// <param name="ABufferText">The editor's text, ANSI-decoded as the indexer decodes bytes.</param>
      /// <returns>A new action the caller owns; nil when the drop gate is closed, the child
      /// lint fails, or nothing is removable.</returns>
      /// <remarks>
      /// The gate (buffer hash = indexed hash AND whole index fresh) is checked
      /// BEFORE the child lint runs, so a closed gate costs one hash lookup and one
      /// stat sweep. Only warning-level findings are removed: an info-level one names a unit
      /// with an initialization section. The findings are recomputed by the child from the fresh index, never
      /// taken from the client: its diagnostics may predate the reference just typed.
      /// The verdict goes to stderr as `uses-on-save: drop gate buffer=.. fresh=.. directive=..`.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.LSP.Server.TLSPServer.FileToUri, DRagLint.LSP.Server.TLSPServer.RunFullRulesLint, DRagLint.LSP.UsesOnSave.TUsesOnSave.ComputeDropGate, DRagLint.LSP.UsesOnSave.TUsesOnSave.DiagnosticOfFinding, DRagLint.LSP.UsesOnSave.TUsesOnSave.RemoveUnusedEntries, DRagLint.LSP.UsesOnSave.TUsesOnSave.RemoveUnusedImportAction, DRagLint.LSP.UsesOnSave.TUsesOnSave.TextChangeEdit, DRagLint.LSP.UsesOnSave.TUsesOnSave.UnusedFindingsFromLintJson, DRagLint.LSP.UsesOnSave.TUsesOnSave.UsesClauseHasDirectiveAt (+6 more)</para>
      /// <para>Returns: nil; TUsesOnSave.RemoveUnusedImportAction(Diags, Edit, Gate)</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 39 lines (full implementation)</para>
      /// <para>Reads: FStores</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileToUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.RunFullRulesLint"/>
      /// <seealso cref="DRagLint.LSP.UsesOnSave.TUsesOnSave.ComputeDropGate"/>
      /// <seealso cref="DRagLint.LSP.UsesOnSave.TUsesOnSave.DiagnosticOfFinding"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function BuildRemoveUnusedSourceAction(const APath, ABufferText: string): TJSONObject;
      /// <summary>Stores the client's live buffer text (full sync) so position
      /// lookups see unsaved edits. See TLiveDocuments for why.</summary>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Remove, DRagLint.Core.LiveDocs.TLiveDocuments.SetText, DRagLint.LSP.Server.TLSPServer.FileFromUri, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetValue, System.JSON.TJSONObject.GetValue, TJSONObject</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 36 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Remove"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.SetText"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
      /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDidChange(const AParams: TJSONObject);
      /// <summary>Drops the live buffer, making disk authoritative again.</summary>
      /// <param name="AParams"><!-- drag-lint:auto type -->const TJSONObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Remove, DRagLint.LSP.Server.TLSPServer.DropEphemeralStore, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.PublishEmptyDiagnostics, DRagLint.Project.DefineProfile.TProjectProfileCache.Forget, System.Generics.Collections.TDictionary.Remove, System.JSON.TJSONObject.GetValue, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
      /// <para>Reads: FCtxCache, FOpenDocs, FEphemFile</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Remove"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DropEphemeralStore"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PublishEmptyDiagnostics"/>
      /// <seealso cref="DRagLint.Project.DefineProfile.TProjectProfileCache.Forget"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDidClose(const AParams: TJSONObject);
      /// <summary>Publishes an empty diagnostics array for AUri so the client drops the entries it holds.</summary>
      /// <param name="AUri">The uri string exactly as the client sent it (never re-encoded from a path), or the client keys the clear to a different document.</param>
      /// <remarks>
      /// WHY: the server publishes but never cleared, so a closed or deleted file kept its warnings in Problems forever.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleDidChangeWatchedFiles (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidClose (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.RefreshFileFromDisk (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.SendRawNotification, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SendRawNotification"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure PublishEmptyDiagnostics(const AUri: string);
      /// <summary>Handles workspace/didChangeWatchedFiles: type 3 (Deleted) clears the file diagnostics and drops its overlay/memo state; types 1/2 on a .pas/.dpr/.dpk the client has NOT open re-lint it from disk and publish.</summary>
      /// <param name="AParams">Notification params; params.changes[] of {uri, type}. nil is ignored.</param>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// Notification: no response. An open document is left alone (the editor buffer is authoritative). De-duplicated per message and capped at WATCH_REFRESH_MAX files. Never reindexes the project.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Remove, DRagLint.LSP.Server.IsLintableSource, DRagLint.LSP.Server.TLSPServer.DropEphemeralStore, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.PublishEmptyDiagnostics, DRagLint.LSP.Server.TLSPServer.RefreshFileFromDisk, DRagLint.Project.DefineProfile.TProjectProfileCache.Forget, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0 (+7 more)</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 46 lines (full implementation)</para>
      /// <para>Reads: FEphemFile, FOpenDocs</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Remove"/>
      /// <seealso cref="DRagLint.LSP.Server.IsLintableSource"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DropEphemeralStore"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PublishEmptyDiagnostics"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDidChangeWatchedFiles(const AParams: TJSONObject);
      /// <summary>Re-lints from disk every file listed in params.uris and publishes the result (draglint/refreshDiagnostics, sent by the VS Code command "Drag-Lint: Refresh Problems").</summary>
      /// <param name="AParams">Notification params; params.uris[] of uri strings. nil is ignored.</param>
      /// <remarks>
      /// Unlike didChangeWatchedFiles this also refreshes OPEN documents (the user asked explicitly), using the live buffer overlay when one exists. Bounded to WATCH_REFRESH_MAX uris per message. Never reindexes the project.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.DispatchMessage (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.RefreshFileFromDisk, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetValue, System.JSON.TJSONObject.GetValue</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.RefreshFileFromDisk"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
      /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
      /// <seealso cref="System.JSON.TJSONArray.GetValue"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleRefreshDiagnostics(const AParams: TJSONObject);
      /// <summary>Re-lints one on-disk file (or clears it when the file is gone) and publishes the result.</summary>
      /// <param name="AUri">The uri string exactly as the client sent it.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleDidChangeWatchedFiles (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleRefreshDiagnostics (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Remove, DRagLint.LSP.Server.TLSPServer.FileFromUri, DRagLint.LSP.Server.TLSPServer.PublishDiagnostics, DRagLint.LSP.Server.TLSPServer.PublishEmptyDiagnostics, DRagLint.Project.DefineProfile.TProjectProfileCache.Forget, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1</para>
      /// <para>Reads: FOpenDocs</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Remove"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileFromUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PublishDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.PublishEmptyDiagnostics"/>
      /// <seealso cref="DRagLint.Project.DefineProfile.TProjectProfileCache.Forget"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshFileFromDisk(const AUri: string);
      /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed:
      /// LocationFromSymbol(ASym, FStore).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/2</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Pure</para>
      /// <para>Reads: FStore</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.LocationFromSymbol"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LocationFromSymbol(const ASym: TSymbol   ): TJSONObject; overload;
      /// <param name="ARef"><!-- drag-lint:auto type -->const TReference</param>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: LocationFromRef(ARef,
      /// FStore).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.LocationFromRef/2</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Reads: FStore</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.LocationFromRef"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LocationFromRef   (const ARef: TReference): TJSONObject; overload;
      { v0.40.3: explicit-store overloads -- preferred for multi-DB queries
      so each Location URI resolves against the store that owns the row. }
      /// <summary><!-- drag-lint:auto sum -->v0.40.3: explicit-store overloads --
      /// preferred for multi-DB queries so each Location URI resolves against the store
      /// that owns the row.</summary>
      /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: TJSONObject.Create.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeDefinition (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeWorkspaceSymbols (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/1 (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.LSP.Server.TLSPServer.FileToUri, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileToUri"/>
      /// <seealso cref="System.JSON.TJSONNumber.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LocationFromSymbol(const ASym: TSymbol   ; const AStore: ISymbolStore): TJSONObject; overload;
      /// <param name="ARef"><!-- drag-lint:auto type -->const TReference</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: TJSONObject.Create.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.LocationFromRef/1 (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.LSP.Server.TLSPServer.FileToUri, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileToUri"/>
      /// <seealso cref="System.JSON.TJSONNumber.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LocationFromRef   (const ARef: TReference; const AStore: ISymbolStore): TJSONObject; overload;
    private { S0: TLspServerContextAdapter forwards to these two }
      // v0.7: reparse the file at APath and find the identifier text under
      // (ALine, ACol) - both 0-based (LSP convention). Returns empty string
      // if the file doesn't exist or the cursor isn't on an identifier.
      /// <summary><!-- drag-lint:auto sum -->v0.7: reparse the file at APath and find the
      /// identifier text under (ALine, ACol) - both 0-based (LSP convention). Returns
      /// empty string if the file doesn't exist or the cursor isn't on an identifier.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Trim(NodeTextLocal(Node,
      /// Source)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeDefinition (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ResolveSymbolAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLspServerContextAdapter.IdentifierAtPosition (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.DelphiName.HasNameForm, DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.LiveDocs.TLiveDocuments.Readable, DRagLint.Core.LiveDocs.TLiveDocuments.ReadBytes, DRagLint.LSP.Server.ByteCol0Of, DRagLint.LSP.Server.ContainsPosition, DRagLint.LSP.Server.FindSmallestNamedAt, DRagLint.LSP.Server.NodeTextLocal, DRagLint.LSP.Server.TLSPServer.IdentTreeFor, System.SysUtils.Trim (+7 more)</para>
      /// <para>Complexity: 19 (cyclomatic, outer body), 64 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.DelphiName.HasNameForm"/>
      /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Readable"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadBytes"/>
      /// <seealso cref="DRagLint.LSP.Server.ByteCol0Of"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IdentifierAtPosition(const APath: string; ALine, ACol: Integer): string;
      function BoundDefinition(const AStores: TArray<ISymbolStore>; const APath, AIdent: string; ALine0, ACol0: Integer; AInto: TJSONArray): Boolean;
      procedure SendFormFindings(const APath, AJson: string);
      /// <summary>151 CF: the parse tree of ASource for APath, reused from the last call when
      /// the path and the preprocessed bytes are identical, else parsed and cached.</summary>
      /// <param name="ASource">UTF-8 source of APath (overlay or disk).</param>
      /// <param name="APath">The file the source belongs to (define profile + cache key).</param>
      /// <returns>The cached tree, OWNED BY THE SERVER -- never free it; nil when the parse failed.</returns>
      /// <remarks>
      /// Measured on a CLIENT copy: 100 hovers in 8 files parsed 100 times
      /// (~9 ms each); with the cache 8 parses. Not thread-safe: main thread only.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.IdentifierAtPosition (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess, DRagLint.LSP.SyntaxTree.ParseDelphiUtf8, System.SysUtils.CompareMem, System.SysUtils.FreeAndNil, System.SysUtils.SameText/2</para>
      /// <para>Returns: FIdentTree</para>
      /// <para>Reads: FIdentTree, FIdentTreePath, FIdentTreePre   Writes: FIdentTreePath, FIdentTreePre, FIdentTree</para>
      /// <para>Owns returned: borrowed</para>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
      /// <seealso cref="DRagLint.LSP.SyntaxTree.ParseDelphiUtf8"/>
      /// <seealso cref="System.SysUtils.CompareMem"/>
      /// <seealso cref="System.SysUtils.FreeAndNil"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IdentTreeFor(const ASource: TBytes; const APath: string): TTSTree;
      /// <returns><!-- drag-lint:auto -->TLinter -- Observed: FLinter.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.OwnFindings (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLspServerContextAdapter.Linter (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Lint.Linter.TLinter.Create</para>
      /// <para>Reads: FLinter   Writes: FLinter</para>
      /// <para>Owns returned: borrowed</para>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Create"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function EnsureLinter: TLinter                                                  ;
    public
      /// <summary>Maps an LSP file:/// URI to a Windows path (percent-decoded, backslashes). Stateless.</summary>
      /// <param name="AUri"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.Answer (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.MergeDiagnostics (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.NoteWatchedFiles (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.PickupContext (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.RecordRequest (DRagLint.LSP.Proxy.Merge.pas) (+18 more)</para>
      /// <para>Calls: Copy, DRagLint.LSP.Completion.NoteClientFileUri, System.SysUtils.StringReplace, System.SysUtils.TStringHelper.StartsWith/1</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.LSP.Completion.NoteClientFileUri"/>
      /// <seealso cref="System.SysUtils.StringReplace"/>
      /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FileFromUri(const AUri : string): string;
      /// <param name="ADbPath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas), DRagLint.LSP.Server.TLSPServer.Create/1 (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.Create/1</para>
      /// <para>Overload 1 of 2</para>
      /// <para>constructor</para>
      /// <para>Recursive</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const ADbPath: string); overload;
      /// <summary>Multi-DB constructor. Opens every path READ-ONLY; a missing
      /// path, an unopenable one, and one whose schema predates this engine are
      /// each reported on stderr (the protocol channel is stdout) and skipped.
      /// The first surviving store becomes FStore for legacy code paths.</summary>
      /// <param name="ADbPaths">Index paths in priority order -- the project DB
      /// first, the platform library behind it. Empty entries are ignored.</param>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// A READER. Never calls Migrate on a --db: the owner's ruling of
      /// 2026-09-14 is that only the IDE writes an index, and a reader that
      /// migrated would upgrade the database underneath its owner. The one
      /// writable store this server owns is the ephemeral single-unit index in
      /// %TEMP% (BuildEphemeralStore), which is never a project DB.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.CreateLane (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Context.RegisteredLspFeatures, DRagLint.LSP.Context.TLspFeature.Create, DRagLint.LSP.Context.TLspFeature.Methods, DRagLint.LSP.Server.SweepStaleEphemeralStores, DRagLint.LSP.Server.TLSPServer.OpenReaderStore, DRagLint.LSP.Server.TLspServerContextAdapter.Create, GetStdHandle, System.Classes.THandleStream.Create, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey (+7 more)</para>
      /// <para>Overload 2 of 2</para>
      /// <para>constructor</para>
      /// <para>Reads: FStores, FStorePaths, FLane, FFeatures, FFeatureByMethod   Writes: FExceptionFacts, FStdIn, FLinter, FImplCounters, FNotes, FIndexStates, FStores, FStorePaths (+21 more)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.LSP.Context.RegisteredLspFeatures"/>
      /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Create"/>
      /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Methods"/>
      /// <seealso cref="DRagLint.LSP.Server.SweepStaleEphemeralStores"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.OpenReaderStore"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const ADbPaths: TArray<string>); overload;
      /// <summary>One of the two servers of `lsp --proxy`: each has its own stores and is used by one thread.</summary>
      /// <param name="ADbPaths">The databases, as for Create.</param>
      /// <param name="AQuick">True for the server that only answers hover, completion and definition: it never sets
      /// the process-wide target compiler of the lint.</param>
      /// <remarks>A line about a database (opened, refused, not found) goes to stderr once for both servers. What
      /// the two share in the process (doc-facts memos, the one-file index build) is behind one lock.</remarks>
      constructor CreateLane(const ADbPaths: TArray<string>; AQuick: Boolean);
      /// <exception cref="EThread"><!-- drag-lint:auto exc -->via System.Classes.TThread.WaitFor</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: CloseHandle, DRagLint.LSP.Server.TLSPServer.DropEphemeralStore, System.Classes.TThread.WaitFor, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.Generics.Collections.TQueue.Dequeue</para>
      /// <para>Reads: FStopEvent, FReindexThreads, FDeferred, FIdentTree, FExcIndex, FImplCounters, FNotes, FIndexStates (+18 more)   Writes: FContext, FStore</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DropEphemeralStore"/>
      /// <seealso cref="System.Classes.TThread.WaitFor"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>Tells the watchers of the re-index runs this server has started to end, and waits for them. The runs themselves go on.</summary>
      /// <param name="ATimeoutMs">How long to wait for all together.</param>
      /// <returns>False when one was still there then: the server must not be freed and the program must end without its finalization.</returns>
      /// <remarks>For the end of a process that does not free the server. The thread that uses the server must have ended, so that no new run starts.</remarks>
      function StopWatchers(ATimeoutMs: Cardinal): Boolean;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.CLI.Unreadable.BeginRequestWatch, DRagLint.CLI.Unreadable.NoteRequestError, DRagLint.Core.ControlChannel.BeatBegin, DRagLint.Core.ControlChannel.TControlChannel.BeginWork, DRagLint.Core.ControlChannel.TControlChannel.EndWork, DRagLint.LSP.Server.TLSPServer.DispatchMessage, DRagLint.LSP.Server.TLSPServer.FlushPending, DRagLint.LSP.Server.TLSPServer.QueueUnreadFiles, DRagLint.LSP.Server.TLSPServer.ReadMessageGuarded, DRagLint.LSP.Server.TLSPServer.SendError, DRagLint.LSP.Server.TLSPServer.StandDownTaken, System.Generics.Collections.TQueue.Dequeue, System.JSON.TJSONObject.GetValue, System.StrUtils.MatchText</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 49 lines (full implementation)</para>
      /// <para>Reads: FShuttingDown, FDeferred, FInputEnded, FWorkLock, FControl   Writes: FQueueNotices</para>
      /// <para>Pure</para>
      /// <para>Catches: ESourceUnreadable (swallowed)</para>
      /// <seealso cref="DRagLint.CLI.Unreadable.BeginRequestWatch"/>
      /// <seealso cref="DRagLint.CLI.Unreadable.NoteRequestError"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.BeatBegin"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.EndWork"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Run;
      /// <summary>The maintenance control channel Run cooperates with, or nil.</summary>
      /// <remarks>Not owned: the CLI creates it AFTER the stores are open (so
      /// `status` can name them) and signals it AFTER Free (so `exiting` is
      /// only ever sent once every store is closed). Run brackets its blocking
      /// stdin read and each handler for it, and leaves the loop the moment a
      /// stand-down is taken. docs\PLAN-maintenance-shutdown-channel.md.</remarks>
      property ControlChannel: TControlChannel read FControl write FControl;
      /// <summary>C1 (lsp --full-rules): when True each didOpen/didSave publishes the FULL
      /// built-in rule set, obtained by running lint --json out-of-process, instead of the
      /// BuildDiagnostics subset; compiler findings are kept. Default False.</summary>
      /// <remarks>Costs one lint run per save; the measured ms is written to stderr as
      /// drag-lint lsp: full-rules <file> <ms> ms <n> findings. Falls back to the subset (and
      /// says so on stderr) on timeout, non-zero exit or invalid JSON.</remarks>
      property FullRules: Boolean read FFullRules write FFullRules;
      /// <summary>D1 (owner ruling, wave 148): when True (the default) hover adds the routine's
      /// 'Raises:' line and textDocument/codeLens adds 'raises N types, handles M types' on a
      /// routine header, both read through DRagLint.Query.ExceptionFacts (the reader the
      /// `exception-facts verb and the MCP tool use). False = lsp --no-exception-facts:
      /// hover and lenses byte-identical to 1.46.</summary>
      property ExceptionFacts: Boolean read FExceptionFacts write FExceptionFacts;
      /// <summary>C15: the explicit --project the CLI was started with ('' when none was typed).</summary>
      /// <remarks>Set by the CLI from its parsed arguments. Forwarded to the --full-rules lint child so
      /// it resolves the same profile as the in-process lint; '' forwards nothing.</remarks>
      property StartupProject: string read FStartProject write FStartProject;
      /// <summary>C15: the explicit --platform the CLI was started with ('' when none was typed).</summary>
      /// <remarks>Set by the CLI from its parsed arguments; forwarded like StartupProject.</remarks>
      property StartupPlatform: string read FStartPlatform write FStartPlatform;
      /// <summary>1.38: the explicit --target-compiler the CLI was started with ('' when none was typed).</summary>
      /// <remarks>Set by the CLI from its parsed arguments. It beats the lint config's
      /// target_compiler and the project context's targetCompiler for every file
      /// (ResolveTargetCompiler's precedence); an invalid token is reported as a
      /// context notice and the file is linted at the default target.</remarks>
      property StartupTargetCompiler: string read FStartupTargetCompiler write FStartupTargetCompiler;
      /// <summary>LSP-1 CORE: resolves (project, platform) to its DB pair with the
      /// CLI's resolve-dbs logic; nil = only the startup stores are ever used.</summary>
      /// <remarks>Set by the CLI before Run. Called on the server's own thread.</remarks>
      property DbResolver: TLspContextDbResolver read FDbResolver write FDbResolver;
      /// <summary>LSP-1 CORE: True when the store list came from explicit --db
      /// flags. Those DBs are then the whole universe: the resolver is not
      /// consulted, the owning store is the project DB and a startup store named
      /// library-&lt;platform&gt; is that platform's library.</summary>
      property ExplicitDbs: Boolean read FExplicitDbs write FExplicitDbs;
      /// <summary>Gets a step at the start and at the end of a background re-index; run on another server over the
      /// same databases (RunExclusive), it takes over the state and reopens the database.</summary>
      /// <remarks>Called with this server's work lock held, also from the re-index watcher thread: only queue the
      /// step. Set it before the first request.</remarks>
      property OnReindex: TLspServerStepSink read FOnReindex write FOnReindex;
      /// <summary>2.3 G1LSPSRC23: scopes the used-unit source to the linted file's project for the in-process
      /// lint of PublishDiagnostics; nil = the startup source (ConfigureLspLint) answers every file.</summary>
      /// <remarks>Set by the CLI before Run. Called on the server's own thread.</remarks>
      property LintUnitScope: TLspLintUnitScope read FLintUnitScope write FLintUnitScope;
      /// <summary>LSP-1 CORE: the resolved project context of APath (SPEC.md 1b):
      /// startup args &gt; client/IDE &gt; owning .dproj &gt; .dlcontext.json (no
      /// .dproj) &gt; central defaults &gt; Win64 placeholder.</summary>
      /// <param name="APath">A source file path.</param>
      /// <returns>The context; Project = '' when none is known.</returns>
      /// <remarks>
      /// Memoised per file against the project file's write stamp; the
      /// memo is dropped on didClose and on every client context change.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ContextFooter (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.OwnFindings (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ProjectDbFor (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.PublishDiagnostics (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.QueueContextNotification (DRagLint.LSP.Server.pas) (+3 more)</para>
      /// <para>Calls: DRagLint.LSP.Server.ProjectSearchStamp, DRagLint.LSP.Server.TLSPServer.ComputeFileContext, DRagLint.LSP.Server.TLSPServer.DprojStamp, DRagLint.Project.DefineProfile.TProjectProfileCache.Forget, GetTickCount64, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
      /// <para>Returns: Entry.Ctx</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 27 lines (full implementation)</para>
      /// <para>Reads: FCtxCache</para>
      /// <seealso cref="DRagLint.LSP.Server.ProjectSearchStamp"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeFileContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.DprojStamp"/>
      /// <seealso cref="DRagLint.Project.DefineProfile.TProjectProfileCache.Forget"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  FileContext(const APath: string): TLspFileContext;
      /// <summary>2.3 LSPPROXYSRC23: the project DB that owns APath (the DB set plain lsp lints it with).</summary>
      /// <param name="APath">Source file.</param>
      /// <returns>The owning project DB path, or '' when none.</returns>
      function  ProjectDbFor(const APath: string): string;
      /// <summary>LSP-1 CORE: adopts the IDE's `&lt;Project&gt;.delphilsp.json` as the
      /// client context -- its sibling .dproj (else .dpr) is the project and its
      /// dllname the platform.</summary>
      /// <param name="AFile">The .delphilsp.json path (not a URI).</param>
      /// <remarks>
      /// Waits for the request or the re-index that works with this server now.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.LaneServer (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleDidChangeConfiguration (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleInitialize (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.LSP.Server.TLSPServer.FlushPending, DRagLint.LSP.Server.TLSPServer.QueueContextNotification, DRagLint.LSP.Server.TLSPServer.RepublishRetargeted, DRagLint.Project.DefineProfile.ReadDelphiLspDefines, System.Generics.Collections.TDictionary.Clear, System.SysUtils.ChangeFileExt, System.SysUtils.ExpandFileName, Writeln</para>
      /// <para>Reads: FWorkLock, FCtxCache, FLastOpenPath, FNoticeSink   Writes: FHaveClientCtx, FClientCtx, FClientProject, FClientPlatform, FClientConfig, FClientTarget</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FlushPending"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.QueueContextNotification"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.RepublishRetargeted"/>
      /// <seealso cref="DRagLint.Project.DefineProfile.ReadDelphiLspDefines"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ApplyClientSettingsFile(const AFile: string);
      /// <summary>The databases this server actually opened, in FStores order.</summary>
      /// <returns>Paths of the stores that opened and passed the schema check;
      /// a --db that was skipped is not in it.</returns>
      property StorePaths: TArray<string> read FStorePaths;
      /// <summary>The configured --db stores in command-line order; for a
      /// position in a file use StoresForFile, which prepends that file's own
      /// ephemeral index.</summary>
      /// <returns>A new array; empty when nothing opened. Never contains the
      /// cached loose-file index, so the answer does not depend on which file
      /// was hovered earlier.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLspServerContextAdapter.Stores (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Copy</para>
      /// <para>Returns: Copy(FStores)</para>
      /// <para>Reads: FStores</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientSettingsFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function OpenStores: TArray<ISymbolStore>;
      /// <summary>The body `textDocument/definition` answers for a position.</summary>
      /// <param name="APath">Local path of the document.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based column.</param>
      /// <returns>A NEW Location[] array, possibly empty; the caller owns it.</returns>
      /// <remarks>
      /// A parameter, variable or constant of the routine around the position leads to its own declaration alone (LocalDefinition).
      /// Otherwise every same-named declaration across StoresForFile(APath); when
      /// the file's ephemeral index leads and declares the name, only those.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.ComputeDefinition (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleDefinition (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLspServerContextAdapter.Definition (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.LSP.Server.TLSPServer.EphemeralLeads, DRagLint.LSP.Server.TLSPServer.IdentifierAtPosition, DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/2, DRagLint.LSP.Server.TLSPServer.StoresForFile, DRagLint.Query.CopyShadow.KeepSymbols, DRagLint.Query.CopyShadow.LoadShadow/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0</para>
      /// <para>Returns: Arr</para>
      /// <para>Reads: FStores</para>
      /// <para>Catches: Exception (re-raise)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.EphemeralLeads"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.IdentifierAtPosition"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.LocationFromSymbol"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeDefinition(const APath: string; ALine0, ACol0: Integer): TJSONArray;
      /// <summary>Where the parameter, variable or constant of the routine around a position is declared, read from the text the editor shows.</summary>
      /// <param name="APath">Local path of the document.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based character column.</param>
      /// <returns>A new Location (the caller owns it) of the declared name alone; nil when the name is not certainly a local one.</returns>
      function LocalDefinition(const APath: string; ALine0, ACol0: Integer): TJSONObject;
      /// <summary>The body `textDocument/references` answers for a position.</summary>
      /// <param name="APath">Local path of the document.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based column.</param>
      /// <param name="AIncludeDecl">Append the name's declarations after its references, per store.</param>
      /// <returns>A NEW Location[] array, possibly empty; the caller owns it.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.AnswerOnWorker (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLspServerContextAdapter.References (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.LSP.Server.DedupeLocations, DRagLint.LSP.Server.TLSPServer.AddBoundReferences, DRagLint.LSP.Server.TLSPServer.ExtraScopeStores, DRagLint.LSP.Server.TLSPServer.IdentifierAtPosition, DRagLint.LSP.Server.TLSPServer.LocationFromRef/2, DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/2, DRagLint.LSP.Server.TLSPServer.StorePathOf, DRagLint.LSP.Server.TLSPServer.StoresForFile, DRagLint.Query.UsageScope.IsLibraryDbPath, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, Writeln</para>
      /// <para>Returns: Arr</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 80 lines (full implementation)</para>
      /// <para>Reads: FStores, FUsagesScope, FUsagesGroup, FEphemStore</para>
      /// <para>Catches: Exception (re-raise)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.LSP.Server.DedupeLocations"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeReferences(const APath: string; ALine0, ACol0: Integer; AIncludeDecl: Boolean): TJSONArray;
      /// <summary>1.52 FUSCOPE: the references of the symbol the position is BOUND to
      /// (scope symbol), added to AArr.</summary>
      /// <param name="AArr">Receives the locations.</param>
      /// <param name="AStores">The file's stores.</param>
      /// <param name="APath">The file.</param>
      /// <param name="AIdent">The identifier at the position.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based column.</param>
      /// <param name="AIncludeDecl">Add the bound declaration too.</param>
      /// <returns>False when no store owning the file binds the position: the caller
      /// answers by name (scope project).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.LSP.Server.TLSPServer.LocationFromRef/2, DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/2, DRagLint.Query.Callers.UsageRefsForName, DRagLint.Query.UsageScope.BindUsageAt, DRagLint.Query.UsageScope.BoundUsageRefs, System.JSON.TJSONArray.AddElement</para>
      /// <para>Returns: False; True</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.LocationFromRef"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.LocationFromSymbol"/>
      /// <seealso cref="DRagLint.Query.Callers.UsageRefsForName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function AddBoundReferences(AArr: TJSONArray; const AStores: TArray<ISymbolStore>; const APath, AIdent: string;
        ALine0, ACol0: Integer; AIncludeDecl: Boolean): Boolean;
      /// <summary>1.52 FUSCOPE: reads dragLint.usagesScope / usagesGroup from a
      /// settings object (initializationOptions or the didChangeConfiguration section).</summary>
      /// <param name="ASettings">The object; nil or keys absent leave the settings as they are.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleDidChangeConfiguration (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleInitialize (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.JsonStrOf, DRagLint.Query.UsageScope.TryParseUsageScope, DRagLint.Query.UsageScope.UsageScopeChoices, System.JSON.TJSONObject.GetValue, TJSONBool, Writeln</para>
      /// <para>Writes: FUsagesScope, FUsagesGroup, FRenameCompileGate</para>
      /// <seealso cref="DRagLint.LSP.Server.JsonStrOf"/>
      /// <seealso cref="DRagLint.Query.UsageScope.TryParseUsageScope"/>
      /// <seealso cref="DRagLint.Query.UsageScope.UsageScopeChoices"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ApplyUsageSettings(const ASettings: TJSONObject);
      /// <summary>1.52 FUSCOPE: the stores scope group / everywhere adds to the open ones.</summary>
      /// <param name="AScope">The scope; symbol and project add nothing.</param>
      /// <param name="AOwnPaths">The databases already open for the question.</param>
      /// <param name="AGroup">The .groupproj scope group reads.</param>
      /// <param name="ANote">Receives DRagLint.Query.UsageScope.UsageScopeDbs's note.</param>
      /// <returns>Every other database of the scope, opened read-only; one that fails to open is skipped.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.OpenReaderStore, DRagLint.Query.UsageScope.AddUnreadIndex, DRagLint.Query.UsageScope.UsageScopeDbs, System.SysUtils.ExpandFileName, System.SysUtils.SameText/2</para>
      /// <para>Reads: FLane</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.OpenReaderStore"/>
      /// <seealso cref="DRagLint.Query.UsageScope.AddUnreadIndex"/>
      /// <seealso cref="DRagLint.Query.UsageScope.UsageScopeDbs"/>
      /// <seealso cref="System.SysUtils.ExpandFileName"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ExtraScopeStores(AScope: TUsageScope; const AOwnPaths: TArray<string>; const AGroup: string; out ANote: string): TArray<ISymbolStore>;      /// <summary>What a registered LSP feature answers for a request, without
      /// writing it anywhere: the merge proxy's way to serve a feature (stdout is
      /// the relay's, never this server's, in that mode).</summary>
      /// <param name="AMethod">The LSP method name.</param>
      /// <param name="AParams">The request's params; may be nil. Stays the caller's.</param>
      /// <returns>A NEW value the caller owns (JSON null included); nil when no
      /// feature owns AMethod or the feature answered with an error (one stderr
      /// line).</returns>
      /// <remarks>
      /// Takes the same work lock a request takes in plain mode. A raising
      /// feature raises through to the caller, which fails open.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.NavAnswer (DRagLint.LSP.Proxy.Merge.pas)</para>
      /// <para>Calls: DRagLint.LSP.Context.TLspFeature.Handle, DRagLint.LSP.Server.TLspCaptureContext.TakeResult, DRagLint.LSP.Server.TLspServerContextAdapter.Create</para>
      /// <para>Returns: nil; Capture.TakeResult</para>
      /// <para>Reads: FFeatureByMethod, FWorkLock</para>
      /// <seealso cref="DRagLint.LSP.Context.TLspFeature.Handle"/>
      /// <seealso cref="DRagLint.LSP.Server.TLspCaptureContext.TakeResult"/>
      /// <seealso cref="DRagLint.LSP.Server.TLspServerContextAdapter.Create"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeFeatureResult(const AMethod: string; const AParams: TJSONObject): TJSONValue;
      /// <summary>The body `workspace/symbol` answers for a query.</summary>
      /// <param name="AQuery">The client's query; '' answers an empty array.</param>
      /// <returns>A NEW SymbolInformation[] array, possibly empty; the caller owns it.</returns>
      /// <remarks>
      /// The names that contain the query, best match first, at most SEARCH_MAX_PROJECT and SEARCH_MAX_LIBRARY
      /// (DRagLint.LSP.SymbolSearch.SearchSymbols). HandleWorkspaceSymbol and the merge proxy (A5) both
      /// answer from it, so they cannot disagree.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.AnswerOnWorker (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleWorkspaceSymbol (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsFuzzy, DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/2, DRagLint.Query.CopyShadow.KeepSymbols, DRagLint.Query.CopyShadow.LoadShadow/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Returns: Arr</para>
      /// <para>Complexity: 18 (cyclomatic, outer body), 58 lines (full implementation)</para>
      /// <para>Reads: FStores</para>
      /// <para>Catches: Exception (re-raise)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsFuzzy"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.LocationFromSymbol"/>
      /// <seealso cref="DRagLint.Query.CopyShadow.KeepSymbols"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeWorkspaceSymbols(const AQuery: string): TJSONArray;
      /// <summary>The `counts` array `draglint/callerCounts` answers for a file:
      /// one {line, count} per routine line, 0-based: the callers bound to that very
      /// routine, as `query find-callers --qname` lists them, overloads apart. A routine without one
      /// has `possible` as well when calls of its name are bound to nothing, and `events` when
      /// its own form runs it.</summary>
      /// <param name="APath">Local path; '' answers an empty array.</param>
      /// <returns>A NEW array, empty for a file no store knows; the caller owns it.</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem; via System.Generics.Collections.TDictionary.SetItem</exception>
      /// <remarks>
      /// <para>One grouped statement per file and store, then the names without a caller in groups;
      /// between them it calls YieldToPendingRequests, so hovers sent meanwhile are answered first.</para>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCallerCounts (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLspServerContextAdapter.CallerCounts (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.CallerNotesOf, DRagLint.LSP.Server.NoteAt, DRagLint.LSP.Server.TCallerLineNote.Count, DRagLint.LSP.Server.TCallerLineNote.Merge, DRagLint.LSP.Server.TLSPServer.StoresForFile, DRagLint.LSP.Server.TLSPServer.YieldWhileCounting, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.GetKeys (+10 more)</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Catches: Exception (re-raise)</para>
      /// <seealso cref="DRagLint.LSP.Server.CallerNotesOf"/>
      /// <seealso cref="DRagLint.LSP.Server.NoteAt"/>
      /// <seealso cref="DRagLint.LSP.Server.TCallerLineNote.Count"/>
      /// <seealso cref="DRagLint.LSP.Server.TCallerLineNote.Merge"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeCallerCounts(const APath: string): TJSONArray;
      /// <summary>The implementors of the interfaces of one file and of their methods: [{line, count}], line 0-based.</summary>
      /// <param name="APath">Local path.</param>
      /// <returns>A NEW array, empty for a file no store knows; the caller owns it. The first store that knows the file answers.</returns>
      /// <exception cref="ECountStopped">The request was cancelled, or its file was closed.</exception>
      function ComputeImplementorCounts(const APath: string): TJSONArray;
      /// <summary>The exception code lenses of one file: [{line, title}], line 0-based on the
      /// routine's declaration (the caller lens line).</summary>
      /// <param name="APath">Local path of the document.</param>
      /// <returns>A new array the caller frees; [] when ExceptionFacts is off, the file is not
      /// indexed, or no routine in it raises or handles.</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
      /// <remarks>
      /// One read of DRagLint.Query.ExceptionFacts.ExceptionFactsOfFile on the first
      /// store of the file's context set that holds the file.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCallerCounts (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLspServerContextAdapter.ExceptionLenses (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.LSP.Server.TLSPServer.StorePathOf, DRagLint.LSP.Server.TLSPServer.StoresForFile, DRagLint.Query.ExceptionFacts.ExceptionFactsOfFile, DRagLint.Query.ExceptionFacts.ExceptionLensTitle, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.GetKeys (+11 more)</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 42 lines (full implementation)</para>
      /// <para>Reads: FExceptionFacts</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StorePathOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <seealso cref="DRagLint.Query.ExceptionFacts.ExceptionFactsOfFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeExceptionLenses(const APath: string): TJSONArray;
      /// <summary>Wave 149 LX: the sites behind one exception lens, for workspace/executeCommand
      /// draglint.exceptionFacts (ILspServerContext.ExceptionFactsAt).</summary>
      /// <param name="APath">Local path of the document.</param>
      /// <param name="ALine0">0-based declaration line of the routine (the lens line).</param>
      /// <returns>A new array the caller frees: [{uri, line, character, action, type, via,
      /// routine}], 0-based; [] when ExceptionFacts is off, the file is not indexed or nothing on
      /// that routine line raises or handles.</returns>
      /// <remarks>
      /// One read of ExceptionFactsOfFile, filtered on TExceptionFact.RoutineLine -- the
      /// same rows ComputeExceptionLenses titles, so the pick and the lens count agree.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLspServerContextAdapter.ExceptionFactsAt (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.LSP.Server.TLSPServer.FileToUri, DRagLint.LSP.Server.TLSPServer.StorePathOf, DRagLint.LSP.Server.TLSPServer.StoresForFile, DRagLint.Query.ExceptionFacts.ExceptionFactsOfFile, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 33 lines (full implementation)</para>
      /// <para>Reads: FExceptionFacts</para>
      /// <para>Catches: Exception (re-raise)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.FileToUri"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StorePathOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeExceptionFactsAt(const APath: string; ALine0: Integer): TJSONArray;
      /// <summary>Wave 149 LX (UP 149): the extra stores a hover's facts read, so the card's
      /// 'Used in:' / 'Used in (via property X):' carry a use that lives only in another project's
      /// DB -- as `document --db A --db B` writes the doc block.</summary>
      /// <param name="APath">Local path of the hovered document.</param>
      /// <param name="AHit">The store the symbol came from (never in the result).</param>
      /// <returns>The non-library stores that own APath -- the file's context set plus every
      /// startup project store holding it (a shared unit) -- minus AHit and the ephemeral
      /// single-unit store, each once; nil when there is none.</returns>
      /// <remarks>
      /// A library is never an extra: its name fan-out is the 2026-08-13 junk-facts
      /// channel and its size is paid on every hover.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.LSP.Server.TLSPServer.IsLibraryPath, DRagLint.LSP.Server.TLSPServer.StorePathOf, DRagLint.LSP.Server.TLSPServer.StoresForFile</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 18 lines (full implementation)</para>
      /// <para>Reads: FStores, FStorePaths, FEphemStore</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.IsLibraryPath"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StorePathOf"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function HoverExtraStores(const APath: string; const AHit: ISymbolStore): TArray<ISymbolStore>;
      /// <summary>1.67 COND-DOC: the indexes a hover searches for another BUILD of APath's unit --
      /// the file's context set and every startup store, libraries included (notes only; the
      /// answer still comes from AHit).</summary>
      /// <param name="APath">The hovered file.</param>
      /// <param name="AHit">The store that answered; left out, as are the ephemeral store and repeats.</param>
      /// <returns>The candidate stores, in context-set then startup order; [] for an empty path.</returns>
      function HoverNoteStores(const APath: string; const AHit: ISymbolStore): TArray<ISymbolStore>;
      /// <summary>The 'Raises:' hover line of ASym as a one-element array, or [] (switch off,
      /// not a routine, a store with no path, nothing raised).</summary>
      /// <param name="AStore">The store ASym came from.</param>
      /// <param name="ASym">The hovered symbol.</param>
      /// <returns>[ExceptionRaisesLine(...)] or [].</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Charts.Index.TChartsIndex.Create, DRagLint.LSP.Server.TLSPServer.StorePathOf, DRagLint.Query.ExceptionFacts.ExceptionFactsOfIndex, DRagLint.Query.ExceptionFacts.ExceptionRaisesLine, System.SysUtils.FreeAndNil, System.SysUtils.SameText/2</para>
      /// <para>Returns: []; [Line]</para>
      /// <para>Reads: FExceptionFacts, FExcIndex, FExcIndexPath   Writes: FExcIndex, FExcIndexPath</para>
      /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Create"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StorePathOf"/>
      /// <seealso cref="DRagLint.Query.ExceptionFacts.ExceptionFactsOfIndex"/>
      /// <seealso cref="DRagLint.Query.ExceptionFacts.ExceptionRaisesLine"/>
      /// <seealso cref="System.SysUtils.FreeAndNil"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ExceptionFactLines(const AStore: ISymbolStore; const ASym: TSymbol): TArray<string>;
      /// <summary>The markdown `textDocument/hover` shows for a position.</summary>
      /// <param name="APath">Local path of the document.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based column.</param>
      /// <returns>The markdown; '' exactly when hover answers null.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.HoverText (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLspServerContextAdapter.HoverMarkdown (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt</para>
      /// <para>Returns: if ComputeHoverAt(APath, ALine0, ACol0, Comp) then Comp.MdValue</para>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ComputeHoverAt"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AddBoundReferences"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnnounceProxyOpen"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.AnyStoreOwns"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.ApplyClientContext"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ComputeHoverMarkdown(const APath: string; ALine0, ACol0: Integer): string;
      /// <summary>The hover markdown for a position whose declaration is already known (from
      /// DelphiLSP's declaration link): that symbol is described, never a namesake (1.71).</summary>
      /// <param name="APath">Local path of the document hovered.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based column.</param>
      /// <param name="ADeclFile">Local path of the declaring file; must not be ''.</param>
      /// <param name="ADeclLine">1-based line of the declaration or of the implementation.</param>
      /// <returns>The markdown; '' when no single indexed symbol of the name under the cursor
      /// starts at that line.</returns>
      function ComputeHoverMarkdownOf(const APath: string; ALine0, ACol0: Integer; const ADeclFile: string; ADeclLine: Integer): string;
      /// <summary>The single symbol a position refers to -- the selection hover
      /// makes (SelectSymbolAt), with DedupAndPreferSource applied when the
      /// cursor did not narrow it.</summary>
      /// <param name="APath">Local path of the document.</param>
      /// <param name="ALine0">0-based line.</param>
      /// <param name="ACol0">0-based column.</param>
      /// <param name="ASym">Receives the symbol; valid only on True.</param>
      /// <param name="AStore">Receives the store ASym lives in; valid only on True.</param>
      /// <returns>False for no identifier, a compiler intrinsic, no indexed
      /// symbol, or the inherited-member owner-type floor.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLspServerContextAdapter.ResolveSymbolAt (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.Model.IsCompilerIntrinsic, DRagLint.LSP.Server.DedupAndPreferSource, DRagLint.LSP.Server.TLSPServer.IdentifierAtPosition, DRagLint.LSP.Server.TLSPServer.SelectSymbolAt, DRagLint.LSP.Server.TLSPServer.StoresForFile</para>
      /// <para>Returns: False; True</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 26 lines (full implementation)</para>
      /// <para>Reads: FStores</para>
      /// <para>Mutates: ASym (out), AStore (out)</para>
      /// <seealso cref="DRagLint.Core.Model.IsCompilerIntrinsic"/>
      /// <seealso cref="DRagLint.LSP.Server.DedupAndPreferSource"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.IdentifierAtPosition"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.SelectSymbolAt"/>
      /// <seealso cref="DRagLint.LSP.Server.TLSPServer.StoresForFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ResolveSymbolAt(const APath: string; ALine0, ACol0: Integer; out ASym: TSymbol; out AStore: ISymbolStore): Boolean;
      /// <summary>The surface handed to every registered TLspFeature.</summary>
      /// <remarks>Owned by this server (reference counted, held in FContext);
      /// it reaches back into the server, so it must not outlive it.</remarks>
      property Context: ILspServerContext read FContext;
  end;

/// <summary>Deletes the ephemeral hover stores (drag-lint-lsp-ephem-&lt;pid&gt;-&lt;seq&gt;.sqlite and its -wal,
/// -shm and -journal siblings) that a drag-lint process which no longer runs left in pDir.</summary>
/// <param name="pDir">Folder to sweep, normally TPath.GetTempPath. Empty or missing sweeps nothing.</param>
/// <returns>Number of files deleted.</returns>
/// <remarks>A file is stale when the pid in its name is not this process and either no process runs under that
/// pid, or the process running under it was created after the file (the pid was reused). A file of a running
/// owner, of this process, or whose name is not exactly an ephemeral store's is left alone. Best effort: a file
/// that will not delete stays and is not counted; nothing is raised. TLSPServer.Create calls it on %TEMP% because
/// the hard exits -- the --parent-pid watchdog's TerminateProcess, the proxy stand-down's ExitProcess, a killed
/// engine -- never reach DropEphemeralStore, so the next server start removes what they left.</remarks>
function SweepStaleEphemeralStores(const pDir: string): Integer;

/// <summary>True when ADir is the top of a checkout: a .git folder, a .git file (a worktree) or a .hg folder.</summary>
/// <param name="ADir">The folder to test; a bare drive 'C:' is allowed.</param>
/// <returns>True when it holds the marker.</returns>
/// <remarks>The marker is probed as 'C:\.git', never as the drive-relative 'C:.git' (2.4 GENPACWD24).</remarks>
function IsRepositoryRoot(const ADir: string): Boolean;  // dl:ok unused-public-symbol@389f -- REVIEWED 2026-12-23 SELFLZ24: GENPACWD24: public so the DLTester area v240genpacwd24 drives it white-box

implementation

uses
  DRagLint.Query.HoverModel, { v(hover bundle): the shared model assembly `hover --format json` uses }
  DRagLint.Query.Callers, { v(hover bundle): the shared caller queries the CLI also renders from }
  DRagLint.Index.Manifest, { v(ADP2 T9): LoadDocComplexityMin -- same threshold `document` uses }
  DRagLint.Doc.Regions, { v(ADP2 T9): TDocRegions.FormatPhase2FactLines -- the shared formatter }
  DRagLint.Core.LiveDocs, { v(live-buffer): unsaved editor text, consulted before disk }
  DRagLint.LSP.SyntaxTree, { C15: ParseDelphiUtf8 -- the preprocessed parse }
  DRagLint.LSP.LocalScope, { 2.13: F12 on a local name }
  DRagLint.LSP.SymbolSearch, { 2.13: workspace/symbol }
  DRagLint.LSP.Completion,
  DRagLint.Hover.Returns,
  DRagLint.Hover.Renderer,
  DRagLint.Core.Indexer, { INBOX-lsp-hover-unindexed-file: TIndexer.IndexFile builds the ephemeral single-unit index }
  DRagLint.Parser.Delphi13,
  DRagLint.Storage.SQLite,
  DRagLint.Core.LintBudget, { C13: LintChildTimeoutMs -- the --full-rules child budget, shared with the IDE plugin }
  DRagLint.Core.Encoding,
  DRagLint.Core.SourcePages,
  DRagLint.Core.Versions, // dl:unit DRagLint.Core.Versions accepted -- INDEXER_FINGERPRINT_META_KEY: the stamp each --db is reported with at startup; LIBRARY_RESOLVE_STATE_META_KEY: the lf-marker key
  DRagLint.Core.DelphiName,
  DRagLint.Core.IndexRunState,  // dl:unit DRagLint.Core.IndexRunState accepted -- the schema_meta key travels with the parser and the wording of its value
  DRagLint.Core.JobObject, { CreateProcessOwnHandles }
  DRagLint.Report.RoutineHistory, { 2.9 HISTORY29: the 'Last changed:' line of the hover }
  DRagLint.Core.DirWalk, { v240 DIRWALK24: ParentDirOrEmpty -- the drive-root-safe parent step }
  System.StrUtils, { LSP-1 CORE: MatchText }
  System.Math,
  DRagLint.Query.CallerSites, { ROUTINE_KINDS }
  DRagLint.Query.FileCallers, { the caller notes of one file }
  DRagLint.Lint.FixTier, { POSSIBLE_FIX_NOTE: a possible fix is in no "fix all" }
  System.Diagnostics, { v152 ASYNC: TStopwatch -- the per-section hover timing }
  DRagLint.Storage.Schema, { 150 SC: IsSchemaReadable, the read gate of the store opener }  // dl:unit DRagLint.Storage.Schema accepted -- 150 SC: SCHEMA_READ_MIN (and SCHEMA_VERSION) are the read-compat bounds every read gate compares; they travel with the schema
  System.RegularExpressions, DRagLint.Core.NameRegEx, { 1.44 lspctx: a project file's units and declared platform }
  DRagLint.Query.CopyShadow, { 1.67 COND-READ: merging requests drop a library row of a copied unit }
  DRagLint.Query.ProjectNotes, { 1.67 COND-DOC: other builds' notes + the divergence line in a hover }
  DRagLint.Doc.FromBase, { HoverDoc: a method without a comment shows the text of its base }
  DRagLint.Query.HandlerNotes, { 1.69 FPORM-B: the handler-notes line of an undocumented form handler }
  DRagLint.Query.ExceptionFacts, { D1 (wave 148): the Raises: hover line and the exception lens }
  DRagLint.Lint.MissingUses, { MISSING_USES_RULE: publish + codeAction } // dl:unit DRagLint.Lint.MissingUses accepted -- MISSING_USES_RULE is the rule id the checker reports under, so the id travels with TMissingUsesChecker
  DRagLint.Project.DefineProfile,
  DRagLint.Project.Settings, { 2.4 IDESETTINGS24: LoadProblem + SETTINGS_IGNORED_PREFIX, the CLI's malformed-settings warning }
  DRagLint.Symbol.Describe,  // DescribeDeclaredType: the type a hover shows for a value kind
  DRagLint.Convert.PropTree, // ClearPropertyDeclaredTypeCache: a reopened DB must not answer from old rows
  DRagLint.Diagnostics.ParseCache, // 151 CF: TAstParseCache.ApplyPreprocess -- the key of IdentTreeFor's parse cache
  DRagLint.CLI.RenewHint,  // BuildArgsOfDb: a re-index repeats the options the index was built with
  DRagLint.CLI.Unreadable, // 2.7 LOCK27: a file another program holds becomes a message to the client
  DRagLint.CLI.Wiring,  // ResolvedImpactLevels: draglint/usages walks the resolved callers the usages verb walks (GitHub #14 follow-up)
  DRagLint.Query.NamedInStrings,
  DRagLint.Query.DfmRefs,  // v167 DATAMOD-1 G1: draglint/usages lists the .dfm bindings the usages verb lists
  DRagLint.LSP.Features,  // linked for its feature units' initialization (RegisterLspFeature); no identifier is referenced
  DRagLint.LSP.UsesOnSave  { KINDS_ON_SAVE: the codeActionKinds initialize advertises } // dl:unit DRagLint.LSP.UsesOnSave accepted -- KINDS_ON_SAVE and UNUSED_UNIT_RULE are the protocol kinds and rule id TUsesOnSave builds for, so they travel with it
  ;

type
  { ends the count of a file's notes: the request was cancelled or the file closed }
  ECountStopped = class(Exception);

const
  CODE_LENS_METHOD = 'textDocument/codeLens';
  { callerCounts replies kept }
  NOTES_KEPT = 32;
  { 1.52 VSFIX: the whole-file fix, a source action so editor.codeActionsOnSave can name it. }
  FIX_ALL_KIND = 'source.fixAll.drag-lint';
  FIX_TITLE_PREFIX = 'Fix: ';
  { Edit key = line * stride + character; a source line never reaches the stride. }
  EDIT_KEY_STRIDE = 100000;
  { C1/C12/C13: the budget for the out-of-process `lint --json` that --full-rules
    runs on each didOpen/didSave is DRagLint.Core.LintBudget.LintChildTimeoutMs --
    the same function the IDE plugin's live runner asks, so the two cannot drift. }
  { Bounded wait for the killed child to be reaped after TerminateProcess. }
  LSP_FULL_RULES_REAP_MS = 2000;
  { Slice of the child wait: how often progress, hovers and a newer save are looked at. }
  LSP_FULL_RULES_POLL_MS = 200;
  { Child CPU (100 ns units) that counts as progress between two looks: 50 ms (Windows charges CPU in ticks). }
  LSP_FULL_RULES_CPU_PROGRESS_100NS = 50 * 10000;
  { S8: JSON-RPC internal error, answered when a registered feature raises. }
  LSP_ERR_INTERNAL = -32603;
  /// <summary>JSON-RPC 'method not found': the answer to a request no handler claims.</summary>
  LSP_ERR_METHOD_NOT_FOUND = -32601;
  { LSP-1 CORE: SPEC.md 3 -- opened (project DB, library DB) pairs kept. }
  LSP_STORE_SET_LRU = 3;
  { Most files re-linted from disk per watched-files / refresh message; a burst of agent writes stays bounded. }
  WATCH_REFRESH_MAX = 64;
  { LSP-1 CORE: longest log line quoted in a failed re-index notice. }
  LSP_REINDEX_REASON_MAX = 200;
  { LSP-1 CORE: SPEC.md 1b -- the placeholder platform when nothing names one. }
  LSP_PLACEHOLDER_PLATFORM = 'Win64';
  LSP_CMD_SET_CONTEXT      = 'draglint.setContext';
  { 150 LX2: the exception-lens command; withdrawn from executeCommandProvider under --no-exception-facts. }
  LSP_CMD_EXCEPTION_FACTS  = 'draglint.exceptionFacts';
  LSP_NOTIFY_CONTEXT      = 'draglint/context';
  { They plan edits: an unreadable file ends them, it is never taken for an empty one. }
  LSP_EDIT_METHODS: array[0..4] of string = ('textDocument/rename', 'textDocument/prepareRename', 'textDocument/codeAction',
    'workspace/executeCommand', 'workspace/willRenameFiles');
  LSP_MSG_TYPE_WARNING     = 2; // window/showMessage MessageType.Warning
  LSP_MSG_TYPE_INFO        = 3; // window/showMessage MessageType.Info
  { 1.44 lspctx: how far FindListingProject climbs when no repository root stops it. }
  LSP_PROJECT_SEARCH_LEVELS = 4;
  { 1.44 lspctx: most sub-folders one NearProjects look lists; a huge parent stays cheap. }
  LSP_PROJECT_SEARCH_DIRS = 256;
  { 148 LS: how often a project-less file's context re-checks the folders the project search reads. }
  LSP_CTX_RECHECK_MS = 2000;
  { 148 LS: the folder write-time format of a NearStamp (ms; NTFS keeps 100 ns). }
  LSP_DIR_STAMP_FMT = 'yyyymmddhhnnsszzz';
  LSP_ERR_INVALID_PARAMS   = -32602;
  LSP_CONFIG_SECTION       = 'dragLint';
  LSP_CONTEXT_FILE_EXT     = '.dlcontext.json';
  LSP_SOURCE_NAMES: array[TLspContextSource] of string =
    ('startup', 'client', 'dproj', 'dlcontext', 'defaults', 'placeholder');

{ LSP-1 CORE: JSON helpers for the client-context messages. }
function JsonStrOf(const AObj: TJSONObject; const AName: string): string;
var
  V: TJSONValue;
begin
  Result:= '';
  if AObj = nil then Exit;
  V:= AObj.GetValue(AName);
  if V is TJSONString then Result:= V.Value;
end;

function HasContextKeys(const AObj: TJSONObject): Boolean;
begin
  Result:= (AObj <> nil) and ((AObj.GetValue('project') <> nil) or (AObj.GetValue('platform') <> nil)
    or (AObj.GetValue('config') <> nil) or (AObj.GetValue('targetCompiler') <> nil));
end;

type
  { S0: the ILspServerContext a feature is handed. A thin forwarder: every
    answer is the server's own method, so a feature cannot drift from what the
    built-in handlers send. Holds a RAW back-pointer -- the server owns the
    adapter through FContext, so a counted one would be a cycle. }
  TLspServerContextAdapter = class(TInterfacedObject, ILspServerContext)
  strict private
    FServer: TLSPServer;
  public
    constructor Create(AServer: TLSPServer);
    function FileFromUri(const AUri: string): string;
    function FileToUri(const APath: string): string;
    function Stores: TArray<ISymbolStore>;
    function StoresForFile(const APath: string): TArray<ISymbolStore>;
    function IdentifierAtPosition(const APath: string; ALine0, ACol0: Integer): string;
    function ResolveSymbolAt(const APath: string; ALine0, ACol0: Integer; out ASym: TSymbol; out AStore: ISymbolStore): Boolean;
    function Definition(const APath: string; ALine0, ACol0: Integer): TJSONArray;
    function References(const APath: string; ALine0, ACol0: Integer; AIncludeDecl: Boolean): TJSONArray;
    function CallerCounts(const APath: string): TJSONArray;
    function ImplementorCounts(const APath: string): TJSONArray;
    function ExceptionLenses(const APath: string): TJSONArray;
    function ExceptionFactsAt(const APath: string; ALine0: Integer): TJSONArray;
    function HoverMarkdown(const APath: string; ALine0, ACol0: Integer): string;
    function Linter: TLinter;
    procedure Reply(const AId: TJSONValue; AResult: TJSONValue); virtual;
    procedure ReplyError(const AId: TJSONValue; ACode: Integer; const AMessage: string); virtual;
    procedure Notify(const AMethod: string; AParams: TJSONObject);
    function RenameCompileGate(out AProject, APlatform: string): Boolean;
  end;

  { The context TLSPServer.ComputeFeatureResult hands a feature: keeps the reply
    instead of writing it to stdout. One instance per call. }
  TLspCaptureContext = class(TLspServerContextAdapter)
  strict private
    FResult: TJSONValue;
  public
    destructor Destroy; override;
    procedure Reply(const AId: TJSONValue; AResult: TJSONValue); override;
    procedure ReplyError(const AId: TJSONValue; ACode: Integer; const AMessage: string); override;
    function TakeResult: TJSONValue;
  end;

constructor TLspServerContextAdapter.Create(AServer: TLSPServer);
begin
  inherited Create;
  FServer:= AServer;
end;

function TLspServerContextAdapter.FileFromUri(const AUri: string): string;
begin
  Result:= FServer.FileFromUri(AUri);
end;

function TLspServerContextAdapter.FileToUri(const APath: string): string;
begin
  Result:= FServer.FileToUri(APath);
end;

function TLspServerContextAdapter.Stores: TArray<ISymbolStore>;
begin
  Result:= FServer.OpenStores;
end;

function TLspServerContextAdapter.StoresForFile(const APath: string): TArray<ISymbolStore>;
begin
  Result:= FServer.StoresForFile(APath);
end;

function TLspServerContextAdapter.IdentifierAtPosition(const APath: string; ALine0, ACol0: Integer): string;
begin
  Result:= FServer.IdentifierAtPosition(APath, ALine0, ACol0);
end;

function TLspServerContextAdapter.ResolveSymbolAt(const APath: string; ALine0, ACol0: Integer; out ASym: TSymbol; out AStore: ISymbolStore): Boolean;
begin
  Result:= FServer.ResolveSymbolAt(APath, ALine0, ACol0, ASym, AStore);
end;

function TLspServerContextAdapter.Definition(const APath: string; ALine0, ACol0: Integer): TJSONArray;
begin
  Result:= FServer.ComputeDefinition(APath, ALine0, ACol0);
end;

function TLspServerContextAdapter.References(const APath: string; ALine0, ACol0: Integer; AIncludeDecl: Boolean): TJSONArray;
begin
  Result:= FServer.ComputeReferences(APath, ALine0, ACol0, AIncludeDecl);
end;

function TLspServerContextAdapter.CallerCounts(const APath: string): TJSONArray;
begin
  Result:= FServer.ComputeCallerCounts(APath);
end;

function TLspServerContextAdapter.ImplementorCounts(const APath: string): TJSONArray;
begin
  Result:= FServer.ComputeImplementorCounts(APath);
end;

function TLspServerContextAdapter.ExceptionLenses(const APath: string): TJSONArray;
begin
  Result:= FServer.ComputeExceptionLenses(APath);
end;

function TLspServerContextAdapter.ExceptionFactsAt(const APath: string; ALine0: Integer): TJSONArray;
begin
  Result:= FServer.ComputeExceptionFactsAt(APath, ALine0);
end;

function TLspServerContextAdapter.HoverMarkdown(const APath: string; ALine0, ACol0: Integer): string;
begin
  Result:= FServer.ComputeHoverMarkdown(APath, ALine0, ACol0);
end;

function TLspServerContextAdapter.Linter: TLinter;
begin
  Result:= FServer.EnsureLinter;
end;

procedure TLspServerContextAdapter.Reply(const AId: TJSONValue; AResult: TJSONValue);
begin
  FServer.SendResult(AId, AResult);
end;

procedure TLspServerContextAdapter.ReplyError(const AId: TJSONValue; ACode: Integer; const AMessage: string);
begin
  FServer.SendError(AId, ACode, AMessage);
end;

function TLspServerContextAdapter.RenameCompileGate(out AProject, APlatform: string): Boolean;
begin
  Result:= FServer.RenameCompileGateFor(AProject, APlatform);
end;

procedure TLspServerContextAdapter.Notify(const AMethod: string; AParams: TJSONObject);
begin
  var Obj: TJSONObject:= TJSONObject.Create;
  try
    Obj.AddPair('jsonrpc', '2.0');
    Obj.AddPair('method' , AMethod);
    if AParams <> nil then
    begin
      Obj.AddPair('params', AParams);
      AParams:= nil; { Obj owns it now }
    end;
    FServer.SendRawNotification(Obj);
  finally
    Obj.Free;
    AParams.Free; { only when AddPair never ran }
  end;
end;

var
  { What two servers in one process share: the doc-facts memos, the redirected Output of a one-file index and the
    lines already said. Entered after a server's own FWorkLock, never before it. }
  GShared    : TCriticalSection;
  GEphemSeq  : Integer;                        { process-wide: two servers never name one %TEMP% database }
  GSaidStores: TDictionary<string, Boolean>;   { lines said with ASayOnce }

type
  { Holds GShared until the interface goes out of scope. }
  TSharedHold = class(TInterfacedObject)
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TSharedHold.Create;
begin
  inherited Create;
  GShared.Enter;
end;

destructor TSharedHold.Destroy;
begin
  GShared.Leave;
  inherited Destroy;
end;

constructor TLSPServer.Create(const ADbPath: string);
begin
  Create(TArray<string>.Create(ADbPath));
end;

constructor TLSPServer.CreateLane(const ADbPaths: TArray<string>; AQuick: Boolean);
begin
  FLane := True;
  FQuick:= AQuick;
  Create(ADbPaths);
end;

class function TLSPServer.OpenReaderStore(const APath: string; ASayOnce: Boolean): ISymbolStore;  // dl:ok method-order@93de -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: carried from 1.66 (the line was only touched by LOOPZERO-DL); moving method bodies is a move-only refactor with a merge-conflict cost, out of scope for a lint pass
var
  S: ISymbolStore;

  procedure Say(const ALine: string);
  begin
    if ASayOnce and not GSaidStores.TryAdd(ALine, True) then Exit;
    Writeln(ErrOutput, ALine);
  end;

begin
  Result:= nil;
  if APath = '' then Exit;
  var Hold: IInterface:= TSharedHold.Create;  // dl:ok write-only-local@b05b -- REVIEWED 2026-12-27 R2: scope guard: holds GShared until the routine ends
  if not TFile.Exists(APath) then
  begin
    { Server protocol doesn't have a startup-message channel; write to
      stderr so the spawning plugin / shell can surface it. The plugin's
      DebugLog will capture this if redirected. }
    Say('drag-lint LSP: db not found, skipping: ' + APath);
    Exit;
  end;
  { 151 CF: doc-facts memos are keyed by store pointer; a store opened now (re-index,
    context switch) may reuse a freed one's address over different ids. }
  ClearDocFactsMemos;
  try
    { A READER, since 2026-09-15 (owner ruling 2: only the IDE writes; every
      other client reads -- docs\PLAN-multi-client-index-safety.md). Until
      then this loop opened every --db WRITABLE and ran Migrate (DDL), so each
      editor held a writable, migrated connection to the real project index
      and the 2.98 GB library index, and an editor on an OLDER engine migrated
      the database it was only meant to read. The open is read-write (never
      create) under query_only, with the journal mode the file already has
      (HeaderSaysWal), so the header is left alone too. NOT a true
      SQLITE_OPEN_READONLY, though D25 measured that it opens a WAL index
      fine: this server is often the LAST connection to close, and a
      read-only last closer can neither checkpoint nor delete the -wal/-shm
      -- a graceful `drag-lint shutdown` left both behind, and WAL pages an
      indexer left stayed outside the main file (ruling R21; pinned by
      DLTester DLT.T4fs6.ControlChannelGuard S5 / F1-4).

      A reader does not migrate. A database whose schema predates this engine
      is REFUSED with the same actionable line the read verbs print, and the
      caller moves on: the stores behind it still serve, and the IDE is the
      side that brings the index forward. Pinned by DLTester DLT.T4fs4.LspReaderGuard. }
    S:= TSQLiteSymbolStore.Create(APath, {AReadOnly=}True);
    var Found, Expected: Integer;
    S.IsSchemaCurrent(Found, Expected);
    if not IsSchemaReadable(Found) then // 150 SC: the schema read gate (>= SCHEMA_READ_MIN)
    begin
      Expected:= SCHEMA_READ_MIN;
      Say(Format('drag-lint LSP: index schema v%d < v%d, refusing %s -- a reader does not migrate; '
        + 'to migrate, run "drag-lint index --project <file.dproj> --db <db>" for a project index, '
        + 'or "drag-lint index <dir> --db <db>" for a library index', [Found, Expected, APath]));
      Exit;
    end;
    { The skew this server can see is stated once per store, on stderr, where
      the editor's engine log captures it: which engine this is and what the
      index was built by. T4 of the plan -- the skew is now SAFE (T1, T2);
      this line is what makes it VISIBLE. }
    var Stamp: string:= S.GetMetaValue(INDEXER_FINGERPRINT_META_KEY);
    if Stamp = '' then Stamp:= 'unstamped';
    Say(Format('drag-lint LSP: %s (extractor %s) opened read-only %s [index %s]',
      [DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, APath, Stamp]));
    var RunNote: string:= IndexRunNote(APath, S.GetMetaValue(INDEX_RUN_STATE_META_KEY));
    if RunNote <> '' then Say('drag-lint LSP: ' + RunNote);
    Result:= S;
  except
    on E: Exception do Say('drag-lint LSP: could not open ' + APath + ': ' + E.Message);
  end;
end; // function

constructor TLSPServer.Create(const ADbPaths: TArray<string>);var
  Path: string      ;
  S   : ISymbolStore;
begin
  inherited Create;
  SweepStaleEphemeralStores(TPath.GetTempPath); { EPHEMTEMP: what a hard-exited server left in %TEMP% }
  FExceptionFacts:= True; { D1: owner ruling, default ON }
  FStdIn:= THandleStream.Create(GetStdHandle(STD_INPUT_HANDLE));
  FLinter:= nil;
  FImplCounters:= TObjectList<TImplementorCounter>.Create;
  FNotes:= TDictionary<string, string>.Create;
  FIndexStates:= TDictionary<string, string>.Create;
  SetLength(FStores    , 0);
  SetLength(FStorePaths, 0);
  for var LItem in ADbPaths do
  begin
    Path:= LItem;
    if Path = '' then Continue;
    { LSP-1 CORE: the open + schema check moved to OpenReaderStore, which the
      lazily opened per-context sets use too. }
    S:= OpenReaderStore(Path, FLane);
    if S = nil then Continue;
    SetLength(FStores, Length(FStores) + 1);
    FStores[High(FStores)]:= S;
    { Kept in lockstep with FStores -- appended only on the success path, so
      a db that failed to open never shifts the two out of alignment. }
    SetLength(FStorePaths, Length(FStores));
    FStorePaths[High(FStorePaths)]:= Path;
  end; // for
  if Length(FStores) > 0 then FStore:= FStores[0];
  FSets    := TList<TStoreSet>.Create;
  FCtxCache:= TDictionary<string, TCtxEntry>.Create;
  FNoticed := TDictionary<string, Byte>.Create;
  FNearProjects:= TDictionary<string, TArray<string>>.Create;
  FNearStamps  := TDictionary<string, string>.Create;
  FProjectUnits:= TObjectDictionary<string, TDictionary<string, Byte>>.Create([doOwnsValues]);
  FResolved:= TDictionary<string, TLspDbSet>.Create;
  FWorkLock      := TCriticalSection.Create;
  FStopEvent     := TEvent.Create(nil, True, False, '');
  FReindex       := TDictionary<string, TReindexRun>.Create;
  FReindexThreads:= TObjectList<TThread>.Create({AOwnsObjects=}True);
  FOpenDocs      := TDictionary<string, string>.Create;
  FPublishedTarget:= TDictionary<string, Integer>.Create;
  FFixDiags      := TDictionary<string, string>.Create;
  FFormShown     := TDictionary<string, Boolean>.Create;
  FHeld          := TDictionary<string, THeldFindings>.Create;
  FProxyPaths    := TList<string>.Create;
  FPending := TObjectList<TJSONObject>.Create({AOwnsObjects=}True);

  { S0 feature registry: one instance per registered class; the first feature
    to claim a method keeps it. Built-in methods never reach this table --
    Run consults it only after its own chain -- so a feature cannot shadow one. }
  FFeatures       := TObjectList<TLspFeature>.Create({AOwnsObjects=}True);
  FFeatureByMethod:= TDictionary<string, TLspFeature>.Create;
  for var FC: TLspFeatureClass in RegisteredLspFeatures do
  begin
    var Feature: TLspFeature:= FC.Create;
    FFeatures.Add(Feature);
    for var M: string in FC.Methods do
      if not FFeatureByMethod.ContainsKey(M) then FFeatureByMethod.Add(M, Feature);
  end;
  FContext:= TLspServerContextAdapter.Create(Self);
  FDeferred:= TQueue<TJSONObject>.Create;
end; // constructor

function TLSPServer.StopWatchers(ATimeoutMs: Cardinal): Boolean;
begin
  FStopEvent.SetEvent;
  Result:= True;
  var Start: UInt64:= GetTickCount64;
  for var Watcher: TThread in FReindexThreads do
  begin
    var Spent: UInt64:= GetTickCount64 - Start;
    if WaitForSingleObject(Watcher.Handle, if Spent < ATimeoutMs then ATimeoutMs - Cardinal(Spent) else 0) <> WAIT_OBJECT_0 then Result:= False;
  end;
end;

destructor TLSPServer.Destroy;
begin
  { LSP-1 CORE: watchers first -- each holds FWorkLock while it touches the
    stores and the linter. A child still running is left to finish: it is a
    writer completing its own work. }
  if FStopEvent <> nil then FStopEvent.SetEvent;
  if FReindexThreads <> nil then
    for var T: TThread in FReindexThreads do T.WaitFor;
  if FDeferred <> nil then
    while FDeferred.Count > 0 do FDeferred.Dequeue.Free;
  FDeferred.Free;
  FIdentTree.Free;  { 151 CF: IdentTreeFor's cached parse }
  FExcIndex.Free;   { 151 CF: ExceptionFactLines' open index }
  FImplCounters.Free;
  FNotes.Free;
  FIndexStates.Free;
  FContext:= nil;
  FFeatureByMethod.Free;
  FFeatures.Free;
  FLinter.Free;
  FStdIn.Free;
  DropEphemeralStore; { closes the ephemeral connection and removes its %TEMP% database }
  FReindexThreads.Free;
  if FReindex <> nil then
    for var Run: TReindexRun in FReindex.Values do
      if Run.Process <> 0 then CloseHandle(Run.Process);
  FReindex.Free;
  FOpenDocs.Free;
  FPublishedTarget.Free;
  FFixDiags.Free;
  FHeld.Free;
  FFormShown.Free;
  FStopEvent.Free;
  FProxyPaths.Free;
  FWorkLock.Free;
  FPending.Free;
  FNoticed.Free;
  FProjectUnits.Free;
  FNearProjects.Free;
  FNearStamps.Free;
  FResolved.Free;
  FCtxCache.Free;
  FSets.Free;
  FStore:= nil;
  inherited;
end;

function TLSPServer.EnsureLinter: TLinter;
begin
  if FLinter = nil then FLinter:= TLinter.Create('');
  Result:= FLinter;
end;

function TLSPServer.ReadMessage: TJSONObject;
var
  Headers         : TStringList   ;
  Line            : TStringBuilder;
  Ch              : Byte          ;
  Header          : string        ;
  ContentLengthStr: string        ;
  ContentLength   : Integer       ;
  Body            : TBytes        ;
  ReadBytes       : Integer       ;
  Parsed          : TJSONValue    ;
  I               : Integer       ;
begin
  Result:= nil;
  Headers:= TStringList   .Create;
  Line   := TStringBuilder.Create;
  try
    // Read CRLF-terminated header lines until empty line.
    while True do
    begin
      if FStdIn.Read(Ch, 1) <> 1 then Exit;
      if Ch = 13 then // CR - expect LF next
      begin
        if FStdIn.Read(Ch, 1) <> 1 then Exit;
        if Ch = 10 then
        begin
          if Line.Length = 0 then Break; // empty line - end of headers
          Headers.Add(Line.ToString);
          Line.Clear;
        end;
      end
      else if Ch = 10 then
      begin
        if Line.Length = 0 then Break;
        Headers.Add(Line.ToString);
        Line.Clear;
      end
      else Line.Append(Char(Ch));
    end; // while
    ContentLength:= 0;
    for Header in Headers do
    begin
      if Header.StartsWith('Content-Length:', True) then
      begin
        ContentLengthStr:= Trim(Copy(Header, Length('Content-Length:') + 1, MaxInt));
        ContentLength:= StrToIntDef(ContentLengthStr, 0);
      end;
    end;
    if ContentLength <= 0 then Exit;
    SetLength(Body, ContentLength);
    ReadBytes:= 0;
    while ReadBytes < ContentLength do
    begin
      I:= FStdIn.Read(Body[ReadBytes], ContentLength - ReadBytes);
      if I <= 0 then Exit;
      Inc(ReadBytes, I);
    end;
    Parsed:= TJSONObject.ParseJSONValue(Body, 0);
    if Parsed is TJSONObject then Result:= TJSONObject(Parsed)
    else Parsed.Free;
  finally
    Line.Free;
    Headers.Free;
  end; // try
end; // function

class procedure TLSPServer.SendMessage(const AObj: TJSONObject);
var
  Body        : string    ;
  BodyBytes   : TBytes    ;
  Header      : AnsiString;
  HeaderBytes : TBytes    ;
  StdOutHandle: THandle   ;
  Written     : DWORD     ;
begin
  Body:= AObj.ToJSON;
  BodyBytes:= TEncoding.UTF8.GetBytes(Body);
  Header:= AnsiString('Content-Length: ' + IntToStr(Length(BodyBytes)) + #13#10#13#10);
  SetLength(HeaderBytes, Length(Header));
  if Header <> '' then Move(Header[1], HeaderBytes[0], Length(Header));
  StdOutHandle:= GetStdHandle(STD_OUTPUT_HANDLE);
  if Length(HeaderBytes) > 0 then WriteFile(StdOutHandle, HeaderBytes[0], Length(HeaderBytes), Written, nil);
  if Length(BodyBytes  ) > 0 then WriteFile(StdOutHandle, BodyBytes  [0], Length(BodyBytes  ), Written, nil);
end;

// SendRawNotification sends a notification (no id) with Content-Length framing.
// Identical to SendMessage but semantically distinct -- used for server-pushed
// notifications such as textDocument/publishDiagnostics.
procedure TLSPServer.SendRawNotification(const AObj: TJSONObject);
begin
  SendMessage(AObj);
end;

procedure TLSPServer.SendError(const AId: TJSONValue; ACode: Integer; const AMessage: string);
var
  Obj: TJSONObject;
  Err: TJSONObject;
begin
  Obj:= TJSONObject.Create;
  try
    Obj.AddPair('jsonrpc', '2.0');
    if AId <> nil then Obj.AddPair('id', AId.Clone as TJSONValue)
    else Obj.AddPair('id', TJSONNull.Create);
    Err:= TJSONObject.Create;
    Err.AddPair('code', TJSONNumber.Create(ACode));
    Err.AddPair('message', AMessage);
    Obj.AddPair('error'  , Err     );
    SendMessage(Obj);
  finally
    Obj.Free;
  end;
end;

procedure TLSPServer.SendResult(const AId: TJSONValue; AResult: TJSONValue);
var
  Reply: TJSONObject;
begin
  if AResult = nil then AResult:= TJSONNull.Create;
  try
    Reply:= TJSONObject.Create;
  except
    AResult.Free;  // dl:ok free-of-parameter@02da -- v167 LOOPZERO-DL: ownership transfer by contract: the callee owns AResult and frees it when sending fails
    raise;
  end;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);
    Reply.AddPair('result', AResult);
    AResult:= nil; { Reply owns it now }
    SendMessage(Reply);
  finally
    Reply.Free;
    AResult.Free; { only when the pair was never added }  // dl:ok free-of-parameter@02da -- v167 LOOPZERO-DL: ownership transfer by contract: the callee owns AResult and frees it when the pair was never added
  end;
end;

function TLSPServer.PositionParams(const AParams: TJSONObject; out APath: string; out ALine0, ACol0: Integer): Boolean;
begin
  APath := '';
  ALine0:= 0;
  ACol0 := 0;
  if AParams = nil then Exit(False);
  var TextDoc : TJSONObject:= AParams.GetValue('textDocument') as TJSONObject;
  var Position: TJSONObject:= AParams.GetValue('position'    ) as TJSONObject;
  if (TextDoc = nil) or (Position = nil) then Exit(False);
  APath := FileFromUri(TextDoc.GetValue('uri').Value);
  ALine0:= StrToIntDef(Position.GetValue('line'     ).Value, 0);
  ACol0 := StrToIntDef(Position.GetValue('character').Value, 0);
  Result:= True;
end; // procedure

class function TLSPServer.FileFromUri(const AUri: string): string;
var
  Decoded: string;
begin
  NoteClientFileUri(AUri); { 148 LS: later server-built URIs follow this client's drive form (c%3A or C:) }
  Result:= AUri;
  if Result.StartsWith('file:///') then Result:= Copy(Result, 9, MaxInt);
  Decoded:= TNetEncoding.URL.Decode(Result);
  Result:= StringReplace(Decoded, '/', '\', [rfReplaceAll]);
end;

class function TLSPServer.FileToUri(const APath: string): string;
begin
  Result:= PathToFileUri(APath); { 148 LS: one builder; drive form follows the client }
end;

function TLSPServer.LocationFromSymbol(const ASym: TSymbol): TJSONObject;
begin
  { Legacy single-store path: defer to the explicit-store overload using
    FStore (= FStores[0]). New multi-DB code paths should pass the
    originating store explicitly. }
  Result:= LocationFromSymbol(ASym, FStore);
end;

function TLSPServer.LocationFromRef(const ARef: TReference): TJSONObject;
begin
  Result:= LocationFromRef(ARef, FStore);
end;

function TLSPServer.LocationFromSymbol(const ASym: TSymbol; const AStore: ISymbolStore): TJSONObject;
var
  Range : TJSONObject;
  Start : TJSONObject;
  EndPos: TJSONObject;
  Path  : string     ;
begin
  Result:= TJSONObject.Create;
  Path:= if AStore <> nil then AStore.GetFilePath(ASym.FileId) else '';
  Result.AddPair('uri', FileToUri(Path));
  Range:= TJSONObject.Create;
  Start:= TJSONObject.Create;
  // LSP positions are 0-based; our DB stores 1-based.
  Start.AddPair('line'     , TJSONNumber.Create(ASym.StartLine - 1));
  Start.AddPair('character', TJSONNumber.Create(ASym.StartCol  - 1));
  EndPos:= TJSONObject.Create;
  EndPos.AddPair('line'     , TJSONNumber.Create(ASym.EndLine - 1));
  EndPos.AddPair('character', TJSONNumber.Create(ASym.EndCol  - 1));
  Range .AddPair('start', Start );
  Range .AddPair('end'  , EndPos);
  Result.AddPair('range', Range );
end; // function

function TLSPServer.LocationFromRef(const ARef: TReference; const AStore: ISymbolStore): TJSONObject;
var
  Range : TJSONObject;
  Start : TJSONObject;
  EndPos: TJSONObject;
  Path  : string     ;
begin
  Result:= TJSONObject.Create;
  Path:= if AStore <> nil then AStore.GetFilePath(ARef.FileId) else '';
  Result.AddPair('uri', FileToUri(Path));
  Range:= TJSONObject.Create;
  Start:= TJSONObject.Create;
  Start.AddPair('line'     , TJSONNumber.Create(ARef.StartLine - 1));
  Start.AddPair('character', TJSONNumber.Create(ARef.StartCol  - 1));
  EndPos:= TJSONObject.Create;
  EndPos.AddPair('line'     , TJSONNumber.Create(ARef.EndLine - 1));
  EndPos.AddPair('character', TJSONNumber.Create(ARef.EndCol  - 1));
  Range .AddPair('start', Start );
  Range .AddPair('end'  , EndPos);
  Result.AddPair('range', Range );
end; // function

procedure TLSPServer.HandleInitialize(const AId: TJSONValue; const AParams: TJSONObject);
var
  Reply                 : TJSONObject;
  ResObj                : TJSONObject;
  Caps                  : TJSONObject;
  Info                  : TJSONObject;
  CompProvider          : TJSONObject;
  SigProvider           : TJSONObject;
  TriggerCharsCompletion: TJSONArray ;
  TriggerCharsSig       : TJSONArray ;
begin
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);
    ResObj:= TJSONObject.Create;
    Caps  := TJSONObject.Create;
    Caps.AddPair('definitionProvider'     , TJSONBool.Create(True));
    Caps.AddPair('referencesProvider'     , TJSONBool.Create(True));
    Caps.AddPair('workspaceSymbolProvider', TJSONBool.Create(True));
    Caps.AddPair('hoverProvider'          , TJSONBool.Create(True));
    { v(live-buffer): TextDocumentSyncKind.Full = 1. Advertising this is not
      cosmetic -- a conforming client sends NOTHING until the server asks, so
      without this pair the didChange handler below can never fire and every
      position lookup silently stays on disk. Full rather than Incremental (2)
      because a Delphi source unit is small enough that resending it costs less
      than the range arithmetic costs in correctness risk. }
    { 2.13 LSP313: the long form. The bare number names the change kind only; an editor that keeps to the protocol (Zed) then
      sends no didSave, so the findings stayed those of the file as opened. No text with the save: the file on disk is the
      buffer at that moment, and HandleDidOpenOrSave reads it there. }
    var SaveOptions: TJSONObject:= TJSONObject.Create;
    SaveOptions.AddPair('includeText', TJSONBool.Create(False));
    var Sync: TJSONObject:= TJSONObject.Create;
    Sync.AddPair('openClose', TJSONBool.Create(True));
    Sync.AddPair('change'   , TJSONNumber.Create(1));
    Sync.AddPair('save'     , SaveOptions);
    Caps.AddPair('textDocumentSync'       , Sync);
    { Auto uses on save: the kinds are listed so editor.codeActionsOnSave can name them. }
    var CaKinds: TJSONArray:= TJSONArray.Create;
    CaKinds.Add('quickfix');
    for var OnSaveKind: string in KINDS_ON_SAVE do CaKinds.Add(OnSaveKind);
    CaKinds.Add(FIX_ALL_KIND); { 1.52 VSFIX }
    var CaProvider: TJSONObject:= TJSONObject.Create;
    CaProvider.AddPair('codeActionKinds', CaKinds);
    Caps.AddPair('codeActionProvider'     , CaProvider);
    // v0.20: completion provider
    CompProvider          := TJSONObject.Create;
    TriggerCharsCompletion:= TJSONArray .Create;
    TriggerCharsCompletion.AddElement(TJSONString.Create('.'));
    TriggerCharsCompletion.AddElement(TJSONString.Create('('));
    TriggerCharsCompletion.AddElement(TJSONString.Create(','));
    CompProvider.AddPair('triggerCharacters', TriggerCharsCompletion);
    CompProvider.AddPair('resolveProvider', TJSONBool.Create(False));
    Caps.AddPair('completionProvider', CompProvider);
    // v0.20: signatureHelp provider
    SigProvider    := TJSONObject.Create;
    TriggerCharsSig:= TJSONArray .Create;
    TriggerCharsSig.AddElement(TJSONString.Create('('));
    TriggerCharsSig.AddElement(TJSONString.Create(','));
    SigProvider.AddPair('triggerCharacters'    , TriggerCharsSig);
    Caps       .AddPair('signatureHelpProvider', SigProvider    );
    { S0: every registered feature adds its own pairs; HandleInitialize never
      names a feature. }
    for var Feature: TLspFeature in FFeatures do Feature.AddCapabilities(Caps);
    { LSP-1 CORE: draglint.setContext is answered by Run itself, ahead of the
      feature table; it joins whatever command list a feature advertised. }
    var ExecProv: TJSONValue:= Caps.GetValue('executeCommandProvider');
    if (ExecProv is TJSONObject) and (TJSONObject(ExecProv).GetValue('commands') is TJSONArray) then
      TJSONArray(TJSONObject(ExecProv).GetValue('commands')).Add(LSP_CMD_SET_CONTEXT)
    else if ExecProv = nil then
    begin
      var Cmds: TJSONArray:= TJSONArray.Create;
      Cmds.Add(LSP_CMD_SET_CONTEXT);
      var NewProv: TJSONObject:= TJSONObject.Create;
      NewProv.AddPair('commands', Cmds);
      Caps.AddPair('executeCommandProvider', NewProv);
    end;
    { 150 LX2: the capability follows the switch. Under --no-exception-facts no lens runs
      draglint.exceptionFacts and it answers [], so advertising it promised a command that
      does nothing. The feature table cannot see the switch; the server withdraws it here. }
    if (not FExceptionFacts) and (ExecProv is TJSONObject) and (TJSONObject(ExecProv).GetValue('commands') is TJSONArray) then
    begin
      var ExcCmds: TJSONArray:= TJSONArray(TJSONObject(ExecProv).GetValue('commands'));
      for var Ci:= ExcCmds.Count - 1 downto 0 do
        if ExcCmds.Items[Ci].Value = LSP_CMD_EXCEPTION_FACTS then ExcCmds.Remove(Ci).Free;
    end;
    { LSP-1 CORE: initializationOptions (project, platform, config), or the
      IDE's settingsFile (.delphilsp.json), is the client context. }
    if AParams <> nil then
    begin
      var InitOpt: TJSONValue:= AParams.GetValue('initializationOptions');
      if InitOpt is TJSONObject then ApplyUsageSettings(TJSONObject(InitOpt));
      if (InitOpt is TJSONObject) and HasContextKeys(TJSONObject(InitOpt)) then ApplyClientContext(TJSONObject(InitOpt))
      else if (InitOpt is TJSONObject) and (JsonStrOf(TJSONObject(InitOpt), 'settingsFile') <> '') then
        ApplyClientSettingsFile(FileFromUri(JsonStrOf(TJSONObject(InitOpt), 'settingsFile')));
    end;
    ResObj     .AddPair('capabilities'         , Caps           );
    Info:= TJSONObject.Create;
    Info  .AddPair('name'      , 'drag-lint LSP');
    { NOT a literal: editors show this in their LSP logs, and a hardcoded copy
      had already drifted eleven releases behind the CLI banner. }
    Info  .AddPair('version'   , DRAGLINT_VERSION);
    ResObj.AddPair('serverInfo', Info           );
    Reply .AddPair('result'    , ResObj         );
    SendMessage(Reply);
  finally
    Reply.Free;
  end; // try
end; // procedure

function ContainsPosition(const ANode: TTSNode; ALine, ACol: Integer): Boolean;
var
  Sp: TTSPoint;
  Ep: TTSPoint;
begin
  Sp:= ANode.StartPoint;
  Ep:= ANode.EndPoint;
  // Tree-sitter rows/cols are 0-based, matching LSP.
  if (ALine < Integer(Sp.row)) or (ALine > Integer(Ep.row)) then Exit(False);
  if (ALine = Integer(Sp.row)) and (ACol < Integer(Sp.column)) then Exit(False);
  // EndPoint is exclusive - cursor right at the end is past the token.
  if (ALine = Integer(Ep.row)) and (ACol >= Integer(Ep.column)) then Exit(False);
  Result:= True;
end;

function FindSmallestNamedAt(const ANode: TTSNode; ALine, ACol: Integer): TTSNode;
var
  I    : Integer;
  Child: TTSNode;
  Hit  : TTSNode;
begin
  Result:= Default(TTSNode);
  if ANode.IsNull then Exit;
  if not ContainsPosition(ANode, ALine, ACol) then Exit;
  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(I);
    if ContainsPosition(Child, ALine, ACol) then
    begin
      Hit:= FindSmallestNamedAt(Child, ALine, ACol);
      if not Hit.IsNull then Exit(Hit);
    end;
  end;
  Result:= ANode;
end; // function

function NodeTextLocal(const ANode: TTSNode; const ASource: TBytes): string;
var
  StartIdx: Integer;
  EndIdx  : Integer;
  Len     : Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  StartIdx:= Integer(ANode.StartByte);
  EndIdx  := Integer(ANode.EndByte  );
  Len:= EndIdx - StartIdx;
  if (Len <= 0) or (StartIdx < 0) or (EndIdx > Length(ASource)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASource, StartIdx, Len);
end;

{ 1.52 COLS: the 0-based tree-sitter BYTE column of the 0-based CHARACTER (UTF-16) column AChar0 on the 0-based line
  ALine0 of the UTF-8 buffer ASource. AChar0 unchanged when the line is past the buffer's end. }
function ByteCol0Of(const ASource: TBytes; ALine0, AChar0: Integer): Integer;
const
  LF = 10;
begin
  var Start: Integer:= 0;
  var Ln: Integer:= 0;
  while (Ln < ALine0) and (Start < Length(ASource)) do
  begin
    if ASource[Start] = LF then Inc(Ln);
    Inc(Start);
  end;
  if Ln < ALine0 then Exit(AChar0);
  Result:= Utf8CharColToByteCol(ASource, Start, AChar0 + 1) - 1;
end;

function TLSPServer.IdentifierAtPosition(const APath: string; ALine, ACol: Integer): string;
var
  Tree  : TTSTree  ;
  Source: TBytes   ;
  Node  : TTSNode  ;
begin
  Result:= '';
  if not TLiveDocuments.Readable(APath) then Exit;
  // v0.86 (Task 3): transcode ANSI/UTF-16 sources to valid UTF-8 before the
  // parse/slice pipeline (both assume UTF-8); a valid CP1252 file (SOFTWID
  // class) errored here otherwise.
  // v(live-buffer): overlay bytes are produced as UTF-8 already, so they skip
  // the transcode -- running EnsureUtf8Bytes over them would re-sniff a BOM
  // that the editor's buffer does not carry.
  var FromOverlay: Boolean;
  Source:= TLiveDocuments.ReadBytes(APath, FromOverlay);
  if not FromOverlay then Source:= EnsureUtf8Bytes(Source, APath);
  { 1.52 COLS: ACol is a CHARACTER (UTF-16) column -- the client's and the index's unit; the tree counts bytes. }
  var Col: Integer:= ByteCol0Of(Source, ALine, ACol);
  // C15: the C9 preprocessed parse (inactive IFDEF branches blanked, length-preserving, so
  // Source still slices the identifier text) with a bounded read callback.
  Tree:= IdentTreeFor(Source, APath);  { 151 CF: cached; owned by the server, not freed here }
  if Tree = nil then Exit;
  begin
    Node:= FindSmallestNamedAt(Tree.RootNode, ALine, Col);
    if Node.IsNull then Exit;
    // Prefer an identifier-shaped node. If the smallest enclosing is e.g.
    // a `genericDot` (qualified name like Foo.Bar), drill into its rhs.
    if Node.NodeType = 'genericDot' then
    begin
      var Rhs:= Node.ChildByField('rhs');
      if (not Rhs.IsNull) and ContainsPosition(Rhs, ALine, Col) then Node:= Rhs;
    end
    else if Node.NodeType = 'exprDot' then
    begin
      var Rhs:= Node.ChildByField('rhs');
      if (not Rhs.IsNull) and ContainsPosition(Rhs, ALine, Col) then Node:= Rhs;
    end;
    if (Node.NodeType <> 'identifier') and (Node.NodeType <> 'moduleName') then
    begin
      // Try to find an identifier descendant covering the cursor.
      var ChildIt:= Node;
      while (ChildIt.NamedChildCount > 0) and (ChildIt.NodeType <> 'identifier') do
      begin
        var Found:= False;
        for var I:= 0 to ChildIt.NamedChildCount - 1 do
        begin
          var C:= ChildIt.NamedChild(I);
          if ContainsPosition(C, ALine, Col) then
          begin
            ChildIt:= C;
            Found  := True;
            Break;
          end;
        end;
        if not Found then Break;
      end;
      Node:= ChildIt;
    end; // if
    Result:= Trim(NodeTextLocal(Node, Source));
    { on a blank, an operator or a bracket the smallest node is the statement or the declaration around it: its text is no name }
    if not HasNameForm(Result.TrimLeft(['&']), Node.NodeType = 'moduleName') then
      Result:= '';
  end;
end; // function

function TLSPServer.IdentTreeFor(const ASource: TBytes; const APath: string): TTSTree;
begin
  { The key is what the PARSER sees: ParseDelphiUtf8 preprocesses with the file's define
    profile, which a setContext can change without the source changing. Comparing the
    preprocessed bytes makes that a miss; a change confined to an inactive branch is a hit,
    and the tree for it is the same tree (the blanking is length-preserving). }
  var Pre: TBytes:= TAstParseCache.ApplyPreprocess(ASource, APath);
  if (FIdentTree <> nil) and SameText(FIdentTreePath, APath) and (Length(Pre) = Length(FIdentTreePre))
     and ((Length(Pre) = 0) or CompareMem(@Pre[0], @FIdentTreePre[0], Length(Pre))) then
    Exit(FIdentTree);
  FreeAndNil(FIdentTree);
  FIdentTreePath:= '';
  FIdentTreePre := nil;
  FIdentTree:= ParseDelphiUtf8(ASource, APath);
  if FIdentTree <> nil then
  begin
    FIdentTreePath:= APath;
    FIdentTreePre := Pre  ;
  end;
  Result:= FIdentTree;
end; // function

procedure TLSPServer.HandleShutdown(const AId: TJSONValue);
var
  Reply: TJSONObject;
begin
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);
    Reply.AddPair('result', TJSONNull.Create);
    SendMessage(Reply);
    FShuttingDown:= True;
  finally
    Reply.Free;
  end;
end;

procedure TLSPServer.HandleWorkspaceSymbol(const AId: TJSONValue; const AParams: TJSONObject);
{ A5: a thin envelope over ComputeWorkspaceSymbols, which the merge proxy also
  answers from. }
var
  QueryStr: string;
begin
  QueryStr:= '';
  if (AParams <> nil) and (AParams.GetValue('query') <> nil) then QueryStr:= AParams.GetValue('query').Value;
  SendResult(AId, ComputeWorkspaceSymbols(QueryStr));
end; // procedure

function TLSPServer.ComputeWorkspaceSymbols(const AQuery: string): TJSONArray;
var
  Arr    : TJSONArray     ;
  Sym    : TSymbol        ;
  SymObj : TJSONObject    ;
  Kind   : Integer        ;
begin
  Arr:= TJSONArray.Create;
  try
    for var Found: TFoundSymbol in SearchSymbols(FStores, AQuery) do
    begin
      Sym:= Found.Sym;
      case Sym.Kind of
        skClass     : Kind:= 5;
        skInterface : Kind:= 11;
        skRecord    : Kind:= 23;
        skEnum      : Kind:= 10;
        skEnumValue : Kind:= 22;
        skMethod, skConstructor, skDestructor: Kind:= 6 ;
        skProcedure, skFunction              : Kind:= 12;
        skProperty  : Kind:= 7;
        skField     : Kind:= 8;
        skVarDecl   : Kind:= 13;
        skConstDecl : Kind:= 14;
        skUnit, skPackage, skProgram         : Kind:= 2 ;
        skForm      : Kind:= 5;
        skComponent : Kind:= 8;
        else Kind:= 1;
      end; // case
      SymObj:= TJSONObject.Create;
      Arr.AddElement(SymObj);
      SymObj.AddPair('name', Sym.Name);
      SymObj.AddPair('kind', TJSONNumber.Create(Kind));
      SymObj.AddPair('containerName', Sym.QualifiedName);
      SymObj.AddPair('location', LocationFromSymbol(Sym, Found.Store));
    end; // for
  except
    Arr.Free;
    raise;
  end; // try
  Result:= Arr;
end; // function

{ Whether a character of a line can be part of a name. }
function InName(const AText: string; ACol: Integer): Boolean;
begin
  Result:= (ACol >= 0) and (ACol < Length(AText)) and IsNameChar(AText.Chars[ACol]);
end;

{ 2.16: the end of a name belongs to it. A caret behind the last letter (Go<caret>( ) is how a name looks that was just typed,
  and DelphiLSP answers there; the tree has the next node at that column. Any other column comes back as it is. }
function OnName(const APath: string; ALine0, ACol0: Integer): Integer;
begin
  Result:= ACol0;
  var Lines: TArray<string>:= TLiveDocuments.ReadLines(APath);
  if (ALine0 < 0) or (ALine0 > High(Lines)) then Exit;
  if not InName(Lines[ALine0], ACol0) and InName(Lines[ALine0], ACol0 - 1) then Dec(Result);
end;

{ 2.16: the member behind a dot (List.Add: the Add of the type of List, wherever it is declared), with its overloads. False, and
  nothing added, when there is no dot or the type is not known: the caller then lists the namesakes. }
function TLSPServer.BoundDefinition(const AStores: TArray<ISymbolStore>; const APath, AIdent: string; ALine0, ACol0: Integer; AInto: TJSONArray): Boolean;
begin
  var Lines: TArray<string>:= TLiveDocuments.ReadLines(APath);
  if (ALine0 < 0) or (ALine0 > High(Lines)) then Exit(False);
  var First: Integer:= ACol0;
  while InName(Lines[ALine0], First - 1) do Dec(First);
  if not Lines[ALine0].Substring(0, First).TrimRight.EndsWith('.') then Exit(False);
  var Found:= TTypeAtResolver.Resolve(AStores, APath, ALine0 + 1, ACol0 + 1);
  var Guessed: Boolean:= Found.ByNameOnly or Found.Ambiguous or Found.OwnerTypeFallback;
  var InStore: Boolean:= InRange(Found.ResolvedStoreIndex, 0, High(AStores)) and (Found.Resolved.Id > 0);
  Result:= Found.HasResolved and not Guessed and InStore and SameText(Found.Resolved.Name, AIdent);
  if not Result then Exit;
  var Store: ISymbolStore:= AStores[Found.ResolvedStoreIndex];
  AInto.AddElement(LocationFromSymbol(Found.Resolved, Store));
  if Found.Resolved.ParentId <= 0 then Exit;
  for var Sym: TSymbol in Store.FindSymbolsByExactName(AIdent) do
    if (Sym.ParentId = Found.Resolved.ParentId) and (Sym.Id <> Found.Resolved.Id) then AInto.AddElement(LocationFromSymbol(Sym, Store));
end;

procedure TLSPServer.HandleDefinition(const AId: TJSONValue; const AParams: TJSONObject);
{ S0: a thin envelope over ComputeDefinition, which features reach through
  ILspServerContext.Definition -- one body, so the two cannot disagree. }
var
  Path: string ;
  Line: Integer;
  Col : Integer;
begin
  if (Length(FStores) = 0) or not PositionParams(AParams, Path, Line, Col) then
    SendResult(AId, TJSONArray.Create)
  else
    SendResult(AId, ComputeDefinition(Path, Line, Col));
end; // procedure

function TLSPServer.LocalDefinition(const APath: string; ALine0, ACol0: Integer): TJSONObject;
var
  Decl: TLocalName;

  function Position(const APoint: TTSPoint; AByte: Cardinal; const ASource: TBytes): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('line'     , TJSONNumber.Create(Integer(APoint.row)));
    Result.AddPair('character', TJSONNumber.Create(Utf8ByteColToCharCol(ASource, AByte, APoint.column)));
  end;

begin
  Result:= nil;
  if not TLiveDocuments.Readable(APath) then Exit;
  var FromOverlay: Boolean;
  var Source: TBytes:= TLiveDocuments.ReadBytes(APath, FromOverlay);
  if not FromOverlay then Source:= EnsureUtf8Bytes(Source, APath);
  var Tree: TTSTree:= IdentTreeFor(Source, APath);
  if (Tree = nil) or not TLocalScope.DeclarationAt(Tree.RootNode, Source, ALine0, ByteCol0Of(Source, ALine0, ACol0), Decl) then Exit;
  var Range: TJSONObject:= TJSONObject.Create;
  Range.AddPair('start', Position(Decl.Node.StartPoint, Decl.Node.StartByte, Source));
  Range.AddPair('end'  , Position(Decl.Node.EndPoint  , Decl.Node.EndByte  , Source));
  Result:= TJSONObject.Create;
  Result.AddPair('uri'  , FileToUri(APath));
  Result.AddPair('range', Range);
end;

function TLSPServer.ComputeDefinition(const APath: string; ALine0, ACol0: Integer): TJSONArray;
var
  Arr    : TJSONArray     ;
  Path   : string         ;
  Ident  : string         ;
  Symbols: TArray<TSymbol>;
  Sym    : TSymbol        ;
begin
  Arr:= TJSONArray.Create;
  try
    Path:= APath;
    if Length(FStores) = 0 then Exit(Arr);
    var Col0: Integer:= OnName(Path, ALine0, ACol0);
    Ident:= IdentifierAtPosition(Path, ALine0, Col0);
    var Local: TJSONObject:= if Ident <> '' then LocalDefinition(Path, ALine0, Col0) else nil;
    if Local <> nil then
      Arr.AddElement(Local)
    else if Ident <> '' then
    begin
      { v0.40.3: iterate every store, accumulate definitions.

        THROUGH StoresForFile, exactly as ComputeHover does. Hover was taught to
        put a loose file's own unit in front of the library; F12 was not, so
        hovering a symbol named the local declaration and pressing F12 on the
        same symbol jumped into the RTL. Measured on the guard fixture: Apply in
        an unowned unit returned FarAwayLib.pas and never LooseUnit.pas. }
      var DefStores: TArray<ISymbolStore>:= StoresForFile(Path);
      if BoundDefinition(DefStores, Path, Ident, ALine0, Col0, Arr) then Exit(Arr);
      var DefShadow: ICopyShadow:= LoadShadow(DefStores); { 1.67 COND-READ: F12 lands once, on the project copy }
      for var StIdx:= 0 to High(DefStores) do
      begin
        Symbols:= KeepSymbols(DefShadow, DefStores[StIdx].DbPath, DefStores[StIdx], DefStores[StIdx].FindSymbolsByExactName(Ident));
        for Sym in Symbols do Arr.AddElement(LocationFromSymbol(Sym, DefStores[StIdx]));
        { The file's own declaration wins outright -- see EphemeralLeads. A name
          the loose unit does NOT declare finds nothing here and falls through to
          the library, which is how a library-only symbol stays reachable. }
        if (StIdx = 0) and (Length(Symbols) > 0) and EphemeralLeads(DefStores) then Break;
      end;
    end;
  except
    Arr.Free;
    raise;
  end; // try
  Result:= Arr;
end; // function

procedure TLSPServer.HandleReferences(const AId: TJSONValue; const AParams: TJSONObject);
{ S0: a thin envelope over ComputeReferences (ILspServerContext.References). }
var
  Path       : string     ;
  Line       : Integer    ;
  Col        : Integer    ;
  Context    : TJSONObject;
  IncludeDecl: Boolean    ;
begin
  if (Length(FStores) = 0) or not PositionParams(AParams, Path, Line, Col) then
  begin
    SendResult(AId, TJSONArray.Create);
    Exit;
  end;
  IncludeDecl:= True;
  Context:= AParams.GetValue('context') as TJSONObject;
  if Context <> nil then
  begin
    var IncDeclVal:= Context.GetValue('includeDeclaration');
    if IncDeclVal is TJSONBool then IncludeDecl:= TJSONBool(IncDeclVal).AsBoolean;
  end;
  SendResult(AId, ComputeReferences(Path, Line, Col, IncludeDecl));
end; // procedure

destructor TLspCaptureContext.Destroy;
begin
  FResult.Free;
  inherited Destroy;
end;

procedure TLspCaptureContext.Reply(const AId: TJSONValue; AResult: TJSONValue);
begin
  FResult.Free;
  FResult:= if AResult = nil then TJSONNull.Create else AResult;
end;

procedure TLspCaptureContext.ReplyError(const AId: TJSONValue; ACode: Integer; const AMessage: string);
begin
  Writeln(ErrOutput, 'drag-lint LSP: a feature answered an error (', ACode, '): ', AMessage);   { stderr only: stdout is the relay's }
end;

function TLspCaptureContext.TakeResult: TJSONValue;
begin
  Result := FResult;
  FResult:= nil;
end;

function TLSPServer.ComputeFeatureResult(const AMethod: string; const AParams: TJSONObject): TJSONValue;
var
  Feature: TLspFeature;
begin
  Result:= nil;
  if not FFeatureByMethod.TryGetValue(AMethod, Feature) then Exit;
  var Capture: TLspCaptureContext:= TLspCaptureContext.Create(Self);
  var Ctx: ILspServerContext:= Capture;   { the interface reference owns the instance }
  var Id: TJSONValue:= TJSONNumber.Create(0);   { a feature replies only to a request; the id goes nowhere }
  try
    FWorkLock.Enter;
    var Skips: Boolean:= SkipUnreadableSource;
    try
      SkipUnreadableSource:= not MatchText(AMethod, LSP_EDIT_METHODS);
      Feature.Handle(Ctx, AMethod, Id, AParams);
    finally
      SkipUnreadableSource:= Skips;
      FWorkLock.Leave;
    end;
    Result:= Capture.TakeResult;
  finally
    Id.Free;
  end;
end;

{ 1.52 BK-SCOPEUI B47: one Location per call site. The name answer lists a member call
  (A.Run) once as the call row and once as the member-access row -- two byte-identical
  Locations, so Find All References showed every member call twice. Equal JSON is an
  equal Location (uri + range), so the first one stays and later copies go. }
procedure DedupeLocations(AArr: TJSONArray);
begin
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var I: Integer:= 0;
    while I < AArr.Count do
    begin
      var Key: string:= AArr.Items[I].ToJSON;
      if Seen.ContainsKey(Key) then AArr.Remove(I).Free
      else
      begin
        Seen.Add(Key, True);
        Inc(I);
      end;
    end;
  finally
    Seen.Free;
  end;
end;
function TLSPServer.ComputeReferences(const APath: string; ALine0, ACol0: Integer; AIncludeDecl: Boolean): TJSONArray;
var
  Arr        : TJSONArray        ;
  Path       : string            ;
  Ident      : string            ;
  Refs       : TArray<TReference>;
  Symbols    : TArray<TSymbol>   ;
  IncludeDecl: Boolean           ;
  R          : TReference        ;
  Sym        : TSymbol           ;
begin
  Arr:= TJSONArray.Create;
  try
    Path       := APath;
    IncludeDecl:= AIncludeDecl;
    if Length(FStores) = 0 then Exit(Arr);
    var Col0: Integer:= OnName(Path, ALine0, ACol0);
    Ident:= IdentifierAtPosition(Path, ALine0, Col0);
    if Ident <> '' then
    begin
      { v0.40.3: iterate every store for both callers and declarations.
        Through StoresForFile for the same reason HandleDefinition does. }
      var RefStores: TArray<ISymbolStore>:= StoresForFile(Path);
      { 1.52 FUSCOPE: scope symbol (the default) answers the symbol the position is
        BOUND to; nothing bound falls through to the name answer below (scope project). }
      if (FUsagesScope = usSymbol) and AddBoundReferences(Arr, RefStores, Path, Ident, ALine0, Col0, IncludeDecl) then
      begin
        DedupeLocations(Arr);
        Exit(Arr);
      end;
      if FUsagesScope in [usGroup, usEverywhere] then
      begin
        var Own: TArray<string>:= nil;
        for var St: ISymbolStore in RefStores do Own:= Own + [StorePathOf(St)];
        var Note: string;
        RefStores:= RefStores + ExtraScopeStores(FUsagesScope, Own, FUsagesGroup, Note);
        if Note <> '' then Writeln(ErrOutput, 'drag-lint LSP: references: ', Note);
      end
      else
      begin
        { INT8 (1.52): scope symbol / project answers from this project's index; a library
          store's rows are not in it (`usages --scope project` drops library-*.sqlite the same
          way). A loose file that no project store indexes keeps every store: "this project"
          is undefined there, and its library declaration is what references must find. }
        var ProjectStores: TArray<ISymbolStore>:= nil;
        var Indexed: Boolean:= False;
        for var St: ISymbolStore in RefStores do
          if not IsLibraryDbPath(StorePathOf(St)) then
          begin
            ProjectStores:= ProjectStores + [St];
            { the ephemeral store of a loose file (StoresForFile) is no project index }
            if (St <> FEphemStore) and (St.FindFileIdByPath(Path) > 0) then Indexed:= True;
          end;
        if Indexed then RefStores:= ProjectStores;
      end;
      for var Item in RefStores do
      begin
        Refs:= Item.FindCallersByName(Ident);
        for R in Refs do Arr.AddElement(LocationFromRef(R, Item));
        if IncludeDecl then
        begin
          Symbols:= Item.FindSymbolsByExactName(Ident);
          for Sym in Symbols do Arr.AddElement(LocationFromSymbol(Sym, Item));
        end;
        { NO early Break here, unlike HandleDefinition, and the difference is
          deliberate. 'Go to definition' wants the ONE declaration the reader is
          standing on; 'find all references' wants BREADTH, so stopping at the
          first store that answered would drop exactly what was asked for.
          Measured while writing this: with the Break in, references on a
          library-only routine returned the loose file's call site and silently
          LOST the library declaration that includeDeclaration had requested.
          The defect being fixed here is that the loose unit's own refs were
          MISSING, not that the other stores' were present. }
      end;
    end;
  except
    Arr.Free;
    raise;
  end; // try
  DedupeLocations(Arr);
  Result:= Arr;
end; // function

function TLSPServer.AddBoundReferences(AArr: TJSONArray; const AStores: TArray<ISymbolStore>; const APath, AIdent: string;
  ALine0, ACol0: Integer; AIncludeDecl: Boolean): Boolean;
begin
  Result:= False;
  for var Home: ISymbolStore in AStores do
  begin
    if Home.FindFileIdByPath(APath) <= 0 then Continue;
    var B: TUsageBinding:= BindUsageAt(Home, APath, AIdent, ALine0 + 1, ACol0 + 1);
    if not B.Bound then Exit(False);
    if B.HasDecl then
    begin
      { symbol ids are per store: a declaration's users are in its own store }
      var Decls: TArray<TSymbol>;
      for var R: TReference in BoundUsageRefs(Home, B, Decls) do AArr.AddElement(LocationFromRef(R, Home));
      if AIncludeDecl then
        for var D: TSymbol in Decls do AArr.AddElement(LocationFromSymbol(D, Home));
    end
    else
      { a library target: every store's rows bound to that qualified name }
      for var St: ISymbolStore in AStores do
      begin
        var Decls: TArray<TSymbol>:= St.FindSymbolsByExactName(B.QName);
        for var R: TReference in UsageRefsForName(St, B.QName, Decls) do AArr.AddElement(LocationFromRef(R, St));
        if AIncludeDecl then
          for var D: TSymbol in Decls do AArr.AddElement(LocationFromSymbol(D, St));
      end;
    Exit(True);
  end;
end;

function TLSPServer.ExtraScopeStores(AScope: TUsageScope; const AOwnPaths: TArray<string>; const AGroup: string; out ANote: string): TArray<ISymbolStore>;
begin
  Result:= nil;
  for var D: string in UsageScopeDbs(AScope, AOwnPaths, AGroup, '', ANote) do
  begin
    var Known: Boolean:= False;
    for var P: string in AOwnPaths do
      if SameText(ExpandFileName(P), D) then Known:= True;
    if Known then Continue;
    var Extra: ISymbolStore:= OpenReaderStore(D, FLane);
    if Extra <> nil then Result:= Result + [Extra]
    else AddUnreadIndex(ANote, D);
  end;
end;

procedure TLSPServer.ApplyUsageSettings(const ASettings: TJSONObject);begin
  if ASettings = nil then Exit;
  var Scope: TUsageScope;
  var Word: string:= JsonStrOf(ASettings, 'usagesScope');
  if (Word <> '') and TryParseUsageScope(Word, Scope) then FUsagesScope:= Scope
  else if Word <> '' then Writeln(ErrOutput, 'drag-lint LSP: unknown usagesScope "', Word, '"; use ', UsageScopeChoices);
  if ASettings.GetValue('usagesGroup') <> nil then FUsagesGroup:= JsonStrOf(ASettings, 'usagesGroup');
  if ASettings.GetValue('renameCompileGate') is TJSONBool then FRenameCompileGate:= TJSONBool(ASettings.GetValue('renameCompileGate')).AsBoolean;
end;

function TLSPServer.RenameCompileGateFor(out AProject, APlatform: string): Boolean;
begin
  AProject := FClientProject;
  APlatform:= FClientPlatform;
  Result   := FRenameCompileGate;
end;

// v0.42: render a symbol as a Code-Insight-style declaration line, e.g.
//   function TShape.Area: Double          (proc-likes: sig has params+return)
//   constructor Create(const AName: string)
//   property Name: string                 (prop/field/const/var: sig is type)
//   class TShape                          (containers: no signature)
// Signature already carries the leading '(' or ': ' for proc-likes, so we
// concatenate directly; for type-valued kinds we insert ': ' before the type.
// Value kinds take their type from DescribeDeclaredType -- the describer the
// hover model uses -- so a bare re-published property ('property Text;')
// shows the type its ancestor declares, plus a '// declared in' note, and a
// local var / parameter shows its type at all. AStore owns ASym.
function DeclLineFor(const ASym: TSymbol; const AStore: ISymbolStore): string;
var
  Keyword : string;
  Sig     : string;
  Declared: TDeclaredType;
begin
  Sig:= ASym.Signature;
  case ASym.Kind of
    skFunction   : Keyword:= 'function';
    skProcedure  : Keyword:= 'procedure';
    skConstructor: Keyword:= 'constructor';
    skDestructor : Keyword:= 'destructor';
    skMethod     : { class/interface methods: tell function from procedure by whether the
        signature carries a return type. }
      Keyword:= if (Sig <> '') and ((Sig[1] = ':') or (Sig.Contains('): '))) then 'function' else 'procedure';
    skProperty : Keyword:= 'property';
    skField, skVarDecl, skLocalVar: Keyword:= 'var';
    skConstDecl: Keyword:= 'const';
    skParam    : Keyword:= '';
    else Keyword:= ASym.Kind.ToText;
  end; // case
  { 1.40 (CLASSCTOR-KIND): 'class constructor Create', as declared. }
  if ASym.IsClassMethod and (Keyword <> '') then Keyword:= 'class ' + Keyword;

  case ASym.Kind of
    skFunction, skProcedure, skConstructor, skDestructor, skMethod:
      // Sig is '(args): Ret' or ': Ret' or '(args)' or '' -- concat directly.
      Result:= Format('%s %s%s', [Keyword, ASym.Name, Sig]);
    skProperty, skField, skVarDecl, skConstDecl, skLocalVar, skParam:
      begin
        Declared:= DescribeDeclaredType(ASym, AStore);
        { A const keeps its whole signature ('Integer = 5'): the value is the
          point of hovering one. }
        if (ASym.Kind <> skConstDecl) and (Declared.TypeName <> '') then Sig:= Declared.TypeName;
        Result:= if Sig <> '' then Trim(Format('%s %s: %s', [Keyword, ASym.Name, Sig]))
                  else Trim(Format('%s %s', [Keyword, ASym.Name]));
        if Declared.DeclaredIn <> '' then Result:= Result + '  // declared in ' + Declared.DeclaredIn;
      end;
    else Result:= Format('%s %s', [Keyword, ASym.Name]);
  end;
end; // function

// v0.46 hover polish. Two passes over the candidate symbols:
//   1. De-duplicate by (QualifiedName, FileId, StartLine). A doubled index (the
//      pre-0.46 accumulate bug) otherwise renders a phantom "N overloads".
//   2. If any source declaration (not skForm/skComponent) is present, drop the
//      DFM component/form entries: a published field in the .pas and its
//      generated DFM object describe the same thing, and the source declaration
//      carries the real declared type (what the IDE shows on hover).
// The candidate list is small (capped at 50 upstream), so a linear dedup is fine.
function DedupAndPreferSource(const ASyms: TArray<TSymbol>): TArray<TSymbol>;
  function IsSourceKind(AKind: TSymbolKind): Boolean                        ;
  begin
    Result:= (AKind not in [skForm, skComponent]);
  end;
var
  I        : Integer        ;
  Dup      : Boolean        ;
  HasSource: Boolean        ;
  Deduped  : TArray<TSymbol>;
begin
  SetLength(Deduped, 0);
  HasSource:= False;
  for I:= 0 to High(ASyms) do
  begin
    Dup:= False;
    for var Elem in Deduped do
      if (Elem.QualifiedName = ASyms[I].QualifiedName) and (Elem.FileId = ASyms[I].FileId) and (Elem.StartLine = ASyms[I].StartLine) then
      begin
        Dup:= True;
        Break;
      end;
    if Dup then Continue;
    SetLength(Deduped, Length(Deduped) + 1);
    Deduped[High(Deduped)]:= ASyms[I];
    if IsSourceKind(ASyms[I].Kind) then HasSource:= True;
  end; // for

  if not HasSource then Exit(Deduped);

  // A source declaration is present -> drop the generated DFM components.
  SetLength(Result, 0);
  for var Item in Deduped do
    if IsSourceKind(Item.Kind) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)]:= Item;
    end;
end; // begin

// v0.46: compiler intrinsics that are NOT real indexed symbols. Hovering one
// (e.g. `Assigned(X)`) otherwise matched a random library symbol of the same
// name (FMX.Graphics.TCanvasSaveState.Assigned, a property) because the project
// DB has no such symbol and the search fell through to the library DB.
//
// The TABLE MOVED to DRagLint.Core.Model (IntrinsicSignature /
// IsCompilerIntrinsic) when the documentation facts builder needed the same
// list to keep intrinsics out of its "Calls:" lines. Two copies of one list is
// a drift channel; there is now one, and this unit reads it through its
// existing DRagLint.Core.Model dependency.

function QualifiedKindText(const ASym: TSymbol): string;
{ The symbol's kind, prefixed by the qualifiers that decide whether it can be
  used at a given call site -- visibility, and for properties the accessor
  shape. 'field' -> 'protected field'; 'property' -> 'read-only property'.

  Deliberately silent for public/published and for read/write: those constrain
  nothing, so a marker there would be noise that devalues the marker elsewhere.
  Both facts are already stored (Modifiers, PropAccess), so this costs no
  extractor change and no DRAGLINT_EXTRACTOR_VERSION bump. }
var
  Vis: string;
  Acc: string;
begin
  Result:= ASym.Kind.ToText;

  if ASym.Kind = skProperty then
  begin
    Acc:= LowerCase(Trim(ASym.PropAccess));
    if      Acc = 'ro' then Result:= 'read-only '  + Result
    else if Acc = 'wo' then Result:= 'write-only ' + Result;
    { 'rw' and '' (a bare redeclaration inheriting its accessors) say nothing. }
  end;

  Vis:= LowerCase(Trim(ASym.Modifiers));
  if      Vis.Contains('private') then Result:= 'private '   + Result
  else if Vis.Contains('protected') then Result:= 'protected ' + Result;
end;

{ ---- ephemeral single-unit index -------------------------------------------
  INBOX-lsp-hover-unindexed-file-resolves-library-symbol. See the field block
  on TLSPServer for the defect and the owner's ruling; only the mechanics are
  here. Guarded by DLTester DLT.T4fs3.LspHoverUnindexedFile, which was
  run RED first: CASE 1 and CASE 2 named FarAwayLib.TFarAwayThing.Apply while
  PC1/PC2/NC1/NC2 passed. }

function TLSPServer.AnyStoreOwns(const APath: string): Boolean;
begin
  Result:= False;
  if APath = '' then Exit;
  for var St in FStores do
    if St.FindFileIdByPath(APath) > 0 then Exit(True);
end; // function

const
  { BuildEphemeralStore's name, exactly: pid, sequence, .sqlite, and SQLite's own siblings. }
  EPHEM_NAME_PATTERN = '^drag-lint-lsp-ephem-([0-9]+)-[0-9]+\.sqlite(-wal|-shm|-journal)?$';
  { WinNT.h; Winapi.Windows does not declare it. Enough for GetExitCodeProcess and
    GetProcessTimes, and granted on processes PROCESS_QUERY_INFORMATION is not. }
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;

{ Is the pid in an ephemeral store's name no longer its owner? A pid nobody runs
  (OpenProcess says ERROR_INVALID_PARAMETER), a process that has exited, or a
  running process created after the file -- Windows reuses pids. Access denied
  means the process exists: kept. }
function EphemOwnerGone(pPid: Cardinal; const pFile: string): Boolean;
var
  H: THandle;
  Code: DWORD;
  Created, Exited, Kernel, User: TFileTime;
  St: TSystemTime;
begin
  if pPid = GetCurrentProcessId then Exit(False);
  H:= OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, pPid);
  if H = 0 then Exit(GetLastError = ERROR_INVALID_PARAMETER);
  try
    if GetExitCodeProcess(H, Code) and (Code <> STILL_ACTIVE) then Exit(True);
    if not (GetProcessTimes(H, Created, Exited, Kernel, User) and FileTimeToSystemTime(Created, St)) then Exit(False);
    Result:= SystemTimeToDateTime(St) > TFile.GetCreationTimeUtc(pFile);
  finally
    CloseHandle(H);
  end;
end;

function SweepStaleEphemeralStores(const pDir: string): Integer;
begin
  Result:= 0;
  if (pDir = '') or not TDirectory.Exists(pDir) then Exit;
  try
    for var F: string in TDirectory.GetFiles(pDir, 'drag-lint-lsp-ephem-*') do
    begin
      var M: TMatch:= TRegEx.Match(TPath.GetFileName(F), EPHEM_NAME_PATTERN, [roIgnoreCase]);
      if not M.Success then Continue;
      var Pid: Int64:= StrToInt64Def(M.Groups[1].Value, 0);
      if (Pid <= 0) or (Pid > High(Cardinal)) then Continue;
      if EphemOwnerGone(Cardinal(Pid), F) and System.SysUtils.DeleteFile(F) then Inc(Result);
    end;
  except
    { Best effort, see the declaration: a folder that cannot be listed or a file that vanished mid-sweep must not stop the LSP from starting. }
  end;
end;

procedure TLSPServer.DropEphemeralStore;
{ Releasing the interface closes the connection; the -wal/-shm companions are
  WAL-mode siblings of the same database and go with it. Best-effort by design:
  a file left behind in %TEMP% is a nuisance, an exception raised on didClose is
  a broken session. }
begin
  FEphemStore:= nil;
  FEphemFile := '';
  FEphemStamp:= 0;
  if FEphemDbPath = '' then Exit;
  for var Suffix in TArray<string>.Create('', '-wal', '-shm') do
    try
      if TFile.Exists(FEphemDbPath + Suffix) then TFile.Delete(FEphemDbPath + Suffix);  // REVIEWED 2026-11-19 SLZ-MARK: own ephemeral temp DB; the exception is swallowed on purpose
    except
      { see above -- deliberately swallowed }
    end;
  FEphemDbPath:= '';
end; // procedure

function TLSPServer.BuildEphemeralStore(const APath: string; AStamp: TDateTime): Boolean;
var
  SavedOut: TTextRec;
begin
  Result:= False;
  var Hold: IInterface:= TSharedHold.Create;  // dl:ok write-only-local@b05b -- REVIEWED 2026-12-27 R2: scope guard: the redirect of Output below is process-wide
  DropEphemeralStore;
  ClearDocFactsMemos;  { 151 CF: the new store may reuse the dropped one's address }
  Inc(GEphemSeq);
  { The database goes to %TEMP%, never beside the user's source -- a stray
    .sqlite dropped next to a file someone merely HOVERED would be a second
    defect, and this repo has already paid for one of those
    (stray-empty-index-on-retired-default-path). Named by pid + sequence so a
    handle a previous attempt failed to release can never be reopened by
    accident. Recorded on the field immediately, so the except below can
    delete it. }
  FEphemDbPath:= TPath.Combine(TPath.GetTempPath,
    Format('drag-lint-lsp-ephem-%d-%d.sqlite', [GetCurrentProcessId, GEphemSeq]));
  try
    if TFile.Exists(FEphemDbPath) then TFile.Delete(FEphemDbPath);  // REVIEWED 2026-11-19 SLZ-MARK: own ephemeral temp DB; the exception is swallowed on purpose

    var S: ISymbolStore:= TSQLiteSymbolStore.Create(FEphemDbPath);
    S.Migrate;

    { Delphi parser only. A .dfm carries no hover positions of its own and the
      SQL parser would claim nothing here; both would only widen what this path
      can fail at. }
    var Idx: TIndexer:= TIndexer.Create(S, [TDelphi13Parser.Create]);
    try
      { TIndexer reports per-file progress with a BARE Writeln -- that is
        System.Output, and in THIS process stdout IS the JSON-RPC transport
        (SendMessage writes STD_OUTPUT_HANDLE directly). A single
        '  <path> -> N symbols' line ahead of a Content-Length header
        desynchronises the client for the rest of the session, which is a worse
        failure than the hover this fixes. Redirect for the duration, exactly as
        DoReconcileProject does for the same reason, and restore in the finally
        so an exception cannot leak the redirect.

        Editing Indexer.pas to take a quiet flag would be the tidier fix and is
        FORBIDDEN here: that unit is inside the DRAGLINT_EXTRACTOR_VERSION hash
        surface, so touching it re-parses every database on the machine.

        DLTester DLT.T4fs3.LspHoverUnindexedFile asserts on the RAW stdout of the very
        reply that builds the index (NC2), because a redirect that silently
        stopped working would otherwise look exactly like success. }
      try
        Move(TTextRec(Output), SavedOut, SizeOf(TTextRec));
        AssignFile(Output, 'NUL');
        Rewrite(Output);
        Idx.IndexFile(APath);
      finally
        { Guarded, unlike the CLI precedent: if Rewrite itself failed, Output is
          assigned-but-not-open and Flush would raise from inside a finally --
          losing the real error AND leaving stdout redirected. The Move has to
          happen either way. }
        try
          Flush    (Output);
          CloseFile(Output);
        except
          { NUL may never have opened }
        end;
        Move(SavedOut, TTextRec(Output), SizeOf(TTextRec));
      end;

      { The link passes an ordinary scan runs, MINUS ResolveCallTargets. Hover
        needs declarations, uses and ancestry; call edges it does not, and
        ResolveCallTargets is the one pass that would reach across into the
        library index -- unbounded work on the hover path. One file, so these
        four are microseconds.

        The fourth, ApplyInheritedFieldFacts (v23, spec F2), is why Idx is
        still alive here: it consumes the held-identifier list the parse left
        on THIS indexer instance, so it must run on the same Idx, AFTER
        ResolveAncestry (it reads the ancestry that pass just wrote) and
        BEFORE Idx.Free. Without it a hover on a method of a file no store
        owns showed 'Writes: FOwn' and dropped a field the method assigns
        on its base class -- the one fact an ephemeral store CAN know, when
        the base is declared in the same unit. A base in another unit is out
        of reach here by construction (one-file store, F6: absence, never a
        guess). It writes nothing to stdout itself (the CLI's Stage wrapper
        prints the 'facts-inherited' line, not the method), so it runs
        outside the redirect; NC2 in DLTester DLT.T4fs3.LspHoverUnindexedFile reads
        the raw stdout of this very reply and would catch a print. }
      S.ResolveUnitUseTargets;
      S.ResolveAncestry;
      S.ResolveHelpers;
      Idx.ApplyInheritedFieldFacts;
    finally
      Idx.Free;
    end;

    { EXISTENCE IS NOT SUFFICIENCY. A store that opened cleanly and holds
      nothing answers 'not mine' for everything and would push the real answer
      one place further away, so the ephemeral store is adopted only once it
      demonstrably contains the file. }
    if S.FindFileIdByPath(APath) <= 0 then
    begin
      S:= nil;
      DropEphemeralStore;
      Exit;
    end;

    FEphemStore:= S;
    FEphemFile := APath;
    FEphemStamp:= AStamp;
    Result     := True;
  except
    on E: Exception do
    begin
      { Never fatal. The caller falls back to the ordinary store list, i.e. the
        behaviour that shipped before this existed. stderr, never stdout. }
      Writeln(ErrOutput, 'drag-lint LSP: ephemeral index failed for ', APath, ': ', E.Message);
      DropEphemeralStore;
    end;
  end; // try
end; // function

{ Does AStores lead with the ephemeral single-unit store -- i.e. was this list
  built for a file NO configured index owns?

  Callers use it to let the file's OWN declaration win outright. Accumulating
  across every store is right for a multi-DB project, where the same name
  legitimately lives in several project databases; it is wrong for a loose file,
  where the library's namesakes are noise in front of the declaration the reader
  is standing on. Scoped deliberately: for a file some index DOES own,
  StoresForFile returns FStores unchanged, this returns False, and every request
  behaves exactly as it did before. }
function TLSPServer.EphemeralLeads(const AStores: TArray<ISymbolStore>): Boolean;
begin
  Result:= (FEphemStore <> nil) and (Length(AStores) > 0) and (AStores[0] = FEphemStore);
end;

{ ---- LSP-1 CORE: per-file project context ----------------------------------
  SPEC.md (C:\TEMP\claude\lanes\lsp-context) 1b + 3; owner ruling D1: the LSP
  answers like the IDE -- the file's active project + platform select THAT
  project's DB and THAT platform's library DB, never another project's store.
  Guarded by tests\autotest\run_lsp_context_*.ps1. }

{ The libraries.<APlatform>.libraryDb of the central defaults, or ''. }
function DefaultsLibraryDbFor(const ADefaults: TContextDefaults; const APlatform: string): string;
begin
  Result:= '';
  for var L: TLibraryDefault in ADefaults.Libraries do
    if SameText(L.PlatformName, APlatform) then Exit(L.LibraryDb);
end;

{ The outDir a PRIVATE engine copy's own drag-lint.json declares, with a trailing
  delimiter; '' for an engine at a deployed location, for no json, for no outDir. }
function PrivateEngineOutDir: string;
begin
  Result:= '';
  var ExeDir: string:= ExtractFilePath(ParamStr(0));
  var LowDir: string:= LowerCase(ExeDir);
  if LowDir.Contains('\third_party\dll-win64\') or LowDir.Contains('\program files')
    or LowDir.Contains('\appdata\local\programs\') or LowDir.Contains('\globalstorage\') then Exit;
  var Cfg: string:= ExeDir + 'drag-lint.json';
  if not TFile.Exists(Cfg) then Exit;
  try
    var Manifest: TIndexManifest:= TManifestIO.ParseText(TSourceFile.ReadAllText(Cfg), ExeDir);
    if Manifest.OutDir <> '' then
      Result:= IncludeTrailingPathDelimiter(TPath.GetFullPath(TPath.Combine(ExeDir, Manifest.OutDir)));
  except
    on E: Exception do Result:= ''; { a manifest that will not load keeps today's fallback }
  end;
end;

{ E-PLATLIB-PRIVATE-OUTDIR: the central defaults belong to the USER, not to this engine. A
  private engine that names its own outDir must not reach through them to the real library,
  so a defaults library outside that outDir is dropped, and stderr says so. A deployed engine
  keeps every entry. Pinned by tests\dltester\areas\t4fs4 (LspLibraryPrivateOutdir).
  1.71: an isolated engine ("isolated": true) reads no configuration of the user either, so
  without an outDir every defaults library is dropped. Pinned by areas\v171hoverlink. }
function LibrariesVisibleToThisEngine(const ALibraries: TArray<TLibraryDefault>): TArray<TLibraryDefault>;
begin
  Result:= ALibraries;
  var OutDir: string:= PrivateEngineOutDir;
  if (OutDir = '') and not TManifestIO.IsIsolated(ExtractFilePath(ParamStr(0))) then Exit;
  Result:= nil;
  for var L: TLibraryDefault in ALibraries do
    if (L.LibraryDb = '') or ((OutDir <> '') and StartsText(OutDir, TPath.GetFullPath(L.LibraryDb))) then Result:= Result + [L]
    else if OutDir = '' then Writeln(ErrOutput, 'drag-lint LSP: isolated engine: defaults library ', L.LibraryDb, ' ignored')
    else Writeln(ErrOutput, 'drag-lint LSP: private engine: defaults library ', L.LibraryDb, ' ignored, it is outside the outDir of this engine''s drag-lint.json (', OutDir, ')');
end;

function TLSPServer.Defaults: TContextDefaults;
begin
  if not FDefaultsRead then
  begin
    FDefaultsRead:= True;
    var Notices: TArray<string>;
    if TryLoadContextDefaults(FDefaults, Notices) then FDefaults.Libraries:= LibrariesVisibleToThisEngine(FDefaults.Libraries)
    else FDefaults:= Default(TContextDefaults);
    { 1.68 LIBMIGRATE: a pre-rename library name was moved to its -D13 successor; say so once
      on stderr and in the client's output log (window/logMessage). }
    for var N: string in Notices do
    begin
      Writeln(ErrOutput, N);
      var Params: TJSONObject:= TJSONObject.Create;
      Params.AddPair('type'   , TJSONNumber.Create(LSP_MSG_TYPE_INFO));
      Params.AddPair('message', N);
      QueueNotification('window/logMessage', Params);
    end;
  end;
  Result:= FDefaults;
end;

class function TLSPServer.DprojStamp(const AFile: string): string;
begin
  Result:= '';
  try
    if (AFile <> '') and TFile.Exists(AFile) then
      Result:= FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTime(AFile));
  except
    on E: Exception do Result:= ''; // an unreadable stamp only costs a re-resolve
  end;
end;

function ProjectSearchStamp(const APath: string): string; forward;

function TLSPServer.ProjectDbFor(const APath: string): string;
begin
  Result:= DbSetFor(APath, FileContext(APath)).ProjectDb;
end;

function TLSPServer.FileContext(const APath: string): TLspFileContext;
var
  Key  : string;
  Entry: TCtxEntry;
begin
  Key:= LowerCase(APath);
  var Had: Boolean:= FCtxCache.TryGetValue(Key, Entry);
  if Had and (Entry.Ctx.Project <> '') and (Entry.Stamp = DprojStamp(Entry.Ctx.Project)) then Exit(Entry.Ctx);
  { 148 LS: a file with no project re-checks the folders the project search reads (at most
    every LSP_CTX_RECHECK_MS), so a project file created mid-session is seen without a restart. }
  if Had and (Entry.Ctx.Project = '') then
  begin
    var NowTick: UInt64:= GetTickCount64;
    if NowTick - Entry.Checked < LSP_CTX_RECHECK_MS then Exit(Entry.Ctx);
    Entry.Checked:= NowTick;
    if Entry.Stamp = ProjectSearchStamp(APath) then
    begin
      FCtxCache.AddOrSetValue(Key, Entry);
      Exit(Entry.Ctx);
    end;
  end;
  if Had then TProjectProfileCache.Forget(APath); { its file -> .dproj memo may hold the answer of before }
  Entry.Ctx    := ComputeFileContext(APath);
  Entry.Stamp  := if Entry.Ctx.Project <> '' then DprojStamp(Entry.Ctx.Project) else ProjectSearchStamp(APath);
  Entry.Checked:= GetTickCount64;
  FCtxCache.AddOrSetValue(Key, Entry);
  Result:= Entry.Ctx;
end;

{ Wave 149 LX (a3 display, aligned to EffectiveIndexPlatform since b76a5e20): the platform of a
  .dproj that carries no active selection (no $(Platform) marker, no delphilsp.json): the
  manifest's defaultPlatform, else Win32 (owner ruling a3). It used to be the platform the
  project DECLARES (Win64 if targeted): neither the index nor the per-file lint reads that set,
  so the status said Win64 over a parse that was Win32. Never raises. }
function MarkerlessDprojPlatform: string;
const
  NO_PLATFORM_DEFAULT = 'Win32'; // ruling a3: no platform named anywhere -> Win32
begin
  Result:= '';
  try
    Result:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir).Settings.DefaultPlatform;
  except
    on E: Exception do Result:= ''; // fail-open: an unreadable manifest names no default
  end;
  if Result = '' then Result:= NO_PLATFORM_DEFAULT;
end;

{ A folder FindListingProject never looks inside: index, build and VCS output. }
function IsProjectSearchSkipped(const AName: string): Boolean;
begin
  Result:= MatchText(AName, ['_D-RAG', '__history', '__recovery', 'Win32', 'Win64', '.git', '.hg', 'node_modules']);
end;

{ The checkout's top: a .git folder, a .git FILE (a worktree) or an .hg folder. }
function IsRepositoryRoot(const ADir: string): Boolean;
var
  Git: string;
begin
  { IncludeTrailingPathDelimiter, not TPath.Combine: 'C:' + '.git' is relative to the current folder of C: }
  Git:= IncludeTrailingPathDelimiter(ADir) + '.git';
  Result:= TDirectory.Exists(Git) or TFile.Exists(Git) or TDirectory.Exists(IncludeTrailingPathDelimiter(ADir) + '.hg');
end;

{ Project files directly in ADir, sorted; a .dpr only when no .dproj of its name exists. }
function ProjectFilesIn(const ADir: string): TArray<string>;
begin
  Result:= nil;
  try
    Result:= TDirectory.GetFiles(ADir, '*.dproj');
    { *.dpr also matches .dproj through the 8.3 name: test the real extension. }
    for var F: string in TDirectory.GetFiles(ADir, '*.dpr') do
      if SameText(ExtractFileExt(F), '.dpr') and not TFile.Exists(ChangeFileExt(F, '.dproj')) then
        Result:= Result + [F];
    TArray.Sort<string>(Result);
  except
    on E: Exception do Result:= nil; // an unreadable folder holds no candidate
  end;
end;

{ 148 LS: what a project search of ADir reads -- the write time of ADir and of each folder
  just under it that NearProjects lists. Creating or deleting a file changes its folder's
  write time, so a project file created mid-session changes the stamp. '' = unreadable. }
function NearStamp(const ADir: string): string;
begin
  Result:= '';
  try
    var Sb: TStringBuilder:= TStringBuilder.Create;
    try
      Sb.Append(FormatDateTime(LSP_DIR_STAMP_FMT, TDirectory.GetLastWriteTime(ADir)));
      var Subs: TArray<string>:= TDirectory.GetDirectories(ADir);
      TArray.Sort<string>(Subs);
      if Length(Subs) > LSP_PROJECT_SEARCH_DIRS then SetLength(Subs, LSP_PROJECT_SEARCH_DIRS);
      for var D: string in Subs do
        if not IsProjectSearchSkipped(ExtractFileName(D)) then
          Sb.Append('|').Append(FormatDateTime(LSP_DIR_STAMP_FMT, TDirectory.GetLastWriteTime(D)));
      Result:= Sb.ToString;
    finally
      Sb.Free;
    end;
  except
    on E: Exception do Result:= ''; // an unreadable folder keeps its last listing
  end;
end;

{ 148 LS: the NearStamp of every folder FindListingProject climbs for APath, in its order
  and with its stops (LSP_PROJECT_SEARCH_LEVELS, the repository root, the drive root). }
function ProjectSearchStamp(const APath: string): string;
begin
  Result:= '';
  var Dir: string:= ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(APath)));
  for var Level:= 0 to LSP_PROJECT_SEARCH_LEVELS do
  begin
    if (Dir = '') or not TDirectory.Exists(Dir) then Exit;
    Result:= Result + '/' + NearStamp(Dir);
    if IsRepositoryRoot(Dir) then Exit;
    var Parent: string:= ParentDirOrEmpty(Dir);
    if Parent = '' then Exit;
    Dir:= Parent;
  end;
end;

function TLSPServer.NearProjects(const ADir: string): TArray<string>;
var
  Key: string;
begin
  Key:= LowerCase(ADir);
  var Stamp: string:= NearStamp(ADir); { 148 LS: was session-long; a changed folder is re-listed }
  var Seen: string;
  if FNearProjects.TryGetValue(Key, Result) and FNearStamps.TryGetValue(Key, Seen) and (Seen = Stamp) then Exit;
  Result:= ProjectFilesIn(ADir);
  try
    var Subs: TArray<string>:= TDirectory.GetDirectories(ADir);
    TArray.Sort<string>(Subs);
    if Length(Subs) > LSP_PROJECT_SEARCH_DIRS then SetLength(Subs, LSP_PROJECT_SEARCH_DIRS);
    for var D: string in Subs do
      if not IsProjectSearchSkipped(ExtractFileName(D)) then Result:= Result + ProjectFilesIn(D);
  except
    on E: Exception do Writeln(ErrOutput, 'drag-lint LSP: project search skipped ', ADir, ': ', E.Message);
  end;
  FNearProjects.AddOrSetValue(Key, Result);
  FNearStamps.AddOrSetValue(Key, Stamp);
end;

{ Does the project file LIST this exact unit path? A .dproj's DCCReference, a .dpr's
  `in '...'`, each resolved from the project's own folder -- so a relocated checkout
  still matches, and a same-named unit elsewhere never does. Memoised per project +
  stamp: the files of one folder share one read. }
function TLSPServer.ProjectListsUnit(const AProject, AUnitLower: string): Boolean;
var
  Key  : string;
  Units: TDictionary<string, Byte>;
begin
  Result:= False;
  try
    Key:= LowerCase(AProject) + '|' + DprojStamp(AProject);
    if not FProjectUnits.TryGetValue(Key, Units) then
    begin
      var Text: string:= TSourceFile.ReadAllText(AProject); { before the Add: a failed read must not leave an empty list }
      Units:= TDictionary<string, Byte>.Create;
      FProjectUnits.Add(Key, Units);
      var Pattern: string:= if SameText(ExtractFileExt(AProject), '.dproj') then '<DCCReference\s+Include="([^"]+)"'
        else '\bin\s+''([^'']+)''';
      for var M: TMatch in TRegEx.Matches(Text, Pattern, [roIgnoreCase]) do
        Units.AddOrSetValue(LowerCase(ExpandFileName(TPath.Combine(ExtractFilePath(AProject), M.Groups[1].Value))), 1);
    end;
    Result:= Units.ContainsKey(AUnitLower);
  except
    on E: Exception do Writeln(ErrOutput, 'drag-lint LSP: cannot read project ', AProject, ': ', E.Message);
  end;
end;

{ 1.44 lspctx: the project of a unit no index holds -- a worktree, a copy, a unit not
  indexed yet, an index mid-rebuild. Climbs from the unit's folder to the repository
  root (at most LSP_PROJECT_SEARCH_LEVELS without one), looking at each level in the
  folder and its immediate sub-folders, because a project is often a SIBLING of the
  unit's folder (src\cli\drag-lint.dproj, src\report\X.pas), not an ancestor. The
  nearest level with a project LISTING the unit wins, then path order; AOthers names
  the rest. Only ever a project that lists this exact path: never a guess. }
function TLSPServer.FindListingProject(const APath: string; out AOthers: string): string;
begin
  Result := '';
  AOthers:= '';
  var Full: string:= ExpandFileName(APath);
  var UnitLower: string:= LowerCase(Full);
  var Dir: string:= ExcludeTrailingPathDelimiter(ExtractFilePath(Full));
  for var Level:= 0 to LSP_PROJECT_SEARCH_LEVELS do
  begin
    if (Dir = '') or not TDirectory.Exists(Dir) then Exit;
    for var P: string in NearProjects(Dir) do
      if ProjectListsUnit(P, UnitLower) then
        if Result = '' then Result:= P
        else AOthers:= if AOthers = '' then ExtractFileName(P) else AOthers + ', ' + ExtractFileName(P);
    if (Result <> '') or IsRepositoryRoot(Dir) then Exit;
    var Parent: string:= ParentDirOrEmpty(Dir);
    if Parent = '' then Exit;
    Dir:= Parent;
  end;
end;

{ The startup project stores holding APath other than AProject's own, by DB file name,
  or ''. Already-open stores, one indexed lookup each, once per file (FCtxCache). }
function TLSPServer.OtherOwningStores(const APath, AProject: string): string;
begin
  Result:= '';
  var Own: string:= ChangeFileExt(ExtractFileName(AProject), '.sqlite');
  for var I:= 0 to High(FStores) do
    if (I <= High(FStorePaths)) and not IsLibraryPath(FStorePaths[I])
       and not SameText(ExtractFileName(FStorePaths[I]), Own) and (FStores[I].FindFileIdByPath(APath) > 0) then
      Result:= if Result = '' then ExtractFileName(FStorePaths[I]) else Result + ', ' + ExtractFileName(FStorePaths[I]);
end;

{ The platform of the startup library store holding APath, or '': a library unit's
  platform is known even though it has no project. }
function TLSPServer.StartupLibraryPlatformOf(const APath: string): string;
const
  LIBRARY_PREFIX = 'library-';
begin
  Result:= '';
  for var I:= 0 to High(FStores) do
    if (I <= High(FStorePaths)) and IsLibraryPath(FStorePaths[I]) and (FStores[I].FindFileIdByPath(APath) > 0) then
      Exit(Copy(ChangeFileExt(ExtractFileName(FStorePaths[I]), ''), Length(LIBRARY_PREFIX) + 1, MaxInt));
end;

function TLSPServer.ComputeFileContext(const APath: string): TLspFileContext;
var
  Ctx    : TProjectContext;
  HaveCtx: Boolean;
  P, C   : string;
  PlatSrc: string;
  LspDefs: TArray<string>;
  LspNum : TArray<TPair<string, Integer>>;
  LspSw  : TArray<TPair<string, Boolean>>;
begin
  Result       := Default(TLspFileContext);
  Result.Source:= lcsPlaceholder;
  Ctx          := Default(TProjectContext);
  HaveCtx      := False;
  P:= '';
  C:= '';
  { Project: startup > client/IDE > owning .dproj > .dlcontext.json (only when no
    .dproj owns the file; a stale one falls back to the .dproj it names). }
  if FStartProject <> '' then
  begin
    Result.Project:= ExpandFileName(FStartProject);
    Result.Source := lcsStartup;
  end
  else if FClientProject <> '' then
  begin
    Result.Project:= FClientProject;
    Result.Source := lcsClient;
    HaveCtx:= FHaveClientCtx;
    if HaveCtx then Ctx:= FClientCtx;
  end
  else
  begin
    Result.Project:= TProjectProfileCache.BuildForFile(APath).Dproj;
    if Result.Project <> '' then Result.Source:= lcsDproj
    else if FindProjectContextForUnit(APath, Ctx) then
    begin
      if Ctx.Stale then
      begin
        Result.StaleContextFile:= ContextFileFor(Ctx.SourceFile);
        Result.Project:= Ctx.SourceFile;
        Result.Source := lcsDproj;
      end
      else
      begin
        HaveCtx       := True;
        Result.Source := lcsContextFile;
        Result.Project:= if Ctx.Project <> '' then Ctx.Project else Ctx.SourceFile;
      end;
    end;
    { 1.44 lspctx: no index holds the path and no context file names a project: the
      project file that LISTS it. }
    if Result.Project = '' then
    begin
      Result.Project:= FindListingProject(APath, Result.AlsoHeldBy);
      if Result.Project <> '' then Result.Source:= lcsDproj;
    end
    else if (Result.Source = lcsDproj) and (Result.StaleContextFile = '') then
      Result.AlsoHeldBy:= OtherOwningStores(APath, Result.Project);
  end;
  { 1.44 lspctx: a project known as a bare .dpr / .dpk (a manifest section names one
    that way) still has a platform: the .dproj of its name > its own .dlcontext.json >
    a .dproj that lists the unit, which then IS the project. }
  PlatSrc:= Result.Project;
  if (Result.Source = lcsDproj) and (Result.Project <> '') and not SameText(ExtractFileExt(Result.Project), '.dproj') then
  begin
    if TFile.Exists(ChangeFileExt(Result.Project, '.dproj')) then PlatSrc:= ChangeFileExt(Result.Project, '.dproj')
    else if FindProjectContextForUnit(Result.Project, Ctx) and not Ctx.Stale
      and SameText(if Ctx.Project <> '' then Ctx.Project else Ctx.SourceFile, Result.Project) then HaveCtx:= True
    else
    begin
      var Others: string;
      var Listing: string:= FindListingProject(APath, Others);
      if SameText(ExtractFileExt(Listing), '.dproj') then
      begin
        Result.Project:= Listing;
        PlatSrc       := Listing;
      end;
    end;
  end;
  if SameText(ExtractFileExt(PlatSrc), '.dproj') and not ReadDprojActiveSelection(PlatSrc, P, C) then
  begin
    P:= '';
    C:= '';
  end;
  if (P = '') and SameText(ExtractFileExt(PlatSrc), '.dproj') and not ReadDelphiLspDefines(PlatSrc, P, LspDefs, LspNum, LspSw) then P:= '';
  if (P = '') and SameText(ExtractFileExt(PlatSrc), '.dproj') then P:= MarkerlessDprojPlatform; { 149 LX: = EffectiveIndexPlatform order (manifest default, else a3 Win32) }
  if (P = '') and (Result.Project = '') then P:= StartupLibraryPlatformOf(APath);

  { Platform: startup > client > context file > the project's active platform > (a .dproj with
    none) the manifest default, else Win32 -- EffectiveIndexPlatform's order > central defaults >
    placeholder. }
  if FStartPlatform <> '' then Result.Platform:= FStartPlatform
  else if FClientPlatform <> '' then Result.Platform:= FClientPlatform
  else if HaveCtx and (Ctx.PlatformName <> '') then Result.Platform:= Ctx.PlatformName
  else Result.Platform:= P;
  if Result.Platform = '' then
  begin
    Result.PlatformDefaulted:= True;
    Result.Platform:= if Defaults.PlatformName <> '' then Defaults.PlatformName else LSP_PLACEHOLDER_PLATFORM;
    if (Result.Project = '') and (Defaults.PlatformName <> '') then Result.Source:= lcsDefaults;
  end;

  if FClientConfig <> '' then Result.Config:= FClientConfig
  else if HaveCtx and (Ctx.Config <> '') then Result.Config:= Ctx.Config
  else if C <> '' then Result.Config:= C
  else Result.Config:= Defaults.Config;

  { Target compiler (the context value of ResolveTargetCompiler): client > context file > central defaults. }
  Result.TargetCompiler:= if FClientTarget <> '' then FClientTarget
    else if HaveCtx and (Ctx.TargetCompiler <> '') then Ctx.TargetCompiler else Defaults.TargetCompiler;
  if HaveCtx then
  begin
    Result.ProjectDbOverride:= Ctx.ProjectDb;
    Result.LibraryDbOverride:= Ctx.LibraryDb;
  end;
end;

class function TLSPServer.IsLibraryPath(const APath: string): Boolean;
begin
  { The convention the caller-scoping rule in HandleHoverBundle has always used. }
  Result:= LowerCase(ExtractFileName(APath)).StartsWith('library-');
end;

function TLSPServer.OwningStartupProjectDb(const APath: string): string;
begin
  Result:= '';
  if APath = '' then Exit;
  for var I:= 0 to High(FStores) do
    if (I <= High(FStorePaths)) and not IsLibraryPath(FStorePaths[I]) and (FStores[I].FindFileIdByPath(APath) > 0) then
      Exit(FStorePaths[I]);
end;

function TLSPServer.StartupLibraryFor(const APlatform: string): string;
begin
  Result:= '';
  for var P: string in FStorePaths do
    { COND-LIBVER: the compiler-labelled name (library-Win32-D13) and the legacy one (library-Win32). }
    if SameText(ChangeFileExt(ExtractFileName(P), ''), 'library-' + APlatform)
       or SameText(ChangeFileExt(ExtractFileName(P), ''), 'library-' + APlatform + '-D13') then Exit(P);
end;

function TLSPServer.DbSetFor(const APath: string; const ACtx: TLspFileContext): TLspDbSet;
var
  UseResolver: Boolean;
  Resolved   : TLspDbSet;
  Key        : string;
begin
  Result     := Default(TLspDbSet);
  Resolved   := Default(TLspDbSet);
  UseResolver:= Assigned(FDbResolver) and not FExplicitDbs;
  if UseResolver then
  begin
    Key:= LowerCase(ACtx.Project + '|' + ACtx.Platform);
    if not FResolved.TryGetValue(Key, Resolved) then
    begin
      try
        Resolved:= FDbResolver(ACtx.Project, ACtx.Platform);
      except
        on E: Exception do
        begin
          Writeln(ErrOutput, 'drag-lint LSP: context DB resolve failed for ', ACtx.Project, ' / ', ACtx.Platform, ': ', E.Message);
          Resolved:= Default(TLspDbSet);
        end;
      end;
      FResolved.Add(Key, Resolved);
    end;
  end;

  { Project DB: the context file's override > the resolved owner of the project >
    the startup store that owns the file. Never another project's store. }
  if ACtx.ProjectDbOverride <> '' then Result.ProjectDb:= ACtx.ProjectDbOverride
  else if UseResolver and (ACtx.Project <> '') then Result.ProjectDb:= Resolved.ProjectDb;
  if (Result.ProjectDb = '') or not TFile.Exists(Result.ProjectDb) then Result.ProjectDb:= OwningStartupProjectDb(APath);

  { Library DB for the context's platform: an explicit --db library-<platform> >
    the context file's libraryDb > central libraries.<platform>.libraryDb >
    resolve-dbs. None -> '' and the caller refuses library answers. }
  if FExplicitDbs or not UseResolver then Result.LibraryDb:= StartupLibraryFor(ACtx.Platform);
  { battery-138: explicit --db flags are the whole universe (see ExplicitDbs) --
    a context file or the central defaults never add a library nobody named. }
  { 1.39 (lsp-libfb): no listed library-<platform> -> fall back to the central defaults'
    library for the ACTIVE platform only (ContextNotice says so). }
  if FExplicitDbs then
  begin
    if Result.LibraryDb = '' then Result.LibraryDb:= DefaultsLibraryDbFor(Defaults, ACtx.Platform);
    if (Result.LibraryDb <> '') and not TFile.Exists(Result.LibraryDb) then Result.LibraryDb:= '';
    Exit;
  end;
  if Result.LibraryDb = '' then Result.LibraryDb:= ACtx.LibraryDbOverride;
  if Result.LibraryDb = '' then Result.LibraryDb:= DefaultsLibraryDbFor(Defaults, ACtx.Platform);
  if (Result.LibraryDb = '') and UseResolver then Result.LibraryDb:= Resolved.LibraryDb;
  if (Result.LibraryDb <> '') and not TFile.Exists(Result.LibraryDb) then Result.LibraryDb:= '';
  { 152b DBS (O4): the manifest's further library sections ride along only when the
    library in use IS the manifest's first one -- a context file's or the defaults'
    library is another install, and its siblings are not these. }
  if UseResolver and (Result.LibraryDb <> '') and SameText(Result.LibraryDb, Resolved.LibraryDb) then
    for var X: string in Resolved.ExtraLibraryDbs do
      if TFile.Exists(X) and not SameText(X, Result.LibraryDb) then Result.ExtraLibraryDbs:= Result.ExtraLibraryDbs + [X];
end;

function TLSPServer.StoreSet(const ADbs: TLspDbSet): TArray<ISymbolStore>;
var
  E: TStoreSet;
  S: ISymbolStore;
begin
  E.Key:= LowerCase(ADbs.ProjectDb + '|' + ADbs.LibraryDb + '|' + string.Join('|', ADbs.ExtraLibraryDbs));
  for var I:= 0 to FSets.Count - 1 do
    if FSets[I].Key = E.Key then
    begin
      E:= FSets[I];
      if I > 0 then
      begin
        FSets.Delete(I);
        FSets.Insert(0, E);
      end;
      Exit(E.Stores);
    end;
  E.Stores:= nil;
  E.Paths := nil;
  var Wanted: TArray<string>:= [ADbs.ProjectDb, ADbs.LibraryDb];
  Wanted:= Wanted + ADbs.ExtraLibraryDbs;  { 152b DBS (O4): further library sections last }
  for var D: string in Wanted do
  begin
    if (D = '') or ((Length(E.Paths) > 0) and SameText(E.Paths[0], D)) then Continue;
    { Reuse an already open connection: the startup stores, then the cached sets. }
    S:= nil;
    for var I:= 0 to High(FStorePaths) do
      if SameText(FStorePaths[I], D) then S:= FStores[I];
    if S = nil then
      for var Cached: TStoreSet in FSets do
        for var J:= 0 to High(Cached.Paths) do
          if SameText(Cached.Paths[J], D) then S:= Cached.Stores[J];
    if S = nil then S:= OpenReaderStore(D, FLane);
    if S = nil then Continue;
    E.Stores:= E.Stores + [S];
    E.Paths := E.Paths + [D];
  end;
  FSets.Insert(0, E);
  while FSets.Count > LSP_STORE_SET_LRU do FSets.Delete(FSets.Count - 1);
  Result:= E.Stores;
end;

function TLSPServer.StorePathOf(const AStore: ISymbolStore): string;
begin
  Result:= '';
  for var I:= 0 to High(FStores) do
    if (FStores[I] = AStore) and (I <= High(FStorePaths)) then Exit(FStorePaths[I]);
  for var Cached: TStoreSet in FSets do
    for var J:= 0 to High(Cached.Stores) do
      if Cached.Stores[J] = AStore then Exit(Cached.Paths[J]);
end;

function TLSPServer.CallerSearchStores(const APath: string): TArray<ISymbolStore>;
var
  All: TArray<ISymbolStore>;
begin
  All   := StoresForFile(APath);
  Result:= nil;
  for var St: ISymbolStore in All do
    if not IsLibraryPath(StorePathOf(St)) then Result:= Result + [St];
  if Length(Result) = 0 then Result:= All;
end;

function TLSPServer.OpenStoreOf(const ADb: string): ISymbolStore;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(FStorePaths) do
    if SameText(FStorePaths[I], ADb) then Exit(FStores[I]);
  for var Cached: TStoreSet in FSets do
    for var J: Integer:= 0 to High(Cached.Paths) do
      if SameText(Cached.Paths[J], ADb) then Exit(Cached.Stores[J]);
end;

function TLSPServer.ProjectDbIncompleteReason(const AProjectDb: string): string;
begin
  { lf-lsp (docs\superpowers\plans\2026-10-28-library-first-resolve-plan.md 2.5):
    STUB until ENGINE's lf-ready / lf-marker lanes name the marker meta key and
    the readiness API. TEST-ONLY seam: run_lsp_context_reindex_guard names a
    FIXTURE db in DRAGLINT_LSP_TEST_MARK_INCOMPLETE; never set in production. }
  Result:= '';
  if AProjectDb = '' then Exit;
  var Marked: string:= GetEnvironmentVariable('DRAGLINT_LSP_TEST_MARK_INCOMPLETE');
  { The test marker behaves like the real one: a successful writer run clears it. }
  var Done: TReindexRun;
  if (Marked <> '') and SameText(ExpandFileName(Marked), ExpandFileName(AProjectDb)) then
    if FReindex.TryGetValue(LowerCase(AProjectDb), Done) and (Done.State = risDone) then Exit('')
    else Exit('needs re-resolve (test marker)');
  { lf-marker (gaps/lf-marker cb98fe76): schema_meta.library_resolve_state =
    JSON (state: pending|bound, platform, library, reason, ...); missing or
    empty = no marker. Only `pending` is incomplete. Key: Core.Versions.LIBRARY_RESOLVE_STATE_META_KEY. }
  var St: ISymbolStore:= OpenStoreOf(AProjectDb);
  if St = nil then Exit;
  var Raw: string:= '';
  try
    Raw:= St.GetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY);
  except
    on E: Exception do Raw:= ''; { an unreadable marker is no marker; the answers stand }
  end;
  if Trim(Raw) = '' then Exit;
  var V: TJSONValue:= nil;
  try
    V:= TJSONObject.ParseJSONValue(Raw);
    if (V is TJSONObject) and SameText(JsonStrOf(TJSONObject(V), 'state'), 'pending') then
    begin
      Result:= 'is resolved without the ' + JsonStrOf(TJSONObject(V), 'platform') + ' library';
      if JsonStrOf(TJSONObject(V), 'reason') <> '' then Result:= Result + ' (' + JsonStrOf(TJSONObject(V), 'reason') + ')';
    end;
  finally
    V.Free;
  end;
end;

function LastLogLine(const ALog: string): string;
begin
  Result:= '';
  try
    if not TFile.Exists(ALog) then Exit;
    var Lines: TArray<string>:= TFile.ReadAllLines(ALog);
    for var I:= High(Lines) downto 0 do
      if Trim(Lines[I]) <> '' then Exit(Copy(Trim(Lines[I]), 1, LSP_REINDEX_REASON_MAX));
  except
    on E: Exception do Result:= ''; { the exit code alone still names the failure }
  end;
end;

procedure TLSPServer.StartReindex(const ADb, ADproj: string);
var
  Run : TReindexRun;
  Sa  : TSecurityAttributes;
  HLog: THandle;
  HNul: THandle;
  Si  : TStartupInfo;
  Pi  : TProcessInformation;
  Exe : string;
  Cmd : string;
begin
  Run        := Default(TReindexRun);
  Run.Db     := ADb;
  Run.Dproj  := ADproj;
  Run.State  := risFailed;
  Run.LogPath:= TPath.Combine(TPath.GetTempPath,
    Format('drag-lint-lsp-reindex-%d-%d.log', [GetCurrentProcessId, FReindex.Count + 1]));
  FillChar(Sa, SizeOf(Sa), 0);
  Sa.nLength       := SizeOf(Sa);
  Sa.bInheritHandle:= True;
  HLog:= CreateFile(PChar(Run.LogPath), GENERIC_WRITE, FILE_SHARE_READ, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  HNul:= CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  try
    var Gone: string:= LibraryGoneOfDb(ADb);
    if (HLog = INVALID_HANDLE_VALUE) or (HNul = INVALID_HANDLE_VALUE) then
      Run.Reason:= 'cannot create ' + Run.LogPath
    else if Gone <> '' then
      Run.Reason:= Gone
    else
    begin
      FillChar(Si, SizeOf(Si), 0);
      Si.cb         := SizeOf(Si);
      Si.dwFlags    := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
      Si.wShowWindow:= SW_HIDE;
      Si.hStdInput  := HNul;
      Si.hStdOutput := HLog;
      Si.hStdError  := HLog;
      { TEST-ONLY override, like DRAGLINT_FULLRULES_CHILD_EXE: the guard points
        this at a stub so no run ever touches a real project DB. The writer slot
        is the engine's own (busy timeout / two-writers rule), not ours. }
      Exe:= GetEnvironmentVariable('DRAGLINT_LSP_REINDEX_EXE');
      if Exe = '' then Exe:= ParamStr(0);
      { A double quote is never part of a Windows path; dropping it keeps each
        argument inside its own quotes. }
      Cmd:= Format('"%s" index --project "%s" --db "%s"',
        [Exe, StringReplace(ADproj, '"', '', [rfReplaceAll]), StringReplace(ADb, '"', '', [rfReplaceAll])]) + BuildArgsOfDb(ADb);
      { A batch stub runs through cmd /s /c, which keeps the inner quoting. }
      if MatchText(ExtractFileExt(Exe), ['.cmd', '.bat']) then
      begin
        Cmd:= Format('"%s" /s /c "%s"', [GetEnvironmentVariable('ComSpec'), Cmd]);
        Exe:= GetEnvironmentVariable('ComSpec');
      end;
      UniqueString(Cmd);
      if CreateProcessOwnHandles(PChar(Exe), PChar(Cmd), CREATE_NO_WINDOW, Si, Pi) then
      begin
        CloseHandle(Pi.hThread);
        Run.Process:= Pi.hProcess;
        Run.State  := risRunning;
        Writeln(ErrOutput, 'drag-lint LSP: re-index started (log ', Run.LogPath, '): ', Cmd);
      end
      else
        Run.Reason:= 'cannot start ' + Exe + ': ' + SysErrorMessage(GetLastError);
    end;
  finally
    if HLog <> INVALID_HANDLE_VALUE then CloseHandle(HLog);
    if HNul <> INVALID_HANDLE_VALUE then CloseHandle(HNul);
  end;
  var Key: string:= LowerCase(ADb);
  FReindex.AddOrSetValue(Key, Run);
  if Run.State <> risRunning then
  begin
    Writeln(ErrOutput, 'drag-lint LSP: re-index NOT started for ', ADb, ': ', Run.Reason);
    ShareReindexRun(Run);
    Exit;
  end;
  ShareReindexRun(Run);
  var H: THandle:= Run.Process;
  var Watcher: TThread:= TThread.CreateAnonymousThread(
    procedure
    var
      Handles: array[0..1] of THandle;
    begin
      try
        Handles[0]:= H;
        Handles[1]:= FStopEvent.Handle;
        if WaitForMultipleObjects(Length(Handles), @Handles[0], False, INFINITE) <> WAIT_OBJECT_0 then Exit;
        FWorkLock.Enter;
        try
          ReindexFinished(Key);
        finally
          FWorkLock.Leave;
        end;
      except
        { a TThread swallows what escapes Execute: say it, or the reindex result is lost unseen }
        on E: Exception do Writeln(ErrOutput, 'drag-lint LSP: reindex watcher stopped: ', E.ClassName, ': ', E.Message);
      end;
    end);
  Watcher.FreeOnTerminate:= False;
  FReindexThreads.Add(Watcher);
  Watcher.Start;
end;

procedure TLSPServer.ReopenDb(const ADb: string);
begin
  { The declared-type session cache is keyed by store INSTANCE; the reopened
    store may reuse a freed address over changed rows. }
  ClearPropertyDeclaredTypeCache;
  FImplCounters.Clear; { they hold the stores }
  FNotes.Clear;
  { 151 CF: the Raises: line's open index is re-opened on next use, like the stores. }
  if SameText(FExcIndexPath, ADb) then
  begin
    FreeAndNil(FExcIndex);
    FExcIndexPath:= '';
  end;
  { Re-open that DB: drop every cached set holding it (reopened lazily) and
    swap a startup store in place. }
  for var I:= FSets.Count - 1 downto 0 do
    for var P: string in FSets[I].Paths do
      if SameText(P, ADb) then
      begin
        FSets.Delete(I);
        Break;
      end;
  for var I:= 0 to High(FStorePaths) do
    if SameText(FStorePaths[I], ADb) then
    begin
      var S: ISymbolStore:= OpenReaderStore(ADb, FLane);
      if S <> nil then FStores[I]:= S;
    end;
  if Length(FStores) > 0 then FStore:= FStores[0];
  FCtxCache.Clear;
end;

procedure TLSPServer.ShareReindexRun(const ARun: TReindexRun);
var
  Shared: TReindexRun;
begin
  if not Assigned(FOnReindex) then Exit;
  Shared:= ARun;
  Shared.Process:= 0; { the handle stays with the server that waits for it }
  FOnReindex(
    procedure(AServer: TLSPServer)
    begin
      AServer.TakeReindexRun(Shared);
    end);
end;

procedure TLSPServer.TakeReindexRun(const ARun: TReindexRun);
begin
  FReindex.AddOrSetValue(LowerCase(ARun.Db), ARun);
  if ARun.State = risRunning then FCtxCache.Clear else ReopenDb(ARun.Db);
end;

procedure TLSPServer.ReindexFinished(const AKey: string);
var
  Run : TReindexRun;
  Code: DWORD;
begin
  if not FReindex.TryGetValue(AKey, Run) or (Run.Process = 0) then Exit;
  try
    Code:= 1;
    GetExitCodeProcess(Run.Process, Code);
    CloseHandle(Run.Process);
    Run.Process:= 0;
    if Code = 0 then
    begin
      Run.State:= risDone;
      try
        TFile.Delete(Run.LogPath);
      except
        on E: Exception do Run.LogPath:= ''; { a leftover log is harmless }
      end;
    end
    else
    begin
      Run.State := risFailed;
      Run.Reason:= Format('exit %d: %s; log %s', [Code, LastLogLine(Run.LogPath), Run.LogPath]);
    end;
    FReindex.AddOrSetValue(AKey, Run);
    Writeln(ErrOutput, 'drag-lint LSP: re-index of ', Run.Db, ' finished, exit ', Code);
    var Hold: IInterface:= TSharedHold.Create;  // dl:ok write-only-local@b05b -- REVIEWED 2026-12-27 R2: scope guard for GSaidStores
    GSaidStores.Clear; { the reopened store states its new stamp }
    Hold:= nil;
    ReopenDb(Run.Db);
    ShareReindexRun(Run);
    { Proxy mode: no open-document map (the IDE's DelphiLSP owns diagnostics); re-announce the announced files so the notice clears. }
    for var ProxyPath: string in FProxyPaths.ToArray do
    begin
      StoresForFile(ProxyPath);
      QueueContextNotification(ProxyPath);
    end;
    { Clear (or state) the notice and republish every open document. }
    for var Doc: TPair<string, string> in FOpenDocs.ToArray do
    begin
      var DocPath: string:= FileFromUri(Doc.Value);
      PublishDiagnostics(Doc.Value, DocPath);
      StoresForFile(DocPath);
      QueueContextNotification(DocPath);
    end;
    FlushPending;
  except
    on E: Exception do Writeln(ErrOutput, 'drag-lint LSP: re-index completion failed: ', E.ClassName, ': ', E.Message);
  end;
end;

function TLSPServer.ContextNotice(const APath: string; const ACtx: TLspFileContext; const ADbs: TLspDbSet;
  AQueue: Boolean): string;
var
  Acc: string;

  { AOnceFor: what the warning is about when that is not the file itself. }
  procedure Add(const AReason, AText: string; const AOnceFor: string = '');
  begin
    FNoticeWarns:= True;
    Acc:= if Acc = '' then AText else Acc + ' ' + AText;
    if not AQueue then Exit;
    var Key: string:= LowerCase(if AOnceFor = '' then APath else AOnceFor) + '|' + AReason;
    if FNoticed.ContainsKey(Key) then Exit;
    FNoticed.Add(Key, 1);
    var Params: TJSONObject:= TJSONObject.Create;
    Params.AddPair('type'   , TJSONNumber.Create(LSP_MSG_TYPE_WARNING));
    Params.AddPair('message', AText);
    QueueNotification('window/showMessage', Params);
  end;

  { 1.44 lspctx: advice, not a fault: info level, once per FOLDER. AInText = False keeps
    it out of the per-file text (status bar, hover footer) for what is normal for a file. }
  procedure AddAdvice(const AReason, AText: string; AInText: Boolean = True);
  begin
    if AInText then Acc:= if Acc = '' then AText else Acc + ' ' + AText;
    if not AQueue then Exit;
    var Key: string:= LowerCase(ExtractFileDir(APath)) + '|' + AReason;
    if FNoticed.ContainsKey(Key) then Exit;
    FNoticed.Add(Key, 1);
    var Params: TJSONObject:= TJSONObject.Create;
    Params.AddPair('type'   , TJSONNumber.Create(LSP_MSG_TYPE_INFO));
    Params.AddPair('message', AText);
    QueueNotification('window/showMessage', Params);
  end;

begin
  Result:= '';
  Acc   := '';
  FNoticeWarns:= False;
  if APath = '' then Exit;
  if ACtx.Project = '' then
    AddAdvice('unknown-project', Format('drag-lint: no project is known for %s -- answering from the %s library only. '
      + 'Pick one with dragLint.selectProject (draglint.setContext outside VS Code) or name it in a .dlcontext.json.',
      [ExtractFileName(APath), ACtx.Platform]));
  if ACtx.PlatformDefaulted then
    AddAdvice('default-platform', Format('drag-lint: no platform is known for %s -- using the default %s. '
      + 'Pick one with dragLint.selectPlatform (draglint.setContext outside VS Code) or name it in a .dlcontext.json.',
      [ExtractFileName(APath), ACtx.Platform]));
  if ACtx.AlsoHeldBy <> '' then
    AddAdvice('several-projects', Format('drag-lint: %s belongs to several projects -- using %s, also in %s. '
      + 'Pick another with dragLint.selectProject.',
      [ExtractFileName(APath), ExtractFileName(ACtx.Project), ACtx.AlsoHeldBy]), False);
  if (ACtx.Project <> '') and (ADbs.ProjectDb = '') and not FExplicitDbs and (ACtx.Source = lcsDproj) then
    AddAdvice('no-project-index', Format('drag-lint: %s has no index here -- answering from the %s library only. '
      + 'Build it with: drag-lint index --project "%s"', [ExtractFileName(ACtx.Project), ACtx.Platform, ACtx.Project]));
  if ACtx.StaleContextFile <> '' then
    Add('stale-context', Format('drag-lint: %s is stale (its .dproj changed) -- reading the .dproj instead.',
      [ExtractFileName(ACtx.StaleContextFile)]));
  { 1.38: an invalid target compiler is named, never guessed; the file is linted at the default. }
  var TargetErr: string;
  TargetGateFor(APath, ACtx, TargetErr);
  if TargetErr <> '' then
    Add('bad-target', Format('drag-lint: %s -- linting %s at the default target %s.',
      [TargetErr, ExtractFileName(APath), CompilerDisplayName(DEFAULT_TARGET_COMPILER)]));
  if FExplicitDbs and (ADbs.LibraryDb <> '') and (StartupLibraryFor(ACtx.Platform) = '') then
    Add('library-fallback', Format('drag-lint: using the %s library from context defaults (%s) -- no library-%s store was listed in dragLint.databases.',
      [ACtx.Platform, ExtractFileName(ADbs.LibraryDb), ACtx.Platform]));
  if ADbs.LibraryDb = '' then
    Add('no-library', Format('drag-lint: no library index for platform %s -- library answers are refused. '
      + 'Index that library, or set libraries.%s.libraryDb in %s.', [ACtx.Platform, ACtx.Platform, ContextDefaultsFile]));
  { 2.6: an index run over one of this file's databases started and did not finish. Said once per interrupted
    run, not once per file. Never re-run from here: whoever stopped it may have wanted the database free. }
  for var RunDb: string in [ADbs.ProjectDb, ADbs.LibraryDb] do
  begin
    var RunStore: ISymbolStore:= OpenStoreOf(RunDb);
    if not Assigned(RunStore) then Continue;
    var RunNote: string:= IndexRunNote(RunDb, RunStore.GetMetaValue(INDEX_RUN_STATE_META_KEY));
    if RunNote <> '' then Add('interrupted-index', 'drag-lint: ' + RunNote, RunNote);
    { an index run of another program can have brought another code page for the files of the project }
    if RunStore.GetMetaValue(SOURCE_PAGES_META_KEY) <> TSourcePages.RuleTextOf(RunDb) then RunStore.PublishSourcePages;
  end;
  { Library-first resolve (lf-lsp) + owner ruling 2026-10-28: a project DB
    marked "needs re-resolve" is re-indexed in the background; meanwhile the
    answers continue, marked incomplete. }
  var Run: TReindexRun;
  if (ADbs.ProjectDb <> '') and FReindex.TryGetValue(LowerCase(ADbs.ProjectDb), Run) then
  begin
    if Run.State = risRunning then
      Add('reindex-running', Format('drag-lint: re-index in progress for %s -- answers may be incomplete.',
        [ExtractFileName(ADbs.ProjectDb)]))
    else if Run.State = risFailed then
      Add('reindex-failed', Format('drag-lint: re-index of %s failed (%s) -- answers may be incomplete; not retried.',
        [ExtractFileName(ADbs.ProjectDb), Run.Reason]))
    else
    begin
      { The run finished but the marker still says pending (e.g. the library
        was not ready): state it, never start another run. }
      var StillPending: string:= ProjectDbIncompleteReason(ADbs.ProjectDb);
      if StillPending <> '' then
        Add('incomplete', Format('drag-lint: %s %s -- answers may be incomplete.', [ExtractFileName(ADbs.ProjectDb), StillPending]));
    end;
  end
  else if ADbs.ProjectDb <> '' then
  begin
    var Incomplete: string:= ProjectDbIncompleteReason(ADbs.ProjectDb);
    if Incomplete <> '' then
      if AQueue and FQueueNotices and SameText(ExtractFileExt(ACtx.Project), '.dproj') then
      begin
        StartReindex(ADbs.ProjectDb, ACtx.Project);
        Acc:= ''; { restart the text: the run's state decides the wording now }
        Result:= ContextNotice(APath, ACtx, ADbs, AQueue);
        Exit;
      end
      else Add('incomplete', Format('drag-lint: %s %s -- answers may be incomplete.', [ExtractFileName(ADbs.ProjectDb), Incomplete]));
  end;
  Result:= Acc;
end;

function TLSPServer.TargetGateFor(const APath: string; const ACtx: TLspFileContext; out AError: string): TTargetRuleGate;
var
  V    : Integer;
  Dproj: string;
begin
  Dproj:= if SameText(ExtractFileExt(ACtx.Project), '.dproj') then ACtx.Project else '';
  if not ResolveTargetCompiler(FStartupTargetCompiler, TLspCompletion.LintConfigTargetCompiler(APath), ACtx.TargetCompiler,
           Dproj, V, AError) then
    V:= DEFAULT_TARGET_COMPILER; { refused: notice (ContextNotice) + the default, never a guess }
  if not FQuick then SetActiveTargetCompiler(V); { a lint may be running on the other server's thread }
  { One catalog walk per distinct target: the gate is rebuilt only when the target changes. }
  if FTargetGate.Target <> V then FTargetGate:= TLspCompletion.BuildTargetGate(V);
  Result:= FTargetGate;
end;

procedure TLSPServer.RepublishRetargeted;
var
  Err: string;
begin
  for var Doc in FOpenDocs.ToArray do
  begin
    var Was: Integer;
    if not FPublishedTarget.TryGetValue(Doc.Key, Was) then Continue;
    var Path: string:= FileFromUri(Doc.Value);
    if TargetGateFor(Path, FileContext(Path), Err).Target <> Was then PublishDiagnostics(Doc.Value, Path);
  end;
end;

procedure TLSPServer.QueueNotification(const AMethod: string; AParams: TJSONObject);
begin
  if not FQueueNotices then
  begin
    AParams.Free; { proxy mode: stdout belongs to the relay, nothing may be written }  // dl:ok free-of-parameter@3dde -- v167 LOOPZERO-DL: ownership transfer by contract: in proxy mode the callee owns and drops AParams (stdout belongs to the relay)
    Exit;
  end;
  var Obj: TJSONObject:= TJSONObject.Create;
  Obj.AddPair('jsonrpc', '2.0');
  Obj.AddPair('method' , AMethod);
  Obj.AddPair('params' , AParams);
  FPending.Add(Obj);
end;

procedure TLSPServer.QueueUnreadFiles;
begin
  for var Line: string in EndRequestWatch do
  begin
    var Params: TJSONObject:= TJSONObject.Create;
    Params.AddPair('type'   , TJSONNumber.Create(LSP_MSG_TYPE_WARNING));
    Params.AddPair('message', 'drag-lint: ' + Line);
    QueueNotification('window/showMessage', Params);
  end;
end;

procedure TLSPServer.QueueContextNotification(const APath: string);
begin
  if (APath = '') or not FQueueNotices then Exit;
  var Ctx: TLspFileContext:= FileContext(APath);
  var Dbs: TLspDbSet      := DbSetFor(APath, Ctx);
  var Params: TJSONObject := TJSONObject.Create;
  Params.AddPair('uri'     , FileToUri(APath));
  Params.AddPair('project' , Ctx.Project);
  Params.AddPair('platform', Ctx.Platform);
  Params.AddPair('config'  , Ctx.Config);
  Params.AddPair('source'  , LSP_SOURCE_NAMES[Ctx.Source]);
  var Notice: string:= ContextNotice(APath, Ctx, Dbs, False);
  Params.AddPair('notice'  , Notice);
  { 1.44 lspctx: the status bar paints a warning only for a warning-level reason. }
  if (Notice <> '') and not FNoticeWarns then Params.AddPair('level', 'info');
  QueueNotification(LSP_NOTIFY_CONTEXT, Params);
end;

procedure TLSPServer.EnableProxyNotices(const ASink: TProc<string>);
begin
  FNoticeSink   := ASink;
  FQueueNotices := Assigned(ASink);
end;

procedure TLSPServer.AnnounceProxyOpen(const APath: string);
begin
  if not Assigned(FNoticeSink) or (APath = '') then Exit;
  FWorkLock.Enter;
  try
    if not FProxyPaths.Contains(APath) then FProxyPaths.Add(APath);
    FLastOpenPath:= APath;
    StoresForFile(APath);
    QueueContextNotification(APath);
    FlushPending;
  finally
    FWorkLock.Leave;
  end;
end;

procedure TLSPServer.RunExclusive(const AWork: TProc);
begin
  FWorkLock.Enter;
  try
    AWork();
  finally
    FWorkLock.Leave;
  end;
end;

function TLSPServer.IndexStateFor(const APath: string; out ADbs: TArray<string>): string;
begin
  ADbs:= [];
  var Stores: TArray<ISymbolStore>:= StoresForFile(APath);
  Result:= NotesState(Stores);
  var Written: Boolean:= False;
  for var St: ISymbolStore in Stores do
  begin
    var State: string:= NotesState([St]);
    var Known: string;
    if State <> '' then
    begin
      if FIndexStates.TryGetValue(St.DbPath, Known) and (Known <> State) then Written:= True;
      FIndexStates.AddOrSetValue(St.DbPath, State);
      ADbs:= ADbs + [St.DbPath];
    end;
  end;
  if not Written then Exit;
  var Hold: IInterface:= TSharedHold.Create;  // dl:ok write-only-local@b05b -- REVIEWED 2026-12-27 R2: scope guard: these two are shared by the servers of the process
  ClearDocFactsMemos;
  ClearPropertyDeclaredTypeCache;
  FImplCounters.Clear;
end;

procedure TLSPServer.FlushPending;
begin
  try
    for var Obj: TJSONObject in FPending do
      if Assigned(FNoticeSink) then FNoticeSink(Obj.ToJSON) else SendRawNotification(Obj);
  finally
    FPending.Clear;
  end;
end;

procedure TLSPServer.ApplyClientContext(const AObj: TJSONObject);
var
  Proj, Plat, Conf: string;
begin
  Proj:= JsonStrOf(AObj, 'project');
  Plat:= JsonStrOf(AObj, 'platform');
  Conf:= JsonStrOf(AObj, 'config');
  FHaveClientCtx:= False;
  FClientCtx    := Default(TProjectContext);
  { CLIENT contract: `project` may name a .dlcontext.json; its project /
    platform / config then apply (an explicit platform / config still wins). }
  if Proj.EndsWith(LSP_CONTEXT_FILE_EXT, True) then
  begin
    if TryLoadProjectContext(Proj, FClientCtx) then
    begin
      FHaveClientCtx:= True;
      if FClientCtx.Project <> '' then Proj:= FClientCtx.Project;
    end
    else
      Writeln(ErrOutput, 'drag-lint LSP: client context file not readable, ignored: ', Proj);
  end;
  FClientProject := if Proj <> '' then ExpandFileName(Proj) else '';
  FClientPlatform:= Plat;
  FClientConfig  := Conf;
  FClientTarget  := JsonStrOf(AObj, 'targetCompiler');
  FCtxCache.Clear;
  QueueContextNotification(FLastOpenPath);
  RepublishRetargeted;
end;

procedure TLSPServer.ApplyClientSettingsFile(const AFile: string);
var
  Base, Proj, Plat: string;
  LspDefs: TArray<string>;
  LspNum : TArray<TPair<string, Integer>>;
  LspSw  : TArray<TPair<string, Boolean>>;
begin
  if AFile = '' then Exit;
  Base:= ChangeFileExt(ChangeFileExt(AFile, ''), '');   { App.delphilsp.json -> App }
  Proj:= Base + '.dproj';
  if not TFile.Exists(Proj) then Proj:= Base + '.dpr';
  if not TFile.Exists(Proj) then
  begin
    Writeln(ErrOutput, 'drag-lint LSP: settingsFile names no project beside it, ignored: ', AFile);
    Exit;
  end;
  if not ReadDelphiLspDefines(Base + '.dproj', Plat, LspDefs, LspNum, LspSw) then Plat:= '';
  { 2.9 W5-3: the proxy comes here outside Run, also in a running session (the user changes the project) }
  FWorkLock.Enter;
  try
    FHaveClientCtx := False;
    FClientCtx     := Default(TProjectContext);
    FClientProject := ExpandFileName(Proj);
    FClientPlatform:= Plat;
    FClientConfig  := '';
    FClientTarget  := '';
    FCtxCache.Clear;
    QueueContextNotification(FLastOpenPath);
    RepublishRetargeted;
    { 2.10: in a proxy no request follows that would send the queue, so the client heard of the change with its next document }
    if Assigned(FNoticeSink) then FlushPending;
  finally
    FWorkLock.Leave;
  end;
end;

function TLSPServer.HandleSetContext(const AId: TJSONValue; const AParams: TJSONObject): Boolean;
var
  Args: TJSONValue;
  Obj : TJSONObject;
begin
  Result:= JsonStrOf(AParams, 'command') = LSP_CMD_SET_CONTEXT;
  if not Result then Exit;
  Obj := nil;
  Args:= AParams.GetValue('arguments');
  if (Args is TJSONArray) and (TJSONArray(Args).Count > 0) and (TJSONArray(Args).Items[0] is TJSONObject) then
    Obj:= TJSONObject(TJSONArray(Args).Items[0]);
  if Obj = nil then
  begin
    if AId <> nil then
      SendError(AId, LSP_ERR_INVALID_PARAMS, LSP_CMD_SET_CONTEXT + ' expects arguments [{project, platform, config}]');
    Exit;
  end;
  ApplyClientContext(Obj);
  if AId <> nil then SendResult(AId, nil);
end;

procedure TLSPServer.HandleDidChangeConfiguration(const AParams: TJSONObject);
var
  Settings: TJSONValue;
  Section : TJSONValue;
begin
  if AParams = nil then Exit;
  Settings:= AParams.GetValue('settings');
  if (Settings is not TJSONObject) then Exit;
  Section:= TJSONObject(Settings).GetValue(LSP_CONFIG_SECTION);
  if Section is TJSONObject then ApplyUsageSettings(TJSONObject(Section));
  if (Section is TJSONObject) and HasContextKeys(TJSONObject(Section)) then ApplyClientContext(TJSONObject(Section))
  else if JsonStrOf(TJSONObject(Settings), 'settingsFile') <> '' then
    ApplyClientSettingsFile(FileFromUri(JsonStrOf(TJSONObject(Settings), 'settingsFile')));
end;

function TLSPServer.ContextFooter(const APath: string): string;
var
  Ctx: TLspFileContext;
begin
  Ctx   := FileContext(APath);
  Result:= 'context: ' + (if Ctx.Project = '' then 'none' else ExtractFileName(Ctx.Project)) + ' -- ' + Ctx.Platform
    + (if Ctx.PlatformDefaulted then ' [default]' else '');
  var Dbs   : TLspDbSet:= DbSetFor(APath, Ctx);
  var Notice: string   := ContextNotice(APath, Ctx, Dbs, False);
  if Notice <> '' then Result:= Result + #10#10 + Notice;
  { LSP-UNOWNED (owner ruling D2, 2026-11-03): a file no index of its context owns still
    answers from the stores (hover, definition); the footer says whose answer it is. }
  var Owned: Boolean:= False;
  for var St: ISymbolStore in StoreSet(Dbs) + FStores do
    if St.FindFileIdByPath(APath) > 0 then Owned:= True;
  if (not Owned) and (APath <> '') then
    Result:= Result + #10#10 + Format('(from %s; file not in this project)', [(if Dbs.ProjectDb <> '' then ExtractFileName(Dbs.ProjectDb) else if Dbs.LibraryDb <> '' then ExtractFileName(Dbs.LibraryDb) else 'the open index')]);
end;

function TLSPServer.StoresForFile(const APath: string): TArray<ISymbolStore>;
var
  Stamp: TDateTime;
  Ctx  : TLspFileContext;
  Dbs  : TLspDbSet;
begin
  Result:= FStores;
  if APath = '' then Exit;
  { LSP-1 CORE: the file's context set -- its project's DB + its platform's
    library -- replaces the startup list; another project's store never answers. }
  Ctx:= FileContext(APath);
  Dbs:= DbSetFor(APath, Ctx);
  ContextNotice(APath, Ctx, Dbs, True);
  Result:= StoreSet(Dbs);
  { The overwhelmingly common case: a file the project index owns. Nothing
    below runs. }
  for var St: ISymbolStore in Result do
    if St.FindFileIdByPath(APath) > 0 then Exit;
  if not TFile.Exists(APath) then Exit;

  { Kept in step with TDelphi13Parser.FileExtensions, which is the authority.
    Duplicated rather than read from a parser instance because constructing one
    just to ask would be work on every unowned hover, including the ones that
    then decline to index. }
  var Ext: string:= LowerCase(ExtractFileExt(APath));
  if (Ext <> '.pas') and (Ext <> '.dpr') and (Ext <> '.dpk') and (Ext <> '.inc') then Exit;

  try
    Stamp:= TFile.GetLastWriteTime(APath);
  except  // dl:ok try-except-swallowed@8f3b, bare-except@8f3b -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
    Exit;
  end;

  { Cache hit: same file, same last-write time. Repeated hovers in one unit --
    which is what hovering actually looks like -- cost a single parse. }
  if ((FEphemStore = nil) or (not SameText(FEphemFile, APath)) or (FEphemStamp <> Stamp)) and (not BuildEphemeralStore(APath, Stamp)) then Exit;  // dl:ok float-equality-comparison@8fd4 -- v167 LOOPZERO-DL: file-stamp identity: the same FileAge value is compared with itself, no arithmetic in between (marker re-added: the collapsible-if autofix dropped it)

  { PREPENDED, not substituted. TTypeAtResolver.Resolve picks as its Primary the
    first store that owns the file, so this makes the anchor exist; the context
    set still answers, just behind it. }
  Result:= TArray<ISymbolStore>.Create(FEphemStore) + Result;
end; // function


function TLSPServer.ComputeHover(const AParams: TJSONObject; out AOut: THoverComputation): Boolean;
var
  Path: string ;
  Line: Integer;
  Col : Integer;
begin
  Result:= False;
  AOut  := Default(THoverComputation);
  if (Length(FStores) = 0) or not PositionParams(AParams, Path, Line, Col) then Exit;
  Result:= ComputeHoverAt(Path, Line, Col, AOut);
end; // function

function TLSPServer.OpenStores: TArray<ISymbolStore>;
begin
  Result:= Copy(FStores);
end;

class function TLSPServer.SelectSymbolAt(const AStores: TArray<ISymbolStore>; const APath, AIdent: string; ALine0, ACol0: Integer; out ASel: TSymbolSelection): Boolean;
{ S0: moved out of ComputeHover unchanged, so hover and ResolveSymbolAt share
  ONE rule for which symbol a position means. Only the names changed:
  Stores/Path/Ident/Line/Col are now parameters, and the state the renderer
  needs comes back in ASel instead of locals. }
var
  Symbols: TArray<TSymbol>;
  Stores : TArray<ISymbolStore>;
  Path   : string ;
  Ident  : string ;
  Line   : Integer;
  Col    : Integer;
begin
  Result:= False;
  ASel  := Default(TSymbolSelection);
  Stores:= AStores;
  Path  := APath  ;
  Ident := AIdent ;
  Line  := ALine0 ;
  Col   := ACol0  ;
  { v0.40.3: hover returns the FIRST hit across stores in declared order
    (project DB before library DB, per CLI arg ordering). For multi-hit
    cases the user can use Find Usages to see all stores' results. }
  Symbols:= nil;
  var HitStore: ISymbolStore:= nil;
  for var Item in Stores do
  begin
    Symbols:= Item.FindSymbolsByExactName(Ident);
    if Length(Symbols) > 0 then
    begin
      HitStore:= Item;
      Break;
    end;
  end;
  if (Length(Symbols) = 0) or (HitStore = nil) then
    Exit;
  // Overload disambiguation: FindSymbolsByExactName returns ALL same-named
  // symbols; pick the one whose declaration line or implementation span (in
  // THIS file) contains the cursor, so hovering the 2nd overload shows the 2nd
  // -- not always [0].
  var Chosen: Integer:= 0;
  var FoundDeclImpl: Boolean:= False;
  var CurLine1: Integer:= Line + 1;
  { C2.5: the cursor is on a FORWARD DECLARATION (`TFoo = class;`). The store
    already folded that row into the real declaration and stamped ForwardLine,
    so no candidate's own StartLine matches the cursor -- match ForwardLine
    instead, and remember to say so in the popup (OnForwardStub). Checked for
    ANY candidate count: a folded pair is ONE row, which the `> 1` guard below
    would skip. }
  var OnForwardStub: Boolean:= False;
  for var si:= 0 to High(Symbols) do
    if (Symbols[si].ForwardLine = CurLine1)
      and SameText(HitStore.GetFilePath(Symbols[si].FileId), Path) then
    begin
      Chosen:= si;
      FoundDeclImpl:= True;
      OnForwardStub:= True;
      Break;
    end;
  if (not FoundDeclImpl) and (Length(Symbols) > 1) then
  begin
    for var si:= 0 to High(Symbols) do
      if SameText(HitStore.GetFilePath(Symbols[si].FileId), Path)
        and ((Symbols[si].StartLine = CurLine1)
             or ((Symbols[si].ImplStartLine > 0) and (CurLine1 >= Symbols[si].ImplStartLine) and (CurLine1 <= Symbols[si].ImplEndLine))) then
      begin
        Chosen:= si;
        FoundDeclImpl:= True;
        Break;
      end;
  end;
  var Sel: TSymbol:= Symbols[Chosen];
  ASel.Narrowed:= FoundDeclImpl;

  { v(hover call-site fix): the loop above only matches when the cursor sits ON a
    candidate's own DECLARATION or IMPLEMENTATION. At a CALL SITE like
    `TGroup.Create(...)` nothing matches, so Sel stayed Symbols[0] = an ARBITRARY
    same-named symbol -- and because FindSymbolsByExactName stops at the FIRST
    store holding the name, that can be a library hit that merely sorts first
    alphabetically (e.g. Abccompf.*.Create). Resolve the symbol ACTUALLY
    referenced at the cursor: anchor to the store that OWNS the hovered file, and
    follow the qualifier (`TGroup.` -> the Create member of TGroup) via
    TTypeAtResolver. Only override when it lands on the SAME identifier we hovered
    (not the owner-type fallback it returns for inherited members), so
    `TGroup.Create` shows TGroup.Create instead of some unrelated Create. Refresh
    HitStore/Symbols to the home store so the no-doc branch below stays consistent. }
  { The multi-store resolver anchors to the store owning the hovered file
    internally and resolves cross-DB (a generic/inherited member can live in a
    library index). The guard is only `not FoundDeclImpl` -- even a SINGLE
    same-named symbol may be the wrong one (an unrelated project `Count` vs the
    real TList<T>.Count), so let the resolver override whenever the cursor is not
    on a decl/impl. Override only when it lands on the SAME identifier hovered;
    on the owner-type floor (member not found on the type or any base) render an
    honest note instead of the arbitrary Symbols[0]. }
  if not FoundDeclImpl then
  begin
    var TAR:= TTypeAtResolver.Resolve(Stores, Path, Line + 1, Col + 1);
    ASel.HasTypeAt:= True;  { 151 CF: ComputeHoverAt's undocumented branch reuses it }
    ASel.TypeAt   := TAR ;
    if TAR.HasResolved and (TAR.Resolved.Id > 0) and SameText(TAR.Resolved.Name, Ident) then
    begin
      Sel:= TAR.Resolved;
      ASel.Narrowed:= True;
      if (TAR.ResolvedStoreIndex >= 0) and (TAR.ResolvedStoreIndex <= High(Stores)) then
      begin
        HitStore:= Stores[TAR.ResolvedStoreIndex];
        Symbols := HitStore.FindSymbolsByExactName(Ident);
      end;
    end
    else if TAR.HasResolved and TAR.OwnerTypeFallback and (TAR.Resolved.Id > 0) then
    begin
      ASel.OwnerFloorType:= TAR.Resolved;
      ASel.HaveOwnerFloor:= True;
    end;
  end;
  ASel.Symbols      := Symbols      ;
  ASel.HitStore     := HitStore     ;
  ASel.Sel          := Sel          ;
  ASel.OnForwardStub:= OnForwardStub;
  Result:= True;
end; // function

class function TLSPServer.SelectDeclaredAt(const AStores: TArray<ISymbolStore>; const AIdent, ADeclFile: string; ADeclLine: Integer; out ASel: TSymbolSelection): Boolean;
begin
  Result:= False;
  ASel  := Default(TSymbolSelection);
  for var St: ISymbolStore in AStores do
  begin
    var FileId: Int64:= St.FindFileIdByPath(ADeclFile);
    if FileId <= 0 then Continue;
    for var Sym: TSymbol in St.FindSymbolsByExactName(AIdent) do
    begin
      if (Sym.FileId <> FileId) or not ((Sym.StartLine = ADeclLine) or (Sym.ImplStartLine = ADeclLine) or (Sym.ForwardLine = ADeclLine)) then Continue;
      { a second row of the same declaration is not a second symbol }
      if Result and (ASel.Sel.StartLine = Sym.StartLine) and SameText(ASel.Sel.QualifiedName, Sym.QualifiedName) and (ASel.Sel.Signature = Sym.Signature) then Continue;
      if Result then Exit(False);
      ASel.Sel          := Sym;
      ASel.OnForwardStub:= Sym.ForwardLine = ADeclLine;
      Result            := True;
    end;
    if not Result then Continue;
    ASel.Symbols  := [ASel.Sel];
    ASel.HitStore := St;
    ASel.Narrowed := True;
    ASel.HasTypeAt:= True;   { TypeAt stays empty: the single candidate needs no filter }
    Exit;
  end;
end;

{ v152 BK-VSHOVER (B51): the check-init 'Init:' / 'Set by:' lines of a variable or field for the
  markdown hover -- the same AttachHoverSetBy the hoverBundle model uses (cached per index file,
  so the bundle's second call is free). Empty for any other symbol. Slow on a first solve: only
  the whole / second-step hover calls it, never the fast step. }
function HoverSetByLines(const AStore: ISymbolStore; const ASym: TSymbol): TArray<string>;
begin
  var Asm_: THoverAssembly:= Default(THoverAssembly);
  AttachHoverSetBy(AStore, ASym, Asm_);
  Result:= Asm_.FactLines;
end;

{ The hover of a name System supplies. Real markdown, but NO indexed symbol behind it -- HasSymbol stays False so a
  bundle built from this never describes symbol id 0. The name and signature are carried separately so a client can
  still render a structured view; see THoverComputation.IsIntrinsic. }
procedure FillIntrinsicHover(const AName: string; var AOut: THoverComputation);
begin
  AOut.IsIntrinsic   := True;
  AOut.IntrinsicName := AName;
  AOut.IntrinsicSig  := IntrinsicSignature(AName);
  AOut.UnindexedQName:= 'System.' + AName;
  AOut.MdValue:= Format(
    '**%s** `intrinsic`'#10#10 + '- `System.%s` - line 1'#10 + '    %s'#10#10 + '_Delphi compiler built-in (System unit)._',
    [AName, AName, if AOut.IntrinsicSig <> '' then AOut.IntrinsicSig else AName]);
end;

function TLSPServer.ComputeHoverAt(const APath: string; ALine, ACol: Integer; out AOut: THoverComputation; const ADeclFile: string; ADeclLine: Integer): Boolean;  // dl:ok cyclomatic-complexity@37c4, cognitive-complexity@0034, method-too-long@84d5 -- SELFLZ29: grown to method-too-long 333, the reason stands v200 SELFLINT: 331 lines, CC 55, cognitive 126; one rendering pass for the hover (symbol choice, declaration link, linked hover); splitting it would scatter shared state
var
  Path    : string         ;
  Ident   : string         ;
  MdValue : string         ;
  Line    : Integer        ;
  Col     : Integer        ;
  Symbols : TArray<TSymbol>;
  Sym     : TSymbol        ;
  Doc     : TParsedDoc     ;
  Sb      : TStringBuilder ;
  Stores  : TArray<ISymbolStore>;  { FStores, or the ephemeral single-unit store prepended -- see StoresForFile }
  OwnerFloorType: TSymbol  ;   // when set, the resolver found the LHS type but not the member -> render an honest inherited-member note
  HaveOwnerFloor: Boolean  ;
  Selection     : TSymbolSelection;
begin
  Result:= False;
  AOut  := Default(THoverComputation);
  var Hold: IInterface:= TSharedHold.Create;  // dl:ok write-only-local@b05b -- REVIEWED 2026-12-27 R2: scope guard: the doc-facts memos have no lock of their own
  { OwnerFloorType / HaveOwnerFloor are assigned together from Selection below,
    which SelectSymbolAt zeroes with Default() first -- so an OwnerFloorType read
    on a path someone adds later can never carry a garbage Id into a store
    lookup. }
  if Length(FStores) = 0 then
    Exit;
  Path:= APath;
  Line:= ALine;
  Col := ACol ;
  Ident:= IdentifierAtPosition(Path, Line, Col);
  if Ident = '' then
    Exit;
  { v0.46: a compiler intrinsic has no real indexed symbol -- show it as a
    built-in with its System-unit signature (like the IDE) instead of falling
    through to a wrong library match. The "- `System.X` - line 1" row keeps the
    clickable shape the popup parses (opens System.pas if on the source path).
    1.71: not when the declaration is known -- TFoo.Length is not the intrinsic. }
  if (ADeclFile = '') and IsCompilerIntrinsic(Ident) then
  begin
    FillIntrinsicHover(Ident, AOut);
    Exit(True);
  end;
  { INBOX-lsp-hover-unindexed-file-resolves-library-symbol: EVERY store lookup
    from here on goes through Stores, not FStores. For a file some index owns
    the two are the same array; for a loose file Stores carries an ephemeral
    index of that one unit in front, which is what stops the loop below --
    first store that has the NAME -- from handing back a library symbol
    belonging to a different program. Built after the intrinsic check, so
    hovering `Length` never triggers a parse. }
  { v152 ASYNC: per-section timing (DRAGLINT_HOVER_TIMING=1) -- the measurement
    that decides which sections a deferred hover answers later. }
  var HT: TStopwatch:= TStopwatch.StartNew;
  Stores:= StoresForFile(Path);
  if not (if ADeclFile <> '' then SelectDeclaredAt(Stores, Ident, ADeclFile, ADeclLine, Selection)
          else SelectSymbolAt(Stores, Path, Ident, Line, Col, Selection)) then
    Exit;
  LapHoverTiming(HT, 'select');
  { 1.71 TYPEATGUESS: the resolver knows the name but no index holds a row for it. Sel is then merely the first symbol
    spelled the same (`TArray.Copy` for the System routine), so it is not shown. }
  if Selection.HasTypeAt and Selection.TypeAt.HasResolved and (Selection.TypeAt.Resolved.Id <= 0) then
  begin
    if Selection.TypeAt.IsIntrinsic then FillIntrinsicHover(Ident, AOut)
    else
    begin
      AOut.UnindexedQName:= Selection.TypeAt.Resolved.QualifiedName;
      AOut.MdValue:= Format('**%s**'#10#10 + '- `%s`'#10 + '    %s: %s', [Ident, AOut.UnindexedQName, Ident, Selection.TypeAt.Resolved.Signature]).TrimRight([' ', ':']);
    end;
    Exit(True);
  end;
  Symbols       := Selection.Symbols       ;
  var HitStore: ISymbolStore:= Selection.HitStore;
  var Sel     : TSymbol     := Selection.Sel     ;
  var OnForwardStub: Boolean:= Selection.OnForwardStub;
  HaveOwnerFloor:= Selection.HaveOwnerFloor;
  OwnerFloorType:= Selection.OwnerFloorType;

  // Live-mine the CHOSEN overload's Result:=/Exit() return cases for the popup,
  // so the hover shows the actual returned values (unifies the popup with the
  // managed doc's 'Returns:' fact line). Empty for a procedure / no body.
  var HovRhs: TArray<string>;
  SetLength(HovRhs, 0);
  if (Sel.ImplStartLine > 0) and (Sel.ImplEndLine >= Sel.ImplStartLine) then
  begin
    var HovPath: string:= HitStore.GetFilePath(Sel.FileId);
    if (HovPath <> '') and TLiveDocuments.Readable(HovPath) then
    begin
      var HovAll: TArray<string>:= TLiveDocuments.ReadLines(HovPath);
      var HLo: Integer:= Sel.ImplStartLine - 1;
      var HHi: Integer:= Sel.ImplEndLine - 1;
      if HLo < 0 then HLo:= 0;
      if HHi > High(HovAll) then HHi:= High(HovAll);
      if HHi >= HLo then
      begin
        var HBody: TArray<string>;
        SetLength(HBody, HHi - HLo + 1);
        for var hk:= HLo to HHi do HBody[hk - HLo]:= HovAll[hk];
        HovRhs:= MineReturnExpressions(HBody, Sel.QualifiedName);
      end;
    end;
  end;
  LapHoverTiming(HT, 'returns');

  // Honest owner-type floor: the resolver found the LHS type but the member is
  // not on it or any base (incl. cross-DB generic bases). Show "Type.Member --
  // inherited member; owner type QName" rather than the arbitrary Symbols[0].
  if HaveOwnerFloor then
    MdValue:= Format('**%s.%s**'#10#10 + '_inherited member; owner type_ `%s`', [OwnerFloorType.Name, Ident, OwnerFloorType.QualifiedName])
  else
  begin
  // v0.16: try to enrich the hover with doc-comment content.
  // GetSymbolDoc returns a zeroed TParsedDoc with HasContent=False when
  // no row exists; in that case fall back to the legacy signature listing.
  Doc:= HoverDoc(HitStore, Sel.Id);
  { 1.69 FPORM-B: an undocumented form handler shows its handler-notes line as the summary. }
  if not Doc.HasContent then
  begin
    var HandlerNote: string:= THandlerNotes.NoteFor(HitStore, Sel);
    if HandlerNote <> '' then
    begin
      Doc.Summary   := HandlerNote;
      Doc.HasContent:= True;
    end;
  end;
  LapHoverTiming(HT, 'doc');
  if Doc.HasContent then
  begin
    // v(ADP2 T9): thread the SAME Phase-2 analysis facts `document` and
    // the CLI's `hover` render into the IDE's hover popup -- via
    // TDocFactsBuilder.Build (the identical facts assembly `document`
    // uses) and TDocRegions.FormatPhase2FactLines (the SHARED formatter
    // every surface calls), so this popup can never show different facts
    // than the managed doc block for the same symbol (the doc/hover
    // consistency lock). LoadDocComplexityMin loads the SAME
    // docs.complexity_min threshold `document` uses. AIncludeSeeAlso/
    // AIncludeSince stay False (no --seealso/--since opt-in here),
    // mirroring a default `document` run.
    var HovFactLines: TArray<string>;
    if FHoverFastOnly then HovFactLines:= [DEFERRED_PLACEHOLDER] { v152 ASYNC: the facts come with the second step }
    else
    begin
      { 1.67 COND-DOC: another build of this unit (a project copy, the library build, a common unit
        under other defines) -- its notes come under its own label below; empty when there is none. }
      var HovNotes: TProjectNotes:= FindProjectBuilds(HitStore, Sel, HoverNoteStores(APath, HitStore));
      var HovFacts: TDocFacts:= TDocFactsBuilder.Build(HitStore, Sel, LoadDocHandlesOptions, False, False, '', OwnBuildExtras(HovNotes, HoverExtraStores(APath, HitStore))); { gap 3: the SAME 'Catches:' knob document writes with; 149 LX: + the file's other project stores; 1.67: of this build only }
      HovFactLines:= TDocRegions.FormatPhase2FactLines(HovFacts, LoadDocComplexityMin);
      { E-USE-EDGES-PHASE2: the property/field 'Used in:' line, same formatter as the doc block. }
      HovFactLines:= TDocRegions.FormatUsedInLines(HovFacts) + HovFactLines;
      { 150 LX2: the callers, first as in the doc block; '' when the /// block already shows them. }
      var HovCalledFrom: string:= FormatHoverCalledFromLine(HovFacts, Doc.RawBlock + Doc.Remarks);
      if HovCalledFrom <> '' then HovFactLines:= [HovCalledFrom] + HovFactLines;
      LapHoverTiming(HT, 'facts');
      var HovExc: TArray<string>:= ExceptionFactLines(HitStore, Sel); { D1: Raises:, after the doc-block facts }
      HovFactLines:= HovFactLines + HovExc;
      LapHoverTiming(HT, 'exceptions');
      HovFactLines:= HovFactLines + HoverSetByLines(HitStore, Sel); { v152 BK-VSHOVER (B51): the writer list, as in the bundle }
      HovFactLines:= HovFactLines + HoverHistoryLines(HitStore, Sel); { 2.9 HISTORY29: as in the bundle }
      LapHoverTiming(HT, 'set-by');
      if HovNotes.Diverges then
      begin
        FillBuildFacts(HovNotes, 1);
        HovFactLines:= LabelledNoteLines(HovNotes, HovFactLines); { 1.67 COND-DOC: divergence line, then every build's notes under its label }
        LapHoverTiming(HT, 'project-notes');
      end;
      { v152 ASYNC: kept for hoverBundle's model (built once per popup). }
      AOut.FactsReady    := True    ;
      AOut.FactsSymId    := Sel.Id  ;
      AOut.Facts         := HovFacts;
      AOut.ExceptionLines:= HovExc  ;
    end;
    MdValue:= DRagLint.Hover.Renderer.RenderHoverMarkdown(Sel, Doc, HovRhs, HovFactLines,
      FormatDeclaredType(DescribeDeclaredType(Sel, HitStore)));
    LapHoverTiming(HT, 'render');
  end
  else
  begin
    Sb:= TStringBuilder.Create;
    try
      { v0.40.8f: try to resolve the actual type at cursor first. If we
        can, narrow the candidate list to symbols on THAT type (else a
        common member like DataBinding lists every class that has one). }
      { 151 CF (LX-5): SelectSymbolAt already asked this exact question when the cursor was
        not on a declaration; resolve again only when it did not. }
      var TAResult: TTypeAtResult:= if Selection.HasTypeAt then Selection.TypeAt
                                    else TTypeAtResolver.Resolve( Stores, Path, Line + 1, Col + 1);

      var Filtered: TArray<TSymbol>;
      SetLength(Filtered, 0);
      var ResolvedQName: string:= '';
      if TAResult.HasResolved then ResolvedQName:= TAResult.Resolved.QualifiedName;

      if ResolvedQName <> '' then
      begin
        { Keep only candidates whose QualifiedName matches the resolved
          symbol exactly, or whose QualifiedName begins with the resolved
          qname plus '.' (member access on a record/interface). }
        for Sym in Symbols do
        begin
          if (Sym.QualifiedName = ResolvedQName) or (Pos(ResolvedQName + '.', Sym.QualifiedName) = 1) then
          begin
            SetLength(Filtered, Length(Filtered) + 1);
            Filtered[High(Filtered)]:= Sym;
          end;
        end;
      end;

      { v0.46: owner-type / unit fallback. When the exact-type filter found
        nothing because the member is INHERITED (resolved to the owner type,
        not the member itself), narrow by the resolved type's UNIT prefix.
        Turns ~50 same-named properties across unrelated types into the few
        in the right library unit (e.g. AButton: TdxBarButton -> only dxBar). }
      if (Length(Filtered) = 0) and (ResolvedQName <> '') then
      begin
        var DotP: Integer:= Pos('.', ResolvedQName);
        if DotP > 1 then
        begin
          var UnitPfx: string:= Copy(ResolvedQName, 1, DotP); { incl. '.' }
          for Sym in Symbols do
            if Pos(UnitPfx, Sym.QualifiedName) = 1 then
            begin
              SetLength(Filtered, Length(Filtered) + 1);
              Filtered[High(Filtered)]:= Sym;
            end;
        end;
      end;

      { Fallback: if filtering yielded nothing (no LHS info, or qname
        mismatch across stores), keep the original list capped at 50 so
        mega-common members like DataBinding don't blow up the popup. }
      if Length(Filtered) = 0 then
      begin
        if Length(Symbols) <= 50 then Filtered:= Symbols
        else
        begin
          SetLength(Filtered, 50);
          for var I:= 0 to 49 do Filtered[I]:= Symbols[I];
        end;
      end;

      { v0.46 hover polish: de-duplicate candidates and prefer the source
        declaration over a generated DFM component (see DedupAndPreferSource),
        so a published field shows once with its real declared type instead of
        a phantom "2 overloads" (field + DFM object, possibly doubled by a
        stale index). The mislabeled "_Resolved type: <qname>_" line is gone --
        the indented declaration line below already shows "name: Type" exactly
        as the IDE does. }
      Filtered:= DedupAndPreferSource(Filtered);

      { Qualify the kind with what constrains USE, so the one-line popup header
        the plugin builds from this ("<kind> <name> - <unit>.pas (<line>)")
        says 'protected field' rather than just 'field'. Requested after a
        protected field was accepted from the completion list and then
        rejected by the compiler with E2362: every other fact about the symbol
        was on screen except the one that mattered.
        Only constraining qualifiers appear -- public/published and read/write
        add nothing and stay silent, so ordinary members read exactly as
        before and the marker keeps its signal. }
      Sb.AppendLine(Format('**%s** `%s`', [Ident, QualifiedKindText(Filtered[0])]));
      Sb.AppendLine('');
      { v0.42: render each candidate (every overload) as a Code-Insight-style
        declaration. Signature now carries the full param list + return type,
        e.g. '(const A: Integer): Boolean'. The "- `qname` - line N" shape is
        preserved exactly so the popup's single-click navigation still parses
        the qname + line; the declaration line is shown indented underneath. }
      if Length(Filtered) > 1 then Sb.AppendLine(Format('_%d overloads:_', [Length(Filtered)]));
      for Sym in Filtered do
      begin
        Sb.AppendLine(Format('- `%s` - line %d', [Sym.QualifiedName, Sym.StartLine]));
        Sb.AppendLine('    ' + DeclLineFor(Sym, HitStore));
        { v0.43: break the signature into an IDE-style Parameters block
          (name + type per line, + Returns). Only for a focused candidate
          set so a 50-hit common member doesn't explode the popup. }
        if Length(Filtered) <= 5 then
        begin
          var ParamBlock: string:= DRagLint.Hover.Renderer.RenderSignatureParamsMarkdown(Sym.Signature);
          if ParamBlock <> '' then
          begin
            Sb.AppendLine(''        );
            Sb.Append    (ParamBlock);
          end;
        end;
      end;
      { Partial-list note: only when the original hit set actually exceeded the
        50-candidate cap (the DataBinding case), NOT when dedup/prefer-source
        shrank the list -- otherwise a field+DFM pair would read "showing 1 of 2". }
      if (Length(Symbols) > 50) and (ResolvedQName = '') then
        Sb.AppendLine(Format(#10'_(showing %d of %d -- use Find Usages for full list)_', [Length(Filtered), Length(Symbols)]));

      { C3: an undocumented symbol still has index facts (Directives:, Complexity:,
        ...). Append the SAME Phase-2 fact lines the doc branch renders, only when
        the popup describes exactly ONE symbol (several overloads would misattribute). }
      LapHoverTiming(HT, 'candidates');
      if Length(Filtered) = 1 then
      begin
        var NdLines: TArray<string>;
        if FHoverFastOnly then NdLines:= [DEFERRED_PLACEHOLDER] { v152 ASYNC: the facts come with the second step }
        else
        begin
          var NdFacts: TDocFacts:= TDocFactsBuilder.Build(HitStore, Filtered[0], LoadDocHandlesOptions, False, False, '', HoverExtraStores(APath, HitStore)); { 149 LX: cross-DB uses }
          NdLines:= TDocRegions.FormatPhase2FactLines(NdFacts, LoadDocComplexityMin);
          NdLines:= TDocRegions.FormatUsedInLines(NdFacts) + NdLines; { E-USE-EDGES-PHASE2 }
          var NdCalledFrom: string:= FormatHoverCalledFromLine(NdFacts, ''); { 150 LX2: no /// block here }
          if NdCalledFrom <> '' then NdLines:= [NdCalledFrom] + NdLines;
          LapHoverTiming(HT, 'facts');
          var NdExc: TArray<string>:= ExceptionFactLines(HitStore, Filtered[0]); { D1: Raises: }
          NdLines:= NdLines + NdExc;
          LapHoverTiming(HT, 'exceptions');
          NdLines:= NdLines + HoverSetByLines(HitStore, Filtered[0]); { v152 BK-VSHOVER (B51): the writer list, as in the bundle }
          NdLines:= NdLines + HoverHistoryLines(HitStore, Filtered[0]);
          LapHoverTiming(HT, 'set-by');
          { v152 ASYNC: kept for hoverBundle's model (built once per popup). }
          AOut.FactsReady    := True          ;
          AOut.FactsSymId    := Filtered[0].Id;
          AOut.Facts         := NdFacts       ;
          AOut.ExceptionLines:= NdExc         ;
        end;
        if Length(NdLines) > 0 then
        begin
          Sb.AppendLine('');
          Sb.AppendLine('**Analysis facts:**');
          for var NdLine in NdLines do Sb.AppendLine('- ' + NdLine);
        end;
      end;
      MdValue:= Sb.ToString;
    finally
      Sb.Free;
    end; // try
  end; // else Doc.HasContent
  end; // else HaveOwnerFloor
  { C2.5: the popup was built for the REAL declaration; say that the cursor is
    on its forward stub and where the real one is. Rendered as the first line so
    the plugin's one-line header shows it. }
  if OnForwardStub then
    MdValue:= Format('_forward declaration -> line %d_'#10#10, [Sel.StartLine]) + MdValue;
  { 1.71 TYPEATGUESS: nothing but the spelling links the cursor to this symbol. Last, so the header line stays first.
    Not with ADeclFile: the declaration link names the symbol, and SelectDeclaredAt leaves TypeAt empty. }
  if (ADeclFile = '') and Selection.HasTypeAt and (Selection.TypeAt.ByNameOnly or not Selection.TypeAt.HasResolved) then
    MdValue:= MdValue.TrimRight + Format(#10#10'_By name only: the index does not say which "%s" this is._', [Ident]);
  AOut.MdValue:= MdValue;
  { On the owner-type floor the markdown deliberately names the OWNER TYPE,
    because the member was not found on it or any base. Report that same type
    as the bundle's subject; reporting Sel there would hand back an arbitrary
    same-named symbol -- the shape that put an FMX type in a VCL project. }
  AOut.Sel:= if HaveOwnerFloor then OwnerFloorType else Sel;
  AOut.Store    := HitStore;
  AOut.Path     := APath   ;
  AOut.HasSymbol:= True    ;
  { v152 ASYNC: facts built for another symbol than the subject are not reused. }
  if AOut.FactsReady and (AOut.FactsSymId <> AOut.Sel.Id) then AOut.FactsReady:= False;
  Result:= True;
end; // function

function TLSPServer.WithContextFooter(const AParams: TJSONObject; const AMd: string): string;
var
  FooterPath: string;
  FooterLine, FooterCol: Integer;
begin
  { LSP-1 CORE: the footer names the context the answer came from (SPEC 3). }
  Result:= AMd;
  if PositionParams(AParams, FooterPath, FooterLine, FooterCol) then
    Result:= Result + #10#10'---'#10#10 + ContextFooter(FooterPath);
end;

procedure TLSPServer.HandleHover(const AId: TJSONValue; const AParams: TJSONObject);
{ A thin envelope over ComputeHover. Every rule about WHICH symbol a position
  means now lives in one place, so `draglint/hoverBundle` cannot describe a
  different symbol than this reply does for the same cursor.

  v152 BK-VSHOVER (B32): the same two-step deferral hoverBundle has (ASYNC), for
  the VS Code client. After draglint/deferHover the first hover at that position
  is the fast markdown with the DEFERRED_PLACEHOLDER line where the facts go; the
  second hover there is the whole markdown, cancellable ($/cancelRequest or an
  announcement elsewhere -> RequestCancelled). Unannounced hovers are whole. }
var
  HoverObj : TJSONObject     ;
  Contents : TJSONObject     ;
  Comp     : THoverComputation;
  Decision : TDeferredHoverDecision;
  RunSerial: Integer         ;
  Computed : Boolean         ;
  KeyPath  : string          ;
  KeyLine  : Integer         ;
  KeyCol   : Integer         ;
begin
  Decision := dhdFull;
  RunSerial:= 0;
  if PositionParams(AParams, KeyPath, KeyLine, KeyCol) then
  begin
    var Key: string:= HoverKey(KeyPath, KeyLine, KeyCol);
    Decision:= DeferredHover.Decide(Key);
    if (Decision = dhdComplete) and (AId <> nil) then RunSerial:= DeferredHover.BeginComplete(AId.ToJSON, Key);
  end;
  try
    FHoverFastOnly:= Decision = dhdFast;
    try
      Computed:= ComputeHover(AParams, Comp);
    finally
      FHoverFastOnly:= False;
    end;
    if not Computed then
    begin
      SendResult(AId, nil); { result: null }
      Exit;
    end;
    { The test switch's slow section stands where the whole answer's slow work
      is; the fast step skips it. Both checks answer RequestCancelled themselves. }
    if (Decision <> dhdFast) and not HoverSlowWork(AId, RunSerial) then Exit;
    if not HoverStillWanted(AId, RunSerial) then Exit;
    Comp.MdValue:= WithContextFooter(AParams, Comp.MdValue);
    HoverObj:= TJSONObject.Create;
    Contents:= TJSONObject.Create;
    Contents.AddPair('kind'    , 'markdown' );
    Contents.AddPair('value'   , Comp.MdValue);
    HoverObj.AddPair('contents', Contents   );
    SendResult(AId, HoverObj);
  finally
    if RunSerial <> 0 then DeferredHover.EndComplete(RunSerial);
  end;
end; // procedure

function TLSPServer.ComputeHoverMarkdown(const APath: string; ALine0, ACol0: Integer): string;
var
  Comp: THoverComputation;
begin
  Result:= if ComputeHoverAt(APath, ALine0, ACol0, Comp) then Comp.MdValue else '';
end;

function TLSPServer.ComputeHoverMarkdownOf(const APath: string; ALine0, ACol0: Integer; const ADeclFile: string; ADeclLine: Integer): string;
var
  Comp: THoverComputation;
begin
  Result:= if (ADeclFile <> '') and ComputeHoverAt(APath, ALine0, ACol0, Comp, ADeclFile, ADeclLine) then Comp.MdValue else '';
end;

function TLSPServer.ResolveSymbolAt(const APath: string; ALine0, ACol0: Integer; out ASym: TSymbol; out AStore: ISymbolStore): Boolean;
var
  Selection: TSymbolSelection;
begin
  Result:= False;
  ASym  := Default(TSymbol);
  AStore:= nil;
  if Length(FStores) = 0 then Exit;
  var Col0: Integer:= OnName(APath, ALine0, ACol0);
  var Ident: string:= IdentifierAtPosition(APath, ALine0, Col0);
  { An intrinsic has no indexed symbol; hover renders it from a table. }
  if (Ident = '') or IsCompilerIntrinsic(Ident) then Exit;
  if not SelectSymbolAt(StoresForFile(APath), APath, Ident, ALine0, Col0, Selection) then Exit;
  { The owner-type floor names a TYPE, not the symbol under the cursor. }
  if Selection.HaveOwnerFloor then Exit;
  { Several same-named symbols and no way to choose, or a name no index holds: Sel is an arbitrary one of them. }
  if Selection.HasTypeAt and (Selection.TypeAt.Ambiguous or (Selection.TypeAt.HasResolved and (Selection.TypeAt.Resolved.Id <= 0))) then Exit;
  ASym:= Selection.Sel;
  { Nothing narrowed: Sel is merely Symbols[0]. Prefer the source declaration
    over a generated DFM row, as the hover listing does. }
  if not Selection.Narrowed then
  begin
    var Deduped: TArray<TSymbol>:= DedupAndPreferSource(Selection.Symbols);
    if Length(Deduped) > 0 then ASym:= Deduped[0];
  end;
  AStore:= Selection.HitStore;
  Result:= True;
end;

procedure TLSPServer.HandleCallerCounts(const AId: TJSONValue; const AParams: TJSONObject);
{ The caller count for every routine in one file, in ONE reply.

  WHAT IT REPLACES. DragLint.Plugin.CodeLensCache listed a file's methods and
  then shelled `query find-callers` ONCE PER METHOD, parsing the text output with
  a line-shape heuristic. Measured on DataCopy's uMainZeissCopy.pas: 77 methods
  at ~165 ms per process start is 12.7 SECONDS of serial spawning to label one
  file -- repeated every time the cache repopulates.

  Same argument as draglint/hoverBundle, which replaced four spawns per tooltip:
  every store this touches is ALREADY OPEN on FStores, so the work is a few
  in-process queries. Nothing here opens a database.

  It also removes the text parsing. The old ParseCallerCount guessed at which
  output lines were callers by their shape -- skip blanks, skip '---', skip
  anything starting '[' -- which is a contract nobody wrote down and the engine
  could change without noticing. A number in JSON cannot drift that way.

  ROUTINES ONLY. A field or a property has no caller count worth showing in a
  code lens, and including them would put a '[0 callers]' label on half the
  lines of a form class.

  S0: the body moved to ComputeCallerCounts (ILspServerContext.CallerCounts);
  this is its envelope. }
var
  Uri: string     ;
  Res: TJSONObject;
begin
  Uri:= '';
  if AParams <> nil then
  begin
    var TdObj: TJSONObject:= AParams.GetValue('textDocument') as TJSONObject;
    if TdObj <> nil then TdObj.TryGetValue<string>('uri', Uri);
  end;
  var Path: string:= LowerCase(FileFromUri(Uri));
  var State: string:= NotesState(StoresForFile(FileFromUri(Uri)));
  var Known: string;
  if (State <> '') and FNotes.TryGetValue(Path, Known) and Known.StartsWith(State) then
  begin
    SendResult(AId, TJSONObject.ParseJSONValue(Known.Substring(State.Length)));
    Exit;
  end;
  CountBegins(AId, AParams);
  Res:= TJSONObject.Create;
  try
    Res.AddPair('counts', ComputeCallerCounts(FileFromUri(Uri)));
    { 1.40 ifrpt: the "N implementors" lens of interfaces and interface methods (0-based lines). }
    Res.AddPair('implementors', ComputeImplementorCounts(FileFromUri(Uri)));
    { Wave 149 LX (D1P-149 i): the exception lens titles, one (line, title) object per routine, 0-based on the
      routine's declaration line -- the RAD Studio lens reads callerCounts, not codeLens. }
    Res.AddPair('exceptions', ComputeExceptionLenses(FileFromUri(Uri)));
  except
    on E: ECountStopped do
    begin
      Res.Free;
      CountBegins(nil, nil);
      if AId <> nil then SendError(AId, LSP_ERR_REQUEST_CANCELLED, E.Message);
      Exit;
    end;
    on Exception do
    begin
      Res.Free;
      CountBegins(nil, nil);
      raise;
    end;
  end;
  CountBegins(nil, nil);
  if FNotes.Count >= NOTES_KEPT then FNotes.Clear;
  if State <> '' then FNotes.AddOrSetValue(Path, State + Res.ToJSON);
  SendResult(AId, Res);
end;

function TLSPServer.ExceptionFactLines(const AStore: ISymbolStore; const ASym: TSymbol): TArray<string>;
begin
  Result:= [];
  if (not FExceptionFacts) or (ASym.Kind not in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]) then Exit;
  var DbPath: string:= StorePathOf(AStore);
  if DbPath = '' then Exit;
  { 151 CF (LX-5): one open index per DB path instead of TChartsIndex.Create per hover. }
  if (FExcIndex = nil) or not SameText(FExcIndexPath, DbPath) then
  begin
    FreeAndNil(FExcIndex);
    FExcIndex    := TChartsIndex.Create(DbPath);
    FExcIndexPath:= DbPath;
  end;
  var Line: string:= ExceptionRaisesLine(ExceptionFactsOfIndex(FExcIndex, ASym.QualifiedName, ''));
  if Line <> '' then Result:= [Line];
end;

function TLSPServer.ComputeExceptionLenses(const APath: string): TJSONArray;
begin
  Result:= TJSONArray.Create;
  if (not FExceptionFacts) or (APath = '') then Exit;
  var DbPath: string:= '';
  var FilePath: string:= '';
  for var St: ISymbolStore in StoresForFile(APath) do
  begin
    var Fid: Int64:= St.FindFileIdByPath(APath);
    if Fid <= 0 then Continue;
    DbPath:= StorePathOf(St);
    FilePath:= St.GetFilePath(Fid);
    if DbPath <> '' then Break;
  end;
  if (DbPath = '') or (FilePath = '') then Exit;
  var ByRoutine: TObjectDictionary<Integer, TList<TExceptionFact>>:= TObjectDictionary<Integer, TList<TExceptionFact>>.Create([doOwnsValues]);
  try
    for var F: TExceptionFact in ExceptionFactsOfFile(DbPath, FilePath) do
    begin
      if F.RoutineLine <= 0 then Continue;
      var L: TList<TExceptionFact>;
      if not ByRoutine.TryGetValue(F.RoutineLine, L) then
      begin
        L:= TList<TExceptionFact>.Create;
        ByRoutine.Add(F.RoutineLine, L);
      end;
      L.Add(F);
    end;
    var Lines: TArray<Integer>:= ByRoutine.Keys.ToArray;
    TArray.Sort<Integer>(Lines);
    for var Ln: Integer in Lines do
    begin
      var Title: string:= ExceptionLensTitle(ByRoutine[Ln].ToArray);
      if Title = '' then Continue;
      var O: TJSONObject:= TJSONObject.Create;
      Result.AddElement(O);
      O.AddPair('line' , TJSONNumber.Create(Ln - 1));
      O.AddPair('title', Title);
    end;
  finally
    ByRoutine.Free;
  end;
end;

function TLSPServer.HoverExtraStores(const APath: string; const AHit: ISymbolStore): TArray<ISymbolStore>;
begin
  Result:= nil;
  if APath = '' then Exit;
  { The file's context set, plus every startup project store that also owns the file (a
    shared unit: OtherOwningStores' set). LSP-1 CORE keeps those out of the ANSWER; here they
    only add inbound facts, exactly as document's extra stores do. }
  var Cands: TArray<ISymbolStore>:= StoresForFile(APath);
  for var I:= 0 to High(FStores) do
    if (I <= High(FStorePaths)) and not IsLibraryPath(FStorePaths[I]) then Cands:= Cands + [FStores[I]];
  for var St: ISymbolStore in Cands do
  begin
    if (St = nil) or (St = AHit) or (St = FEphemStore) or IsLibraryPath(StorePathOf(St)) then Continue;
    var Dup: Boolean:= False;
    for var Have: ISymbolStore in Result do
      if Have = St then Dup:= True;
    if (not Dup) and (St.FindFileIdByPath(APath) > 0) then Result:= Result + [St];
  end;
end;

function TLSPServer.HoverNoteStores(const APath: string; const AHit: ISymbolStore): TArray<ISymbolStore>;
begin
  Result:= nil;
  if APath = '' then Exit;
  for var St: ISymbolStore in StoresForFile(APath) + FStores do
  begin
    if (St = nil) or (St = AHit) or (St = FEphemStore) then Continue;
    var Dup: Boolean:= False;
    for var Have: ISymbolStore in Result do
      if Have = St then Dup:= True;
    if not Dup then Result:= Result + [St];
  end;
end;

function TLSPServer.ComputeExceptionFactsAt(const APath: string; ALine0: Integer): TJSONArray;
begin
  Result:= TJSONArray.Create;
  if (not FExceptionFacts) or (APath = '') or (ALine0 < 0) then Exit;
  var DbPath: string:= '';
  var FilePath: string:= '';
  for var St: ISymbolStore in StoresForFile(APath) do
  begin
    var Fid: Int64:= St.FindFileIdByPath(APath);
    if Fid <= 0 then Continue;
    DbPath:= StorePathOf(St);
    FilePath:= St.GetFilePath(Fid);
    if DbPath <> '' then Break;
  end;
  if (DbPath = '') or (FilePath = '') then Exit;
  try
    for var F: TExceptionFact in ExceptionFactsOfFile(DbPath, FilePath) do
    begin
      if F.RoutineLine <> ALine0 + 1 then Continue;
      var O: TJSONObject:= TJSONObject.Create;
      Result.AddElement(O);
      O.AddPair('uri'      , FileToUri(if F.FilePath <> '' then F.FilePath else FilePath));
      O.AddPair('line'     , TJSONNumber.Create(if F.Line > 0 then F.Line - 1 else 0));
      O.AddPair('character', TJSONNumber.Create(if F.Col > 0 then F.Col - 1 else 0));
      O.AddPair('action'   , F.Action);
      O.AddPair('type'     , F.TypeName);
      O.AddPair('via'      , F.Via);
      O.AddPair('routine'  , F.Routine);
    end;
  except
    Result.Free;
    raise;
  end;
end;

type
  { The note of one declaration line, over all stores. }
  TCallerLineNote = class
  strict private
    FSites: TDictionary<string, Integer>; { 'path:line' -> calls }
  public
    Possible: Integer;
    Events  : Integer;
    constructor Create;
    destructor Destroy; override;
    { Two stores that hold the same calling line do not add up. }
    procedure Merge(ANote: TCallerLineNote);
    procedure Add(const ASite: TRoutineCallerLine);
    function Count: Integer;
  end;
  TCallerLineNotes = TObjectDictionary<Integer, TCallerLineNote>;

constructor TCallerLineNote.Create;
begin
  inherited Create;
  FSites:= TDictionary<string, Integer>.Create;
end;

destructor TCallerLineNote.Destroy;
begin
  FSites.Free;
  inherited Destroy;
end;

procedure TCallerLineNote.Add(const ASite: TRoutineCallerLine);
begin
  var Key: string:= LowerCase(ASite.FilePath) + ':' + IntToStr(ASite.Line);
  var N: Integer;
  if not FSites.TryGetValue(Key, N) then N:= 0;
  FSites.AddOrSetValue(Key, N + ASite.Count);
end;

procedure TCallerLineNote.Merge(ANote: TCallerLineNote);
begin
  for var P: TPair<string, Integer> in ANote.FSites do
  begin
    var N: Integer;
    if not FSites.TryGetValue(P.Key, N) or (P.Value > N) then FSites.AddOrSetValue(P.Key, P.Value);
  end;
  Possible:= Max(Possible, ANote.Possible);
  Events  := Max(Events, ANote.Events);
end;

function TCallerLineNote.Count: Integer;
begin
  Result:= 0;
  for var N: Integer in FSites.Values do Inc(Result, N);
end;

function NoteAt(ANotes: TCallerLineNotes; ALine: Integer): TCallerLineNote;
begin
  if ANotes.TryGetValue(ALine, Result) then Exit;
  Result:= TCallerLineNote.Create;
  ANotes.Add(ALine, Result);
end;

{ The routines of one file in one store. The caller owns the result. }
function CallerNotesOf(const AStore: ISymbolStore; const APath: string; const ABetween: TProc): TCallerLineNotes;
begin
  Result:= TCallerLineNotes.Create([doOwnsValues]);
  var LineOf: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;
  try
    try
      var Routines: TArray<TSymbol>:= nil;
      for var Sym: TSymbol in AStore.FindSymbolsByFile(APath) do
        if (Sym.Kind in ROUTINE_KINDS) and (Sym.StartLine > 0) and LineOf.TryAdd(Sym.Id, Sym.StartLine) then Routines:= Routines + [Sym];
      if Routines = nil then Exit;
      for var S: TSymbol in Routines do NoteAt(Result, S.StartLine);
      for var Row: TRoutineCallerLine in RoutineCallerLines(AStore, Routines[0].FileId) do
      begin
        var Line: Integer;
        if LineOf.TryGetValue(Row.SymbolId, Line) then NoteAt(Result, Line).Add(Row);
      end;
      var Uncalled: TArray<TSymbol>:= nil;
      for var S: TSymbol in Routines do
        if NoteAt(Result, S.StartLine).Count = 0 then Uncalled:= Uncalled + [S];
      var Loose: TArray<TLooseCalls>:= LooseCallsOf(AStore, Uncalled, ABetween);
      for var I: Integer:= 0 to High(Uncalled) do
      begin
        var Note: TCallerLineNote:= NoteAt(Result, Uncalled[I].StartLine);
        Note.Possible:= Max(Note.Possible, Loose[I].Possible);
        Note.Events  := Max(Note.Events, Loose[I].Events);
      end;
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    LineOf.Free;
  end;
end;

function TLSPServer.ComputeCallerCounts(const APath: string): TJSONArray;
{ The number `find-callers --qname` gives for the routine (W4-1, 2026-12-26). Until then a routine got the call sites of its bare
  NAME: TOrder.Create read 5 with 2 callers, the other three belonged to other classes. Nothing is added for a place that is
  bound to nothing: a routine WITHOUT a bound caller says it apart (`possible`, and `events` of its form), so 0 is not read as
  dead. A routine that two stores know (S1) counts each calling line once, with the larger number of the two.
  PERFORMANCE (INBOX-ide-hang-on-slow-engine section 2): one grouped statement per file and store, never one per routine; the
  names without a caller follow 64 at a time, and between them waiting hovers are served (YieldToPendingRequests). }
begin
  Result:= TJSONArray.Create;
  { A file this index does not know is not an error -- it is a file with no lenses. An error would make the client retry
    something that will never succeed. }
  if APath = '' then Exit;
  var Notes: TCallerLineNotes:= TCallerLineNotes.Create([doOwnsValues]);
  try
    try
      for var St: ISymbolStore in StoresForFile(APath) do { LSP-1 CORE: the file's context set, not every startup store }
      begin
        if St = nil then Continue;
        YieldWhileCounting;
        var Mine: TCallerLineNotes:= CallerNotesOf(St, APath, YieldWhileCounting);
        try
          for var P: TPair<Integer, TCallerLineNote> in Mine do NoteAt(Notes, P.Key).Merge(P.Value);
        finally
          Mine.Free;
        end;
      end;
      var Lines: TArray<Integer>:= Notes.Keys.ToArray; { S2: source order }
      TArray.Sort<Integer>(Lines);
      for var Line: Integer in Lines do
      begin
        var Note: TCallerLineNote:= Notes[Line];
        var Item: TJSONObject:= TJSONObject.Create;
        Result.AddElement(Item);
        { 0-BASED, matching LSP convention: the store is 1-based, the plugin's cache 0-based; only this place knows the offset. }
        Item.AddPair('line' , TJSONNumber.Create(Line - 1));
        Item.AddPair('count', TJSONNumber.Create(Note.Count));
        if Note.Count > 0 then Continue;
        if Note.Possible > 0 then Item.AddPair('possible', TJSONNumber.Create(Note.Possible));
        if Note.Events > 0 then Item.AddPair('events', TJSONNumber.Create(Note.Events));
      end;
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    Notes.Free;
  end;
end;

function TLSPServer.ComputeImplementorCounts(const APath: string): TJSONArray;
begin
  if APath <> '' then
    for var St: ISymbolStore in StoresForFile(APath) do
    begin
      if St = nil then Continue;
      var Counter: TImplementorCounter:= nil;
      for var Known: TImplementorCounter in FImplCounters do
        if Known.Store = St then Counter:= Known;
      if Counter = nil then
      begin
        Counter:= TImplementorCounter.Create(St);
        FImplCounters.Add(Counter);
      end;
      if Counter.TryCount(APath, YieldWhileCounting, Result) then Exit;
    end;
  Result:= TJSONArray.Create;
end;

procedure TLSPServer.CountBegins(const AId: TJSONValue; const AParams: TJSONObject);
begin
  FCountId:= if AId <> nil then AId.ToJSON else '';
  FCountUri:= '';
  FCountStopped:= False;
  if AParams <> nil then AParams.TryGetValue<string>('textDocument.uri', FCountUri);
end;

class function TLSPServer.NotesState(const AStores: TArray<ISymbolStore>): string;
begin
  Result:= '';
  for var St: ISymbolStore in AStores do
  begin
    if St = nil then Continue;
    var State: string:= IndexState(St);
    if State = '' then Exit('');
    Result:= Result + St.DbPath + '=' + State + '|';
  end;
  if Result <> '' then Result:= Result + #10;
end;

procedure TLSPServer.YieldWhileCounting;
begin
  YieldToPendingRequests;
  if FCountStopped then raise ECountStopped.Create('the notes of this file are not wanted any more');
end;

function TLSPServer.InputPending: Boolean;
var
  H    : THandle;
  Avail: DWORD  ;
begin
  Result:= False;
  if FInputEnded or (FStdIn = nil) then Exit;
  H:= FStdIn.Handle;
  case GetFileType(H) of
    FILE_TYPE_PIPE: Result:= PeekNamedPipe(H, nil, 0, nil, @Avail, nil) and (Avail > 0);
    { A redirected FILE (the battery's stdin): readable without blocking while
      the position is short of the end. }
    FILE_TYPE_DISK: Result:= FStdIn.Position < FStdIn.Size;
  end;
end;

procedure TLSPServer.YieldToPendingRequests;
{ WHY A YIELD AND NOT A WORKER THREAD. A worker would need its own connection to
  every store (FireDAC connections are not shared across threads), opening a
  3 GB library DB a second time, and every handler's state made thread-safe.
  The loop is single-threaded by design; the defect was only that ONE request
  could hold it for minutes. Serving waiting hovers at batch boundaries bounds
  hover latency by one batch with no new concurrency at all.

  WHICH METHODS. Read-only, cheap, latency-visible ones: hover, hoverBundle,
  definition, and $/cancelRequest (a notification with nothing to answer).
  Everything else -- didChange, shutdown, another callerCounts -- is deferred
  to Run, and once anything is deferred nothing later is served early. While the notes of a file are counted the reading
  goes on behind it: a cancel, or the closing of that file, ends the count. While a full check runs it goes on too (2.15): an editor sends the change
  before the save, and until 2.14 the save behind it was not seen, so the check of the old text ran to its end and its findings were shown. }
var
  Msg   : TJSONObject;
  Method: string     ;
begin
  if FYielding or ((FDeferred.Count > 0) and (FCountId = '') and not FReadBehind) then Exit;
  FYielding:= True;
  try
    while ((FDeferred.Count = 0) or (FCountId <> '') or FReadBehind) and InputPending do
    begin
      Msg:= ReadMessage;
      if Msg = nil then
      begin
        FInputEnded:= True;
        Break;
      end;
      Method:= if Msg.GetValue('method') <> nil then Msg.GetValue('method').Value else '';
      var Doc: string;
      if (FCountId <> '') and (Method = 'textDocument/didClose') and Msg.TryGetValue<string>('params.textDocument.uri', Doc) and
         SameText(Doc, FCountUri) then FCountStopped:= True;
      if (FDeferred.Count > 0) and (Method <> '$/cancelRequest') then
        FDeferred.Enqueue(Msg)
      else if (Method = 'textDocument/hover') or (Method = 'draglint/hoverBundle') or
         (Method = 'textDocument/definition') or (Method = '$/cancelRequest') or
         (Method = 'draglint/callView') or (Method = 'draglint/callViewLevel') or { the callers view follows the cursor }
         (Method = DEFER_HOVER_METHOD) then { v152 ASYNC: an announcement abandons a running deferred hover }
      begin
        try
          try
            DispatchMessage(Msg);
          except
            { Isolated like a feature (S8): a hover raising here must not abort
              the long request it interrupted. stderr only -- stdout is the protocol. }
            on E: Exception do
            begin
              NoteRequestError(E);
              Writeln(ErrOutput, 'drag-lint LSP: ', Method, ' (served during a yield) raised ', E.ClassName, ': ', E.Message);
              if Msg.GetValue('id') <> nil then
                SendError(Msg.GetValue('id'), LSP_ERR_INTERNAL, 'internal error in ' + Method + ': ' + E.ClassName + ': ' + E.Message);
            end;
          end;
        finally
          Msg.Free;
        end;
      end
      else FDeferred.Enqueue(Msg);
    end;
  finally
    FYielding:= False;
  end;
end;

procedure TLSPServer.HandleUsages(const AId: TJSONValue; const AParams: TJSONObject);
{ WHAT IT REPLACES. The IDE's Find Usages shelled `drag-lint usages` and parsed
  the result: one process start per invocation, measured at 1,678 ms with the
  platform library index in the set against 163 ms without it. Almost all of that
  is opening databases -- and THIS SERVER ALREADY HAS THEM OPEN on FStores. Same
  argument as draglint/hoverBundle (four spawns per tooltip) and
  draglint/callerCounts (77 spawns to label one file).

  THE OTHER OPTION WAS REJECTED, and deliberately. Dropping the library DB from
  the query is ~10x for one line of change, but it CHANGES WHAT IS FOUND -- a
  usage in RTL/VCL/third-party code stops being reported. That is a product
  decision about what Find Usages MEANS, not an optimisation, and it was not
  taken. This path is the one that keeps the answer identical.

  THE REPLY SHAPE IS THE CLI VERB'S, KEY FOR KEY: name, width, declarations,
  reads, writes, calls, types, attributes, events, raises, handles, impact. That is not tidiness
  -- a client that can fall back to spawning the CLI must not have to parse two
  shapes, and a second shape drifts silently. DLTester DLT.T4fs5.LspUsagesGuard asserts
  the two agree.

  EVERY store is consulted, not FStores[0]: a symbol's declaration and its usages
  routinely live in different indexes (project + platform library), which is the
  whole reason the CLI accepts several --db. }
var
  Reply  : TJSONObject   ;
  Res    : TJSONObject   ;
  JDecls : TJSONArray    ;
  JReads : TJSONArray    ;
  JWrites: TJSONArray    ;
  JCalls : TJSONArray    ;
  JTypes : TJSONArray    ;
  JAttrs : TJSONArray    ;
  JEvents: TJSONArray    ;
  JRaises: TJSONArray    ;
  JHandles: TJSONArray   ;
  JDfm   : TJSONArray    ; { v167 DATAMOD-1 G1: .dfm properties naming the component }
  JImpact: TJSONArray    ;
  Nm     : string        ;
  Width  : string        ;
  Depth  : Integer       ;
  St     : ISymbolStore  ;
  S      : TSymbol       ;
  R      : TReference    ;
  L      : TImpactLevel  ;
  DeclO  : TJSONObject   ;

  procedure AddRefRow(AArr: TJSONArray; const AFile: string; ALine, ACol: Integer; const AResolution: string);
  var
    O: TJSONObject;
  begin
    O:= TJSONObject.Create;
    O.AddPair('file', AFile);
    O.AddPair('line', TJSONNumber.Create(ALine));
    O.AddPair('col' , TJSONNumber.Create(ACol ));
    if AResolution <> '' then O.AddPair('resolution', AResolution); { XERJ item 3: LAST key, as the CLI }
    AArr.AddElement(O);
  end;

  { The ref-kind -> bucket mapping is the CLI verb's, including its catch-all:
    'call + anything else' lands in calls. Changing it here would make the two
    shapes disagree on a row's bucket while both still "work". }
  function GroupFor(const ARef: TReference; const ADecls: TArray<TSymbol>): TJSONArray;
  begin
    var Bucket: string:= UsageBucketIn(ARef, ADecls); { DRagLint.Query.Callers, shared with the CLI }
    if Bucket      = 'reads'      then Result:= JReads
    else if Bucket = 'writes'     then Result:= JWrites
    else if Bucket = 'types'      then Result:= JTypes
    else if Bucket = 'attributes' then Result:= JAttrs
    else if Bucket = 'events'     then Result:= JEvents
    else if Bucket = 'raises'     then Result:= JRaises
    else if Bucket = 'handles'    then Result:= JHandles
    else Result:= JCalls;
  end;

begin
  Nm:= '';
  Width:= '';
  Depth:= 0;
  if AParams <> nil then
  begin
    AParams.TryGetValue<string>('name', Nm);
    AParams.TryGetValue<string>('width', Width);
    var DepthNum: TJSONNumber:= AParams.GetValue('depth') as TJSONNumber;
    if DepthNum <> nil then Depth:= DepthNum.AsInt;
  end;

  { 1.52 FUSCOPE: "scope" (symbol|project|group|everywhere, default symbol), and the
    position that binds scope symbol: "file" + 1-based "line" / "col". Same rules as
    `usages --scope`: a bare name with no position is answered as scope project. }
  var ScopeWord: string:= '';
  var PosFile: string:= '';
  var PosLine: Integer:= 0;
  var PosCol: Integer:= 0;
  var GroupFile: string:= FUsagesGroup; { TryGetValue empties a string it does not find }
  if AParams <> nil then
  begin
    AParams.TryGetValue<string>('scope', ScopeWord);
    AParams.TryGetValue<string>('file', PosFile);
    if not AParams.TryGetValue<string>('group', GroupFile) then
      GroupFile:= FUsagesGroup;
    var LineNum: TJSONNumber:= AParams.GetValue('line') as TJSONNumber;
    if LineNum <> nil then PosLine:= LineNum.AsInt;
    var ColNum: TJSONNumber:= AParams.GetValue('col') as TJSONNumber;
    if ColNum <> nil then PosCol:= ColNum.AsInt;
  end;
  var Requested: TUsageScope:= USAGE_SCOPE_DEFAULT;
  if (ScopeWord <> '') and not TryParseUsageScope(ScopeWord, Requested) then
  begin
    SendError(AId, LSP_ERR_INVALID_PARAMS, 'draglint/usages: unknown "scope" ' + ScopeWord + '; use ' + UsageScopeChoices);
    Exit;
  end;

  if Nm = '' then
  begin
    { A missing name is a CLIENT error, not an empty result. Returning an empty
      payload here would look exactly like "this symbol has no usages". }
    SendError(AId, -32602, 'draglint/usages requires a non-empty "name"');
    Exit;
  end;

  { Width/depth defaults are the CLI's, restated because they are part of the
    contract the guard compares: anything but 'very-wide' pins depth at 2, and a
    non-positive depth becomes 4. }
  Width:= LowerCase(Width);
  if Width = '' then Width:= 'narrow';
  if Width <> 'very-wide' then Depth:= 2; { only very-wide honours a caller depth }
  if Depth <= 0 then Depth:= 4;

  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);

    JDecls := TJSONArray.Create;
    JReads := TJSONArray.Create;
    JWrites:= TJSONArray.Create;
    JCalls := TJSONArray.Create;
    JTypes := TJSONArray.Create;
    JAttrs := TJSONArray.Create;
    JEvents:= TJSONArray.Create;
    JRaises:= TJSONArray.Create;
    JHandles:= TJSONArray.Create;
    JDfm   := TJSONArray.Create;
    var JNamed: TJSONArray:= TJSONArray.Create; { 2.13: strings that name the component }
    JImpact:= TJSONArray.Create;

    { 1.52 FUSCOPE: bind, settle the scope answered, and widen the store list. }
    var Scope: TUsageScope:= Requested;
    var ScopeNote: string:= '';
    var Binding: TUsageBinding:= Default(TUsageBinding);
    var BindStore: ISymbolStore:= nil;
    if Scope = usSymbol then
    begin
      if (PosFile <> '') and (PosLine > 0) then
      begin
        for var Home: ISymbolStore in FStores do
          if (Home <> nil) and (BindStore = nil) and (Home.FindFileIdByPath(PosFile) > 0) then BindStore:= Home;
        if BindStore <> nil then Binding:= BindUsageAt(BindStore, PosFile, Copy(Nm, LastDelimiter('.', Nm) + 1, MaxInt), PosLine, PosCol);
        if Binding.Bound and not Binding.HasDecl then Nm:= Binding.QName
        else if not Binding.Bound then
        begin
          Scope:= usProject;
          ScopeNote:= Format('nothing is bound at %s:%d; answered scope project', [PosFile, PosLine]);
        end;
      end
      else if not Nm.Contains('.') then
      begin
        Scope:= usProject;
        ScopeNote:= USAGE_NOTE_BARE_NAME;
      end;
    end;
    if Scope <> usSymbol then Nm:= Copy(Nm, LastDelimiter('.', Nm) + 1, MaxInt);
    var ScanStores: TArray<ISymbolStore>:= FStores;
    var JDbs: TJSONArray:= TJSONArray.Create;
    if Scope in [usGroup, usEverywhere] then
    begin
      var WideNote: string;
      ScanStores:= ScanStores + ExtraScopeStores(Scope, FStorePaths, GroupFile, WideNote);
      if WideNote <> '' then ScopeNote:= WideNote;
    end
    else if UsageScopeExcludesLibraries(Scope) then
    begin
      { INT8 (1.52): symbol / project = this project's index, no library-*.sqlite rows (the
        CLI's UsageScopeDbs rule); every store a library -> all kept, as WithoutLibraryDbs does. }
      var ProjectStores: TArray<ISymbolStore>:= nil;
      for var PS: ISymbolStore in ScanStores do
        if (PS <> nil) and ((PS = BindStore) or not IsLibraryDbPath(StorePathOf(PS))) then ProjectStores:= ProjectStores + [PS];
      if ProjectStores <> nil then ScanStores:= ProjectStores;
    end;
    var UsShadow: ICopyShadow:= LoadShadow(ScanStores); { 1.67 COND-READ: a library row of a copied unit is answered by the project copy }

    for St in ScanStores do
    begin
      if St = nil then Continue;
      if (Scope = usSymbol) and Binding.HasDecl and (St <> BindStore) then Continue; { symbol ids are per store }
      JDbs.Add(StorePathOf(St));
      var Decls: TArray<TSymbol>;
      var Refs : TArray<TReference>;
      if (Scope = usSymbol) and Binding.HasDecl then Refs:= BoundUsageRefs(St, Binding, Decls)
      else
      begin
        Decls:= St.FindSymbolsByExactName(Nm);
        Refs := UsageRefsForName(St, Nm, Decls);
      end;
      Refs:= WithArgumentUse(St, Refs, Decls);
      for S in KeepSymbols(UsShadow, St.DbPath, St, Decls) do
      begin
        DeclO:= TJSONObject.Create;
        DeclO.AddPair('kind'     , S.Kind.ToText);
        DeclO.AddPair('qname'    , S.QualifiedName);
        DeclO.AddPair('file'     , St.GetFilePath(S.FileId));
        DeclO.AddPair('line'     , TJSONNumber.Create(S.StartLine));
        DeclO.AddPair('signature', S.Signature);
        JDecls.AddElement(DeclO);
      end;
      for R in KeepRefs(UsShadow, St.DbPath, St, Refs) do
        AddRefRow(GroupFor(R, Decls), St.GetFilePath(R.FileId), R.StartLine, R.StartCol, R.Resolution);
      { v167 DATAMOD-1 G1: the .dfm bindings, as the CLI usages verb lists them (DRagLint.Query.DfmRefs). }
      if ((Scope <> usSymbol) or (Length(Decls) > 0)) and (St is TSQLiteSymbolStore) then
      begin
        var DfmScope: TArray<string>:= nil;
        if Scope = usSymbol then
          for S in Decls do DfmScope:= DfmScope + [St.GetFilePath(S.FileId)];
        for var B: TDfmBinding in DfmBindingsOf((St as TSQLiteSymbolStore).GetConnection, Nm, DfmScope) do  // dl:ok query-in-loop@8bb0 -- REVIEWED 2026-12-05 DATAMOD-1: one call per store of the scope (a handful), each a DIFFERENT database; the refs lookups beside it run per store the same way
          JDfm.AddElement(DfmBindingJson(B));
        for var Place in NamedInStringsOf((St as TSQLiteSymbolStore).GetConnection, Nm, DfmScope) do
          JNamed.AddElement(Place.ToJson);
      end;
      { N3WIDE (1.52): 'wide' too, as the CLI verb -- testing 'very-wide' alone made the
        IDE's Wide answer identical to Narrow (DLTester DLT.T4fs6.V152N3wide). }
      { GitHub #14 follow-up (1.52, be8a41f51): a routine walks its RESOLVED callers, as the CLI usages verb does;
        a type or variable keeps the by-name walk. The CLI-only change left this reply on the by-name walk, so
        wide / very-wide over the LSP undercounted (DLTester DLT.T4fs6.V152N3wide d). }
      var WideLevels: TArray<TImpactLevel>:= nil;
      if ((Width = 'wide') or (Width = 'very-wide'))
        and not ResolvedImpactLevels(St, Decls, Depth, WideLevels) then WideLevels:= St.FindTransitiveCallers(Nm, Depth);
      if (Width = 'wide') or (Width = 'very-wide') then
        for L in WideLevels do
        begin
          var IO_: TJSONObject:= TJSONObject.Create;
          IO_.AddPair('depth'  , TJSONNumber.Create(L.Depth      ));
          IO_.AddPair('callers', TJSONNumber.Create(L.CallerCount));
          IO_.AddPair('units'  , TJSONNumber.Create(L.UnitCount  ));
          JImpact.AddElement(IO_);
        end;
    end;

    Res:= TJSONObject.Create;
    Res.AddPair('name'        , Nm     );
    Res.AddPair('width'       , Width  );
    Res.AddPair('scope'       , USAGE_SCOPE_NAMES[Scope]); { 1.52 FUSCOPE: keys as the CLI's }
    if Scope <> Requested then Res.AddPair('scope_requested', USAGE_SCOPE_NAMES[Requested]);
    if ScopeNote <> '' then Res.AddPair('scope_note', ScopeNote);
    if Binding.Bound then Res.AddPair('bound', Binding.QName);
    Res.AddPair('declarations', JDecls );
    Res.AddPair('reads'       , JReads );
    Res.AddPair('writes'      , JWrites);
    Res.AddPair('calls'       , JCalls );
    Res.AddPair('types'       , JTypes );
    Res.AddPair('attributes'  , JAttrs );
    Res.AddPair('events'      , JEvents);
    Res.AddPair('raises'      , JRaises);
    Res.AddPair('handles'     , JHandles);
    Res.AddPair('dfm_bindings', JDfm   ); { v167 DATAMOD-1 G1 }
    Res.AddPair(NAMED_IN_STRINGS_KEY, JNamed);
    Res.AddPair('impact'      , JImpact);
    Res.AddPair('databases'   , JDbs   );
    Reply.AddPair('result', Res);
    SendMessage(Reply);
  finally
    Reply.Free;
  end;
end;

function HoverResolvedCallers(const AStore: ISymbolStore; const ABareName: string; const ASel: TSymbol): TQueryCallerRows;
{ The hover bundle's resolved caller rows from one store: every resolved caller
  of ABareName, then -- RB-5 (1.38) -- the sites that reach the HOVERED method
  only through the interface it implements, as `find-callers --resolved` lists
  them (target_qname = the method, via = the interface method). Without them
  every such row named the interface as its target, the popup picked none, and
  a method called only through its interface read "0 callers".
  BOUNDED: the dispatch walk runs for the hovered QName's own symbols only,
  never for every same-named target the name query matched.
  Pinned by DLTester DLT.T4fs3.LspHoverViaCallersGuard. }
var
  Acc: TList<TQueryCallerRow>;
begin
  Result:= ResolvedCallersForName(AStore, ABareName);
  if ASel.Kind not in [skProcedure, skFunction, skMethod] then Exit;
  Acc:= TList<TQueryCallerRow>.Create;
  try
    Acc.AddRange(Result);
    for var TS: TSymbol in AStore.FindSymbolsByQualifiedName(ASel.QualifiedName) do
      if TS.Kind in [skProcedure, skFunction, skMethod] then Acc.AddRange(DispatchCallersOf(AStore, TS.Id));
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

procedure AddViaKeys(const AObj: TJSONObject; const ARow: TQueryCallerRow);
{ RB-5: a via row names the interface method, with the keys and the rule that
  `find-callers --resolved --json` uses; a direct row gains no key. }
begin
  if ARow.Via = '' then Exit;
  AObj.AddPair('via'     , ARow.Via    );
  AObj.AddPair('via_kind', ARow.ViaKind);
  if ARow.ViaEdge = 'ambiguous' then AObj.AddPair('via_edge', ARow.ViaEdge);
end;

procedure TLSPServer.HandleHoverBundle(const AId: TJSONValue; const AParams: TJSONObject);
{ ONE reply carrying everything the IDE popup used to gather in four round
  trips. See THoverComputation and the unit header of DRagLint.Query.Callers
  for why this exists.

  Every store consulted here is already open on FStores. Nothing in this handler
  opens a database, which is the whole point -- the spawns it replaces each
  cold-opened the ~1.4 GB library index to answer one tooltip.

  v152 ASYNC (ruling B9c): a client that announced this position
  (draglint/deferHover) gets TWO answers -- the fast sections at once with the
  DEFERRED_PLACEHOLDER line, then the whole bundle when it asks the same
  position again. That second computation yields between sections and stops,
  answering RequestCancelled, as soon as the user moved on. Unannounced
  requests (the menu hover, batch callers) are answered whole, as before. }
var
  Reply    : TJSONObject     ;
  Res      : TJSONObject     ;
  Comp     : THoverComputation;
  FactLines: TArray<string>  ;
  Decision : TDeferredHoverDecision;
  RunSerial: Integer         ;
  HT       : TStopwatch      ;
  Computed : Boolean         ;
begin
  Decision := dhdFull;
  RunSerial:= 0;
  HT       := TStopwatch.StartNew;
  var KeyPath: string;
  var KeyLine, KeyCol: Integer;
  if PositionParams(AParams, KeyPath, KeyLine, KeyCol) then
  begin
    var Key: string:= HoverKey(KeyPath, KeyLine, KeyCol);
    Decision:= DeferredHover.Decide(Key);
    if (Decision = dhdComplete) and (AId <> nil) then RunSerial:= DeferredHover.BeginComplete(AId.ToJSON, Key);
  end;
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);

    FHoverFastOnly:= Decision = dhdFast;
    try
      Computed:= ComputeHover(AParams, Comp);
    finally
      FHoverFastOnly:= False;
    end;
    LapHoverTiming(HT, 'bundle-markdown');
    if not Computed then
    begin
      Reply.AddPair('result', TJSONNull.Create);
      SendMessage(Reply);
      Exit;
    end;
    if not HoverStillWanted(AId, RunSerial) then Exit;

    { Owned by Reply from here on, so an abandoned run below frees it with Reply. }
    Res:= TJSONObject.Create;
    Reply.AddPair('result', Res);
    Res.AddPair('markdown', WithContextFooter(AParams, Comp.MdValue));

    if not Comp.HasSymbol then
    begin
      { A COMPILER INTRINSIC. No indexed symbol, so there are no callers and no
        doc facts -- but the name and signature are known, and handing back only
        markdown left the popup with nothing to render but flat text. Synthesise
        a model from what IS known so an intrinsic gets the same coloured
        signature every other symbol gets. Empty arrays rather than omitted
        keys, so a client can tell "nothing to show" from "field missing". }
      Res.AddPair('qname', Comp.UnindexedQName);
      if Comp.IsIntrinsic then
      begin
        { IntrinsicSignature returns the WHOLE declaration
          ("function System.Length(const S): Integer"), where an indexed symbol
          carries only the "(params): ret" tail. Normalise to the tail so the
          model's parameter parser sees the same shape it sees everywhere else
          and the header does not read "System.Length: function System.Length...".
          No parenthesis (an intrinsic taking none) leaves it empty, which just
          renders the name. }
        var SigTail: string:= Comp.IntrinsicSig;
        var ParenAt: Integer:= Pos('(', SigTail);
        SigTail:= if ParenAt > 0 then Copy(SigTail, ParenAt, MaxInt) else '';

        var Syn: TSymbol:= Default(TSymbol);
        Syn.Name         := Comp.IntrinsicName;
        Syn.QualifiedName:= 'System.' + Comp.IntrinsicName;
        Syn.Signature    := SigTail;
        Syn.StartLine    := 1;
        { Kind deliberately NOT skFunction: the popup labels the header from it,
          and calling a compiler built-in a function would claim an indexed
          declaration that does not exist. RenderHoverJson emits the kind text,
          which the plugin shows verbatim. }
        var SynFacts: TArray<string>;
        SetLength(SynFacts, 0);
        var SynModel: THoverModel:= BuildHoverModel(Syn, Default(TParsedDoc), 'System.pas', nil, nil);
        SynModel.Kind:= 'intrinsic';
        var SynJson : string    := DRagLint.Hover.Renderer.RenderHoverJson(SynModel, SynFacts);
        var SynVal  : TJSONValue:= nil;
        try
          SynVal:= TJSONObject.ParseJSONValue(SynJson);
        except
          on E: Exception do
          begin
            Writeln(ErrOutput, 'drag-lint LSP: intrinsic model JSON did not parse for ',
                    Comp.IntrinsicName, ': ', E.Message);
            SynVal:= nil;
          end;
        end;
        if SynVal <> nil then Res.AddPair('model', SynVal)
        else                  Res.AddPair('model', TJSONNull.Create);
      end
      else
        Res.AddPair('model', TJSONNull.Create);
      Res.AddPair('nameCallers'    , TJSONArray.Create );
      Res.AddPair('resolvedCallers', TJSONArray.Create );
      SendMessage(Reply);
      Exit;
    end;

    Res.AddPair('qname', Comp.Sel.QualifiedName);

    { The model, assembled by the same shared code `hover --format json` calls,
      then re-parsed into the reply. Re-parsing costs a few microseconds and
      buys the guarantee that the two surfaces cannot format differently. }
    { v152 ASYNC: the first step skips the Phase-2 facts (AWithFacts False) and
      says where they will go. }
    var Fast     : Boolean       := Decision = dhdFast;
    { v152 ASYNC: the markdown above already built this symbol's facts and
      Raises: lines (Comp.FactsReady) -- reuse them rather than paying the two
      slowest fact queries twice per popup. The model's lines are AssembleHover's
      AWithFacts branch over the SAME TDocFacts: Used in + Phase-2 + Implemented
      by, and the Purity verdict; no 'Called from:' (the popup has its grid). }
    var Reuse    : Boolean       := (not Fast) and Comp.FactsReady;
    var Asm_     : THoverAssembly:= AssembleHover(Comp.Store, Comp.Sel, not (Fast or Reuse), HoverExtraStores(Comp.Path, Comp.Store),
      if Fast then [hskImplementors, hskSetBy] else [], HoverNoteStores(Comp.Path, Comp.Store)); { 149 LX: cross-DB uses; 1.52 HBHOVER: the fast step skips the slow sections; 1.67 COND-DOC: other builds' notes }
    if Reuse then
    begin
      Asm_.FactLines:= TDocRegions.FormatUsedInLines(Comp.Facts) +
        TDocRegions.FormatPhase2FactLines(Comp.Facts, LoadDocComplexityMin) + Asm_.ImplLines;
      AttachHoverSetBy(Comp.Store, Comp.Sel, Asm_); { 1.52 HBHOVER: reused facts still carry set-by }
      Asm_.FactLines:= Asm_.FactLines + HoverHistoryLines(Comp.Store, Comp.Sel);
      Asm_.Model.EffectFree   := Comp.Facts.EffectFree   ;
      Asm_.Model.EffectSummary:= Comp.Facts.EffectSummary;
      Asm_.Model.EffectWitness:= Comp.Facts.EffectWitness;
      { 1.67 COND-DOC: the reused facts are the own build's (the markdown step filtered its extras);
        label them and add the other builds' notes, as AssembleHover does on its own path. }
      var ReuseNotes: TProjectNotes:= FindProjectBuilds(Comp.Store, Comp.Sel, HoverNoteStores(Comp.Path, Comp.Store));
      AttachProjectNotes(ReuseNotes, Asm_);
    end;
    LapHoverTiming(HT, 'bundle-assemble');
    if Fast then FactLines:= Asm_.FactLines + [DEFERRED_PLACEHOLDER]
    else
    begin
      if not HoverStillWanted(AId, RunSerial) then Exit;
      FactLines:= Asm_.FactLines + (if Reuse then Comp.ExceptionLines
                                    else ExceptionFactLines(Comp.Store, Comp.Sel)); { D1: the popup's Raises: line }
      LapHoverTiming(HT, 'bundle-exceptions');
    end;
    var ModelJson: string:= DRagLint.Hover.Renderer.RenderHoverJson(Asm_.Model, FactLines);
    var ModelVal : TJSONValue := nil;
    try
      ModelVal:= TJSONObject.ParseJSONValue(ModelJson);
    except
      { Our OWN renderer produced this string, so a parse failure is a defect in
        the renderer, not bad input. Report it on stderr -- the plugin captures
        that -- rather than swallowing it: a null model would otherwise look
        exactly like "this symbol has nothing to show". }
      on E: Exception do
      begin
        Writeln(ErrOutput, 'drag-lint LSP: hover model JSON did not parse for ',
                Comp.Sel.QualifiedName, ': ', E.Message);
        ModelVal:= nil;
      end;
    end;
    if ModelVal <> nil then Res.AddPair('model', ModelVal)
    else                    Res.AddPair('model', TJSONNull.Create);

    if Fast then
    begin
      { The first step ends here: no caller rows yet, and the list of what the
        second ask at this position will add. Empty arrays, not missing keys --
        the same contract the intrinsic branch keeps. }
      Res.AddPair('nameCallers'    , TJSONArray.Create);
      Res.AddPair('resolvedCallers', TJSONArray.Create);
      var Pending: TJSONArray:= TJSONArray.Create;
      Pending.Add('facts').Add('exceptions').Add('callers');
      var Deferred: TJSONObject:= TJSONObject.Create;
      Deferred.AddPair('placeholder', DEFERRED_PLACEHOLDER);
      Deferred.AddPair('pending'    , Pending);
      Res.AddPair('deferred', Deferred);
      SendMessage(Reply);
      Exit;
    end;

    { The test switch's artificial slow section sits where the real slow one
      does: before the caller queries, sliced, and cancellable like them. }
    if not HoverSlowWork(AId, RunSerial) then Exit;

    { CALLER SCOPING. Library stores are dropped from the caller search: callers
      of project code live in the project, and scanning the library index by
      name is what made this query take ~20 s. They are kept only when dropping
      them would leave nothing to search -- a hover on a purely library symbol.
      This rule used to live in the plugin, which had to guess from file names;
      here the store list itself is the answer. }
    { LSP-1 CORE: from the hovered file's context set, never another project's store. }
    var BundlePath: string;
    var BundleLine, BundleCol: Integer;
    var Search: TArray<ISymbolStore>;
    Search:= if PositionParams(AParams, BundlePath, BundleLine, BundleCol) then CallerSearchStores(BundlePath) else FStores;

    { A PARAMETER or LOCAL cannot be referenced outside the routine that
      declares it, so every row must come from that routine's own body -- and
      from the store that owns it, since symbol ids are per-database.

      Reported 2026-08-19: hovering `btn` in TTransferLogger.Create listed two
      usages, the second being TErrorLogger.Create's own `btn`. The symbol
      resolved correctly; the usage list was gathered by BARE NAME across the
      whole index, so a different symbol that merely shares a name came back as
      a usage of this one. }
    var LocalScoped: Boolean:= Comp.Sel.Kind in [skParam, skLocalVar];
    if LocalScoped and (Comp.Store <> nil) then
    begin
      SetLength(Search, 1);
      Search[0]:= Comp.Store;
    end;

    var BareName: string:= Comp.Sel.Name;

    { A RESOLVED row is rendered here, not in the query layer, because the text
      a reader wants is the one in the editor's UNSAVED buffer and only this
      process holds it. Cached per file: a widely-called routine yields many
      rows and they cluster in a handful of files, so re-reading per row would
      turn one tooltip into dozens of file reads.

      Reported from the live IDE 2026-08-19: "CALLED FROM shows line numbers but
      no code". Resolved rows were emitted without a `code` key at all, so
      whenever SelectCallers chose the resolved set the popup's grid rendered
      bare line numbers. }
    var ResolvedRows: TQueryCallerRows:= nil;
    var NameRows    : TQueryCallerRows:= nil;
    { A parameter is not CALLED, so resolved call edges say nothing about one --
      every row they could return would be about a same-named routine. }
    if not LocalScoped then
      for var CallStore: ISymbolStore in Search do
        ResolvedRows:= ResolvedRows + HoverResolvedCallers(CallStore, BareName, Comp.Sel);
    LapHoverTiming(HT, 'bundle-resolved-callers');
    if not HoverStillWanted(AId, RunSerial) then Exit;
    for var CallStore: ISymbolStore in Search do
      if LocalScoped then
      begin
        { For a param/local, keep only references inside the DECLARING routine.
          ParentId is that routine; a reference enclosed by anything else is a
          different symbol wearing the same name. }
        for var R in NameCallersForName(CallStore, BareName, 0) do
          if R.EnclosingSymbolId = Comp.Sel.ParentId then NameRows:= NameRows + [R];
      end
      else
        NameRows:= NameRows + NameCallersForName(CallStore, BareName, 0); { 2.12: Create has tens of thousands of rows, 200 are sent; their text is read below }
    LapHoverTiming(HT, 'bundle-name-callers');
    if not HoverStillWanted(AId, RunSerial) then Exit;
    if Length(ResolvedRows) > BUNDLE_MAX_CALLERS then Res.AddPair('resolvedCallersTotal', TJSONNumber.Create(Length(ResolvedRows)));
    if Length(NameRows) > BUNDLE_MAX_CALLERS then Res.AddPair('nameCallersTotal', TJSONNumber.Create(Length(NameRows)));
    if CutBundleCallers(Comp.Sel.QualifiedName, ResolvedRows, NameRows) then Res.AddPair('callersCut', TJSONBool.Create(True));
    FillCodeText(NameRows);
    var SrcCache: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
    try
      var JResolved: TJSONArray:= TJSONArray.Create;
      for var R in ResolvedRows do
        begin
          var O: TJSONObject:= TJSONObject.Create;
          O.AddPair('caller_qname', R.CallerQName);
          { The OPENABLE path. R.FilePath is filename-only for resolved rows by
            the CLI's cross-machine contract; the popup navigates to what it is
            given, so handing it a bare name is a dead link. }
          var RowPath: string:= R.FullPath;
          if RowPath = '' then RowPath:= R.FilePath;
          O.AddPair('file'        , RowPath      );
          O.AddPair('confidence'  , R.Confidence );
          O.AddPair('target_qname', R.TargetQName);
          AddViaKeys(O, R);

          { The CALL SITE, not the caller routine's header. R.Line is
            routine-granular -- correct for the CLI, and it makes a hover say
            "called from line 1200" for a call on line 1247. The exact line was
            in the index all along. }
          var RowLine: Integer:= 0;
          if      R.CallSiteLine > 0 then RowLine:= R.CallSiteLine
          else if R.HasLine          then RowLine:= R.Line;
          if RowLine > 0 then O.AddPair('line', TJSONNumber.Create(RowLine));

          if (RowLine > 0) and (RowPath <> '') then
          begin
            var SrcLines: TArray<string>;
            if not SrcCache.TryGetValue(RowPath, SrcLines) then
            begin
              SetLength(SrcLines, 0);
              { Readable() covers the overlay too, so an unsaved buffer renders. }
              if TLiveDocuments.Readable(RowPath) then
                try
                  SrcLines:= TLiveDocuments.ReadLines(RowPath);
                except  // dl:ok try-except-swallowed@cb30 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
                  { A caller row is worth showing without its text; it is not
                    worth failing the whole tooltip for. }
                  on E: Exception do SetLength(SrcLines, 0);
                end;
              SrcCache.AddOrSetValue(RowPath, SrcLines);
            end;
            if (RowLine <= Length(SrcLines)) then
              O.AddPair('code', Trim(SrcLines[RowLine - 1]));
          end;

          JResolved.AddElement(O);
        end;
      Res.AddPair('resolvedCallers', JResolved);
    finally
      SrcCache.Free;
    end; // try
    var JName: TJSONArray:= TJSONArray.Create;
    for var R in NameRows do
    begin
      var O: TJSONObject:= TJSONObject.Create;
      O.AddPair('file', R.FilePath);
      O.AddPair('line', TJSONNumber.Create(R.Line));
      O.AddPair('code', R.CodeText);
      JName.AddElement(O);
    end;
    Res.AddPair('nameCallers', JName);
    LapHoverTiming(HT, 'bundle-rows');
    { The last chance to notice the user moved on: a whole answer about where
      the pointer WAS is the late reply the deferral exists to prevent. }
    if not HoverStillWanted(AId, RunSerial) then Exit;

    SendMessage(Reply);
  finally
    Reply.Free;
    if RunSerial <> 0 then DeferredHover.EndComplete(RunSerial);
  end; // try
end; // procedure

function TLSPServer.DeferredHover: IDeferredHoverSlot;
begin
  if FDeferredHover = nil then FDeferredHover:= NewDeferredHoverSlot;
  Result:= FDeferredHover;
end;

function TLSPServer.HoverStillWanted(const AId: TJSONValue; ARunSerial: Integer): Boolean;
begin
  Result:= True;
  if ARunSerial = 0 then Exit; { not a deferred second step: never abandoned }
  { Serve what arrived meanwhile -- a hover elsewhere, a $/cancelRequest, an
    announcement -- so it can abandon this run. Single-threaded by design (see
    YieldToPendingRequests); nothing here is concurrent. }
  YieldToPendingRequests;
  Result:= not DeferredHover.Abandoned(ARunSerial);
  if not Result then SendError(AId, LSP_ERR_REQUEST_CANCELLED, 'hover abandoned: the pointer moved on');
end;

function TLSPServer.HoverSlowWork(const AId: TJSONValue; ARunSerial: Integer): Boolean;
var
  Remaining: Integer;
begin
  Result   := True;
  Remaining:= InjectedHoverSlowMs;
  while Remaining > 0 do
  begin
    Sleep(if Remaining < SLOW_SLICE_MS then Remaining else SLOW_SLICE_MS);
    Dec(Remaining, SLOW_SLICE_MS);
    if not HoverStillWanted(AId, ARunSerial) then Exit(False);
  end;
end;

procedure TLSPServer.HandleDeferHover(const AParams: TJSONObject);
var
  Path: string ;
  Line: Integer;
  Col : Integer;
begin
  if PositionParams(AParams, Path, Line, Col) then DeferredHover.Announce(HoverKey(Path, Line, Col));
end;

procedure TLSPServer.HandleHoverCancel(const AParams: TJSONObject);
var
  IdVal: TJSONValue;
begin
  { $/cancelRequest was a no-op here before 1.52: only the deferred second step
    of a hover and the notes of a file are cancellable; every other request runs to its answer. }
  if AParams = nil then Exit;
  IdVal:= AParams.GetValue('id');
  if IdVal = nil then Exit;
  if IdVal.ToJSON = FCountId then FCountStopped:= True
  else DeferredHover.CancelRequest(IdVal.ToJSON);
end;

procedure TLSPServer.HandleCompletion(const AId: TJSONValue; const AParams: TJSONObject);
var
  Reply   : TJSONObject;
  WrapObj : TJSONObject;
  TextDoc : TJSONObject;
  Position: TJSONObject;
  Uri     : string     ;
  Path    : string     ;
  Line    : Integer    ;
  Col     : Integer    ;
  Items   : TJSONArray ;
begin
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);
    if (Length(FStores) = 0) or (AParams = nil) then
    begin
      WrapObj:= TJSONObject.Create;
      WrapObj.AddPair('isIncomplete', TJSONBool.Create(False));
      WrapObj.AddPair('items', TJSONArray.Create);
      Reply.AddPair('result', WrapObj);
      SendMessage(Reply);
      Exit;
    end;
    TextDoc := AParams.GetValue('textDocument') as TJSONObject;
    Position:= AParams.GetValue('position'    ) as TJSONObject;
    if (TextDoc = nil) or (Position = nil) then
    begin
      WrapObj:= TJSONObject.Create;
      WrapObj.AddPair('isIncomplete', TJSONBool.Create(False));
      WrapObj.AddPair('items', TJSONArray.Create);
      Reply.AddPair('result', WrapObj);
      SendMessage(Reply);
      Exit;
    end;
    Uri:= TextDoc.GetValue('uri').Value;
    Path:= FileFromUri(Uri);
    // LSP positions are 0-based; completion builder uses 1-based.
    Line:= StrToIntDef(Position.GetValue('line'     ).Value, 0) + 1;
    Col := StrToIntDef(Position.GetValue('character').Value, 0) + 1;
    { FStores, not FStore. FStore is documented above as "kept for legacy
      single-store callers" and this was one of them: the declaring type of a
      local/param is routinely in a different --db than the file being edited,
      so a single-store lookup returned an empty item list. }
    { StoresForFile, not FStores: in a file no index owns, the receiver's type
      is declared in that file and nowhere else, so a member list built from the
      configured stores alone came back EMPTY -- measured 0 items after
      'LThing.' on the guard fixture. }
    var Incomplete: Boolean;
    Items:= TLspCompletion.BuildCompletionItems(StoresForFile(Path), Path, Line, Col, Incomplete);
    WrapObj:= TJSONObject.Create;
    WrapObj.AddPair('isIncomplete', TJSONBool.Create(Incomplete));
    WrapObj.AddPair('items' , Items  );
    Reply  .AddPair('result', WrapObj);
    SendMessage(Reply);
  finally
    Reply.Free;
  end; // try
end; // procedure

procedure TLSPServer.HandleSignatureHelp(const AId: TJSONValue; const AParams: TJSONObject);
var
  Reply   : TJSONObject;
  TextDoc : TJSONObject;
  Position: TJSONObject;
  Uri     : string     ;
  Path    : string     ;
  Line    : Integer    ;
  Col     : Integer    ;
  SigHelp : TJSONObject;
begin
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);
    if (FStore = nil) or (AParams = nil) then
      Exit;
    TextDoc := AParams.GetValue('textDocument') as TJSONObject;
    Position:= AParams.GetValue('position'    ) as TJSONObject;
    if (TextDoc = nil) or (Position = nil) then
      Exit;
    Uri:= TextDoc.GetValue('uri').Value;
    Path:= FileFromUri(Uri);
    // LSP positions are 0-based; signatureHelp builder uses 1-based.
    Line:= StrToIntDef(Position.GetValue('line'     ).Value, 0) + 1;
    Col := StrToIntDef(Position.GetValue('character').Value, 0) + 1;
    SigHelp:= TLspCompletion.BuildSignatureHelp(FStore, Path, Line, Col);
    if SigHelp <> nil then Reply.AddPair('result', SigHelp)
    else Reply.AddPair('result', TJSONNull.Create);
    SendMessage(Reply);
  finally
    Reply.Free;
  end; // try
end; // procedure

{ True when the request's context.only names AKind or a parent of it ('source'
  covers 'source.removeUnusedImports'). No `only` = an ordinary light-bulb request. }
function CodeActionKindRequested(const AContext: TJSONObject; const AKind: string): Boolean;
begin
  Result:= False;
  if (AContext = nil) or (AContext.GetValue('only') is not TJSONArray) then Exit;
  for var V: TJSONValue in TJSONArray(AContext.GetValue('only')) do
    if SameText(V.Value, AKind) or StartsText(V.Value + '.', AKind) then Exit(True);
end;

{ Position of a TextEdit as one comparable number; AEnd picks range.end over range.start. }
function FixEditKey(const AEdit: TJSONObject; AEnd: Boolean): Int64;
begin
  Result:= 0;
  var Side: string:= if AEnd then 'end' else 'start';
  var L: Integer;
  var C: Integer;
  if AEdit.TryGetValue<Integer>('range.' + Side + '.line', L) and AEdit.TryGetValue<Integer>('range.' + Side + '.character', C) then
    Result:= Int64(L) * EDIT_KEY_STRIDE + C;
end;

{ The TextEdit array of a fix action's WorkspaceEdit (not owned) and the URI it targets. }
function FixActionEdits(const AAction: TJSONValue; out AUri: string): TJSONArray;
begin
  Result:= nil;
  AUri:= '';
  var Edit: TJSONValue:= TJSONObject(AAction).GetValue('edit');
  if Edit is not TJSONObject then Exit;
  var Changes: TJSONValue:= TJSONObject(Edit).GetValue('changes');
  if (Changes is not TJSONObject) or (TJSONObject(Changes).Count = 0) then Exit;
  AUri:= TJSONObject(Changes).Pairs[0].JsonString.Value;
  if TJSONObject(Changes).Pairs[0].JsonValue is TJSONArray then Result:= TJSONArray(TJSONObject(Changes).Pairs[0].JsonValue);
end;

{ 1.52 VSFIX: the "fix all" code actions, merged from the per-finding "Fix: <rule>" actions of the
  WHOLE file (AFileFix) -- the client's context.diagnostics is range-filtered, so it cannot be the source.
  AHitFix = the per-finding actions of the requested range. Offers, only when AHitFix is not empty or
  AOnlyFixAll (the client asked for the source kind):
    "drag-lint: fix all <rule> in file" (quickfix) for each hit rule the file holds 2+ times;
    "drag-lint: fix all fixable in file" (source.fixAll.drag-lint).
  A possible fix (its title ends with POSSIBLE_FIX_NOTE) is in none of them, as in a --fix --apply batch.
  Overlapping edits are dropped, first wins. Caller owns the returned array. }
function BuildFixAllActions(const AFileFix, AHitFix: TJSONArray; AOnlyFixAll: Boolean): TJSONArray;

  function MergedAction(const ATitle, AKind, ARuleTitle: string): TJSONObject;
  var
    Picked: TList<TJSONObject>;
    Uri   : string;
  begin
    Result:= nil;
    Picked:= TList<TJSONObject>.Create; { elements belong to AFileFix }
    try
      for var A: TJSONValue in AFileFix do
      begin
        var Title: string;
        if A.TryGetValue<string>('title', Title) and EndsStr(POSSIBLE_FIX_NOTE, Title) then Continue;
        if (ARuleTitle <> '') and not (A.TryGetValue<string>('title', Title) and (Title = ARuleTitle)) then Continue;
        var ActUri: string;
        var Edits: TJSONArray:= FixActionEdits(A, ActUri);
        if Edits = nil then Continue;
        Uri:= ActUri;
        for var E: TJSONValue in Edits do
          if E is TJSONObject then
          begin
            var At: Integer:= 0;
            while (At < Picked.Count) and (FixEditKey(Picked[At], False) <= FixEditKey(TJSONObject(E), False)) do Inc(At);
            Picked.Insert(At, TJSONObject(E));
          end;
      end;
      if Picked.Count = 0 then Exit;
      var Merged: TJSONArray:= TJSONArray.Create;
      var LastEnd: Int64:= -1;
      for var E: TJSONObject in Picked do
      begin
        if FixEditKey(E, False) < LastEnd then Continue; { overlaps the edit before it }
        Merged.AddElement(E.Clone as TJSONValue);
        LastEnd:= FixEditKey(E, True);
      end;
      var Changes: TJSONObject:= TJSONObject.Create;
      Changes.AddPair(Uri, Merged);
      var WEdit: TJSONObject:= TJSONObject.Create;
      WEdit.AddPair('changes', Changes);
      Result:= TJSONObject.Create;
      Result.AddPair('title', ATitle);
      Result.AddPair('kind' , AKind);
      Result.AddPair('edit' , WEdit);
    finally
      Picked.Free;
    end;
  end;

begin
  Result:= TJSONArray.Create;
  if (AFileFix = nil) or (AFileFix.Count = 0) then Exit;
  if ((AHitFix = nil) or (AHitFix.Count = 0)) and not AOnlyFixAll then Exit;
  var Seen: TStringList:= TStringList.Create;
  try
    if AHitFix <> nil then
      for var H: TJSONValue in AHitFix do
      begin
        var HitTitle: string;
        if not H.TryGetValue<string>('title', HitTitle) or (Seen.IndexOf(HitTitle) >= 0) then Continue;
        Seen.Add(HitTitle);
        var InFile: Integer:= 0;
        for var A: TJSONValue in AFileFix do
        begin
          var Title: string;
          if A.TryGetValue<string>('title', Title) and (Title = HitTitle) then Inc(InFile);
        end;
        if InFile < 2 then Continue;
        var RuleAll: TJSONObject:= MergedAction('drag-lint: fix all ' + Copy(HitTitle, Length(FIX_TITLE_PREFIX) + 1, MaxInt) + ' in file', 'quickfix', HitTitle);
        if RuleAll <> nil then Result.AddElement(RuleAll);
      end;
  finally
    Seen.Free;
  end;
  var FixAll: TJSONObject:= MergedAction('drag-lint: fix all fixable in file', FIX_ALL_KIND, '');
  if FixAll <> nil then Result.AddElement(FixAll);
end;
function TLSPServer.BuildRemoveUnusedSourceAction(const APath, ABufferText: string): TJSONObject;
begin
  Result:= nil;
  var Owner: ISymbolStore:= nil;
  for var St: ISymbolStore in FStores do
    if (St <> nil) and (St.FindFileIdByPath(APath) > 0) then
    begin
      Owner:= St;
      Break;
    end;
  var Gate: TDropGate:= TUsesOnSave.ComputeDropGate(Owner, APath, ABufferText);
  Writeln(ErrOutput, Format('drag-lint LSP: uses-on-save: drop gate buffer=%s fresh=%s directive=%s (%s)',
    [BoolToStr(Gate.BufferMatchesIndex, True), BoolToStr(Gate.IndexFresh, True), BoolToStr(Gate.UsesClauseHasDirective, True), APath]));
  if not (Gate.BufferMatchesIndex and Gate.IndexFresh) then Exit;
  var LintJson: string;
  if not RunFullRulesLint(APath, LintJson, UNUSED_UNIT_RULE) then Exit;
  { D3: an entry of a clause holding a {$ directive is never removed silently }
  var Keep: TArray<TLintFinding>:= nil;
  for var F: TLintFinding in TUsesOnSave.UnusedFindingsFromLintJson(LintJson, APath) do
    if TUsesOnSave.UsesClauseHasDirectiveAt(ABufferText, F.StartLine) then
      Writeln(ErrOutput, Format('drag-lint LSP: uses-on-save: drop gate buffer=True fresh=True directive=True (%s:%d)', [APath, F.StartLine]))
    else if not SameText(F.Severity, 'warning') then
      Continue { info = the unit HAS an initialization section: linked for its side effect, never removed silently }
    else if TUsesOnSave.RemoveUnusedEntries(APath, ABufferText, [F]) = ABufferText then
      Continue { the fixer declines it (initialization-section tier, a layout it does not edit) }
    else
      Keep:= Keep + [F];
  if Length(Keep) = 0 then Exit;
  var FileUri: string:= FileToUri(APath);
  var Edit: TJSONObject:= TUsesOnSave.TextChangeEdit(FileUri, ABufferText, TUsesOnSave.RemoveUnusedEntries(APath, ABufferText, Keep));
  if Edit = nil then Exit;
  var Diags: TJSONArray:= TJSONArray.Create;
  try
    for var F: TLintFinding in Keep do Diags.AddElement(TUsesOnSave.DiagnosticOfFinding(F));
    Result:= TUsesOnSave.RemoveUnusedImportAction(Diags, Edit, Gate);
  finally
    Diags.Free;
    Edit.Free;
  end;
end;

{ An editor shows the actions in this order and a one-key fix applies the first one. So the repairs lead, then the actions
  that only hide a finding: 'Mark as reviewed' and, last, 'disable <rule> in this unit / project'
  (v152 BK-VSHOVER B43, 2.13 LSP313). Stable: the actions of one group keep their order. }
procedure MoveHidingActionsLast(const AActions: TJSONArray);

  procedure MoveLast(const AHides: TFunc<TJSONObject, Boolean>);
  begin
    var Moved: TArray<TJSONValue>:= [];
    for var I: Integer:= AActions.Count - 1 downto 0 do
      if (AActions.Items[I] is TJSONObject) and AHides(TJSONObject(AActions.Items[I])) then Moved:= [AActions.Remove(I)] + Moved;
    for var V: TJSONValue in Moved do AActions.AddElement(V);
  end;

begin
  MoveLast(function(AAction: TJSONObject): Boolean begin Result:= StartsStr(REVIEW_ACTION_TITLE, AAction.GetValue<string>('title', '')); end);
  MoveLast(function(AAction: TJSONObject): Boolean begin Result:= AAction.GetValue<string>('command.command', '') = 'drag-lint.disableRule'; end);
end;

{ An editor that asks for other kinds than quick fixes (context.only, `source.fixAll` at a save) may apply all it gets: the
  actions that only hide a finding are not in that answer. The repairs stay. }
procedure DropHidingActionsNotAskedFor(const AActions: TJSONArray; const AContext: TJSONObject);
begin
  if (AContext = nil) or (AContext.GetValue('only') is not TJSONArray) or (TJSONArray(AContext.GetValue('only')).Count = 0) then Exit;
  if CodeActionKindRequested(AContext, 'quickfix') then Exit;
  for var I: Integer:= AActions.Count - 1 downto 0 do
    if StartsStr(REVIEW_ACTION_TITLE, AActions.Items[I].GetValue<string>('title', ''))
      or (AActions.Items[I].GetValue<string>('command.command', '') = 'drag-lint.disableRule') then AActions.Remove(I).Free;
end;

procedure TLSPServer.HandleCodeAction(const AId: TJSONValue; const AParams: TJSONObject);
var
  Reply    : TJSONObject;
  TextDoc  : TJSONObject;
  RangeObj : TJSONObject;
  StartPos : TJSONObject;
  EndPos   : TJSONObject;
  Uri      : string     ;
  Path     : string     ;
  StartLine: Integer    ;
  StartCol : Integer    ;
  EndLine  : Integer    ;
  EndCol   : Integer    ;
  Context  : TJSONObject;
  Diags    : TJSONArray ;
  Actions  : TJSONArray ;
begin
  Reply:= TJSONObject.Create;
  try
    Reply.AddPair('jsonrpc', '2.0');
    if AId <> nil then Reply.AddPair('id', AId.Clone as TJSONValue);

    if (AParams = nil) then
    begin
      Reply.AddPair('result', TJSONNull.Create);
      SendMessage(Reply);
      Exit;
    end;

    TextDoc := AParams.GetValue('textDocument') as TJSONObject;
    RangeObj:= AParams.GetValue('range'        ) as TJSONObject;
    Context := AParams.GetValue('context'      ) as TJSONObject;

    if (TextDoc = nil) or (RangeObj = nil) then
    begin
      Reply.AddPair('result', TJSONNull.Create);
      SendMessage(Reply);
      Exit;
    end;

    Uri:= TextDoc.GetValue('uri').Value;
    Path:= FileFromUri(Uri);

    { Extract range: LSP uses 0-based lines and characters; our builder uses 1-based. }
    StartPos:= RangeObj.GetValue('start') as TJSONObject;
    EndPos  := RangeObj.GetValue('end'  ) as TJSONObject;

    if (StartPos = nil) or (EndPos = nil) then
    begin
      Reply.AddPair('result', TJSONNull.Create);
      SendMessage(Reply);
      Exit;
    end;

    StartLine:= StrToIntDef(StartPos.GetValue('line'     ).Value, 0) + 1;
    StartCol := StrToIntDef(StartPos.GetValue('character').Value, 0) + 1;
    EndLine  := StrToIntDef(EndPos  .GetValue('line'     ).Value, 0) + 1;
    EndCol   := StrToIntDef(EndPos  .GetValue('character').Value, 0) + 1;

    { Get diagnostics from context if provided; otherwise build them. }
    Diags:= if (Context <> nil) and (Context.GetValue('diagnostics') is TJSONArray) then Context.GetValue('diagnostics') as TJSONArray else TLspCompletion.BuildDiagnostics(EnsureLinter, Path, FStore);

    try
      { Build code actions for the given range and diagnostics. }
      Actions:= TLspCompletion.BuildCodeActions(Path, StartLine, StartCol, EndLine, EndCol, Diags);
      { unit-missing-from-uses quick-fixes, recomputed from the stores rather than read
        from the client's copy (a client may drop diagnostic data), placed first. }
      var MuDiags: TJSONArray:= TLspCompletion.BuildMissingUsesDiagnostics(Path, StoresForFile(Path));
      try
        var MuActs: TJSONArray:= TLspCompletion.BuildMissingUsesActions(Path, StartLine, EndLine, MuDiags);
        try
          for var J:= 0 to Actions.Count - 1 do MuActs.AddElement(Actions.Items[J].Clone as TJSONValue);
          Actions.Free;
          Actions:= MuActs;
          MuActs := nil;
        finally
          MuActs.Free;
        end;
      finally
        MuDiags.Free;
      end;
      { Auto uses on save: the removal quickfix edits the buffer the user is
        looking at; the silent source.removeUnusedImports action is built only
        when the client asks for that kind (context.only) -- it spawns a child
        lint, which a light-bulb request must not pay for. }
      var FromOverlay: Boolean;
      var BufBytes: TBytes:= TLiveDocuments.ReadBytes(Path, FromOverlay);
      { the text of an open editor is UTF-8, a file on disk has its own page }
      var BufText: string:= if FromOverlay then TEncoding.UTF8.GetString(BufBytes) else TSourceFile.DecodeText(BufBytes, Path);
      var FileUri: string:= FileToUri(Path);
      var RmQuick: TJSONArray:= TUsesOnSave.RemoveUnusedQuickfixes(Path, FileUri, BufText, Diags, StartLine, EndLine);
      try
        for var J:= 0 to RmQuick.Count - 1 do Actions.AddElement(RmQuick.Items[J].Clone as TJSONValue);
      finally
        RmQuick.Free;
      end;
      if CodeActionKindRequested(Context, KINDS_ON_SAVE[1]) then
      begin
        var RmSrc: TJSONObject:= BuildRemoveUnusedSourceAction(Path, BufText);
        if RmSrc <> nil then Actions.AddElement(RmSrc);
      end;
      var FixActs: TJSONArray:= TLspCompletion.BuildFixActions(Path, StartLine, EndLine, Diags);
      try
        for var J:= 0 to FixActs.Count - 1 do Actions.AddElement(FixActs.Items[J].Clone as TJSONValue);
        { 1.52 VSFIX: "fix all" actions. Offered when the range hits a fixable finding or the client asks for
        source.fixAll; they need the FILE's findings, which the range-filtered context cannot give: the
        set last published (cached by PublishDiagnostics, so no child lint runs here). A stale cached
        span is dropped by BuildFixActions' ExpectText guard. }
        var AskedFixAll: Boolean:= CodeActionKindRequested(Context, FIX_ALL_KIND);
        var CachedJson: string;
        if ((FixActs.Count > 0) or AskedFixAll) and FFixDiags.TryGetValue(LowerCase(Path), CachedJson) then
        begin
          var FileDiags: TJSONValue:= TJSONObject.ParseJSONValue(CachedJson);
          try
            if FileDiags is TJSONArray then
            begin
              var FileFix: TJSONArray:= TLspCompletion.BuildFixActions(Path, 1, MaxInt, TJSONArray(FileDiags));
              try
                var AllActs: TJSONArray:= BuildFixAllActions(FileFix, FixActs, AskedFixAll);
                try
                  for var J:= 0 to AllActs.Count - 1 do Actions.AddElement(AllActs.Items[J].Clone as TJSONValue);
                finally
                  AllActs.Free;
                end;
              finally
                FileFix.Free;
              end;
            end;
          finally
            FileDiags.Free;
          end;
        end;
      finally
        FixActs.Free;
      end;
      MoveHidingActionsLast(Actions);
      DropHidingActionsNotAskedFor(Actions, Context);
      Reply.AddPair('result', Actions);
    finally
      if Context = nil then Diags.Free; { only free if we built it; context owns it }
    end;

    SendMessage(Reply);
  finally
    Reply.Free;
  end; // try
end; // procedure

procedure TLSPServer.HandleDidOpenOrSave(const AParams: TJSONObject);
var
  TextDoc  : TJSONObject;
  Uri      : string     ;
  Path     : string     ;
begin
  if AParams = nil then Exit;
  TextDoc:= AParams.GetValue('textDocument') as TJSONObject;
  if TextDoc = nil then Exit;
  Uri:= TextDoc.GetValue('uri').Value;
  Path:= FileFromUri(Uri);
  { LSP-1 CORE: announce the file's context (status bar) and its notices once. }
  FLastOpenPath:= Path;
  { An open or a save is one explicit event, not a hover burst: re-check a file without a project at once. Within
    LSP_CTX_RECHECK_MS of the last check the answer stayed "no project" until some later request. }
  var Ctx: TCtxEntry;
  if FCtxCache.TryGetValue(LowerCase(Path), Ctx) and (Ctx.Ctx.Project = '') then
  begin
    Ctx.Checked:= 0;
    FCtxCache.AddOrSetValue(LowerCase(Path), Ctx);
  end;
  StoresForFile(Path);
  QueueContextNotification(Path);
  { v(live-buffer): didOpen carries the buffer's text, and didSave may. Seed the
    overlay from it so the very first hover in a session is buffer-accurate
    without waiting for an edit. On didSave WITHOUT text the buffer now equals
    disk, so the stale overlay must go -- keeping it would pin the pre-save text
    and re-create the same blindness in the opposite direction. }
  var OpenText: TJSONValue:= TextDoc.GetValue('text');
  if (OpenText <> nil) and (OpenText is not TJSONNull) then
    TLiveDocuments.SetText(Path, OpenText.Value)
  else
    TLiveDocuments.Remove(Path);
  FOpenDocs.AddOrSetValue(LowerCase(Path), Uri);
  PublishDiagnostics(Uri, Path);
end; // procedure

function TLSPServer.OwnFindings(const APath: string; const AGate: TTargetRuleGate): TJSONArray;
begin
  { 2.3 G1LSPSRC23: the IF-directive names of THIS file resolve in its own project's units, not in whatever source
    the startup DB list or the previous file left process-wide; restored right after the lint. }
  var UnitScope: IInterface:= if Assigned(FLintUnitScope) then FLintUnitScope(APath, DbSetFor(APath, FileContext(APath))) else nil;  // dl:ok write-only-local@5831 -- REVIEWED 2026-12-21 G1LSPSRC23: scope guard -- the nil assignment in finally releases it, which restores the startup used-unit source
  try
    // v0.26: pass FStore so compiler_findings are merged into publishDiagnostics.
    Result:= TLspCompletion.BuildDiagnostics(EnsureLinter, APath, FStore, AGate);
  finally
    UnitScope:= nil;
  end;
end;

procedure TLSPServer.PublishDiagnostics(const AUri, APath: string);
begin
  { 1.38: the file's target compiler gates its lint findings (startup > config > context). }
  var TargetErr: string;
  var Gate: TTargetRuleGate:= TargetGateFor(APath, FileContext(APath), TargetErr);
  FPublishedTarget.AddOrSetValue(LowerCase(APath), Gate.Target);
  { unit-missing-from-uses needs the file's project store AND the platform library
    (StoresForFile), which BuildDiagnostics' single store cannot give it; built here,
    with the uses edits as data for the codeAction. Replaces any copy the --full-rules
    child produced (that one carries no data). }
  var MissingUses: TJSONArray:= nil;
  var MissingLines: TArray<string>;
  var Own: TJSONArray:= nil; { shown at once; the full set replaces it }
  var Key: string:= LowerCase(APath);
  var Lines: TArray<string>:= SavedLines(APath); { the checks read the file on disk }
  try
    if not FFullRules then
    begin
      Own:= OwnFindings(APath, Gate);
      MissingLines:= TLiveDocuments.ReadLines(APath);
      MissingUses:= TLspCompletion.BuildMissingUsesDiagnostics(APath, StoresForFile(APath));
      SendFindings(AUri, APath, Own.Clone as TJSONArray, MissingUses, Lines, MissingLines);
      Exit;
    end;
    { 2.15: the last full answer stays, at its lines in this text, until the new one is there (DRagLint.LSP.HeldFindings has the rules) }
    var CheckedWith: string:= LowerCase(DbSetFor(APath, FileContext(APath)).ProjectDb) + '|' + IntToStr(Gate.Target);
    var Held: THeldFindings;
    if not FHeld.TryGetValue(Key, Held) or (Held.Context <> CheckedWith) then Held:= Default(THeldFindings);
    { 2.10: the full set takes minutes on a large unit. The server's own findings are made and shown while the child works;
      until 2.9 they were made first and thrown away unseen. }
    var Started: UInt64:= GetTickCount64;
    var LintJson: string;
    var Full: TJSONArray:= nil;
    var ShowOwn: TProc:=
      procedure
      begin
        Own:= OwnFindings(APath, Gate);
        MissingLines:= TLiveDocuments.ReadLines(APath);
        MissingUses:= TLspCompletion.BuildMissingUsesDiagnostics(APath, StoresForFile(APath));
        SendFindings(AUri, APath, if Held.Shown = '' then Own.Clone as TJSONArray else Held.Meanwhile(Own, Lines), MissingUses, Lines, MissingLines);
      end;
    if RunFullRulesLint(APath, LintJson, '', ShowOwn) then Full:= TLspCompletion.DiagnosticsFromLintJson(LintJson);
    if Own = nil then ShowOwn(); { the child did not start }
    if Full <> nil then
    begin
      SendFormFindings(APath, LintJson);
      { C1: replace the lint subset (every source='drag-lint' entry) by the full
        `lint --json` set; the store's compiler findings (source='dcc') stay. }
      var Quick: string:= Own.ToJSON;
      for var K:= Own.Count - 1 downto 0 do
        if SameText((Own[K] as TJSONObject).GetValue<string>('source', ''), 'drag-lint') then
          Own.Remove(K).Free;
      for var J:= 0 to Full.Count - 1 do
        if not Gate.Drops((Full.Items[J] as TJSONObject).GetValue<string>('code', '')) then { 1.38 }
          Own.AddElement(Full[J].Clone as TJSONValue);
      Full.Free;
      SendFindings(AUri, APath, Own.Clone as TJSONArray, MissingUses, Lines, MissingLines);
      { only what an editor has open is held, and only when it is sure which text was checked }
      if FOpenDocs.ContainsKey(Key) and (Lines <> nil) and TLineMap.Between(Lines, SavedLines(APath)).Same then
      begin
        Held.Shown  := Own.ToJSON;
        Held.Own    := Quick;
        Held.Text   := Lines;
        Held.Context:= CheckedWith;
        FHeld.AddOrSetValue(Key, Held);
      end
      else
        FHeld.Remove(Key);
    end
    else if FFullRulesSuperseded then
      Writeln(ErrOutput, 'drag-lint lsp: full-rules superseded by a newer save or the closing, result discarded: ', APath)
    else
    begin
      Writeln(ErrOutput, 'drag-lint lsp: full-rules fallback to the subset (stalled, failed run or invalid JSON): ', APath);
      FHeld.Remove(Key); { nothing newer comes: what is known is the quick check }
      Own.AddElement(TLspCompletion.FullCheckMissing);
      SendFindings(AUri, APath, Own.Clone as TJSONArray, MissingUses, Lines, MissingLines);
    end;
    Writeln(ErrOutput, Format('drag-lint lsp: full-rules %s %d ms %d findings', [APath, GetTickCount64 - Started, Own.Count]));
  finally
    Own.Free;
    MissingUses.Free;
  end;
end;

function TLSPServer.EditorLines(const APath: string): TArray<string>;
begin
  Result:= nil;
  var Found: Boolean:= False;
  for var Msg: TJSONObject in FDeferred do
  begin
    var Uri, Text: string;
    var Changes: TJSONArray;
    if (Msg.GetValue<string>('method', '') <> 'textDocument/didChange') or not Msg.TryGetValue<string>('params.textDocument.uri', Uri) or
       not SameText(FileFromUri(Uri), APath) then Continue;
    if not Msg.TryGetValue<TJSONArray>('params.contentChanges', Changes) or (Changes.Count = 0) then Continue;
    var Last: TJSONValue:= Changes[Changes.Count - 1];
    if (Last.FindValue('range') <> nil) or not Last.TryGetValue<string>('text', Text) then Continue; { as HandleDidChange: only a whole text counts }
    Result:= TextLines(Text);
    Found:= True;
  end;
  if not Found then Result:= TLiveDocuments.ReadLines(APath);
end;

procedure TLSPServer.SendFindings(const AUri, APath: string; ADiags, AMissing: TJSONArray; const ALines, AMissingLines: TArray<string>);
begin
  var Now_: TArray<string>:= EditorLines(APath);
  var Map: TLineMap:= TLineMap.Between(ALines, Now_);
  for var K:= ADiags.Count - 1 downto 0 do
    if SameText((ADiags[K] as TJSONObject).GetValue<string>('code', ''), MISSING_USES_RULE) then
      ADiags.Remove(K).Free;
  if (ALines <> nil) and not Map.Same then
  begin
    for var K:= 1 to ADiags.Count do
    begin
      var Item: TJSONObject:= ADiags.Remove(0) as TJSONObject;
      var One: TJSONObject:= MovedFinding(Item, Map);
      Item.Free;
      if One <> nil then ADiags.AddElement(One);
    end;
  end;
  Map:= TLineMap.Between(AMissingLines, Now_);
  for var Missing: TJSONValue in AMissing do
  begin
    var One: TJSONObject:= MovedFinding(Missing as TJSONObject, Map);
    if One <> nil then ADiags.AddElement(One);
  end;
  { No store owns the file (e.g. another worktree's copy): its findings are not backed by
    a project index, so say so in the source tag. Owned files keep 'drag-lint'. }
  if not AnyStoreOwns(APath) then
    for var LItem in ADiags do
      if SameText((LItem as TJSONObject).GetValue<string>('source', ''), 'drag-lint') then
      begin
        (LItem as TJSONObject).RemovePair('source').Free;
        (LItem as TJSONObject).AddPair('source', 'drag-lint (unowned)');
      end;
  { 2.4 IDESETTINGS24: LoadForIde ignores an unreadable _D-RAG\drag-lint-project.json, as the CLI does; say so with
    the CLI's text, once per problem: on stderr and as a window/showMessage warning, the channel ContextNotice uses
    for a file's configuration faults. }
  var SettingsProblem: string:= TProjectSettings.LoadProblem(APath);
  if SettingsProblem = '' then SettingsProblem:= TLspCompletion.ProfileProblem(APath); { 2.10: a profile name that does not exist }
  var SettingsKey: string:= 'settings|' + LowerCase(SettingsProblem);
  if (SettingsProblem <> '') and not FNoticed.ContainsKey(SettingsKey) then
  begin
    FNoticed.Add(SettingsKey, 1);
    Writeln(ErrOutput, SETTINGS_IGNORED_PREFIX, SettingsProblem);
    var WarnParams: TJSONObject:= TJSONObject.Create;
    WarnParams.AddPair('type'   , TJSONNumber.Create(LSP_MSG_TYPE_WARNING));
    WarnParams.AddPair('message', SETTINGS_IGNORED_PREFIX + SettingsProblem);
    QueueNotification('window/showMessage', WarnParams);
  end;
  FFixDiags.AddOrSetValue(LowerCase(APath), ADiags.ToJSON); { 1.52 VSFIX: fix-all reads the file-wide set a range-filtered context cannot give }
  var Notif: TJSONObject:= TJSONObject.Create;
  try
    Notif.AddPair('jsonrpc', '2.0'                            );
    Notif.AddPair('method' , 'textDocument/publishDiagnostics');
    var ParamsObj: TJSONObject:= TJSONObject.Create;
    ParamsObj.AddPair('uri'        , AUri     );
    ParamsObj.AddPair('diagnostics', ADiags   );
    Notif    .AddPair('params'     , ParamsObj);
    SendRawNotification(Notif);
  finally
    Notif.Free;
  end;
end; // procedure

function TLSPServer.NewerSavePending(const AFile: string): Boolean;
begin
  for var Msg: TJSONObject in FDeferred do
  begin
    var Method: string:= if Msg.GetValue('method') <> nil then Msg.GetValue('method').Value else '';
    if (Method <> 'textDocument/didSave') and (Method <> 'textDocument/didOpen') and (Method <> 'textDocument/didClose') then Continue;
    var Params: TJSONObject:= Msg.GetValue('params') as TJSONObject;
    var Doc: TJSONObject:= if Params <> nil then Params.GetValue('textDocument') as TJSONObject else nil;
    if (Doc <> nil) and (Doc.GetValue('uri') <> nil) and SameText(FileFromUri(Doc.GetValue('uri').Value), AFile) then Exit(True);
  end;
  Result:= False;
end; // function

function TLSPServer.WaitFullRulesChild(AProcess, AOut: THandle; ABudget: Cardinal; const AFile: string; ASupersedable: Boolean): Boolean;
var
  Deadline: UInt64    ;
  LastSize: DWORD     ;
  Size    : DWORD     ;
  CpuMark : Int64     ;
  Cpu     : Int64     ;
  CreateT, ExitT, KernelT, UserT: TFileTime;
begin
  FFullRulesSuperseded:= False;
  LastSize:= 0;
  CpuMark := 0;
  Deadline:= GetTickCount64 + ABudget;
  while WaitForSingleObject(AProcess, LSP_FULL_RULES_POLL_MS) <> WAIT_OBJECT_0 do
  begin
    YieldToPendingRequests;
    if ASupersedable and NewerSavePending(AFile) then
    begin
      FFullRulesSuperseded:= True;
      Exit(False);
    end;
    Size:= GetFileSize(AOut, nil);
    if (Size <> INVALID_FILE_SIZE) and (Size > LastSize) then
    begin
      LastSize:= Size;
      Deadline:= GetTickCount64 + ABudget;
    end;
    if GetProcessTimes(AProcess, CreateT, ExitT, KernelT, UserT) then
    begin
      { a FILETIME is the little-endian 64-bit count of 100 ns units }
      Cpu:= PInt64(@UserT)^ + PInt64(@KernelT)^;
      if Cpu - CpuMark >= LSP_FULL_RULES_CPU_PROGRESS_100NS then
      begin
        CpuMark:= Cpu;
        Deadline:= GetTickCount64 + ABudget;
      end;
    end;
    if GetTickCount64 >= Deadline then Exit(False);
  end;
  if ASupersedable then
  begin
    YieldToPendingRequests; { what came since the last look: a newer save makes this answer an old one }
    FFullRulesSuperseded:= NewerSavePending(AFile);
  end;
  Result:= not FFullRulesSuperseded;
end; // function

function TLSPServer.RunFullRulesLint(const AFile: string; out AJson: string; const ARule: string; const AMeanwhile: TProc): Boolean;
var
  Sa      : TSecurityAttributes;
  TmpPath : string;
  HOut    : THandle;
  HNul    : THandle;
  Si      : TStartupInfo;
  Pi      : TProcessInformation;
  Cmd     : string;
  ChildExe: string;
  ExitCode: DWORD;
begin
  Result:= False;
  AJson:= '';
  if AFile = '' then Exit;
  { LSP C12: the FIRST store that owns the file is the one the child lint picks
    (it walks the same --db list in this order), so it alone decides the budget. }
  var OwningDb: string:= '';
  for var I:= 0 to High(FStores) do
    if FStores[I].FindFileIdByPath(AFile) > 0 then
    begin
      if I <= High(FStorePaths) then OwningDb:= FStorePaths[I];
      Break;
    end;
  { Owner ruling D1 (like the IDE): the child lints against the ACTIVE context's
    DB set -- its project DB + its platform's library -- exactly the set hover
    uses (DbSetFor), never every store opened at startup. No active project DB
    (a loose or unowned file) keeps the startup list. }
  var ChildDbs: TArray<string>;
  var CtxDbs: TLspDbSet:= DbSetFor(AFile, FileContext(AFile));
  if CtxDbs.ProjectDb <> '' then
  begin
    ChildDbs:= [CtxDbs.ProjectDb, CtxDbs.LibraryDb];
    OwningDb:= CtxDbs.ProjectDb;
  end
  else ChildDbs:= FStorePaths;
  var Budget: Cardinal:= LintChildTimeoutMs(OwningDb);
  TmpPath:= TPath.GetTempFileName;
  FillChar(Sa, SizeOf(Sa), 0);
  Sa.nLength       := SizeOf(Sa);
  Sa.bInheritHandle:= True;
  HOut:= CreateFile(PChar(TmpPath), GENERIC_WRITE, FILE_SHARE_READ, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  HNul:= CreateFile('NUL', GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  try
    if (HOut = INVALID_HANDLE_VALUE) or (HNul = INVALID_HANDLE_VALUE) then Exit;
    FillChar(Si, SizeOf(Si), 0);
    Si.cb         := SizeOf(Si);
    Si.dwFlags    := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
    Si.wShowWindow:= SW_HIDE;
    Si.hStdInput  := HNul;
    Si.hStdOutput := HOut;
    Si.hStdError  := HNul;
    { I1: hand the child the server's OWN index list so it resolves the same stores
      (used-unit-not-resolvable and friends need them). }
    { TEST-ONLY override: run_lsp_full_rules_guard substitutes a stub child
      (timeout, bad JSON) through this variable; it is never set in production. }
    ChildExe:= GetEnvironmentVariable('DRAGLINT_FULLRULES_CHILD_EXE');
    if ChildExe = '' then ChildExe:= ParamStr(0);
    Cmd:= '"' + ChildExe + '" lint "' + StringReplace(AFile, '"', '', [rfReplaceAll]) + '" --json --output-encoding utf8'; { the engine writes 7-bit ASCII by default; the read below is UTF-8 }
    if ARule <> '' then Cmd:= Cmd + ' --rule "' + StringReplace(ARule, '"', '', [rfReplaceAll]) + '"';
    for var DbP in ChildDbs do
      if DbP <> '' then Cmd:= Cmd + ' --db "' + StringReplace(DbP, '"', '', [rfReplaceAll]) + '"';
    { C15: the in-process lint's profile, not a different one; values quoted, a double quote dropped. }
    if FStartProject <> '' then Cmd:= Cmd + ' --project "' + StringReplace(FStartProject, '"', '', [rfReplaceAll]) + '"';
    if FStartPlatform <> '' then Cmd:= Cmd + ' --platform "' + StringReplace(FStartPlatform, '"', '', [rfReplaceAll]) + '"';
    UniqueString(Cmd);
    if not CreateProcessOwnHandles(PChar(ChildExe), PChar(Cmd), CREATE_NO_WINDOW, Si, Pi) then Exit;
    try
      if Assigned(AMeanwhile) then
        try
          AMeanwhile(); { 2.10: what this process can do while the child works }
        except
          TerminateProcess(Pi.hProcess, 1);
          raise;
        end;
      var Ended: Boolean;
      FReadBehind:= ARule = '';
      try
        Ended:= WaitFullRulesChild(Pi.hProcess, HOut, Budget, AFile, ARule = '');
      finally
        FReadBehind:= False;
      end;
      if not Ended then
      begin
        TerminateProcess(Pi.hProcess, 1);
        WaitForSingleObject(Pi.hProcess, LSP_FULL_RULES_REAP_MS);
        Exit;
      end;
      ExitCode:= 1;
      GetExitCodeProcess(Pi.hProcess, ExitCode);
      { lint exits 1 when it REPORTS findings (stdout is the complete array) and 2 when the array is not complete (2.7: a
        rule failed or a file was locked; a notice row in it says so) or, with no array, on an error such as a missing path.
        So exit 0..2 with a JSON array is an answer; anything else falls back to the subset. }
      CloseHandle(HOut);
      HOut:= INVALID_HANDLE_VALUE;
      try
        AJson:= TFile.ReadAllText(TmpPath, TEncoding.UTF8);
      except
        on Exception do AJson:= ''; { never raise out of didSave: the caller falls back to the subset }
      end;
      Result:= (ExitCode <= LINT_EXIT_INCOMPLETE) and AJson.TrimLeft.StartsWith('[');
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    if HOut <> INVALID_HANDLE_VALUE then CloseHandle(HOut);
    if HNul <> INVALID_HANDLE_VALUE then CloseHandle(HNul);
    try
      TFile.Delete(TmpPath);
    except
      on Exception do ; { a leftover temp file is harmless; raising out of didSave is not }  // dl:ok empty-on-handler@17b2 -- v167 LOOPZERO-DL: didSave cleanup of a temp file: a leftover temp file is harmless, raising out of didSave is not
    end;
  end;
end; // function

procedure TLSPServer.HandleDidChange(const AParams: TJSONObject);
{ Full-sync document update. The server advertises TextDocumentSyncKind.Full,
  so a conforming client sends ONE contentChange holding the whole buffer and
  no `range`. A client that ignores that and sends incremental ranges would
  hand us a fragment; applying it as the whole document would be far worse
  than staying on disk, so a change carrying a `range` is REJECTED rather than
  stored, and the overlay is dropped so reads fall back to disk. That is the
  conservative direction: stale-but-coherent beats confidently-wrong. }
var
  TextDoc: TJSONObject;
  Changes: TJSONArray ;
  Path   : string     ;
begin
  if AParams = nil then Exit;
  TextDoc:= AParams.GetValue('textDocument') as TJSONObject;
  if TextDoc = nil then Exit;
  Path:= FileFromUri(TextDoc.GetValue('uri').Value);
  if Path = '' then Exit;

  Changes:= AParams.GetValue('contentChanges') as TJSONArray;
  if (Changes = nil) or (Changes.Count = 0) then Exit;

  { Take the LAST change: a client batching several full-text updates into one
    notification means the final one is the current buffer. }
  var Last: TJSONValue:= Changes.Items[Changes.Count - 1];
  if (Last is not TJSONObject) then Exit;

  if TJSONObject(Last).GetValue('range') <> nil then
  begin
    TLiveDocuments.Remove(Path);
    Exit;
  end;

  var TextVal: TJSONValue:= TJSONObject(Last).GetValue('text');
  if (TextVal = nil) or (TextVal is TJSONNull) then Exit;
  TLiveDocuments.SetText(Path, TextVal.Value);
end; // procedure

procedure TLSPServer.HandleDidClose(const AParams: TJSONObject);
{ The buffer is gone, so disk is authoritative again. Not dropping it here is
  a slow leak that also serves the CLOSED file's last-typed text forever. }
var
  TextDoc: TJSONObject;
begin
  if AParams = nil then Exit;
  TextDoc:= AParams.GetValue('textDocument') as TJSONObject;
  if TextDoc = nil then Exit;
  var ClosedUri: string:= TextDoc.GetValue('uri').Value;
  var ClosedPath: string:= FileFromUri(ClosedUri);
  TLiveDocuments.Remove(ClosedPath);
  TProjectProfileCache.Forget(ClosedPath); // LSP C10: keep the file -> .dproj memo bounded to open files
  FCtxCache.Remove(LowerCase(ClosedPath)); // LSP-1 CORE: same bound for the context memo
  FOpenDocs.Remove(LowerCase(ClosedPath));
  FHeld.Remove(LowerCase(ClosedPath));
  SendFormFindings(ClosedPath, '[]');
  { INBOX-lsp-hover-unindexed-file: the ephemeral index exists only to answer
    hovers in ONE file. Once that buffer is gone it is dead weight holding a
    temp database open, so it is evicted with the overlay and for the same
    reason. }
  if (ClosedPath <> '') and SameText(ClosedPath, FEphemFile) then DropEphemeralStore;
  PublishEmptyDiagnostics(ClosedUri); // stale Problems entries: the client keeps the last publish until told otherwise
end; // procedure

{ The findings the full check of APath has for its form file go to that file; an empty list only takes earlier ones away. }
procedure TLSPServer.SendFormFindings(const APath, AJson: string);
var
  Count: Integer;
begin
  var Notif: TJSONObject:= TLspCompletion.FormFindings(APath, AJson, Count);
  try
    if (Notif = nil) or ((Count = 0) and not FFormShown.ContainsKey(LowerCase(APath))) then Exit;
    if Count > 0 then FFormShown.AddOrSetValue(LowerCase(APath), True) else FFormShown.Remove(LowerCase(APath));
    SendRawNotification(Notif);
  finally
    Notif.Free;
  end;
end;

procedure TLSPServer.PublishEmptyDiagnostics(const AUri: string);
var
  Notif, ParamsObj: TJSONObject;
begin
  Notif:= TJSONObject.Create;
  try
    Notif.AddPair('jsonrpc', '2.0');
    Notif.AddPair('method', 'textDocument/publishDiagnostics');
    ParamsObj:= TJSONObject.Create;
    ParamsObj.AddPair('uri', AUri);
    ParamsObj.AddPair('diagnostics', TJSONArray.Create);
    Notif.AddPair('params', ParamsObj);
    SendRawNotification(Notif);
  finally
    Notif.Free;
  end;
end; // procedure

function IsLintableSource(const APathLower: string): Boolean;
begin
  Result:= APathLower.EndsWith('.pas') or APathLower.EndsWith('.dpr') or APathLower.EndsWith('.dpk');
end; // function

procedure TLSPServer.HandleDidChangeWatchedFiles(const AParams: TJSONObject);
{ A deleted file (e.g. a removed git worktree) is never didClose'd, so without this its
  last diagnostics stay in the client's Problems panel forever. }
const
  FILE_CHANGE_DELETED = 3; // LSP FileChangeType.Deleted
var
  Changes: TJSONArray;
  Item: TJSONValue;
  Entry: TJSONObject;
  DelUri, DelPath, ChgPath: string;
  Seen: TDictionary<string, Boolean>;
begin
  if AParams = nil then Exit;
  Changes:= AParams.GetValue('changes') as TJSONArray;
  if Changes = nil then Exit;
  { A file edited on disk by another tool (an agent) never reaches didChange/didSave, so
    its Problems entries went stale. Created/Changed on a lintable source that the client
    does NOT have open is re-linted from disk; an open file is left alone (the editor
    buffer is authoritative and the client sends didChange when it reloads). The batch is
    de-duplicated and capped, so a burst of writes stays bounded. }
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for Item in Changes do
    begin
      Entry:= Item as TJSONObject;
      if Entry = nil then Continue;
      DelUri:= Entry.GetValue<string>('uri', '');
      if DelUri = '' then Continue;
      DelPath:= FileFromUri(DelUri);
      if Entry.GetValue<Integer>('type', 0) = FILE_CHANGE_DELETED then
      begin
        TLiveDocuments.Remove(DelPath);
        TProjectProfileCache.Forget(DelPath);
        if (DelPath <> '') and SameText(DelPath, FEphemFile) then DropEphemeralStore;
        FHeld.Remove(LowerCase(DelPath));
        SendFormFindings(DelPath, '[]');
        PublishEmptyDiagnostics(DelUri);
        Continue;
      end;
      ChgPath:= LowerCase(DelPath);
      if not IsLintableSource(ChgPath) or FOpenDocs.ContainsKey(ChgPath) or Seen.ContainsKey(ChgPath) then Continue;
      if Seen.Count >= WATCH_REFRESH_MAX then Break;
      Seen.Add(ChgPath, True);
      RefreshFileFromDisk(DelUri);
    end;
  finally
    Seen.Free;
  end;
end; // procedure

procedure TLSPServer.RefreshFileFromDisk(const AUri: string);
var
  Path: string;
begin
  Path:= FileFromUri(AUri);
  if (Path = '') or not TFile.Exists(Path) then
  begin
    PublishEmptyDiagnostics(AUri);
    Exit;
  end;
  TProjectProfileCache.Forget(Path);
  if not FOpenDocs.ContainsKey(LowerCase(Path)) then TLiveDocuments.Remove(Path);
  PublishDiagnostics(AUri, Path);
end; // procedure

procedure TLSPServer.HandleRefreshDiagnostics(const AParams: TJSONObject);
var
  Uris: TJSONArray;
  I, Last: Integer;
begin
  if AParams = nil then Exit;
  Uris:= AParams.GetValue('uris') as TJSONArray;
  if Uris = nil then Exit;
  Last:= Uris.Count;
  if Last > WATCH_REFRESH_MAX then Last:= WATCH_REFRESH_MAX;
  for I:= 0 to Last - 1 do
    RefreshFileFromDisk(Uris.Items[I].Value);
end; // procedure

function TLSPServer.StandDownTaken: Boolean;
begin
  Result:= (FControl <> nil) and FControl.StandDownRequested;
end;

function TLSPServer.ReadMessageGuarded: TJSONObject;
begin
  { The bracket is what tells the control listener that cancelling the main
    thread's synchronous I/O is safe: inside it the pending read is stdin's. }
  if FControl <> nil then FControl.EnterRead;
  try
    Result:= ReadMessage;
  finally
    if FControl <> nil then FControl.LeaveRead;
  end;
end;

function TLSPServer.DispatchMessage(const AMsg: TJSONObject): Boolean;
var
  Method   : string     ;
  Id       : TJSONValue ;
  Params   : TJSONObject;
  ParamsVal: TJSONValue ;
  Feature  : TLspFeature;
begin
  Result:= True;
  Method:= if AMsg.GetValue('method') <> nil then AMsg.GetValue('method').Value else '';
  Id       := AMsg.GetValue('id'    );
  ParamsVal:= AMsg.GetValue('params');
  Params:= if ParamsVal is TJSONObject then TJSONObject(ParamsVal) else nil;

  if Method      = 'initialize' then HandleInitialize(Id, Params)
  else if Method = 'initialized' then
    // notification, no response
  else if Method = 'shutdown' then HandleShutdown(Id)
  else if Method = 'exit' then Result:= False
  else if Method = 'workspace/symbol' then HandleWorkspaceSymbol(Id, Params)
  else if Method = 'textDocument/definition' then HandleDefinition(Id, Params)
  else if Method = 'textDocument/references' then HandleReferences(Id, Params)
  else if Method = 'textDocument/hover' then HandleHover(Id, Params)
  { Custom, hence the vendor prefix: one reply carrying hover markdown, the
    structured model and both caller row sets. An engine that predates it
    answers -32601 through the catch-all below, immediately, so a client can
    detect absence in one round trip instead of waiting for a timeout. }
  else if Method = 'draglint/hoverBundle' then HandleHoverBundle(Id, Params)
  { v152 ASYNC: the deferred hover's announcement and its cancellation. }
  else if Method = DEFER_HOVER_METHOD then HandleDeferHover(Params)
  else if Method = '$/cancelRequest' then HandleHoverCancel(Params)
  else if Method = 'draglint/callerCounts' then HandleCallerCounts(Id, Params)
  else if Method = 'draglint/usages' then HandleUsages(Id, Params)
  else if Method = 'textDocument/completion' then HandleCompletion(Id, Params)
  else if Method = 'textDocument/signatureHelp' then HandleSignatureHelp(Id, Params)
  else if Method = 'textDocument/codeAction' then HandleCodeAction(Id, Params)
  else if Method = 'textDocument/didOpen' then HandleDidOpenOrSave(Params)
  else if Method = 'textDocument/didSave' then HandleDidOpenOrSave(Params)
  else if Method = 'textDocument/didChange' then HandleDidChange(Params)
  else if Method = 'textDocument/didClose' then HandleDidClose(Params)
  else if Method = 'workspace/didChangeWatchedFiles' then HandleDidChangeWatchedFiles(Params)
  else if Method = 'draglint/refreshDiagnostics' then HandleRefreshDiagnostics(Params)
  else if Method = 'workspace/didChangeConfiguration' then HandleDidChangeConfiguration(Params)
  else if (Method = 'workspace/executeCommand') and HandleSetContext(Id, Params) then
    // LSP-1 CORE: draglint.setContext answered; other commands fall through to the feature
  { S0: registered features, tried after every built-in and before the
    catch-all, so an unknown method still answers -32601. }
  else if FFeatureByMethod.TryGetValue(Method, Feature) then
  begin
    { S8: exception isolation. One feature raising answers THIS request with
      -32603 (internal error) and leaves the server alive for the next. }
    CountBegins(if Method = CODE_LENS_METHOD then Id else nil, Params);
    try
      Feature.Handle(FContext, Method, Id, Params);
    except
      on E: ECountStopped do
        if Id <> nil then SendError(Id, LSP_ERR_REQUEST_CANCELLED, E.Message);
      on E: Exception do
      begin
        { stderr only -- stdout is the protocol channel. A notification (Id = nil) has no reply, so this is its only trace. }
        NoteRequestError(E);
        Writeln(ErrOutput, 'drag-lint LSP: feature ', Method, ' raised ', E.ClassName, ': ', E.Message);
        if Id <> nil then SendError(Id, LSP_ERR_INTERNAL, 'internal error in ' + Method + ': ' + E.ClassName + ': ' + E.Message);
      end;
    end;
    CountBegins(nil, nil);
  end
  else if (Id <> nil) and (Method <> '') then SendError(Id, LSP_ERR_METHOD_NOT_FOUND, 'method not found: ' + Method);
end;

procedure TLSPServer.Run;
var
  Msg   : TJSONObject;
  Method: string     ;
begin
  FQueueNotices:= True; { LSP-1 CORE: stdout is ours here (never in proxy mode) }
  while not FShuttingDown do
  begin
    { W3 control channel: a stand-down taken here (after a handler ran while
      the request arrived) ends the loop without another read; one that
      arrives DURING the read is delivered by CancelSynchronousIo, which makes
      ReadMessage return nil -- the EnterRead/LeaveRead bracket is what tells
      the listener that cancelling is safe, i.e. the pending I/O is stdin's and
      not a SQLite page read inside a handler. }
    if StandDownTaken then Break;
    { Yield: what a long request read but did not serve comes first, in
      arrival order; an EOF met during a yield ends the loop once it is drained. }
    Msg:= nil;
    if FDeferred.Count > 0 then Msg:= FDeferred.Dequeue
    else if not FInputEnded then Msg:= ReadMessageGuarded;
    if Msg = nil then Break;
    FWorkLock.Enter; { LSP-1 CORE: a finishing re-index waits for this request }
    try
      Method:= if Msg.GetValue('method') <> nil then Msg.GetValue('method').Value else '';
      if FControl <> nil then FControl.BeginWork(Method);
      BeatBegin(Method); { 1.40 heartbeat: every request is an action; the engine code it runs reports its steps }
      BeginRequestWatch(not MatchText(Method, LSP_EDIT_METHODS)); { 2.7 LOCK27 }
      try
        if not DispatchMessage(Msg) then Break;
      except
        on E: ESourceUnreadable do { a source an edit needs, or a settings file; the message below names it }
        begin
          NoteRequestError(E);
          var FailedId: TJSONValue:= Msg.GetValue('id');
          if Assigned(FailedId) then SendError(FailedId, LSP_ERR_INTERNAL, E.Message);
        end;
      end;
    finally
      if FControl <> nil then FControl.EndWork;
      BeatBegin(''); { idle }
      try
        QueueUnreadFiles;
        FlushPending; { LSP-1 CORE: notices + draglint/context queued by this message }
      finally
        FWorkLock.Leave;
      end;
      Msg.Free;
    end; // try
  end; // while
end; // procedure

initialization
  GShared    := TCriticalSection.Create;
  GSaidStores:= TDictionary<string, Boolean>.Create;

finalization
  GSaidStores.Free;
  GShared.Free;

end.
