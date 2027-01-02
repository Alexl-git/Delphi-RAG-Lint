unit DRagLint.Core.Indexer;

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Hash
  , System.DateUtils
  , System.Diagnostics          { v0.85: per-phase indexing profiler (DRAGLINT_PROFILE) }
  , System  .Generics.Collections
  , System.SyncObjs             { 1.71 PARWALK: TEvent }
  , DRagLint.Core    .Model
  , DRagLint.Core    .Interfaces
  , DRagLint.Core.IndexPages    { 2.13: the code page of each file }
  , DRagLint.Index   .IgnoreFiles
  , DRagLint.Index.NonUnit      { 2.5 LIBNONUNIT25: script samples, templates, include fragments; 2.14: TLeftOutCounts }
  , DRagLint.Preprocess.Types   { TDefineProfile }
  , TreeSitter                  { 1.56 EXT-S: TTSNode in TRoutineFactsCtx }
  , DRagLint.Doc.SymbolFacts    { v(ADP2 T2): TSymbolFactsAnalyzer, the index-time symbol_facts pass; v23: FIELD_RW_CAP + JoinCappedDisplay travel with it so the facts-inherited post-pass re-joins by the SAME cap rule the parse-time string used; 1.71: TSymbolFactsPending in TFileExtract, TUiTouch in THeldUiFacts }
  ;

type
  /// <summary>v23: one analysed routine's candidates for the facts-inherited
  /// post-pass. Strings are interned per run (see TIndexer.Intern) so a
  /// 500k-routine library holds each identifier once.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile.StoreRoutine (DRagLint.Core.Indexer.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THeldFieldFacts = record
    SymbolId  : Int64;
    ClassId   : Int64;
    OwnReads  : TArray<string>;
    OwnWrites : TArray<string>;
    HeldReads : TArray<string>;
    HeldWrites: TArray<string>;
    FilePath  : string; { 1.52.3 INCR-BASEFIELD: the file the routine was parsed from }
  end;

  /// <summary>1.71: one analysed routine whose UI affinity waits for the end of the walk: whether a
  /// declared type is a UI class depends on classes of other files. Strings are interned per run.</summary>
  /// <remarks>Held by TIndexer.FHeldUi; decided by TIndexer.ApplyUiAffinity. A value type.</remarks>
  THeldUiFacts = record
    SymbolId: Int64           ;
    Touches : TArray<TUiTouch>;
  end;

  /// <summary>152c RINC2: the progress / DIAG report of an include file whose parse has a tree
  /// error, held by a folder walk until every host of the walk has stored its include sites.</summary>
  /// <remarks>
  /// Owned by TIndexer (FDeferredIncs); a value type, no lifetime.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDeferredIncReport = record
    Path   : string        ;
    Symbols: Integer       ;
    Refs   : Integer       ;
    Diags  : TArray<string>;
  end;

  /// <summary>1.52 EXTINC (owner ruling B9i): one inclusion of an include met while a host was
  /// parsed this run -- the host and the include's bytes as the host's preprocess left them.</summary>
  /// <remarks>
  /// A value type held in TIndexer.FIncContexts.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.CollectIncVariants (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RememberIncludeSites (DRagLint.Core.Indexer.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIncInclusion = record
    HostPath: string;
    Bytes   : TBytes;
    IfNames : TArray<TPPIfName>; { 2.13: the declarations its IFs name under this host }
    Section : string;            { 2.16: TPPIncludeSite.Section }
  end;

  /// <summary>1.52 EXTINC: one DISTINCT define context of an include -- its bytes, their SHA-256
  /// and every host whose inclusion produced them (the include is parsed once per context).</summary>
  /// <remarks>
  /// A value type; built per include parse by TIndexer.CollectIncVariants.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.IncVariantHosts (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.ParseIncVariants (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.CollectIncVariants (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.CollectIncVariants.AddCtx (DRagLint.Core.Indexer.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIncVariantCtx = record
    Bytes: TBytes;
    Sha  : string;
    Hosts: TArray<string>;
    IfNames: TArray<TPPIfName>; { 2.13: part of Sha: hosts of one context name the same declarations }
    Section: string;            { 2.16: part of Sha: TPPIncludeSite.Section }
  end;

  /// <summary>1.65 EXT165-STORE: one place where the host's parse bytes carry a same-length patch in
  /// place of an include directive.</summary>
  /// <remarks>A value type, internal to the indexer (see INCLUDE PATCH SPOTS in the implementation).</remarks>
  TIncPatchSpot = record
    Line       : Integer;
    ColFrom    : Integer; { 1-based character column of the directive's first byte }
    ColTo      : Integer; { exclusive }
    Placeholder: Boolean; { True: the DLINC identifier; False: a '0' expression fill }
  end;

  /// <summary>1.56 (lane EXT-S): what a routine-facts hook is told about ONE routine body (or a
  /// program's main block) while its file is extracted.</summary>
  /// <remarks>
  /// The same inputs TDataFlowFacts.Collect gets, from the same matched tree (no second
  /// parse). 1.71: the file is not stored yet, so Sym's Id and ParentId are LOCAL ids (index in
  /// FileSymbols + 1; ParentId -1 = none) and FileId is 0. A hook copies Sym.Id into its rows' SymbolId
  /// and Sym.ParentId into OwnerId; the store pass turns both into symbols.id values. FileSymbols is the
  /// parser's array (ParentId = an index into it) and SymbolIdx is Sym's index there. For a main block
  /// Proc and Body are both the tree's root node and OwnerFields is nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.StoreSelfCheckHook (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractMainBlock (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractRoutine (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RunRoutineFactsHooks (DRagLint.Core.Indexer.pas) ? (+5 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Index.AliasFacts, DRagLint.Index.FieldLineage</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRoutineFactsCtx = record
    /// <summary>The routine (or the program symbol), with local ids.</summary>
    Sym        : TSymbol;
    /// <summary>Index of Sym in FileSymbols.</summary>
    SymbolIdx  : Integer;
    /// <summary>Full path of the file being indexed.</summary>
    FilePath   : string;
    /// <summary>The routine's defProc node (main block: the root node).</summary>
    Proc       : TTSNode;
    /// <summary>The routine's body node (main block: the root node).</summary>
    Body       : TTSNode;
    /// <summary>The source bytes the nodes index.</summary>
    Src        : TBytes;
    /// <summary>This file's fields of the routine's owning class, as written.</summary>
    OwnerFields: TArray<string>;
    /// <summary>This file's unit-level variables (main block: the program's variables).</summary>
    Globals    : TArray<string>;
    /// <summary>Every symbol the parser emitted for the file, in emission order.</summary>
    FileSymbols: TArray<TSymbol>;
    /// <summary>True for a program's main block.</summary>
    IsMainBlock: Boolean;
  end;

  /// <summary>1.56 (lane EXT-S): a per-routine extraction hook, run by the indexer right after
  /// TDataFlowFacts.Collect and before the routine's data_flows rows are written.</summary>
  /// <param name="ACtx">The routine.</param>
  /// <param name="AFlows">The routine's data_flows rows so far; the hook may APPEND rows (B4 raise /
  /// except rows, B14 dsfield rows) and must not change or remove an existing one.</param>
  /// <param name="AFacts">The FILE's 1.56 facts so far; the hook appends ds_field_accesses,
  /// loop_facts, call_literal_args or symbol_extras rows (see TExtFileFacts: append only).</param>
  /// <remarks>
  /// Runs before the file transaction opens: an exception fails the file, which keeps its old rows.
  /// Must not read the index or keep state between calls.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RegisterRoutineFactsHook (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RunRoutineFactsHooks (DRagLint.Core.Indexer.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRoutineFactsHook = procedure(const ACtx: TRoutineFactsCtx; var AFlows: TArray<TDataFlowRow>;
    var AFacts: TExtFileFacts);

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.IndexRun.DrainTolerant (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.IndexOneFileTolerant (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.RereadEdited (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.IndexFolder (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.RaiseWorkerFailure (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.TExtractWorker.Execute (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.WalkAndIndex (DRagLint.Core.Indexer.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.Core.Indexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  /// <summary>1.71 PARWALK: an extraction worker could not extract a file; the message names it.</summary>
  /// <remarks>2.1 PARWALK2: raised on the caller's thread by the next IndexFile or Drain call after the
  /// writer reached that file in walk order, once every file of that call is queued or stored, so no other
  /// file is lost; one failure per raise (call Drain again for the next). FilePath, FailClass and FailText
  /// are the failed file and the worker's original exception: a caller that skips a failing file on one
  /// thread prints the same line from them.</remarks>
  EIndexWorkerFailed = class(Exception)
  strict private
    FFilePath : string;
    FFailClass: string;
    FFailText : string;
  public
    /// <summary>The failure of APath, whose extraction raised AClass with AText.</summary>
    /// <param name="APath">The file the worker could not extract.</param>
    /// <param name="AClass">The class name of the worker's exception.</param>
    /// <param name="AText">The message of the worker's exception.</param>
    constructor CreateFor(const APath, AClass, AText: string);
    /// <summary>The file the worker could not extract.</summary>
    property FilePath: string read FFilePath;
    /// <summary>The class name of the worker's exception.</summary>
    property FailClass: string read FFailClass;
    /// <summary>The message of the worker's exception.</summary>
    property FailText: string read FFailText;
  end;

  TIndexer = class(TInterfacedObject, IIndexer)    strict private type  // dl:ok class-too-large@2be3, god-class@2be3, high-response@2be3 -- REVIEWED 2026-12-20 INT21: the indexer grew the 2.1 worker queue (PARWALK); splitting walk / workers / writer is its own refactor, not a merge
      { 1.71 PARSPLIT: one file goes through AdmitFile (reads the store: is there work, which include
        contexts), ExtractFile (class static: no indexer state, no store) and StoreFile (ids + rows).
        LOCAL id = the symbol's index in Parse.Symbols + 1, 0 = none: what every id field of a
        TFileExtract holds until StoreFile translates it. }
      TFileJob = record
        Path          : string                ;
        Parser        : IParser               ;
        Source        : TBytes                ; { the bytes to parse: those on disk, or the text of a binary form }
        ReadSize      : Integer               ; { number of bytes on disk; Sha / Mtime describe them }
        FormError     : string                ; { why a binary form could not be converted }
        Sha           : string                ;
        Mtime         : Int64                 ;
        StampSettled  : Boolean               ; { 2.1 STAMPHASH: the read started after Mtime's second }
        IsInclude     : Boolean               ; { an .inc of a run with include contexts (lane INC) }
        IncVars       : TArray<TIncVariantCtx>; { 1.52 EXTINC: its distinct define contexts }
        IncHostUnit   : string                ; { 1.69 INC-QNAME }
        IncHostSection: string                ;
        IncParentId   : Int64                 ; { symbols.id of the ONLY host's unit; 0 = none or several }
        Preprocess    : Boolean               ;
        Profile       : TDefineProfile        ;
        IncludeContext: Boolean               ;
        SearchPaths   : TArray<string>        ;
        DocConfig     : TDocConfig            ;
      end;
      { The doc region attached to one symbol (its declaration, or its implementation header). }
      TDocLink = record
        SymIdx  : Integer   ;
        FromLine: Integer   ;
        ToLine  : Integer   ;
        HasDoc  : Boolean   ;
        Doc     : TParsedDoc;
      end;
      { One routine's facts; HasFacts = False: a program's main block, which has Flows only. }
      TRoutineExtract = record
        SymIdx  : Integer             ;
        HasFacts: Boolean             ;
        Facts   : TSymbolFacts        ;
        Pending : TSymbolFactsPending ;
        Flows   : TArray<TDataFlowRow>;
      end;
      { DRAGLINT_PROFILE ticks; StoreFile adds them to the process totals. }
      TExtractTicks = record
        Pre    : Int64;
        Parse  : Int64;
        DocScan: Int64;
        Docs   : Int64;
        Maps   : Int64;
        Facts  : Int64;
      end;
      TFileExtract = record
        Parse      : TParseResult               ;
        NonUnit    : TNonUnitKind               ; { 2.14: what the file is instead of a unit; only asked when the parse has an error }
        UnitHead   : Boolean                    ; { 2.14: no symbols, though the text begins with unit }
        RefCount   : Integer                    ; { refs the parse emitted, patch placeholders included }
        Sites      : TArray<TPPIncludeSite>     ; { N-06: depth-0+ include sites the preprocess met }
        Probes     : TArray<TPPIncludeProbe>    ; { INCRPP: the include directives the preprocess tried }
        UnitFiles  : TArray<string>             ; { INCRPP: project files of the used units the IFs read }
        CondRows   : TArray<TFileConditionalRow>; { 1.67 COND-EXT: the host's conditional header (file_conditionals) }
        ActiveFp   : string                     ; { 1.67 COND-EXT: the host's active-code fingerprint (file_build); '' = none }
        InactIncs  : TArray<string>             ; { 1.69 COND-SEL-INACT: the host's scanned-only includes }
        IncRegs    : TArray<TPpIncRegionRow>    ; { 1.69 PP-INC: the branches inside the includes the host entered }
        UnitScopes : TArray<string>             ; { 150 EX3: a .dpr / .dpk: the sibling .dproj's DCC_Namespace }
        Framework  : TArray<string>             ; { 1.69 FWREC-2: and its FrameworkType }
        DprojRefs  : TArray<string>             ; { 2.1 N28: and the units its .dproj names (DCCReference), full paths }
        LegacyDefs : TArray<string>             ; { 2.5 DOFFINGERPRINT25: and, with no .dproj, the .cfg / .dof defines it was parsed with }
        Stored     : TArray<Boolean>            ; { per symbol: False = include patch text, gets no row }
        LineCount  : Integer                    ;
        Docs       : TArray<TDocLink>           ; { declarations, ascending SymIdx }
        ImplDocs   : TArray<TDocLink>           ; { implementation headers, ascending SymIdx }
        Enclosing  : TArray<Int64>              ; { line -> enclosing routine (local id) }
        Containing : TArray<Int64>              ; { line -> containing symbol (local id) or CContainingAmbiguous }
        Routines   : TArray<TRoutineExtract>    ;
        Ext        : TExtFileFacts              ; { 1.56 EXT-S: parser rows + routine-facts hooks }
        PpErrClass : string                     ; { the preprocess raised: the file was parsed raw }
        PpErrText  : string                     ;
        ErrClass   : string                     ; { the facts part raised: the file is not stored }
        ErrText    : string                     ;
        Ticks      : TExtractTicks              ;
      end;
      { 1.71 PARWALK: one file between admission and store. Done turns 1 on the worker (AtomicExchange)
        once Parts or Fail* are final; the writer reads them only after that. }
      TPending = class
        Job      : TFileJob    ;
        Parts    : TFileExtract;
        Weight   : Int64       ; { queued source bytes: the queue cap counts these }
        Done     : Integer     ;
        Ticks    : Int64       ; { the worker's ExtractFile time (DRAGLINT_PROFILE extract) }
        FailClass: string      ; { ExtractFile raised (the parse part): the run ends naming Job.Path }
        FailText : string      ;
      end;
      { 2.1 PARWALK2: a worker failure the writer met in walk order, raised once the call that met it has
        queued or stored all its files. }
      TWorkerFailure = record
        Path, FailClass, FailText: string;
      end;
      { 1.71 PARWALK: an extraction worker. Takes files from the shared queue until it is shut down. }
      TExtractWorker = class(TThread)
      strict private
        FTodo    : TThreadedQueue<TPending>;
        FWake    : TEvent;
        FJitterMs: Integer ; { 2.1 PARWALK2 test seam DRAGLINT_INDEX_TEST_WORKER_JITTER: 0 = off }
        FFailLeaf: string  ; { 2.1 PARWALK2 test seam DRAGLINT_INDEX_TEST_WORKER_FAIL: '' = off }
        FSeed    : Cardinal; { the jitter's own generator: System.Random is not thread-safe }
      protected
        procedure Execute; override;
      public
        constructor Create(ATodo: TThreadedQueue<TPending>; AWake: TEvent; AJitterMs: Integer;
          const AFailLeaf: string; ASeed: Cardinal);
      end;
      { What the two halves of ExtractFile share. }
      TFileText = record
        Lines     : TArray<string>          ;
        IncSpots  : TArray<TIncPatchSpot>   ; { 1.65 EXT165-STORE: see INCLUDE PATCH SPOTS }
        DocRegions: TList<TDocCommentRegion>; { owned by ExtractFile }
      end;
    strict private
      { True = the file is to be parsed and AJob describes it; False = not in scope, too large or up to date. }
      procedure ReportOversize(const AFilePath: string; ASize: Int64);
      function TakeFormText(const AFilePath: string; var ASource: TBytes; out AError: string): Boolean;
      function AdmitFile(const AFilePath: string; out AJob: TFileJob): Boolean;
      { Preprocess, parse, doc scan. An exception is the caller's, as it always was: it ends the run. }
      class procedure ExtractParse(const AJob: TFileJob; var ASrc: TFileText; var AOut: TFileExtract); static;
      { Docs, line maps, routine facts, data flows. Raises like any analysis; see ExtractFile. }
      class procedure ExtractFacts(const AJob: TFileJob; const ASrc: TFileText; var AOut: TFileExtract); static;
      { Everything that follows from the file's bytes. An exception of the facts part comes back in
        ErrClass / ErrText (the file fails, the run goes on); EStandDownTaken passes through. }
      class procedure ExtractFile(const AJob: TFileJob; out AOut: TFileExtract); static;
      { F1: COUNTED, and on STDERR. Flushes stdout first so the line lands after the progress lines it
        follows when both streams share a pipe. }
      procedure ReportFailedFile(const APath, AClass, AMessage: string);
      { Writes one extracted file in one file transaction, or reports why it could not. }
      procedure StoreFile(const AJob: TFileJob; var AFile: TFileExtract);
      { 1.71 PARWALK: stores the oldest queued file once its worker is done; AWait = wait for it. False = not
        done yet (AWait False) or nothing queued. A worker failure is raised here, naming the file. }
      function StoreHead(AWait: Boolean): Boolean;
      { 2.1 PARWALK2: raises the oldest worker failure StoreHead met (EIndexWorkerFailed), if any. }
      procedure RaiseWorkerFailure;
      { 1.71 PARWALK: the walk path when workers run. }
      procedure IndexFileQueued(const AFilePath: string);
    strict private
      FStore          : ISymbolStore                       ;
      FParsers        : TList<IParser>                     ;
      { v23 (spec F1/F2): the routines this run analysed that held unclassified
        identifiers, consumed and cleared by ApplyInheritedFieldFacts. FIntern
        is the per-run string pool behind Intern. }
      FHeld           : TList<THeldFieldFacts>             ;
      FHeldUi         : TList<THeldUiFacts>                ; { 1.71: consumed and cleared by ApplyUiAffinity }
      FIntern         : TDictionary<string, string>        ;
      { 1.52.3 INCR-BASEFIELD: every file this run parsed (lowercase full path -> path);
        ApplyInheritedFieldFacts rewrites their recorded ancestor-file lists, then clears it. }
      FParsedPaths    : TDictionary<string, string>        ;
      { 2.20 FACTS_PENDING_META_KEY. FUnfinished: what a stopped run left, read when a file could be skipped, lowercase path;
        such a file is never skipped. FMarked: the files THIS run marked, for ClearFactsPending. FKeepMarks: a group of
        files was lost after its commit, so this run cannot say whose facts it finished; the marks stay. }
      FUnfinished     : TDictionary<string, Boolean>       ;
      FMarked         : TList<string>                      ;
      FKeepMarks      : Boolean                            ;
      FSkippedUpToDate: Integer                            ;
      { Files this indexer got PAST the up-to-date skip for, i.e. every file it
        may have written rows for. Backs IIndexer.ParsedFiles -- see there. }
      FParsedFiles    : Integer                            ;
      { The walk's in-scope set: every file a parser claimed, whether or not it
        was then parsed. Backs IIndexer.VisitedFiles -- see there for why the
        list is what it is. FVisitedKeys is the lowercase de-dup guard; the same
        file is reached twice whenever two walked roots overlap. }
      FVisited        : TList<string>                      ;
      FVisitedKeys    : TDictionary<string, Boolean>       ;
      FPages          : TIndexPages                        ; { 2.13 }
      FReadStamps     : TDictionary<string, TPair<Int64, Int64>>; { lowercased path -> write time and size when this run looked at it; size -1 = not read }
      FDocConfig      : TDocConfig                         ;
      FExcludeRoots   : TList<string>                      ; { v0.42: normalized lowercase, trailing-sep }
      FWalkFilter     : TWalkFilter                        ; { v0.45: glob/ignore filtering }
      FIgnoreStack    : TIgnoreStack                       ; { v0.45: .gitignore/.hgignore stack; nil when not UseIgnoreFiles }
      FPreprocessEnabled: Boolean                          ; { PP-Task-9: run Preprocess before parsing }
      FProfile        : TDefineProfile                     ; { PP-Task-9: active define profile when preprocessing }
      FProfileDigest  : string                             ; { 1.67 COND-EXT: file_build.profile_digest of this run ('' = built-ins) }
      FPreprocessFellBack: Boolean                         ; { PP-Task-9: one-shot fallback-log latch }
      FIncludeContext : Boolean                            ; { lane INC: parse an .inc from its host's include site }
      FIncSearchPaths : TArray<string>                     ; { lane INC: the build's search path for include resolution }
      FIncSearchKey   : string                             ; { 2.13: the stored key of FIncSearchPaths; '' = not stored yet, or no paths }
      FIncContexts    : TObjectDictionary<string, TList<TIncInclusion>>; { 1.52 EXTINC: lowercase .inc path -> EVERY inclusion met this run }
      FForceReparse   : Boolean                            ; { INBOX 2.3: bypass the incremental skip for this whole run }
      { PER-FILE RESUME (INBOX-index-runs-are-not-resumable). '' = off.

        NOT a second name for FForceReparse, and the difference is load-bearing.
        FForceReparse is set for THREE different reasons and only one of them may
        resume:
          * the indexer FINGERPRINT changed  -> resumable. A file already parsed
            by THIS engine is genuinely up to date and re-parsing it is pure
            waste. This is the case that costs hours.
          * --force-reparse                  -> NOT resumable. The flag means
            "ignore the skip"; honouring a stamp would silently disobey it.
          * --rebuild                        -> NOT resumable, and moot: the
            index is wiped first, so no stamp survives to match.
        Only the caller can tell these apart, so it says so explicitly here
        rather than this unit inferring it from FForceReparse. }
      FResumeFingerprint: string                           ;
      { 2.4 IDXFLAGS24: an explicit --deep / --shallow run re-parses a file whose stored parse has the
        other depth (StoredDepthDiffers); FDepthReparsed counts those files. }
      FDepthCheck       : Boolean                          ;
      FDepthDeep        : Boolean                          ;
      FDepthReparsed    : Integer                          ;
      { Walk progress (2026-08-16). A per-file line with no counter makes an
        hours-long library reindex indistinguishable from a hang, which is
        exactly the confusion that made the Win32 rebuild abort hard to diagnose.
        IndexFolder therefore walks TWICE: once in count-only mode to learn the
        denominator, then for real.

        The count pass runs the SAME WalkAndIndex with the SAME filters and the
        SAME ignore-stack, and that is load-bearing -- a pre-count that globbed
        the tree itself would disagree with what actually gets indexed and would
        report a total the run never reaches. It is cheap: directory enumeration
        and glob tests, no parsing, no store access. }
      FCountOnly      : Boolean                            ;
      { 2.3 G4LIBDECL: when not nil, the count-only pass also records each admitted path here (AdmittedFiles). }
      FCountCollect   : TList<string>                      ;
      FProgressTotal  : Integer                            ;
      FProgressDone   : Integer                            ;
      FProgressWatch  : TStopwatch                         ;
      { F1 (deep review 2026-10-25): files whose store phase RAISED and was
        rolled back. Backs IIndexer.FailedFiles -- see there. }
      FFailedFiles    : Integer                            ;
      { GH #26 (1.66): files left out for --max-file-kb, as 'size_kb|limit_kb|path'. Backs IIndexer.OversizeSkipped. }
      FOversizeSkipped: TArray<string>                     ;
      FParseErrorFiles: Integer                            ;
      { 2.5 LIBNONUNIT25: files a folder walk stored as non-units (DRagLint.Index.NonUnit). Backs IIndexer.SkippedNonUnitFiles. }
      FSkippedNonUnit : Integer                            ;
      { 2.14: what could not be read, by reason (LeftOut), whether the files read now are library files, and the lowercased
        paths of the files with a syntax error: an include is judged by the units that read it. }
      FLeftOut        : TLeftOutCounts                     ;
      FLibraryFiles   : Boolean                            ;
      FErrorFiles     : THashSet<string>                   ;
      { 2.20: lowercased paths a folder walk passes over (LeaveOutFiles). }
      FPassedOver     : THashSet<string>                   ;
      { 152c RINC2: True while IndexFolder's real pass runs. An .inc whose parse has a tree error
        is then reported from FDeferredIncs at the walk's end, so the uses-fragment verdict sees
        every host's include sites whatever order the walk read the files in. }
      FDeferIncReports: Boolean                            ;
      FDeferredIncs   : TArray<TDeferredIncReport>         ;
      { TEST SEAM, read once in Create from DRAGLINT_INDEX_TEST_FAIL_FILE: a bare
        file NAME whose store phase is made to raise just before its commit, so
        a guard can drive the per-file failure path without a corrupt DB. ''
        (the normal case) = off. It changes nothing that is extracted. }
      FTestFailFileName: string                            ;
      { 1.71 PARWALK: the extraction workers (see SetWorkers). Admission and every store write stay on the
        caller's thread, strictly in walk order; only ExtractFile runs on the workers. }
      FWorkers        : Integer                            ; { 1 = no worker, today's path }
      FQueueCapBytes  : Int64                              ;
      FPool           : TObjectList<TThread>               ;
      FTodo           : TThreadedQueue<TPending>           ;
      FWake           : TEvent                             ;
      FPending        : TQueue<TPending>                   ; { admitted, in walk order }
      FPendingKeys    : TDictionary<string, Integer>       ; { lowercase path -> how often it is queued }
      FPendingBytes   : Int64                              ;
      FFailures       : TQueue<TWorkerFailure>             ; { 2.1 PARWALK2: met by StoreHead, not raised yet }      /// <summary>PP-Task-9: log a per-file preprocess fallback the FIRST time it
      /// happens in this run, then stay silent so a bad batch does not flood the
      /// output with one line per file. The file is still indexed from its RAW
      /// UTF-8 bytes (old behaviour) -- a preprocess exception never hard-fails
      /// the run.</summary>
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AErrorClass">Class name of the preprocess exception.</param>
      /// <param name="AErrorText">Its message.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.HostIncContexts (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: System.SysUtils.Format/2, Writeln</para>
      /// <para>Reads: FPreprocessFellBack   Writes: FPreprocessFellBack</para>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.CollectIncVariants"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure LogPreprocessFallbackOnce(const AFilePath, AErrorClass, AErrorText: string);
      /// <summary>2.5 DOFDEFINES26: the profile one file is preprocessed with: FProfile, plus, for a
      /// .dpr / .dpk with no sibling .dproj, the defines of its legacy .cfg / .dof
      /// (LegacyProjectDefines).</summary>
      /// <param name="AFilePath">The file about to be preprocessed.</param>
      /// <returns>FProfile unchanged for every other file.</returns>
      /// <remarks>Only the program file itself: the units it uses are shared by every project of a
      /// library / folder walk and keep the walk's build.</remarks>
      function ProfileForFile(const AFilePath: string): TDefineProfile;
      // Lane INC: remember each active include site's host-context bytes
      // (first host wins) and record the host's include list in the store.
      /// <summary><!-- drag-lint:auto sum -->Lane INC: remember each active include
      /// site's host-context bytes (first host wins) and record the host's include list
      /// in the store.</summary>
      /// <param name="AHostPath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASites"><!-- drag-lint:auto type -->const TArray&lt;TPPIncludeSite&gt;</param>
      /// <param name="AProbes">INCRPP: every include directive the preprocess tried; an
      /// unresolved one is recorded as '?'-marked candidate paths (the host's folder and
      /// the search path), so creating the include later re-parses the host.</param>
      /// <param name="AUnitFiles">INCRPP: the project unit files whose constants an IF of
      /// the host read; recorded as plain entries, so editing one re-parses the host.</param>
      /// <param name="AKeepContexts"><!-- drag-lint:auto type -->Boolean</param>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
      /// <remarks>
      /// 1.52.3 INCRPP-LIMITS: an unresolved relative include also gets one
      /// UNRESOLVED_NEAR_MARK rule entry (its folder + name), which the store re-asks with
      /// the near search, so it appearing in a subfolder or parent level counts; and
      /// AUnitFiles carries the units a used unit's constants read, transitively
      /// (IPPUnitDeps).
      /// 2.13: a found relative include gets one FOUND_INCLUDE_MARK entry (search path,
      /// folder, name, answer); the store asks again, so a nearer file of that name counts.
      /// 1.67 COND-SEL: a folder / library run (no include context) records its
      /// resolved include paths too (AKeepContexts False: no include context is
      /// kept, the caller passes the found probes only and no unit files), so editing an
      /// include re-parses its host there as well -- before, only a project run
      /// recorded them and a library host kept the active code of the old include.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.RememberIncludeSites.AddEntry, DRagLint.Core.Interfaces.ISymbolStore.SetFileIncludes, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 64 lines (full implementation)</para>
      /// <para>Reads: FIncContexts, FIncSearchPaths, FStore</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.RememberIncludeSites.AddEntry"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.SetFileIncludes"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RememberIncludeSites(const AHostPath: string; const ASites: TArray<TPPIncludeSite>;
        const AProbes: TArray<TPPIncludeProbe>; const AUnitFiles: TArray<string>; AKeepContexts: Boolean);
      /// <summary>1.52 EXTINC (owner ruling B9i): the distinct define contexts an include is parsed in --
      /// the inclusions met this run plus, for hosts the run skipped as up to date, the contexts the
      /// index stored for them (a skipped host whose stored context is not among them is
      /// preprocessed again to get its bytes).</summary>
      /// <param name="AIncPath">The include file.</param>
      /// <param name="ARun">Its inclusions met this run; nil when no host was parsed.</param>
      /// <param name="AStoredValid">True when the include's own bytes are those of its last parse, so a
      /// stored context hash still names the bytes a skipped host would produce.</param>
      /// <returns>One entry per distinct context, ordered by its first host path; hosts with
      /// equal bytes share an entry.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.CollectIncVariants.AddCtx, DRagLint.Core.Indexer.TIndexer.HostIncContexts, DRagLint.Core.Interfaces.ISymbolStore.GetIncVariantHosts, IncCtxSha, SameText, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue (+9 more)</para>
      /// <para>Returns: L.ToArray</para>
      /// <para>Reads: FStore</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.CollectIncVariants.AddCtx"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.HostIncContexts"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetIncVariantHosts"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function CollectIncVariants(const AIncPath: string; const ARun: TList<TIncInclusion>; AStoredValid: Boolean): TArray<TIncVariantCtx>;
      /// <summary>1.52 EXTINC: the include's bytes as AHostPath's preprocess leaves them, one entry
      /// per inclusion of AIncKey in that host.</summary>
      /// <param name="AHostPath">A host the run did not parse.</param>
      /// <param name="AIncKey">Lowercase full path of the include.</param>
      /// <returns>The context bytes; empty when the host cannot be read or preprocessed.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.CollectIncVariants (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Indexer.TIndexer.LogPreprocessFallbackOnce, DRagLint.Core.Indexer.TIndexer.ProfileForFile, DRagLint.Preprocess.PreprocessReport, DRagLint.Preprocess.Types.TPPOptionsDefault, System.SysUtils.SameText/2</para>
      /// <para>Reads: FIncSearchPaths</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.LogPreprocessFallbackOnce"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ProfileForFile"/>
      /// <seealso cref="DRagLint.Preprocess.PreprocessReport"/>
      /// <seealso cref="DRagLint.Preprocess.Types.TPPOptionsDefault"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function HostIncContexts(const AHostPath, AIncKey: string): TArray<TPPIncludeSite>;
      /// <param name="AExtension"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->IParser -- Observed: nil.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.WalkAndIndex (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.IParser.FileExtensions, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
      /// <para>Reads: FParsers</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Interfaces.IParser.FileExtensions"/>
      /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ParserFor(const AExtension: string): IParser;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASymbols"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ARefs"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AErrors"><!-- drag-lint:auto type -->Integer</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.ReportFileDiagnostics (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.BeatProgress, DRagLint.Core.Indexer.HumanDuration, System.SysUtils.Format/2, Writeln</para>
      /// <para>Reads: FProgressTotal, FProgressWatch, FProgressDone   Writes: FProgressDone</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.BeatProgress"/>
      /// <seealso cref="DRagLint.Core.Indexer.HumanDuration"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ReportProgress(const APath: string; ASymbols, ARefs, AErrors: Integer);
      /// <summary>152c RINC2: prints one file's progress line and DIAG lines and counts a tree
      /// parse error into parse-errors=, leaving out the parse error of a uses-list fragment
      /// include (ISymbolStore.IncludeIsUsesFragment, the rule lint-all applies).</summary>
      /// <param name="AFilePath">The indexed file.</param>
      /// <param name="ASymbols">Symbols the parse emitted.</param>
      /// <param name="ARefs">References the parse emitted.</param>
      /// <param name="ADiags">The parse's diagnostics.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.FlushDeferredIncReports (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.ReportProgress, DRagLint.Core.Interfaces.ISymbolStore.IncludeIsUsesFragment, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Contains/1, Writeln</para>
      /// <para>Reads: FStore   Writes: FParseErrorFiles</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ReportProgress"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IncludeIsUsesFragment"/>
      /// <seealso cref="System.SysUtils.ExtractFileExt"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ReportFileDiagnostics(const AFilePath: string; ASymbols, ARefs: Integer; const ADiags: TArray<string>);
      /// <summary>152c RINC2: reports every include held in FDeferredIncs (ReportFileDiagnostics)
      /// and empties it.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.IndexFolder (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.ReportFileDiagnostics</para>
      /// <para>Reads: FDeferredIncs   Writes: FDeferredIncs</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ReportFileDiagnostics"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FlushDeferredIncReports;
      class procedure JudgeFile(const AJob: TFileJob; var AOut: TFileExtract); static;
      procedure CountNonUnit(const AFilePath: string; AKind: TNonUnitKind);
      procedure NoteUnreadable(const AFilePath, AReason: string);
      function IsIncludePart(const AFilePath: string; out AText: string): Boolean;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.ShouldPruneDir (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.StrUtils.StartsStr, System.SysUtils.ExpandFileName, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Replace/2</para>
      /// <para>Reads: FExcludeRoots</para>
      /// <para>Pure</para>
      /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
      /// <seealso cref="System.StrUtils.StartsStr"/>
      /// <seealso cref="System.SysUtils.ExpandFileName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsUnderExcludeRoot  (const APath: string): Boolean;
      { 2.13: made at the first file, when the rule of the run is known. }
      function IndexPages: TIndexPages;
      { 2.4 IDXFLAGS24: True when SetDepthCheck is on and APath's stored parse has the other depth. }
      function StoredDepthDiffers  (const APath: string): Boolean;
      /// <param name="ADir"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
      /// IsUnderExcludeRoot(IncludeTrailingPathDelimiter(ADir)) or
      /// DirPrunedByFilter(ADir, FWalkFilter).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.WalkAndIndex (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.DirPrunedByFilter, DRagLint.Core.Indexer.TIndexer.IsUnderExcludeRoot, System.SysUtils.IncludeTrailingPathDelimiter</para>
      /// <para>Reads: FWalkFilter</para>
      /// <seealso cref="DRagLint.Core.Indexer.DirPrunedByFilter"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.IsUnderExcludeRoot"/>
      /// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ShouldPruneDir      (const ADir : string): Boolean;
      /// <summary><!-- drag-lint:auto sum -->v0.42: SQL files are scanned only when they
      /// match the MS*.SQL convention (the Micronite Firebird DDL scripts) -- per user,
      /// those are the only SQL files worth indexing. Every other .sql is skipped so the
      /// index isn't polluted by ad-hoc query scripts. Non-.sql files always pass this
      /// gate. v0.45: gate is conditional on FWalkFilter.SqlOnlyMS; when False all SQL
      /// pass.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: StartsText('MS', Name).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.WalkAndIndex (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: System.StrUtils.StartsText, System.SysUtils.ExtractFileExt, System.SysUtils.ExtractFileName, System.SysUtils.SameText/2</para>
      /// <para>Reads: FWalkFilter</para>
      /// <para>Pure</para>
      /// <seealso cref="System.StrUtils.StartsText"/>
      /// <seealso cref="System.SysUtils.ExtractFileExt"/>
      /// <seealso cref="System.SysUtils.ExtractFileName"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function SqlFileAllowedFilter(const APath: string): Boolean;
      /// <summary>v13 (v0.82): resolve a ref's innermost enclosing routine.
      /// Among ASymbols of routine kind (method/function/procedure/constructor/
      /// destructor) with ImplStartLine &gt; 0 whose [ImplStartLine..ImplEndLine]
      /// contains ALine, pick the one with the LARGEST ImplStartLine (innermost --
      /// so a nested procedure wins over its outer routine), then map its array
      /// index to its DB id via AIdxToId.</summary>
      /// <param name="ASymbols">The file's just-parsed symbols (index i == the key used in AIdxToId).</param>
      /// <param name="AIdxToId">Array-index -&gt; inserted DB id map built by the symbols loop.</param>
      /// <param name="ALine">The ref's StartLine.</param>
      /// <returns>The enclosing routine's DB id, or 0 when the line is in no routine body.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractRefs (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue</para>
      /// <para>Returns: 0; DbId</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ResolveEnclosingSymbolId(const ASymbols: TArray<TSymbol>;
        const AIdxToId: TDictionary<Integer, Int64>; ALine: Integer): Int64; static;
      /// <summary>v(ADP2 T2): 1-based, inclusive line-range slice of ALines
      /// (the file's SourceText, already split once per IndexFile call),
      /// clipped to ALines' actual bounds. Feeds a routine symbol's impl body
      /// to TSymbolFactsAnalyzer.Analyze without a per-symbol re-read/re-split
      /// of the file.</summary>
      /// <param name="ALines">The file's source lines (index 0 == line 1).</param>
      /// <param name="AFromLine">First body line, 1-based (Sym.ImplStartLine).</param>
      /// <param name="AToLine">Last body line, 1-based (Sym.ImplEndLine).</param>
      /// <returns>ALines[AFromLine..AToLine] clipped to bounds; nil when the
      /// clipped range is empty (e.g. ALines is empty).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractRoutine (DRagLint.Core.Indexer.pas)</para>
      /// <para>Effect-free (proven)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function SliceBodyLines(const ALines: TArray<string>; AFromLine, AToLine: Integer): TArray<string>; static;
      /// <param name="ADir"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ARecursive"><!-- drag-lint:auto type -->Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmittedFiles (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.IndexFolder (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.WalkAndIndex (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.IndexFile, DRagLint.Core.Indexer.TIndexer.ParserFor, DRagLint.Core.Indexer.TIndexer.ShouldPruneDir, DRagLint.Core.Indexer.TIndexer.SqlFileAllowedFilter, DRagLint.Core.Indexer.TIndexer.WalkAndIndex, DRagLint.Index.Glob.TGlob.MatchesAny, DRagLint.Index.IgnoreFiles.TIgnoreStack.IsIgnored, DRagLint.Index.IgnoreFiles.TIgnoreStack.PopDir, DRagLint.Index.IgnoreFiles.TIgnoreStack.PushDir, DRagLint.Index.NonUnit.IsCSourceInclude (+7 more)</para>
      /// <para>Complexity: 20 (cyclomatic, outer body), 85 lines (full implementation)</para>
      /// <para>Reads: FIgnoreStack, FWalkFilter, FCountOnly, FCountCollect   Writes: FProgressTotal</para>
      /// <para>Recursive</para>
      /// <para>Catches: EIndexWorkerFailed (swallowed); Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.IndexFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ParserFor"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ShouldPruneDir"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.SqlFileAllowedFilter"/>
      /// <seealso cref="DRagLint.Index.Glob.TGlob.MatchesAny"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure WalkAndIndex(const ADir: string; ARecursive: Boolean);
      /// <summary>v23: returns A with every element replaced by the run's
      /// pooled instance of the same string (FIntern), so the held records
      /// share one copy per distinct identifier.</summary>
      /// <param name="A">The identifiers to intern; may be empty.</param>
      /// <returns>An array of the same length whose strings are pooled.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.HoldUiTouches (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile.StoreRoutine (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
      /// <para>Reads: FIntern</para>
      /// <para>Pure</para>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Intern(const A: TArray<string>): TArray<string>;
    public
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AParsers"><!-- drag-lint:auto type -->const TArray&lt;IParser&gt;</param>
      /// <param name="ADocConfig"><!-- drag-lint:auto type -->const TDocConfig</param>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.AddPeerFiles (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas) (+1 more)</para>
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.RegisterRoutineFactsHook, DRagLint.Core.Interfaces.TIndexPassHooks.RegisterIndirectEdges, DRagLint.Core.Interfaces.TWalkFilter.Create, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectDictionary.Create/2, System.Generics.Collections.TQueue.Create/0, System.SysUtils.GetEnvironmentVariable</para>
      /// <para>Overload 1 of 2</para>
      /// <para>constructor</para>
      /// <para>Reads: FParsers   Writes: FStore, FDocConfig, FParsers, FExcludeRoots, FVisited, FVisitedKeys, FReadStamps, FHeld (+14 more)</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.RegisterRoutineFactsHook"/>
      /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterIndirectEdges"/>
      /// <seealso cref="DRagLint.Core.Interfaces.TWalkFilter.Create"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Add"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const AStore: ISymbolStore; const AParsers: TArray<IParser>; const ADocConfig: TDocConfig); overload;
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AParsers"><!-- drag-lint:auto type -->const TArray&lt;IParser&gt;</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.Create/3, DRagLint.Core.Model.DefaultDocConfig</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Pure</para>
      /// <para>constructor</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.Create"/>
      /// <seealso cref="DRagLint.Core.Model.DefaultDocConfig"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const AStore: ISymbolStore; const AParsers: TArray<IParser>); overload;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: System.Classes.TThread.WaitFor, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.Generics.Collections.TQueue.Dequeue, System.Generics.Collections.TThreadedQueue.DoShutDown</para>
      /// <para>Reads: FParsers, FExcludeRoots, FVisited, FVisitedKeys, FReadStamps, FIntern, FParsedPaths, FHeld (+9 more)   Writes: FStore</para>
      /// <para>Directives: override</para>
      /// <seealso cref="System.Classes.TThread.WaitFor"/>
      /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
      /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
      /// <seealso cref="System.Generics.Collections.TQueue.Dequeue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ARecursive"><!-- drag-lint:auto type -->Boolean = True</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Core.Indexer.ProfNow, DRagLint.Core.Indexer.TIndexer.Drain, DRagLint.Core.Indexer.TIndexer.FlushDeferredIncReports, DRagLint.Core.Indexer.TIndexer.WalkAndIndex, System.SysUtils.Format/2, Writeln</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.IndexFolder</para>
      /// <para>Reads: FProgressTotal, FDeferIncReports   Writes: FProgressTotal, FProgressDone, FCountOnly, FProgressWatch, FDeferIncReports</para>
      /// <para>Catches: EIndexWorkerFailed (swallowed)</para>
      /// <seealso cref="DRagLint.Core.Indexer.ProfNow"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.Drain"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.FlushDeferredIncReports"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.WalkAndIndex"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure IndexFolder(const APath: string; ARecursive: Boolean = True);
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <exception cref="EInOutError"><!-- drag-lint:auto exc -->via DRagLint.Core.Indexer.TIndexer.IndexFileBody: DRAGLINT_INDEX_TEST_FAIL_FILE: injected store failure</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.RereadEditedFiles (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.WalkAndIndex (DRagLint.Core.Indexer.pas), DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.ProfNow, DRagLint.Core.Indexer.TIndexer.IndexFileBody</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.IndexFile</para>
      /// <para>Reads: FParsedFiles</para>
      /// <seealso cref="DRagLint.Core.Indexer.ProfNow"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.IndexFileBody"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure IndexFile(const AFilePath: string);
      { The body of IndexFile; IndexFile itself times it for DRAGLINT_PROFILE. }
      /// <summary><!-- drag-lint:auto sum -->The body of IndexFile; IndexFile itself
      /// times it for DRAGLINT_PROFILE.</summary>
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <exception cref="EFileNotFoundException"><!-- drag-lint:auto exc -->via DRagLint.Core.FileTime.FileMTimeUnix: Cannot read the last-write time of %s</exception>
      /// <exception cref="EInOutError"><!-- drag-lint:auto exc -->DRAGLINT_INDEX_TEST_FAIL_FILE: injected store failure</exception>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <exception cref="EStandDownTaken"><!-- drag-lint:auto exc -->via DRagLint.Core.ControlChannel.RaiseIfBatchStandDownTaken: maintenance stand-down taken</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.IndexFile (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.BatchStandDownExit, DRagLint.Core.Indexer.ProfNow, DRagLint.Core.Indexer.TIndexer.AdmitFile, DRagLint.Core.Indexer.TIndexer.ExtractFile, DRagLint.Core.Indexer.TIndexer.IndexFileQueued, DRagLint.Core.Indexer.TIndexer.StoreFile</para>
      /// <para>Reads: FWorkers, FStore</para>
      /// <para>Catches: EStandDownTaken (re-raise)</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.BatchStandDownExit"/>
      /// <seealso cref="DRagLint.Core.Indexer.ProfNow"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ExtractFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.IndexFileQueued"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure IndexFileBody(const AFilePath: string);
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: FSkippedUpToDate.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.SkippedUpToDate</para>
      /// <para>Reads: FSkippedUpToDate</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function SkippedUpToDate: Integer;
      /// <summary>How many files this indexer got past the incremental
      /// up-to-date skip for -- see IIndexer.ParsedFiles.</summary>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: FParsedFiles.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.ParsedFiles</para>
      /// <para>Reads: FParsedFiles</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ParsedFiles: Integer;
      /// <summary>How many files this indexer failed to store -- see
      /// IIndexer.FailedFiles.</summary>
      /// <returns>The cumulative per-file failure count; 0 on a clean run.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.Drain</para>
      /// <para>Returns: FFailedFiles</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.FailedFiles</para>
      /// <para>Reads: FFailedFiles</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.Drain"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FailedFiles: Integer;
      /// <summary>Files left out for the size limit -- see IIndexer.OversizeSkipped.</summary>
      /// <returns>One 'size_kb|limit_kb|path' entry per skipped file, cumulative.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Returns: FOversizeSkipped</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.OversizeSkipped</para>
      /// <para>Reads: FOversizeSkipped</para>
      /// <para>Owns returned: borrowed</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function OversizeSkipped: TArray<string>;
      /// <summary>Files parsed with ERROR/MISSING tree nodes -- see IIndexer.ParseErrorFiles.</summary>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: FParseErrorFiles.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Core.Indexer.TIndexer.Drain</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.ParseErrorFiles</para>
      /// <para>Reads: FParseErrorFiles</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.Drain"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ParseErrorFiles: Integer;
      /// <summary>Files a folder walk classified as non-units -- see IIndexer.SkippedNonUnitFiles.</summary>
      /// <returns>The cumulative count.</returns>
      function SkippedNonUnitFiles: Integer;
      /// <summary>Implements IIndexer.LeftOut.</summary>
      /// <returns>The counts since the indexer was created.</returns>
      function LeftOut: TLeftOutCounts;
      /// <summary>Implements IIndexer.SetLibraryFiles.</summary>
      /// <param name="AValue">True: the files that follow are library files.</param>
      procedure SetLibraryFiles(AValue: Boolean);
      /// <summary>Implements IIndexer.LeaveOutFiles.</summary>
      /// <param name="AFiles">Full paths as the walk names them.</param>
      procedure LeaveOutFiles(const AFiles: TArray<string>);
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
      /// FVisited.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: System.Generics.Collections.TList.ToArray</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.VisitedFiles</para>
      /// <para>Reads: FVisited</para>
      /// <para>Pure</para>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function VisitedFiles: TArray<string>;
      /// <summary>See IIndexer.RereadEditedFiles.</summary>
      /// <returns>The files read once more.</returns>
      function RereadEditedFiles: TArray<string>;
      /// <summary>See IIndexer.AdmittedFiles.</summary>
      /// <param name="APath">The folder to walk.</param>
      /// <param name="ARecursive">Descend into sub folders.</param>
      /// <returns>The admitted files, in walk order.</returns>
      function AdmittedFiles(const APath: string; ARecursive: Boolean): TArray<string>;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Replace/2</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot</para>
      /// <para>Reads: FExcludeRoots</para>
      /// <para>Pure</para>
      /// <seealso cref="System.Generics.Collections.TList.Add"/>
      /// <seealso cref="System.Generics.Collections.TList.Contains"/>
      /// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
      /// <seealso cref="System.SysUtils.ExpandFileName"/>
      /// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AddExcludeRoot(const APath: string);
      /// <param name="AValue"><!-- drag-lint:auto type -->Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.SetForceReparse</para>
      /// <para>Writes: FForceReparse</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetForceReparse(AValue: Boolean);
      /// <summary>See IIndexer.SetDepthCheck.</summary>
      /// <param name="AOn">True for a run that named its depth.</param>
      /// <param name="ADeep">The run's depth.</param>
      procedure SetDepthCheck(AOn, ADeep: Boolean);
      /// <summary>See IIndexer.DepthReparsed.</summary>
      /// <returns>0 or more.</returns>
      function DepthReparsed: Integer;
      /// <param name="AFingerprint"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// Implements: DRagLint.Core.Interfaces.IIndexer.SetResumeFingerprint
      /// Writes: FResumeFingerprint
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.SetResumeFingerprint</para>
      /// <para>Writes: FResumeFingerprint</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetResumeFingerprint(const AFingerprint: string);
      /// <param name="AFilter"><!-- drag-lint:auto type -->const TWalkFilter</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Index.IgnoreFiles.TIgnoreStack.Create, System.SysUtils.FreeAndNil</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.SetWalkFilter</para>
      /// <para>Reads: FIgnoreStack, FWalkFilter   Writes: FWalkFilter, FIgnoreStack</para>
      /// <seealso cref="DRagLint.Index.IgnoreFiles.TIgnoreStack.Create"/>
      /// <seealso cref="System.SysUtils.FreeAndNil"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetWalkFilter(const AFilter: TWalkFilter);
      /// <param name="AEnabled"><!-- drag-lint:auto type -->Boolean</param>
      /// <param name="AProfile"><!-- drag-lint:auto type -->const TDefineProfile</param>
      /// <param name="AProfileDigest">1.67 COND-EXT: stored as file_build.profile_digest of every host
      /// file this run indexes; '' for a built-ins run.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.SetPreprocess</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.SetPreprocess</para>
      /// <para>Writes: FPreprocessEnabled, FProfile, FProfileDigest, FPreprocessFellBack</para>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.SetPreprocess"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile; const AProfileDigest: string = '');
      /// <summary>Lane INC: include-context indexing for a project run; see
      /// IIndexer.SetIncludeContext.</summary>
      /// <param name="AEnabled">True for a project-scoped, preprocessed run.</param>
      /// <param name="ASearchPaths">The build's absolute search path.</param>
      /// <remarks>
      /// Clears the contexts remembered so far.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: System.Generics.Collections.TDictionary.Clear</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.SetIncludeContext</para>
      /// <para>Reads: FIncContexts   Writes: FIncludeContext, FIncSearchPaths</para>
      /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetIncludeContext(AEnabled: Boolean; const ASearchPaths: TArray<string>);
      /// <summary>v23 (spec F2): the facts-inherited post-pass. For every routine
      /// this run analysed that HELD unclassified identifiers, resolves the
      /// owning class's transitive ancestors (GetTransitiveAncestors -- which
      /// late-resolves, so it sees what the ancestry stage just wrote), collects
      /// their field children nearest-first, and appends every held name that
      /// matches a field to reads_fields / writes_fields after the own-class
      /// names (F3). Must run AFTER ResolveAncestry. Clears the held list.</summary>
      /// <returns>Number of symbol_facts rows rewritten. 0 on a run that parsed
      /// nothing (F7), and then it prints nothing.</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <remarks>
      /// Implements IIndexer.ApplyInheritedFieldFacts. Reach is the
      /// SAME database: a base class in the platform library is out of reach
      /// from a project index (F6). 1.52.3 INCR-BASEFIELD: for every file this run
      /// parsed it also records (schema_meta 'file_ancestors:' + path) the OTHER
      /// files that declare an ancestor of a class one of its routines held names
      /// for; the store's up-to-date test re-parses the file once one of them is
      /// newer than its parse, so an ancestor gaining or losing a field re-facts
      /// descendants in unchanged files on an incremental run. The lists are
      /// rewritten even when nothing was held (a stale list is cleared).
      /// 1.71: it first writes ui_affinity of the routines this run analysed, which needs every class of
      /// the run stored. A routine in a file the run did not parse keeps its value, also when a class it
      /// touches became UI-typed in another file; the next full parse corrects it.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: AddAncestorFile, DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.FieldsOfAncestors, DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.Merge, DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.NoteAncestorFiles, DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.StoreAncestorFiles, DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity, DRagLint.Core.Indexer.TIndexer.Drain, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolFacts, DRagLint.Core.Interfaces.ISymbolStore.PutSymbolFacts, IndexText (+11 more)</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts</para>
      /// <para>Reads: FHeld, FParsedPaths, FStore, FIntern</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.FieldsOfAncestors"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.Merge"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.NoteAncestorFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.StoreAncestorFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ApplyInheritedFieldFacts: Integer;
    strict private
      class var FRoutineHookNames: TArray<string>;
      class var FRoutineHooks    : TArray<TRoutineFactsHook>;
      { 1.56 EXT-S: DRAGLINT_TEST_V156_STORE=1 -- seed one row per 1.56 fact and read it back (tests only) }
      FStoreSelfCheck: Boolean;
      /// <summary>1.56: runs every registered routine-facts hook for one routine, in registration order.</summary>
      /// <param name="ACtx">The routine.</param>
      /// <param name="AFlows">Its data_flows rows; hooks append.</param>
      /// <param name="AFacts">The file's 1.56 facts; hooks append.</param>
      /// <exception cref="EStandDownTaken"><!-- drag-lint:auto exc -->via DRagLint.Core.ControlChannel.RaiseIfBatchStandDownTaken: maintenance stand-down taken</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractMainBlock (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractRoutine (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.RaiseIfBatchStandDownTaken, Hook</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.RaiseIfBatchStandDownTaken"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure RunRoutineFactsHooks(const ACtx: TRoutineFactsCtx; var AFlows: TArray<TDataFlowRow>;
        var AFacts: TExtFileFacts); static;
      /// <summary>1.56 store self-check: reads the file's 1.56 facts back through the store and compares
      /// them with what was written.</summary>
      /// <param name="AFileId">files.id of the file just written.</param>
      /// <param name="AFilePath">Its path (for the report line).</param>
      /// <param name="AFacts">The facts PutExtFacts was given.</param>
      /// <param name="ASymbolIds">Parse index -> symbols.id.</param>
      /// <exception cref="EInvalidOpException">A table reads back differently.</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreExtFacts (DRagLint.Core.Indexer.pas)</para>
      /// <para>Calls: DRagLint.Core.Indexer.SelfCheckExpect, DRagLint.Core.Indexer.SelfCheckRoutineReaders, DRagLint.Core.Indexer.SelfCheckSig/1, DRagLint.Core.Interfaces.ISymbolStore.GetCallLiteralArgs, DRagLint.Core.Interfaces.ISymbolStore.GetDsFieldAccesses, DRagLint.Core.Interfaces.ISymbolStore.GetLoopFacts, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtras, DRagLint.Core.Interfaces.ISymbolStore.HasV156Facts, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.ExtractFileName, System.SysUtils.Format/2, Writeln</para>
      /// <para>Reads: FStore</para>
      /// <seealso cref="DRagLint.Core.Indexer.SelfCheckExpect"/>
      /// <seealso cref="DRagLint.Core.Indexer.SelfCheckRoutineReaders"/>
      /// <seealso cref="DRagLint.Core.Indexer.SelfCheckSig"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetCallLiteralArgs"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetDsFieldAccesses"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure VerifyStoreSelfCheck(AFileId: Int64; const AFilePath: string; const AFacts: TExtFileFacts;
        const ASymbolIds: TDictionary<Integer, Int64>);
      { 1.71: keeps one routine's UI candidates until ApplyUiAffinity. Writer side of the walk only. }
      procedure HoldUiTouches(ASymbolId: Int64; const ATouches: TArray<TUiTouch>);
      { 1.71: writes ui_affinity of every routine this run held, against the finished store, so the
        answer does not depend on the order the files were walked in. Returns the rows written. }
      function ApplyUiAffinity: Integer;
      { 2.20: True when the run that stored this file was stopped before its facts were finished. }
      function FactsUnfinished(const AFilePath: string): Boolean;
    public
      /// <summary>1.56 (lane EXT-S): installs a per-routine extraction hook for every indexer of the
      /// process. Called from the `initialization` of the unit that owns the extraction
      /// (DRagLint.Index.FieldLineage, DRagLint.Index.DataFlowExc ...).</summary>
      /// <param name="AName">A short unique name ('field-lineage'); registering a name again replaces its hook.</param>
      /// <param name="AHook">The hook; nil removes the name.</param>
      /// <remarks>
      /// Not thread-safe: unit initialization only. Hooks run in registration order.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), DRagLint.Index.AliasFacts.TAliasFacts.RegisterHooks (DRagLint.Index.AliasFacts.pas), DRagLint.Index.FieldLineage.TFieldLineage.RegisterHooks (DRagLint.Index.FieldLineage.pas)</para>
      /// <para>Calls: Delete, System.SysUtils.SameText/2</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.CollectIncVariants"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      /// <summary>1.71 PARWALK: extract files on AWorkers threads; the caller's thread keeps admitting and
      /// storing them in walk order, so the rows are those of a one-thread run.</summary>
      /// <param name="AWorkers">Requested threads; capped to the logical processors - 2, in a 32-bit program also to 8. 1 or less = no
      /// worker: every file is extracted and stored inside IndexFile, as before.</param>
      /// <param name="AQueueMB">Most source megabytes admitted but not stored yet (memory cap of the
      /// queued results, which are some 20-50 times the source size). 0 = 32.</param>
      /// <remarks>Call once, before the first IndexFile / IndexFolder. With workers, IndexFile returns
      /// before the file is stored: call Drain before reading the store or ending the file batch.</remarks>
      procedure SetWorkers(AWorkers: Integer; AQueueMB: Integer = 0);
      /// <summary>1.71 PARWALK: stores every queued file, in walk order. A no-op without workers.</summary>
      /// <exception cref="EIndexWorkerFailed">A worker could not extract a file (its parse raised).</exception>
      procedure Drain;
      /// <summary>1.71 PARWALK: the number of extraction threads SetWorkers settled on (1 = none).</summary>
      /// <returns>1 or more.</returns>
      function Workers: Integer;
      class procedure RegisterRoutineFactsHook(const AName: string; AHook: TRoutineFactsHook); static;
      /// <summary>1.56: the names of the installed routine-facts hooks, in run order.</summary>
      /// <returns>Empty when none is installed.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: Copy</para>
      /// <para>Returns: Copy(FRoutineHookNames)</para>
      /// <para>Effect-free (proven)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AddExcludeRoot"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmitFile"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.AdmittedFiles"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts"/>
      /// <seealso cref="DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function RoutineFactsHookNames: TArray<string>; static;
  end;

/// <summary>True when a folder walk with AFilter prunes ADir by its own
/// properties: a built-in pruned name (__history, .git, node_modules, ...), a
/// name containing 'backup', a .scanignore marker inside it, or a base name
/// matching a GlobalExclude / SectionExclude glob (case-insensitive).</summary>
/// <param name="ADir">Directory path; a trailing delimiter is ignored.</param>
/// <param name="AFilter">The walk filter the indexer would use for ADir.</param>
/// <returns>True when TIndexer would not descend into ADir.</returns>
/// <remarks>
/// The one rule TIndexer.ShouldPruneDir applies, minus the per-run
/// --exclude-under roots, so a caller outside a walk (library-drift) decides
/// "is this root indexable at all" exactly as the walker does. A walk root is
/// tested too: a root whose own name matches an exclude yields no files.
/// Touches the file system (the .scanignore probe); thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.ShouldPruneDir (DRagLint.Core.Indexer.pas), DRagLint.Index.Drift.AnalyzeLibraryDrift/4 (DRagLint.Index.Drift.pas)</para>
/// <para>Calls: DRagLint.Index.Glob.TGlob.MatchesAny, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExtractFileName, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: True; False</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Index.Glob.TGlob.MatchesAny"/>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DirPrunedByFilter(const ADir: string; const AFilter: TWalkFilter): Boolean;

const
  /// <summary>150 EX3: project_settings.setting of the unit-scope rows (the .dproj
  /// DCC_Namespace list).</summary>
  PROJECT_SETTING_DCC_NAMESPACE = 'DCC_Namespace';
  /// <summary>1.69 FWREC-2: project_settings.setting of the framework row (the .dproj
  /// FrameworkType, one row, ordinal 0).</summary>
  PROJECT_SETTING_FRAMEWORK_TYPE = 'FrameworkType';
  /// <summary>2.1 N28: project_settings.setting of the member rows (the .dproj DCCReference
  /// list of units, full paths, ordinal = .dproj order). Additive: an older engine never reads it.</summary>
  PROJECT_SETTING_DCC_REFERENCE = 'DCCReference';
  /// <summary>2.5 DOFFINGERPRINT25: project_settings.setting of the legacy defines rows (the .cfg -D / .dof
  /// Conditionals= symbols a .dpr / .dpk with no .dproj was parsed with, LegacyProjectDefines order). Additive: an
  /// older engine never reads it; a program file with no legacy defines stores no row.</summary>
  PROJECT_SETTING_LEGACY_DEFINES = 'LegacyDefines';

/// <summary>2.1 PARWALK2: names the memory manager the host installed, for the DRAGLINT_PROFILE line
/// "INDEX WORKERS: N, memory manager: X".</summary>
/// <param name="AName">The manager's name (the CLI: "process heap"); '' = the host installed none, and the
/// line says "replaced" when another unit did, else "rtl".</param>
/// <remarks>Call once at start, before any index work; the line is printed in this unit's finalization.</remarks>
procedure SetIndexMemoryManagerName(const AName: string);

implementation

uses
  DRagLint.Preprocess { PP-Task-9: in-process directive preprocessor }
  , DRagLint.Parser.DocComments
  , DRagLint.Index.Glob
  , DRagLint.Core.Encoding
  , System.StrUtils
  , DRagLint.Core.FileTime
  , DRagLint.Core.FormText         { 2.7 EXTR27: the text of a binary form, a large form without its pictures }
  , DRagLint.Diagnostics.ParseCache { v(ADP2 T3): TAstParseCache.Clear -- bound the per-file tree cache }
  , DRagLint.Index.IncludeUses     { N-06: uses clauses written inside a depth-0 include }
  , DRagLint.Index.IndexFacts      { 2.6: symbol_facts.index_facts, what a routine promises about array indexes and sizes }
  , DRagLint.Index.DataFlowFacts   { taint T1: the per-routine data_flows rows, written beside symbol_facts }
  , DRagLint.Parser.DFMProps       { 151 ST: dfm_properties producer (lane Y2) }
  , DRagLint.Parser.Delphi13       { 1.69 INC-QNAME: TDelphi13Parser.ParseAsInclude }
, DRagLint.Parser.TextDoc        { 1.69 GDK-1: IsTextDocExt / IsRawBytesDocExt }
  , DRagLint.Index.CommentFacts    { 151 ST: comment_facts producer (lane W1) }
  , DRagLint.Core.ControlChannel   { 1.40 heartbeat: BeatProgress per indexed file }
  , DRagLint.Core.LintBudget       { 1.52 BUDGET: IsNearParseLimit / ParseLimitWarning }
  , System.RegularExpressions      { 150 EX3: ReadDprojUnitScopes }
  , DRagLint.Preprocess.Lexer      { 150 PP: LexDirectives for the pp_directives rows }
  , System.Math                    { 150 PP: InRange }
  , System.Generics.Defaults      { 1.52 EXTINC: TComparer for the include variants' order }
  , DRagLint.Preprocess.Decls      { INCRPP: IPPUnitSource / IPPUnitFiles -- which units an IF read }
  , DRagLint.Preprocess.Expr       { INCRPP: TPPValue, TPPNameKind (IPPUnitSource's signature) }
  , DRagLint.Index.PPUnitSource    { 1.52.3 INCRPP-LIMITS: IPPUnitDeps -- the units a used unit's constants read }
  , DRagLint.Preprocess.Profile    { 2.5 DOFDEFINES26: LegacyProjectDefines }
  ;

var
  GIndexMemoryManagerName: string;  // written once by the host before any index work (SetIndexMemoryManagerName), read in this unit's finalization; no thread writes it

procedure SetIndexMemoryManagerName(const AName: string);
begin
  GIndexMemoryManagerName:= AName;
end;

const
  BYTES_PER_KB = 1024; { GH #26: the size-skip warning and OversizeSkipped entries report whole KB }
  WORKER_QUEUE_SLOTS = 4096; { 2.1 PARWALK2: files handed to the workers but not taken yet }
  XORSHIFT_A = 13; { 2.1 PARWALK2: Marsaglia's xorshift32 triple (the jitter seam's generator) }
  XORSHIFT_B = 17;
  XORSHIFT_C = 5;
  JITTER_SEED_STEP = 7919; { 2.1 PARWALK2: one jitter seed per worker (a prime; small, so no overflow check fires) }

type
  /// <summary>INCRPP: passes every used-unit lookup of ONE host's preprocess on to the
  /// installed source and records which units the host itself asked (nested lookups --
  /// the source scanning a used unit -- are not the host's own and are not recorded).</summary>
  /// <remarks>Installed around one PreprocessReport call; the indexer is single-threaded.</remarks>
  TRecordingUnitSource = class(TInterfacedObject, IPPUnitSource)
  private
    FInner: IPPUnitSource;
    FDepth: Integer;
    FUnits: TList<string>;
  public
    /// <summary>Wraps AInner (not nil).</summary>
    /// <param name="AInner">The source every lookup is passed on to.</param>
    constructor Create(const AInner: IPPUnitSource);
    /// <summary>Frees the recorded list.</summary>
    destructor Destroy; override;
    /// <summary>Passes the lookup on; records AUnit when it is the host's own lookup.</summary>
    /// <param name="AUnit">The unit asked.</param>
    /// <param name="AName">The name asked.</param>
    /// <param name="AValue">The inner source's value.</param>
    /// <returns>The inner source's answer.</returns>
    function LookupInUnit(const AUnit, AName: string; out AValue: TPPValue): TPPNameKind;
    /// <summary>Passes the question on.</summary>
    /// <returns>The inner source's answer.</returns>
    function HasLibraryEvidence: Boolean;
    /// <summary>The project unit files of the recorded units (IPPUnitFiles of the inner
    /// source; none when it cannot tell), de-duplicated.</summary>
    /// <returns>Absolute paths; library units are left out.</returns>
    function UnitFiles: TArray<string>;
  end;

constructor TRecordingUnitSource.Create(const AInner: IPPUnitSource);
begin
  inherited Create;
  FInner:= AInner;
  FUnits:= TList<string>.Create;
end;

destructor TRecordingUnitSource.Destroy;
begin
  FUnits.Free;
  inherited Destroy;
end;

function TRecordingUnitSource.LookupInUnit(const AUnit, AName: string; out AValue: TPPValue): TPPNameKind;
begin
  if (FDepth = 0) and not FUnits.Contains(LowerCase(AUnit)) then FUnits.Add(LowerCase(AUnit));
  Inc(FDepth);
  try
    Result:= FInner.LookupInUnit(AUnit, AName, AValue);
  finally
    Dec(FDepth);
  end;
end;

function TRecordingUnitSource.HasLibraryEvidence: Boolean;
begin
  Result:= FInner.HasLibraryEvidence;
end;

function TRecordingUnitSource.UnitFiles: TArray<string>;
var
  Files: IPPUnitFiles;
  Deps : IPPUnitDeps;
begin
  Result:= nil;
  { 1.52.3 INCRPP-LIMITS: with the deps of each unit's scan, a constant defined through
    ANOTHER unit's constant re-parses the host too. }
  if Supports(FInner, IPPUnitDeps, Deps) then
  begin
    for var U: string in FUnits do
      for var P: string in Deps.UnitFileClosure(U) do
        if IndexText(P, Result) < 0 then Result:= Result + [P];
    Exit;
  end;
  if not Supports(FInner, IPPUnitFiles, Files) then Exit;
  for var U: string in FUnits do
  begin
    var P: string:= Files.UnitFilePath(U);
    if P <> '' then Result:= Result + [P];
  end;
end;

/// <summary>150 EX3: the unit scopes a .dproj names in its `&lt;DCC_Namespace&gt;`
/// elements, as written: every PropertyGroup (any condition) in document order,
/// split at `;`, trimmed, case-insensitively de-duplicated (first wins), the
/// `$(DCC_Namespace)` inheritance macro dropped.</summary>
/// <param name="ADprojPath">Path of the .dproj; a missing or unreadable file is no error.</param>
/// <returns>The scope names (`System`, `Winapi`, `Vcl`...); empty when the file is absent,
/// unreadable or names no scope. No Delphi defaults are added: a consumer that needs the
/// IDE's implied scopes adds its own (the macro is the only thing that refers to them).</returns>
/// <remarks>
/// The fact TIndexer stores per .dpr / .dpk (project_settings, setting DCC_Namespace) so a
/// bare `uses Forms` can be read as Vcl.Forms vs FMX.Forms by the project's own scope order.
/// Reads the file system; thread-safe.
/// </remarks>
/// <summary>1.69 FWREC-2: the first non-empty &lt;FrameworkType&gt; a .dproj names (any
/// PropertyGroup), trimmed, as written (VCL, FMX, None).</summary>
/// <param name="ADprojPath">Path of the .dproj; a missing or unreadable file is no error.</param>
/// <returns>One value, or empty when the file is absent, unreadable or names none.</returns>
/// <remarks>Stored per .dpr / .dpk (project_settings, setting FrameworkType); the files.framework
/// fallback of a project index reads it. Reads the file system; thread-safe.</remarks>
function ReadDprojFrameworkType(const ADprojPath: string): TArray<string>;
var
  Text: string;
begin
  Result:= nil;
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then Exit;
  try
    Text:= TFile.ReadAllText(ADprojPath);
  except  // same contract as ReadDprojUnitScopes: an unreadable .dproj is no framework row, never an index failure
    on EInOutError do Exit;
    on EFOpenError do Exit;
    on EEncodingError do Exit;
  end;
  for var M: TMatch in TRegEx.Matches(Text, '<FrameworkType\b[^>]*>([^<]*)</FrameworkType>', [roIgnoreCase]) do
    if Trim(M.Groups[1].Value) <> '' then
    begin
      Result:= [Trim(M.Groups[1].Value)];
      Exit;
    end;
end;

function ReadDprojUnitScopes(const ADprojPath: string): TArray<string>;
var
  Text: string;
begin
  Result:= nil;
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then Exit;
  try
    Text:= TFile.ReadAllText(ADprojPath);
  except  // an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
    on EInOutError do Exit; { includes EFileNotFoundException: deleted between Exists and the read }
    on EFOpenError do Exit;
    on EEncodingError do Exit;
  end;
  Result:= DprojUnitScopes(Text);
end;

{ 2.1 N28: the units a .dproj names (<DCCReference Include="x.pas">), full paths against the .dproj folder, in document order,
  case-insensitively de-duplicated (first wins). A .dcp / .res reference and an Include with a $(macro) are no unit. A missing
  or unreadable .dproj is no list, never an index failure (the contract of ReadDprojUnitScopes). Stored per .dpr / .dpk
  (project_settings, setting DCCReference): with the .dpr uses (unit_uses section 'program') it says where membership comes
  from -- dpr, dproj, or only the uses closure. Reads the file system; thread-safe. }
function ReadDprojMembers(const ADprojPath: string): TArray<string>;
var
  Text: string;
  Seen: TDictionary<string, Boolean>;
  Members: TList<string>;
begin
  Result:= nil;
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then Exit;
  try
    Text:= TFile.ReadAllText(ADprojPath);
  except  // same contract as ReadDprojUnitScopes: an unreadable .dproj is no member list, never an index failure
    on EInOutError do Exit;
    on EFOpenError do Exit;
    on EEncodingError do Exit;
  end;
  var Folder:= ExtractFilePath(TPath.GetFullPath(ADprojPath));
  Seen:= TDictionary<string, Boolean>.Create;
  Members:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, '<DCCReference\s+Include="([^"]+\.pas)"', [roIgnoreCase]) do
    begin
      var Include:= Trim(M.Groups[1].Value);
      if Include.Contains('$(') then Continue;
      var Full:= TPath.GetFullPath(TPath.Combine(Folder, Include));
      if Seen.ContainsKey(LowerCase(Full)) then Continue;
      Seen.Add(LowerCase(Full), True);
      Members.Add(Full);
    end;
    Result:= Members.ToArray;
  finally
    Members.Free;
    Seen.Free;
  end;
end;

{ 2.1 N28: a .dpr / .dpk whose sibling .dproj now says something else than the project_settings rows stored on it (unit scopes,
  framework, member list). The .dproj has no files row of its own, so an edit of the .dproj alone would leave the program file
  "up to date" and its rows stale; this makes the up-to-date tests re-parse it. False for every other file and for a program
  file the index does not hold yet. Reads the .dproj (and the legacy .cfg / .dof, 2.5 DOFFINGERPRINT25) and four settings of one file; called only for program files. }
function DprojFactsChanged(const AStore: ISymbolStore; const AFilePath: string): Boolean;

  function Same(const ALeft, ARight: TArray<string>): Boolean;
  begin
    Result:= string.Join(#0, ALeft) = string.Join(#0, ARight);
  end;

begin
  Result:= False;
  if not MatchText(ExtractFileExt(AFilePath), ['.dpr', '.dpk']) then Exit;
  var FileId:= AStore.FindFileIdByPath(AFilePath);
  if (FileId <= 0) or AStore.IsNonUnitFile(FileId) then Exit; { a non-unit stores no settings, so nothing here is out of date }
  var Dproj:= ChangeFileExt(AFilePath, '.dproj');
  Result:= not Same(ReadDprojMembers(Dproj), AStore.GetProjectSettings(PROJECT_SETTING_DCC_REFERENCE, FileId))
    or not Same(ReadDprojUnitScopes(Dproj), AStore.GetProjectSettings(PROJECT_SETTING_DCC_NAMESPACE, FileId))
    or not Same(ReadDprojFrameworkType(Dproj), AStore.GetProjectSettings(PROJECT_SETTING_FRAMEWORK_TYPE, FileId))
    or not Same(LegacyProjectDefines(AFilePath), AStore.GetProjectSettings(PROJECT_SETTING_LEGACY_DEFINES, FileId)); { 2.5 DOFFINGERPRINT25 }
end;

const
  { 150 PP: the directive words a pp_directives row is written for -- exactly the
    ones DRagLint.Lint.IfdefUndefined.ScanSource acts on. }
  PP_DIRECTIVE_WORDS: array[0..7] of string =
    ('define', 'undef', 'ifdef', 'ifndef', 'if', 'elseif', 'i', 'include');
  { 150 PP: the source extensions whose directives are recorded. }
  PP_DIRECTIVE_EXTS: array[0..3] of string = ('.pas', '.dpr', '.dpk', '.inc');
  FORM_EXTS: array[0..1] of string = ('.dfm', '.fmx');
  { The line-feed byte a directive's column is counted back to (lint DirectiveCol). }
  PP_LF_BYTE = 10;

// 150 PP: True when branch ACand is a better home than ABest (-1 = none yet) for
// a directive: deeper nesting wins; at equal nesting the later branch (a line
// shared by two branches belongs to the one it opens).
function IsInnerBranch(const ARegions: TArray<TPPRegion>; ACand, ABest: Integer): Boolean;
begin
  if ABest < 0 then Exit(True);
  if ARegions[ACand].Nesting <> ARegions[ABest].Nesting then
    Exit(ARegions[ACand].Nesting > ARegions[ABest].Nesting);
  Result:= ARegions[ACand].StartLine >= ARegions[ABest].StartLine;
end;

/// <summary>150 PP: the pp_directives rows of one file -- its define / undef /
/// test / include directives, every branch, in source order.</summary>
/// <param name="ASource">The file's raw bytes as read from disk.</param>
/// <param name="ARegions">The preprocess report's branches (may be empty).</param>
/// <returns>Empty when the text has none of these directives or cannot be decoded.</returns>
/// <remarks>Identity contract with DRagLint.Lint.IfdefUndefined.ScanSource: the
/// text is decoded exactly as TFile.ReadAllText decodes it (BOM, else the
/// default code page), lexed by the same LexDirectives, and Line / Col are
/// computed by the same rules (Line + 1; bytes since the last LF of the
/// UTF-8 re-encoding). The lint table path rebuilds its scan from these rows
/// and must give the scan's answer byte for byte (DLTester DLT.T4e5.PpDirectives).</remarks>
function BuildPpDirectiveRows(const ASource: TBytes; const ARegions: TArray<TPPRegion>): TArray<TPpDirectiveRow>;
var
  Enc   : TEncoding;
  Bom   : Integer;
  Text  : string;
  Bytes : TBytes;
  Chunks: TArray<TPPChunk>;
  Ch    : TPPChunk;
  Row   : TPpDirectiveRow;
  L     : TList<TPpDirectiveRow>;
  P     : Integer;
  Best  : Integer;
  I     : Integer;
  Len   : Integer;
begin
  Result:= nil;
  try
    Enc:= nil;
    Bom:= TEncoding.GetBufferEncoding(ASource, Enc);
    Text:= Enc.GetString(ASource, Bom, Length(ASource) - Bom);
  except  // undecodable text: no rows, which every reader takes as "not recorded" and answers by scanning the file itself (the lint's TryReadSource fails the same way)
    on E: EEncodingError do Exit;
  end;
  Chunks:= LexDirectives(Text);
  Bytes:= TEncoding.UTF8.GetBytes(Text);
  L:= TList<TPpDirectiveRow>.Create;
  try
    for Ch in Chunks do
    begin
      if (Ch.Kind <> ckDirective) or not MatchStr(Ch.Dir, PP_DIRECTIVE_WORDS) then Continue;
      Row:= Default(TPpDirectiveRow);
      Row.Ordinal  := L.Count;
      Row.Directive:= Ch.Dir;
      Row.Args     := Ch.Args;
      Row.Line     := Ch.Line + 1;
      Row.Offset   := Ch.SrcStart;
      P:= Ch.SrcStart - 1;
      while (P >= 0) and (P < Length(Bytes)) and (Bytes[P] <> PP_LF_BYTE) do Dec(P);
      Row.Col:= Ch.SrcStart - P;
      if MatchStr(Ch.Dir, ['define', 'undef', 'ifdef', 'ifndef']) and (Ch.Args <> '')
        and CharInSet(Ch.Args[1], ['A'..'Z', 'a'..'z', '_']) then
      begin
        Len:= 1;
        while (Len < Length(Ch.Args)) and CharInSet(Ch.Args[Len + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(Len);
        Row.Symbol:= Copy(Ch.Args, 1, Len);
      end;
      // The innermost branch holding the line; on a shared boundary line the later branch.
      Row.Region:= -1;
      Row.Branch:= -1;
      Best:= -1;
      for I:= 0 to High(ARegions) do
        if InRange(Row.Line, ARegions[I].StartLine, ARegions[I].EndLine) and IsInnerBranch(ARegions, I, Best) then
          Best:= I;
      if Best >= 0 then
      begin
        Row.Region:= ARegions[Best].Region;
        Row.Branch:= ARegions[Best].Branch;
      end;
      L.Add(Row);
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

// 1.67 COND-EXT: TPPReport.Conditionals as file_conditionals rows (same order: by symbol).
function ConditionalRows(const AConds: TArray<TPPConditional>): TArray<TFileConditionalRow>;
var
  I: Integer;
begin
  SetLength(Result, Length(AConds));
  for I:= 0 to High(AConds) do
  begin
    Result[I].Symbol:= AConds[I].Symbol;
    Result[I].Roles := AConds[I].Roles;
  end;
end;

// 2.13: the includes that were found.
function FoundProbes(const AProbes: TArray<TPPIncludeProbe>): TArray<TPPIncludeProbe>;
begin
  Result:= nil;
  for var Probe: TPPIncludeProbe in AProbes do
    if Probe.Path <> '' then Result:= Result + [Probe];
end;

// 1.69 COND-SEL-INACT: the scanned-only includes of a preprocess run (TPPReport.ScannedIncludes)
// that the run did not also enter (a resolved Probes path): the host's file_includes_inactive rows.
function InactiveIncludes(const AScanned: TArray<string>; const AProbes: TArray<TPPIncludeProbe>): TArray<string>;
begin
  Result:= nil;
  for var Path: string in AScanned do
  begin
    var Entered: Boolean:= False;
    for var Probe: TPPIncludeProbe in AProbes do
      if (Probe.Path <> '') and SameText(TPath.GetFullPath(Probe.Path), TPath.GetFullPath(Path)) then
      begin
        Entered:= True;
        Break;
      end;
    if not Entered then Result:= Result + [Path];
  end;
end;

// 1.69 PP-INC: the branch rows inside the includes a host run entered (TPPReport.IncludeRegions),
// as the store's rows (ISymbolStore.PutIncludeRegions groups them by entry and de-duplicates).
function IncludeRegionRows(const ARegs: TArray<TPPIncludeRegion>): TArray<TPpIncRegionRow>;
begin
  SetLength(Result, Length(ARegs));
  for var I: Integer:= 0 to High(ARegs) do
  begin
    Result[I].IncPath         := ARegs[I].Path;
    Result[I].Entry           := ARegs[I].Entry;
    Result[I].Region.Region   := ARegs[I].Region.Region;
    Result[I].Region.Branch   := ARegs[I].Region.Branch;
    Result[I].Region.Parent   := ARegs[I].Region.Parent;
    Result[I].Region.Nesting  := ARegs[I].Region.Nesting;
    Result[I].Region.Directive:= ARegs[I].Region.Directive;
    Result[I].Region.Condition:= ARegs[I].Region.Condition;
    Result[I].Region.StartLine:= ARegs[I].Region.StartLine;
    Result[I].Region.EndLine  := ARegs[I].Region.EndLine;
    Result[I].Region.Active   := ARegs[I].Region.Active;
  end;
end;

{ ---- 1.56 lane EXT-S: routine-facts hooks + the store self-check ---------------- }

class procedure TIndexer.RegisterRoutineFactsHook(const AName: string; AHook: TRoutineFactsHook);
var
  I: Integer;
begin
  for I:= 0 to High(FRoutineHookNames) do
    if SameText(FRoutineHookNames[I], AName) then
    begin
      if Assigned(AHook) then FRoutineHooks[I]:= AHook
      else
      begin
        Delete(FRoutineHookNames, I, 1);
        Delete(FRoutineHooks, I, 1);
      end;
      Exit;
    end;
  if not Assigned(AHook) then Exit;
  FRoutineHookNames:= FRoutineHookNames + [AName];
  FRoutineHooks    := FRoutineHooks + [AHook];
end;

class function TIndexer.RoutineFactsHookNames: TArray<string>;
begin
  Result:= Copy(FRoutineHookNames);
end;

class procedure TIndexer.RunRoutineFactsHooks(const ACtx: TRoutineFactsCtx; var AFlows: TArray<TDataFlowRow>;
  var AFacts: TExtFileFacts);
var
  Hook: TRoutineFactsHook;
begin
  for Hook in FRoutineHooks do
  begin
    RaiseIfBatchStandDownTaken; { 1.69 L-CTRLPIPE: a hook on a huge routine runs seconds; IndexFileBody's handler rolls back }
    Hook(ACtx, AFlows, AFacts);
  end;
end;

const
  SELF_CHECK_ENV      = 'DRAGLINT_TEST_V156_STORE';
  SELF_CHECK_HOOK     = 'v156-store-selfcheck';
  SELF_CHECK_CALLEE   = 'SelfCheckCall';
  SELF_CHECK_ARGS     = 2;
  SELF_CHECK_DATASET  = 'tblSelf';

var
  { the routine the self-check's indirect-edges pass links to itself (tests only) }
  GSelfCheckRoutineId: Int64 = 0;

{ The self-check hook: one synthetic row of every 1.56 per-file fact per routine, keyed on the
  routine's own position so a reader can tell the rows apart. Tests only (SELF_CHECK_ENV). }
procedure StoreSelfCheckHook(const ACtx: TRoutineFactsCtx; var AFlows: TArray<TDataFlowRow>; var AFacts: TExtFileFacts);
var
  A: TDsFieldAccessRow;
  L: TLoopFactRow;
  C: TCallLiteralArgRow;
  X: TSymbolExtraRow;
  F: TDataFlowRow;
begin
  if ACtx.IsMainBlock then Exit;
  A:= Default(TDsFieldAccessRow);
  A.SymbolId   := ACtx.Sym.Id;
  A.Mode       := DSFA_MODE_WRITE;
  A.Line       := ACtx.Sym.ImplStartLine;
  A.Col        := 1;
  A.Shape      := DSFA_SHAPE_BYNAME;
  A.DatasetText:= SELF_CHECK_DATASET;
  A.FieldName  := ACtx.Sym.Name;
  A.NameKind   := DSFA_NAME_LITERAL;
  A.Accessor   := 'AsInteger';
  A.RootKind   := DSFA_ROOT_OTHER;
  A.RootName   := SELF_CHECK_DATASET;
  A.RootIndex  := -1;
  A.StmtLine   := ACtx.Sym.ImplStartLine;
  A.StmtCol    := 1;
  AFacts.DsFieldAccesses:= AFacts.DsFieldAccesses + [A];
  L:= Default(TLoopFactRow);
  L.SymbolId := ACtx.Sym.Id;
  L.Parent   := -1;
  L.Kind     := LOOP_KIND_WHILE;
  L.StartLine:= ACtx.Sym.ImplStartLine;
  L.EndLine  := ACtx.Sym.ImplEndLine;
  AFacts.LoopFacts:= AFacts.LoopFacts + [L];
  C:= Default(TCallLiteralArgRow);
  C.SymbolId  := ACtx.Sym.Id;
  C.CallLine  := ACtx.Sym.ImplStartLine;
  C.CallCol   := 1;
  C.CalleeName:= SELF_CHECK_CALLEE;
  C.ArgIndex  := 1;
  C.ArgCount  := SELF_CHECK_ARGS;
  C.LitLine   := ACtx.Sym.ImplStartLine;
  C.LitCol    := 1;
  C.LitKind   := CLA_KIND_STRING;
  C.Value     := ACtx.Sym.Name;
  AFacts.CallLiteralArgs:= AFacts.CallLiteralArgs + [C];
  X:= Default(TSymbolExtraRow);
  X.SymbolIdx  := ACtx.SymbolIdx;
  X.NoReturn   := NORETURN_DIRECTIVE;
  X.VariantPart:= 0;
  X.ParamMode  := PARAM_MODE_OUT;
  X.ParamIndex := -1;
  AFacts.SymbolExtras:= AFacts.SymbolExtras + [X];
  F:= Default(TDataFlowRow);
  F.SymbolId:= ACtx.Sym.Id;
  F.DstKind := DF_DST_DSFIELD;
  F.DstLine := ACtx.Sym.ImplStartLine;
  F.DstCol  := 1;
  F.DstIndex:= -1;
  F.DstName := ACtx.Sym.Name;
  F.SrcKind := DF_SRC_EXCEPT;
  F.SrcIndex:= -1;
  F.ValClass:= DF_VAL_INT;
  AFlows:= AFlows + [F];
end;

{ The self-check's indirect-edges pass: prints what the reader sees from the PREVIOUS run, then
  returns one edge (the last routine indexed -> itself). Tests only. }
function StoreSelfCheckIndirect(const AStore: ISymbolStore; const AExtraStores: TArray<ISymbolStore>): TArray<TIndirectEdgeRow>;
var
  E: TIndirectEdgeRow;
begin
  Writeln(Format('%s: indirect-read=%d', [SELF_CHECK_HOOK, Length(AStore.GetIndirectEdges(0, 0))]));
  Result:= nil;
  if GSelfCheckRoutineId <= 0 then Exit;
  E:= Default(TIndirectEdgeRow);
  E.CallerId  := GSelfCheckRoutineId;
  E.TargetId  := GSelfCheckRoutineId;
  E.Kind      := IE_KIND_METHOD_POINTER;
  E.ViaText   := 'FSelfCheck';
  E.Confidence:= IE_CONF_RESOLVED;
  Result:= [E];
end;

{ The comparable text of one row: every field the store round-trips, ids and ordinals left out. }
function SelfCheckSig(const R: TDsFieldAccessRow): string; overload;
begin
  Result:= string.Join('|', [IntToStr(R.SymbolId), R.Mode, IntToStr(R.Line), IntToStr(R.Col), R.Shape, R.DatasetText,
    R.FieldText, R.FieldName, R.NameKind, R.NameText, R.Accessor, R.RootKind, R.RootName, IntToStr(R.RootIndex),
    R.WithCtx, IntToStr(R.RhsStartLine), IntToStr(R.RhsEndLine), IntToStr(R.StmtLine), IntToStr(R.StmtCol)]);
end;

function SelfCheckSig(const R: TLoopFactRow): string; overload;
begin
  Result:= string.Join('|', [IntToStr(R.SymbolId), IntToStr(R.Parent), R.Kind, IntToStr(R.StartLine), IntToStr(R.StartCol),
    IntToStr(R.EndLine), IntToStr(R.EndCol), IntToStr(R.CondStartLine), IntToStr(R.CondEndLine)]);
end;

function SelfCheckSig(const R: TCallLiteralArgRow): string; overload;
begin
  Result:= string.Join('|', [IntToStr(R.SymbolId), IntToStr(R.CallLine), IntToStr(R.CallCol), R.CalleeName, R.ReceiverText,
    IntToStr(R.ArgIndex), IntToStr(R.ArgCount), IntToStr(R.LitLine), IntToStr(R.LitCol), R.LitKind, R.Value]);
end;

function SelfCheckSig(const R: TSymbolExtraRow): string; overload;
begin
  Result:= string.Join('|', [IntToStr(R.NoReturn), IntToStr(R.VariantPart), BoolToStr(R.VariantTag, True), R.ParamMode,
    IntToStr(R.ParamIndex), R.VariantPath]);
end;

procedure SelfCheckExpect(ACond: Boolean; const AWhat, AFilePath: string);
begin
  if not ACond then
    raise EInvalidOpException.CreateFmt('%s: %s reads back differently for %s', [SELF_CHECK_HOOK, AWhat, AFilePath]);
end;

{ symbol_facts.must_writes of one routine: what the analysis wrote must read back unchanged. Prints
  the value, so the runner pins the REAL emitter's answer per routine. Tests only. }
procedure SelfCheckMustWrites(const AStore: ISymbolStore; const ASym: TSymbol; const AWritten, AFilePath: string);
begin
  SelfCheckExpect(AStore.GetSymbolFacts(ASym.Id).MustWrites = AWritten, 'symbol_facts.must_writes', AFilePath);
  Writeln(Format('%s: must file=%s routine=%s must_writes=[%s]', [SELF_CHECK_HOOK, ExtractFileName(AFilePath),
    ASym.Name, AWritten]));
end;

{ The by-routine and by-name readers, for the routine one seeded ds_field_accesses row belongs to. }
procedure SelfCheckRoutineReaders(const AStore: ISymbolStore; AFileId: Int64; const AFilePath: string;
  const ASeed: TDsFieldAccessRow);
var
  Flows: TArray<TDataFlowRow>;
  Flow : TDataFlowRow;
  Seen : Integer;
begin
  { v156 INT: the real emitters (EXT-B2 / EXT-B3) write rows of the same routine beside the seed, so the
    by-routine readers are held to "the seed is there", not to "the seed is alone" }
  SelfCheckExpect(Length(AStore.GetDsFieldAccesses(0, ASeed.SymbolId)) >= 1, 'ds_field_accesses by routine', AFilePath);
  SelfCheckExpect(Length(AStore.GetLoopFacts(0, ASeed.SymbolId)) >= 1, 'loop_facts by routine', AFilePath);
  SelfCheckExpect(Length(AStore.GetCallLiteralArgs(AFileId, ASeed.Line, ASeed.Col)) >= 1, 'call_literal_args by call', AFilePath);
  SelfCheckExpect(Length(AStore.FindCallLiteralArgs(SELF_CHECK_CALLEE, ASeed.FieldName)) >= 1, 'call_literal_args by name', AFilePath);
  Flows:= AStore.GetDataFlowsOf(ASeed.SymbolId, DF_DST_DSFIELD);
  Seen:= 0;
  for Flow in Flows do
    if (Flow.DstName = ASeed.FieldName) and (Flow.ValClass = DF_VAL_INT) and (Flow.SrcKind = DF_SRC_EXCEPT) then Inc(Seen);
  SelfCheckExpect(Seen = 1, 'data_flows seeded dsfield row', AFilePath);
end;

procedure TIndexer.VerifyStoreSelfCheck(AFileId: Int64; const AFilePath: string; const AFacts: TExtFileFacts;
  const ASymbolIds: TDictionary<Integer, Int64>);
var
  Dfa  : TArray<TDsFieldAccessRow>;
  Loops: TArray<TLoopFactRow>;
  Cla  : TArray<TCallLiteralArgRow>;
  Sid  : Int64;
  I    : Integer;
begin
  SelfCheckExpect(FStore.HasV156Facts, 'HasV156Facts', AFilePath);
  Dfa  := FStore.GetDsFieldAccesses(AFileId, 0);
  Loops:= FStore.GetLoopFacts(AFileId, 0);
  Cla  := FStore.GetCallLiteralArgs(AFileId, 0, 0);
  SelfCheckExpect(Length(Dfa) = Length(AFacts.DsFieldAccesses), 'ds_field_accesses count', AFilePath);
  SelfCheckExpect(Length(Loops) = Length(AFacts.LoopFacts), 'loop_facts count', AFilePath);
  SelfCheckExpect(Length(Cla) = Length(AFacts.CallLiteralArgs), 'call_literal_args count', AFilePath);
  SelfCheckExpect(Length(FStore.GetSymbolExtras(AFileId)) = Length(AFacts.SymbolExtras), 'symbol_extras count', AFilePath);
  for I:= 0 to High(Dfa) do
  begin
    SelfCheckExpect(Dfa[I].Ordinal = I, 'ds_field_accesses ordinal', AFilePath);
    SelfCheckExpect(SelfCheckSig(Dfa[I]) = SelfCheckSig(AFacts.DsFieldAccesses[I]), 'ds_field_accesses row', AFilePath);
    if AFacts.DsFieldAccesses[I].DatasetText = SELF_CHECK_DATASET then
      SelfCheckRoutineReaders(FStore, AFileId, AFilePath, AFacts.DsFieldAccesses[I]);
  end;
  for I:= 0 to High(Loops) do
    SelfCheckExpect(SelfCheckSig(Loops[I]) = SelfCheckSig(AFacts.LoopFacts[I]), 'loop_facts row', AFilePath);
  for I:= 0 to High(Cla) do
    SelfCheckExpect(SelfCheckSig(Cla[I]) = SelfCheckSig(AFacts.CallLiteralArgs[I]), 'call_literal_args row', AFilePath);
  for var Item in AFacts.SymbolExtras do
  begin
    SelfCheckExpect(ASymbolIds.TryGetValue(Item.SymbolIdx, Sid), 'symbol_extras id', AFilePath);
    SelfCheckExpect(SelfCheckSig(FStore.GetSymbolExtra(Sid)) = SelfCheckSig(Item), 'symbol_extras row', AFilePath);
  end;
  SelfCheckExpect(FStore.GetSymbolExtra(-1).ParamIndex = -1, 'symbol_extras default', AFilePath);
  Writeln(Format('%s: ok file=%s dfa=%d loops=%d cla=%d syx=%d', [SELF_CHECK_HOOK, ExtractFileName(AFilePath),
    Length(Dfa), Length(Loops), Length(Cla), Length(AFacts.SymbolExtras)]));
end;

constructor TIndexer.Create(const AStore: ISymbolStore; const AParsers: TArray<IParser>; const ADocConfig: TDocConfig);
var
  P: IParser;
begin
  inherited Create;
  FStore    := AStore;
  FDocConfig:= ADocConfig;
  FParsers:= TList<IParser>.Create;
  FExcludeRoots:= TList<string>.Create;
  FVisited     := TList<string>.Create;
  FVisitedKeys := TDictionary<string, Boolean>.Create;
  FReadStamps  := TDictionary<string, TPair<Int64, Int64>>.Create;
  FHeld        := TList<THeldFieldFacts>.Create;
  FErrorFiles  := THashSet<string>.Create;
  FPassedOver  := THashSet<string>.Create;
  FHeldUi      := TList<THeldUiFacts>.Create;
  FWorkers    := 1;
  FPending    := TQueue<TPending>.Create;
  FFailures   := TQueue<TWorkerFailure>.Create;
  FPendingKeys:= TDictionary<string, Integer>.Create;
  FIntern      := TDictionary<string, string>.Create;
  FParsedPaths := TDictionary<string, string>.Create;
  FMarked      := TList<string>.Create;
  FIgnoreStack:= nil;
  { PP-Task-9: safe default -- preprocessing OFF until a caller opts in via
    SetPreprocess. A bare TIndexer (tests, embedders) keeps the pre-Task-9 raw
    all-branch behaviour; the CLI enables it by default (--no-preprocess opts
    out). FProfile stays empty (an empty profile = no seeded defines). }
  FPreprocessEnabled := False;
  FPreprocessFellBack:= False;
  FIncludeContext    := False;
  FIncContexts       := TObjectDictionary<string, TList<TIncInclusion>>.Create([doOwnsValues]);
  { v0.45: default filter preserves prior behaviour -- only MS*.SQL indexed. }
  FWalkFilter:= TWalkFilter.Create;
  FTestFailFileName:= GetEnvironmentVariable('DRAGLINT_INDEX_TEST_FAIL_FILE');
  { 1.56 EXT-S: the store self-check of DLTester DLT.T4ds7.ExtsSchema (never set in production) }
  FStoreSelfCheck:= GetEnvironmentVariable(SELF_CHECK_ENV) = '1';
  if FStoreSelfCheck then
  begin
    RegisterRoutineFactsHook(SELF_CHECK_HOOK, StoreSelfCheckHook);
    TIndexPassHooks.RegisterIndirectEdges(StoreSelfCheckIndirect);
  end;
  for P in AParsers do FParsers.Add(P);
end;

constructor TIndexer.Create(const AStore: ISymbolStore; const AParsers: TArray<IParser>);
begin
  Create(AStore, AParsers, DefaultDocConfig);
end;

destructor TIndexer.Destroy;
begin
  FParsers.Free;
  FExcludeRoots.Free;
  FVisited.Free;
  FVisitedKeys.Free;
  FReadStamps.Free;
  FreeAndNil(FPages);
  FIntern.Free;
  FParsedPaths.Free;
  FUnfinished.Free;
  FMarked.Free;
  FHeld.Free;
  FHeldUi.Free;
  FErrorFiles.Free;
  FPassedOver.Free;
  FIgnoreStack.Free;
  FIncContexts.Free;
  if FTodo <> nil then
  begin
    FTodo.DoShutDown;          { the workers' PopItem returns; they end }
    for var T: TThread in FPool do T.WaitFor;
    FPool.Free;
    while FPending.Count > 0 do FPending.Dequeue.Free; { an aborted run: queued files are not stored }
    FTodo.Free;
    FWake.Free;
  end;
  FPending.Free;
  FFailures.Free;
  FPendingKeys.Free;
  FStore:= nil;
  inherited;
end;

function TIndexer.Intern(const A: TArray<string>): TArray<string>;
var
  I: Integer;
  S: string;
begin
  SetLength(Result, Length(A));
  for I:= 0 to High(A) do
  begin
    if not FIntern.TryGetValue(A[I], S) then
    begin
      S:= A[I];
      FIntern.Add(S, S);
    end;
    Result[I]:= S;
  end;
end;

const
  { 1.52.3 INCR-BASEFIELD: separator of the ANCESTOR_FILES_META_KEY list. }
  ANCESTOR_FILES_SEP = '|';

type
  { v23 (spec F2/F3), private to ApplyInheritedFieldFacts. One ancestor field:
    its declared spelling and the RANK of the ancestor that declares it (0 =
    nearest, in GetTransitiveAncestors' BFS order). }
  TAncField = record
    Display: string;
    Rank   : Integer;
  end;

  { lower-cased field name -> TAncField for one owning class's whole ancestor
    chain; RankCount is kept beside it so Merge can walk rank 0..RankCount-1
    without re-deriving it from the dictionary. }
  TFieldMap = class
    Fields   : TDictionary<string, TAncField>;
    RankCount: Integer;
    { 1.52.3 INCR-BASEFIELD: the files declaring a resolved ancestor, nearest first,
      once each -- whether or not that ancestor has a field. }
    Files    : TArray<string>;
    constructor Create;
    destructor Destroy; override;
  end;

constructor TFieldMap.Create;
begin
  inherited Create;
  Fields   := TDictionary<string, TAncField>.Create;
end;

destructor TFieldMap.Destroy;
begin
  Fields.Free;
  inherited Destroy;
end;

procedure TIndexer.HoldUiTouches(ASymbolId: Int64; const ATouches: TArray<TUiTouch>);
var
  H    : THeldUiFacts  ;
  Names: TArray<string>;
begin
  H.SymbolId:= ASymbolId;
  SetLength(H.Touches, Length(ATouches));
  for var I: Integer:= 0 to High(ATouches) do
  begin
    Names:= Intern([ATouches[I].Display, ATouches[I].TypeName]);
    H.Touches[I].Display := Names[0];
    H.Touches[I].TypeName:= Names[1];
    H.Touches[I].IsGlobal:= ATouches[I].IsGlobal;
  end;
  FHeldUi.Add(H);
end;

function TIndexer.FactsUnfinished(const AFilePath: string): Boolean;
begin
  if FUnfinished = nil then
  begin
    FUnfinished:= TDictionary<string, Boolean>.Create;
    for var P: string in FStore.FactsPendingFiles do FUnfinished.AddOrSetValue(P, True);
  end;
  Result:= (FUnfinished.Count > 0) and FUnfinished.ContainsKey(LowerCase(TPath.GetFullPath(StringReplace(AFilePath, '/', '\', [rfReplaceAll]))));
end;

function TIndexer.ApplyUiAffinity: Integer;
var
  UiTypes: TDictionary<string, Boolean>; { one memo for the run: the walk is over, no class can still appear }
  Pending: TSymbolFactsPending         ;
  Facts  : TSymbolFacts                ;
  Found  : TSymbolFacts                ;
begin
  Result := 0;
  Pending:= Default(TSymbolFactsPending);
  UiTypes:= TDictionary<string, Boolean>.Create;
  try
    for var H: THeldUiFacts in FHeldUi do
    begin
      Pending.UiTouches:= H.Touches;
      Found:= Default(TSymbolFacts);
      CompleteSymbolFacts(FStore, 0, Pending, UiTypes, Found); { no ReturnTypeGate, so no file id needed }
      if Found.UiAffinity = '' then Continue; { what the walk stored }
      Facts:= FStore.GetSymbolFacts(H.SymbolId);
      if not Facts.Present then Continue;
      Facts.UiAffinity:= Found.UiAffinity;
      FStore.PutSymbolFacts(Facts);
      Inc(Result);
    end;
  finally
    UiTypes.Free;
    FHeldUi.Clear;
  end;
end;

function TIndexer.ApplyInheritedFieldFacts: Integer;
var
  AncFields: TObjectDictionary<Int64, TFieldMap>;
  FilePaths: TDictionary<Int64, string>;           { INCR-BASEFIELD: files.id -> path, per run }
  Deps     : TObjectDictionary<string, TList<string>>; { INCR-BASEFIELD: lower host path -> ancestor files }

  { INCR-BASEFIELD: appends the file AFileId names to AMap.Files, once. }
  procedure AddAncestorFile(AMap: TFieldMap; AFileId: Int64);
  var
    P: string;
  begin
    if AFileId <= 0 then Exit;
    if not FilePaths.TryGetValue(AFileId, P) then
    begin
      P:= FStore.GetFilePath(AFileId);
      FilePaths.Add(AFileId, P);
    end;
    if (P <> '') and (IndexText(P, AMap.Files) < 0) then AMap.Files:= AMap.Files + [P];
  end;

  { INCR-BASEFIELD: AHostPath's routine held names for a class whose ancestors live in
    AFiles; every one of them that is not the host itself joins the host's list. }
  procedure NoteAncestorFiles(const AHostPath: string; const AFiles: TArray<string>);
  var
    L: TList<string>;
  begin
    if Length(AFiles) = 0 then Exit;
    if not Deps.TryGetValue(LowerCase(AHostPath), L) then
    begin
      L:= TList<string>.Create;
      Deps.Add(LowerCase(AHostPath), L);
    end;
    for var P: string in AFiles do
      if not SameText(TPath.GetFullPath(P), TPath.GetFullPath(AHostPath))
        and (IndexText(P, L.ToArray) < 0) then L.Add(P);
  end;

  { INCR-BASEFIELD: writes each parsed file's ancestor-file list (an empty one clears a
    stale record); a list that did not change is not written. }
  procedure StoreAncestorFiles;
  var
    L: TList<string>;
  begin
    for var Pair: TPair<string, string> in FParsedPaths do
    begin
      var NewList: string:= '';
      if Deps.TryGetValue(Pair.Key, L) then NewList:= string.Join(ANCESTOR_FILES_SEP, L.ToArray);
      var Key: string:= ANCESTOR_FILES_META_KEY + LowerCase(TPath.GetFullPath(StringReplace(Pair.Value, '/', '\', [rfReplaceAll])));
      if FStore.GetMetaValue(Key) <> NewList then FStore.SetMetaValue(Key, NewList);
    end;
  end;

  function FieldsOfAncestors(AClassId: Int64): TFieldMap;
  var
    A   : TTypeAncestor;
    Kid : TSymbol;
    F   : TAncField;
    Rank: Integer;
  begin
    if AncFields.TryGetValue(AClassId, Result) then Exit;
    Result:= TFieldMap.Create;
    AncFields.Add(AClassId, Result);
    Rank:= 0;
    // GetTransitiveAncestors is a BFS: direct ancestors first, then theirs --
    // which is exactly the nearest-first order F3 asks for. An unresolved
    // edge contributes nothing (F6: absence, never a guess). A name already
    // seen at a nearer rank keeps that rank (nearest ancestor wins).
    for A in FStore.GetTransitiveAncestors(AClassId) do
    begin
      if not (A.Resolved and (A.SymbolId > 0)) then Continue;
      AddAncestorFile(Result, A.FileId);
      for Kid in FStore.FindAllChildSymbols(A.SymbolId) do
        if (Kid.Kind = skField) and not Result.Fields.ContainsKey(LowerCase(Kid.Name)) then
        begin
          F.Display:= Kid.Name;
          F.Rank   := Rank;
          Result.Fields.Add(LowerCase(Kid.Name), F);
        end;
      Inc(Rank);
    end;
    Result.RankCount:= Rank;
  end;

  // ORDER RULE (spec F3, ruling R12): own names first (already deduped, body
  // order), then the inherited names NEAREST ANCESTOR FIRST, and within one
  // ancestor in the EXISTING sort order of reads/writes_fields -- which is
  // BODY order, i.e. the order the names were held in, NOT the ancestor's
  // declaration order. So for rank 0..RankCount-1: walk AHeld in held order
  // and append every name that is a field of THAT rank. A held name can never
  // be an own field (F4: it was classified before it was held), and each
  // name lands in exactly one rank, so a plain IndexOf guard is enough.
  // Capped and suffixed by the SAME rule the parse-time string used.
  function Merge(const AOwn, AHeld: TArray<string>; AMap: TFieldMap): string;
  var
    L   : TList<string>;
    S   : string;
    F   : TAncField;
    Rank: Integer;
  begin
    L:= TList<string>.Create;
    try
      for S in AOwn do L.Add(S);
      for Rank:= 0 to AMap.RankCount - 1 do
        for S in AHeld do
          if (AMap.Fields.TryGetValue(LowerCase(S), F) and (F.Rank = Rank)) and (L.IndexOf(F.Display) < 0) then L.Add(F.Display);
      Result:= JoinCappedDisplay(L, FIELD_RW_CAP);
    finally
      L.Free;
    end;
  end;

var
  H     : THeldFieldFacts;
  Map   : TFieldMap;
  Facts : TSymbolFacts;
  NewR, NewW: string;
begin
  Drain; { 1.71 PARWALK }
  Result:= ApplyUiAffinity;
  if (FHeld.Count = 0) and (FParsedPaths.Count = 0) then Exit; // F7: nothing parsed, nothing to do, print nothing
  AncFields:= TObjectDictionary<Int64, TFieldMap>.Create([doOwnsValues]);
  FilePaths:= TDictionary<Int64, string>.Create;
  Deps     := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  try
    for H in FHeld do
    begin
      Map:= FieldsOfAncestors(H.ClassId);
      NoteAncestorFiles(H.FilePath, Map.Files);
      if Map.Fields.Count = 0 then Continue;
      NewR:= Merge(H.OwnReads , H.HeldReads , Map);
      NewW:= Merge(H.OwnWrites, H.HeldWrites, Map);
      Facts:= FStore.GetSymbolFacts(H.SymbolId);
      if not Facts.Present then Continue;
      if (NewR = Facts.ReadsFields) and (NewW = Facts.WritesFields) then Continue;
      Facts.ReadsFields := NewR;
      Facts.WritesFields:= NewW;
      FStore.PutSymbolFacts(Facts);
      Inc(Result);
    end;
    StoreAncestorFiles;
    { 2.20: LAST. A run stopped anywhere above keeps its marks, and the next one reads these files again. }
    TestGate('facts-marks');
    if not FKeepMarks then
    begin
      FStore.ClearFactsPending(FMarked.ToArray);
      if FUnfinished <> nil then { nil: a run that reads every file anyway never asked }
        for var P: string in FMarked do FUnfinished.Remove(LowerCase(TPath.GetFullPath(StringReplace(P, '/', '\', [rfReplaceAll]))));
      FMarked.Clear;
    end;
  finally
    Deps.Free;
    FilePaths.Free;
    AncFields.Free;
    FHeld.Clear;
    FIntern.Clear;
    FParsedPaths.Clear;
  end;
end;

function TIndexer.SkippedUpToDate: Integer;
begin
  Result:= FSkippedUpToDate;
end;

function TIndexer.ParsedFiles: Integer;
begin
  Result:= FParsedFiles;
end;

function TIndexer.FailedFiles: Integer;
begin
  Drain;
  Result:= FFailedFiles;
end;

function TIndexer.OversizeSkipped: TArray<string>;
begin
  Result:= FOversizeSkipped;
end;

function TIndexer.ParseErrorFiles: Integer;
begin
  Drain;
  if not FDeferIncReports then FlushDeferredIncReports; { 2.14: a project run has no end of a walk }
  Result:= FParseErrorFiles;
end;

function TIndexer.SkippedNonUnitFiles: Integer;
begin
  Result:= FSkippedNonUnit;
end;

function TIndexer.LeftOut: TLeftOutCounts;
begin
  var Errors: Integer:= ParseErrorFiles; { waits, and judges the includes that wait: before FLeftOut is copied }
  Result:= FLeftOut;
  Result.ParseErrors:= Errors;
end;

procedure TIndexer.SetLibraryFiles(AValue: Boolean);
begin
  Drain;
  FLibraryFiles:= AValue;
end;

procedure TIndexer.LeaveOutFiles(const AFiles: TArray<string>);
begin
  for var Path: string in AFiles do FPassedOver.Add(LowerCase(Path));
end;

function TIndexer.VisitedFiles: TArray<string>;
begin
  Result:= FVisited.ToArray;
end;

function TIndexer.RereadEditedFiles: TArray<string>;
begin
  Drain;
  Result:= nil;
  for var Path: string in FVisited do
  begin
    var Seen: TPair<Int64, Int64>;
    if not FReadStamps.TryGetValue(LowerCase(Path), Seen) or not TFile.Exists(Path) then Continue;
    if (FileMTimeUnix(Path) <> Seen.Key) or ((Seen.Value >= 0) and (TFile.GetSize(Path) <> Seen.Value)) then Result:= Result + [Path];
  end;
  for var Edited: string in Result do IndexFile(Edited);
  Drain;
end;

procedure TIndexer.AddExcludeRoot(const APath: string);
var
  Norm: string;
begin
  if APath = '' then Exit;
  { 2.4 IDXFLAGS24: normalised as PathsUnderExcludeRoots (DRagLint.CLI) does -- `/` -> `\` and a relative
    root expanded against the current directory -- so `--exclude-under sub` or `C:/x/sub` prunes the
    walk instead of matching nothing. Whole path segments: the trailing `\` keeps `win` off `winrt`. }
  Norm:= LowerCase(IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(ExpandFileName(APath.Replace('/', '\')))));
  if not FExcludeRoots.Contains(Norm) then FExcludeRoots.Add(Norm);
end;

procedure TIndexer.SetForceReparse(AValue: Boolean);
begin
  FForceReparse:= AValue;
end;

function TIndexer.IndexPages: TIndexPages;
begin
  if FPages = nil then FPages:= TIndexPages.Create(FStore);
  Result:= FPages;
end;

procedure TIndexer.SetDepthCheck(AOn, ADeep: Boolean);
begin
  FDepthCheck:= AOn;
  FDepthDeep := ADeep;
end;

function TIndexer.DepthReparsed: Integer;
begin
  Result:= FDepthReparsed;
end;

{ A Pascal source with its own parse: the depth of a .dfm / .sql / .inc row says nothing. }
function IsDelphiUnitFile(const APath: string): Boolean;
begin
  Result:= MatchText(ExtractFileExt(APath), ['.pas', '.dpr', '.dpk']);
end;

{ 2.4 IDXFLAGS24 (DEEPLIB24 finding 1). The depth is not in the indexer fingerprint, and adding it there
  would change the stamp of every existing database. The store answers instead (ISymbolStore.FileIsDeep). }
function TIndexer.StoredDepthDiffers(const APath: string): Boolean;
begin
  Result:= False;
  if not (FDepthCheck and IsDelphiUnitFile(APath)) then Exit;
  var Id: Int64:= FStore.FindFileIdByPath(APath);
  if Id <= 0 then Exit;
  Result:= FStore.FileIsDeep(Id) <> FDepthDeep;
  if Result then
    Inc(FDepthReparsed);
end;

procedure TIndexer.SetResumeFingerprint(const AFingerprint: string);
begin
  FResumeFingerprint:= AFingerprint;
end;

function TIndexer.IsUnderExcludeRoot(const APath: string): Boolean;
var
  L   : string;
  Root: string;
begin
  Result:= False;
  if FExcludeRoots.Count = 0 then Exit;
  L:= LowerCase(ExpandFileName(APath.Replace('/', '\'))); { 2.4 IDXFLAGS24: the same form AddExcludeRoot stores }
  for Root in FExcludeRoots do
    if StartsStr(Root, L) then Exit(True);
end;

procedure TIndexer.SetWalkFilter(const AFilter: TWalkFilter);
begin
  FWalkFilter:= AFilter;
  { (Re)create the ignore stack when UseIgnoreFiles is toggled. }
  FreeAndNil(FIgnoreStack);
  if FWalkFilter.UseIgnoreFiles then FIgnoreStack:= TIgnoreStack.Create;
end;

procedure TIndexer.SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile; const AProfileDigest: string);
begin
  { PP-Task-9: latch the per-run flag + profile. Reset the one-shot fallback
    latch so each run gets its own first-fallback log line. }
  FPreprocessEnabled := AEnabled;
  FProfile           := AProfile;
  FProfileDigest     := AProfileDigest; { 1.67 COND-EXT }
  FPreprocessFellBack:= False;
  { extractor 1.27.0: the facts analyzer (TSymbolFactsAnalyzer) reads its tree
    from TAstParseCache, which only lint / lint-all ever configured. So under
    `index` every symbol came from THIS preprocessed parse and every symbol_facts
    row beside it from a RAW re-parse -- in which the grammar keeps the FIRST
    branch of an IFDEF, so a routine whose inactive first branch held the logic
    got that branch's complexity, reads/writes and SQL. Same switch, same
    profile, so both parses see the same branches. }
  TAstParseCache.SetPreprocess(AEnabled, AProfile);
end;

procedure TIndexer.SetIncludeContext(AEnabled: Boolean; const ASearchPaths: TArray<string>);
begin
  FIncludeContext:= AEnabled;
  FIncSearchPaths:= ASearchPaths;
  FIncSearchKey  := '';
  FIncContexts.Clear;
end;

procedure TIndexer.RememberIncludeSites(const AHostPath: string; const ASites: TArray<TPPIncludeSite>;
  const AProbes: TArray<TPPIncludeProbe>; const AUnitFiles: TArray<string>; AKeepContexts: Boolean);
const
  SEARCH_KEY_LEN = 16;   { hexadecimal digits: enough to tell the few search paths of one database apart }
var
  Paths: TList<string>;
  Seen : TList<string>;
  Site : TPPIncludeSite;

  { INCRPP: one more entry of the recorded list, once (case-insensitive). }
  procedure AddEntry(const AEntry: string);
  begin
    if Seen.Contains(LowerCase(AEntry)) then Exit;
    Seen.Add(LowerCase(AEntry));
    Paths.Add(AEntry);
  end;

  { 2.13: the question behind an include that was found; a rooted name has one answer. }
  procedure AddFound(const AProbe: TPPIncludeProbe);
  begin
    if (AProbe.BaseDir = '') or TPath.IsPathRooted(AProbe.Name) or AProbe.Name.Contains(FOUND_INCLUDE_SEP) then Exit;
    if (FIncSearchKey = '') and (Length(FIncSearchPaths) > 0) then
    begin
      var Folders: string:= string.Join(';', FIncSearchPaths);
      FIncSearchKey:= THashSHA2.GetHashString(Folders).Substring(0, SEARCH_KEY_LEN);
      FStore.SetMetaValue(INCLUDE_SEARCH_META_KEY + FIncSearchKey, Folders);
    end;
    AddEntry(FOUND_INCLUDE_MARK + string.Join(FOUND_INCLUDE_SEP, [FIncSearchKey, TPath.GetFullPath(AProbe.BaseDir), AProbe.Name, AProbe.Path]));
  end;

begin
  Paths:= TList<string>.Create;
  Seen := TList<string>.Create;
  try
    for Site in ASites do
    begin
      var Key: string:= LowerCase(TPath.GetFullPath(Site.Path));
      { 1.52 EXTINC (B9i): every inclusion is kept -- the include is parsed in each distinct context. }
      if AKeepContexts and (Length(Site.Resolved) > 0) then { 1.67 COND-SEL: a folder run keeps none }
      begin
        var Inc_: TIncInclusion;
        Inc_.HostPath:= AHostPath;
        Inc_.Bytes   := Site.Resolved;
        Inc_.IfNames := Site.IfNames;
        Inc_.Section := Site.Section;
        if not FIncContexts.ContainsKey(Key) then FIncContexts.Add(Key, TList<TIncInclusion>.Create);
        FIncContexts[Key].Add(Inc_);
      end;
      // Case-insensitive: one file spelled JEDI.inc and JEDI.INC is one include.
      if not Seen.Contains(Key) then
      begin
        Seen.Add(Key);
        Paths.Add(Site.Path);
        { 2.20: the contexts above live in memory; a run stopped before the include is parsed must not skip it next time. }
        if AKeepContexts then FStore.MarkIncludePending(Site.Path);
      end;
    end;
    { INCRPP: inputs the preprocess result hangs on besides the host's own bytes. An include
      that did not resolve is recorded as the paths it would be found at ('?'-marked: the
      store re-parses the host once one EXISTS); a unit an IF read a constant of is recorded
      as a plain entry (re-parsed once it is newer than the host's parse). }
    for var Probe: TPPIncludeProbe in AProbes do
    begin
      if Probe.Name = '' then Continue;
      if Probe.Path <> '' then
      begin
        AddFound(Probe);
        Continue;
      end;
      if TPath.IsPathRooted(Probe.Name) then
        AddEntry(UNRESOLVED_INCLUDE_MARK + TPath.GetFullPath(Probe.Name))
      else
      begin
        for var Dir: string in [Probe.BaseDir] + FIncSearchPaths do
          if Dir <> '' then AddEntry(UNRESOLVED_INCLUDE_MARK + TPath.GetFullPath(TPath.Combine(Dir, Probe.Name)));
        { 1.52.3 INCRPP-LIMITS: the preprocess also searched near the host (subfolders,
          parent levels); a rule entry re-asks that search, so a folder created later counts. }
        if Probe.BaseDir <> '' then
          AddEntry(UNRESOLVED_NEAR_MARK + TPath.GetFullPath(Probe.BaseDir) + '*' + Probe.Name);
      end;
    end;
    for var UnitFile: string in AUnitFiles do
      if not SameText(TPath.GetFullPath(UnitFile), TPath.GetFullPath(AHostPath)) then AddEntry(UnitFile);
    FStore.SetFileIncludes(AHostPath, Paths.ToArray);
  finally
    Seen.Free;
    Paths.Free;
  end;
end;

function IncCtxSha(const ABytes: TBytes; const AIfNames: TArray<TPPIfName>; const ASection: string): string; forward;

function TIndexer.ProfileForFile(const AFilePath: string): TDefineProfile;
begin
  Result:= FProfile;
  for var Sym: string in LegacyProjectDefines(AFilePath) do
    if IndexText(Sym, Result.Defines) < 0 then Result.Defines:= Result.Defines + [Sym];
end;

function TIndexer.HostIncContexts(const AHostPath, AIncKey: string): TArray<TPPIncludeSite>;
var
  PpRep: TPPReport;
begin
  Result:= nil;
  try
    var PpOpts: TPPOptions:= TPPOptionsDefault;
    PpOpts.Profile    := ProfileForFile(AHostPath);
    PpOpts.IncludeMode:= 'defines-only';
    PpOpts.BaseDir    := TPath.GetDirectoryName(AHostPath);
    PpOpts.SearchPaths:= FIncSearchPaths;
    PreprocessReport(EnsureUtf8Bytes(TFile.ReadAllBytes(AHostPath), AHostPath), PpOpts, PpRep);
    for var Site: TPPIncludeSite in PpRep.Sites do
      if (Length(Site.Resolved) > 0) and SameText(TPath.GetFullPath(Site.Path), AIncKey) then
        Result:= Result + [Site];
  except
    on E: Exception do
    begin
      LogPreprocessFallbackOnce(AHostPath, E.ClassName, E.Message); { the host keeps no context for this include }
      Result:= nil;
    end;
  end;
end;

function TIndexer.CollectIncVariants(const AIncPath: string; const ARun: TList<TIncInclusion>;
  AStoredValid: Boolean): TArray<TIncVariantCtx>;
var
  L      : TList<TIncVariantCtx>;
  BySha  : TDictionary<string, Integer>;
  Seen   : TDictionary<string, Boolean>;

  procedure AddCtx(const AHost: string; const ABytes: TBytes; const AIfNames: TArray<TPPIfName>; const ASection: string);
  var
    Idx: Integer;
    C  : TIncVariantCtx;
  begin
    var Sha: string:= IncCtxSha(ABytes, AIfNames, ASection);
    if not BySha.TryGetValue(Sha, Idx) then
    begin
      C.Bytes:= ABytes;
      C.IfNames:= AIfNames;
      C.Section:= ASection;
      C.Sha  := Sha;
      C.Hosts:= nil;
      Idx:= L.Add(C);
      BySha.Add(Sha, Idx);
    end;
    C:= L[Idx];
    for var H: string in C.Hosts do
      if SameText(H, AHost) then Exit;
    C.Hosts:= C.Hosts + [AHost];
    L[Idx]:= C;
  end;

begin
  L    := TList<TIncVariantCtx>.Create;
  BySha:= TDictionary<string, Integer>.Create;
  Seen := TDictionary<string, Boolean>.Create;
  try
    if ARun <> nil then
      for var R: TIncInclusion in ARun do
      begin
        Seen.AddOrSetValue(LowerCase(R.HostPath), True);
        AddCtx(R.HostPath, R.Bytes, R.IfNames, R.Section);
      end;
    var IncKey: string:= LowerCase(TPath.GetFullPath(AIncPath));
    var Preprocessed: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var Row: TIncVariantRow in FStore.GetIncVariantHosts(AIncPath) do
      begin
        var Lc: string:= LowerCase(Row.HostPath);
        if Seen.ContainsKey(Lc) or not TFile.Exists(Row.HostPath) then Continue; { this run's own view wins }
        var Idx: Integer;
        if AStoredValid and (Row.CtxSha <> '') and BySha.TryGetValue(Row.CtxSha, Idx) then
        begin
          AddCtx(Row.HostPath, L[Idx].Bytes, L[Idx].IfNames, L[Idx].Section); { same context as one already in hand: no preprocess }
          Continue;
        end;
        if Preprocessed.ContainsKey(Lc) then Continue;
        Preprocessed.Add(Lc, True);
        for var Site: TPPIncludeSite in HostIncContexts(Row.HostPath, IncKey) do AddCtx(Row.HostPath, Site.Resolved, Site.IfNames, Site.Section);
      end;
    finally
      Preprocessed.Free;
    end;
    { Deterministic variant numbers: ordered by each context's first host path. }
    L.Sort(TComparer<TIncVariantCtx>.Construct(
      function(const A, B: TIncVariantCtx): Integer
      begin
        Result:= CompareText(A.Hosts[0], B.Hosts[0]);
      end));
    Result:= L.ToArray;
  finally
    Seen.Free;
    BySha.Free;
    L.Free;
  end;
end;

procedure TIndexer.LogPreprocessFallbackOnce(const AFilePath, AErrorClass, AErrorText: string);
begin
  { PP-Task-9: never hard-fail an index run because one file's preprocess threw
    -- the file is still indexed from its RAW UTF-8 bytes (old behaviour). Log
    only the FIRST fallback so a bad batch does not flood stderr with one line
    per file. }
  if FPreprocessFellBack then Exit;
  FPreprocessFellBack:= True;
  Writeln(ErrOutput, Format(
    '  PREPROCESS FALLBACK: %s -- %s: %s (indexing raw; further fallbacks silent)',
    [AFilePath, AErrorClass, AErrorText]));
end;

function TIndexer.ParserFor(const AExtension: string): IParser;
var
  P    : IParser;
  E    : string ;
  Lower: string ;
begin
  Lower:= LowerCase(AExtension);
  for P in FParsers do
    for E in P.FileExtensions do
      if SameText(E, Lower) then Exit(P);
  Result:= nil;
end;

{ Renders a coarse duration. Deliberately coarse: an ETA accurate to the second
  invites the reader to believe it, and this one is a straight-line extrapolation
  from the mean so far, which a directory of large units will falsify. }
function HumanDuration(ASeconds: Double): string;
var
  S: Int64;
begin
  if ASeconds < 0 then ASeconds:= 0;
  S:= Round(ASeconds);
  if S < 60 then Exit(Format('%ds', [S]));
  if S < 3600 then Exit(Format('%dm%02ds', [S div 60, S mod 60]));
  Result:= Format('%dh%02dm', [S div 3600, (S mod 3600) div 60]);
end;

procedure TIndexer.ReportProgress(const APath: string; ASymbols, ARefs, AErrors: Integer);
var
  Elapsed: Double;
  Eta    : Double;
begin
  { The stdout line is UNCHANGED and must stay so -- several suites regex it
    (DLTester DLT.T2f1.IndexFingerprintCommit among them), and breaking them to add a
    counter would be a poor trade. The counter goes to stderr instead, where it
    reaches a human watching the run without entering any suite's captured
    stdout. }
  Writeln(Format('  %s -> %d symbols, %d refs, %d errors', [APath, ASymbols, ARefs, AErrors]));
  { 1.40 heartbeat: one more file, for every walk shape (a project walk has no total). }
  BeatProgress(-1, if FProgressTotal > 0 then FProgressTotal else -1);

  { No denominator means no counter, and that is not an oversight. Only the
    FOLDER walk (IndexFolder -- i.e. smFolderTree/smLibrary sections, and an
    ad-hoc `index <dir>`) sets a total. A single-file index and a PROJECT
    section, which indexes its members through IndexFile directly, never walk
    and so never announce one. That matches the need: the counter exists for
    hours-long library reindexes, and a project's compile closure is tens of
    files. Say so here so the next reader does not read the silence as a bug. }
  if FProgressTotal <= 0 then Exit;
  Inc(FProgressDone);
  Elapsed:= FProgressWatch.Elapsed.TotalSeconds;
  if (FProgressDone > 0) and (Elapsed > 0) then
  begin
    Eta:= Elapsed / FProgressDone * (FProgressTotal - FProgressDone);
    Writeln(ErrOutput, Format('  [%d/%d] %.0f%%  elapsed %s  ~%s left',
      [FProgressDone, FProgressTotal,
       FProgressDone / FProgressTotal * 100,
       HumanDuration(Elapsed), HumanDuration(Eta)]));
  end
  else
    Writeln(ErrOutput, Format('  [%d/%d]', [FProgressDone, FProgressTotal]));
end;

// Returns the TDocCommentRegion immediately preceding ASymStartLine
// (EndLine in [SymStartLine - 1 - AllowGap, SymStartLine - 1]), REJECTING that
// candidate when another declaration's StartLine sits strictly BETWEEN the
// region and ASymStartLine (Best.EndLine < L < ASymStartLine for some L in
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
// are never symbol start-lines.
// When ACaptureLoose is False, regions with Kind in [dckLooseLine, dckLooseBlock]
// are skipped entirely.
// Sentinel: Result.Kind = TDocCommentKind(-1) means no region found.
// v(ADP3 T3j review round 1): the window and the guard described above are no
// longer implemented here -- both delegate to DRagLint.Core.Model's
// DocRegionInGapWindow + NoDeclarationInGap, shared with the twin copy in
// DRagLint.Doc.Document and with DRagLint.Doc.Strip's `--strip` path, so the
// three attribution sites cannot drift. See the block comment on those
// functions for why that mattered (register S1).
function FindDocRegionAbove(ADocRegions: TList<TDocCommentRegion>; ASymStartLine: Integer;
  AAllowGap: Integer; ACaptureLoose: Boolean; const ASymStartLines: TArray<Integer>): TDocCommentRegion;
var
  Best   : TDocCommentRegion;
  HasBest: Boolean          ;
begin
  HasBest:= False;
  // ADocRegions is sorted by StartLine ascending.
  for var Item in ADocRegions do
  begin
    // Skip loose regions when captureLooseComments is disabled.
    if (not ACaptureLoose) and (Item.Kind in [dckLooseLine, dckLooseBlock]) then Continue;
    // v(ADP3 T3j review round 1): the window is now the SHARED
    // DocRegionInGapWindow (DRagLint.Core.Model) -- same arithmetic, one
    // declaration. Control flow deliberately unchanged: pick the last region
    // satisfying the window, THEN apply the declaration guard to it below.
    if DocRegionInGapWindow(Item.EndLine, ASymStartLine, AAllowGap) then
    begin
      Best:= Item;
      HasBest:= True;
    end;
    if Item.StartLine > ASymStartLine then Break;
  end;
  // Intervening-declaration check: reject Best when some OTHER symbol starts
  // strictly between Best.EndLine and ASymStartLine. v(ADP3 T3j review round 1):
  // now the SHARED NoDeclarationInGap, which `document --strip` reads too -- the
  // T3j defect was Doc.Strip copying the window above without this guard.
  if HasBest and (not NoDeclarationInGap(Best.EndLine, ASymStartLine, ASymStartLines)) then
    HasBest:= False;
  if HasBest then Result:= Best
  else
  begin
    Result:= Default(TDocCommentRegion);
    Result.Kind:= TDocCommentKind(-1);
  end;
end; // function

class function TIndexer.ResolveEnclosingSymbolId(const ASymbols: TArray<TSymbol>;
  const AIdxToId: TDictionary<Integer, Int64>; ALine: Integer): Int64;
var
  I         : Integer;
  BestIdx   : Integer;
  BestStart : Integer;
  DbId      : Int64  ;
begin
  Result   := 0 ;
  BestIdx  := -1;
  BestStart:= 0 ; // any real ImplStartLine is > 0, so the first hit always wins
  for I:= 0 to High(ASymbols) do
  begin
    case ASymbols[I].Kind of
      skMethod, skFunction, skProcedure, skConstructor, skDestructor: ; // routine kinds
    else
      Continue;
    end;
    if ASymbols[I].ImplStartLine <= 0 then Continue;
    if (ALine >= ASymbols[I].ImplStartLine) and (ALine <= ASymbols[I].ImplEndLine) then
    begin
      // Innermost wins: a nested routine has a LARGER ImplStartLine than the
      // outer routine whose body encloses it.
      if ASymbols[I].ImplStartLine > BestStart then
      begin
        BestStart:= ASymbols[I].ImplStartLine;
        BestIdx  := I;
      end;
    end;
  end;
  if (BestIdx >= 0) and AIdxToId.TryGetValue(BestIdx, DbId) then Result:= DbId;
end; // function

{ v0.85 PERF INSTRUMENTATION -- set DRAGLINT_PROFILE=1 to get a per-phase
  breakdown on stderr at process exit. Diagnostic only: the counters cost two
  QueryPerformanceCounter reads per phase per file and are never printed unless
  the variable is set. Added because THREE successive guesses about where a
  library reindex spends its time (fsync, FK-cascade scans, the O(refs x symbols)
  enclosing-symbol scan) were each measured and each turned out not to be the
  dominant cost. Guessing was more expensive than measuring. }
var
  GProfParse, GProfDocScan, GProfSymbols, GProfRefs,
  GProfUses, GProfLiterals, GProfFacts, GProfCommit, GProfFiles,
  GProfPre, GProfOpenTx: Int64;
  { 1.63 F4: the PutSymbolFacts share of GProfFacts (printed apart, not added to TOTAL). }
  GProfFactsPut: Int64;
  { Whole IndexFile calls, split by outcome: files left as they were (the stamp
    checks of an incremental run) and files parsed (everything, buckets or not). }
  GProfWholeSkipped, GProfWholeParsed, GProfSkippedFiles: Int64;
  { 1.71 PARSPLIT: the two halves of a parsed file -- what a worker could run, what one writer must. }
  GProfExtract, GProfStore: Int64;
  { 1.71 PARWALK: wall clock of IndexFolder's real pass, its drain included (extract above sums the workers). }
  GProfWalkWall: Int64;
  { 2.1 PARWALK2: the worker count the last SetWorkers settled on (DRAGLINT_PROFILE "INDEX WORKERS"). }
  GProfWorkers: Integer = 1;
  { 1.71 PARSPLIT: the shares of 'store' that the old 'facts' bucket hid. }
  GProfFlowsPut, GProfExtPut, GProfComplete: Int64;

function ProfNow: Int64; inline;
begin
  Result:= TStopwatch.GetTimeStamp;
end;

{ v0.85 PERF -- the O(refs x symbols) fix.

  ResolveEnclosingSymbolId scans every symbol in the file to attribute ONE
  reference, and it is called once per reference. Across the Win32 library index
  that is sum(symbols x refs) = 13,034,967,133 unit operations, which at the
  measured 1.34 us/unit accounts for essentially the whole 17,493 s run. The same
  corpus PARSES in ~0.4% of that time, and the identical row volume INSERTS into
  SQLite in ~0.1% -- so this loop, not tree-sitter and not the database, is what
  a library reindex spends its life doing.

  This paints a line -> enclosing-symbol-id map once per file instead. Building it
  costs the sum of routine body lengths (O(file lines x nesting depth)); each
  reference then costs one array index.

  Semantics are preserved exactly, including the tie-break: the original takes a
  new best only on a STRICTLY greater ImplStartLine, so among routines sharing a
  start line the first in array order wins. Tracking BestStart per line and
  comparing with '>' while iterating symbols in their original order reproduces
  that, and needs no sort. A symbol missing from AIdxToId maps to 0, exactly as
  the original's failed TryGetValue did. }
function BuildEnclosingLineMap(const ASymbols: TArray<TSymbol>;
  const AIdxToId: TDictionary<Integer, Int64>; ALineCount: Integer): TArray<Int64>;
var
  BestStart: TArray<Integer>;
  I, L, Hi : Integer       ;
  DbId     : Int64         ;
begin
  if ALineCount < 1 then ALineCount:= 1;
  SetLength(Result   , ALineCount + 1); { SetLength zero-fills: 0 = "in no routine" }
  SetLength(BestStart, ALineCount + 1);
  Hi:= High(Result);
  for I:= 0 to High(ASymbols) do
  begin
    case ASymbols[I].Kind of
      skMethod, skFunction, skProcedure, skConstructor, skDestructor: ; // routine kinds
    else
      Continue;
    end;
    if ASymbols[I].ImplStartLine <= 0 then Continue;
    if not AIdxToId.TryGetValue(I, DbId) then DbId:= 0;
    L:= ASymbols[I].ImplStartLine;
    while (L <= ASymbols[I].ImplEndLine) and (L <= Hi) do
    begin
      if ASymbols[I].ImplStartLine > BestStart[L] then
      begin
        BestStart[L]:= ASymbols[I].ImplStartLine;
        Result   [L]:= DbId;
      end;
      Inc(L);
    end;
  end;
end; // function

{ 1.52 EXTINC (owner ruling B9i): SHA-256 of one define context of an include. }
function IncCtxSha(const ABytes: TBytes; const AIfNames: TArray<TPPIfName>; const ASection: string): string;
begin
  var H: THashSHA2:= THashSHA2.Create;
  H.Update(ABytes);
  for var One: TPPIfName in AIfNames do H.Update(Format('|%d:%d', [One.Line, One.Col])); { the text at a place is the file's own }
  if ASection <> '' then H.Update('|' + ASection);
  Result:= H.HashAsString;
end;

{ 1.52 EXTINC: what makes two parses' symbols "the same row": kind, names, signature, span. }
function IncSymKey(const S: TSymbol): string;
begin
  Result:= Format('%d|%s|%s|%d:%d-%d:%d|%d', [Ord(S.Kind), S.QualifiedName, S.Signature,
    S.StartLine, S.StartCol, S.EndLine, S.EndCol, S.ImplStartLine]);
end;

{ 1.52 EXTINC: what makes two parses' references "the same row". }
function IncRefKey(const R: TReference): string;
begin
  Result:= Format('%s|%s|%d:%d-%d:%d|%s', [R.Kind, R.NameText, R.StartLine, R.StartCol, R.EndLine, R.EndCol, R.ReceiverText]);
end;

{ 1.52 EXTINC: per parse, each row's key with its occurrence number (two equal rows in one parse
  stay two rows); ACount gets how many parses have each key. }
function IncKeysOf(const AKeys: TArray<string>; ACount: TDictionary<string, Integer>): TArray<string>;
var
  Occ: TDictionary<string, Integer>;
  N  : Integer;
begin
  SetLength(Result, Length(AKeys));
  Occ:= TDictionary<string, Integer>.Create;
  try
    for var I: Integer:= 0 to High(AKeys) do
    begin
      if not Occ.TryGetValue(AKeys[I], N) then N:= 0;
      Occ.AddOrSetValue(AKeys[I], N + 1);
      Result[I]:= AKeys[I] + '#' + IntToStr(N);
      if not ACount.TryGetValue(Result[I], N) then N:= 0;
      ACount.AddOrSetValue(Result[I], N + 1);
    end;
  finally
    Occ.Free;
  end;
end;

{ 1.63 X6-2 / X6-3 / X6-5: the same union for the 1.63 rows. An expression (string_exprs, keyed by its
  start + shape), a member string write (by its target position) and an argument count (by its call
  position) is taken from the first parse that has it; the string_exprs ordinals are renumbered
  0..n-1 in that order and each member_string_writes.expr_ordinal follows its expression. }
procedure MergeIncVariantV163Facts(const AParses: TArray<TParseResult>; var AMerged: TParseResult);  { 2.8: and the value uses }
var
  SeOut  : TList<TStringExprPartRow>;
  MswOut : TList<TMemberStringWriteRow>;
  CacOut : TList<TCallArgCountRow>;
  UseOut : TList<TValueUseRow>;
  SeSeen : TDictionary<string, Integer>;  { line|col|shape -> merged ordinal }
  PosSeen: TDictionary<string, Boolean>;  { 'w'|'c' + line|col }
  OrdMap : TDictionary<Integer, Integer>; { this parse's ordinal -> merged ordinal; -1 = taken from an earlier parse }
  Key    : string;
  NewOrd : Integer;
begin
  SeOut  := TList<TStringExprPartRow>.Create;
  MswOut := TList<TMemberStringWriteRow>.Create;
  CacOut := TList<TCallArgCountRow>.Create;
  UseOut := TList<TValueUseRow>.Create;
  SeSeen := TDictionary<string, Integer>.Create;
  PosSeen:= TDictionary<string, Boolean>.Create;
  OrdMap := TDictionary<Integer, Integer>.Create;
  try
    for var Item in AParses do
    begin
      OrdMap.Clear;
      for var S: TStringExprPartRow in Item.StringExprs do
      begin
        if not OrdMap.TryGetValue(S.Ordinal, NewOrd) then
        begin
          Key:= string.Join('|', [IntToStr(S.Line), IntToStr(S.Col), S.Shape]);
          if SeSeen.ContainsKey(Key) then NewOrd:= -1
          else
          begin
            NewOrd:= SeSeen.Count;
            SeSeen.Add(Key, NewOrd);
          end;
          OrdMap.Add(S.Ordinal, NewOrd);
        end;
        if NewOrd < 0 then Continue;
        var Row:= S;
        Row.Ordinal:= NewOrd;
        SeOut.Add(Row);
      end;
      for var W: TMemberStringWriteRow in Item.MemberStringWrites do
      begin
        Key:= 'w' + IntToStr(W.Line) + '|' + IntToStr(W.Col);
        if PosSeen.ContainsKey(Key) then Continue;
        PosSeen.Add(Key, True);
        var Row:= W;
        if (Row.ExprOrdinal >= 0) and not (OrdMap.TryGetValue(Row.ExprOrdinal, NewOrd) and (NewOrd >= 0)) then
        begin
          { the expression came from an earlier parse: find its merged ordinal by position. A miss
            keeps -1: TryGetValue writes Default(Integer) = 0, a real ordinal, into its out var. }
          NewOrd:= -1;
          for var S: TStringExprPartRow in Item.StringExprs do
            if S.Ordinal = Row.ExprOrdinal then
            begin
              if not SeSeen.TryGetValue(string.Join('|', [IntToStr(S.Line), IntToStr(S.Col), S.Shape]), NewOrd) then NewOrd:= -1;
              Break;
            end;
        end;
        if Row.ExprOrdinal >= 0 then Row.ExprOrdinal:= NewOrd;
        MswOut.Add(Row);
      end;
      for var C: TCallArgCountRow in Item.CallArgCounts do
      begin
        Key:= 'c' + IntToStr(C.CallLine) + '|' + IntToStr(C.CallCol);
        if PosSeen.ContainsKey(Key) then Continue;
        PosSeen.Add(Key, True);
        CacOut.Add(C);
      end;
      for var U: TValueUseRow in Item.ValueUses do
        if PosSeen.TryAdd('u' + IntToStr(U.Line) + '|' + IntToStr(U.Col), True) then UseOut.Add(U);
    end;
    AMerged.StringExprs       := SeOut.ToArray;
    AMerged.MemberStringWrites:= MswOut.ToArray;
    AMerged.CallArgCounts     := CacOut.ToArray;
    AMerged.ValueUses         := UseOut.ToArray;
  finally
    OrdMap.Free;
    PosSeen.Free;
    SeSeen.Free;
    UseOut.Free;
    CacOut.Free;
    MswOut.Free;
    SeOut.Free;
  end;
end;

{ 1.56 EXT-S2: the 1.56 parser facts of an include parsed in N define contexts, merged into AMerged.
  A symbol_extras row follows its symbol: it is taken from the parse the merged symbol row came
  from (ASrcK), with SymbolIdx remapped through AMapIdx, so a symbol only context K > 0 declares
  keeps its row. The call_literal_args rows are the union over the parses, one row per call
  position / argument / literal: the first parse's rows in their order, then the rows only a
  later context has. }
procedure MergeIncVariantFacts(const AParses: TArray<TParseResult>; const AMapIdx: TArray<TArray<Integer>>;
  const ASrcK: TList<Integer>; var AMerged: TParseResult);
var
  Extras: TList<TSymbolExtraRow>;
  Args  : TList<TCallLiteralArgRow>;
  Seen  : TDictionary<string, Boolean>;
  X     : TSymbolExtraRow;
  C     : TCallLiteralArgRow;
  Key   : string;
  K, I  : Integer;
begin
  Extras:= TList<TSymbolExtraRow>.Create;
  Args  := TList<TCallLiteralArgRow>.Create;
  Seen  := TDictionary<string, Boolean>.Create;
  try
    for K:= 0 to High(AParses) do
    begin
      for I:= 0 to High(AParses[K].SymbolExtras) do
      begin
        X:= AParses[K].SymbolExtras[I];
        if not InRange(X.SymbolIdx, 0, High(AMapIdx[K])) then Continue;
        X.SymbolIdx:= AMapIdx[K][X.SymbolIdx];
        { a symbol every context declares came from the first parse, which carries its row }
        if ASrcK[X.SymbolIdx] = K then Extras.Add(X);
      end;
      for I:= 0 to High(AParses[K].CallLiteralArgs) do
      begin
        C:= AParses[K].CallLiteralArgs[I];
        Key:= string.Join('|', [IntToStr(C.CallLine), IntToStr(C.CallCol), IntToStr(C.ArgIndex), IntToStr(C.LitLine),
          IntToStr(C.LitCol), C.LitKind, C.CalleeName, C.Value]);
        if Seen.ContainsKey(Key) then Continue;
        Seen.Add(Key, True);
        Args.Add(C);
      end;
    end;
    AMerged.SymbolExtras   := Extras.ToArray;
    AMerged.CallLiteralArgs:= Args.ToArray;
    MergeIncVariantV163Facts(AParses, AMerged);
  finally
    Seen.Free;
    Args.Free;
    Extras.Free;
  end;
end;

{ 1.52 EXTINC: merges the parses of one include in its N define contexts into AMerged. A symbol /
  ref every parse has is written once (variant 0, from the first parse); any other is written from
  the parse that has it, tagged with that parse's 1-based variant. In-array parent indices are
  remapped onto the merged array. The 1.56 parser facts (symbol_extras, call_literal_args) are
  merged by MergeIncVariantFacts. Everything else (chunks, literals, uses ...) stays the first
  parse's; diagnostics are the union. }
procedure MergeIncVariantParses(const AParses: TArray<TParseResult>; var AMerged: TParseResult);
var
  SymCount, RefCount, Shared: TDictionary<string, Integer>;
  SymKeys, RefKeys: TArray<TArray<string>>;
  MapIdx  : TArray<TArray<Integer>>;
  Syms    : TList<TSymbol>;
  SymVar  : TList<Integer>;
  SrcK    : TList<Integer>;
  Refs    : TList<TReference>;
  RefVar  : TList<Integer>;
  Diags   : TList<string>;
  Raw     : TArray<string>;
  N, K, I : Integer;
begin
  N:= Length(AParses);
  SymCount:= TDictionary<string, Integer>.Create;
  RefCount:= TDictionary<string, Integer>.Create;
  Shared  := TDictionary<string, Integer>.Create;
  Syms    := TList<TSymbol>.Create;
  SymVar  := TList<Integer>.Create;
  SrcK    := TList<Integer>.Create;
  Refs    := TList<TReference>.Create;
  RefVar  := TList<Integer>.Create;
  Diags   := TList<string>.Create;
  try
    SetLength(SymKeys, N);
    SetLength(RefKeys, N);
    SetLength(MapIdx, N);
    for K:= 0 to N - 1 do
    begin
      SetLength(Raw, Length(AParses[K].Symbols));
      for I:= 0 to High(Raw) do Raw[I]:= IncSymKey(AParses[K].Symbols[I]);
      SymKeys[K]:= IncKeysOf(Raw, SymCount);
      SetLength(Raw, Length(AParses[K].References));
      for I:= 0 to High(Raw) do Raw[I]:= IncRefKey(AParses[K].References[I]);
      RefKeys[K]:= IncKeysOf(Raw, RefCount);
    end;
    for K:= 0 to N - 1 do
    begin
      SetLength(MapIdx[K], Length(AParses[K].Symbols));
      for I:= 0 to High(AParses[K].Symbols) do
      begin
        var Everywhere: Boolean:= SymCount[SymKeys[K][I]] = N;  // dl:ok dictionary-get-without-check@335e -- REVIEWED 2026-11-19 SLZ-MARK: the map is keyed by the same ids or keys filled in an earlier pass; the lookup cannot miss
        if Everywhere and (K > 0) then
        begin
          MapIdx[K][I]:= Shared[SymKeys[K][I]];  // dl:ok dictionary-get-without-check@b935 -- REVIEWED 2026-11-19 SLZ-MARK: the map is keyed by the same ids or keys filled in an earlier pass; the lookup cannot miss
          Continue;
        end;
        MapIdx[K][I]:= Syms.Add(AParses[K].Symbols[I]);
        SrcK.Add(K);
        SymVar.Add(if Everywhere then 0 else K + 1);
        if Everywhere then Shared.Add(SymKeys[K][I], MapIdx[K][I]);
      end;
      for I:= 0 to High(AParses[K].References) do
      begin
        var Everywhere: Boolean:= RefCount[RefKeys[K][I]] = N;  // dl:ok dictionary-get-without-check@d725 -- REVIEWED 2026-11-19 SLZ-MARK: the map is keyed by the same ids or keys filled in an earlier pass; the lookup cannot miss
        if Everywhere and (K > 0) then Continue;
        Refs.Add(AParses[K].References[I]);
        RefVar.Add(if Everywhere then 0 else K + 1);
      end;
      for var D: string in AParses[K].Diagnostics do
        if not Diags.Contains(D) then Diags.Add(D);
    end;
    { Parent indices point into the parse the row came from; remap them onto the merged array. }
    for I:= 0 to Syms.Count - 1 do
    begin
      var S: TSymbol:= Syms[I];
      K:= SrcK[I];
      S.ParentId:= if InRange(S.ParentId, 0, High(MapIdx[K])) then MapIdx[K][Integer(S.ParentId)] else -1;
      Syms[I]:= S;
    end;
    AMerged:= AParses[0];
    AMerged.Symbols       := Syms.ToArray;
    AMerged.SymIncVariants:= SymVar.ToArray;
    AMerged.References    := Refs.ToArray;
    AMerged.RefIncVariants:= RefVar.ToArray;
    AMerged.Diagnostics   := Diags.ToArray;
    MergeIncVariantFacts(AParses, MapIdx, SrcK, AMerged);
  finally
    Diags.Free;
    RefVar.Free;
    Refs.Free;
    SrcK.Free;
    SymVar.Free;
    Syms.Free;
    Shared.Free;
    RefCount.Free;
    SymCount.Free;
  end;
end;

{ 2.13: the declarations the file's IFs name, as references. The parser cannot write them: every directive is blanked
  before the parse. Like the parser's own reads they belong to a deep parse. }
procedure AddIfNameRefs(const AIfNames: TArray<TPPIfName>; var AParse: TParseResult);
begin
  if not AParse.Deep then Exit;
  for var One: TPPIfName in AIfNames do
  begin
    var Ref: TReference:= Default(TReference);
    Ref.Kind        := if One.UnitName = '' then 'read' else 'member-access';
    Ref.NameText    := One.Name;
    Ref.ReceiverText:= One.UnitName;
    if One.UnitName <> '' then Ref.AccessMode:= REF_ACCESS_READ;
    Ref.StartLine   := One.Line;
    Ref.StartCol    := One.Col;
    Ref.EndLine     := One.Line;
    Ref.EndCol      := One.Col + Length(One.Name);
    AParse.References:= AParse.References + [Ref];
  end;
end;

{ 1.69 INC-QNAME: an include whose host unit is known is walked as part of that unit (its
  top-level declarations qualified under AHostUnit, in AHostSection); anything else parses alone. }
function ParseInHost(const AParser: IParser; const ABytes: TBytes; const AFilePath, AHostUnit,
  AHostSection, ADeclSection: string): TParseResult;
begin
  var InHost: Boolean:= (AHostUnit + ADeclSection <> '') and (AParser as TObject is TDelphi13Parser);
  Result:= if InHost then TDelphi13Parser(AParser as TObject).ParseAsInclude(ABytes, AFilePath, AHostUnit, AHostSection, ADeclSection)
           else AParser.Parse(ABytes, AFilePath);
end;

{ 1.69 INC-QNAME: how many top-level routines of one parse carry AQualifiedName -- an overload
  set (more than one) is never paired by name. }
function CountTopLevelNamed(const ASymbols: TArray<TSymbol>; const AQualifiedName: string): Integer;
begin
  Result:= 0;
  for var S: TSymbol in ASymbols do
    if (S.ParentId < 0) and (S.Kind in [skProcedure, skFunction]) and SameText(S.QualifiedName, AQualifiedName) then
      Inc(Result);
end;

{ 1.52 EXTINC: parses the include in its 2nd..Nth define context and merges every parse into
  AParseRes (the parse of the first context). 1.69 INC-QNAME: every context under the same host. }
procedure ParseIncVariants(const AParser: IParser; const AFilePath, AHostUnit, AHostSection: string;
  const AVars: TArray<TIncVariantCtx>; var AParseRes: TParseResult);
var
  Parses: TArray<TParseResult>;
begin
  SetLength(Parses, Length(AVars));
  Parses[0]:= AParseRes;
  for var K: Integer:= 1 to High(AVars) do
  begin
    Parses[K]:= ParseInHost(AParser, EnsureUtf8Bytes(AVars[K].Bytes), AFilePath, AHostUnit, AHostSection, AVars[K].Section);
    AddIfNameRefs(AVars[K].IfNames, Parses[K]);
  end;
  MergeIncVariantParses(Parses, AParseRes);
end;

{ 1.69 INC-QNAME: every distinct host of the include's contexts, in path order (case-insensitive). }
function IncVariantHosts(const AVars: TArray<TIncVariantCtx>): TArray<string>;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    for var V: TIncVariantCtx in AVars do
      for var H: string in V.Hosts do
        if L.IndexOf(LowerCase(H)) < 0 then L.Add(LowerCase(H));
    L.Sort(TComparer<string>.Construct(
      function(const A, B: string): Integer
      begin
        Result:= CompareText(A, B);
      end));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

{ 1.52 EXTINC: the inc_variants rows of an include -- one per (host, 1-based variant). }
function IncVariantRows(const AVars: TArray<TIncVariantCtx>): TArray<TIncVariantRow>;
var
  R: TIncVariantRow;
begin
  Result:= nil;
  for var K: Integer:= 0 to High(AVars) do
    for var H: string in AVars[K].Hosts do
    begin
      R.HostPath:= H;
      R.Variant := K + 1;
      R.CtxSha  := AVars[K].Sha;
      Result:= Result + [R];
    end;
end;

{ 1.52 EXTINC: per variant 1..ANumVars, the line -> enclosing-routine map built from the routines
  of that variant (and the shared ones) only; nil when the parse has no tagged symbol. Index 0 unused. }
function IncVariantEnclosingMaps(const AParseRes: TParseResult; ANumVars: Integer;
  const AIdxToId: TDictionary<Integer, Int64>; ALineCount: Integer): TArray<TArray<Int64>>;
var
  Syms: TArray<TSymbol>;
begin
  Result:= nil;
  if (ANumVars < 2) or (Length(AParseRes.SymIncVariants) = 0) then Exit;
  SetLength(Result, ANumVars + 1);
  for var V: Integer:= 1 to ANumVars do
  begin
    Syms:= Copy(AParseRes.Symbols);
    for var I: Integer:= 0 to High(Syms) do
      if (AParseRes.SymIncVariants[I] <> 0) and (AParseRes.SymIncVariants[I] <> V) then Syms[I].ImplStartLine:= 0;
    Result[V]:= BuildEnclosingLineMap(Syms, AIdxToId, ALineCount);
  end;
end;

const
  /// Cell value of BuildContainingLineMap: two symbols tie for the line, ask SQL.
  CContainingAmbiguous = -1;

{ X-23 PERF -- the per-literal FindContainingSymbol round-trip.

  The literals pass asked SQLite once per literal for "SELECT * FROM symbols
  WHERE file_id = :fid AND start_line <= :line AND end_line >= :line ORDER BY
  start_line DESC LIMIT 1" -- about 0.4 ms each through FireDAC, the largest
  single cost of a loose-file LSP open (14 s of a 35 s 40k-line index). The rows
  it reads are exactly the symbols this file just inserted (OpenFileTx cleared
  the old ones; UpsertSymbol writes StartLine/EndLine verbatim), so this paints
  the same answer per line from ASymbols: the containing symbol with the
  greatest StartLine.

  Exactness: when two symbols share that greatest StartLine the SQL tie-break is
  SQLite's scan order, which this map does not model -- such a line holds
  CContainingAmbiguous and the caller asks SQL as before. 0 = no symbol contains
  the line (SQL returns no row). A symbol missing from AIdxToId also marks its
  lines ambiguous. Cost: O(lines + sum of symbol spans). }
function BuildContainingLineMap(const ASymbols: TArray<TSymbol>;
  const AIdxToId: TDictionary<Integer, Int64>; ALineCount: Integer): TArray<Int64>;
var
  BestStart: TArray<Integer>;
  I, L, Hi : Integer       ;
  DbId     : Int64         ;
begin
  if ALineCount < 1 then ALineCount:= 1;
  SetLength(Result   , ALineCount + 1); { zero-filled: 0 = "in no symbol" }
  SetLength(BestStart, ALineCount + 1);
  Hi:= High(Result);
  for L:= 0 to Hi do BestStart[L]:= Low(Integer);
  for I:= 0 to High(ASymbols) do
  begin
    if not AIdxToId.TryGetValue(I, DbId) then DbId:= CContainingAmbiguous;
    L:= if ASymbols[I].StartLine < 0 then 0 else ASymbols[I].StartLine;
    while (L <= ASymbols[I].EndLine) and (L <= Hi) do
    begin
      if ASymbols[I].StartLine > BestStart[L] then
      begin
        BestStart[L]:= ASymbols[I].StartLine;
        Result   [L]:= DbId;
      end
      else if ASymbols[I].StartLine = BestStart[L] then Result[L]:= CContainingAmbiguous;
      Inc(L);
    end;
  end;
end; // function

{ doclit: record that the lines AFromLine..AToLine (a doc region) document the symbol ASymId, so the
  literals pass can give each /// doc literal the id of the declaration it
  documents rather than its containing scope. The region is the one
  FindDocRegionAbove picked for the symbol -- the SAME attachment that feeds
  symbol_docs -- so the two never disagree. First symbol wins: a routine is
  emitted before its parameters, which share its start line and therefore
  find the same region. Lines outside AMap are ignored. }
procedure PaintDocOwner(var AMap: TArray<Int64>; AFromLine, AToLine: Integer; ASymId: Int64);
var
  L: Integer;
begin
  if ASymId <= 0 then Exit;
  for L:= AFromLine to AToLine do
    if (L >= 0) and (L <= High(AMap)) and (AMap[L] = 0) then AMap[L]:= ASymId;
end;

{ doclit (body literals): pick the owner of a literal whose line lies in the
  body of routine ARoutineId. AContainingId is the declaration-span answer
  (0 = none). The routine wins unless AContainingId is a symbol declared at or
  after the routine's ImplStartLine -- a local const/var/nested declaration
  inside that body, which is more specific. AIdToIdx maps a db id to its index
  in ASymbols (built once per file, so this is O(1) per literal); an id it does
  not know keeps the routine. }
function PreferBodyRoutine(AContainingId, ARoutineId: Int64; const ASymbols: TArray<TSymbol>;
  const AIdToIdx: TDictionary<Int64, Integer>): Int64;
var
  ContIdx, RoutIdx: Integer;
begin
  Result:= ARoutineId;
  if (AContainingId <= 0) or (AContainingId = ARoutineId) then Exit;
  if not (AIdToIdx.TryGetValue(AContainingId, ContIdx) and AIdToIdx.TryGetValue(ARoutineId, RoutIdx)) then Exit;
  if (ASymbols[RoutIdx].ImplStartLine > 0) and (ASymbols[ContIdx].StartLine >= ASymbols[RoutIdx].ImplStartLine) then
    Result:= AContainingId;
end;
class function TIndexer.SliceBodyLines(const ALines: TArray<string>; AFromLine, AToLine: Integer): TArray<string>;
var
  Lo, Hi, J: Integer;
begin
  Result:= nil;
  if Length(ALines) = 0 then Exit;
  Lo:= AFromLine;
  Hi:= AToLine;
  if Lo < 1 then Lo:= 1;
  if Hi > Length(ALines) then Hi:= Length(ALines);
  if Hi < Lo then Exit; // empty (or inverted) range after clipping
  SetLength(Result, Hi - Lo + 1);
  for J:= Lo to Hi do Result[J - Lo]:= ALines[J - 1];
end; // function


{ 1.65 EXT165-STORE (REQUEST EXT165-PP): INCLUDE PATCH SPOTS. IncludeUses patches the parse bytes
  at a depth-0 include directive so the host parses: MarkUsesListIncludes writes the DLINC
  placeholder identifier where the directive follows `uses` or a comma (outside a uses clause it
  stays when the include does not end with a comma: `Foo(1, <$I two.inc>)`, `(clA, <$I x.inc>)`),
  MarkBodyExprIncludes writes `0` fills for an expression include (one per top-level item). Those
  bytes are not the program: the parser makes a symbol / ref / literal of them. A spot is the
  directive's span on its host line, in the character columns the index rows carry. }
const
  INC_PLACEHOLDER_PREFIX = 'DLINC'; { IncludeUses' PLACEHOLDER_NAME }

{ The patched depth-0 sites of one host. ARaw = the bytes before preprocessing (the directive is
  read there), AParseBytes = the patched bytes the parser saw (same length, offset identity). }
function IncludePatchSpots(const ASites: TArray<TPPIncludeSite>; const ARaw, AParseBytes: TBytes): TArray<TIncPatchSpot>;
const
  LF_BYTE     = 10;
  BRACE_OPEN  = Ord('{');
  BRACE_CLOSE = Ord('}');
  PAREN_OPEN  = Ord('(');
  PAREN_CLOSE = Ord(')');
  STAR        = Ord('*');
  ZERO_DIGIT  = Ord('0');
var
  N, LineStart, Line, Off, E: Integer;
  Spot                      : TIncPatchSpot;
begin
  Result:= nil;
  N:= Min(Length(ARaw), Length(AParseBytes));
  for var S: TPPIncludeSite in ASites do
  begin
    if (S.Depth <> 0) or (S.HostLine < 1) or (S.HostCol < 1) then Continue;
    LineStart:= 0;
    Line     := 1;
    while (Line < S.HostLine) and (LineStart < N) do
    begin
      if ARaw[LineStart] = LF_BYTE then Inc(Line);
      Inc(LineStart);
    end;
    Off:= LineStart + S.HostCol - 1;
    if (Line <> S.HostLine) or (Off < 0) or (Off + 1 >= N) then Continue;
    E:= Off + 1;
    if ARaw[Off] = BRACE_OPEN then
    begin
      while (E < N) and (ARaw[E] <> BRACE_CLOSE) and (ARaw[E] <> LF_BYTE) do Inc(E);
      if (E < N) and (ARaw[E] = BRACE_CLOSE) then Inc(E);
    end
    else if (ARaw[Off] = PAREN_OPEN) and (ARaw[Off + 1] = STAR) then
    begin
      E:= Off + 2;
      while (E + 1 < N) and (ARaw[E] <> LF_BYTE) and not ((ARaw[E] = STAR) and (ARaw[E + 1] = PAREN_CLOSE)) do Inc(E);
      if (E + 1 < N) and (ARaw[E] = STAR) then Inc(E, 2);
    end
    else Continue;
    Spot.Placeholder:= (Off + Length(INC_PLACEHOLDER_PREFIX) <= N) and
      SameText(TEncoding.ASCII.GetString(AParseBytes, Off, Length(INC_PLACEHOLDER_PREFIX)), INC_PLACEHOLDER_PREFIX);
    if not (Spot.Placeholder or (AParseBytes[Off] = ZERO_DIGIT)) then Continue;
    Spot.Line   := S.HostLine;
    Spot.ColFrom:= Utf8ByteColToCharCol(AParseBytes, Cardinal(Off), Cardinal(Off - LineStart)) + 1;
    Spot.ColTo  := Utf8ByteColToCharCol(AParseBytes, Cardinal(E), Cardinal(E - LineStart)) + 1;
    Result:= Result + [Spot];
  end;
end;

{ A row at (ALine, ACol) is patch text: the placeholder named at the very spot's first column, or
  a fill anywhere inside the spot's span. }
function InIncPatch(const ASpots: TArray<TIncPatchSpot>; ALine, ACol: Integer; APlaceholder: Boolean): Boolean;
begin
  for var Sp: TIncPatchSpot in ASpots do
    if (Sp.Line = ALine) and (Sp.Placeholder = APlaceholder) and
       (if APlaceholder then ACol = Sp.ColFrom else (ACol >= Sp.ColFrom) and (ACol < Sp.ColTo)) then Exit(True);
  Result:= False;
end;

function IsIncPlaceholderAt(const ASpots: TArray<TIncPatchSpot>; const AName: string; ALine, ACol: Integer): Boolean;
begin
  Result:= (Length(ASpots) > 0) and StartsText(INC_PLACEHOLDER_PREFIX, AName) and InIncPatch(ASpots, ALine, ACol, True);
end;

{ The call_literal_args rows the patch made: the placeholder as an 'ident' argument, a '0' fill as
  a 'number' argument. Every other row is kept in order. }
function DropIncPatchLiterals(const ARows: TArray<TCallLiteralArgRow>; const ASpots: TArray<TIncPatchSpot>): TArray<TCallLiteralArgRow>;
begin
  if Length(ASpots) = 0 then Exit(ARows);
  Result:= nil;
  for var R: TCallLiteralArgRow in ARows do
  begin
    if (R.LitKind = CLA_KIND_IDENT) and IsIncPlaceholderAt(ASpots, R.Value, R.LitLine, R.LitCol) then Continue;
    if (R.LitKind = CLA_KIND_NUMBER) and (R.Value = '0') and InIncPatch(ASpots, R.LitLine, R.LitCol, False) then Continue;
    Result:= Result + [R];
  end;
end;

{ The data_flows rows that name the placeholder as their source or destination. }
function DropIncPatchFlows(const ARows: TArray<TDataFlowRow>; const ASpots: TArray<TIncPatchSpot>): TArray<TDataFlowRow>;
begin
  if Length(ASpots) = 0 then Exit(ARows);
  Result:= nil;
  for var R: TDataFlowRow in ARows do
  begin
    if IsIncPlaceholderAt(ASpots, R.SrcName, R.SrcLine, R.SrcCol) or IsIncPlaceholderAt(ASpots, R.DstName, R.DstLine, R.DstCol) then Continue;
    Result:= Result + [R];
  end;
end;

procedure TIndexer.IndexFile(const AFilePath: string);
begin
  var T:= ProfNow;
  var Parsed:= FParsedFiles;
  IndexFileBody(AFilePath);
  if FParsedFiles > Parsed then Inc(GProfWholeParsed, ProfNow - T)
  else
  begin
    Inc(GProfWholeSkipped, ProfNow - T);
    Inc(GProfSkippedFiles);
  end;
end;

{ GH #26 (1.66): a file left out for its size is said on stderr and kept for the Done line and the meta. }
procedure TIndexer.ReportOversize(const AFilePath: string; ASize: Int64);
begin
  var SizeKB: Int64:= ASize div BYTES_PER_KB;
  Writeln(Format('  SKIP %s: %d KB exceeds parse limit (%d KB)', [AFilePath, SizeKB, FWalkFilter.MaxFileKB]));
  Writeln(ErrOutput, Format('drag-lint: warning: %s NOT indexed: %d KB exceeds the parse limit (%d KB), so its ' +
    'symbols and calls are missing from every answer. Raise the limit with --max-file-kb <KB> (0 = none).',
    [AFilePath, SizeKB, FWalkFilter.MaxFileKB]));
  FOversizeSkipped:= FOversizeSkipped + [Format('%d|%d|%s', [SizeKB, FWalkFilter.MaxFileKB, AFilePath])];
end;

{ 2.7 EXTR27: the bytes of a form file as the parser takes them. A binary form becomes its text; a damaged one stays as it
  is and AError says why. A text over the limit is taken without its picture data, which no row holds. False: it is too
  large even so, and that is reported. }
function TIndexer.TakeFormText(const AFilePath: string; var ASource: TBytes; out AError: string): Boolean;
begin
  AError:= '';
  if IsBinaryForm(ASource) then
  begin
    var Text: TBytes;
    if not BinaryFormToText(ASource, Text, AError, AFilePath) then Exit(True);
    ASource:= Text;
  end;
  var Limit: Int64:= Int64(FWalkFilter.MaxFileKB) * BYTES_PER_KB;
  if (Limit > 0) and (Length(ASource) > Limit) then ASource:= WithoutBinaryValues(ASource);
  Result:= (Limit <= 0) or (Length(ASource) <= Limit);
  if not Result then ReportOversize(AFilePath, Length(ASource));
end;

function TIndexer.AdmitFile(const AFilePath: string; out AJob: TFileJob): Boolean;
var
  Parser: IParser;
  Source: TBytes ;
  Sha   : string ;
  Mtime : Int64  ;
begin
  Result:= False;
  AJob  := Default(TFileJob);
  Parser:= ParserFor(ExtractFileExt(AFilePath));
  if Parser = nil then Exit;
  { The file is IN SCOPE from here on, and recorded as such BEFORE any of the
    skips below. Out-of-scope eviction deletes indexed files that are not in this
    list, so every reason to skip a file that is nonetheless part of the scope --
    the size guard, the incremental up-to-date check, a parse failure -- must be
    on this side of the record, or refreshing an index would delete the very
    files it declined to re-parse. Only "no parser claims this extension" stays
    out, and such a file never had a row to lose. }
  if not FVisitedKeys.ContainsKey(LowerCase(AFilePath)) then
  begin
    FVisitedKeys.Add(LowerCase(AFilePath), True);
    FVisited.Add(AFilePath);
  end;
  { v0.46: file-size guard -- skip files that would overflow the tree-sitter
    native stack. The segfault is not catchable by Delphi (it is a native
    stack overflow, not an OS exception the RTL wraps). Default: 2048 KB.
    0 = unlimited (caller explicitly opted out). }
  var IsForm: Boolean:= MatchText(ExtractFileExt(AFilePath), FORM_EXTS);
  if FWalkFilter.MaxFileKB > 0 then
  begin
    var FileSize: Int64;
    try
      FileSize:= TFile.GetSize(AFilePath);
    except  // dl:ok bare-except@a4e3 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
      FileSize:= 0;
    end;
    { a form may be large only by its pictures: TakeFormText decides once it is read }
    if not IsForm and (FileSize > Int64(FWalkFilter.MaxFileKB) * BYTES_PER_KB) then
    begin
      ReportOversize(AFilePath, FileSize);
      Exit;
    end;
    if not IsForm and IsNearParseLimit(FileSize, FWalkFilter.MaxFileKB) then Writeln(ParseLimitWarning(AFilePath, FileSize, FWalkFilter.MaxFileKB));  { 1.52 BUDGET: warn within 10% of the limit }
  end;
  { STAMP FAST PATH (2026-10-14). The up-to-date test below needs the file's
    SHA, so every run read and hashed every file of the scope -- 1.3 s of a
    nothing-changed run over 2,218 files. A row that recorded the size of the
    bytes it hashed answers first: same write time and same size, the file is
    taken as unchanged without a read, as make and git's index take it. A row
    without a size (written before this) falls through to the full test, which
    records the size for next time. A rewrite that keeps both the second and
    the byte count is seen since 2.1: a size is only recorded from a read that
    started after the write time's second (STAMPHASH, below). }
  { Same guards as the full test below: an .inc carrying its host's context
    (Lane INC) and a file whose include origins moved (N-06) never skip here. }
  Mtime:= FileMTimeUnix(AFilePath);
  FReadStamps.AddOrSetValue(LowerCase(AFilePath), TPair<Int64, Int64>.Create(Mtime, -1));
  var MayResume: Boolean:= (FResumeFingerprint <> '') and
                           SameStr(FStore.FileIndexedFingerprint(AFilePath), FResumeFingerprint);
  var IncRun: TList<TIncInclusion>:= nil;
  var IsCtxInc: Boolean:= FIncludeContext and FPreprocessEnabled and SameText(ExtractFileExt(AFilePath), '.inc');
  var HasIncCtx: Boolean:= IsCtxInc
    and FIncContexts.TryGetValue(LowerCase(TPath.GetFullPath(AFilePath)), IncRun) and (IncRun.Count > 0);
  { 2.4 IDXFLAGS24: an explicit --deep over a shallow parse (or --shallow over a deep one) never skips, like an .inc in context. }
  var DepthDiffers: Boolean:= StoredDepthDiffers(AFilePath);
  { 2.20: nor does a file whose run was stopped before its facts were finished. }
  var MaySkip: Boolean:= (not HasIncCtx) and (not DepthDiffers) and ((not FForceReparse) or MayResume) and not FactsUnfinished(AFilePath);
  if MaySkip
    and IndexPages.IsSettled(AFilePath) { 2.13 }
    and FStore.FileStampIsCurrent(AFilePath, Mtime, TFile.GetSize(AFilePath))
    and not FStore.IncludeOriginsChanged(AFilePath)
    and not DprojFactsChanged(FStore, AFilePath) then { 2.1 N28: an edit of the .dproj alone }
  begin
    Inc(FSkippedUpToDate);
    Exit;
  end;
  var TRead: Int64:= ProfNow;
  { 2.1 STAMPHASH (racy stamp, as git's index calls it). A read that starts inside the second of the
    file's write time can be followed by a same-length rewrite in that same second: the stamp (second,
    size) does not move, and the fast path above would skip the edit forever. Such a row's size is recorded
    as unsettled (the freshness sweep still reads it; FileStampIsCurrent does not match it), so the next run
    hashes the bytes; once a read starts after that second, every later write must move the stamp, and the
    size is recorded settled. Mtime was sampled before the read. }
  var StampSettled: Boolean:= NowUnixUtc > Mtime;
  Source:= TFile.ReadAllBytes(AFilePath);
  FReadStamps.AddOrSetValue(LowerCase(AFilePath), TPair<Int64, Int64>.Create(Mtime, Length(Source)));
  // Sha/Mtime/up-to-date stay computed over the RAW on-disk bytes so file
  // identity + the incremental-skip contract are byte-identical to before the
  // v0.86 encoding fix (changing the sha basis would invalidate every already
  // indexed file's stored sha -> forced mass reindex).
  Sha:= TSourcePage.Stamp(Source);
  var ReadAsBefore: Boolean:= IndexPages.IsReadAsBefore(AFilePath, Source); { 2.13: always asked, it notes the page to store }
  // v0.4: incremental skip. If the file's already in the DB with the same
  // mtime and sha256, nothing to do - the parser would emit the same
  // symbols. Saves a parse + the per-file transaction.
  //
  // INBOX 2.3: "the parser would emit the same symbols" is only true while the
  // PARSER is the same. The test above keys on FILE identity (path+mtime+sha)
  // and knows nothing about what this build would produce, so after an engine
  // upgrade an unchanged file was skipped FOREVER and kept its older, poorer
  // parse -- a stale 0-match that is indistinguishable from "this symbol does
  // not exist". Reported against a procedure the index had never seen because
  // the DB predated the parser that could extract it; `touch` was the only
  // known workaround. FForceReparse is set for the whole run when the caller
  // detects an indexer-fingerprint change (or passes --force-reparse).
  { PER-FILE RESUME. When the run was forced ONLY because the engine fingerprint
    changed, a file already stamped with the CURRENT fingerprint has already been
    re-parsed by this engine -- by an earlier, interrupted run -- so the ordinary
    up-to-date test is trustworthy again for it. FResumeFingerprint is '' for
    --force-reparse and --rebuild, which therefore skip nothing, and '' can never
    equal a stored stamp because FileIndexedFingerprint returns '' for
    "unknown". Both halves fail toward re-parsing. }
  { Lane INC: an .inc whose host was parsed THIS run carries that host's
    context (the bytes the preprocessor produced under the host's live defines
    at the directive). Its context can change while its own bytes do not, so it
    is always re-parsed -- and it is only here because its host was. HasIncCtx
    and MayResume are computed above, before the stamp fast path. }
  // N-06: ...unless an include it took a uses clause from changed since its parse.
  { Content-hash skip (xerj item 7): the bytes are what the parse depends on, so a
    file whose sha256 matches but whose mtime moved (git checkout, touch, copy) is as
    up to date as one whose mtime did not. Same guards as above; the stored mtime is
    refreshed so the next run takes the plain path. Cannot change what is extracted. }
  if MaySkip
    and ReadAsBefore
    and (FStore.FileIsUpToDate(AFilePath, Mtime, Sha) or FStore.FileShaMatches(AFilePath, Sha))
    and not FStore.IncludeOriginsChanged(AFilePath)
    and not DprojFactsChanged(FStore, AFilePath) then { 2.1 N28 }
  begin
    if not FStore.FileIsUpToDate(AFilePath, Mtime, Sha) then FStore.RefreshFileMtime(AFilePath, Mtime);
    FStore.RecordFileSize(AFilePath, Length(Source), StampSettled); { arms the stamp fast path above, once settled }
    IndexPages.StoreNow(AFilePath);
    Inc(FSkippedUpToDate);
    Exit;
  end;
  AJob.ReadSize:= Length(Source);
  if IsForm and not TakeFormText(AFilePath, Source, AJob.FormError) then Exit;
  { COUNTED HERE, BEFORE THE PARSE, not at the commit. This counter's only job is
    to answer "could the database have changed?", and the caller uses a zero to
    SKIP the four whole-DB resolve passes. Over-counting costs a wasted pass;
    under-counting silently serves stale ancestry / call edges. Every exit below
    this line -- a parse failure, a rolled-back file transaction -- has already
    opened the door to a write, so the increment belongs above all of them. }
  Inc(FParsedFiles);
  FParsedPaths.AddOrSetValue(LowerCase(AFilePath), AFilePath); { INCR-BASEFIELD }
  AJob.Path          := AFilePath;
  AJob.Parser        := Parser;
  AJob.Source        := Source;
  AJob.Sha           := Sha;
  AJob.Mtime         := Mtime;
  AJob.StampSettled  := StampSettled;
  AJob.IsInclude     := IsCtxInc;
  AJob.Preprocess    := FPreprocessEnabled;
  AJob.Profile       := ProfileForFile(AFilePath);
  AJob.IncludeContext:= FIncludeContext;
  AJob.SearchPaths   := FIncSearchPaths;
  AJob.DocConfig     := FDocConfig;
  { 1.52 EXTINC (owner ruling B9i): every distinct context of the include -- this run's inclusions
    and the stored ones of hosts the run skipped; also when only the include itself changed. }
  if IsCtxInc then AJob.IncVars:= CollectIncVariants(AFilePath, IncRun, FStore.FileShaMatches(AFilePath, Sha));
  { 1.69 INC-QNAME: an include parsed in its host's context belongs to the host unit -- the first
    host by path when several include it. Its top-level rows are parented to that unit only when it
    is the ONLY host (several hosts keep the 1.52 EXTINC per-host binding of parentless rows). }
  if Length(AJob.IncVars) > 0 then
  begin
    var IncHostUnitId: Int64:= 0;
    var IncHosts: TArray<string>:= IncVariantHosts(AJob.IncVars);
    if FStore.GetIncludeHostUnit(IncHosts[0], TPath.GetFullPath(AFilePath), IncHostUnitId, AJob.IncHostUnit,
      AJob.IncHostSection) and (Length(IncHosts) = 1) then AJob.IncParentId:= IncHostUnitId;
  end;
  Inc(GProfPre, ProfNow - TRead);
  Result:= True;
end;

class procedure TIndexer.ExtractParse(const AJob: TFileJob; var ASrc: TFileText; var AOut: TFileExtract);
var
  ParseBytes : TBytes              ; { PP-Task-9: bytes actually parsed (preprocessed when enabled, else = Utf8) }
  PpRep      : TPPReport           ; { 149 EX2: the preprocess report (sites + regions) }
  Recorder   : TRecordingUnitSource; { INCRPP: which used units the host's IFs read }
  RecorderRef: IPPUnitSource       ; { INCRPP: holds Recorder's lifetime }
  PpRegions  : TArray<TPPRegion>   ; { 149 EX2: the file's conditional branches (pp_regions) }
  IncInUses  : TArray<Boolean>     ; { 149 EX2: per Sites entry, True = stands in a uses list }
  IfNames    : TArray<TPPIfName>   ; { 2.13: the declarations the file's IFs name }
  I          : Integer             ;
begin
  var TPre: Int64:= ProfNow;
  // v0.86 (Task 3): transcode ANSI/UTF-16 sources to valid UTF-8 before the
  // parse/slice pipeline (which assumes UTF-8). A valid CP1252 file (0xAE/0xA9
  // in a resourcestring -- the SOFTWID.PAS class) was SKIPPED here with
  // EEncodingError; now it parses. Downstream slice helpers see UTF-8.
  // A binary DFM that could not be converted (AdmitFile, TakeFormText): hand the RAW bytes to the parser so its own
  // binary-DFM diagnostic fires (transcoding would turn $FF into C3 BF and defeat it).
  // Checked here, not in EnsureUtf8Bytes, whose other callers all UTF8.GetString its result.
  var IsBinaryDfm: Boolean:= IsBinaryForm(AJob.Source);
  { 1.69 GDK-1: a PDF is binary too; its reader takes the raw bytes. }
  var IsRawDoc: Boolean:= IsBinaryDfm or IsRawBytesDocExt(ExtractFileExt(AJob.Path));
  var Utf8: TBytes:= if IsRawDoc then AJob.Source else EnsureUtf8Bytes(AJob.Source, AJob.Path);
  // PP-Task-9: when preprocessing is enabled, resolve compiler-directive
  // branches per the active define profile BEFORE parsing. Preprocess blanks
  // inactive-branch and directive bytes to spaces (LF preserved) and returns a
  // buffer of IDENTICAL byte length -- the offset-identity invariant -- so every
  // symbol/ref span the parser emits still maps 1:1 back to the original file
  // with NO source map. A per-file exception must NOT hard-fail the whole run:
  // log once, then index the RAW UTF-8 for that file (pre-Task-9 behaviour).
  if Length(AJob.IncVars) > 0 then
  begin
    { Lane INC: the host's view of this include. Same length as the raw .inc
      (offset identity), so every span is an .inc position; transcoded like the
      raw bytes are when the .inc is not UTF-8. No sites: an .inc is never a
      host, and its nested includes were reported by the host's own run. }
    ParseBytes:= EnsureUtf8Bytes(AJob.IncVars[0].Bytes); { the first context; the others below }
    IfNames   := AJob.IncVars[0].IfNames;
    AOut.Sites  := nil;
  end
  // E-PARITY-GRAPHIFY: Markdown is prose -- an IFDEF directive in it is text, and
  // an unclosed one would blank the rest of the document. Never pre-processed.
  // 1.69 GDK-1: nor is any other text document (.ini, .json, .pdf).
  else if AJob.Preprocess and not IsBinaryDfm and not IsTextDocExt(ExtractFileExt(AJob.Path)) then
  begin
    try
      // v(2026-08-16, INBOX-parse-error-shellshock-units): 'defines-only', NOT
      // the 2-arg overload. That overload uses IncludeMode 'off', which blanks
      // an {$I} include AND discards its {$DEFINE}s -- so a unit taking its
      // feature switches from a shared .inc (the standard legacy Delphi idiom)
      // evaluated its own {$IFDEF}s against defines it never received, and
      // silently indexed the WRONG BRANCH. It surfaced as a parse error only in
      // the three ShellShock units, whose dead branch happens to contain a
      // deliberate `!! Error:` breaker; everywhere else it was invisible.
      //
      // BaseDir is the unit's own directory so {$I SsDefine.inc} resolves as a
      // sibling; NearSearch stays on for the widened search. Include text is
      // still never spliced -- 'defines-only' contributes defines only, so the
      // offset-identity invariant is untouched.
      var PpOpts: TPPOptions:= TPPOptionsDefault;
      PpOpts.Profile    := AJob.Profile;
      PpOpts.IncludeMode:= 'defines-only';
      PpOpts.BaseDir    := TPath.GetDirectoryName(AJob.Path);
      PpOpts.SearchPaths:= AJob.SearchPaths; // lane INC: empty unless a project run set it
      { 1.67 COND-EXT: a host unit's run also reports its conditional header. }
      PpOpts.CollectConditionals:= MatchText(ExtractFileExt(AJob.Path), ['.pas', '.dpr', '.dpk']);
      PpOpts.CollectIncludeRegions:= PpOpts.CollectConditionals; { 1.69 PP-INC: host units only, like COND-EXT }
      // N-06: the report also hands back each active include's child output, so
      // a uses clause inside it can be extracted below; 149 EX2: and the file's
      // conditional branches (pp_regions). Same bytes as the 3-arg overload.
      { INCRPP: on a project run, learn which used units the host's IFs read. }
      var Outer: IPPUnitSource:= PPUnitSource;
      if AJob.IncludeContext and (Outer <> nil) then
      begin
        Recorder:= TRecordingUnitSource.Create(Outer);
        RecorderRef:= Recorder;
        PPSetThreadUnitSource(RecorderRef); { 1.71 PARWALK: this thread only; a worker must not swap the global }
        try
          ParseBytes:= PreprocessReport(Utf8, PpOpts, PpRep);
        finally
          PPSetThreadUnitSource(nil);
        end;
        AOut.UnitFiles:= Recorder.UnitFiles;
      end
      else
        ParseBytes:= PreprocessReport(Utf8, PpOpts, PpRep);
      AOut.Sites  := PpRep.Sites;
      AOut.Probes  := PpRep.Probes;
      PpRegions := PpRep.Regions;
      IfNames   := PpRep.IfNames;
      if PpOpts.CollectConditionals then { 1.67 COND-EXT: host units only (SPEC-COND-INDEX 1.1 / 1.2) }
      begin
        AOut.CondRows := ConditionalRows(PpRep.Conditionals);
        AOut.ActiveFp := PpRep.ActiveFp;
        AOut.InactIncs:= InactiveIncludes(PpRep.ScannedIncludes, PpRep.Probes);
        AOut.IncRegs  := IncludeRegionRows(PpRep.IncludeRegions);
      end;
    except
      on E: Exception do
      begin
        AOut.PpErrClass:= E.ClassName; { the store pass logs it, the first one of the run }
        AOut.PpErrText := E.Message;
        ParseBytes:= Utf8;
        AOut.Sites  := nil;
        AOut.Probes  := nil;
        PpRegions := nil;
        IfNames   := nil;
        AOut.CondRows  := nil; { 1.67 COND-EXT: a raw-text parse has no active code to fingerprint }
        AOut.ActiveFp  := '';
        AOut.InactIncs := nil;
        AOut.IncRegs   := nil;
      end;
    end;
  end
  else
    ParseBytes:= Utf8;
  { 149 EX2 (F4): a depth-0 include standing in a host uses list -- `uses <$I x.inc>` (an include directive as the entry list) --
    left the host a uses clause with no entries (the directive is blanked), which then
    swallowed the next section. Patch the parse bytes (same length) and remember which
    sites those were; the include's entries are taken below. Delphi hosts only. }
  IncInUses:= nil;
  var IncSpots: TArray<TIncPatchSpot>:= nil; { 1.65 EXT165-STORE: see INCLUDE PATCH SPOTS }
  if (Length(AOut.Sites) > 0) and MatchText(ExtractFileExt(AJob.Path), ['.pas', '.dpr', '.dpk']) then
  begin
    IncInUses:= MarkUsesListIncludes(AOut.Sites, Utf8, ParseBytes);
    { 1.63 X2: an include supplying a routine body / an expression gets a same-length placeholder. }
    MarkBodyExprIncludes(AOut.Sites, Utf8, ParseBytes);
    IncSpots:= IncludePatchSpots(AOut.Sites, Utf8, ParseBytes);
  end;
  ASrc.IncSpots:= IncSpots;
  AOut.Ticks.Pre:= ProfNow - TPre;
  var TProf: Int64:= ProfNow;
  AOut.Parse:= ParseInHost(AJob.Parser, ParseBytes, AJob.Path, AJob.IncHostUnit, AJob.IncHostSection,
    if Length(AJob.IncVars) > 0 then AJob.IncVars[0].Section else '');
  AddIfNameRefs(IfNames, AOut.Parse);
  if AJob.FormError <> '' then
    for var D: Integer:= 0 to High(AOut.Parse.Diagnostics) do
      AOut.Parse.Diagnostics[D]:= AOut.Parse.Diagnostics[D] + ' (the file cannot be read: ' + AJob.FormError + ')';
  if Length(AJob.IncVars) > 1 then
    ParseIncVariants(AJob.Parser, AJob.Path, AJob.IncHostUnit, AJob.IncHostSection, AJob.IncVars, AOut.Parse); { 1.52 EXTINC }
  // 149 EX2 (F6): the conditional branches the preprocess walked, as pp_regions rows.
  SetLength(AOut.Parse.PpRegions, Length(PpRegions));
  for I:= 0 to High(PpRegions) do
  begin
    AOut.Parse.PpRegions[I].Region   := PpRegions[I].Region;
    AOut.Parse.PpRegions[I].Branch   := PpRegions[I].Branch;
    AOut.Parse.PpRegions[I].Parent   := PpRegions[I].Parent;
    AOut.Parse.PpRegions[I].Nesting  := PpRegions[I].Nesting;
    AOut.Parse.PpRegions[I].Directive:= PpRegions[I].Directive;
    AOut.Parse.PpRegions[I].Condition:= PpRegions[I].Condition;
    AOut.Parse.PpRegions[I].StartLine:= PpRegions[I].StartLine;
    AOut.Parse.PpRegions[I].EndLine  := PpRegions[I].EndLine;
    AOut.Parse.PpRegions[I].Active   := PpRegions[I].Active;
  end;
  // 150 PP: the define / undef / test / include directives of the file's own text (pp_directives).
  if (not IsBinaryDfm) and MatchText(ExtractFileExt(AJob.Path), PP_DIRECTIVE_EXTS) then
    AOut.Parse.PpDirectives:= BuildPpDirectiveRows(AJob.Source, PpRegions);
  // N-06: a uses clause inside a depth-0 include becomes host rows carrying
  // OriginPath / IncludeLine (coordinates inside the .inc). Only for a Delphi
  // host (.pas/.dpr/.dpk): a DFM has no uses, and an .inc indexed on its own is
  // never a host. No sites at all under --no-preprocess.
  if Length(AOut.Sites) > 0 then
  begin
    var HostExt: string:= LowerCase(TPath.GetExtension(AJob.Path));
    if (HostExt = '.pas') or (HostExt = '.dpr') or (HostExt = '.dpk') then
    begin
      // 149 EX2 (F4): drop the uses-list placeholders, record the include facts.
      DropIncludePlaceholders(AOut.Sites, IncInUses, ParseBytes, AOut.Parse.UsesEntries);
      AOut.Parse.Includes:= BuildFileIncludeRows(AOut.Sites, IncInUses, AJob.Path, AOut.Parse.ImplementationLine);
      var IncRows: TArray<TUnitUse>:= ExtractIncludeUses(AOut.Sites, AJob.Parser, AJob.Path, AOut.Parse.ImplementationLine, IncInUses);
      if Length(IncRows) > 0 then AOut.Parse.UsesEntries:= AOut.Parse.UsesEntries + IncRows;
      // E14: a SCOPEDENUMS switch inside an include reaches the host's enums.
      ApplyIncludeScopedEnums(AOut.Sites, ParseBytes, AOut.Parse.Symbols);
    end;
  end;
  AOut.Ticks.Parse:= ProfNow - TProf;
  // v0.16: scan doc-comment regions from the source text once per file
  // so we can associate them with symbols by line proximity below.
  // Decode from the bytes the PARSER ACTUALLY SAW (ParseBytes -- preprocessed
  // when enabled, else the transcoded UTF-8) so doc-comment text and symbol line
  // positions agree. Blanking preserves byte length + LF, so the line structure
  // is identical to the raw file; blanked regions carry no doc-comments. For
  // pure-ASCII files with preprocessing off this is the prior UTF-8 decode.
  // A binary DFM (see IsBinaryDfm above) reaches here as raw bytes
  // (so the parser can name it) and is not decodable text: it yields no symbols,
  // so there is nothing to scan -- use empty text instead of an EEncodingError.
  var SourceText: string:= if IsRawDoc then '' else TEncoding.UTF8.GetString(ParseBytes);
  { Split ONCE here rather than just before the facts pass: BuildEnclosingLineMap
    needs the line count to size its map, and
    the facts pass below reuses the same array. }
  ASrc.Lines:= SourceText.Split([#10]);
  TProf:= ProfNow;
  ASrc.DocRegions:= TDocCommentScanner.Scan(SourceText);
  AOut.Ticks.DocScan:= ProfNow - TProf;
  { 151 ST: the dfm_properties / comment_facts rows, written by PutFileFacts. The
    producers (lanes Y2 / W1) decide by path and text; a binary .dfm gets AText ''. }
  if MatchText(ExtractFileExt(AJob.Path), ['.dfm', '.fmx']) then { 1.69 FWREC-3: a text .fmx too }
    AOut.Parse.DfmProperties:= ExtractDfmPropertyRows(AJob.Path, SourceText, AOut.Parse.DfmObjects);
  AOut.Parse.CommentFacts:= ExtractCommentFacts(AJob.Path, SourceText, AOut.Parse.Symbols);
end;

{ The routine whose body holds ALine (AEnclosing: BuildEnclosingLineMap); AOwner, what the producer said, when the line is in none. }
function OwnerAt(const AEnclosing: TArray<Int64>; ALine: Integer; AOwner: Int64): Int64;
begin
  Result:= if InRange(ALine, 0, High(AEnclosing)) and (AEnclosing[ALine] > 0) then AEnclosing[ALine] else AOwner;
end;

class procedure TIndexer.ExtractFacts(const AJob: TFileJob; const ASrc: TFileText; var AOut: TFileExtract);
var
  Syms         : TArray<TSymbol>                     ;
  LocalIds     : TDictionary<Integer, Int64>         ; { symbol index -> local id, stored symbols only }
  SymStartLines: TArray<Integer>                     ; { adp2-docregion-fix: every symbol's StartLine, sorted ascending -- see FindDocRegionAbove }
  Docs         : TList<TDocLink>                     ;
  Routines     : TList<TRoutineExtract>              ;
  Scope        : TSymbolFactsScope                   ;
  FieldsByClass: TDictionary<Integer, TArray<string>>; { taint T1: field names per in-array parent index, built once per file }
  Globals      : TArray<string>                      ; { taint T1: this file's unit-level variables }
  ArrayNames   : THashSet<string>                    ; { 2.6: the file's array fields and unit variables, lower-cased }
  Callees      : TDataFlowCallees                    ; { lane ARGOUT: this file's routine var/out masks, built lazily }

  { The doc region above ALine, as a link of symbol AIdx; nothing when there is none. }
  procedure LinkDoc(AIdx, ALine: Integer; AParse: Boolean);
  var
    Region: TDocCommentRegion;
    L     : TDocLink         ;
  begin
    // Task 13: AllowBlankLineGap and CaptureLooseComments come from
    // .drag-lint.json "docs" section via the run's DocConfig.
    Region:= FindDocRegionAbove(ASrc.DocRegions, ALine, AJob.DocConfig.AllowBlankLineGap, AJob.DocConfig.CaptureLooseComments, SymStartLines);
    if Region.Kind = TDocCommentKind(-1) then Exit;
    L:= Default(TDocLink);
    L.SymIdx  := AIdx;
    L.FromLine:= Region.StartLine;
    L.ToLine  := Region.EndLine;
    if AParse then
    begin
      L.Doc   := TDocCommentParser.Dispatch(Region);
      L.HasDoc:= L.Doc.HasContent;
    end;
    Docs.Add(L);
  end;

  procedure ExtractDocs;
  begin
    // adp2-docregion-fix: every symbol's StartLine in this file, sorted
    // ascending, so FindDocRegionAbove can reject a doc region that
    // actually belongs to an INTERVENING declaration (see its header
    // comment). Built once per file, not once per symbol.
    SetLength(SymStartLines, Length(Syms));
    for var K: Integer:= 0 to High(Syms) do SymStartLines[K]:= Syms[K].StartLine;
    TArray.Sort<Integer>(SymStartLines);
    for var K: Integer:= 0 to High(Syms) do
      if AOut.Stored[K] then LinkDoc(K, Syms[K].StartLine, True);
    AOut.Docs:= Docs.ToArray;
    Docs.Clear;
    { doclit: a /// block directly above a routine IMPLEMENTATION (the
      `procedure TFoo.Bar;` header in the implementation section) documents
      that routine too. Second pass, so a region a DECLARATION already
      claimed above keeps its owner (PaintDocOwner is first-wins). Same
      FindDocRegionAbove window and intervening-declaration guard; only the
      string_literals owner is painted -- symbol_docs is unchanged. }
    for var K: Integer:= 0 to High(Syms) do
    begin
      if not AOut.Stored[K] or (Syms[K].Kind not in [skMethod, skFunction, skProcedure, skConstructor, skDestructor]) then Continue;
      if (Syms[K].ImplStartLine <= 0) or (Syms[K].ImplStartLine = Syms[K].StartLine) then Continue;
      LinkDoc(K, Syms[K].ImplStartLine, False);
    end;
    AOut.ImplDocs:= Docs.ToArray;
  end;

  { v13 (v0.82): attribute each ref to the innermost routine whose impl body contains its StartLine
    (0 when in no body), from a line map built once per file (v0.85 PERF, see BuildEnclosingLineMap).
    The refs the include patch made are dropped (1.65 EXT165-STORE); patched files are hosts and have
    no RefIncVariants, so the two arrays stay parallel. }
  procedure ExtractRefs;
  var
    N   : Integer;
    Line: Integer;
    Encl: Int64  ;
  begin
    AOut.RefCount := Length(AOut.Parse.References);
    AOut.Enclosing:= BuildEnclosingLineMap(Syms, LocalIds, AOut.LineCount + 2);
    { 1.52 EXTINC: a ref of one define context is enclosed by a routine of that context. }
    var VarEncl: TArray<TArray<Int64>>:= IncVariantEnclosingMaps(AOut.Parse, Length(AJob.IncVars), LocalIds, AOut.LineCount + 2);
    if Length(ASrc.IncSpots) > 0 then
    begin
      N:= 0;
      for var K: Integer:= 0 to High(AOut.Parse.References) do
      begin
        var R: TReference:= AOut.Parse.References[K];
        if IsIncPlaceholderAt(ASrc.IncSpots, R.NameText, R.StartLine, R.StartCol) then Continue;
        AOut.Parse.References[N]:= R;
        Inc(N);
      end;
      SetLength(AOut.Parse.References, N);
    end;
    for var K: Integer:= 0 to High(AOut.Parse.References) do
    begin
      Line:= AOut.Parse.References[K].StartLine;
      { Out of the mapped range = a ref past the last source line: should not
        happen, but the old path handled any line, so keep that contract. }
      Encl:= if InRange(Line, 0, High(AOut.Enclosing)) then AOut.Enclosing[Line] else ResolveEnclosingSymbolId(Syms, LocalIds, Line);
      var RefVar: Integer:= if K < Length(AOut.Parse.RefIncVariants) then AOut.Parse.RefIncVariants[K] else 0;
      if (RefVar > 0) and (RefVar <= High(VarEncl)) and (Line >= 0) and (Line <= High(VarEncl[RefVar])) then
        Encl:= VarEncl[RefVar][Line];
      AOut.Parse.References[K].EnclosingSymbolId:= Encl;
    end;
  end;

  { taint T1: the data_flows inputs that are per file. }
  procedure NeedFlowTables;
  begin
    if FieldsByClass <> nil then Exit;
    FieldsByClass:= TDictionary<Integer, TArray<string>>.Create;
    ArrayNames:= THashSet<string>.Create;
    for var K: Integer:= 0 to High(Syms) do
      if (Syms[K].Kind in [skField, skVarDecl]) and TIndexFacts.IsArrayType(Syms[K].Signature) then ArrayNames.Add(LowerCase(Syms[K].Name));
    for var K: Integer:= 0 to High(Syms) do
      if Syms[K].Kind = skField then
      begin
        var Arr: TArray<string>;
        if not FieldsByClass.TryGetValue(Integer(Syms[K].ParentId), Arr) then Arr:= nil;
        FieldsByClass.AddOrSetValue(Integer(Syms[K].ParentId), Arr + [Syms[K].Name]);
      end
      else if (Syms[K].Kind = skVarDecl) and ((Syms[K].ParentId < 0) or (Syms[K].ParentId > High(Syms))
              or (Syms[Integer(Syms[K].ParentId)].Kind in [skUnit, skProgram, skPackage])) then
        Globals:= Globals + [Syms[K].Name];
  end;

  { v(ADP2 T2): index-time analysis facts -- one symbol_facts row per routine-kind symbol that HAS a
    body (ImplStartLine > 0). ASrc.Lines is split ONCE per file (on #10 only, matching
    TDocCommentScanner's own line-counting convention, so 1-based ImplStartLine/ImplEndLine index it
    correctly) and reused for every symbol. }
  procedure ExtractRoutine(AIdx: Integer);
  var
    Sym      : TSymbol         ;
    Own      : Int64           ;
    R        : TRoutineExtract ;
    Ast      : TSymbolFactsAst ; { taint T1 }
    Ctx      : TRoutineFactsCtx; { 1.56 EXT-S }
    OwnFields: TArray<string>  ;
  begin
    Sym:= Syms[AIdx];
    if (Sym.Kind not in [skFunction, skProcedure, skMethod, skConstructor, skDestructor]) then Exit;
    if Sym.ImplStartLine <= 0 then Exit;
    if not AOut.Stored[AIdx] then Exit;
    { Sym is a local copy: the analyses and the hooks see local ids, Parse.Symbols keeps its indices. }
    Sym.Id      := AIdx + 1;
    Sym.ParentId:= if (Sym.ParentId >= 0) and LocalIds.TryGetValue(Integer(Sym.ParentId), Own) then Own else -1;
    R:= Default(TRoutineExtract);
    R.SymIdx  := AIdx;
    R.HasFacts:= True;
    R.Facts:= TSymbolFactsAnalyzer.Analyze(Sym, AJob.Path, SliceBodyLines(ASrc.Lines, Sym.ImplStartLine, Sym.ImplEndLine),
      Scope, R.Pending, Ast, Syms); { EXT-DFMEV: class context for DfmEvent }
    RaiseIfBatchStandDownTaken; { after the analysis of one routine, which can run seconds on a huge one }
    // taint T1 (2026-10-27): the routine's data_flows rows, from the SAME
    // matched defProc (no second AST lookup). Field names: this file's
    // fields of the owning class (an ancestor's field from another unit is
    // emitted by NAME as an unclassified ref and resolved by the linter);
    // globals: this file's unit-level variables.
    if Ast.Found then
    begin
      NeedFlowTables;
      if (Syms[AIdx].ParentId < 0) or not FieldsByClass.TryGetValue(Integer(Syms[AIdx].ParentId), OwnFields) then OwnFields:= nil;
      { lane ARGOUT: this file's routines decide which arguments get an argout source }
      if Callees = nil then Callees:= TDataFlowFacts.BuildCallees(Syms);
      R.Flows:= TDataFlowFacts.Collect(Sym, Ast.Proc, Ast.Body, Ast.Src, OwnFields, Globals, Callees);
      RaiseIfBatchStandDownTaken; { after the routine's data-flow walk }
      R.Facts.IndexFacts:= TIndexFacts.Collect(Ast.Proc, Ast.Src,
        function(const pCallee: string; pPos: Integer): TIndexFactPass
        var
          Mask: TArray<Boolean>;
        begin
          if not Callees.TryGetValue(pCallee, Mask) then Exit(ifpUnknown);
          if (pPos > 0) and (pPos > High(Mask)) then Exit(ifpUnknown);
          Result:= if (pPos <= High(Mask)) and Mask[pPos] then ifpRef else ifpValue;
        end,
        function(const pName: string): Boolean
        begin
          Result:= ArrayNames.Contains(pName);
        end);
      { 1.56 EXT-S: the registered extraction hooks (B4, B14 ...) see the same routine and append }
      Ctx:= Default(TRoutineFactsCtx);
      Ctx.Sym        := Sym;
      Ctx.SymbolIdx  := AIdx;
      Ctx.FilePath   := AJob.Path;
      Ctx.Proc       := Ast.Proc;
      Ctx.Body       := Ast.Body;
      Ctx.Src        := Ast.Src;
      Ctx.OwnerFields:= OwnFields;
      Ctx.Globals    := Globals;
      Ctx.FileSymbols:= Syms;
      RunRoutineFactsHooks(Ctx, R.Flows, AOut.Ext);
      R.Flows:= DropIncPatchFlows(R.Flows, ASrc.IncSpots); { 1.65 EXT165-STORE }
    end;
    Routines.Add(R);
  end;

  { 1.52 EXTGAPS (HBEVENTS gap 2): a .dpr's MAIN BLOCK gets data_flows rows too, under the
    program symbol -- ExtractRoutine sees routines only, so 'Fill(GDpr)' and
    'Application.CreateForm(TMainForm, MainForm)' had no rows. Program-level vars are its
    globals. Same tree as the facts pass (TAstParseCache, memoized per file). }
  procedure ExtractMainBlock(AIdx: Integer);
  var
    Sym        : TSymbol         ;
    R          : TRoutineExtract ;
    Ctx        : TRoutineFactsCtx;
    ProgGlobals: TArray<string>  ;
  begin
    if not AOut.Stored[AIdx] then Exit;
    var PF:= TAstParseCache.Get(AJob.Path);
    if PF.Tree = nil then Exit;
    Sym:= Syms[AIdx];
    Sym.Id      := AIdx + 1;
    Sym.ParentId:= -1;
    ProgGlobals:= nil;
    for var K: Integer:= 0 to High(Syms) do
      if (Syms[K].Kind = skVarDecl) and (Syms[K].ParentId = AIdx) then ProgGlobals:= ProgGlobals + [Syms[K].Name];
    if Callees = nil then Callees:= TDataFlowFacts.BuildCallees(Syms);
    R:= Default(TRoutineExtract);
    R.SymIdx:= AIdx;
    R.Flows := TDataFlowFacts.CollectMainBlock(Sym, PF.Tree.RootNode, PF.Src, ProgGlobals, Callees);
    Ctx:= Default(TRoutineFactsCtx);
    Ctx.Sym        := Sym;
    Ctx.SymbolIdx  := AIdx;
    Ctx.FilePath   := AJob.Path;
    Ctx.Proc       := PF.Tree.RootNode;
    Ctx.Body       := PF.Tree.RootNode;
    Ctx.Src        := PF.Src;
    Ctx.Globals    := ProgGlobals;
    Ctx.FileSymbols:= Syms;
    Ctx.IsMainBlock:= True;
    RunRoutineFactsHooks(Ctx, R.Flows, AOut.Ext);
    R.Flows:= DropIncPatchFlows(R.Flows, ASrc.IncSpots); { 1.65 EXT165-STORE }
    Routines.Add(R);
  end;

begin
  Syms         := AOut.Parse.Symbols;
  Globals      := nil;
  Callees      := nil;
  Scope        := nil;
  FieldsByClass:= nil;
  ArrayNames   := nil;
  Routines     := nil;
  LocalIds     := nil;
  Docs         := TList<TDocLink>.Create;
  try
    Routines:= TList<TRoutineExtract>.Create;
    LocalIds:= TDictionary<Integer, Int64>.Create;
    AOut.LineCount:= Length(ASrc.Lines);
    { 1.65 EXT165-STORE: the include placeholder is no declaration; it gets no id. }
    SetLength(AOut.Stored, Length(Syms));
    for var I: Integer:= 0 to High(Syms) do
    begin
      AOut.Stored[I]:= not IsIncPlaceholderAt(ASrc.IncSpots, Syms[I].Name, Syms[I].StartLine, Syms[I].StartCol);
      if AOut.Stored[I] then LocalIds.Add(I, I + 1);
    end;
    var TProf: Int64:= ProfNow;
    ExtractDocs;
    AOut.Ticks.Docs:= ProfNow - TProf;
    TProf:= ProfNow;
    ExtractRefs;
    { X-23: the containing symbol of a literal, from a line map (see BuildContainingLineMap). }
    if Length(AOut.Parse.Literals) > 0 then AOut.Containing:= BuildContainingLineMap(Syms, LocalIds, AOut.LineCount + 2);
    AOut.Ticks.Maps:= ProfNow - TProf;
    TProf:= ProfNow;
    { 1.56 EXT-S: the file's 1.56 facts start from the parser's rows (B1 / B2 / B8 symbol extras,
      C-1 call literal arguments); the routine-facts hooks append; StoreFile writes them once. }
    AOut.Ext.SymbolExtras      := AOut.Parse.SymbolExtras;
    AOut.Ext.CallLiteralArgs   := DropIncPatchLiterals(AOut.Parse.CallLiteralArgs, ASrc.IncSpots); { 1.65 EXT165-STORE }
    AOut.Ext.StringExprs       := AOut.Parse.StringExprs;        { 1.63 X6-2 }
    AOut.Ext.MemberStringWrites:= AOut.Parse.MemberStringWrites; { 1.63 X6-3 }
    AOut.Ext.CallArgCounts     := AOut.Parse.CallArgCounts;      { 1.63 X6-5 }
    AOut.Ext.ValueUses         := AOut.Parse.ValueUses;          { 2.8 }
    { 150 EX3: a program / package root carries its project's unit scopes (the sibling .dproj's
      DCC_Namespace); 1.69 FWREC-2: and its framework (FrameworkType). }
    if MatchText(ExtractFileExt(AJob.Path), ['.dpr', '.dpk']) then
    begin
      AOut.UnitScopes:= ReadDprojUnitScopes(ChangeFileExt(AJob.Path, '.dproj'));
      AOut.Framework := ReadDprojFrameworkType(ChangeFileExt(AJob.Path, '.dproj'));
      AOut.DprojRefs := ReadDprojMembers(ChangeFileExt(AJob.Path, '.dproj')); { 2.1 N28 }
      AOut.LegacyDefs:= LegacyProjectDefines(AJob.Path); { 2.5 DOFFINGERPRINT25 }
    end;
    Scope:= TSymbolFactsScope.Create(Syms, LocalIds);
    for var I: Integer:= 0 to High(Syms) do
    begin
      RaiseIfBatchStandDownTaken; { 1.69 L-CTRLPIPE: one big file's facts run ~40 s; stop-now lands per routine }
      ExtractRoutine(I);
    end;
    for var I: Integer:= 0 to High(Syms) do
      if Syms[I].Kind = skProgram then
      begin
        ExtractMainBlock(I);
        Break;
      end;
    AOut.Routines:= Routines.ToArray;
    { 1.56 EXT-S: a call literal the producer left without a routine gets the enclosing one by line
      (the refs' own rule). 1.63 X6-2 / X6-3: string_exprs and member_string_writes the same way. }
    for var I: Integer:= 0 to High(AOut.Ext.CallLiteralArgs) do
      if AOut.Ext.CallLiteralArgs[I].SymbolId <= 0 then
        AOut.Ext.CallLiteralArgs[I].SymbolId:= OwnerAt(AOut.Enclosing, AOut.Ext.CallLiteralArgs[I].CallLine, AOut.Ext.CallLiteralArgs[I].SymbolId);
    for var I: Integer:= 0 to High(AOut.Ext.StringExprs) do
      AOut.Ext.StringExprs[I].SymbolId:= OwnerAt(AOut.Enclosing, AOut.Ext.StringExprs[I].Line, AOut.Ext.StringExprs[I].SymbolId);
    for var I: Integer:= 0 to High(AOut.Ext.MemberStringWrites) do
      AOut.Ext.MemberStringWrites[I].SymbolId:= OwnerAt(AOut.Enclosing, AOut.Ext.MemberStringWrites[I].Line, AOut.Ext.MemberStringWrites[I].SymbolId);
    AOut.Ticks.Facts:= ProfNow - TProf;
  finally
    Scope.Free;
    Callees.Free; { lane ARGOUT }
    FieldsByClass.Free;
    ArrayNames.Free;
    Routines.Free;
    Docs.Free;
    LocalIds.Free;
  end;
end;

function HasParseError(const ADiags: TArray<string>): Boolean;
begin
  Result:= False;
  for var Diag: string in ADiags do
    if Diag.Contains(': parse error [') then Exit(True);
end;

{ A unit that only .NET has. For a file without a syntax error this is the cheap question before IsDotNetSource. }
function UsesDotNet(const AUses: TArray<TUnitUse>): Boolean;
begin
  Result:= False;
  for var Item: TUnitUse in AUses do
    if DotNetName(Item.UnitName) <> '' then Exit(True);
end;

{ 2.14: what a file is that has a syntax error, and whether a file without symbols says that it is a unit. The text before the
  preprocessor decides, because it still holds the include directives. The text behind it decides about two things: a unit whose head
  was repaired (BlankHeadJunk) is one, and names of .NET count only where the compiler reads them. }
class procedure TIndexer.JudgeFile(const AJob: TFileJob; var AOut: TFileExtract);
begin
  AOut.UnitHead:= False;
  if not MatchText(ExtractFileExt(AJob.Path), ['.pas', '.inc', '.dpr', '.dpk']) then Exit;
  var ForDotNet: Boolean:= not SameText(ExtractFileExt(AJob.Path), '.inc') and (IndexText('clr', AJob.Profile.Defines) < 0);
  var Failed: Boolean:= HasParseError(AOut.Parse.Diagnostics);
  if not Failed and (Length(AOut.Parse.Symbols) > 0) and not (ForDotNet and UsesDotNet(AOut.Parse.UsesEntries)) then Exit;
  var Enc: TEncoding:= nil; { a UTF-8 / UTF-16 BOM decides, else ANSI (fibplus Locales\*.inc carry a BOM) }
  var BomLen: Integer:= TEncoding.GetBufferEncoding(AJob.Source, Enc, TSourcePage.Machine);
  var Text: string:= Enc.GetString(AJob.Source, BomLen, Length(AJob.Source) - BomLen);
  AOut.UnitHead:= SameText(ExtractFileExt(AJob.Path), '.pas') and HasUnitHead(Text);
  if Failed then AOut.NonUnit:= ClassifyNonUnit(AJob.Path, Text);
  var Tree: ISourceTree;
  if not Supports(AOut.Parse.SourceTree, ISourceTree, Tree) then Exit;
  var Resolved: string:= TSourcePage.ByteText(Tree.Src);
  if (AOut.NonUnit = nukUnitWithoutInterface) and (ClassifyNonUnit(AJob.Path, Resolved) = nukNone) then AOut.NonUnit:= nukNone;
  if ForDotNet and IsDotNetSource(Resolved) then AOut.NonUnit:= nukOtherPlatform;
end;

class procedure TIndexer.ExtractFile(const AJob: TFileJob; out AOut: TFileExtract);
var
  Src: TFileText;
begin
  AOut:= Default(TFileExtract);
  Src := Default(TFileText);
  try
    ExtractParse(AJob, Src, AOut);
    JudgeFile(AJob, AOut);
    try
      ExtractFacts(AJob, Src, AOut);
    except
      on EStandDownTaken do raise;
      on E: Exception do
      begin
        AOut.ErrClass:= E.ClassName;
        AOut.ErrText := E.Message;
      end;
    end;
  finally
    { v(ADP2 T3): the facts read AJob.Path's tree through TAstParseCache, which memoizes per file (one
      extra parse per FILE, not per routine). Nothing after the extraction needs the tree, so it goes
      here and a whole-tree run never accumulates one per file. }
    TAstParseCache.Clear;
    ResetSymbolFactsFileCaches; { the facts analyses' per-file memos end with the file too }
    AOut.Parse.SourceTree:= nil; { the parser's own tree: the store pass needs rows only }
    Src.DocRegions.Free;
  end;
end;

procedure TIndexer.ReportFailedFile(const APath, AClass, AMessage: string);
begin
  Inc(FFailedFiles);
  Flush(Output);
  Writeln(ErrOutput, Format('  ERROR indexing %s: %s: %s', [APath, AClass, AMessage]));
  Flush(ErrOutput);
end;

procedure TIndexer.StoreFile(const AJob: TFileJob; var AFile: TFileExtract);
var
  Token         : TFileTxToken                ;
  IdxToId       : TDictionary<Integer, Int64> ;
  Ids           : TArray<Int64>               ; { the same per symbol index; 0 = no row }
  DocOwnerByLine: TArray<Int64>               ; { doclit: line -> id of the symbol whose doc region covers it (0 = none); first symbol wins }
  UiTypes       : TDictionary<string, Boolean>; { CompleteSymbolFacts' per-file memo }

  { The symbols.id of a local id; 0 for none. }
  function DbId(ALocal: Int64): Int64;
  begin
    Result:= if (ALocal > 0) and (ALocal <= Length(Ids)) then Ids[ALocal - 1] else 0;
  end;

  procedure StoreSymbols;
  var
    Sym      : TSymbol       ;
    NewSymId : Int64         ;
    NextDoc  : Integer       ;
    IncPaired: TList<Integer>; { 1.69 INC-QNAME: body halves paired }
  begin
    NextDoc:= 0;
    SetLength(DocOwnerByLine, AFile.LineCount + 2); { zero-filled: 0 = no documented symbol }
    IncPaired:= TList<Integer>.Create;
    try
      for var I: Integer:= 0 to High(AFile.Parse.Symbols) do
      begin
        if not AFile.Stored[I] then Continue;
        Sym:= AFile.Parse.Symbols[I];
        { 1.69 INC-QNAME: the body of an interface routine of the host is that routine (one symbol,
          its body lines written onto the declaration); its header params are the declaration's. }
        if (AJob.IncParentId > 0) and (Sym.ParentId >= 0) and (Sym.Kind = skParam)
           and IncPaired.Contains(Integer(Sym.ParentId)) then Continue;
        var IsImplTop: Boolean:= (AJob.IncParentId > 0) and (Sym.ParentId < 0) and SameText(AJob.IncHostSection, 'implementation');
        if IsImplTop and (Sym.Kind in [skProcedure, skFunction]) and (Sym.ImplStartLine > 0)
           and (CountTopLevelNamed(AFile.Parse.Symbols, Sym.QualifiedName) = 1) then
        begin
          NewSymId:= FStore.PairIncludeImplHalf(AJob.IncParentId, Token.FileId, Sym.QualifiedName, Sym.Kind.ToText,
            Sym.ImplStartLine, Sym.ImplEndLine);
          if NewSymId > 0 then
          begin
            IdxToId.Add(I, NewSymId);
            Ids[I]:= NewSymId;
            IncPaired.Add(I);
            Continue;
          end;
        end;
        // Translate in-array parent index to actual DB id
        Sym.ParentId:= DbId(Sym.ParentId + 1);
        if Sym.ParentId = 0 then Sym.ParentId:= -1;
        { 1.69 INC-QNAME: a top-level declaration of a single-host include is a member of the host unit. }
        if (Sym.ParentId < 0) and (AJob.IncParentId > 0) and (Sym.Kind not in [skUnit, skProgram, skPackage]) then
          Sym.ParentId:= AJob.IncParentId;
        NewSymId:= FStore.UpsertSymbol(Token, Sym);
        IdxToId.Add(I, NewSymId);
        Ids[I]:= NewSymId;
        if I < Length(AFile.Parse.SymIncVariants) then FStore.TagSymbolIncVariant(Token, NewSymId, AFile.Parse.SymIncVariants[I]);
        // v0.16: the doc comment region attached to this symbol.
        while (NextDoc <= High(AFile.Docs)) and (AFile.Docs[NextDoc].SymIdx < I) do Inc(NextDoc);
        if (NextDoc <= High(AFile.Docs)) and (AFile.Docs[NextDoc].SymIdx = I) then
        begin
          if AFile.Docs[NextDoc].HasDoc then FStore.UpsertSymbolDoc(Token, NewSymId, AFile.Docs[NextDoc].Doc);
          PaintDocOwner(DocOwnerByLine, AFile.Docs[NextDoc].FromLine, AFile.Docs[NextDoc].ToLine, NewSymId);
        end;
      end;
    finally
      IncPaired.Free;
    end;
    { doclit: the implementation headers second, so a region a DECLARATION already claimed keeps its
      owner (PaintDocOwner is first-wins). }
    for var L: TDocLink in AFile.ImplDocs do PaintDocOwner(DocOwnerByLine, L.FromLine, L.ToLine, Ids[L.SymIdx]);
  end;

  procedure StoreFileRows;
  begin
    for var I: Integer:= 0 to High(AFile.Parse.DiBindings) do FStore.UpsertDiBinding(Token, AFile.Parse.DiBindings[I]);
    { v0.40.4: wipe-and-rewrite uses for this file so we never carry
      stale rows. DeleteUnitUsesForFile must run inside the open
      transaction to ensure consistency on rollback. }
    FStore.DeleteUnitUsesForFile(Token.FileId);
    for var I: Integer:= 0 to High(AFile.Parse.UsesEntries) do FStore.UpsertUnitUse(Token, AFile.Parse.UsesEntries[I]);
    // 149 EX2 (schema v24): file_includes / dfm_objects / pp_regions, replaced every parse.
    FStore.PutFileFacts(Token, AFile.Parse.Includes, AFile.Parse.DfmObjects, AFile.Parse.PpRegions, AFile.Parse.PpDirectives,
      AFile.Parse.DfmProperties, AFile.Parse.CommentFacts, IdxToId, AFile.Parse.Attributes);
    { 1.67 COND-EXT: the conditional header + active-code fingerprint, replaced every parse (a file
      indexed without the preprocessor, or not a host unit, loses both). }
    FStore.PutCondFacts(Token, AFile.CondRows, FProfileDigest, AFile.ActiveFp);
    { 1.69 COND-SEL-INACT: the includes only an inactive branch names, replaced every parse. }
    FStore.PutInactiveIncludes(Token, AFile.InactIncs);
    { 1.69 PP-INC: the host's links to the branches inside its includes, replaced every parse. }
    FStore.PutIncludeRegions(Token, AFile.IncRegs);
    { 150 Y2: every parsed .dfm replaces its navigation tree (a binary one deletes it). }
    if MatchText(ExtractFileExt(AJob.Path), ['.dfm', '.fmx']) then FStore.PutDfmNav(Token, AFile.Parse.DfmNavNodes, AFile.Parse.DfmNavProps);
    if MatchText(ExtractFileExt(AJob.Path), ['.dpr', '.dpk']) then
    begin
      FStore.PutProjectSettings(Token, PROJECT_SETTING_DCC_NAMESPACE, AFile.UnitScopes);
      FStore.PutProjectSettings(Token, PROJECT_SETTING_FRAMEWORK_TYPE, AFile.Framework);
      FStore.PutProjectSettings(Token, PROJECT_SETTING_DCC_REFERENCE, AFile.DprojRefs); { 2.1 N28 }
      FStore.PutProjectSettings(Token, PROJECT_SETTING_LEGACY_DEFINES, AFile.LegacyDefs); { 2.5 DOFFINGERPRINT25 }
    end;
  end;

  { v10: text-content index. The literal's owner by line, then the row. Per-file delete keeps
    re-index idempotent (FTS cascades via triggers). }
  procedure StoreLiterals;
  var
    Lit    : TStringLiteral             ;
    EnclId : Int64                      ; { X-23: containing symbol id of one literal (0 = none) }
    Cell   : Int64                      ;
    IdToIdx: TDictionary<Int64, Integer>; { doclit: db id -> index in Parse.Symbols }
  begin
    FStore.DeleteStringLiteralsForFile(Token.FileId);
    IdToIdx:= TDictionary<Int64, Integer>.Create;
    try
      for var Pair in IdxToId do IdToIdx.AddOrSetValue(Pair.Value, Pair.Key);
      for var I: Integer:= 0 to High(AFile.Parse.Literals) do
      begin
        Lit:= AFile.Parse.Literals[I];
        Lit.FileId:= Token.FileId;
        { X-23: the line map answers; SQL only for a tie, a line outside the map, or a symbol that
          got no row of its own (a paired body's parameter). }
        Cell  := if InRange(Lit.StartLine, 0, High(AFile.Containing)) then AFile.Containing[Lit.StartLine] else CContainingAmbiguous;
        EnclId:= DbId(Cell);
        if (Cell <> 0) and (EnclId = 0) then EnclId:= FStore.FindContainingSymbol(Token.FileId, Lit.StartLine).Id;
        { doclit (body literals): the containing map answers by DECLARATION
          span, and a method's declaration is in its class, so a literal in
          the implementation body landed on the unit. The innermost routine
          whose BODY covers the line (EnclosingByLine, the refs' own rule) owns
          it -- unless the containing symbol is itself declared inside that
          body (a local const/var), which is more specific. A line in no body
          (initialization/finalization, unit-level consts) is unchanged. }
        if InRange(Lit.StartLine, 0, High(AFile.Enclosing)) and (AFile.Enclosing[Lit.StartLine] > 0) then
          EnclId:= PreferBodyRoutine(EnclId, DbId(AFile.Enclosing[Lit.StartLine]), AFile.Parse.Symbols, IdToIdx);
        { doclit: a /// line is owned by the declaration it DOCUMENTS (the same
          FindDocRegionAbove decision that wrote symbol_docs above), not by the
          scope it sits in. A /// block no declaration claims keeps the
          containing-scope answer. }
        if (Lit.Kind = 'doc') and InRange(Lit.StartLine, 0, High(DocOwnerByLine)) and (DocOwnerByLine[Lit.StartLine] > 0) then
          EnclId:= DocOwnerByLine[Lit.StartLine];
        if EnclId > 0 then Lit.SymbolId:= EnclId;
        FStore.UpsertStringLiteral(Token, Lit);
      end;
    finally
      IdToIdx.Free;
    end;
  end;

  { v(ADP2 T2): symbol_facts + data_flows, inside the file transaction, so a failure rolls back
    atomically with the rest of the file. Invalidation: OpenFileTx either DELETEd this file's OLD
    symbol rows (symbol_facts.symbol_id is ON DELETE CASCADE) or, under 1.53.0 symbol-id reuse,
    cleared the facts of every old id it may hand back (ClearEmitOwnedSymbolRows), so a stale facts
    row can never outlive its emission. }
  procedure StoreRoutine(var ARoutine: TRoutineExtract);
  var
    SymId: Int64          ;
    H    : THeldFieldFacts;
  begin
    RaiseIfBatchStandDownTaken;
    SymId:= Ids[ARoutine.SymIdx];
    if ARoutine.HasFacts then
    begin
      ARoutine.Facts.SymbolId:= SymId;
      var TPut: Int64:= ProfNow;
      { 1.71: the UI question waits for the whole walk; only the own-file one (ReturnTypeGate) is asked here. }
      if Length(ARoutine.Pending.UiTouches) > 0 then HoldUiTouches(SymId, ARoutine.Pending.UiTouches);
      ARoutine.Pending.UiTouches:= nil;
      CompleteSymbolFacts(FStore, Token.FileId, ARoutine.Pending, UiTypes, ARoutine.Facts);
      Inc(GProfComplete, ProfNow - TPut);
      TPut:= ProfNow;
      FStore.PutSymbolFacts(ARoutine.Facts);
      Inc(GProfFactsPut, ProfNow - TPut);
      { 1.56 EXT-S2: the self-check reads back the must_writes the REAL analysis wrote (no seed) }
      if FStoreSelfCheck then
      begin
        var Sym: TSymbol:= AFile.Parse.Symbols[ARoutine.SymIdx];
        Sym.Id:= SymId;
        SelfCheckMustWrites(FStore, Sym, ARoutine.Facts.MustWrites, AJob.Path);
        if Length(ARoutine.Flows) > 0 then GSelfCheckRoutineId:= SymId; { the last routine the self-check hook saw }
      end;
    end;
    for var I: Integer:= 0 to High(ARoutine.Flows) do
    begin
      ARoutine.Flows[I].SymbolId:= DbId(ARoutine.Flows[I].SymbolId);
      ARoutine.Flows[I].OwnerId := DbId(ARoutine.Flows[I].OwnerId);
    end;
    var TFlows: Int64:= ProfNow;
    FStore.PutDataFlows(Token, ARoutine.Flows);
    Inc(GProfFlowsPut, ProfNow - TFlows);
    // v23 (spec F1): hold the candidates for the facts-inherited pass.
    // Only a routine with an owning class AND something unclassified is
    // worth a record -- everything else can gain nothing from ancestors.
    if (Length(ARoutine.Facts.HeldReads) = 0) and (Length(ARoutine.Facts.HeldWrites) = 0) then Exit;
    H.SymbolId:= SymId;
    H.ClassId := DbId(AFile.Parse.Symbols[ARoutine.SymIdx].ParentId + 1);
    if H.ClassId <= 0 then Exit;
    H.OwnReads  := Intern(ARoutine.Facts.OwnReads);
    H.OwnWrites := Intern(ARoutine.Facts.OwnWrites);
    H.HeldReads := Intern(ARoutine.Facts.HeldReads);
    H.HeldWrites:= Intern(ARoutine.Facts.HeldWrites);
    H.FilePath  := AJob.Path;
    FHeld.Add(H);
  end;

  { 1.56 EXT-S: the file's 1.56 facts, local ids translated, replace the old rows. }
  procedure StoreExtFacts;
  begin
    for var I: Integer:= 0 to High(AFile.Ext.DsFieldAccesses   ) do AFile.Ext.DsFieldAccesses   [I].SymbolId:= DbId(AFile.Ext.DsFieldAccesses   [I].SymbolId);
    for var I: Integer:= 0 to High(AFile.Ext.LoopFacts         ) do AFile.Ext.LoopFacts         [I].SymbolId:= DbId(AFile.Ext.LoopFacts         [I].SymbolId);
    for var I: Integer:= 0 to High(AFile.Ext.CallLiteralArgs   ) do AFile.Ext.CallLiteralArgs   [I].SymbolId:= DbId(AFile.Ext.CallLiteralArgs   [I].SymbolId);
    for var I: Integer:= 0 to High(AFile.Ext.StringExprs       ) do AFile.Ext.StringExprs       [I].SymbolId:= DbId(AFile.Ext.StringExprs       [I].SymbolId);
    for var I: Integer:= 0 to High(AFile.Ext.MemberStringWrites) do AFile.Ext.MemberStringWrites[I].SymbolId:= DbId(AFile.Ext.MemberStringWrites[I].SymbolId);
    for var I: Integer:= 0 to High(AFile.Ext.AliasSlots        ) do AFile.Ext.AliasSlots        [I].SymbolId:= DbId(AFile.Ext.AliasSlots        [I].SymbolId);
    for var I: Integer:= 0 to High(AFile.Ext.AliasEvents       ) do AFile.Ext.AliasEvents       [I].SymbolId:= DbId(AFile.Ext.AliasEvents       [I].SymbolId);
    for var I: Integer:= 0 to High(AFile.Ext.AliasSummaries    ) do AFile.Ext.AliasSummaries    [I].SymbolId:= DbId(AFile.Ext.AliasSummaries    [I].SymbolId);
    var TExt: Int64:= ProfNow;
    FStore.PutExtFacts(Token, AFile.Ext, IdxToId);
    Inc(GProfExtPut, ProfNow - TExt);
    if FStoreSelfCheck then VerifyStoreSelfCheck(Token.FileId, AJob.Path, AFile.Ext, IdxToId);
  end;

begin
  Inc(GProfPre    , AFile.Ticks.Pre    );
  Inc(GProfParse  , AFile.Ticks.Parse  );
  Inc(GProfDocScan, AFile.Ticks.DocScan);
  Inc(GProfSymbols, AFile.Ticks.Docs   );
  Inc(GProfRefs   , AFile.Ticks.Maps   );
  Inc(GProfFacts  , AFile.Ticks.Facts  );
  Inc(GProfFiles);
  if AFile.PpErrClass <> '' then LogPreprocessFallbackOnce(AJob.Path, AFile.PpErrClass, AFile.PpErrText);
  if AJob.IncludeContext and MatchText(ExtractFileExt(AJob.Path), ['.pas', '.dpr', '.dpk']) then
    RememberIncludeSites(AJob.Path, AFile.Sites, AFile.Probes, AFile.UnitFiles, True)
  { 1.67 COND-SEL: a folder / library run records the host's RESOLVED includes as well, so an edited
    include re-parses its host (file_build.active_fp and the header follow it). Unresolved probes are
    not recorded here: re-asking their near search on every incremental library run costs a folder
    listing per host. 2.13: the found ones are; their search ends at the file. }
  else if AJob.Preprocess and MatchText(ExtractFileExt(AJob.Path), ['.pas', '.dpr', '.dpk']) then
    RememberIncludeSites(AJob.Path, AFile.Sites, FoundProbes(AFile.Probes), nil, False);
  UiTypes:= nil;
  IdxToId:= TDictionary<Integer, Int64>.Create;
  try
    if AFile.ErrClass <> '' then
    begin
      ReportFailedFile(AJob.Path, AFile.ErrClass, AFile.ErrText); { nothing was written: the file keeps its previous rows }
      Exit;
    end;
    UiTypes:= TDictionary<string, Boolean>.Create;
    { 2.5 LIBNONUNIT25: a folder / library walk keeps only the files row of a file that failed to parse and
      is not a compilation unit (DRagLint.Index.NonUnit): no symbols, references or facts. An include parsed
      in its hosts' contexts is never one. }
    var NonUnit: TNonUnitKind:= if FDeferIncReports and not AJob.IsInclude then AFile.NonUnit else nukNone;
    SetLength(Ids, Length(AFile.Parse.Symbols));
    var HeldBefore: Integer:= FHeld.Count + FHeldUi.Count;
    var TProf: Int64:= ProfNow;
    Token:= FStore.OpenFileTx(AJob.Path, AJob.Mtime, AJob.Sha, AJob.Parser.LanguageName);
    try
      { 1.68 EXT168-STORE: these three write in the file's transaction, so they sit under the
        handler that rolls it back. Above the try, a failure left the file's savepoint OPEN and
        shifted every later nesting level of the batch (a file commit then released the batch). }
      FStore.RecordFileSize(AJob.Path, AJob.ReadSize, AJob.StampSettled); { in the file's transaction: the bytes just hashed }
      IndexPages.StoreNow(AJob.Path);
      if IsDelphiUnitFile(AJob.Path) then FStore.RecordFileDepth(Token.FileId, AFile.Parse.Deep);
      // v0.16: clear stale doc rows for this file before emitting fresh ones
      // (OpenFileTx already cleared refs; symbols are deleted, or under 1.53.0
      // symbol-id reuse rewritten in place -- UpsertSymbol may return an OLD id).
      FStore.DeleteFileDocs(Token.FileId);
      if AJob.IsInclude then FStore.PutIncVariants(Token, IncVariantRows(AJob.IncVars)); { 1.52 EXTINC }
      Inc(GProfOpenTx, ProfNow - TProf);
      if NonUnit <> nukNone then
      begin
        FStore.MarkNonUnit(Token, NonUnitKindText(NonUnit));
        FStore.MarkFactsPending(Token, False);
        FStore.CommitFileTx(Token);
        ReportProgress(AJob.Path, 0, 0, 0);
        CountNonUnit(AJob.Path, NonUnit);
        Exit;
      end;
      TProf:= ProfNow;
      StoreSymbols;
      Inc(GProfSymbols, ProfNow - TProf);
      TProf:= ProfNow;
      for var I: Integer:= 0 to High(AFile.Parse.References) do
      begin
        var Ref: TReference:= AFile.Parse.References[I];
        Ref.EnclosingSymbolId:= DbId(Ref.EnclosingSymbolId);
        FStore.UpsertReference(Token, Ref);
        FStore.TagLastRefIncVariant(Token, if I < Length(AFile.Parse.RefIncVariants) then AFile.Parse.RefIncVariants[I] else 0);
      end;
      Inc(GProfRefs, ProfNow - TProf);
      TProf:= ProfNow;
      StoreFileRows;
      Inc(GProfUses, ProfNow - TProf);
      TProf:= ProfNow;
      StoreLiterals;
      Inc(GProfLiterals, ProfNow - TProf);
      TProf:= ProfNow;
      for var K: Integer:= 0 to High(AFile.Routines) do StoreRoutine(AFile.Routines[K]);
      StoreExtFacts;
      Inc(GProfFacts, ProfNow - TProf);
      TProf:= ProfNow;
      if (FTestFailFileName <> '') and SameText(ExtractFileName(AJob.Path), FTestFailFileName) then
        raise EInOutError.Create('DRAGLINT_INDEX_TEST_FAIL_FILE: injected store failure');
      { 2.20: what this file holds lives in memory until ApplyInheritedFieldFacts; the mark says so on disk. }
      var Pending: Boolean:= FHeld.Count + FHeldUi.Count > HeldBefore;
      FStore.MarkFactsPending(Token, Pending);
      FStore.CommitFileTx(Token);
      if Pending then FMarked.Add(AJob.Path);
      Inc(GProfCommit, ProfNow - TProf);
      { 152c RINC2: during a folder walk an include with a tree parse error is reported at the
        walk's end (FlushDeferredIncReports), when every host's include sites are stored. }
      var HeldIt: Boolean:= False;
      if SameText(ExtractFileExt(AJob.Path), '.inc') then HeldIt:= HasParseError(AFile.Parse.Diagnostics);
      if HeldIt then
      begin
        var Held: TDeferredIncReport;
        Held.Path   := AJob.Path;
        Held.Symbols:= Length(AFile.Parse.Symbols);
        Held.Refs   := AFile.RefCount;
        Held.Diags  := AFile.Parse.Diagnostics;
        FDeferredIncs:= FDeferredIncs + [Held];
      end
      else
      begin
        ReportFileDiagnostics(AJob.Path, Length(AFile.Parse.Symbols), AFile.RefCount, AFile.Parse.Diagnostics);
        if AFile.UnitHead and (Length(AFile.Parse.Symbols) = 0) then
          NoteUnreadable(AJob.Path, if Length(AFile.Parse.Diagnostics) > 0 then AFile.Parse.Diagnostics[0] else 'no declaration was recognised');
      end;
    except
      on E: EStandDownTaken do
      begin
        { 1.69 L-CTRLPIPE: a maintenance stand-down inside this file -- NOT a failed file. The file's
          savepoint goes (its files row was written inside it, so the file leaves no row at all); every
          file before it is complete in the batch, which the stand-down's close commits. }
        FStore.RollbackFileTx(Token);
        BatchStandDownExit(FStore as TObject);
        raise;
      end;
      on E: Exception do
      begin
        { The file keeps its previous rows (or none), so the caller must be able to fail the run --
          see IIndexer.FailedFiles. 1.68 EXT168-STORE: the ORIGINAL error is printed BEFORE the
          rollback, and the rollback can never replace it (INBOX index-no-transaction-active: a
          ROLLBACK on a transaction SQLite had already ended died FATAL and E was never shown). }
        ReportFailedFile(AJob.Path, E.ClassName, E.Message);
        try
          FStore.RollbackFileTx(Token);
        except
          on L: EFileBatchLost do
          begin
            { the store reopened the batch; the walk goes on, the lost files fail the run }
            Inc(FFailedFiles, L.LostFiles);
            FKeepMarks:= True;
            Writeln(ErrOutput, '  ERROR ' + L.Message);
            Flush(ErrOutput);
          end;
          on R: Exception do
          begin
            { the store's state is unknown: stop, after E has been shown }
            Writeln(ErrOutput, Format('  ERROR rolling back %s: %s: %s', [AJob.Path, R.ClassName, R.Message]));
            Flush(ErrOutput);
            raise;
          end;
        end;
      end;
    end;
  finally
    UiTypes.Free;
    IdxToId.Free;
    // v(ADP3 T4e): flush the progress stream once per file, so an abnormal
    // termination cannot swallow COMPLETED lines from the tail of this log.
    //
    // PRECONDITION, and it is not decorative (register K54): what this buys
    // is "no completed line is lost", NOT "the file always ends on a line
    // terminator". The RTL still empties the 128-byte buffer the instant it
    // fills, so a SINGLE emitted line longer than 128 bytes reaches disk in
    // 128-byte pieces and an outside reader can see it cut mid-line no matter
    // how often this flushes -- and the `DIAG:` lines of the very corpus this
    // was diagnosed on DO exceed 128 (`    DIAG: ` + a DevExpress or Raize
    // source path + a parser message). The same holds for one file emitting a
    // progress line plus enough DIAG lines to total over 128 bytes between
    // two flushes. What the flush guarantees unconditionally is that a
    // completed burst is not still SITTING in the buffer when the process
    // dies -- which is what destroyed the evidence below.
    //
    // Delphi buffers `Output` through TTextRec.BufPtr, and TTextBuf is
    // `array[0..127]` -- 128 bytes. A buffered stream reaches the disk only
    // when that buffer FILLS, or when the RTL closes Output during a normal
    // _Halt0. A process that dies WITHOUT _Halt0 (TerminateProcess,
    // ExitProcess, a fault) therefore loses whatever is still in the buffer,
    // and the log ends wherever the last 128-byte boundary fell -- mid-line,
    // usually mid-token.
    //
    // That is not hypothetical: it destroyed the evidence in
    // docs\INBOX-index-all-win32-library-rebuild-aborts.md. All three
    // surviving logs of that report's five aborted runs stop mid-token, and
    // the drag-lint-written byte count of each is an EXACT multiple of 128
    // (120448 = 941*128, 413312 = 3229*128, 23936 = 187*128). The report
    // read its last visible line as the crash site; it was only the last
    // full buffer. Up to 127 bytes -- one to two whole files' worth of
    // progress -- were silently discarded on every run.
    //
    // Flushing HERE rather than inside ReportProgress is deliberate: this
    // finally is the single per-file exit point, so it covers the success
    // path (progress line + its DIAG lines) and the `ERROR indexing` path
    // alike, exactly once per file, and it cannot be bypassed by the except
    // branch above. Cost is one <=128-byte WriteFile per file, which is
    // nothing beside parsing it. Unguarded, matching the existing Flush
    // sites (DRagLint.CLI.pas, DRagLint.MCP.Server.pas): a stdout that
    // cannot be written is not a condition this loop can meaningfully
    // continue through.
    // Guarded by DLTester DLT.T4cs2.IndexProgressFlush.
    Flush(Output);
  end;
end;

constructor EIndexWorkerFailed.CreateFor(const APath, AClass, AText: string);
begin
  inherited CreateFmt('extracting %s failed: %s: %s', [APath, AClass, AText]);
  FFilePath := APath;
  FFailClass:= AClass;
  FFailText := AText;
end;

constructor TIndexer.TExtractWorker.Create(ATodo: TThreadedQueue<TPending>; AWake: TEvent; AJitterMs: Integer;
  const AFailLeaf: string; ASeed: Cardinal);
begin
  FTodo    := ATodo;
  FWake    := AWake;
  FJitterMs:= AJitterMs;
  FFailLeaf:= AFailLeaf;
  FSeed    := ASeed or 1;
  inherited Create(False);
end;

procedure TIndexer.TExtractWorker.Execute;
var
  P: TPending;
begin
  try
    while FTodo.PopItem(P) = wrSignaled do
    begin
      if P = nil then Break;
      var T: Int64:= ProfNow;
      try
        if FJitterMs > 0 then
        begin
          FSeed:= FSeed xor (FSeed shl XORSHIFT_A);
          FSeed:= FSeed xor (FSeed shr XORSHIFT_B);
          FSeed:= FSeed xor (FSeed shl XORSHIFT_C);
          TThread.Sleep(FSeed mod Cardinal(FJitterMs + 1)); { test seam: workers finish out of walk order }
        end;
        if (FFailLeaf <> '') and SameText(ExtractFileName(P.Job.Path), FFailLeaf) then
          raise EIndexWorkerFailed.Create('forced worker failure (DRAGLINT_INDEX_TEST_WORKER_FAIL)'); { test seam }
        TIndexer.ExtractFile(P.Job, P.Parts);
      except
        on E: Exception do { never an EStandDownTaken: that one is raised on the main thread only }
        begin
          P.FailClass:= E.ClassName;
          P.FailText := E.Message;
        end;
      end;
      P.Ticks:= ProfNow - T;
      AtomicExchange(P.Done, 1);
      FWake.SetEvent;
    end;
  finally
    TAstParseCache.ReleaseThread;
  end;
end;

procedure TIndexer.SetWorkers(AWorkers: Integer; AQueueMB: Integer);
const
  DEFAULT_QUEUE_MB = 32; { bytes of parsed files waiting for the writer, when the caller names none }
  {$IFDEF CPU32BITS}
  MOST_WORKERS = 8; { 2.16: each thread takes 64 MB of addresses for its stack, and 30 of them left no room for the first file }
  {$ELSE}
  MOST_WORKERS = MaxInt;
  {$ENDIF}
begin
  if FTodo <> nil then Exit; { once }
  FWorkers:= Max(1, Min(Min(AWorkers, MOST_WORKERS), TThread.ProcessorCount - 2));
  FQueueCapBytes:= Int64(if AQueueMB > 0 then AQueueMB else DEFAULT_QUEUE_MB) * BYTES_PER_KB * BYTES_PER_KB;
  GProfWorkers:= FWorkers;
  if FWorkers <= 1 then Exit;
  { 2.1 PARWALK2 test seams (DLTester area v210parwalk): a random delay of up to N ms before each
    extraction, so workers finish out of walk order; and a forced failure for one file leaf name. }
  var Jitter: Integer:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_INDEX_TEST_WORKER_JITTER'), 0);
  var FailLeaf: string:= GetEnvironmentVariable('DRAGLINT_INDEX_TEST_WORKER_FAIL');
  FWake:= TEvent.Create(nil, False, False, '');
  { 2.1 PARWALK2: TThreadedQueue allocates its whole ring at Create: MaxInt slots were a 16 GB array (commit
    charge; EurekaLog's debug manager raised ERangeError freeing it). A full ring blocks the writer's push
    until a worker pops, which the workers do without the writer. }
  FTodo:= TThreadedQueue<TPending>.Create(WORKER_QUEUE_SLOTS, INFINITE, INFINITE);
  FPool:= TObjectList<TThread>.Create(True);
  for var I: Integer:= 1 to FWorkers do
    FPool.Add(TExtractWorker.Create(FTodo, FWake, Jitter, FailLeaf, Cardinal(I) * JITTER_SEED_STEP));
end;

function TIndexer.Workers: Integer;
begin
  Result:= FWorkers;
end;

function TIndexer.StoreHead(AWait: Boolean): Boolean;
const
  WAKE_POLL_MS = 100; { the writer re-checks the head file at least this often }
var
  P  : TPending;
  Key: string  ;
  N  : Integer ;
begin
  if FPending.Count = 0 then Exit(False);
  P:= FPending.Peek;
  while AtomicCmpExchange(P.Done, 0, 0) = 0 do
  begin
    if not AWait then Exit(False);
    FWake.WaitFor(WAKE_POLL_MS);
    try
      RaiseIfBatchStandDownTaken; { 1.69 L-CTRLPIPE: stop-now lands while the writer waits }
    except
      on EStandDownTaken do
      begin
        BatchStandDownExit(FStore as TObject);
        raise;
      end;
    end;
  end;
  FPending.Dequeue;
  Dec(FPendingBytes, P.Weight);
  Key:= LowerCase(P.Job.Path);
  if FPendingKeys.TryGetValue(Key, N) and (N > 1) then FPendingKeys[Key]:= N - 1 else FPendingKeys.Remove(Key);
  try
    if P.FailClass <> '' then
    begin
      var F: TWorkerFailure;
      F.Path     := P.Job.Path;
      F.FailClass:= P.FailClass;
      F.FailText := P.FailText;
      FFailures.Enqueue(F); { raised by RaiseWorkerFailure once the current call lost nothing else }
      Exit(True);
    end;
    Inc(GProfExtract, P.Ticks); { summed over the workers: more than the wall time }
    var T: Int64:= ProfNow;
    StoreFile(P.Job, P.Parts);
    Inc(GProfStore, ProfNow - T);
  finally
    P.Free;
  end;
  Result:= True;
end;

procedure TIndexer.RaiseWorkerFailure;
begin
  if FFailures.Count = 0 then Exit;
  var F: TWorkerFailure:= FFailures.Dequeue;
  raise EIndexWorkerFailed.CreateFor(F.Path, F.FailClass, F.FailText);
end;

procedure TIndexer.Drain;
begin
  while FPending.Count > 0 do StoreHead(True);
  RaiseWorkerFailure;
end;

procedure TIndexer.IndexFileQueued(const AFilePath: string);
var
  Job  : TFileJob    ;
  Parts: TFileExtract;
  P    : TPending    ;
  N    : Integer     ;
begin
  { Admission runs ahead of the queue: it reads the file's own rows and the disk only. Two cases need
    every earlier file stored first: an .inc parsed in its hosts' contexts (the contexts come from the
    hosts' StoreFile, the host unit from the store) and a path that is queued already. }
  if FPendingKeys.ContainsKey(LowerCase(AFilePath))
     or (FIncludeContext and FPreprocessEnabled and SameText(ExtractFileExt(AFilePath), '.inc')) then
    while FPending.Count > 0 do StoreHead(True); { not Drain: a failure is raised below, after this file }
  if not AdmitFile(AFilePath, Job) then
  begin
    RaiseWorkerFailure;
    Exit;
  end;
  if Job.IsInclude then
  begin
    { an include parsed in its hosts' contexts goes through on this thread, after the queue (drained
      above): exactly the one-thread path }
    try
      ExtractFile(Job, Parts);
    except
      on EStandDownTaken do
      begin
        BatchStandDownExit(FStore as TObject);
        raise;
      end;
    end;
    StoreFile(Job, Parts);
    RaiseWorkerFailure;
    Exit;
  end;
  P:= TPending.Create;
  P.Job   := Job;
  P.Weight:= Length(Job.Source) + 1;
  FPending.Enqueue(P);
  Inc(FPendingBytes, P.Weight);
  if not FPendingKeys.TryGetValue(LowerCase(AFilePath), N) then N:= 0;
  FPendingKeys.AddOrSetValue(LowerCase(AFilePath), N + 1);
  FTodo.PushItem(P);
  repeat until not StoreHead(False); { store every finished head file without waiting }
  while FPendingBytes > FQueueCapBytes do StoreHead(True);
  RaiseWorkerFailure; { 2.1 PARWALK2: AFilePath is queued; only the failed file is lost }
end;

procedure TIndexer.IndexFileBody(const AFilePath: string);
var
  Job  : TFileJob    ;
  Parts: TFileExtract;
begin
  if FWorkers > 1 then
  begin
    IndexFileQueued(AFilePath);
    Exit;
  end;  if not AdmitFile(AFilePath, Job) then Exit;
  var T: Int64:= ProfNow;
  try
    ExtractFile(Job, Parts);
  except
    on EStandDownTaken do
    begin
      { 1.69 L-CTRLPIPE: a maintenance stand-down inside this file's analysis -- NOT a failed file. No
        file transaction is open, so the file leaves no row; the stand-down's close commits the batch. }
      BatchStandDownExit(FStore as TObject);
      raise;
    end;
  end;
  Inc(GProfExtract, ProfNow - T);
  T:= ProfNow;
  StoreFile(Job, Parts);
  Inc(GProfStore, ProfNow - T);
end;

// v0.42: SQL files are scanned only when they match the MS*.SQL convention
// (the Micronite Firebird DDL scripts) -- per user, those are the only SQL
// files worth indexing. Every other .sql is skipped so the index isn't
// polluted by ad-hoc query scripts. Non-.sql files always pass this gate.
// v0.45: gate is conditional on FWalkFilter.SqlOnlyMS; when False all SQL pass.
function TIndexer.SqlFileAllowedFilter(const APath: string): Boolean;
var
  Name: string;
begin
  if not SameText(ExtractFileExt(APath), '.sql') then Exit(True);
  if not FWalkFilter.SqlOnlyMS then Exit(True);
  Name:= ExtractFileName(APath);
  Result:= StartsText('MS', Name);
end;

function TIndexer.ShouldPruneDir(const ADir: string): Boolean;
{ v0.42: directory-level pruning -- decided BEFORE we descend, so an excluded
  subtree is never enumerated. This is what makes a full C:\Projects scan
  practical: __history / BACKUP_ALL / .git / node_modules / .scanignore'd and
  already-indexed (--exclude-under) trees are skipped wholesale rather than
  walked and then filtered file-by-file (which took ~8.7h over C:\Projects).
  v0.45: after built-in checks, also prune dirs whose base name matches any
  GlobalExclude or SectionExclude glob from the walk filter.
  B-02 (1.31.7): the name/marker/glob part moved to DirPrunedByFilter so
  library-drift asks the same question the walker does. }
begin
  Result:= IsUnderExcludeRoot(IncludeTrailingPathDelimiter(ADir)) or DirPrunedByFilter(ADir, FWalkFilter);
end;

function DirPrunedByFilter(const ADir: string; const AFilter: TWalkFilter): Boolean;
const
  PRUNE_NAMES: array[0..5] of string = ( '__history', '__recovery', '.git', '.svn', '.hg', 'node_modules');
var
  Name: string;
  PN  : string;
begin
  Result:= True;
  Name:= LowerCase(ExtractFileName(ExcludeTrailingPathDelimiter(ADir)));
  for PN in PRUNE_NAMES do
    if Name = PN then Exit;
  if Name.Contains('backup') then Exit; { *BACKUP* folders }
  if TFile.Exists(TPath.Combine(ADir, '.scanignore')) then Exit; { marker file }
  { v0.45: glob-based directory exclusion (uses base name only, case-insensitive).
    Re-use Name (already lower-cased above); TGlob.MatchesAny is case-insensitive. }
  if TGlob.MatchesAny(Name, AFilter.GlobalExclude ) then Exit;
  if TGlob.MatchesAny(Name, AFilter.SectionExclude) then Exit;
  Result:= False;
end;

procedure TIndexer.WalkAndIndex(const ADir: string; ARecursive: Boolean);
{ v0.45: precedence order for filtering:
    1. Built-in dir prunes (ShouldPruneDir -- __history, .git, backup, etc.)
    2. GlobalExclude / SectionExclude globs on dir names (inside ShouldPruneDir)
    3. File-level glob excludes (GlobalExclude + SectionExclude on file base name)
    4. IncludeOnly allow-list on file base name
    5. .gitignore/.hgignore rules via FIgnoreStack (highest precedence)
  PushDir/PopDir symmetry: we ONLY push when we are about to descend
  (i.e. ShouldPruneDir returned False). Pruned dirs are never pushed. }
var
  Files    : TArray<string>;
  SubDirs  : TArray<string>;
  F        : string        ;
  D        : string        ;
  FileBase: string        ;
  DBaseName: string        ;
begin
  if ShouldPruneDir(ADir) then Exit;

  { v0.45: load ignore files for this directory before listing its contents. }
  if FIgnoreStack <> nil then FIgnoreStack.PushDir(ADir);
  try
    { Files directly in this directory whose extension a parser handles. }
    try
      Files:= TDirectory.GetFiles(ADir, '*', TSearchOption.soTopDirectoryOnly);
    except  // dl:ok bare-except@9708, try-except-swallowed@9708 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
      SetLength(Files, 0);
    end;
    for F in Files do
    begin
      if ParserFor(ExtractFileExt(F)) = nil then Continue;
      if not SqlFileAllowedFilter(F) then Continue;
      { E-PARITY-GRAPHIFY: a walk admits no Markdown -- only a project index
        does, for the .md beside its project file (ExpandProjectScope). A folder
        or library walk over a docs-heavy tree stays what it was. }
      if IsTextDocExt(ExtractFileExt(F)) then Continue; { 1.69 GDK-1: .ini / .json / .pdf likewise }
      FileBase:= ExtractFileName(F);
      { v0.45: GlobalExclude + SectionExclude on file base name. }
      if TGlob.MatchesAny(FileBase, FWalkFilter.GlobalExclude ) then Continue;
      if TGlob.MatchesAny(FileBase, FWalkFilter.SectionExclude) then Continue;
      { v0.45: IncludeOnly allow-list -- skip if non-empty and no match. }
      if (Length(FWalkFilter.IncludeOnly) > 0) and (not TGlob.MatchesAny(FileBase, FWalkFilter.IncludeOnly)) then Continue;
      { v0.45: ignore-file gate (highest precedence). }
      if (FIgnoreStack <> nil) and FIgnoreStack.IsIgnored(F, False) then Continue;
      if FPassedOver.Contains(LowerCase(F)) then Continue; { 2.20 }
      { 2.10 R6: C / C++ under the name .inc is no Delphi source; it was parsed into garbage and linted. }
      if IsCSourceInclude(F) then
      begin
        if not FCountOnly then Writeln(Format('  SKIP %s: C / C++ source, not Delphi', [F]));
        Continue;
      end;
      { Count-only pass: this file passed every admission rule above, so it is        exactly one unit of the denominator. Counting HERE rather than at the
        top of the loop is the whole point -- a file excluded by a glob or an
        ignore rule has already been skipped by a Continue and must not count. }
      if FCountOnly then
      begin
        Inc(FProgressTotal);
        if FCountCollect <> nil then FCountCollect.Add(F);
        Continue;
      end;
      try
        IndexFile(F);
      except
        on E: EIndexWorkerFailed do { 2.1 PARWALK2: an EARLIER file failed on a worker; F itself is queued }
          Writeln(Format('  SKIP %s: %s: %s', [E.FilePath, E.FailClass, E.FailText]));
        on E: Exception do Writeln(Format('  SKIP %s: %s: %s', [F, E.ClassName, E.Message]));
      end;
    end; // for

    if not ARecursive then Exit;

    try
      SubDirs:= TDirectory.GetDirectories(ADir, '*', TSearchOption.soTopDirectoryOnly);
    except  // dl:ok bare-except@1eab, try-except-swallowed@1eab -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
      SetLength(SubDirs, 0);
    end;
    for D in SubDirs do
    begin
      { v0.45: ignore-file gate for dirs (before descending). }
      DBaseName:= ExtractFileName(ExcludeTrailingPathDelimiter(D));
      if (FIgnoreStack <> nil) and FIgnoreStack.IsIgnored(DBaseName, True) then Continue;
      WalkAndIndex(D, True); { ShouldPruneDir gate is applied per subdir }
    end;
  finally
    if FIgnoreStack <> nil then FIgnoreStack.PopDir;
  end; // try
end; // procedure

function TIndexer.AdmittedFiles(const APath: string; ARecursive: Boolean): TArray<string>;
begin
  FCountCollect:= TList<string>.Create;
  FCountOnly   := True;
  try
    WalkAndIndex(APath, ARecursive);
    Result:= FCountCollect.ToArray;
  finally
    FCountOnly:= False;
    FreeAndNil(FCountCollect);
  end;
end;

procedure TIndexer.IndexFolder(const APath: string; ARecursive: Boolean);
begin
  { Pass 1 -- count only, to learn the denominator. }
  FProgressTotal:= 0;
  FProgressDone := 0;
  FCountOnly    := True;
  try
    WalkAndIndex(APath, ARecursive);
  finally
    FCountOnly:= False;   { in a finally: an exception mid-count must not leave
                            the indexer in a mode where it silently indexes
                            nothing on the next call }
  end;
  if FProgressTotal > 0 then
    Writeln(ErrOutput, Format('  walking %d file(s) under %s', [FProgressTotal, APath]));
  FProgressWatch:= TStopwatch.StartNew;
  { Pass 2 -- index for real. 152c RINC2: include reports with a parse error wait for the end. }
  var OuterWalk: Boolean:= not FDeferIncReports;
  FDeferIncReports:= True;
  var TWall: Int64:= ProfNow;
  try
    WalkAndIndex(APath, ARecursive);
    repeat { 2.1 PARWALK2: a worker failure met by the final drain is that file's SKIP, as on one thread }
      try
        Drain;
        Break;
      except
        on E: EIndexWorkerFailed do Writeln(Format('  SKIP %s: %s: %s', [E.FilePath, E.FailClass, E.FailText]));
      end;
    until False;
    Inc(GProfWalkWall, ProfNow - TWall); { 1.71 PARWALK: the deferred include reports need every file of the walk stored }
  finally
    if OuterWalk then
    begin
      FDeferIncReports:= False;
      FlushDeferredIncReports;
    end;
  end;
end;

{ 2.14: counts a file that is no unit and says so. }
procedure TIndexer.CountNonUnit(const AFilePath: string; AKind: TNonUnitKind);
begin
  if AKind = nukOtherPlatform then
  begin
    Inc(FLeftOut.OtherPlatform);
    Writeln('    OTHER PLATFORM: written for Delphi for .NET, no symbols stored');
    Exit;
  end;
  Inc(FSkippedNonUnit);
  Writeln('    NONUNIT: ' + NonUnitKindText(AKind) + ': not a compilation unit, no symbols stored');
  if AKind = nukIncFragment then Inc(FLeftOut.IncludeParts) else Inc(FLeftOut.Templates);
  if AKind = nukUnitWithoutInterface then NoteUnreadable(AFilePath, 'the text behind the unit name is not the word interface');
end;

{ 2.14: a unit that is there, but an index holds nothing of it. Without a word every question about it says "not found". }
procedure TIndexer.NoteUnreadable(const AFilePath, AReason: string);
begin
  FLeftOut.Unreadable:= FLeftOut.Unreadable + [AFilePath + '|' + AReason];
  Writeln('    WARNING: this unit was found, but nothing could be read from it: ' + AReason);
end;

{ 2.14: is an include with a syntax error of its own no source of its own? AText says why: units read it, at least one of them without
  an error, or no unit reads it. An include that only units with an error read keeps its error: it may be the cause.
  2.15: that a unit has no error proves nothing about code in the include, since the unit is parsed without that text. So the line says
  that it is not known. }
function TIndexer.IsIncludePart(const AFilePath: string; out AText: string): Boolean;
begin
  var Units  : Integer:= 0;
  var Failing: Integer:= 0;
  for var Host: TIncVariantRow in FStore.GetIncVariantHosts(AFilePath) do
  begin
    if SameText(ExtractFileExt(Host.HostPath), '.inc') then Continue;
    Inc(Units);
    if FErrorFiles.Contains(LowerCase(TPath.GetFullPath(Host.HostPath))) then Inc(Failing);
  end;
  AText := if Units = 0 then 'not used by any unit' else Format('part of %d unit(s)', [Units]);
  Result:= (Units = 0) or (Failing < Units);
end;

procedure TIndexer.ReportFileDiagnostics(const AFilePath: string; ASymbols, ARefs: Integer;
  const ADiags: TArray<string>);
begin
  { 152c RINC: a uses-list fragment include (every site stands in a uses clause) cannot
    parse on its own -- its parse error is not reported or counted, as lint-all does (INCR M4). }
  var Shown: TArray<string>:= ADiags;
  var Why: string:= '';
  var FirstError: string:= '';
  if SameText(ExtractFileExt(AFilePath), '.inc') and HasParseError(ADiags) and
     (FStore.IncludeIsUsesFragment(TPath.GetFullPath(AFilePath)) or IsIncludePart(TPath.GetFullPath(AFilePath), Why)) then
  begin
    Shown:= nil;
    for var FragDiag in ADiags do
      if not FragDiag.Contains(': parse error [') then Shown:= Shown + [FragDiag]
      else if FirstError = '' then FirstError:= FragDiag;
    Inc(FLeftOut.IncludeParts);
  end;
  ReportProgress(AFilePath, ASymbols, ARefs, Length(Shown));
  if Why <> '' then Writeln('    INCLUDE: ' + Why + '; not counted as a parse error, whether it is one is not known. Read alone it gives: ' + FirstError);
  for var Diag in Shown do Writeln('    DIAG: ' + Diag);
  if not HasParseError(Shown) then Exit;
  Inc(FParseErrorFiles);
  if FLibraryFiles then Inc(FLeftOut.InLibrary);
  FErrorFiles.Add(LowerCase(TPath.GetFullPath(AFilePath)));
end;

procedure TIndexer.FlushDeferredIncReports;
begin
  for var Held in FDeferredIncs do
    ReportFileDiagnostics(Held.Path, Held.Symbols, Held.Refs, Held.Diags);
  FDeferredIncs:= nil;
end;
{ Prints the per-phase breakdown collected above. Opt-in via DRAGLINT_PROFILE so
  a normal run is byte-identical on stdout; the report goes to stderr. }
procedure WriteIndexProfile;
var
  Freq: Double;
  procedure Line(const AName: string; ATicks: Int64);
  begin
    Writeln(ErrOutput, Format('  %-14s %8.2f s', [AName, ATicks / Freq]));
  end;
begin
  if GetEnvironmentVariable('DRAGLINT_PROFILE') = '' then Exit;
  Freq:= TStopwatch.Frequency;
  if GProfSkippedFiles > 0 then
    Writeln(ErrOutput, Format('INDEX WALK: %d file(s) left as they were in %.2f s; parsed file(s), whole: %.2f s',
                              [GProfSkippedFiles, GProfWholeSkipped / Freq, GProfWholeParsed / Freq]));
  if GProfFiles = 0 then Exit;
  { 2.1 PARWALK2: the host names its own manager (the CLI: "process heap"); else IsMemoryManagerSet tells
    whether some other unit replaced the RTL one (EurekaLog, FastMM) }
  Writeln(ErrOutput, Format('INDEX WORKERS: %d, memory manager: %s',
    [GProfWorkers, if GIndexMemoryManagerName <> '' then GIndexMemoryManagerName
                   else if IsMemoryManagerSet then 'replaced' else 'rtl']));
  Writeln(ErrOutput, Format('INDEX PROFILE (%d files)', [GProfFiles]));
  Line('read/pre'  , GProfPre     );
  Line('parse'     , GProfParse   );
  Line('open-tx'   , GProfOpenTx  );
  Line('doc-scan'  , GProfDocScan );
  Line('symbols'   , GProfSymbols );
  Line('refs'      , GProfRefs    );
  Line('uses/di'   , GProfUses    );
  Line('literals'  , GProfLiterals);
  Line('facts'     , GProfFacts   );
  Line('commit'    , GProfCommit  );
  Line('TOTAL'     , GProfPre + GProfOpenTx + GProfParse + GProfDocScan + GProfSymbols + GProfRefs +
                     GProfUses + GProfLiterals + GProfFacts + GProfCommit);
  Line('facts-put' , GProfFactsPut); { 1.63 F4: inside 'facts' above }
  Line('extract'   , GProfExtract ); { 1.71: the same time again, split by half }
  Line('store'     , GProfStore   );
  Line('walk-wall' , GProfWalkWall);
  Line('flows-put' , GProfFlowsPut); { these three: inside 'store' and 'facts' }
  Line('ext-put'   , GProfExtPut  );
  Line('complete'  , GProfComplete);
end;

initialization

finalization
  WriteIndexProfile;

end.
