/// <summary>Purity v2: the `purity` resolve stage. Computes one effect summary
/// per routine with a body from rows the index already holds plus the source
/// text it points at, runs the greatest-fixpoint worklist over call_edges, and
/// writes symbol_facts.effect_free / effect_summary / effect_witness.</summary>
/// <remarks>Resolve surface (tests\resolver-surface.txt): changing anything
/// here changes what is WRITTEN and bills DRAGLINT_RESOLVER_VERSION, never the
/// extractor. Whole-DB, except after call-target passes that all ran SCOPED on
/// the same store instance (1.52.1 INCR18 step 4): then only the routines those
/// passes can have moved, and their transitive callers, are re-derived, and
/// every other stored verdict is a constant of the fixpoint (DetermineScope).
/// DRAGLINT_NO_SCOPED_PURITY=1 forces the whole pass. A witness is canonical:
/// re-derived per strongly connected component after the fixpoint, so it is the
/// same text whole or scoped (CanonicalWitnesses).
/// Source is read at most once per file. Prints `resolve: purity -- ...` on
/// stdout (and `resolve: purity scope -- ...` when a scope was offered), the
/// per-phase split on stderr under DRAGLINT_PROFILE.
/// The lattice, the axiom and built-in tables, the argument lexer, the body
/// scanner and the callee -> caller translation live in
/// DRagLint.Analysis.Purity; this unit only drives them against the store.</remarks>
unit DRagLint.Analysis.PurityStage;  // dl:ok unit-too-large@becf -- measured 2361 lines (limit 2000); a unit split changes the uses graph, outside the mechanical SLZ batch -- SLZ-S10 2026-11-22

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DRagLint.Core.Interfaces;

type
  /// <summary>What one run counted -- printed on the `resolve: purity` line and
  /// returned for tests.</summary>
  /// <remarks>
  /// <c>Rounds</c> is the number of worklist PASSES: the visits the
  /// fixpoint made divided by the routine count, rounded up. <c>TopUnbound</c>
  /// holds the ten commonest unbound callee names as <c>'name (count)'</c>,
  /// lowercased, commonest first.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.Execute (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityStage.Run (DRagLint.Analysis.PurityStage.pas) ?</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPurityStats = record
    Routines       : Integer;
    EffectFree     : Integer;
    UnboundCalls   : Integer;   // non-axiom, non-built-in call refs with no call_edges row
    UnlexableCalls : Integer;   // spec 3.4: argument list could not be lexed with confidence
    StaleFiles     : Integer;   // on-disk mtime <> files.mtime_unix
    GatedIncomplete: Integer;   // spec 7.3 gate fired
    Rounds         : Integer;   // worklist passes until stable
    TopUnbound     : TArray<string>;   // 'name (count)', ten commonest
  end;

  /// <summary>The stage. Stateless from the caller's side: Run builds what it
  /// needs, writes, and frees.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.PurityStage.TPurityRun.CallRef (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.InputsStamp (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.Report (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.RunPurityStage (DRagLint.CLI.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage, DRagLint.CLI</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPurityStage = class
  public
    /// <summary>Runs the purity pass -- scoped to what the scoped call-target
    /// passes on AStore can have moved (ISymbolStore.LastCallsScope), else
    /// whole-DB -- and persists the verdicts.</summary>
    /// <param name="AStore">An open, migrated, writable store. PutEffectFacts
    /// opens its own transaction, so no file transaction may be open.</param>
    /// <returns>Counts for the summary line.</returns>
    /// <exception cref="EInvalidOperation">Propagated from PutEffectFacts when
    /// the store has no effect_* columns (a read-only open).</exception>
    /// <remarks>
    /// Every routine that owns a symbol_facts row
    /// receives a verdict; a routine in a file whose on-disk mtime no longer
    /// matches files.mtime_unix is `?` with the witness
    /// <c>source changed since indexing</c> (plan ruling 7); a routine in a file
    /// that holds no read/write/member-access ref at all (a shallow parse:
    /// library mode or --shallow) is `?` with the witness
    /// <c>no usage facts (shallow parse)</c> unless an earlier witness already
    /// names a concrete effect (146 g1). Complexity: one
    /// pass over the refs of every file plus the fixpoint, which visits each
    /// routine once per change of a callee it depends on.
    /// A scoped run re-derives the routines of the rewritten files, the
    /// routines around a ref whose binding moved, the methods of a class whose
    /// own or inherited members can have moved, routines with no verdict, and
    /// every transitive caller of those; it writes only their rows. It is taken
    /// only when schema_meta <c>purity_inputs</c> equals this run's stamp of the
    /// inputs no scope describes (the procedural type names, the library
    /// effects store); the stamp is written after every run. A file outside the
    /// scope is not stamped against the disk.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.CLI.RunPurityStage (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Analysis.PurityStage.TPurityRun.Create, DRagLint.Analysis.PurityStage.TPurityRun.Execute</para>
    /// <para>Returns: R.Execute</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Analysis.PurityStage.TPurityRun.Create"/>
    /// <seealso cref="DRagLint.Analysis.PurityStage.TPurityRun.Execute"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Run(const AStore: ISymbolStore): TPurityStats; static;
    /// <summary>E-BIND-LIB-EFFECTS: the library store whose summaries library-bound calls take.
    /// nil means a library-bound call is an unbound `?`. Set, a call whose stored external_target
    /// names a non-virtual library routine takes that routine's stored summary, `h` excluded
    /// (a library routine freeing its own temporaries is not an effect on the caller).</summary>
    /// <remarks>A library summary from a shallow-parsed file also keeps `?`, unless
    /// LibraryEffectsTrustFree: a shallow file has no read refs, so its effect_free = 1 proves
    /// nothing and a project routine never becomes effect-free through such a callee. 2.3.1
    /// RTLFACTS23: when every overload of the target sits in a library file that carries usage facts
    /// (a read or member-access ref: an `index --deep` library), the stored verdict is taken as it
    /// is -- effect-free stays effect-free, its own `?` stays `?`, no `?` is added. A virtual or
    /// interface member stays `?` (the override is not the body we see). The CLI sets it before
    /// each Run (by default from the DB's external_stores) and clears it after; read-only use of
    /// the store, same thread. Measured on four project DBs: no rule count changed
    /// (DLTester DLT.T4cs5.V151LibfxLibEffects holds the behaviour).</remarks>
    class var LibraryEffects: ISymbolStore;
    /// <summary>Takes a library verdict at face value, effect_free = 1 included. Measurement
    /// only: it is unsound on a shallow library (TDataSet.Open reads effect-free).</summary>
    class var LibraryEffectsTrustFree: Boolean;
    /// <summary>INCR18 step 4: identifies LibraryEffects for the scoped run's input stamp --
    /// the caller's choice of text (the CLI: DRagLint.Core.FileTime.LibraryDbStamp -- path, size and write time of the
    /// library file, size and header identity of its -wal). '' when no library is attached. A different text between two runs sends the
    /// later one to the whole database.</summary>
    class var LibraryEffectsStamp: string;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.Model,
  DRagLint.Analysis.Purity,
  DRagLint.Analysis.PointerReach,
  DRagLint.Analysis.MemoLookup,
  DRagLint.Analysis.BuilderText,
  System.Diagnostics,
  System.Generics.Defaults,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  System.Hash,
  DRagLint.Core.ControlChannel, { BeatStep / BeatProgress: the stage's progress }
  DRagLint.Core.FileTime,
  DRagLint.Core.TextBlocks,
  DRagLint.Index.LibraryOracle; { EXTERNAL_KIND_PARENLESS_CALL (1.51.1 B04) }

const
  KIND_TEXT_TYPE      = 'type';
  KIND_TEXT_PROPERTY  = 'property';
  /// <summary>PURITYRAISE25: the unit whose runtime / resource-cache helpers GlobalDropped knows by name.</summary>
  SYSTEM_UNIT         = 'System';
  /// <summary>2.9 W56: the string builder whose members the stage knows by name.</summary>
  BUILDER_CLASS       = 'System.SysUtils.TStringBuilder.';
  /// <summary>How many unbound callee names the summary line lists.</summary>
  TOP_UNBOUND_COUNT = 10;
  PERCENT_SCALE     = 100;
  /// <summary>Budget for the cached source lines, in CHARACTERS (so ~64 MB of
  /// UTF-16). The scan reads each file once and the lazy lex re-reads a file
  /// that has since been evicted; the budget bounds a structure that otherwise
  /// grows with the corpus's total SOURCE SIZE -- measured at ~800 MB of a
  /// 2.9 GB peak on the 7,001-file Win64 library index.</summary>
  BYTES_PER_MB            = 1024 * 1024;
  PURITY_LINE_CACHE_CHARS = 32 * BYTES_PER_MB;

  KIND_TEXT_PARAM     = 'param';
  KIND_TEXT_LOCAL_VAR = 'local_var';
  REF_KIND_READ       = 'read';
  REF_KIND_WRITE      = 'write';
  REF_KIND_MEMBER     = 'member-access';
  MEMBER_MODE_WRITE   = 'write';
  MEMBER_MODE_READ    = 'read';
  ANCESTOR_INTERFACE  = 'interface';
  NAME_RESULT         = 'result';
  NAME_SELF           = 'Self';
  NAME_ADDR           = 'Addr';
  WORD_INHERITED      = 'inherited';
  TOP_NONE            = 'none';
  { INCR18 step 4: set to anything, the stage re-derives every routine even after scoped
    call-target passes -- the A/B switch the scoped-equals-whole test runs on. }
  ENV_NO_SCOPED_PURITY = 'DRAGLINT_NO_SCOPED_PURITY';
  { TEST SEAM (INCR18 step 4): = 1, a scoped run re-derives its seeds only and does NOT close
    them over their callers -- a deliberately WRONG scope, the positive control of
    tests\autotest\run_v1521_INCR18.ps1 (a caller keeps a stale verdict). Never a shipping value. }
  ENV_TEST_SEEDS_ONLY  = 'DRAGLINT_TEST_PURITY_SEEDS_ONLY';
  { schema_meta key: the stamp of the inputs no call-target scope describes (InputsStamp). }
  META_PURITY_INPUTS   = 'purity_inputs';
  { schema_meta key, 2.8: the verdicts of the routines that are called without a ref (ImplicitStamp). }
  META_PURITY_IMPLICIT = 'purity_implicit';
  { CollectContextSymbols: above this many enclosing-routine parents, read both kinds whole
    instead of one child query per parent. }
  CONTEXT_PARENTS_BULK = 2000;
  { DetermineScope: past this many per-routine caller lookups, read the whole reverse call
    graph once instead. }
  CALLERS_BULK_AFTER   = 1000;

  WITNESS_STALE           = 'source changed since indexing';
  WITNESS_SHARED_LINE     = 'shares a source line with another routine';
  WITNESS_WITH            = 'with statement';
  WITNESS_GATED           = 'local table incomplete (var declarations without local_var rows)';
  WITNESS_INHERITED_OUT   = 'inherited (ancestor method outside this DB)';
  WITNESS_MUTATES_CAPPED  = 'mutates more parameters than recorded';
  WITNESS_NO_FACTS        = 'no facts for callee';
  WITNESS_VIRTUAL         = 'virtual/interface dispatch';
  WITNESS_NOT_ROUTINE     = 'target is not a routine';
  /// <summary>146 g1: the file holds no read/write/member-access refs at all,
  /// the mark of a shallow (library-mode / --shallow) parse. Its bodies were
  /// never recorded, so no routine in it can be proven effect-free.</summary>
  WITNESS_SHALLOW         = 'no usage facts (shallow parse)';
  /// <summary>EFFFREE26: the `?` witness of a routine with an inline assembler block; nothing in it is read.</summary>
  WITNESS_ASM             = 'inline assembler (not analysed)';
  WITNESS_EXPRESSION_CALL = 'calls what an expression yields (target not followed)';
  /// <summary>2.8: a raise is no write, but a call that may raise is not the same as no call.</summary>
  WITNESS_RAISES          = 'raises an exception';
  WITNESS_MAYBE_CACHE     = ' (possibly a cache)';
  WITNESS_OUTER_FRAME     = ' (a variable of an enclosing routine)';
  CONFIDENCE_AMBIGUOUS    = 'ambiguous';
  { The names a `class operator` can have. }
  CLASS_OPERATORS: array[0..33] of string = ('Implicit', 'Explicit', 'Negative', 'Positive', 'Inc', 'Dec', 'LogicalNot', 'Trunc',
    'Round', 'In', 'Equal', 'NotEqual', 'GreaterThan', 'GreaterThanOrEqual', 'LessThan', 'LessThanOrEqual', 'Add', 'Subtract',
    'Multiply', 'Divide', 'IntDivide', 'Modulus', 'LeftShift', 'RightShift', 'LogicalAnd', 'LogicalOr', 'LogicalXor',
    'BitwiseAnd', 'BitwiseOr', 'BitwiseXor', 'Initialize', 'Finalize', 'Assign', 'OnesComplement');
  /// <summary>PURITYG24B: the `?` witness of a routine whose only external surface is a read of the file system.</summary>
  WITNESS_FILE_READ       = 'reads file system';
  /// <summary>PURITYG24B: the stored touches value of a body that reaches the file system and nothing else.</summary>
  CTouchFileOnly          = 'file system|';

  ROUTINE_KINDS = [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
  CAST_KINDS    = [skClass, skInterface, skRecord, skEnum, skTypeAlias];
  CLASS_KINDS   = [skClass, skRecord, skInterface, skForm];
  FIELD_KINDS   = [skField, skComponent];
  { EFFFREE26: the kinds a declared type name can be stored as }
  TYPE_KINDS    = CAST_KINDS + [skForm];

type
  /// <summary>One library routine as E-BIND-LIB-EFFECTS sees it: its joined verdict.</summary>
  TLibCallee = record
    Usable   : Boolean;
    IsMember : Boolean;
    IsCtor   : Boolean;
    IsDeep   : Boolean;  { every overload stands in a deep-parsed file: a '?' of it is a finding, not a gap }
    OwnerName: string;
    Sum      : TEffectSummary;
  end;

  /// <summary>One call site of a caller that the fixpoint folds in: a bound
  /// routine (TargetId) or a built-in (IsBuiltin). Arguments are lexed LAZILY,
  /// the first time the callee's summary carries a p&lt;k&gt; (P7), and cached.</summary>
  TCalleeUse = record
    TargetId : Int64;
    IsBuiltin: Boolean;
    Builtin  : TEffectSummary;
    Name     : string;
    Receiver : TArgInfo;
    FileId   : Int64;
    Line     : Integer;    // 0 = nothing to lex (bare inherited; args already known)
    ColAfter : Integer;
    ArgsLexed: Boolean;
    ArgsKnown: Boolean;
    Args     : TArray<TArgInfo>;
    { PURITYRAISE25: the callee's 'g' does not reach this caller (GlobalDropped): a raise-path call
      or a System runtime / resource-cache helper. Its h, s, p<k> and '?' still do. }
    DropGlobal: Boolean;
    { 2.10: a class operator or the accessor behind `X[I]`: no ref names the callee, so no scope follows this use. }
    IsImplicit: Boolean;
    { PURITYLAZY25: the lazily created own fields (LazyBackingRegion) whose creation block holds this call; an
      argument naming one passes the new object being filled, which reaches nothing of the caller's. }
    LazyArgs: TArray<string>;
    { EFFFREE26: a compiler intrinsic (Inc, SetLength, New ...): an argument that is a bare name is the variable
      itself, never what it points to. }
    IsIntrinsic: Boolean;
    { 2.9 RESOLVE29: the call stores an answer in the routine's own dictionary of answers (IsMemoLookup): its own-field
      write is "possibly a cache", not proven and no effect to name. }
    IsMemoFill: Boolean;
    { 2.9 W56: the callee puts the default words into the empty lists TrueBoolStrs and FalseBoolStrs: its global write is
      "possibly a cache", neither effect-free (the lists are public) nor an effect to name. }
    IsWordFill: Boolean;
  end;
  { EFFFREE26: what a declared type holds. tyReference: a pointer, a dynamic array, a class or an interface; a
    copy of it reaches the same memory. }
  TTypeClass = (tyReference, tyText, tyScalar, tyValue);

  { 2.8: the routines behind `X[I]` for a declared type of X. IsKnown = False: the type may have a default array property
    this index does not hold. An accessor id 0 = none, or a field. }
  TDefaultProp = record
    IsKnown : Boolean;
    GetterId: Int64;
    SetterId: Int64;
  end;

  /// <summary>The caller-side names one routine classifies against. The sets
  /// are owned by TPurityRun (FOwnedSets / FOwnedMaps), never by this record.</summary>
  TRoutineCtx = record
    Locals    : TNameSet;         // own + enclosing routines' locals (classification)
    OwnLocals : TNameSet;         // own rows only (the spec 7.3 gate)
    Params    : TParamMap;
    ParamNames: TArray<string>;   // by ordinal, as declared
    Fields    : TNameSet;         // own class + ancestors; the empty set for a free routine
    Props     : TNameSet;         // own class + ancestors
    Escaping  : TNameSet;         // nil until the first escaping local
    Nested    : Boolean;          // 2.8: declared inside another routine
    ClassId   : Int64;
  end;
  TPurityRun = class  // dl:ok god-class@13c7, high-response@13c7 -- REVIEWED 2026-09-22: the fields ARE the loaded index tables (routines, facts, edges, members, params, locals, fields, stamps, the bounded line cache) and the methods are the five phases of ONE pass over them: load, contexts, scan, fixpoint, write. Splitting them would give the fixpoint a second owner of the same tables for no behavioural gain, and the model (lattice, lexer, body scanner) already lives in DRagLint.Analysis.Purity.
  private
    FStore       : ISymbolStore;
    FRoutines    : TArray<TSymbol>;
    FIndexOf     : TDictionary<Int64, Integer>;
    FChildrenOf  : TDictionary<Int64, TList<Integer>>;   // routine id -> nested routine indexes
    FFacts       : TDictionary<Int64, TSymbolFacts>;
    FEdges       : TDictionary<Int64, TCallEdge>;
    FMembers     : TDictionary<Int64, TCallEdge>;
    FParamsOf    : TDictionary<Int64, TParamMap>;
    FParamNames  : TDictionary<Int64, TArray<string>>;
    FLocalsOf    : TDictionary<Int64, TNameSet>;
    FFieldsOf    : TDictionary<Int64, TNameSet>;
    FOwnFieldsOf : TDictionary<Int64, TNameSet>;
    FPropsOf     : TDictionary<Int64, TNameSet>;
    FAncestorsOf : TDictionary<Int64, TArray<TTypeAncestor>>;
    FKidFields   : TDictionary<Int64, TArray<string>>;   // ClassMemberNames: own field names per class
    FKidProps    : TDictionary<Int64, TArray<string>>;   // ClassMemberNames: own property names per class
    FStamps      : TDictionary<string, Int64>;
    { The line cache is BOUNDED (PURITY_LINE_CACHE_CHARS). Holding every file's
      lines for the whole run cost ~800 MB of the 2.9 GB peak measured on the
      7,001-file Win64 library index (295 MB of source, one Delphi string per
      line); the stage reads each file once during the scan and needs it again
      only for the lazy argument lex, which re-reads on a miss. }
    FLines       : TDictionary<Int64, TArray<string>>;
    FLineOrder   : TQueue<Int64>;
    FLineChars   : Int64;
    FLineReReads : Integer;
    FSymCache    : TDictionary<Int64, TSymbol>;
    FOwnedSets   : TObjectList<TNameSet>;
    FOwnedMaps   : TObjectList<TParamMap>;
    FEmptySet    : TNameSet;
    FEmptyMap    : TParamMap;
    FCtx         : TArray<TRoutineCtx>;
    FLocal       : TArray<TEffectSummary>;
    FSummary     : TArray<TEffectSummary>;
    FUses        : TArray<TArray<TCalleeUse>>;
    FUnbound     : TDictionary<string, Integer>;
    FLibCallees  : TDictionary<string, TLibCallee>;
    FLibBound    : Integer;
    FLibRoutine  : Int64;
    FLibTargets  : TDictionary<Int64, string>;
    FLibDeep     : TDictionary<Int64, Boolean>; // library file id -> it carries usage facts (LibFileIsDeep)
    FProcTypes   : TNameSet;   // lower-case names of plain procedural types, not reference-to
    FRefOwner    : TDictionary<Int64, Int64>;     // PURITYG24: target id -> the one enclosing routine of every ref to it in the file being scanned, -1 = several / none
    FMemoIds     : TDictionary<Int64, Boolean>;   // PURITYG24: the routine being scanned: its private memo-cache variables (CollectMemoStatics)
    FRaisesHere  : Boolean;                       // PURITYRAISE25: the routine being scanned always ends in a raise (BodyEndsInRaise)
    { EFFFREE26: pointer writes. The first three hold the file being scanned and are emptied after it. }
    FBodies      : TObjectDictionary<Int64, TPointerBody>;   // routine id -> its tokens and assignments
    FFileTypes   : TDictionary<string, string>;              // NameKey(routine, param or local) -> declared type
    FFileRefs    : TObjectDictionary<Int64, TList<TReference>>;   // ScanFiles.ByRoutine; not owned
    FReach       : TDictionary<string, TReach>;              // NameKey(routine, local) -> the foreign memory it can point into
    FAddressed   : TDictionary<string, Boolean>;             // NameKey(routine, name) of its own storage passed as `@Name`
    FCopiedRefs  : TDictionary<string, Boolean>;             // NameKey(routine, param) of a by-value pointer / array / object parameter
    FOverlaid    : TDictionary<string, string>;              // NameKey(routine, local) -> the name it is declared `absolute` on
    FTypeClasses : TDictionary<string, TTypeClass>;          // lowercased type name -> TypeClassOf
    FCastNames   : TDictionary<string, Boolean>;             // lowercased name -> IsCastName
    FLibOperators: TDictionary<string, TEffectSummary>;      // 2.9: lowercased library record type name -> the joined effects of its class operators
    FOperatorsOf : TDictionary<string, TArray<Int64>>;       // 2.8: lowercased record type name -> its class operators (OperatorsOf)
    FDefaultProps: TDictionary<string, TDefaultProp>;        // 2.8: lowercased type name -> its default array property (DefaultPropOf)
    FOwnBuilders : TDictionary<string, Boolean>;   // 2.9 W56: the routine being scanned: local (lower) -> it holds a string builder made here
    FRefsAt      : TDictionary<Int64, TArray<Integer>>;   // 2.9 W56: the routine being scanned: PlaceKey -> its refs there; empty = not read yet
    FAppends     : (apUnknown, apLibrary, apOther);       // 2.9 W56: the routine being scanned: whose Append, AppendLine and AppendFormat it calls
    FMemoLookups : TDictionary<string, Boolean>;   // 2.9: the routine being scanned: own field (lower) -> it is the dictionary of its answers
    FLazyRegions : TDictionary<string, TPair<Integer, Integer>>;   // PURITYLAZY25: the routine being scanned: lazily created own field (lower) -> its creation block's first / last line
    { INCR18 step 4: the routines this run re-derives. Every routine when the run is not
      scoped; otherwise the closure DetermineScope computes, and every other routine keeps its
      stored verdict as a constant of the fixpoint. }
    FScoped      : Boolean;
    FScopeNote   : string;                     // why a scope that was offered was not taken; '' otherwise
    FInScope     : TArray<Boolean>;
    FSharedLines : TDictionary<Integer, Boolean>; { of the file under scan }
    FScopeCount  : Integer;
    FScopeFiles  : Integer;
    FClassOf     : TArray<Int64>;              // ClassIdOf, per routine index
    FComp        : TArray<Integer>;            // CanonicalWitnesses: component per routine
    FContrib     : TArray<TArray<Boolean>>;    // CanonicalWitnesses: the use adds anything
    FRank        : TArray<Integer>;            // CanonicalWitnesses: distance to a source
    FInputsNow   : string;                     // InputsStamp of this run
    FImplicitNow : string;                     // ImplicitStamp of this run
    FForcedWhole : string;                     // 2.8: why this run may not take a scope; '' = it may
    FStats       : TPurityStats;
    FVisits      : Integer;
    FLexTicks    : Int64;
    FTkFile, FTkRefs, FTkBody, FTkEsc, FTkRefLoop, FTkSym, FSymMiss, FSymLookups, FTkPreload, FPreloadRows: Int64;   { scan sub-phases, DRAGLINT_PROFILE only }
    function  NewSet: TNameSet;
    function  NewMap: TParamMap;
    function  SymbolById(AId: Int64): TSymbol;
    function  ClassIdOf(const ASym: TSymbol): Int64;
    function  AncestorsOf(AClassId: Int64): TArray<TTypeAncestor>;
    function  IsInstanceVar(const AMember: TSymbol): Boolean;  // dl:ok query-name-with-effect@fd46 -- REVIEWED 2026-12-23 PURITYRAISE25: the effect is LinesOf filling the bounded line cache (a memo); the answer does not depend on it
    procedure ClassMemberNames(AClassId: Int64; out AFields, AProps: TArray<string>);
    function  FieldsOfClass(AClassId: Int64): TNameSet;
    function  PropsOfClass(AClassId: Int64): TNameSet;
    function  DeclaringAncestorOfField(AClassId: Int64; const AName: string): string;
    function  ReadFileLines(AFileId: Int64; out ALines: TArray<string>): Boolean;
    procedure CacheLines(AFileId: Int64; const ALines: TArray<string>);
    function  LinesOf(AFileId: Int64; out ALines: TArray<string>): Boolean;
    function  IsBound(const ARef: TReference): Boolean;
    function  IsProcTypedTarget(ATargetId: Int64): Boolean;
    class function  IsImplicitProcCall(const ALines: TArray<string>; const ARef: TReference): Boolean; static;
    procedure MarkOuter(AIndex: Integer; var AInfo: TArgInfo);
    class function CallsIntrinsic(AClassId: Int64; const ARef: TReference; const ALines: TArray<string>): Boolean;
    function  IsInheritedLibraryCall(AIndex: Integer; const ARef: TReference): Boolean;
    function  OperatorsOf(const AType: string): TArray<Int64>;
    function  LibOperatorsOf(const AType: string): TEffectSummary;
    function  ElementIsFunction(const AType: string): Boolean;
    procedure AddOperatorUses(AIndex: Integer; ARefs: TList<TReference>; const ALines: TArray<string>;
      var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
    function  DeclaredTypeOf(const ARef: TReference): string;
    function  AccessorOf(AClassId: Int64; const AProp: TSymbol; const AWord: string): Int64;
    function  DefaultPropOf(const AType: string; ADepth: Integer = 0): TDefaultProp;
    function  IsNameInScope(AIndex: Integer; const AKey: string): Boolean;
    function  MayBeUnknownCall(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>): Boolean;
    procedure SubscriptRef(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>;
      var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
    procedure EdgeCall(AIndex: Integer; const ARef: TReference; const AEdge: TCallEdge; const ALines: TArray<string>;
      var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
    function  Classify(AIndex: Integer; const AText: string): TArgInfo;
    function  ClassifyName(AIndex: Integer; const AText: string): TArgInfo;
    function  ClassifyVariable(AIndex: Integer; const AText: string): TArgInfo;
    function  NamedTypeClass(const AName: string; ADepth: Integer): TTypeClass;
    function  TypeClassOf(const AType: string; ADepth: Integer = 0): TTypeClass;
    function  IsCastName(const AKey: string): Boolean;
    function  ParamInfo(const ARoutine: TSymbol; const AKey: string; AOrdinal: Integer): TNameInfo;
    function  LocalInfo(const ARoutine: TSymbol; const AKey: string; out AInfo: TNameInfo): Boolean;
    function  NameInfo(const ARoutine: TSymbol; const AKey: string): TNameInfo;
    function  BodyOf(const ARoutine: TSymbol; const ALines: TArray<string>): TPointerBody;
    procedure SeedOuterLocals(const ARoutine: TSymbol; const ALines: TArray<string>; ABody: TPointerBody);
    procedure SeedVarArguments(const ARoutine: TSymbol; ARoutineId: Int64; ABody: TPointerBody);
    function  CalleeSignatures(ARoutineId: Int64; const ARef: TReference): TArray<string>;
    function  IsPlainAtom(AIndex: Integer; const AAtom: TArgAtom; const ALines: TArray<string>): Boolean;
    function  IsAppendChain(AIndex: Integer; const AReceiver: string): Boolean;
    function  IsOwnBuilderUse(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>): Boolean;
    function  AppendsPlainText(AIndex: Integer; const ATarget: string; const ARef: TReference; const ALines: TArray<string>): Boolean;
    procedure CollectReach(AIndex: Integer; const ALines: TArray<string>);
    procedure AddPointerWrites(AIndex: Integer; const ALines: TArray<string>; var ASum: TEffectSummary; var AChanged: Boolean);
    function  LibTargetOf(ARoutineId: Int64; const ARef: TReference): string;
    function  SelfReceiver: TArgInfo;
    function  ReceiverOf(AIndex: Integer; const AText: string; const ATarget: TSymbol; AIsInherited: Boolean): TArgInfo;
    class function  PrecededByInherited(const ALines: TArray<string>; const ARef: TReference): Boolean; static;
    class function  EnclosingCall(const ALine: string; ACol: Integer; ACalls: TList<TReference>; ALineNo: Integer): Integer; static;
    procedure MarkEscaping(AIndex: Integer; const AName: string);
    procedure Load;
    function  InputsStamp: string;
    function  ImplicitStamp: string;
    procedure DetermineScope;
    function  StoredSummary(AIndex: Integer): TEffectSummary;
    procedure ApplyUse(AIndex, AUse: Integer; var ASum: TEffectSummary; var AChanged: Boolean);
    function  InScopeTarget(AIndex, AUse: Integer; out ATarget: Integer): Boolean;
    function  SameComp(AIndex, AUse: Integer): Boolean;
    procedure ComputeComponents;
    procedure ComputeSourceRanks;
    function  CanonicalSummaryOf(AIndex: Integer): TEffectSummary;
    procedure CanonicalWitnesses;
    procedure LoadBindings;
    procedure CollectContextSymbols(out AParams, ALocals: TArray<TSymbol>);
    procedure BuildContexts;
    procedure ScanFiles;
    procedure ScanRoutine(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>; AShallow: Boolean);
    function  ScanBody(AIndex: Integer; const ALines: TArray<string>): TBodyScan;
    procedure ApplyFacts(AIndex: Integer; const ALines: TArray<string>; const AFacts: TSymbolFacts;
      var ASum: TEffectSummary; var AChanged: Boolean);
    procedure AddInheritedUse(AIndex: Integer; var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
    procedure CollectEscapes(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
    function  IsResultByName(AIndex: Integer; const AKey: string): Boolean;
    function  IsEnclosingFrameParam(AIndex: Integer; const AKey: string): Boolean;  // dl:ok query-name-with-effect@495a -- REVIEWED 2026-12-23 PURITYNESTED25: the effect is SymbolById filling the symbol cache (a memo); the answer does not depend on it
    procedure CollectMemoStatics(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
    procedure CollectSentinelGlobals(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
    function  IsOwnImplGlobal(AIndex: Integer; const ARef: TReference): Boolean;  // dl:ok query-name-with-effect@5e36 -- REVIEWED 2026-12-23 PURITYMEMO25: its only effect is SymbolById's lookup cache and profiling counters, which every classifier in this class shares
    procedure OverlaidWrite(AIndex: Integer; const AName, ATarget: string; var ASum: TEffectSummary; var AChanged: Boolean);
    procedure NonLocalWrite(AIndex: Integer; const ARef: TReference; var ASum: TEffectSummary; var AChanged: Boolean);
    function  KeepEagerFields(AIndex: Integer; const ALines: TArray<string>; const ANames: TArray<string>): TArray<string>;
    function  InLazyRegion(const AText: string; ALine: Integer): Boolean;
    function  LazyMemberWrite(const ARef: TReference): Boolean;
    function  IsMemoField(AIndex: Integer; const AField: string; const ALines: TArray<string>): Boolean;
    function  IsMemoFillCall(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>): Boolean;
    procedure LocaliseLazyUses(AUses: TList<TCalleeUse>);
    procedure AddSelfLazyFields(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
    procedure AddVarFieldWrites(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>;
      var ASum: TEffectSummary; var AChanged: Boolean);
    function  GlobalDropped(const ARef: TReference; const ALines: TArray<string>; AIsCtor, AInSystem: Boolean;
                const ABareName: string): Boolean;
    procedure BoundCall(AIndex: Integer; const ARef: TReference; ATargetId: Int64; const ALines: TArray<string>;
      var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
      function LibCallee(const AQName: string): TLibCallee;
    function LibFileIsDeep(AFileId: Int64): Boolean;
    function LibraryCall(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>; AUses: TList<TCalleeUse>): Boolean;
    procedure CallRef(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>;
      var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
    procedure MemberRef(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>;
      var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
    procedure MemberWrite(AIndex: Integer; const AReceiver, AName: string; var ASum: TEffectSummary; var AChanged: Boolean);
    procedure LexUse(AIndex, AUse: Integer);
    procedure CollectSharedLines(AFirst, ALast: Integer);
    procedure FixPoint;
    procedure WriteVerdicts;
    procedure Report(ALoad, AScope, AScan, AFix, AWrite: Double);
  public
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    { False = nothing was written: the scope was too small (ImplicitStamp), run again with ForcedWhole. }
    function Execute: Boolean;
    property ForcedWhole: string read FForcedWhole write FForcedWhole;
    property Stats: TPurityStats read FStats;
  end;

{ -------------------------------------------------------------- small helpers }

function LowerKey(const AName: string): string;
begin
  Result:= LowerCase(Trim(AName));
end;

{ EFFFREE26: the key of a routine's own name in FFileTypes and FReach. }
function NameKey(ARoutineId: Int64; const AName: string): string;
begin
  Result:= IntToStr(ARoutineId) + ':' + LowerKey(AName);
end;

function SecondsOf(const ASw: TStopwatch): Double;
begin
  Result:= ASw.ElapsedMilliseconds / MSecsPerSec;
end;

{ ---------------------------------------------------------------- TPurityRun }

constructor TPurityRun.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore      := AStore;
  FIndexOf    := TDictionary<Int64, Integer>.Create;
  FChildrenOf := TObjectDictionary<Int64, TList<Integer>>.Create([doOwnsValues]);
  FFacts      := TDictionary<Int64, TSymbolFacts>.Create;
  FEdges      := TDictionary<Int64, TCallEdge>.Create;
  FMembers    := TDictionary<Int64, TCallEdge>.Create;
  FParamsOf   := TDictionary<Int64, TParamMap>.Create;
  FParamNames := TDictionary<Int64, TArray<string>>.Create;
  FLocalsOf   := TDictionary<Int64, TNameSet>.Create;
  FFieldsOf   := TDictionary<Int64, TNameSet>.Create;
  FOwnFieldsOf:= TDictionary<Int64, TNameSet>.Create;
  FPropsOf    := TDictionary<Int64, TNameSet>.Create;
  FAncestorsOf:= TDictionary<Int64, TArray<TTypeAncestor>>.Create;
  FKidFields  := TDictionary<Int64, TArray<string>>.Create;
  FKidProps   := TDictionary<Int64, TArray<string>>.Create;
  FStamps     := TDictionary<string, Int64>.Create(TIStringComparer.Ordinal);
  FLines      := TDictionary<Int64, TArray<string>>.Create;
  FLineOrder  := TQueue<Int64>.Create;
  FSymCache   := TDictionary<Int64, TSymbol>.Create;
  FOwnedSets  := TObjectList<TNameSet>.Create(True);
  FOwnedMaps  := TObjectList<TParamMap>.Create(True);
  FUnbound    := TDictionary<string, Integer>.Create;
  FLibCallees := TDictionary<string, TLibCallee>.Create;
  FLibTargets := TDictionary<Int64, string>.Create;
  FLibDeep    := TDictionary<Int64, Boolean>.Create;
  FProcTypes  := NewSet;
  FRefOwner   := TDictionary<Int64, Int64>.Create;
  FSharedLines:= TDictionary<Integer, Boolean>.Create;
  FMemoIds    := TDictionary<Int64, Boolean>.Create;
  FLazyRegions:= TDictionary<string, TPair<Integer, Integer>>.Create;
  FMemoLookups:= TDictionary<string, Boolean>.Create;
  FOwnBuilders:= TDictionary<string, Boolean>.Create;
  FRefsAt     := TDictionary<Int64, TArray<Integer>>.Create;
  FBodies     := TObjectDictionary<Int64, TPointerBody>.Create([doOwnsValues]);
  FFileTypes  := TDictionary<string, string>.Create;
  FReach      := TDictionary<string, TReach>.Create;
  FAddressed  := TDictionary<string, Boolean>.Create;
  FCopiedRefs := TDictionary<string, Boolean>.Create;
  FOverlaid   := TDictionary<string, string>.Create;
  FTypeClasses:= TDictionary<string, TTypeClass>.Create;
  FCastNames  := TDictionary<string, Boolean>.Create;
  FLibOperators:= TDictionary<string, TEffectSummary>.Create;
  FOperatorsOf := TDictionary<string, TArray<Int64>>.Create;
  FDefaultProps:= TDictionary<string, TDefaultProp>.Create;
  FEmptySet   := NewSet;
  FEmptyMap   := NewMap;
end;

destructor TPurityRun.Destroy;
begin
  FProcTypes := nil;
  FDefaultProps.Free;
  FLibOperators.Free;
  FOperatorsOf.Free;
  FCastNames.Free;
  FTypeClasses.Free;
  FOverlaid.Free;
  FCopiedRefs.Free;
  FAddressed.Free;
  FReach.Free;
  FFileTypes.Free;
  FBodies.Free;
  FOwnBuilders.Free;
  FRefsAt.Free;
  FMemoLookups.Free;
  FLazyRegions.Free;
  FMemoIds.Free;
  FSharedLines.Free;
  FRefOwner.Free;
  FLibDeep.Free;
  FLibTargets.Free;
  FLibCallees.Free;
  FUnbound.Free;
  FOwnedMaps.Free;
  FOwnedSets.Free;
  FSymCache.Free;
  FLineOrder.Free;
  FLines.Free;
  FStamps.Free;
  FKidProps.Free;
  FKidFields.Free;
  FAncestorsOf.Free;
  FPropsOf.Free;
  FOwnFieldsOf.Free;
  FFieldsOf.Free;
  FLocalsOf.Free;
  FParamNames.Free;
  FParamsOf.Free;
  FMembers.Free;
  FEdges.Free;
  FFacts.Free;
  FChildrenOf.Free;
  FIndexOf.Free;
  inherited Destroy;
end;

function TPurityRun.NewSet: TNameSet;
begin
  Result:= TNameSet.Create;
  FOwnedSets.Add(Result);
end;

function TPurityRun.NewMap: TParamMap;
begin
  Result:= TParamMap.Create;
  FOwnedMaps.Add(Result);
end;

function TPurityRun.SymbolById(AId: Int64): TSymbol;
begin
  if AId = 0 then Exit(Default(TSymbol));
  Inc(FSymLookups);
  if not FSymCache.TryGetValue(AId, Result) then
  begin
    var Tk0: Int64:= TStopwatch.GetTimeStamp;
    Result:= FStore.GetSymbolById(AId);
    FSymCache.Add(AId, Result);
    Inc(FTkSym, TStopwatch.GetTimeStamp - Tk0);
    Inc(FSymMiss);
  end;
end;

{ The class a routine belongs to: its parent, or -- for a nested routine -- the
  first non-routine ancestor. 0 for a free routine. }
function TPurityRun.ClassIdOf(const ASym: TSymbol): Int64;
var
  P: TSymbol;
begin
  Result:= 0;
  P:= SymbolById(ASym.ParentId);
  while (P.Id > 0) and (P.Kind in ROUTINE_KINDS) do
    P:= SymbolById(P.ParentId);
  if (P.Id > 0) and (P.Kind in CLASS_KINDS) then Result:= P.Id;
end;

function TPurityRun.AncestorsOf(AClassId: Int64): TArray<TTypeAncestor>;
begin
  if not FAncestorsOf.TryGetValue(AClassId, Result) then
  begin
    Result:= FStore.GetTransitiveAncestors(AClassId);
    FAncestorsOf.Add(AClassId, Result);
  end;
end;

{ PURITYRAISE25: a variable child of a class or record is an instance field when its declaration sits in a
  plain `var` section of the type (`private var`, `var`); a `class var` is static storage and stays out of
  the field set, so a write to it keeps scoring 'g'. The index stores both kinds as a variable child. }
function TPurityRun.IsInstanceVar(const AMember: TSymbol): Boolean;
var
  Lines: TArray<string>;
begin
  Result:= LinesOf(AMember.FileId, Lines) and IsInstanceVarSection(Lines, AMember.StartLine);
end;

{ A class's own field and property names, read ONCE per class (IDXPERF P2 PURITYLOAD).
  FieldsOfClass and PropsOfClass each walk the class AND every resolved ancestor, so without
  this the store was asked for one base class's children twice per descendant -- on a library
  index (every VCL control under TControl) that is the 8 of 11.5 minutes the stage spent in
  "purity load". Only the lowercased names are kept, not the rows: the sets built from them
  are the same sets as before. }
procedure TPurityRun.ClassMemberNames(AClassId: Int64; out AFields, AProps: TArray<string>);
var
  F, P: TList<string>;
begin
  if FKidFields.TryGetValue(AClassId, AFields) then
  begin
    if not FKidProps.TryGetValue(AClassId, AProps) then AProps:= nil;   { both are added together below }
    Exit;
  end;
  F:= TList<string>.Create;
  P:= TList<string>.Create;
  try
    for var C in FStore.FindAllChildSymbols(AClassId) do
      if (C.Kind in FIELD_KINDS) or ((C.Kind = skVarDecl) and IsInstanceVar(C)) then F.Add(LowerKey(C.Name))  // dl:ok side-effect-in-short-circuit@9f90 -- REVIEWED 2026-12-23 PURITYRAISE25: IsInstanceVar's only write is the bounded source-line cache (LinesOf), a memo; skipping it for a non-variable child is the point
      else if C.Kind = skProperty then P.Add(LowerKey(C.Name));
    AFields:= F.ToArray;
    AProps := P.ToArray;
  finally
    P.Free;
    F.Free;
  end;
  FKidFields.Add(AClassId, AFields);
  FKidProps.Add(AClassId, AProps);
end;

{ Own fields plus every resolved ancestor's, cached per class. }
function TPurityRun.FieldsOfClass(AClassId: Int64): TNameSet;
var
  Own          : TNameSet;
  Fields, Props: TArray<string>;
begin
  if AClassId = 0 then Exit(FEmptySet);
  if FFieldsOf.TryGetValue(AClassId, Result) then Exit;
  ClassMemberNames(AClassId, Fields, Props);
  Own:= NewSet;
  for var K in Fields do Own.AddOrSetValue(K, True);
  FOwnFieldsOf.Add(AClassId, Own);
  Result:= NewSet;
  for var K in Fields do Result.AddOrSetValue(K, True);
  for var Anc in AncestorsOf(AClassId) do
    if Anc.Resolved then
    begin
      ClassMemberNames(Anc.SymbolId, Fields, Props);
      for var K in Fields do Result.AddOrSetValue(K, True);
    end;
  FFieldsOf.Add(AClassId, Result);
end;

function TPurityRun.PropsOfClass(AClassId: Int64): TNameSet;
var
  Fields, Props: TArray<string>;
begin
  if AClassId = 0 then Exit(FEmptySet);
  if FPropsOf.TryGetValue(AClassId, Result) then Exit;
  ClassMemberNames(AClassId, Fields, Props);
  Result:= NewSet;
  for var K in Props do Result.AddOrSetValue(K, True);
  for var Anc in AncestorsOf(AClassId) do
    if Anc.Resolved then
    begin
      ClassMemberNames(Anc.SymbolId, Fields, Props);
      for var K in Props do Result.AddOrSetValue(K, True);
    end;
  FPropsOf.Add(AClassId, Result);
end;

{ '' when AName is one of the class's OWN fields (or nothing is known);
  otherwise the name of the ancestor that declares it (acceptance 22). }
function TPurityRun.DeclaringAncestorOfField(AClassId: Int64; const AName: string): string;
var
  Own: TNameSet;
  S  : TSymbol;
begin
  Result:= '';
  if AClassId = 0 then Exit;
  FieldsOfClass(AClassId);   { fills FOwnFieldsOf as a side effect }
  if FOwnFieldsOf.TryGetValue(AClassId, Own) and Own.ContainsKey(LowerKey(AName)) then Exit;
  for var Anc in AncestorsOf(AClassId) do
    if Anc.Resolved then
    begin
      S:= FStore.FindChildSymbolByName(Anc.SymbolId, AName);
      if (S.Id > 0) and (S.Kind in FIELD_KINDS) then
        Exit(if Anc.ResolvedName <> '' then Anc.ResolvedName else Anc.Name);
    end;
end;

{ Empties the lines between the directives of each inactive branch: the index holds no reference from there, so an asm
  block, a `with` or a write read there would belong to no build of this index. The lines keep their numbers. A
  directive that ends on a later line keeps those lines, or its comment would never close. }
procedure BlankInactiveLines(const ARegions: TArray<TPpRegionRow>; var ALines: TArray<string>);
begin
  for var R: TPpRegionRow in ARegions do
  begin
    if R.Active or (R.StartLine < 1) or (R.EndLine > Length(ALines)) then Continue;
    var First: Integer:= R.StartLine;   { 1-based line of the directive, then of its end }
    var Open: Integer:= Max(ALines[First - 1].LastIndexOf('{$'), ALines[First - 1].LastIndexOf('(*$'));
    if Open < 0 then Continue;
    var IsBrace: Boolean:= ALines[First - 1].Chars[Open] = '{';
    var Closer: string:= if IsBrace then '}' else '*)';
    if ALines[First - 1].IndexOf(Closer, Open) < 0 then
    begin
      Inc(First);
      while (First < R.EndLine) and not ALines[First - 1].Contains(Closer) do Inc(First);
    end;
    for var L: Integer:= First + 1 to R.EndLine - 1 do ALines[L - 1]:= '';
  end;
end;

{ Reads one indexed file's lines. False when it cannot be read -- the caller
  decides what that means (the scan treats it as stale; the lexer as unlexable). }
function TPurityRun.ReadFileLines(AFileId: Int64; out ALines: TArray<string>): Boolean;
begin
  ALines:= nil;
  try
    var Path: string:= FStore.GetFilePath(AFileId);
    ALines:= ReadSourceFileLines(Path);
    ALines:= HideTextBlockLines(ALines); { the text of a multi-line string is no code }
    { an include file has one answer per host: read whole }
    if not SameText(ExtractFileExt(Path), '.inc') then BlankInactiveLines(FStore.GetPpRegions(AFileId), ALines);
    Result:= True;
  except
    { Both callers have a defined answer for "could not read" -- the scan treats
      the file as stale, the lexer as unlexable -- and each RECORDS it, so the
      condition is reported rather than swallowed; re-raising would fail a
      whole-DB pass over one unreadable file. }
    on E: Exception do Result:= False;
  end;
end;

{ Caches one file's lines and evicts the OLDEST entries until the character
  budget holds. The newest entry is never evicted: the scan is mid-file in it. }
procedure TPurityRun.CacheLines(AFileId: Int64; const ALines: TArray<string>);
var
  Chars: Int64;
  Old  : Int64;
  Gone : TArray<string>;
begin
  if FLines.ContainsKey(AFileId) then Exit;
  Chars:= 0;
  for var L in ALines do Inc(Chars, Length(L));
  FLines.Add(AFileId, ALines);
  FLineOrder.Enqueue(AFileId);
  Inc(FLineChars, Chars);
  while (FLineChars > PURITY_LINE_CACHE_CHARS) and (FLineOrder.Count > 1) do
  begin
    Old:= FLineOrder.Dequeue;
    if FLines.TryGetValue(Old, Gone) then
    begin
      for var L in Gone do Dec(FLineChars, Length(L));
      FLines.Remove(Old);
    end;
  end;
end;

{ The lines of AFileId, from the cache or re-read from disk. }
function TPurityRun.LinesOf(AFileId: Int64; out ALines: TArray<string>): Boolean;
begin
  if FLines.TryGetValue(AFileId, ALines) then Exit(True);
  Result:= ReadFileLines(AFileId, ALines);
  if Result then
  begin
    Inc(FLineReReads);
    CacheLines(AFileId, ALines);
  end;
end;

{ True for a type signature that declares a PLAIN procedural type or method
  pointer (procedure, function: Integer, procedure of object). A "reference to"
  anonymous method is excluded: it needs explicit parens to run, so a paren-less
  read of one is a value, not a call (a parenthesised call already has its own
  call ref). }
function IsProcTypeSignature(const ASignature: string): Boolean;
var
  S: string;
begin
  S:= LowerCase(Trim(ASignature));
  Result:= S.StartsWith('procedure') or S.StartsWith('function');
end;

{ True when the symbol a read ref binds to is a variable, parameter or field
  whose declared type is a plain procedural type (named, or written inline). }
function TPurityRun.IsProcTypedTarget(ATargetId: Int64): Boolean;
var
  T: TSymbol;
begin
  Result:= False;
  if ATargetId <= 0 then Exit;
  T:= SymbolById(ATargetId);
  if (T.Kind not in [skVarDecl, skField]) and (T.Kind.ToText <> KIND_TEXT_LOCAL_VAR) and (T.Kind.ToText <> KIND_TEXT_PARAM) then Exit;
  Result:= IsProcTypeSignature(T.Signature) or FProcTypes.ContainsKey(LowerKey(Trim(T.Signature)));
end;

{ A paren-less read of a procedural-type value RUNS it (Result := F;,
  P;). Not a call: @P, Assigned(P), P = nil, P <> nil. }
class function TPurityRun.IsImplicitProcCall(const ALines: TArray<string>; const ARef: TReference): Boolean;
var
  Line, Before, After: string;
begin
  Result:= True;
  if (ARef.StartLine < 1) or (ARef.StartLine > Length(ALines)) then Exit;
  Line:= MaskLinePreservingColumns(ALines[ARef.StartLine - 1]);
  Before:= LowerCase(TrimRight(Copy(Line, 1, ARef.StartCol - 1)));
  After:= TrimLeft(Copy(Line, ARef.StartCol + Length(ARef.NameText), MaxInt));
  if Before.EndsWith('@') or Before.EndsWith('assigned(') then Exit(False);
  if After.StartsWith('=') or After.StartsWith('<>') then Exit(False);
end;

function TPurityRun.IsBound(const ARef: TReference): Boolean;
var
  E: TCallEdge;
begin
  Result:= FEdges.TryGetValue(ARef.Id, E) and (E.TargetSymbolId <> 0);
end;

{ 2.8: a local that a routine around this one declares: the write leaves this routine, though not the enclosing one. }
procedure TPurityRun.MarkOuter(AIndex: Integer; var AInfo: TArgInfo);
begin
  if (AInfo.Cls <> acLocal) or not FCtx[AIndex].Nested then Exit;
  var Key: string:= LowerKey(AInfo.RootName);
  AInfo.IsOuter:= if Key = NAME_RESULT then FRoutines[AIndex].Kind = skProcedure
    else FCtx[AIndex].Locals.ContainsKey(Key) and not FCtx[AIndex].OwnLocals.ContainsKey(Key);
end;

{ 2.8: the call names the compiler intrinsic. Asked for a call without an edge only: a project routine of that name has one. }
class function TPurityRun.CallsIntrinsic(AClassId: Int64; const ARef: TReference; const ALines: TArray<string>): Boolean;
begin
  Result:= IsIntrinsicReceiver(ARef.ReceiverText);
  { Copy(X) copies an array, or is the Copy method of an ancestor that only a library index would show }
  var IsCopy: Boolean:= SameText(ARef.NameText, 'Copy') and not Assigned(TPurityStage.LibraryEffects);
  if not Result or (AClassId = 0) or (Trim(ARef.ReceiverText) <> '') or (IntrinsicTakes(ARef.NameText, -1) and not IsCopy) then Exit;
  var Args: TArray<string>;
  Result:= LexCallArguments(ALines, ARef.StartLine, ARef.StartCol + Length(ARef.NameText), Args) and
    IntrinsicTakes(ARef.NameText, Length(Args)) and not (IsCopy and (Length(Args) = 1));
end;

{ 2.8: a bare `Copy(X)` in a class of a library ancestor that has a Copy method: the resolver names the library routine. }
function TPurityRun.IsInheritedLibraryCall(AIndex: Integer; const ARef: TReference): Boolean;
const
  CMethodNames: array[0..10] of string = ('Insert', 'Delete', 'Copy', 'Move', 'Swap', 'Round', 'Default', 'Include', 'Exclude',
    'New', 'Dispose');
begin
  if (FCtx[AIndex].ClassId = 0) or (Trim(ARef.ReceiverText) <> '') or not Assigned(TPurityStage.LibraryEffects) or
     not MatchText(ARef.NameText, CMethodNames) then Exit(False);
  var Target: string:= LibTargetOf(FRoutines[AIndex].Id, ARef);
  Result:= (Target <> '') and not SameText(Target, SYSTEM_UNIT + '.' + ARef.NameText) and
    not StartsText(INTRINSIC_SYSTEM_PREFIX, Target);
end;

{ ClassifyArgument against the caller's own names, plus one caller-side rule:
  a BARE `Result` is the routine's own storage, so it is treated like a
  non-escaping local (the spec's reference-typed-local approximation applies
  to it exactly as to any local). `Result.X` keeps ClassifyArgument's verdict. }
function TPurityRun.ClassifyName(AIndex: Integer; const AText: string): TArgInfo;
begin
  Result:= ClassifyArgument(AText, FCtx[AIndex].Locals, FCtx[AIndex].Params, FCtx[AIndex].Fields, FCtx[AIndex].Escaping);
  if (Result.Cls = acUnknown) and SameText(Result.Text, NAME_RESULT) then Result.Cls:= acLocal;
  { A by-value scalar is the routine's own copy: Inc(AIdx) reaches nothing of the caller's. }
  if (Result.Cls = acParam) and IsByValueScalarParam(FRoutines[AIndex].Signature, Result.ParamOrdinal) then
    Result.Cls:= acLocal;
  MarkOuter(AIndex, Result);
  { EXTR27: a local declared `absolute` on a variable that is not the routine's own is that variable }
  if (Result.Cls <> acLocal) or (FOverlaid.Count = 0) then Exit;
  var Target: string;
  if not FOverlaid.TryGetValue(NameKey(FRoutines[AIndex].Id, Result.Text), Target) then Exit;
  var On: TArgInfo:= ClassifyName(AIndex, Target);
  if On.Cls <> acLocal then Result:= On;
end;

{ EFFFREE26: the argument of an intrinsic that writes the variable passed to it. `Inc(P)` steps the routine's own copy
  of a by-value P, whatever P points to; `Inc(P^)` writes what it points to. }
function TPurityRun.ClassifyVariable(AIndex: Integer; const AText: string): TArgInfo;
begin
  var Target: string;
  if FOverlaid.TryGetValue(NameKey(FRoutines[AIndex].Id, LowerKey(Trim(AText))), Target) then Exit(ClassifyVariable(AIndex, Target));
  Result:= ClassifyName(AIndex, AText);
  if (Result.Cls = acParam) and FCopiedRefs.ContainsKey(NameKey(FRoutines[AIndex].Id, Result.Text)) then Result.Cls:= acLocal
  { `New(P)` sets the local P itself, whoever else holds what P pointed to }
  else if (Result.Cls = acUnknown) and FCtx[AIndex].Locals.ContainsKey(LowerKey(Trim(AText))) then
  begin
    Result.Cls:= acLocal;
    MarkOuter(AIndex, Result);
  end;
end;

{ EFFFREE26: ClassifyName, then a local reference is what it was assigned from (`L:= P; Fill(L)` fills P's buffer), and
  the address of the routine's own variable (`Fill(@B)`) is that variable. }
function TPurityRun.Classify(AIndex: Integer; const AText: string): TArgInfo;
begin
  Result:= ClassifyName(AIndex, AText);
  if (Result.Cls = acUnknown) and StartsStr('@', Result.Text) and
     FAddressed.ContainsKey(NameKey(FRoutines[AIndex].Id, Trim(Copy(Result.Text, 2, MaxInt)))) then Result.Cls:= acLocal;
  if Result.Cls <> acLocal then Exit;
  var R: TReach;
  if not FReach.TryGetValue(NameKey(FRoutines[AIndex].Id, Result.Text), R) then Exit;
  if R.OuterFrame and not R.IsForeign then Result.IsOuter:= True
  else if R.Unknown or R.GlobalState or R.OuterFrame or (Length(R.Params) + Ord(R.OwnFields) <> 1) then Result.Cls:= acUnknown
  else if R.OwnFields then Result.Cls:= acSelfOrField
  else
  begin
    Result.Cls:= acParam;
    Result.ParamOrdinal:= R.Params[0];
  end;
end;

function TPurityRun.SelfReceiver: TArgInfo;
begin
  Result:= Default(TArgInfo);
  Result.Cls:= acSelfOrField;
  Result.ParamOrdinal:= -1;
  Result.RootName:= NAME_SELF;
  Result.Text:= NAME_SELF;
end;

{ The receiver a bound callee's `s` translates through. A bare call (or an
  `inherited X`) on a method is a call on Self; a constructor invoked on its
  own class name builds a FRESH object, whose field writes reach nothing of
  the caller's, so it is classed like a non-escaping local. }
function TPurityRun.ReceiverOf(AIndex: Integer; const AText: string; const ATarget: TSymbol; AIsInherited: Boolean): TArgInfo;
var
  Owner: TSymbol;
begin
  if AIsInherited or (Trim(AText) = '') then
  begin
    if ClassIdOf(ATarget) <> 0 then Exit(SelfReceiver);
    Result:= Default(TArgInfo);
    Result.Cls:= acUnknown;
    Result.ParamOrdinal:= -1;
    Exit;
  end;
  Result:= Classify(AIndex, AText);
  if (Result.Cls = acUnknown) and (ATarget.Kind = skConstructor) then
  begin
    Owner:= SymbolById(ATarget.ParentId);
    if (Owner.Id > 0) and (SameText(AText, Owner.Name) or EndsText('.' + Owner.Name, AText)) then
      Result.Cls:= acLocal;
  end;
end;

{ `inherited Foo(...)` is a STATIC call to the ancestor's implementation: the
  virtual-dispatch rule must not fire on it. }
class function TPurityRun.PrecededByInherited(const ALines: TArray<string>; const ARef: TReference): Boolean;
var
  Before: string;
begin
  Result:= False;
  if (ARef.StartLine < 1) or (ARef.StartLine > Length(ALines)) then Exit;
  Before:= TrimRight(Copy(MaskLinePreservingColumns(ALines[ARef.StartLine - 1]), 1, ARef.StartCol - 1));
  Result:= EndsText(WORD_INHERITED, Before) and
    ((Length(Before) = Length(WORD_INHERITED)) or
     not CharInSet(Before[Length(Before) - Length(WORD_INHERITED)], ['A'..'Z', 'a'..'z', '0'..'9', '_']));
end;

{ Which call ref on ALineNo owns the parenthesis that is still open at ACol:
  walk left to the unmatched `(`, then take the call whose name ends right
  before it (blanks allowed). -1 when the paren belongs to no call ref (a
  grouping, an indexer-free cast without a ref, ...). }
class function TPurityRun.EnclosingCall(const ALine: string; ACol: Integer; ACalls: TList<TReference>; ALineNo: Integer): Integer;
var
  Masked   : string;
  Depth, P : Integer;
  NameEnd  : Integer;
begin
  Result:= -1;
  Masked:= MaskLinePreservingColumns(ALine);
  Depth:= 0;
  P:= 0;
  for var I:= Min(ACol - 1, Length(Masked)) downto 1 do
    if Masked[I] = ')' then Inc(Depth)
    else if Masked[I] = '(' then
    begin
      if Depth = 0 then
      begin
        P:= I;
        Break;
      end;
      Dec(Depth);
    end;
  if P = 0 then Exit;
  for var I:= 0 to ACalls.Count - 1 do
  begin
    if ACalls[I].StartLine <> ALineNo then Continue;
    NameEnd:= ACalls[I].StartCol + Length(ACalls[I].NameText);
    if ((NameEnd <= P) and (Trim(Copy(Masked, NameEnd, P - NameEnd)) = '')) and ((Result < 0) or (ACalls[I].StartCol > ACalls[Result].StartCol)) then Result:= I;
  end;
end;

procedure TPurityRun.MarkEscaping(AIndex: Integer; const AName: string);
begin
  if FCtx[AIndex].Escaping = nil then FCtx[AIndex].Escaping:= NewSet;
  FCtx[AIndex].Escaping.AddOrSetValue(LowerKey(AName), True);
end;

{ ---------------------------------------------------------------------- load }

procedure TPurityRun.Load;
var
  List: TList<Integer>;
begin
  FRoutines:= FStore.FindSymbolsWithFacts;
  SetLength(FCtx, Length(FRoutines));
  SetLength(FLocal, Length(FRoutines));
  SetLength(FSummary, Length(FRoutines));
  SetLength(FUses, Length(FRoutines));
  for var I:= 0 to High(FRoutines) do
    FIndexOf.AddOrSetValue(FRoutines[I].Id, I);
  for var I:= 0 to High(FRoutines) do
    if FIndexOf.ContainsKey(FRoutines[I].ParentId) then
    begin
      if not FChildrenOf.TryGetValue(FRoutines[I].ParentId, List) then
      begin
        List:= TList<Integer>.Create;
        FChildrenOf.Add(FRoutines[I].ParentId, List);
      end;
      List.Add(I);
    end;
  for var F in FStore.GetAllSymbolFacts do FFacts.AddOrSetValue(F.SymbolId, F);
  for var S in FStore.GetAllFileStamps do FStamps.AddOrSetValue(S.Path, S.MTimeUnix);
  for var T in FStore.FindSymbolsByKind(KIND_TEXT_TYPE, False, MaxInt) do
    if IsProcTypeSignature(T.Signature) then FProcTypes.AddOrSetValue(LowerKey(T.Name), True);
  FInputsNow:= InputsStamp;
end;

{ INCR18 step 4: THE INPUTS NO CALL-TARGET SCOPE DESCRIBES. A routine's verdict also depends
  on (a) the set of procedural type NAMES in the whole database -- a paren-less read of a
  variable declared with one is an implicit call (IsProcTypedTarget), and the variable's own
  row does not move when the type is declared or withdrawn elsewhere -- and (b) the library
  effects store and how it is trusted. Neither is a ref binding, so no scope names the
  routines they reach; a scoped run is taken only when this stamp equals the one the last run
  stored (schema_meta purity_inputs). }
function TPurityRun.InputsStamp: string;
var
  Names: TArray<string>;
begin
  Names:= FProcTypes.Keys.ToArray;
  TArray.Sort<string>(Names, TStringComparer.Ordinal);
  Result:= THashSHA1.GetHashString(string.Join(',', Names) + '|' +
    (if TPurityStage.LibraryEffects <> nil then 'lib:' + TPurityStage.LibraryEffectsStamp else 'nolib') + '|' +
    (if TPurityStage.LibraryEffectsTrustFree then 'trust' else 'shallow'));
end;

{ 2.8: THE CALLEES NO REF NAMES. A class operator (`A + B`) and the accessor behind `X[I]` have no call_edges row, so the
  closure of DetermineScope cannot reach their users. The stamp holds each of them with its verdict: when a scoped run
  ends with another one than the last run stored, the scope was too small and the pass runs again over everything
  (TPurityStage.Run). Asked after FixPoint. }
function TPurityRun.ImplicitStamp: string;
var
  Rows: TArray<string>;
begin
  Rows:= nil;
  for var I: Integer:= 0 to High(FRoutines) do
    if MatchText(FRoutines[I].Name, CLASS_OPERATORS) and (SymbolById(FRoutines[I].ParentId).Kind = skRecord) then
      Rows:= Rows + [FRoutines[I].QualifiedName + FRoutines[I].Signature + '=' + FSummary[I].Encode];
  for var P: TSymbol in FStore.FindSymbolsByKind(KIND_TEXT_PROPERTY, False, MaxInt) do
    if ContainsText(P.Directives, 'indexed') and ContainsText(P.Directives, 'default') then
    begin
      var Row: string:= P.QualifiedName;
      for var Accessor: string in ['read', 'write'] do
      begin
        var Index: Integer;
        var Id: Int64:= AccessorOf(P.ParentId, P, Accessor);
        Row:= Row + '|' + (if FIndexOf.TryGetValue(Id, Index) then FRoutines[Index].QualifiedName + '=' + FSummary[Index].Encode
          else IntToStr(Min(Id, 1)));
      end;
      Rows:= Rows + [Row];
    end;
  TArray.Sort<string>(Rows, TStringComparer.Ordinal);
  Result:= THashSHA1.GetHashString(string.Join(#10, Rows));
end;

{ A heritage name reduced to what the scope names hold: the bare, lowercased
  type name -- no unit prefix ('Vcl.Forms.TForm'), no type arguments. }
function BareTypeKey(const AName: string): string;
var
  P: Integer;
begin
  Result:= AName;
  P:= Pos('<', Result);
  if P > 0 then Result:= Copy(Result, 1, P - 1);
  P:= LastDelimiter('.', Result);
  if P > 0 then Result:= Copy(Result, P + 1, MaxInt);
  Result:= LowerKey(Result);
end;

{ INCR18 step 4: WHICH ROUTINES THIS RUN RE-DERIVES.

  Measured motive (PLAN.md of the lane, C4): a one-file incremental index of this repo's own
  project spent 19-32 s here, all but 0.2 s of it loading and scanning every routine, while
  the routines whose verdict CAN move are the edited file's and their callers.

  Only when every call-target pass since the last purity write ran SCOPED on this store
  instance (ISymbolStore.LastCallsScope) and the unscoped inputs are unchanged (InputsStamp).
  Then every verdict input outside what follows is the previous run's. Seeds:
    - every routine of a file a pass rewrote;
    - every routine around a ref whose binding a pass CHANGED, or that was bound into a
      rewritten file before the rewrite (TCallsScope.EnclosingIds) -- not every ref a pass
      re-read: a reparse re-adds every name its file declares, so a pass re-reads each
      Create / Free in the corpus and binds almost all of them as before;
    - every routine with no verdict yet;
    - every method of a class whose own file, or ANY ancestor's file or NAME, is in the
      scope: inherited fields and properties decide how an identifier is classified, a bare
      `inherited;` binds to the nearest ancestor that declares the name, and a REMOVED base
      class leaves no resolved link to a scope file -- only its name in the scope names.
  Closed over the reverse call graph (a caller's verdict folds its callees'), and, because a
  bare `inherited;` reaches the ancestor's method WITHOUT a call_edges row, over the
  same-named methods of every descendant class. A property accessor is reached through a
  call_edges row as well (member_accesses carries the mode only), so the call graph is the
  whole of FUses. Everything outside keeps its stored verdict, which the fixpoint reads as a
  constant. Proof: tests\autotest\run_v1521_INCR18.ps1 (scoped = whole = full reindex over
  symbol_facts, 0 diff rows, and the seeds-only positive control). }
procedure TPurityRun.DetermineScope;  // dl:ok cyclomatic-complexity@7406 -- REVIEWED 2026-12-25 (INCR18 step 4; PURITY28 one more gate): one decision (which routines to re-derive) told in order -- gates, seeds, the caller source, the heirs, the closure; the steps share seven local sets, so splitting them would pass those around for no reader's benefit
var
  Scope    : TCallsScope;
  ScopeFile: TDictionary<Int64, Boolean>;
  ScopeName: TDictionary<string, Boolean>;
  Touched  : TDictionary<Int64, Boolean>;
  Desc     : TObjectDictionary<Int64, TList<Int64>>;
  OfClass  : TObjectDictionary<Int64, TList<Integer>>;
  CallersOf: TObjectDictionary<Int64, TList<Int64>>;
  OfClassName: TObjectDictionary<string, TList<Integer>>;
  Queue    : TQueue<Integer>;
  I, K     : Integer;
  F        : TSymbolFacts;
  IdList   : TList<Int64>;
  IxList   : TList<Integer>;

  procedure Mark(AIndex: Integer);
  begin
    if FInScope[AIndex] then Exit;  // dl:ok index-possibly-out-of-range@c083 -- REVIEWED 2026-11-19 (INCR18 step 4): a per-routine parallel array, SetLength'd to Length(FRoutines) (Load, DetermineScope, ComputeComponents, ComputeSourceRanks) before any index over FRoutines reaches it
    FInScope[AIndex]:= True;
    Inc(FScopeCount);
    Queue.Enqueue(AIndex);
  end;

  function ClassTouched(AClassId: Int64): Boolean;
  begin
    if Touched.TryGetValue(AClassId, Result) then Exit;
    Result:= ScopeFile.ContainsKey(SymbolById(AClassId).FileId);
    if not Result then
      for var Anc in AncestorsOf(AClassId) do
        if (Anc.Resolved and ScopeFile.ContainsKey(Anc.FileId)) or ScopeName.ContainsKey(BareTypeKey(Anc.Name))
           or ((Anc.ResolvedName <> '') and ScopeName.ContainsKey(BareTypeKey(Anc.ResolvedName))) then
        begin
          Result:= True;
          Break;
        end;
    Touched.Add(AClassId, Result);
  end;

begin
  FScoped:= False;
  FScopeNote:= '';
  FScopeCount:= 0;
  SetLength(FInScope, Length(FRoutines));
  SetLength(FClassOf, Length(FRoutines));
  for I:= 0 to High(FRoutines) do FClassOf[I]:= ClassIdOf(FRoutines[I]);
  var HasScope: Boolean:= FStore.LastCallsScope(Scope);
  if HasScope and (GetEnvironmentVariable(ENV_NO_SCOPED_PURITY) <> '') then
  begin
    HasScope:= False;
    FScopeNote:= ENV_NO_SCOPED_PURITY + ' is set';
  end;
  if HasScope and (FForcedWhole <> '') then
  begin
    HasScope:= False;
    FScopeNote:= FForcedWhole;
  end;
  if HasScope and (FStore.GetMetaValue(META_PURITY_INPUTS) <> FInputsNow) then
  begin
    HasScope:= False;
    FScopeNote:= 'the procedural type names or the library effects store differ from the last run''s (or none was recorded)';
  end;
  if not HasScope then
  begin
    for I:= 0 to High(FRoutines) do FInScope[I]:= True;
    FScopeCount:= Length(FRoutines);
    Exit;
  end;
  FScoped:= True;
  ScopeFile:= TDictionary<Int64, Boolean>.Create;
  ScopeName:= TDictionary<string, Boolean>.Create;
  Touched  := TDictionary<Int64, Boolean>.Create;
  Desc     := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  OfClass  := TObjectDictionary<Int64, TList<Integer>>.Create([doOwnsValues]);
  CallersOf:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  OfClassName:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  Queue    := TQueue<Integer>.Create;
  try
    for var Fid in Scope.FileIds do ScopeFile.AddOrSetValue(Fid, True);
    for var N in Scope.Names do ScopeName.AddOrSetValue(LowerKey(N), True);
    for I:= 0 to High(FRoutines) do
      if ScopeFile.ContainsKey(FRoutines[I].FileId) then Mark(I)
      else if (not FFacts.TryGetValue(FRoutines[I].Id, F)) or (F.EffectFree < 0) then Mark(I)
      else if (FClassOf[I] <> 0) and ClassTouched(FClassOf[I]) then Mark(I);
    for var Id in Scope.EnclosingIds do
      if FIndexOf.TryGetValue(Id, K) then Mark(K);
    if GetEnvironmentVariable(ENV_TEST_SEEDS_ONLY) = '1' then
    begin
      FScopeNote:= 'TEST SEAM ' + ENV_TEST_SEEDS_ONLY + ': seeds only, callers NOT followed (a WRONG scope)';
      Exit;
    end;

    { THE REVERSE CALL GRAPH, ASKED FOR WHAT THE CLOSURE VISITS. The closure below asks per
      routine it dequeues, and only past CALLERS_BULK_AFTER asks does it read the whole graph.
      The set it marks is the same either way: Mark is idempotent and order-free. }
    var CallerAsks: Integer:= 0;
    var CallersBulk: Boolean:= False;
    var CallersOfRoutine: TFunc<Int64, TList<Int64>>:= function(AId: Int64): TList<Int64>
      begin
        if CallersOf.TryGetValue(AId, Result) then Exit;
        if CallersBulk then Exit(nil);
        Inc(CallerAsks);
        if CallerAsks > CALLERS_BULK_AFTER then
        begin
          CallersOf.Clear;
          for var CT in FStore.DumpCallerTargets do
          begin
            if not CallersOf.TryGetValue(CT.TargetId, Result) then
            begin
              Result:= TList<Int64>.Create;
              CallersOf.Add(CT.TargetId, Result);
            end;
            Result.Add(CT.CallerId);
          end;
          CallersBulk:= True;
          if not CallersOf.TryGetValue(AId, Result) then Result:= nil;
          Exit;
        end;
        Result:= TList<Int64>.Create;
        Result.AddRange(FStore.CallerRoutinesOf(AId));
        CallersOf.Add(AId, Result);
      end;
    for I:= 0 to High(FRoutines) do
      if FClassOf[I] <> 0 then
      begin
        if not OfClass.TryGetValue(FClassOf[I], IxList) then
        begin
          IxList:= TList<Integer>.Create;
          OfClass.Add(FClassOf[I], IxList);
        end;
        IxList.Add(I);
        { 2.2 PERF22C: the same routines keyed by class and lower-cased name, so the closure below finds an heir's
          routines of one name without a SameText over every routine of the heir (~1 s on a library scope). }
        var Key: string:= IntToStr(FClassOf[I]) + ':' + LowerCase(FRoutines[I].Name);
        if not OfClassName.TryGetValue(Key, IxList) then
        begin
          IxList:= TList<Integer>.Create;
          OfClassName.Add(Key, IxList);
        end;
        IxList.Add(I);
      end;
    for var C in OfClass.Keys do
      for var Anc in AncestorsOf(C) do
        if Anc.Resolved then
        begin
          if not Desc.TryGetValue(Anc.SymbolId, IdList) then
          begin
            IdList:= TList<Int64>.Create;
            Desc.Add(Anc.SymbolId, IdList);
          end;
          IdList.Add(C);
        end;

    while Queue.Count > 0 do
    begin
      I:= Queue.Dequeue;  // dl:ok index-possibly-out-of-range@761b -- REVIEWED 2026-11-19 (INCR18 step 4): a per-routine parallel array, SetLength'd to Length(FRoutines) (Load, DetermineScope, ComputeComponents, ComputeSourceRanks) before any index over FRoutines reaches it
      IdList:= CallersOfRoutine(FRoutines[I].Id);
      if IdList <> nil then
        for var C in IdList do
          if FIndexOf.TryGetValue(C, K) then Mark(K);
      if (FClassOf[I] <> 0) and Desc.TryGetValue(FClassOf[I], IdList) then
      begin
        { The heirs' routines named like this one (SameText = ASCII case-insensitive = LowerCase equality). }
        var Nm: string:= LowerCase(FRoutines[I].Name);
        for var D in IdList do
          if OfClassName.TryGetValue(IntToStr(D) + ':' + Nm, IxList) then
            for var R in IxList do Mark(R);
      end;
    end;
  finally
    Queue.Free;
    OfClassName.Free;
    CallersOf.Free;
    OfClass.Free;
    Desc.Free;
    Touched.Free;
    ScopeName.Free;
    ScopeFile.Free;
  end;
end;

{ The verdict a routine OUTSIDE the scope already carries, as the fixpoint's
  constant for it. DetermineScope admits only routines with a computed verdict
  to the outside, so effect_summary is set. }
function TPurityRun.StoredSummary(AIndex: Integer): TEffectSummary;
var
  F: TSymbolFacts;
begin
  if not FFacts.TryGetValue(FRoutines[AIndex].Id, F) then Exit(Default(TEffectSummary));
  Result:= TEffectSummary.Decode(F.EffectSummary);
  Result.Witness:= F.EffectWitness;
end;

{ The call edges and member accesses of the refs the scan will read. Only the
  routines in scope are scanned, and only the refs of their files, so a scoped
  run reads those files' rows instead of both whole tables. A whole run reads all. }
procedure TPurityRun.LoadBindings;
var
  Edges, Members: TArray<TCallEdge>;
  FileIds       : TArray<Int64>;
begin
  if FScoped then
  begin
    var Files: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
    try
      for var I:= 0 to High(FRoutines) do
        if FInScope[I] then Files.AddOrSetValue(FRoutines[I].FileId, True);
      FileIds:= Files.Keys.ToArray;
    finally
      Files.Free;
    end;
    Edges  := FStore.DumpCallEdgesInFiles(FileIds);
    Members:= FStore.DumpMemberAccessesInFiles(FileIds);
  end
  else
  begin
    Edges  := FStore.DumpAllCallEdges;
    Members:= FStore.DumpAllMemberAccesses;
  end;
  { 1.67 (READ168 REQ-1/REQ-2): 'address' edges are kept, EdgeKind filled -- CallRef / MemberRef score
    them as what they are (an address taken, nothing runs), not as an unbound member. }
  for var E in Edges do FEdges.AddOrSetValue(E.RefId, E);
  for var M in Members do FMembers.AddOrSetValue(M.RefId, M);
end;

{ The param and local_var symbols BuildContexts needs. A context is built only
  for a routine in scope, from its own params and locals and those of the
  routines enclosing it; a scoped run with few of them asks for exactly those
  parents' children instead of every row of both kinds. Past
  CONTEXT_PARENTS_BULK parents the two bulk reads are cheaper. }
procedure TPurityRun.CollectContextSymbols(out AParams, ALocals: TArray<TSymbol>);
var
  Parents: TDictionary<Int64, Boolean>;
  P, L   : TList<TSymbol>;
begin
  Parents:= TDictionary<Int64, Boolean>.Create;
  P:= TList<TSymbol>.Create;
  L:= TList<TSymbol>.Create;
  try
    if FScoped then
      for var I:= 0 to High(FRoutines) do
        if FInScope[I] then
        begin
          var Up: TSymbol:= FRoutines[I];
          while (Up.Id > 0) and (Up.Kind in ROUTINE_KINDS) and not Parents.ContainsKey(Up.Id) do
          begin
            Parents.Add(Up.Id, True);
            Up:= SymbolById(Up.ParentId);
          end;
        end;
    if (not FScoped) or (Parents.Count > CONTEXT_PARENTS_BULK) then
    begin
      { 2.1 FACTSPEED3: one slim read; BuildContexts uses ParentId, Name, StartLine and StartCol only }
      FStore.FindParamAndLocalBriefs(AParams, ALocals);
      Exit;
    end;
    for var Id in Parents.Keys do
      for var C in FStore.FindAllChildSymbols(Id) do
        if C.Kind.ToText = KIND_TEXT_PARAM then P.Add(C)
        else if C.Kind.ToText = KIND_TEXT_LOCAL_VAR then L.Add(C);
    AParams:= P.ToArray;
    ALocals:= L.ToArray;
  finally
    L.Free;
    P.Free;
    Parents.Free;
  end;
end;

{ Params (ordered by declaration position -> ordinal) and locals per routine,
  then the per-routine classification context. }
procedure TPurityRun.BuildContexts;
var
  ByParent: TObjectDictionary<Int64, TList<TSymbol>>;
  List    : TList<TSymbol>;
  Map     : TParamMap;
  Names   : TArray<string>;
  Own     : TNameSet;
  Merged  : TNameSet;
  Up      : TSymbol;
  UpSet   : TNameSet;
  ParamSyms, LocalSyms: TArray<TSymbol>;
begin
  CollectContextSymbols(ParamSyms, LocalSyms);
  ByParent:= TObjectDictionary<Int64, TList<TSymbol>>.Create([doOwnsValues]);
  try
    for var P in ParamSyms do
    begin
      if not ByParent.TryGetValue(P.ParentId, List) then
      begin
        List:= TList<TSymbol>.Create;
        ByParent.Add(P.ParentId, List);
      end;
      List.Add(P);
    end;
    for var Pair in ByParent do
    begin
      Pair.Value.Sort(TComparer<TSymbol>.Construct(
        function(const L, R: TSymbol): Integer
        begin
          Result:= L.StartLine - R.StartLine;
          if Result = 0 then Result:= L.StartCol - R.StartCol;
        end));
      Map:= NewMap;
      SetLength(Names, Pair.Value.Count);
      for var K:= 0 to Pair.Value.Count - 1 do
      begin
        Map.AddOrSetValue(LowerKey(Pair.Value[K].Name), K);
        Names[K]:= Pair.Value[K].Name;
      end;
      FParamsOf.Add(Pair.Key, Map);
      FParamNames.Add(Pair.Key, Names);
    end;
  finally
    ByParent.Free;
  end;
  for var L in LocalSyms do
  begin
    if not FLocalsOf.TryGetValue(L.ParentId, Own) then
    begin
      Own:= NewSet;
      FLocalsOf.Add(L.ParentId, Own);
    end;
    Own.AddOrSetValue(LowerKey(L.Name), True);
  end;
  for var I:= 0 to High(FRoutines) do
  begin
    if not FInScope[I] then Continue;   { INCR18 step 4: an outside routine is never scanned }
    if not FLocalsOf.TryGetValue(FRoutines[I].Id, Own) then Own:= FEmptySet;
    FCtx[I].OwnLocals:= Own;
    { A nested routine writes the enclosing routine's locals as a matter of
      course; those writes stay in the enclosing frame, so they are locals for
      classification -- but NOT for the gate, which asks about this routine's
      own rows. }
    Merged:= Own;
    Up:= SymbolById(FRoutines[I].ParentId);
    while (Up.Id > 0) and (Up.Kind in ROUTINE_KINDS) do
    begin
      if FLocalsOf.TryGetValue(Up.Id, UpSet) and (UpSet.Count > 0) then
      begin
        if Merged = Own then
        begin
          Merged:= NewSet;
          for var K in Own.Keys do Merged.AddOrSetValue(K, True);
        end;
        { 2.8: a parameter of the routine itself hides an outer local of its name }
        for var K in UpSet.Keys do
          if not (FParamsOf.TryGetValue(FRoutines[I].Id, Map) and Map.ContainsKey(K)) then Merged.AddOrSetValue(K, True);
      end;
      Up:= SymbolById(Up.ParentId);
    end;
    FCtx[I].Nested:= SymbolById(FRoutines[I].ParentId).Kind in ROUTINE_KINDS;
    FCtx[I].Locals:= Merged;
    if not FParamsOf.TryGetValue(FRoutines[I].Id, FCtx[I].Params) then FCtx[I].Params:= FEmptyMap;
    if not FParamNames.TryGetValue(FRoutines[I].Id, FCtx[I].ParamNames) then FCtx[I].ParamNames:= nil;
    FCtx[I].ClassId:= FClassOf[I];
    FCtx[I].Fields:= FieldsOfClass(FCtx[I].ClassId);
    FCtx[I].Props:= PropsOfClass(FCtx[I].ClassId);
    FCtx[I].Escaping:= nil;
  end;
end;

{ ---------------------------------------------------------------------- scan }

{ The lines on which the bodies of two routines meet: a reference has its line, not its routine, when it is stored, so the
  writes of the second routine are found at the first and the second would look free of effects. }
procedure TPurityRun.CollectSharedLines(AFirst, ALast: Integer);
begin
  FSharedLines.Clear;
  var Taken: TDictionary<Integer, Int64>:= TDictionary<Integer, Int64>.Create;
  try
    for var K: Integer:= AFirst to ALast do
      for var Line: Integer in [FRoutines[K].ImplStartLine, FRoutines[K].ImplEndLine] do
      begin
        var Other: Int64;
        if not Taken.TryGetValue(Line, Other) then Taken.Add(Line, FRoutines[K].Id)
        else if Other <> FRoutines[K].Id then FSharedLines.AddOrSetValue(Line, True);
      end;
  finally
    Taken.Free;
  end;
end;

procedure TPurityRun.ScanFiles;
var
  I, J     : Integer;
  FileId   : Int64;
  Path     : string;
  DiskUnix : Int64;
  Stored   : Int64;
  Stale    : Boolean;
  Lines    : TArray<string>;
  ByRoutine: TObjectDictionary<Int64, TList<TReference>>;
  RefList  : TList<TReference>;
  Changed  : Boolean;
  Shallow  : Boolean;
begin
  I:= 0;
  while I <= High(FRoutines) do
  begin
    BeatProgress(I); { one report per file; N counts routines }
    FileId:= FRoutines[I].FileId;
    J:= I;
    while (J <= High(FRoutines)) and (FRoutines[J].FileId = FileId) do Inc(J);
    { [I, J) is this file's routines (FindSymbolsWithFacts orders by file). }
    { INCR18 step 4: a file with no routine in the scope is neither stamped, read nor
      scanned -- that read is what the scope exists to save. }
    var AnyInScope: Boolean:= False;
    for var K:= I to J - 1 do
      if FInScope[K] then
      begin
        AnyInScope:= True;
        Break;
      end;
    if not AnyInScope then
    begin
      I:= J;
      Continue;
    end;
    Inc(FScopeFiles);
    var Tk0: Int64:= TStopwatch.GetTimeStamp;
    Path:= FStore.GetFilePath(FileId);
    { ONE query for the file's symbols instead of one per ref target. The refs
      below bind mostly to this file's own locals, params and routines, and
      SymbolById fetched each of them singly: 55,693 single-row queries, 30.7 s
      of a 40 s stage on this repo's own project, paid on every index run that
      wrote a file (DLTester DLT.T4bs2.PuritySymbolLookupCost). Same rows, same mapper
      (SELECT * FROM symbols + ReadSymbolFromQuery), so the cache holds exactly
      what SymbolById would have fetched; TryAdd keeps an entry already there. }
    FFileTypes.Clear;
    var TkP: Int64:= TStopwatch.GetTimeStamp;
    for var S in FStore.FindSymbolsByFile(Path) do
    begin
      FSymCache.TryAdd(S.Id, S);
      Inc(FPreloadRows);
      if (S.Kind.ToText = KIND_TEXT_PARAM) or (S.Kind.ToText = KIND_TEXT_LOCAL_VAR) then
      begin
        { two inline variables of one name and different types: the type is not known }
        var Declared: string;
        var Key: string:= NameKey(S.ParentId, S.Name);
        if FFileTypes.TryGetValue(Key, Declared) and not SameText(Declared, S.Signature) then FFileTypes[Key]:= ''
        else FFileTypes.AddOrSetValue(Key, S.Signature);
      end;
    end;
    Inc(FTkPreload, TStopwatch.GetTimeStamp - TkP);
    Stale:= not (TryGetFileMTimeUnix(Path, DiskUnix) and FStamps.TryGetValue(Path, Stored) and (DiskUnix = Stored));
    { An unreadable file IS the stale case (ruling 7): every routine in it is
      marked unknown with the stale witness below, which is the report. }
    if not Stale then Stale:= not ReadFileLines(FileId, Lines);
    if Stale then
    begin
      Inc(FStats.StaleFiles);
      for var K:= I to J - 1 do
      begin
        if not FInScope[K] then Continue;
        Changed:= False;
        FLocal[K]:= Default(TEffectSummary);
        FLocal[K].AddFlag(efUnknown, WITNESS_STALE, Changed);
        FUses[K]:= nil;
      end;
      I:= J;
      Continue;
    end;
    CacheLines(FileId, Lines);
    Inc(FTkFile, TStopwatch.GetTimeStamp - Tk0);
    Tk0:= TStopwatch.GetTimeStamp;
    ByRoutine:= TObjectDictionary<Int64, TList<TReference>>.Create([doOwnsValues]);
    { 146 g1: a file with NO usage ref anywhere was parsed shallow (library
      mode, --shallow): only its calls were recorded, so an empty ref list
      proves nothing about a body. Counted over the whole file, not per
      routine, so a deep routine that merely reads nothing is unaffected. }
    Shallow:= True;
    FRefOwner.Clear;
    FFileRefs:= ByRoutine;
    try
      for var R in FStore.GetReferencesFromFile(FileId) do
      begin
        if (R.Kind = REF_KIND_READ) or (R.Kind = REF_KIND_WRITE) or (R.Kind = REF_KIND_MEMBER) then Shallow:= False;
        { PURITYG24: who references each target in this file, counted over EVERY ref kind before any filter; a ref
          outside a routine (EnclosingSymbolId 0) makes the target shared. }
        if R.SymbolId > 0 then
        begin
          var Own: Int64;
          if not FRefOwner.TryGetValue(R.SymbolId, Own) then
            FRefOwner.Add(R.SymbolId, if R.EnclosingSymbolId = 0 then -1 else R.EnclosingSymbolId)
          else if Own <> R.EnclosingSymbolId then
            FRefOwner[R.SymbolId]:= -1;
        end;
        if R.EnclosingSymbolId = 0 then Continue;
        if not ((R.Kind = REF_KIND_CALL) or (R.Kind = REF_KIND_READ) or (R.Kind = REF_KIND_WRITE) or (R.Kind = REF_KIND_MEMBER)) then Continue;
        if not ByRoutine.TryGetValue(R.EnclosingSymbolId, RefList) then
        begin
          RefList:= TList<TReference>.Create;
          ByRoutine.Add(R.EnclosingSymbolId, RefList);
        end;
        RefList.Add(R);
      end;
      Inc(FTkRefs, TStopwatch.GetTimeStamp - Tk0);
      CollectSharedLines(I, J - 1);
      for var K:= I to J - 1 do
      begin
        if not FInScope[K] then Continue;
        if ByRoutine.TryGetValue(FRoutines[K].Id, RefList) then
          RefList.Sort(TComparer<TReference>.Construct(
            function(const L, R: TReference): Integer
            begin
              Result:= L.StartLine - R.StartLine;
              if Result = 0 then Result:= L.StartCol - R.StartCol;
              if Result = 0 then Result:= CompareStr(L.Kind, R.Kind);   { 'call' sorts before 'member-access' }
            end))
        else
          RefList:= nil;
        ScanRoutine(K, Lines, RefList, Shallow);
      end;
    finally
      FBodies.Clear;
      FFileRefs:= nil;
      ByRoutine.Free;
    end;
    I:= J;
  end;
end;

{ The body scan of a routine EXCLUDING the spans of its nested routines: a
  nested routine's `var` block would otherwise fire the gate on the enclosing
  routine, which owns no local_var row for those names. Each segment is
  scanned on its own; a segment that starts after a nested routine opens with
  the enclosing routine's own `begin` (or a late `var` block), which is exactly
  the state ScanRoutineBody expects. }
function TPurityRun.ScanBody(AIndex: Integer; const ALines: TArray<string>): TBodyScan;
  procedure Merge(var AInto: TBodyScan; const AFrom: TBodyScan);
  begin
    AInto.HasWith:= AInto.HasWith or AFrom.HasWith;
    AInto.HasBareInherited:= AInto.HasBareInherited or AFrom.HasBareInherited;
    AInto.HasVarBlock:= AInto.HasVarBlock or AFrom.HasVarBlock;
    AInto.HasInlineVar:= AInto.HasInlineVar or AFrom.HasInlineVar;
  end;
var
  R       : TSymbol;
  Children: TList<Integer>;
  Nested  : TList<TSymbol>;
  Cur     : Integer;
begin
  Result:= Default(TBodyScan);
  R:= FRoutines[AIndex];
  if not FChildrenOf.TryGetValue(R.Id, Children) then
    Exit(ScanRoutineBody(ALines, R.ImplStartLine, R.ImplEndLine));
  Nested:= TList<TSymbol>.Create;
  try
    for var C in Children do
      if FRoutines[C].ImplStartLine > 0 then Nested.Add(FRoutines[C]);
    Nested.Sort(TComparer<TSymbol>.Construct(
      function(const L, R: TSymbol): Integer
      begin
        Result:= L.ImplStartLine - R.ImplStartLine;
      end));
    Cur:= R.ImplStartLine;
    for var N in Nested do
    begin
      if N.ImplStartLine > Cur then Merge(Result, ScanRoutineBody(ALines, Cur, N.ImplStartLine - 1));
      Cur:= Max(Cur, N.ImplEndLine + 1);
    end;
    if Cur <= R.ImplEndLine then Merge(Result, ScanRoutineBody(ALines, Cur, R.ImplEndLine));
  finally
    Nested.Free;
  end;
end;

{ symbol_facts.touches is a TWO-FIELD wire string, 'resources|transactions',
  and EITHER SIDE MAY BE EMPTY with the separator always present -- so the
  stored value is routinely 'file system|' or '|starts, commits' (measured on
  this repo's own index: 308 rows of 'file system|', 13 of
  '|starts, commits, rolls back'). Concatenating it into a sentence therefore
  prints the separator: 'touches file system|'. It reached a user, in 14.2's
  message and in the stored witness.

  This splits it the way DRagLint.Doc.Regions already renders it -- omit an
  empty side -- and labels the transaction half, because 'touches starts,
  commits' is not English. Both sides populated reads
  'touches file system; transactions: starts, commits'. }
function TouchesWitness(const ATouches: string): string;
var
  Parts: TArray<string>;
  Res  : string        ;
  Txn  : string        ;
begin
  Parts:= ATouches.Split(['|']);
  Res:= if Length(Parts) > 0 then Trim(Parts[0]) else '';
  Txn:= if Length(Parts) > 1 then Trim(Parts[1]) else '';
  Result:= '';
  if Res <> '' then Result:= 'touches ' + Res;
  if Txn <> '' then
  begin
    if Result <> '' then Result:= Result + '; ';
    Result:= Result + 'transactions: ' + Txn;
  end;
  { A value this cannot split is still better reported verbatim than dropped --
    an empty witness would read as "proven", which is the opposite of true. }
  if Result = '' then Result:= 'touches ' + ATouches;
end;

{ PURITYG24B: True when the file-system half of a routine's touches is read-only -- every TFile / TDirectory /
  TPath member its body names is a query (Exists, Get*, Read*, OpenRead, OpenText, IsEmpty, and the TPath name
  builders), it names no TStreamWriter, and it makes no bare Rewrite / Append / Write / Writeln / BlockWrite /
  Truncate / Erase / Rename / Flush call, and no SysUtils / Windows file-system writer, qualified or bare (DeleteFile,
  RenameFile, CreateDir, ForceDirectories, RemoveDir, FileCreate, FileWrite, FileSet*, CopyFile, MoveFile,
  CreateDirectory, RemoveDirectory, MkDir, RmDir, ChDir, SetCurrentDir -- INTRES24). AssignFile / Reset / CloseFile / Read / Readln read. Comments and string
  literals are skipped. Any other member (WriteAllText, Create, Delete, Copy, Move, Open, Set*, AppendAllText,
  CreateDirectory, TPath.GetTempFileName, which creates the file) answers False: the routine writes the file system. }
function FileMemberIsQuery(const AOwner, AMember: string): Boolean;
const
  CQueries: array[0..5] of string = ('Exists', 'OpenRead', 'OpenText', 'IsEmpty', 'DriveExists', 'IsRelativePath');
  CTempFile = 'GetTempFileName';
  CPathType = 'TPath';
begin
  if SameText(AMember, CTempFile) or StartsText('Set', AMember) then Exit(False);
  { TPath members other than Set* / GetTempFileName build names; they touch no file. }
  Result:= StartsText('Get', AMember) or StartsText('Read', AMember) or MatchText(AMember, CQueries) or
    SameText(AOwner, CPathType);
end;

{ 2.9 RESOLVE29: ALine without its routine heading's name. `class procedure TFile.InternalCheckFilePathParam` names no
  member the body uses; read as one it made a routine that only looks at a path, and with it every
  TFile.ReadAllText, "write global state". ANamed: the heading belongs to TFile, TDirectory or TPath itself. }
function WithoutHeading(const ALine: string; out ANamed: Boolean): string;
const
  CHeading = '^(\s*(?:class\s+)?(?:procedure|function|constructor|destructor)\s+)([\w.]+)';
begin
  var M: TMatch:= TRegEx.Match(ALine, CHeading, [roIgnoreCase]);
  ANamed:= M.Success and TRegEx.IsMatch(M.Groups[2].Value, '\b(TFile|TDirectory|TPath)\.', [roIgnoreCase]);
  Result:= if ANamed then M.Groups[1].Value + Copy(ALine, M.Length + 1, MaxInt) else ALine;
end;

function FileTouchIsReadOnly(const ALines: TArray<string>; AImplStart, AImplEnd: Integer): Boolean;
const
  { inside TFile and its kin the writers have no `TFile.` before them: the API calls and a stream that is not opened
    with fmOpenRead on the same line }
  COwnWriter = '(?<![\w.])(Set(File|End)\w*|(Encrypt|Decrypt|Replace)File[AW]?|FileCreateSymLink|Create\w*|Delete\w*|Append\w*|Write\w*|' +
    'Copy|Move|Replace|Encrypt|Decrypt|Open|Do(Copy|Move|Delete|Create|Set)\w*|WalkThrough\w*)\s*\(' +
    '|\b(TFileStream|T\w*Writer)\s*\.\s*Create\s*\((?![^;]*\bfmOpenRead\b)';
  CFileMember = '\b(TFile|TDirectory|TPath)\s*\.\s*([A-Za-z_]\w*)';
  CWriter     = '\bTStreamWriter\b|(?<![\w.])(Rewrite|Append|Write|Writeln|BlockWrite|Truncate|Erase|Rename|Flush)\s*\(' +
    '|\b(DeleteFile[AW]?|RenameFile|CreateDir|ForceDirectories|RemoveDir|FileCreate|FileWrite|FileTruncate|FileSetDate|' +
    'FileSetAttr|FileSetReadOnly|CopyFile(Ex)?[AW]?|MoveFile(Ex)?[AW]?|CreateDirectory[AW]?|RemoveDirectory[AW]?|' +
    'MkDir|RmDir|ChDir|SetCurrentDir)\s*\(';
var
  InBrace: Boolean;
  InParen: Boolean;
begin
  { No source text or no body range proves nothing: the touch stays a write. }
  if (AImplStart <= 0) or (AImplEnd > Length(ALines)) then Exit(False);
  var RxWriter: TRegEx:= TRegEx.Create(CWriter, [roIgnoreCase]);
  var RxMember: TRegEx:= TRegEx.Create(CFileMember, [roIgnoreCase]);
  var RxOwn   : TRegEx:= TRegEx.Create(COwnWriter, [roIgnoreCase]);
  InBrace:= False;
  InParen:= False;
  Result:= True;
  var IsOwn: Boolean:= False;
  for var I: Integer:= AImplStart to AImplEnd do
  begin
    var S: string:= StripCommentsAndStrings(ALines[I - 1], InBrace, InParen);
    if I = AImplStart then S:= WithoutHeading(S, IsOwn);
    if RxWriter.IsMatch(S) or (IsOwn and RxOwn.IsMatch(S)) then Exit(False);
    for var M: TMatch in RxMember.Matches(S) do
      if not FileMemberIsQuery(M.Groups[1].Value, M.Groups[2].Value) then Exit(False);
  end;
end;

{ 2.9 RESOLVE29: ARoutine never assigns AField itself (`FMap:= ..`): what it writes are entries. }
function FillsByIndexOnly(const AField: string; const ALines: TArray<string>; const ARoutine: TSymbol): Boolean;
begin
  Result:= InRange(ARoutine.ImplStartLine, 1, Length(ALines)) and (ARoutine.ImplEndLine <= Length(ALines));
  var RxAssign: TRegEx:= TRegEx.Create('\b' + AField + '\s*:=', [roIgnoreCase]);
  if Result then
    for var I: Integer:= ARoutine.ImplStartLine to ARoutine.ImplEndLine do
      if RxAssign.IsMatch(ALines[I - 1]) then Exit(False);
end;

procedure TPurityRun.ApplyFacts(AIndex: Integer; const ALines: TArray<string>; const AFacts: TSymbolFacts;
  var ASum: TEffectSummary; var AChanged: Boolean);
var
  Names  : TArray<string>;
  Capped : Boolean;
  Witness: string;
  Decl   : string;
  K      : Integer;
begin
  { PURITYG24B: a read is external input, not a write of global state. A file-system touch whose body only queries
    and reads files (FileTouchIsReadOnly), and a SQL read, add `?` (not proven free: the answer depends on the
    outside world) with a `reads ...` witness, never `g`. A file write, the registry, the network and a transaction
    verb stay `g`. The model has no separate I/O flag; `?` keeps the routine out of every effect-free proof. }
  if AFacts.Touches <> '' then
  begin
    var R: TSymbol:= FRoutines[AIndex];
    if SameText(AFacts.Touches, CTouchFileOnly) and FileTouchIsReadOnly(ALines, R.ImplStartLine, R.ImplEndLine) then
      ASum.AddFlag(efUnknown, WITNESS_FILE_READ, AChanged)
    else
      ASum.AddFlag(efGlobal, TouchesWitness(AFacts.Touches), AChanged);
  end;
  { 2.1 N29: the stored table lists are uncapped; the witness keeps the cap of 8 }
  if AFacts.SqlWrites <> '' then
    ASum.AddFlag(efGlobal, 'writes SQL ' + SqlTablesDisplay(AFacts.SqlWrites), AChanged);
  if AFacts.SqlReads <> '' then
    ASum.AddFlag(efUnknown, 'reads SQL ' + SqlTablesDisplay(AFacts.SqlReads), AChanged);
  if AFacts.WritesFields <> '' then
  begin
    { The same display grammar as mutates_params (', '-joined, capped with
      ' (+N more)'); only the first name is needed for the witness. }
    Names:= ParseMutatedParamNames(AFacts.WritesFields, Capped);
    { PURITYLAZY25: a field the routine only creates on first use is a memo of its own storage. A capped list
      may hide a field the check never sees: every name keeps scoring then. }
    var Kept: TArray<string>:= if Capped then Names else KeepEagerFields(AIndex, ALines, Names);
    { 2.9 RESOLVE29: `FMap[K]:= V` that fills the routine's own dictionary of answers }
    var Written: TArray<string>:= Kept;
    Kept:= nil;
    for var N: string in Written do
      if (not Capped) and IsMemoField(AIndex, N, ALines) and FillsByIndexOnly(N, ALines, FRoutines[AIndex]) then
        ASum.AddFlag(efUnknown, 'fills ' + N + WITNESS_MAYBE_CACHE, AChanged)
      else
        Kept:= Kept + [N];
    if (Length(Names) = 0) or (Length(Kept) > 0) then
    begin
      Witness:= 'writes field ' + (if Length(Kept) > 0 then Kept[0] else AFacts.WritesFields);
      if Length(Kept) > 0 then
      begin
        Decl:= DeclaringAncestorOfField(FCtx[AIndex].ClassId, Kept[0]);
        if Decl <> '' then Witness:= Witness + ' (declared on ' + Decl + ')';
      end;
      ASum.AddFlag(efSelfFields, Witness, AChanged);
    end;
  end;
  if AFacts.MutatesParams <> '' then
  begin
    Names:= ParseMutatedParamNames(AFacts.MutatesParams, Capped);
    if Capped then ASum.AddFlag(efUnknown, WITNESS_MUTATES_CAPPED, AChanged);
    for var Name in Names do
      { Ordinals come from the routine's OWN param rows, so k < ParamCount by
        construction (spec 3.3 / P3); a name the table does not know cannot be
        placed and is unknown. }
      if FCtx[AIndex].Params.TryGetValue(LowerKey(Name), K) then
      begin
        if not IsByValueScalarParam(FRoutines[AIndex].Signature, K) then
          ASum.AddParam(K, 'writes through parameter #' + IntToStr(K) + ' (' + Name + ')', AChanged);
      end
      else
        ASum.AddFlag(efUnknown, 'writes through parameter ' + Name + ' (not in the parameter table)', AChanged);
  end;
end;

{ A bare `inherited;` calls the ancestor's implementation of THIS method with
  the same arguments: the first resolved, non-interface ancestor that declares
  a routine of the same name is the callee; Self is the receiver; each of the
  caller's parameters is passed in its own position. }
procedure TPurityRun.AddInheritedUse(AIndex: Integer; var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
var
  R     : TSymbol;
  S     : TSymbol;
  Target: Int64;
  U     : TCalleeUse;
begin
  R:= FRoutines[AIndex];
  Target:= 0;
  if FCtx[AIndex].ClassId <> 0 then
    for var Anc in AncestorsOf(FCtx[AIndex].ClassId) do
      if Anc.Resolved and (Anc.Kind <> ANCESTOR_INTERFACE) then
      begin
        S:= FStore.FindChildSymbolByName(Anc.SymbolId, R.Name);
        if (S.Id > 0) and (S.Kind in ROUTINE_KINDS) then
        begin
          Target:= S.Id;
          Break;
        end;
      end;
  if Target = 0 then
  begin
    ASum.AddFlag(efUnknown, WITNESS_INHERITED_OUT, AChanged);
    Exit;
  end;
  U:= Default(TCalleeUse);
  U.Name:= WORD_INHERITED + ' ' + R.Name;
  if not FIndexOf.ContainsKey(Target) then
  begin
    ASum.AddFlag(efUnknown, 'calls ' + U.Name + ' (' + WITNESS_NO_FACTS + ')', AChanged);
    Exit;
  end;
  U.TargetId:= Target;
  U.Receiver:= SelfReceiver;
  U.FileId:= R.FileId;
  U.ArgsLexed:= True;
  U.ArgsKnown:= True;
  SetLength(U.Args, Length(FCtx[AIndex].ParamNames));
  for var K:= 0 to High(U.Args) do
  begin
    U.Args[K]:= Default(TArgInfo);
    U.Args[K].Cls:= acParam;
    U.Args[K].ParamOrdinal:= K;
    U.Args[K].RootName:= FCtx[AIndex].ParamNames[K];
    U.Args[K].Text:= FCtx[AIndex].ParamNames[K];
  end;
  AUses.Add(U);
end;

{ Ruling 8: a local whose value escapes (assigned away, address taken, or
  passed to a call this DB cannot see into -- Addr included, T2-ii) is never
  classed as a non-escaping local afterwards. }
procedure TPurityRun.CollectEscapes(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
var
  Calls : TList<TReference>;
  Inside: Boolean;
  CIdx  : Integer;
  Line  : string;
begin
  Calls:= TList<TReference>.Create;
  try
    for var R in ARefs do
      if R.Kind = REF_KIND_CALL then Calls.Add(R);
    for var R in ARefs do
    begin
      if R.Kind <> REF_KIND_READ then Continue;
      if not FCtx[AIndex].Locals.ContainsKey(LowerKey(R.NameText)) then Continue;
      if (R.StartLine < 1) or (R.StartLine > Length(ALines)) then Continue;
      Line:= ALines[R.StartLine - 1];
      if ReadEscapesOnLine(Line, R.StartCol, Length(R.NameText), Inside) then
      begin
        MarkEscaping(AIndex, R.NameText);
        Continue;
      end;
      if not Inside then Continue;
      CIdx:= EnclosingCall(Line, R.StartCol, Calls, R.StartLine);
      if CIdx < 0 then Continue;
      if SameText(Calls[CIdx].NameText, NAME_ADDR) then
        MarkEscaping(AIndex, R.NameText)
      else if not IsBound(Calls[CIdx]) then
      begin
        var B: TEffectSummary;
        if not (IsPurityAxiom(Calls[CIdx].NameText) or BuiltinSummary(Calls[CIdx].NameText, B)) or
           not CallsIntrinsic(FCtx[AIndex].ClassId, Calls[CIdx], ALines) then MarkEscaping(AIndex, R.NameText);
      end;
    end;
  finally
    Calls.Free;
  end;
end;

{ D12 (resolver 1.8.0-alpha). Pascal lets a function assign its result through
  its OWN NAME -- `Greater:= X > Y;` is `Result:= X > Y;` -- and a nested
  routine may assign the result of the function around it the same way. Such a
  write lands in a frame the routine owns (or, for a nested routine, in the
  enclosing frame, exactly like an outer local), so it is not an effect. It was
  scored `g`: 34 routines on ORM3 CLIENT, and all 4 assert-with-side-effect
  findings there. Only a FUNCTION or METHOD name counts: a procedure's name is
  not assignable, so a match there cannot be this shape. The caller has already
  let a local, a parameter or a field of that name win. }
function TPurityRun.IsResultByName(AIndex: Integer; const AKey: string): Boolean;
var
  S: TSymbol;
begin
  Result:= False;
  S:= FRoutines[AIndex];
  while (S.Id > 0) and (S.Kind in ROUTINE_KINDS) do
  begin
    if (S.Kind in [skFunction, skMethod]) and (LowerKey(S.Name) = AKey) then Exit(True);
    S:= SymbolById(S.ParentId);
  end;
end;

{ PURITYNESTED25: a nested routine writing a BY-VALUE parameter of a routine around it writes the enclosing
  frame, exactly like an outer local (System.SysUtils FloatToDecimal.CurrToDecimal writes the outer Decimals):
  no effect for the nested routine, none for the outer routine's callers. The nearest enclosing routine that
  declares the name decides; a `var` / `out` parameter there (IsVarOrOutParam) reaches the outer routine's
  caller and keeps scoring as before. The caller has already let the nested routine's own locals, params and
  the merged enclosing locals win. }
function TPurityRun.IsEnclosingFrameParam(AIndex: Integer; const AKey: string): Boolean;
var
  Up : TSymbol;
  Map: TParamMap;
  K  : Integer;
begin
  Up:= SymbolById(FRoutines[AIndex].ParentId);
  while (Up.Id > 0) and (Up.Kind in ROUTINE_KINDS) do
  begin
    if FParamsOf.TryGetValue(Up.Id, Map) and Map.TryGetValue(AKey, K) then Exit(not IsVarOrOutParam(Up.Signature, K));
    Up:= SymbolById(Up.ParentId);
  end;
  Result:= False;
end;

{ EXTR27: `L:= X` with `L: T absolute Y` writes Y. }
procedure TPurityRun.OverlaidWrite(AIndex: Integer; const AName, ATarget: string; var ASum: TEffectSummary; var AChanged: Boolean);
begin
  var Place: TArgInfo:= ClassifyVariable(AIndex, ATarget);
  if (Place.Cls = acLocal) and not Place.IsOuter then Exit;
  var Witness: string:= 'writes ' + AName + ' (absolute ' + ATarget + ')';
  case Place.Cls of
    acLocal      : ASum.AddFlag(efOuterFrame, Witness, AChanged);
    acSelfOrField: ASum.AddFlag(efSelfFields, Witness, AChanged);
    acParam      : ASum.AddParam(Place.ParamOrdinal, Witness, AChanged);
  else
    ASum.AddFlag(efGlobal, Witness, AChanged);
  end;
end;

procedure TPurityRun.NonLocalWrite(AIndex: Integer; const ARef: TReference; var ASum: TEffectSummary; var AChanged: Boolean);
var
  Key: string;
begin
  if Trim(ARef.ReceiverText) <> '' then
  begin
    { PURITYLAZY25: filling the object a lazy creation block just built writes nothing of the caller's }
    if not LazyMemberWrite(ARef) then
      MemberWrite(AIndex, ARef.ReceiverText, ARef.NameText, ASum, AChanged);
    Exit;
  end;
  Key:= LowerKey(ARef.NameText);
  if Key = NAME_RESULT then
  begin
    { a nested procedure has no Result of its own }
    if FCtx[AIndex].Nested and (FRoutines[AIndex].Kind = skProcedure) then
      ASum.AddFlag(efOuterFrame, 'writes ' + ARef.NameText + WITNESS_OUTER_FRAME, AChanged);
    Exit;
  end;
  var Target: string;
  if FOverlaid.TryGetValue(NameKey(FRoutines[AIndex].Id, Key), Target) then
  begin
    OverlaidWrite(AIndex, ARef.NameText, Target, ASum, AChanged);
    Exit;
  end;
  if FCtx[AIndex].OwnLocals.ContainsKey(Key) or FCtx[AIndex].Params.ContainsKey(Key) then Exit;
  var IsOwnResult: Boolean:= SameText(FRoutines[AIndex].Name, ARef.NameText);
  if FCtx[AIndex].Nested and not IsOwnResult and
     (FCtx[AIndex].Locals.ContainsKey(Key) or IsResultByName(AIndex, Key) or IsEnclosingFrameParam(AIndex, Key)) then
  begin
    ASum.AddFlag(efOuterFrame, 'writes ' + ARef.NameText + WITNESS_OUTER_FRAME, AChanged);
    Exit;
  end;
  if FCtx[AIndex].Fields.ContainsKey(Key) or IsResultByName(AIndex, Key) then Exit;
  if FCtx[AIndex].Props.ContainsKey(Key) then
  begin
    ASum.AddFlag(efUnknown, 'writes property ' + ARef.NameText + ' (setter not followed)', AChanged);
    Exit;
  end;
  { PURITYG24: a routine-private memo cache (CollectMemoStatics) is the routine's own state, not global state. }
  if (ARef.SymbolId > 0) and FMemoIds.ContainsKey(ARef.SymbolId) then Exit;
  ASum.AddFlag(efGlobal, 'writes ' + ARef.NameText + ' (non-local)', AChanged);
end;

{ PURITYLAZY25: the lowercase root of a receiver / argument text, `Self.` dropped: `Self.FMap.Items` -> 'fmap'. }
function LazyRootKey(const AText: string): string;
const
  CSelfDot = 'self.';
begin
  Result:= LowerCase(Trim(AText));
  if StartsStr(CSelfDot, Result) then Result:= Copy(Result, Length(CSelfDot) + 1, MaxInt);
  for var I: Integer:= 1 to Length(Result) do
    if not CharInSet(Result[I], ['a'..'z', '0'..'9', '_']) then Exit(Copy(Result, 1, I - 1));
end;

{ PURITYLAZY25: ANames (the routine's written fields) without the ones it only creates on first use
  (LazyBackingRegion over the routine's own implementation); each of those is recorded in FLazyRegions with its
  creation block. A name that is not an instance field of the routine's class (a class var, a global spelled
  like a field) is always kept.
  PURITYMEMO25: so are the fields it fills under a sentinel test of the same field (MemoSentinelRegion: a tri-state
  probe, a sentinel constant, a tried flag), recorded in FLazyRegions too (the Self.FX spelling); and the companion
  of a tried flag (AssignedOnlyInRegion: assigned only in the flag's block), which is NOT recorded, so a call on it
  in the block keeps its effect. }
function TPurityRun.KeepEagerFields(AIndex: Integer; const ALines: TArray<string>; const ANames: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var R: TSymbol:= FRoutines[AIndex];
  var Tried: TArray<TPair<Integer, Integer>>:= nil;
  var Rest: TArray<string>:= nil;
  for var N: string in ANames do
  begin
    var F, L: Integer;
    var IsTried: Boolean;
    if not FCtx[AIndex].Fields.ContainsKey(LowerKey(N)) then Rest:= Rest + [N]
    else if LazyBackingRegion(ALines, R.ImplStartLine, R.ImplEndLine, N, F, L) then
      FLazyRegions.AddOrSetValue(LazyRootKey(N), TPair<Integer, Integer>.Create(F, L))
    else if MemoSentinelRegion(ALines, R.ImplStartLine, R.ImplEndLine, N, F, L, IsTried) then
    begin
      FLazyRegions.AddOrSetValue(LazyRootKey(N), TPair<Integer, Integer>.Create(F, L));
      if IsTried then Tried:= Tried + [TPair<Integer, Integer>.Create(F, L)];
    end
    else
      Rest:= Rest + [N];
  end;
  for var N: string in Rest do
  begin
    var Companion: Boolean:= False;
    if FCtx[AIndex].Fields.ContainsKey(LowerKey(N)) then
      for var T: TPair<Integer, Integer> in Tried do
        Companion:= Companion or AssignedOnlyInRegion(ALines, R.ImplStartLine, R.ImplEndLine, N, T.Key, T.Value);
    if not Companion then Result:= Result + [N];
  end;
end;

{ PURITYMEMO25: the unit-level variables of the routine's own implementation section that it fills under a
  sentinel test of the same variable -- a lazy singleton `if GReg = nil then GReg:= TReg.Create` (LazyBackingRegion),
  a tri-state / sentinel-constant probe or a tried flag (MemoSentinelRegion), and a tried flag's companion
  (AssignedOnlyInRegion) -- join FMemoIds: their write establishes a cached value, it is not global state.
  PURITYFILEAGE26: so does an imported routine's address bound on first use (IsLazyImportBinding). An
  interface-section variable (another unit can read or reset it), a class var, a variable of another unit and
  every other write in the block keep 'g'. }
{ PURITYMEMO25: the bare write ARef names a unit-level variable declared in the implementation section of the routine's
  own file, not shadowed by a local, parameter or field. }
function TPurityRun.IsOwnImplGlobal(AIndex: Integer; const ARef: TReference): Boolean;
begin
  var Key: string:= LowerKey(ARef.NameText);
  if FCtx[AIndex].Locals.ContainsKey(Key) or FCtx[AIndex].Params.ContainsKey(Key) or
     FCtx[AIndex].Fields.ContainsKey(Key) then Exit(False);
  var S: TSymbol:= SymbolById(ARef.SymbolId);
  if (S.Kind <> skVarDecl) or (S.FileId <> FRoutines[AIndex].FileId) or not SameText(S.Section, 'implementation') then
    Exit(False);
  var Parent: TSymbol:= SymbolById(S.ParentId);
  Result:= Parent.Kind in [skUnit, skProgram, skPackage];
end;

procedure TPurityRun.CollectSentinelGlobals(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
begin
  var R: TSymbol:= FRoutines[AIndex];
  var Seen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var Pending: TList<TReference>:= TList<TReference>.Create;
  try
    var Tried: TArray<TPair<Integer, Integer>>:= nil;
    for var Ref: TReference in ARefs do
    begin
      var Fresh: Boolean:= (Ref.Kind = REF_KIND_WRITE) and (Ref.SymbolId > 0) and (Trim(Ref.ReceiverText) = '') and
        not Seen.ContainsKey(Ref.SymbolId);
      if Fresh then Seen.Add(Ref.SymbolId, True);
      var Own: Boolean:= False;
      if Fresh then Own:= IsOwnImplGlobal(AIndex, Ref);
      if not Own then Continue;
      var F, L: Integer;
      var IsTried: Boolean:= False;
      if LazyBackingRegion(ALines, R.ImplStartLine, R.ImplEndLine, Ref.NameText, F, L) or
         MemoSentinelRegion(ALines, R.ImplStartLine, R.ImplEndLine, Ref.NameText, F, L, IsTried) or
         IsLazyImportBinding(ALines, R.ImplStartLine, R.ImplEndLine, Ref.NameText) then
      begin
        FMemoIds.AddOrSetValue(Ref.SymbolId, True);
        if IsTried then Tried:= Tried + [TPair<Integer, Integer>.Create(F, L)];
      end
      else
        Pending.Add(Ref);
    end;
    for var Ref: TReference in Pending do
      for var T: TPair<Integer, Integer> in Tried do
        if AssignedOnlyInRegion(ALines, R.ImplStartLine, R.ImplEndLine, Ref.NameText, T.Key, T.Value) then
          FMemoIds.AddOrSetValue(Ref.SymbolId, True);
  finally
    Pending.Free;
    Seen.Free;
  end;
end;

{ PURITYLAZY25: True when AText's root is a lazily created own field of the routine being scanned and ALine lies in
  that field's creation block. }
function TPurityRun.InLazyRegion(const AText: string; ALine: Integer): Boolean;
begin
  var Region: TPair<Integer, Integer>;
  Result:= (FLazyRegions.Count > 0) and FLazyRegions.TryGetValue(LazyRootKey(AText), Region) and
    InRange(ALine, Region.Key, Region.Value);
end;

{ PURITYLAZY25: a field written as `Self.FX:= ..` is no writes_fields entry (it is a member write on Self), so its
  lazy creation is looked for among the routine's write refs too. }
procedure TPurityRun.AddSelfLazyFields(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
begin
  var R: TSymbol:= FRoutines[AIndex];
  for var Ref: TReference in ARefs do
  begin
    var Key: string:= LazyRootKey(Ref.NameText);
    if (Ref.Kind <> REF_KIND_WRITE) or not SameText(Trim(Ref.ReceiverText), NAME_SELF) or FLazyRegions.ContainsKey(Key) or
       not FCtx[AIndex].Fields.ContainsKey(Key) then Continue;
    var F, L: Integer;
    if LazyBackingRegion(ALines, R.ImplStartLine, R.ImplEndLine, Ref.NameText, F, L) then
      FLazyRegions.Add(Key, TPair<Integer, Integer>.Create(F, L));
  end;
end;

{ INT25: a bare write to an instance field declared in a plain `var` section of the class (IsInstanceVar) is the
  routine's own state, 's'. The writes_fields fact lists skField members only, so ApplyFacts never sees it, and
  NonLocalWrite leaves every name of the field set to ApplyFacts: without this step such a method was proven
  effect-free. The memo exemptions of KeepEagerFields apply as they do to any other field. }
procedure TPurityRun.AddVarFieldWrites(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>;
  var ASum: TEffectSummary; var AChanged: Boolean);
begin
  var Names: TArray<string>:= nil;
  for var Ref: TReference in ARefs do
  begin
    var Key: string:= LowerKey(Ref.NameText);
    if (Ref.Kind <> REF_KIND_WRITE) or (Trim(Ref.ReceiverText) <> '') or not FCtx[AIndex].Fields.ContainsKey(Key) or
       FCtx[AIndex].Locals.ContainsKey(Key) or FCtx[AIndex].Params.ContainsKey(Key) then Continue;
    if (SymbolById(Ref.SymbolId).Kind = skVarDecl) and not MatchText(Ref.NameText, Names) then Names:= Names + [Ref.NameText];
  end;
  if Length(Names) = 0 then Exit;
  Names:= KeepEagerFields(AIndex, ALines, Names);
  if Length(Names) > 0 then ASum.AddFlag(efSelfFields, 'writes field ' + Names[0], AChanged);
end;

{ PURITYLAZY25: True when the member write ARef lands in a lazy creation block on the new object (FX.Prop:= V) or is
  the creation itself spelled Self.FX:= TX.Create. }
function TPurityRun.LazyMemberWrite(const ARef: TReference): Boolean;
begin
  Result:= InLazyRegion(ARef.ReceiverText, ARef.StartLine) or
    (SameText(Trim(ARef.ReceiverText), NAME_SELF) and InLazyRegion(ARef.NameText, ARef.StartLine));
end;

{ PURITYLAZY25: a call inside a lazy creation block whose receiver is the field being created works on the new
  object: its own-field writes reach nothing of the caller's (the receiver is classed like a non-escaping local).
  Its arguments are classed at first need (LexUse), so the block's fields are kept on the use for that. }
procedure TPurityRun.LocaliseLazyUses(AUses: TList<TCalleeUse>);
begin
  if FLazyRegions.Count = 0 then Exit;
  for var I: Integer:= 0 to AUses.Count - 1 do
  begin
    var U: TCalleeUse:= AUses[I];
    for var Pair: TPair<string, TPair<Integer, Integer>> in FLazyRegions do
      if (U.Line > 0) and InRange(U.Line, Pair.Value.Key, Pair.Value.Value) then U.LazyArgs:= U.LazyArgs + [Pair.Key];
    if Length(U.LazyArgs) > 0 then
    begin
      if (U.Receiver.Cls = acSelfOrField) and InLazyRegion(U.Receiver.Text, U.Line) then U.Receiver.Cls:= acLocal;
      AUses[I]:= U;
    end;
  end;
end;

{ The 1-based column of the ')' that closes the '(' at AOpen on one masked line; 0 when it does not close there. }
function CloseParenAt(const AText: string; AOpen: Integer): Integer;
begin
  Result:= 0;
  var Depth: Integer:= 0;
  for var K: Integer:= AOpen to Length(AText) do
  begin
    if AText[K] = '(' then Inc(Depth)
    else if AText[K] = ')' then Dec(Depth);
    if Depth = 0 then Exit(K);
  end;
end;

{ The 1-based columns of the parentheses of a `then Exit(..)` on one masked line; False when the line has none. A
  line-local test: `if C then` on one line and `Exit(V)` on the next is not seen (incomplete, never unsound). }
function ThenExitParens(const AMasked: string; out AOpen, AClose: Integer): Boolean;
const
  CThen = 'then';
  CExit = 'exit';
begin
  AOpen:= 0;
  AClose:= 0;
  var Lower: string:= LowerCase(AMasked);
  var P: Integer:= Pos(CThen, Lower);
  while P > 0 do
  begin
    var Q: Integer:= P + Length(CThen);
    var WordStart: Boolean:= (P = 1) or not CharInSet(Lower[P - 1], ['a'..'z', '0'..'9', '_']);
    while (Q <= Length(Lower)) and (Lower[Q] = ' ') do Inc(Q);
    var O: Integer:= Q + Length(CExit);
    while (O <= Length(Lower)) and (Lower[O] = ' ') do Inc(O);
    if WordStart and (Q > P + Length(CThen)) and (Copy(Lower, Q, Length(CExit)) = CExit) and
       (O <= Length(Lower)) and (Lower[O] = '(') then
    begin
      AClose:= CloseParenAt(Lower, O);
      AOpen:= if AClose > 0 then O else 0;
      Exit(AClose > 0);   { unbalanced on this line: not judged }
    end;
    P:= PosEx(CThen, Lower, P + 1);
  end;
  Result:= False;
end;

{ PURITYG24. TreeSitter.ListsOf keeps a per-thread "last tree" memo -- three threadvars that only ListsOf reads or
  writes, consulted by `if (TLastTree = ATree) and .. then Exit(TNodeLists(TLastLists));` before they are refilled.
  Each write scored `g`, and every TTSNode helper above it (NamedChild, Parent, Child, Strip ...) inherited it: 1288
  of 1824 side-effect-in-short-circuit hits on DL itself. A variable is this routine's PRIVATE MEMO CACHE when
    * it is a unit-level THREADVAR (PURITYG24C: a plain var is shared by every thread, so a memo in it is global
      state and a miss path with an unproven call must still fire, v230tsfacts23) declared in the IMPLEMENTATION section of the routine's own file (so no other
      unit can name it); THREADVARFLAG25: "threadvar" is symbols.directives = VAR_DIRECTIVE_THREADVAR, set by the
      indexer from the parse tree,
    * every reference to it in that file lies in this one routine (FRefOwner; a nested routine counts as another
      routine), and
    * the routine reads it on a cache-hit line `.. then Exit(<expr>)` whose Exit value reads one of its private
      variables (a hit returns the cached value), on a line before the variable's first write here.
  Its writes are then the routine's own state, observable only through the routine's next call, which returns the
  value it cached. A private counter whose early exit returns a literal (`if G > N then Exit(False); G:= G + 1`), a
  variable another routine reads, and an interface-section variable all stay `g`. }
procedure TPurityRun.CollectMemoStatics(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>);
begin
  FMemoIds.Clear;
  var Me: Int64:= FRoutines[AIndex].Id;
  var Priv: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;   { private id -> first write line, MaxInt = none }
  var HitLines: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
  try
    for var R in ARefs do
    begin
      if (R.SymbolId <= 0) or ((R.Kind <> REF_KIND_READ) and (R.Kind <> REF_KIND_WRITE)) then Continue;
      var Own: Int64;
      var First: Integer;
      var Known: Boolean:= Priv.TryGetValue(R.SymbolId, First);
      if (not Known) and FRefOwner.TryGetValue(R.SymbolId, Own) and (Own = Me) then
      begin
        var S: TSymbol:= SymbolById(R.SymbolId);
        Known:= (S.Kind = skVarDecl) and (S.FileId = FRoutines[AIndex].FileId) and SameText(S.Section, 'implementation') and
          (SymbolById(S.ParentId).Kind in [skUnit, skProgram, skPackage]) and  // dl:ok side-effect-in-short-circuit@fca3 -- REVIEWED 2026-12-23 INT25: the only effect is the resolver's own symbol cache; the answer does not depend on evaluation order
          { THREADVARFLAG25: the indexer's threadvar flag, not a scan of the source text }
          SameText(S.Directives, VAR_DIRECTIVE_THREADVAR);
        First:= MaxInt;
        if Known then Priv.Add(R.SymbolId, First);
      end;
      if Known and (R.Kind = REF_KIND_WRITE) and (R.StartLine < First) then Priv[R.SymbolId]:= R.StartLine;
    end;
    if Priv.Count = 0 then Exit;
    { A hit line: `then Exit(..)` whose parentheses hold a read of a private variable. }
    for var R in ARefs do
    begin
      if (R.Kind <> REF_KIND_READ) or not Priv.ContainsKey(R.SymbolId) or HitLines.ContainsKey(R.StartLine) then Continue;
      if (R.StartLine < 1) or (R.StartLine > Length(ALines)) then Continue;
      var O, C: Integer;
      if ThenExitParens(MaskLinePreservingColumns(ALines[R.StartLine - 1]), O, C) and (R.StartCol > O) and (R.StartCol < C) then
        HitLines.Add(R.StartLine, True);
    end;
    for var R in ARefs do
      if (R.Kind = REF_KIND_READ) and HitLines.ContainsKey(R.StartLine) and Priv.ContainsKey(R.SymbolId) and
         (R.StartLine < Priv[R.SymbolId]) then
        FMemoIds.AddOrSetValue(R.SymbolId, True);
  finally
    HitLines.Free;
    Priv.Free;
  end;
end;

{ EXTR27: the call ARef of AQName is a BoolToStr that cannot touch the lists of the true / false words: it has no effect. }
function IsPlainWordCall(const AQName: string; const ARef: TReference; const ALines: TArray<string>): Boolean;
begin
  if not EndsText('.BoolToStr', AQName) then Exit(False);
  var Args: TArray<string>;
  Result:= LexCallArguments(ALines, ARef.StartLine, ARef.StartCol + Length(ARef.NameText), Args);
  if Result then Result:= IsPlainBoolToStr(AQName, Args);
end;

{ 2.9 RESOLVE29: AField is a field of the routine's own object and holds the dictionary the routine keeps its answers in
  (IsMemoLookup). The verdict on a field is kept for the rest of the routine. }
function TPurityRun.IsMemoField(AIndex: Integer; const AField: string; const ALines: TArray<string>): Boolean;
begin
  var Key: string:= LowerKey(AField);
  if not FCtx[AIndex].Fields.ContainsKey(Key) or FCtx[AIndex].Locals.ContainsKey(Key) or
     FCtx[AIndex].Params.ContainsKey(Key) then Exit(False);
  if FMemoLookups.TryGetValue(Key, Result) then Exit;
  Result:= IsMemoLookup(ALines, FRoutines[AIndex].ImplStartLine, FRoutines[AIndex].ImplEndLine, Key);
  FMemoLookups.Add(Key, Result);
end;

{ 2.9 RESOLVE29: the call ARef changes such a dictionary. }
function TPurityRun.IsMemoFillCall(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>): Boolean;
const
  CFills: array[0..3] of string = ('Add', 'AddOrSetValue', 'Clear', 'SetItem');
begin
  if not MatchText(ARef.NameText, CFills) then Exit(False);
  var Key: string:= LazyRootKey(ARef.ReceiverText);
  Result:= (Key <> '') and MatchText(StringReplace(ARef.ReceiverText, ' ', '', [rfReplaceAll]), [Key, NAME_SELF + '.' + Key]) and
    IsMemoField(AIndex, Key, ALines);
end;

{ A call ref (or a paren-less member-access ref) bound by call_edges. }
procedure TPurityRun.BoundCall(AIndex: Integer; const ARef: TReference; ATargetId: Int64; const ALines: TArray<string>;
  var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
var
  T    : TSymbol;
  IsInh: Boolean;
  U    : TCalleeUse;
begin
  T:= SymbolById(ATargetId);
  if T.Kind in CAST_KINDS then Exit;   { TFoo(X): a cast, not a call }
  if IsPlainWordCall(T.QualifiedName, ARef, ALines) then Exit;
  if (T.Kind not in ROUTINE_KINDS) then
  begin
    ASum.AddFlag(efUnknown, 'calls ' + ARef.NameText + ' (' + WITNESS_NOT_ROUTINE + ')', AChanged);
    Exit;
  end;
  IsInh:= PrecededByInherited(ALines, ARef);
  if (not IsInh) and (T.IsVirtual or (SymbolById(T.ParentId).Kind = skInterface)) then
  begin
    ASum.AddFlag(efUnknown, 'calls ' + T.Name + ' (' + WITNESS_VIRTUAL + ')', AChanged);
    Exit;
  end;
  if not FIndexOf.ContainsKey(T.Id) then
  begin
    ASum.AddFlag(efUnknown, 'calls ' + T.Name + ' (' + WITNESS_NO_FACTS + ')', AChanged);
    Exit;
  end;
  U:= Default(TCalleeUse);
  U.TargetId:= T.Id;
  U.Name:= (if IsInh then WORD_INHERITED + ' ' else '') + ARef.NameText;
  U.Receiver:= ReceiverOf(AIndex, ARef.ReceiverText, T, IsInh);
  U.FileId:= FRoutines[AIndex].FileId;
  U.Line:= ARef.StartLine;
  U.ColAfter:= ARef.StartCol + Length(ARef.NameText);
  U.IsMemoFill:= IsMemoFillCall(AIndex, ARef, ALines);
  U.IsImplicit:= ARef.StartLine = 0;
  U.IsWordFill:= SameText(T.QualifiedName, 'System.SysUtils.VerifyBoolStrArray');
  var Owner: TSymbol:= SymbolById(T.ParentId);
  U.DropGlobal:= GlobalDropped(ARef, ALines, T.Kind = skConstructor,
    (Owner.Kind = skUnit) and SameText(Owner.Name, SYSTEM_UNIT), T.Name);
  AUses.Add(U);
end;

{ 2.8: a call bound by an edge. An 'ambiguous' edge is the resolver's best guess: the guess proves nothing about the
  other candidates. An overload set is judged as a whole (`DrawElement(DC, ..)` calls a sibling that is virtual and was
  taken for a recursion); a guess without siblings stays unproven. }
procedure TPurityRun.EdgeCall(AIndex: Integer; const ARef: TReference; const AEdge: TCallEdge; const ALines: TArray<string>;
  var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
begin
  BoundCall(AIndex, ARef, AEdge.TargetSymbolId, ALines, ASum, AChanged, AUses);
  if not SameText(AEdge.Confidence, CONFIDENCE_AMBIGUOUS) then Exit;
  var T: TSymbol:= SymbolById(AEdge.TargetSymbolId);
  if T.Kind in CAST_KINDS then Exit;
  var HasSibling: Boolean:= False;
  for var S: TSymbol in FStore.FindSymbolsByQualifiedName(T.QualifiedName) do
  begin
    if (S.Id = T.Id) or (S.ParentId <> T.ParentId) or (S.Kind not in ROUTINE_KINDS) then Continue;
    HasSibling:= True;
    BoundCall(AIndex, ARef, S.Id, ALines, ASum, AChanged, AUses);
  end;
  if not HasSibling then ASum.AddFlag(efUnknown, 'calls ' + ARef.NameText + ' (target not certain)', AChanged);
end;

{ 2.8: the type name of a declaration, lower case, without unit and type arguments; '' for a structured or anonymous type. }
function PlainTypeName(const AType: string): string;
const
  CStructured: array[0..7] of string = ('array', 'set', 'procedure', 'function', 'reference', 'packed', 'record', 'class');
begin
  Result:= LowerCase(Trim(AType));
  var Len: Integer:= 0;
  while (Len < Length(Result)) and CharInSet(Result[Len + 1], ['a'..'z', '0'..'9', '_', '.', '&']) do Inc(Len);
  SetLength(Result, Len);
  Result:= Copy(Result, Result.LastIndexOf('.') + 2, MaxInt);
  if MatchStr(Result, CStructured) then Result:= '';
end;

{ 2.8: the class operators the record type AType declares in this index. `A + B`, `R:= 5` and a managed record going out
  of scope run them, and no ref names them. A library record: LibOperatorsOf. }
function TPurityRun.OperatorsOf(const AType: string): TArray<Int64>;
begin
  var Name: string:= PlainTypeName(AType);
  if Name = '' then Exit(nil);
  if FOperatorsOf.TryGetValue(Name, Result) then Exit;
  Result:= nil;
  for var T: TSymbol in FStore.FindSymbolsByNameOfKinds(Name, [skRecord]) do
    for var Op: string in CLASS_OPERATORS do
      for var S: TSymbol in FStore.FindSymbolsByQualifiedName(T.QualifiedName + '.' + Op) do
      begin
        var Lines: TArray<string>;
        if (S.Kind in ROUTINE_KINDS) and (S.ParentId = T.Id) and LinesOf(S.FileId, Lines) and
           InRange(S.StartLine, 1, Length(Lines)) and ContainsText(Lines[S.StartLine - 1], 'operator') then Result:= Result + [S.Id];
      end;
  FOperatorsOf.Add(Name, Result);
end;

{ 2.9 W3-3: what the class operators of the LIBRARY record AType do, joined; empty for a type of this index, no record,
  or no library. A library parsed without bodies proves no '?', so it adds none. What an operator writes through its
  parameters is the operand the statement names itself, and is left to that statement. }
function TPurityRun.LibOperatorsOf(const AType: string): TEffectSummary;
begin
  Result:= Default(TEffectSummary);
  var Name: string:= PlainTypeName(AType);
  if (Name = '') or not Assigned(TPurityStage.LibraryEffects) then Exit;
  if FLibOperators.TryGetValue(Name, Result) then Exit;
  if FStore.FindSymbolsByNameOfKinds(Name, TYPE_KINDS) = nil then
    for var T: TSymbol in TPurityStage.LibraryEffects.FindSymbolsByNameOfKinds(Name, [skRecord]) do
      for var Op: string in CLASS_OPERATORS do
      begin
        var C: TLibCallee:= LibCallee(T.QualifiedName + '.' + Op);
        if not C.Usable then Continue;
        var Changed: Boolean:= False;
        for var Flag: TEffectFlag in C.Sum.Flags do
          if (Flag <> efUnknown) or C.IsDeep then Result.AddFlag(Flag, 'runs ' + T.Name + '.' + Op, Changed);
      end;
  FLibOperators.Add(Name, Result);
end;

{ 2.9 W3-3: AType is an array whose elements are functions without parameters, `array of function: Integer` or of a type
  declared so in this index: an element read as a value runs it. }
function TPurityRun.ElementIsFunction(const AType: string): Boolean;
const
  CMaxAliasDepth = 8;
  CTArray = 'tarray<';

  { The text behind a type name of this index; AText itself for anything else. }
  function Meaning(const AText: string): string;
  begin
    Result:= AText;
    if PlainTypeName(AText) <> '' then
      for var T: TSymbol in FStore.FindSymbolsByNameOfKinds(PlainTypeName(AText), [skTypeAlias]) do Result:= LowerCase(Trim(T.Signature));
  end;

begin
  Result:= False;
  var Text: string:= LowerCase(Trim(AType));
  for var Hop: Integer:= 1 to CMaxAliasDepth do
  begin
    var Element: string:= '';
    if Text.StartsWith(CTArray) and Text.EndsWith('>') then Element:= Copy(Text, Length(CTArray) + 1, Length(Text) - Length(CTArray) - 1)
    else if Text.StartsWith('array') then Element:= Copy(Text, Pos(' of ', Text) + Length(' of '), MaxInt);
    if Element <> '' then Exit(TRegEx.IsMatch(Meaning(Trim(Element)), '^function\s*(\(\s*\))?\s*:'));
    var Next: string:= Meaning(Text);
    if Next = Text then Exit;
    Text:= Next;
  end;
end;

{ 2.8: the declared type of what a read or member ref names; '' when it is not known or names no variable. }
function TPurityRun.DeclaredTypeOf(const ARef: TReference): string;
begin
  var Id: Int64:= ARef.SymbolId;
  var M: TCallEdge;
  if (ARef.Kind = REF_KIND_MEMBER) and FMembers.TryGetValue(ARef.Id, M) then Id:= M.TargetSymbolId;
  if Id <= 0 then Exit('');
  var S: TSymbol:= SymbolById(Id);
  var IsVariable: Boolean:= (S.Kind in FIELD_KINDS + [skVarDecl, skConstDecl, skProperty]) or
    (S.Kind.ToText = KIND_TEXT_PARAM) or (S.Kind.ToText = KIND_TEXT_LOCAL_VAR);
  { `Items[I]` of an indexed property is the property's own index }
  Result:= if IsVariable and not ContainsText(S.Directives, 'indexed') then S.Signature else '';
end;

{ 2.8: every record with class operators that the routine holds or touches may run them. }
procedure TPurityRun.AddOperatorUses(AIndex: Integer; ARefs: TList<TReference>; const ALines: TArray<string>;
  var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
begin
  var Seen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    var Types: TArray<string>:= nil;
    var R: TSymbol:= FRoutines[AIndex];
    var Tail: string:= Copy(R.Signature, R.Signature.LastIndexOf(')') + 2, MaxInt);
    if ContainsStr(Tail, ':') then Types:= [Copy(Tail, Pos(':', Tail) + 1, MaxInt)];
    for var N: string in FCtx[AIndex].OwnLocals.Keys do
    begin
      var Declared: string;
      if FFileTypes.TryGetValue(NameKey(R.Id, N), Declared) then Types:= Types + [Declared];
    end;
    for var N: string in FCtx[AIndex].ParamNames do
    begin
      var Declared: string;
      if FFileTypes.TryGetValue(NameKey(R.Id, N), Declared) then Types:= Types + [Declared];
    end;
    for var Ref: TReference in ARefs do
      if (Ref.Kind = REF_KIND_READ) or (Ref.Kind = REF_KIND_WRITE) or (Ref.Kind = REF_KIND_MEMBER) then
      begin
        var Declared: string:= DeclaredTypeOf(Ref);
        if (Declared <> '') and not MatchText(Declared, Types) then Types:= Types + [Declared];
      end;
    for var T: string in Types do
    begin
      var Lib: TEffectSummary:= LibOperatorsOf(T);
      for var Flag: TEffectFlag in Lib.Flags do ASum.AddFlag(Flag, Lib.Witness, AChanged);
    end;
    for var T: string in Types do
      for var Id: Int64 in OperatorsOf(T) do
        if Seen.TryAdd(Id, True) then
        begin
          var Site: TReference:= Default(TReference);
          Site.NameText:= PlainTypeName(T) + '.' + SymbolById(Id).Name;
          BoundCall(AIndex, Site, Id, ALines, ASum, AChanged, AUses);
        end;
  finally
    Seen.Free;
  end;
end;

{ 2.8: the method behind `read X` / `write X` (AWord) of property AProp of AClassId; 0 = none or a field, -1 = not found. }
function TPurityRun.AccessorOf(AClassId: Int64; const AProp: TSymbol; const AWord: string): Int64;
begin
  var Lines: TArray<string>;
  if not LinesOf(AProp.FileId, Lines) or not InRange(AProp.StartLine, 1, Length(Lines)) then Exit(-1);
  Lines:= Copy(Lines, AProp.StartLine - 1, Max(AProp.EndLine - AProp.StartLine, 0) + 1);
  for var I: Integer:= 0 to High(Lines) do Lines[I]:= MaskLinePreservingColumns(Lines[I]);
  var M: TMatch:= TRegEx.Match(string.Join(' ', Lines), '\b' + AWord + '\s+&?(\w+)', [roIgnoreCase]);
  if not M.Success then Exit(0);
  var S: TSymbol:= FStore.FindChildSymbolByName(AClassId, M.Groups[1].Value);
  if S.Id <= 0 then
    for var Anc: TTypeAncestor in AncestorsOf(AClassId) do
      if Anc.Resolved and (S.Id <= 0) then S:= FStore.FindChildSymbolByName(Anc.SymbolId, M.Groups[1].Value);
  if S.Id <= 0 then Exit(-1);
  Result:= if S.Kind in ROUTINE_KINDS then S.Id else 0;
end;

{ 2.8: the default array property of a declared type. An array, a string, a pointer or a number has none. }
function TPurityRun.DefaultPropOf(const AType: string; ADepth: Integer): TDefaultProp;
const
  CMaxAliasDepth = 8;
  CArrays: array[0..4] of string = ('tarray', 'tbytes', 'string', 'pchar', 'pbyte');
begin
  Result:= Default(TDefaultProp);
  Result.IsKnown:= True;
  var Name: string:= PlainTypeName(AType);
  if (Name = '') or StartsStr('^', Trim(AType)) or MatchStr(Name, CArrays) or IsPurityAxiom(Name) then Exit;
  if FDefaultProps.TryGetValue(Name, Result) then Exit;
  Result:= Default(TDefaultProp);
  var IsFound: Boolean:= False;
  for var T: TSymbol in FStore.FindSymbolsByNameOfKinds(Name, TYPE_KINDS) do
  begin
    IsFound:= True;
    if T.Kind = skTypeAlias then
    begin
      if ADepth < CMaxAliasDepth then Result:= DefaultPropOf(T.Signature, ADepth + 1);
      Continue;
    end;
    var Ids: TArray<Int64>:= [T.Id];
    Result.IsKnown:= True;
    for var Anc: TTypeAncestor in AncestorsOf(T.Id) do
      if Anc.Resolved then Ids:= Ids + [Anc.SymbolId]
      else if not SameText(Anc.Name, 'TObject') then Result.IsKnown:= False;
    for var Id: Int64 in Ids do
    begin
      var Prop: TSymbol:= Default(TSymbol);
      for var Kid: TSymbol in FStore.FindAllChildSymbols(Id) do
        if (Kid.Kind = skProperty) and ContainsText(Kid.Directives, 'indexed') and ContainsText(Kid.Directives, 'default') then Prop:= Kid;
      if Prop.Id <= 0 then Continue;
      Result.GetterId:= AccessorOf(Id, Prop, 'read');
      Result.SetterId:= AccessorOf(Id, Prop, 'write');
      Result.IsKnown:= (Result.GetterId >= 0) and (Result.SetterId >= 0);
      Break;
    end;
  end;
  { a type of another index: a library class may have one, a pointer or a number type has none }
  if not IsFound then
  begin
    var IsClassLike: Boolean:= StartsStr('t', Name) or StartsStr('i', Name);
    if Assigned(TPurityStage.LibraryEffects) then
    begin
      var Known: TArray<TSymbol>:= TPurityStage.LibraryEffects.FindSymbolsByNameOfKinds(Name, TYPE_KINDS);
      if Length(Known) > 0 then
      begin
        IsClassLike:= Known[0].Kind in CLASS_KINDS;
        if (Known[0].Kind = skTypeAlias) and (ADepth < CMaxAliasDepth) then
        begin
          Result:= DefaultPropOf(Known[0].Signature, ADepth + 1);
          IsClassLike:= not Result.IsKnown;
        end;
      end;
    end;
    Result.IsKnown:= not IsClassLike;
  end;
  FDefaultProps.AddOrSetValue(Name, Result);
end;

{ 2.8: AKey (lower case) is a name the routine, a routine around it or its class declares. }
function TPurityRun.IsNameInScope(AIndex: Integer; const AKey: string): Boolean;
begin
  Result:= FCtx[AIndex].Locals.ContainsKey(AKey) or FCtx[AIndex].Params.ContainsKey(AKey) or IsEnclosingFrameParam(AIndex, AKey);
  if not Result then
    Result:= FCtx[AIndex].Fields.ContainsKey(AKey) or FCtx[AIndex].Props.ContainsKey(AKey) or IsResultByName(AIndex, AKey);
end;

{ 2.8: a bare read that no index resolved and that is no name the routine or its class declares, no compiler constant, no
  type (`TFoo.Create`, `TFoo(X)`, `X is TFoo`, `on E: TFoo`, `Default(TFoo)`, `TList<TFoo>`). }
function TPurityRun.MayBeUnknownCall(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>): Boolean;
const
  CCompilerNames: array[0..6] of string = ('self', NAME_RESULT, 'nil', 'true', 'false', 'maxint', 'pi');
  { what stands before and after the name of a type }
  CTypeBefore = '(\s(is|is\s+not|as)|:|\b(default|sizeof|typeinfo|high|low|gettypekind|istypeof|ismanagedtype)\s*\()$';
  CTypeAfter  = '^(\s*[.(]|<.*>)';
begin
  if (ARef.SymbolId > 0) or (ARef.ExternalKind <> '') or (Trim(ARef.ReceiverText) <> '') or
     not InRange(ARef.StartLine, 1, Length(ALines)) then Exit(False);
  var Key: string:= LowerKey(ARef.NameText);
  if MatchStr(Key, CCompilerNames) or IsPurityAxiom(Key) or IsNameInScope(AIndex, Key) then Exit(False);
  var Line: string:= LowerCase(MaskLinePreservingColumns(ALines[ARef.StartLine - 1]));
  var After: string:= Copy(Line, ARef.StartCol + Length(ARef.NameText), MaxInt);
  var Before: string:= ' ' + TrimRight(Copy(Line, 1, ARef.StartCol - 1));
  if TRegEx.IsMatch(After, CTypeAfter) or TRegEx.IsMatch(Before, CTypeBefore) then Exit(False);
  { TList<TFoo>, TPair<string, TFoo> }
  Result:= not (StartsStr('>', TrimLeft(After)) and TRegEx.IsMatch(Before, '\w<[^<>]*$'));
end;

{ 2.8: `FOwner[1]` runs the getter of the default array property, `FOwner[1]:= 2` the setter; no ref names either. }
procedure TPurityRun.SubscriptRef(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>;
  var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
begin
  if not InRange(ARef.StartLine, 1, Length(ALines)) then Exit;
  var Line: string:= ALines[ARef.StartLine - 1];
  var P: Integer:= ARef.StartCol + Length(ARef.NameText);
  while (P <= Length(Line)) and (Line[P] = ' ') do Inc(P);
  if (P > Length(Line)) or (Line[P] <> '[') then Exit;
  var Declared: string:= DeclaredTypeOf(ARef);
  if Declared = '' then Exit;
  var Masked: string:= MaskLinePreservingColumns(Line);
  if ElementIsFunction(Declared) then
  begin
    { `X:= F[1]` calls it; `F[1](..)` is seen by TPointerBody.CallsExpression }
    if TRegEx.IsMatch(Copy(Masked, P, MaxInt), '^\[[^\[\]]*\]\s*($|[^\s:=<(\[.]|<[^>])') and IsImplicitProcCall(ALines, ARef) then
      ASum.AddFlag(efUnknown, 'calls what ' + ARef.NameText + '[..] yields (target not followed)', AChanged);
    Exit;
  end;
  var Prop: TDefaultProp:= DefaultPropOf(Declared);
  if not Prop.IsKnown then
  begin
    ASum.AddFlag(efUnknown, 'reads ' + ARef.NameText + '[..] (default property of ' + Declared + ' not followed)', AChanged);
    Exit;
  end;
  { which accessor: `:=` after the closing bracket; not seen on this line = both }
  var Depth: Integer:= 0;
  while P <= Length(Masked) do
  begin
    if Masked[P] = '[' then Inc(Depth) else if Masked[P] = ']' then Dec(Depth);
    Inc(P);
    if Depth = 0 then Break;
  end;
  var IsClosed: Boolean:= Depth = 0;
  var IsWrite: Boolean:= IsClosed and StartsStr(':=', TrimLeft(Copy(Masked, P, MaxInt)));
  var Site: TReference:= ARef;
  Site.ReceiverText:= if Trim(ARef.ReceiverText) = '' then ARef.NameText else ARef.ReceiverText + '.' + ARef.NameText;
  Site.StartLine:= 0;   { the arguments are the index: a getter that writes through one is not followed }
  for var Id: Int64 in [if IsWrite then 0 else Prop.GetterId, if IsWrite or not IsClosed then Prop.SetterId else 0] do
    if Id > 0 then
    begin
      Site.NameText:= SymbolById(Id).Name;
      BoundCall(AIndex, Site, Id, ALines, ASum, AChanged, AUses);
    end;
end;

{ 2.9 RESOLVE29: ARef creates a file stream that only reads: `TFileStream.Create(N, fmOpenRead or fmShareDenyWrite)`. The
  constructor creates a file in the other mode only. The mode must stand there as names of System.SysUtils; a mode in a
  variable keeps the effect. }
function OpensForReading(const ARef: TReference; const ALines: TArray<string>): Boolean;
begin
  if not MatchText(ARef.ReceiverText, ['TFileStream', 'TBufferedFileStream', 'System.Classes.TFileStream',
    'System.Classes.TBufferedFileStream', 'Classes.TFileStream']) then Exit(False);
  var Args: TArray<string>;
  Result:= LexCallArguments(ALines, ARef.StartLine, ARef.StartCol + Length(ARef.NameText), Args) and (Length(Args) >= 2) and
    TRegEx.IsMatch(Args[1], '^\s*fmOpenRead(\s*(or|\+)\s*fmShare\w+)*\s*$', [roIgnoreCase]);
end;

{ PURITYRAISE25: True when the 'g' of the callee at ARef does not reach the routine being scanned.
    1. a raise path: the call is part of a `raise` statement (the raised object's constructor or a call in
       its arguments, IsRaiseStatementSite), or it is a constructor called in a routine that always ends by
       raising (BodyEndsInRaise: the exception being built). What builds an exception runs only on the way
       out of the normal path. A direct write on that path (`GLast:= K; raise ...`) is not a call and still
       scores 'g' (NonLocalWrite); so does a constructor call in a routine that may return normally.
    2. a System resource-string cache routine (IsResourceCacheRoutine): the lazy module load is a memo.
    3. a System runtime data helper (IsRuntimeDataHelper): it writes the caller's own storage through its
       arguments, or the runtime's reference counts and allocator.
    4. PURITYNESTED25: a System runtime-error routine (IsRuntimeErrorRoutine: Error, ErrorAt, _RunError ...,
       noreturn) -- the raise path of 1., spelled as a call.
  Only 'g' is dropped: h, s (through the receiver), p<k> (through the arguments) and '?' still translate. }
function TPurityRun.GlobalDropped(const ARef: TReference; const ALines: TArray<string>; AIsCtor, AInSystem: Boolean;
  const ABareName: string): Boolean;
begin
  var SystemHelper: Boolean:= AInSystem and (IsResourceCacheRoutine(ABareName) or IsRuntimeDataHelper(ABareName) or
    IsRuntimeErrorRoutine(ABareName));
  var BuildsRaised: Boolean:= AIsCtor and FRaisesHere;
  Result:= SystemHelper or BuildsRaised or IsRaiseStatementSite(ALines, ARef.StartLine, ARef.StartCol) or
    (AIsCtor and OpensForReading(ARef, ALines));
end;

{ E-BIND-LIB-EFFECTS: one library target's joined verdict, cached by name. Overloads join
  (flags and params union). A virtual or interface member, or a name with no verdict row, is
  not Usable: the caller then keeps today's unbound `?`. }
function TPurityRun.LibCallee(const AQName: string): TLibCallee;
var
  Changed: Boolean;
begin
  if FLibCallees.TryGetValue(LowerKey(AQName), Result) then Exit;
  Result:= Default(TLibCallee);
  var Lib: ISymbolStore:= TPurityStage.LibraryEffects;
  var Virt: Boolean:= False;
  var Seen: Boolean:= False;
  var AllDeep: Boolean:= True;
  Changed:= False;
  for var S: TSymbol in Lib.FindSymbolsByQualifiedName(AQName) do
  begin
    if S.Kind not in ROUTINE_KINDS then Continue;
    if S.IsVirtual or (Lib.GetSymbolById(S.ParentId).Kind = skInterface) then Virt:= True;
    Result.IsMember:= Result.IsMember or (S.ParentId > 0);
    if S.Kind = skConstructor then
    begin
      Result.IsCtor:= True;
      Result.OwnerName:= Lib.GetSymbolById(S.ParentId).Name;
    end;
    var F: TSymbolFacts:= Lib.GetSymbolFacts(S.Id);
    { a library indexed before 2.10 has no verdict for a body of one line }
    if not F.Present or ((F.BodyLoc <= 0) and (F.EffectFree < 0)) then Continue;
    Seen:= True;
    if not LibFileIsDeep(S.FileId) then AllDeep:= False;
    var D: TEffectSummary:= TEffectSummary.Decode(F.EffectSummary);
    for var Flag:= Low(TEffectFlag) to High(TEffectFlag) do
      { h stays out: a library routine's own temporaries read as "frees storage" and every caller
        then reads as having an effect (IsCweId calls TRegEx.IsMatch). Measured: spec section 5. }
      if (Flag in D.Flags) and ((Flag <> efHeap) or TPurityStage.LibraryEffectsTrustFree) then Result.Sum.AddFlag(Flag, 'library ' + AQName, Changed);
    for var K in D.Params do Result.Sum.AddParam(K, 'library ' + AQName, Changed);
  end;
  Result.Usable:= Seen and not Virt;
  Result.IsDeep:= AllDeep;
  { 2.3.1 RTLFACTS23: a verdict from a deep-parsed library file is a proof (its own `?`, if any, came
    through the loop above); one shallow overload makes the joined verdict a gap again. }
  if not (TPurityStage.LibraryEffectsTrustFree or AllDeep) then
    Result.Sum.AddFlag(efUnknown, 'library ' + AQName + ' (shallow parse)', Changed);
  FLibCallees.Add(LowerKey(AQName), Result);
end;

{ 2.3.1 RTLFACTS23: True when the library file AFileId carries usage facts -- a read or member-access
  ref, which only an `index --deep` parse emits. A shallow (library-mode) parse records calls and a few
  write refs (1479 in the 2.2 Win64 platform library, 0 read, 0 member), so a write ref proves nothing:
  the routine's reads were never seen and its effect_free = 1 is no proof. Cached per file. }
function TPurityRun.LibFileIsDeep(AFileId: Int64): Boolean;
begin
  if FLibDeep.TryGetValue(AFileId, Result) then Exit;
  Result:= False;
  for var R: TReference in TPurityStage.LibraryEffects.GetReferencesFromFile(AFileId) do
    if (R.Kind = REF_KIND_READ) or (R.Kind = REF_KIND_MEMBER) then
    begin
      Result:= True;
      Break;
    end;
  FLibDeep.Add(AFileId, Result);
end;

{ The library routine an unbound call ref names; '' when there is none. }
function TPurityRun.LibTargetOf(ARoutineId: Int64; const ARef: TReference): string;
begin
  { GetReferencesFromFile does not carry external_target; the unresolved-call reader does.
    One query per routine that reaches this point, so an OFF run never pays it. }
  if FLibRoutine <> ARoutineId then
  begin
    FLibRoutine:= ARoutineId;
    FLibTargets.Clear;
    for var R: TReference in FStore.GetUnresolvedCallsFromSymbol(ARoutineId) do
      if R.ExternalTarget <> '' then FLibTargets.AddOrSetValue(R.Id, R.ExternalTarget);
  end;
  if FLibTargets.TryGetValue(ARef.Id, Result) then Exit;
  { 1.51.1 B04: a paren-less library call is a `read` ref; it carries its own target. }
  Result:= if ARef.ExternalKind = EXTERNAL_KIND_PARENLESS_CALL then ARef.ExternalTarget else '';
end;

{ True when ARef was taken over as a library use. The use rides the built-in path of the
  fixpoint: TranslateCallee moves s through the receiver and p<k> through the lexed args. }
function TPurityRun.LibraryCall(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>; AUses: TList<TCalleeUse>): Boolean;
var
  U: TCalleeUse;
begin
  if IsOwnBuilderUse(AIndex, ARef, ALines) then Exit(True);
  var Target: string:= LibTargetOf(FRoutines[AIndex].Id, ARef);
  if Target = '' then Exit(False);
  if IsPlainWordCall(Target, ARef, ALines) then Exit(True);
  var C: TLibCallee:= LibCallee(Target);
  Result:= C.Usable;
  if not Result then Exit;
  U:= Default(TCalleeUse);
  U.IsBuiltin:= True;
  U.Builtin:= C.Sum;
  U.Name:= ARef.NameText;
  var Receiver: string:= ARef.ReceiverText;
  if AppendsPlainText(AIndex, Target, ARef, ALines) then
  begin
    U.Builtin:= Default(TEffectSummary);
    U.Builtin.Flags:= [efSelfFields];
    Receiver:= AppendChainRoot(Receiver);
  end;
  if Trim(Receiver) = '' then
  begin
    if C.IsMember then U.Receiver:= SelfReceiver
    else
    begin
      U.Receiver:= Default(TArgInfo);
      U.Receiver.Cls:= acUnknown;
      U.Receiver.ParamOrdinal:= -1;
    end;
  end
  else
  begin
    U.Receiver:= Classify(AIndex, Receiver);
    if (U.Receiver.Cls = acUnknown) and C.IsCtor and
       (SameText(ARef.ReceiverText, C.OwnerName) or EndsText('.' + C.OwnerName, ARef.ReceiverText)) then
      U.Receiver.Cls:= acLocal;
  end;
  U.FileId:= FRoutines[AIndex].FileId;
  U.Line:= ARef.StartLine;
  U.ColAfter:= ARef.StartCol + Length(ARef.NameText);
  U.IsMemoFill:= IsMemoFillCall(AIndex, ARef, ALines);
  { PURITYRAISE25: a System routine's qualified name is `System.<Name>` with no further dot. }
  var Bare: string:= Copy(Target, Length(SYSTEM_UNIT) + 2, MaxInt);
  var InSystem: Boolean:= StartsText(SYSTEM_UNIT + '.', Target) and not Bare.Contains('.');
  if not InSystem then Bare:= ARef.NameText;
  U.DropGlobal:= GlobalDropped(ARef, ALines, C.IsCtor, InSystem, Bare);
  AUses.Add(U);
  Inc(FLibBound);
end;

{ 1.61 EXT item 11: an implied for-in member (GetEnumerator / MoveNext / Current) the resolver
  did not bind to project code -- the compiler's own enumeration of an array / string / set
  (EXTERNAL_KIND_INTRINSIC) or a library enumerator. It scores nothing, exactly as before the
  parser emitted these refs (1.59 had no row for them); a project-bound one is followed. }
function UnfollowedForInSite(const ARef: TReference; const ALines: TArray<string>): Boolean;
begin
  Result:= InRange(ARef.StartLine, 1, Length(ALines))
           and IsForInImplicitSite(ARef.NameText, ARef.ReceiverText, ALines[ARef.StartLine - 1], ARef.StartCol);
end;

{ PURITYFILEAGE26: a call the resolver bound to no project routine names the Windows API that writes a file's attributes
  or times, bare or qualified by its unit. System.SysUtils FileSetAttr / FileSetReadOnly and System.IOUtils
  SetDateTimeInfo write the file system through it and through no other effect the stage sees: they were 'g' only by
  the symlink helper's lazy import. }
function IsFileAttributeWriter(const ARef: TReference): Boolean;
begin
  Result:= MatchText(ARef.NameText, ['SetFileAttributes', 'SetFileAttributesA', 'SetFileAttributesW', 'SetFileTime']) and
    MatchText(Trim(ARef.ReceiverText), ['', 'Windows', 'Winapi.Windows']);
end;

procedure TPurityRun.CallRef(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>;
  var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
var
  E      : TCallEdge;
  B      : TEffectSummary;
  U      : TCalleeUse;
  Witness: string;
  Key    : string;
  N      : Integer;
begin
  { 1.69 INHERITED-EDGE: the bare `inherited;` row (bound or not) is followed by the scan's
    HasBareInherited -> AddInheritedUse, exactly as before the parser emitted it. Taking it here
    too scored the STATIC ancestor call as virtual dispatch (`?`). }
  if InRange(ARef.StartLine, 1, Length(ALines))
     and IsBareInheritedSite(ARef.NameText, ARef.ReceiverText, ALines[ARef.StartLine - 1], ARef.StartCol) then Exit;
  if FEdges.TryGetValue(ARef.Id, E) and (E.TargetSymbolId <> 0) then
  begin
    { 1.67 (READ168 REQ-1, GitHub #24): an 'address' edge takes the routine's address -- nothing runs,
      so the target's effects never reach the taker. }
    if E.EdgeKind = '' then EdgeCall(AIndex, ARef, E, ALines, ASum, AChanged, AUses);
    Exit;
  end;
  { 1.67 (PARSE2 REQ-1): a 'call' ref with no edge whose refs.symbol_id is a TYPE is an identity-only
    hard cast -- `TMyEnum(I)` (enum-cast stream), `PDoubleBytes(AMemory)` (routine-local cast rung).
    A cast runs nothing; BoundCall already treats a type target the same way. Purity axioms,
    unfollowed for-in members and read-only fact calls (2.3 TSFACTS23) score nothing either. }
  if (ARef.SymbolId > 0) and (SymbolById(ARef.SymbolId).Kind in CAST_KINDS) then Exit;
  { 2.8: FItems.Insert(..), FOwner.Exit and an inherited Delete(0) are methods, whatever their name }
  var IsIntrinsic: Boolean:= CallsIntrinsic(FCtx[AIndex].ClassId, ARef, ALines) and not IsInheritedLibraryCall(AIndex, ARef);
  if (IsIntrinsic and IsPurityAxiom(ARef.NameText)) or UnfollowedForInSite(ARef, ALines)
     or IsReadOnlyFactCall(ARef.NameText, ARef.ReceiverText) then Exit;
  if IsFileAttributeWriter(ARef) then ASum.AddFlag(efGlobal, 'calls ' + ARef.NameText + ' (writes file system)', AChanged);
  if IsIntrinsic and BuiltinSummary(ARef.NameText, B) then
  begin
    U:= Default(TCalleeUse);
    U.IsBuiltin:= True;
    U.IsIntrinsic:= True;
    U.Builtin:= B;
    U.Name:= ARef.NameText;
    U.Receiver:= Default(TArgInfo);
    U.Receiver.Cls:= acUnknown;
    U.Receiver.ParamOrdinal:= -1;
    U.FileId:= FRoutines[AIndex].FileId;
    U.Line:= ARef.StartLine;
    U.ColAfter:= ARef.StartCol + Length(ARef.NameText);
    AUses.Add(U);
    Exit;
  end;
  if Assigned(TPurityStage.LibraryEffects) and LibraryCall(AIndex, ARef, ALines, AUses) then Exit;  // dl:ok side-effect-in-short-circuit@a4b7 -- REVIEWED 2026-12-23 PURITYRAISE25: the left operand IS the guard (no library store, no library lookup); LibraryCall's only write is its per-routine target cache
  Witness:= 'calls ' + ARef.NameText + ' (unbound';
  if Trim(ARef.ReceiverText) <> '' then Witness:= Witness + '; receiver ' + ARef.ReceiverText;
  ASum.AddFlag(efUnknown, Witness + ')', AChanged);
  Inc(FStats.UnboundCalls);
  Key:= LowerKey(ARef.NameText);
  if FUnbound.TryGetValue(Key, N) then FUnbound[Key]:= N + 1 else FUnbound.Add(Key, 1);
end;

procedure TPurityRun.MemberWrite(AIndex: Integer; const AReceiver, AName: string; var ASum: TEffectSummary; var AChanged: Boolean);
var
  Rcv    : TArgInfo;
  Witness: string;
begin
  Rcv:= Classify(AIndex, AReceiver);
  Witness:= 'writes ' + AReceiver + '.' + AName + ' (member)';
  case Rcv.Cls of
    acSelfOrField: ASum.AddFlag(efSelfFields, Witness, AChanged);
    acParam      : ASum.AddParam(Rcv.ParamOrdinal, Witness, AChanged);   { ordinal from the caller's own map (P3) }
    acLocal      :     { a non-escaping local: the write stays inside the caller, or inside the routine around it }
      if Rcv.IsOuter then ASum.AddFlag(efOuterFrame, Witness + WITNESS_OUTER_FRAME, AChanged);
  else
    ASum.AddFlag(efUnknown, Witness + ', receiver not classified', AChanged);
  end;
end;

procedure TPurityRun.MemberRef(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>;
  var ASum: TEffectSummary; var AChanged: Boolean; AUses: TList<TCalleeUse>);
var
  E, M: TCallEdge;
begin
  { A paren-less method or constructor call (`TFoo.Create`, `List.Clear`) is a
    member-access ref carrying the call_edges row itself. }
  if FEdges.TryGetValue(ARef.Id, E) and (E.TargetSymbolId <> 0) then
  begin
    { 1.67 (READ168 REQ-1, GitHub #24): `M := pO.Tick` takes the method's address -- an 'address'
      edge, nothing runs (before 1.67 it bound by identity only and scored '?' unbound member). }
    if E.EdgeKind = '' then EdgeCall(AIndex, ARef, E, ALines, ASum, AChanged, AUses);
    Exit;
  end;
  if FMembers.TryGetValue(ARef.Id, M) then
  begin
    { FIX-3 (resolver 1.11.0-alpha): `uVars.GFlag := True` -- D22 binds a
      unit-qualified var, and the receiver is a UNIT, which Classify cannot
      place, so the write scored '?' "receiver not classified" while the same
      write spelled bare (`GFlag := True`) scored 'g'. A bound target that is
      a unit-level var/const is a global write, whatever names its unit. }
    if (M.MemberMode = MEMBER_MODE_WRITE) and (M.TargetSymbolId > 0) then
    begin
      var T: TSymbol:= SymbolById(M.TargetSymbolId);
      if (T.Kind in [skVarDecl, skConstDecl]) and (SymbolById(T.ParentId).Kind = skUnit) then
      begin
        ASum.AddFlag(efGlobal, 'writes ' + ARef.ReceiverText + '.' + ARef.NameText + ' (unit-level)', AChanged);
        Exit;
      end;
    end;
    if M.MemberMode = MEMBER_MODE_WRITE then
    begin
      { PURITYLAZY25: a member of the object a lazy creation block just built }
      if not LazyMemberWrite(ARef) then MemberWrite(AIndex, ARef.ReceiverText, ARef.NameText, ASum, AChanged);
    end
    else if (M.MemberMode = MEMBER_MODE_READ) and IsProcTypedTarget(M.TargetSymbolId) and IsImplicitProcCall(ALines, ARef) then
      ASum.AddFlag(efUnknown, 'reads procedural member ' + ARef.ReceiverText + '.' + ARef.NameText + ' (implicit call, target not followed)', AChanged);
    Exit;
  end;
  if UnfollowedForInSite(ARef, ALines) then Exit;
  if Assigned(TPurityStage.LibraryEffects) and IsOwnBuilderUse(AIndex, ARef, ALines) then Exit;
  { 2.10: `TObject.Create`, `B.ToString` without parentheses: a call of the library routine, as a bare one is }
  if ARef.ExternalKind = EXTERNAL_KIND_PARENLESS_CALL then
  begin
    CallRef(AIndex, ARef, ALines, ASum, AChanged, AUses);
    Exit;
  end;
  ASum.AddFlag(efUnknown, 'accesses ' + ARef.ReceiverText + '.' + ARef.NameText + ' (unbound member)', AChanged);
end;

{ ----------------------------------------------------------- pointer writes }

{ EFFFREE26. The refs of a body hold a write for a bare name and for a member. `P[0]:= 1`, `P^:= 1`, `TBuf(Buf):= X`
  leave a READ of the root name, `GBuf[1]:= 0` too, and an asm block leaves nothing: all of them were stored as
  effect-free. DRagLint.Analysis.PointerReach finds those writes in the tokens and says which memory they can reach;
  the routines below tell it what the names mean. }

{ The class of a declared type NAME: from the project, then the library; a name neither knows is a reference when it
  is spelled like a type (T.., P.., I..) and a number otherwise (DWORD, HWND). }
function TPurityRun.NamedTypeClass(const AName: string; ADepth: Integer): TTypeClass;
const
  CMaxAliasDepth = 8;

  function FromStore(const AStore: ISymbolStore; out AClass: TTypeClass): Boolean;
  begin
    Result:= False;
    AClass:= tyScalar;
    if not Assigned(AStore) then Exit;
    for var S: TSymbol in AStore.FindSymbolsByNameOfKinds(AName, TYPE_KINDS) do
    begin
      var One: TTypeClass;
      case S.Kind of
        skRecord: One:= tyValue;
        skEnum  : One:= tyScalar;
        skTypeAlias:
          { `T = ^X`, `T = array of X`, `T = type Integer`; an alias of its own name proves nothing }
          One:= if (ADepth < CMaxAliasDepth) and (Trim(S.Signature) <> '') then TypeClassOf(S.Signature, ADepth + 1) else tyReference;
      else
        One:= tyReference;
      end;
      { several types of one name: a reference if any of them is one }
      if (not Result) or (One = tyReference) then AClass:= One;
      Result:= True;
    end;
  end;

begin
  if FTypeClasses.TryGetValue(AName, Result) then Exit;
  if not FromStore(FStore, Result) and not FromStore(TPurityStage.LibraryEffects, Result) then
    Result:= if CharInSet(AName[1], ['t', 'p', 'i']) then tyReference else tyScalar;
  FTypeClasses.AddOrSetValue(AName, Result);
end;

{ The class of a declared type as the index stores it; '' (an untyped parameter, an inline variable) is a reference. }
function TPurityRun.TypeClassOf(const AType: string; ADepth: Integer): TTypeClass;
const
  CReferences: array[0..3] of string = ('pointer', 'tarray', 'tbytes', 'pbyte');
  CTexts     : array[0..7] of string = ('string', 'ansistring', 'unicodestring', 'widestring', 'rawbytestring',
    'utf8string', 'shortstring', 'tfilename');
  CScalars   : array[0..30] of string = ('integer', 'cardinal', 'int64', 'uint64', 'nativeint', 'nativeuint',
    'smallint', 'shortint', 'byte', 'word', 'longint', 'longword', 'boolean', 'bytebool', 'wordbool', 'longbool', 'char',
    'ansichar', 'widechar', 'double', 'single', 'extended', 'real', 'currency', 'comp', 'fixedint', 'fixeduint',
    'tdatetime', 'tdate', 'ttime', 'set');
  CValues    : array[0..6] of string = ('record', 'variant', 'olevariant', 'procedure', 'function', 'reference', 'class');
begin
  var T: string:= LowerCase(Trim(AType));
  for var Prefix: string in ['type ', 'packed '] do
    if StartsStr(Prefix, T) then T:= TrimLeft(Copy(T, Length(Prefix) + 1, MaxInt));
  if (T = '') or (T[1] = '^') then Exit(tyReference);
  if StartsStr('array', T) then Exit(if TrimLeft(Copy(T, Length('array') + 1, MaxInt)).StartsWith('[') then tyValue else tyReference);
  var Len: Integer:= 0;
  while (Len < Length(T)) and CharInSet(T[Len + 1], ['a'..'z', '0'..'9', '_', '.', '&']) do Inc(Len);
  var Name: string:= Copy(T, 1, Len);
  Name:= Copy(Name, Name.LastIndexOf('.') + 2, MaxInt);
  if (Name = '') or CharInSet(Name[1], ['0'..'9']) then Exit(tyScalar);
  if MatchStr(Name, CReferences) then Exit(tyReference);
  if MatchStr(Name, CTexts) then Exit(tyText);
  if MatchStr(Name, CScalars) then Exit(tyScalar);
  if MatchStr(Name, CValues) then Exit(tyValue);
  Result:= NamedTypeClass(Name, ADepth);
end;

{ `Name(` is a cast: an intrinsic type, a type the index knows, or an unknown name spelled like a type. }
function TPurityRun.IsCastName(const AKey: string): Boolean;
begin
  if FCastNames.TryGetValue(AKey, Result) then Exit;
  Result:= (TypeClassOf(AKey) in [tyText, tyScalar]) and IsPurityAxiom(AKey);
  if not Result then Result:= Length(FStore.FindSymbolsByNameOfKinds(AKey, TYPE_KINDS)) > 0;
  if not Result and CharInSet(AKey[1], ['p', 't']) then
    Result:= Length(FStore.FindSymbolsByNameOfKinds(AKey, ROUTINE_KINDS)) = 0;
  FCastNames.Add(AKey, Result);
end;

{ A by-value or const number, string, record or static array is the routine's own copy (a const one cannot be written);
  so is a by-value open array. Everything else reaches the caller's memory. }
function TPurityRun.ParamInfo(const ARoutine: TSymbol; const AKey: string; AOrdinal: Integer): TNameInfo;
begin
  Result:= Default(TNameInfo);
  Result.Kind   := nkParam;
  Result.Ordinal:= AOrdinal;
  if IsVarOrOutParam(ARoutine.Signature, AOrdinal) then Exit;
  var Declared: string;
  if not FFileTypes.TryGetValue(NameKey(ARoutine.Id, AKey), Declared) or (Trim(Declared) = '') then Exit;
  var IsConst: Boolean:= IsConstParam(ARoutine.Signature, AOrdinal);
  var Cls: TTypeClass:= TypeClassOf(Declared);
  var Copied: Boolean:= (Cls in [tyScalar, tyText]) or not IsConst and ((Cls = tyValue) or StartsText('array of', Trim(Declared)));
  if not Copied then Exit;
  Result.Kind    := nkValue;
  Result.IsScalar:= Cls in [tyScalar, tyText];
  Result.IsText  := Cls = tyText;
end;

{ A name ARoutine itself declares: a local, `Result`, the function's own name, a parameter. }
function TPurityRun.LocalInfo(const ARoutine: TSymbol; const AKey: string; out AInfo: TNameInfo): Boolean;
begin
  AInfo:= Default(TNameInfo);
  AInfo.Ordinal:= -1;
  var Declared: string:= '';
  var Own: TNameSet;
  var Params: TParamMap;
  var K: Integer;
  if FLocalsOf.TryGetValue(ARoutine.Id, Own) and Own.ContainsKey(AKey) then
  begin
    FFileTypes.TryGetValue(NameKey(ARoutine.Id, AKey), Declared);
    AInfo.IsUntyped:= Trim(Declared) = '';
  end
  else if FParamsOf.TryGetValue(ARoutine.Id, Params) and Params.TryGetValue(AKey, K) then
  begin
    AInfo:= ParamInfo(ARoutine, AKey, K);
    Exit(True);
  end
  else if (ARoutine.Kind in [skFunction, skMethod]) and ((AKey = NAME_RESULT) or (AKey = LowerKey(ARoutine.Name))) then
  begin
    { the return type follows the parameter list }
    var Tail: string:= ARoutine.Signature;
    var Close: Integer:= Tail.LastIndexOf(')');
    var Colon: Integer:= Tail.IndexOf(':', Close + 1);
    if Colon >= 0 then Declared:= Tail.Substring(Colon + 1).Split([';'])[0];
  end
  else
    Exit(False);
  var Cls: TTypeClass:= TypeClassOf(Declared);
  AInfo.Kind    := if Cls = tyReference then nkAlias else nkValue;
  AInfo.IsScalar:= Cls in [tyScalar, tyText];
  AInfo.IsText  := Cls = tyText;
  Result:= True;
end;

function TPurityRun.NameInfo(const ARoutine: TSymbol; const AKey: string): TNameInfo;
begin
  if LocalInfo(ARoutine, AKey, Result) then Exit;
  { a name of an enclosing routine: a local reference is followed through its seed (SeedOuterLocals), a parameter that
    reaches the outer routine's caller is not }
  var Up: TSymbol:= SymbolById(ARoutine.ParentId);
  while (Up.Id > 0) and (Up.Kind in ROUTINE_KINDS) do
  begin
    if LocalInfo(Up, AKey, Result) then
    begin
      if Result.Kind = nkParam then Result.Kind:= nkOuter;
      Result.Ordinal:= -1;
      Result.IsOuter:= True;
      Exit;
    end;
    Up:= SymbolById(Up.ParentId);
  end;
  Result:= Default(TNameInfo);
  Result.Ordinal:= -1;
  var ClassId: Int64:= ClassIdOf(ARoutine);
  if FieldsOfClass(ClassId).ContainsKey(AKey) then Result.Kind:= nkSelf
  else if PropsOfClass(ClassId).ContainsKey(AKey) then Result.Kind:= nkProperty
  else Result.Kind:= nkGlobal;
end;

{ The signatures of the routines the call ref can run; nil when the call is not bound. }
function TPurityRun.CalleeSignatures(ARoutineId: Int64; const ARef: TReference): TArray<string>;
begin
  Result:= nil;
  var E: TCallEdge;
  if FEdges.TryGetValue(ARef.Id, E) and (E.TargetSymbolId <> 0) then Exit(TArray<string>.Create(SymbolById(E.TargetSymbolId).Signature));
  if not Assigned(TPurityStage.LibraryEffects) then Exit;   { an unbound call is `?` already }
  var Target: string:= LibTargetOf(ARoutineId, ARef);
  if Target = '' then Exit;
  for var S: TSymbol in TPurityStage.LibraryEffects.FindSymbolsByQualifiedName(Target) do
    if S.Kind in ROUTINE_KINDS then Result:= Result + [S.Signature];
end;

{ 2.9 W56: a place in a file as one number, the key of FRefsAt. }
function PlaceKey(ALine, ACol: Integer): Int64;
const
  CColumns = 1 shl 20;   { more than a source line can have }
begin
  Result:= Int64(ALine) * CColumns + ACol;
end;

{ 2.9 W56: the name AAtom of an argument has a text, a character or a number for its value. The type comes from what the
  ref at that place is bound to; a name nothing is known about is no such value. }
function TPurityRun.IsPlainAtom(AIndex: Integer; const AAtom: TArgAtom; const ALines: TArray<string>): Boolean;
const
  CNumbers: array[0..6] of string = ('Length', 'Ord', 'Round', 'Trunc', 'SizeOf', 'Chr', 'StringOfChar');
begin
  Result:= False;
  var Refs: TList<TReference>;
  if not Assigned(FFileRefs) or not FFileRefs.TryGetValue(FRoutines[AIndex].Id, Refs) then Exit;
  if not (AAtom.IsQualified or AAtom.IsCall) and SameText(AAtom.Name, NAME_RESULT) and
     (FRoutines[AIndex].Kind in [skFunction, skMethod]) then
  begin
    var Own: string:= ReturnTypeOf(FRoutines[AIndex].Signature);
    Exit(if AAtom.IsIndexed then IsPlainTextType(Own) else IsPlainValueType(Own));
  end;
  if FRefsAt.Count = 0 then
    for var I: Integer:= 0 to Refs.Count - 1 do
    begin
      var There: TArray<Integer>;
      FRefsAt.TryGetValue(PlaceKey(Refs[I].StartLine, Refs[I].StartCol), There);
      FRefsAt.AddOrSetValue(PlaceKey(Refs[I].StartLine, Refs[I].StartCol), There + [I]);
    end;
  var Here: TArray<Integer>;
  if not FRefsAt.TryGetValue(PlaceKey(AAtom.Line, AAtom.Col), Here) then Exit;
  for var At: Integer in Here do
  begin
    var R: TReference:= Refs[At];
    if not SameText(R.NameText, AAtom.Name) then Continue;
    var Types: TArray<string>:= nil;
    for var S: string in CalleeSignatures(FRoutines[AIndex].Id, R) do Types:= Types + [ReturnTypeOf(S)];
    if (Types = nil) and not AAtom.IsCall then Types:= [DeclaredTypeOf(R)];
    if (Length(Types) = 1) and (Types[0] = '') then Types:= nil;
    { the cast string(X), the line break of System and the numbers the compiler answers itself }
    var IsNumber: Boolean:= MatchText(AAtom.Name, CNumbers) and CallsIntrinsic(FCtx[AIndex].ClassId, R, ALines) and
      not IsInheritedLibraryCall(AIndex, R);
    var IsLineBreak: Boolean:= SameText(AAtom.Name, 'sLineBreak') and (R.SymbolId <= 0) and not AAtom.IsCall;
    var IsCast: Boolean:= AAtom.IsCall and IsPlainValueType(AAtom.Name);
    var IsBuiltin: Boolean:= (Types = nil) and not AAtom.IsQualified and (IsNumber or IsLineBreak or IsCast);
    var IsPlain: Boolean:= Types <> nil;
    for var T: string in Types do IsPlain:= IsPlain and (if AAtom.IsIndexed then IsPlainTextType(T) else IsPlainValueType(T));
    if IsPlain or (IsBuiltin and not AAtom.IsIndexed) then Exit(True);
  end;
end;

{ 2.9 W56: AReceiver is no chain of appends, or every append of the routine is the one of System.SysUtils.TStringBuilder
  (a class helper may have its own, which can hand on another object). }
function TPurityRun.IsAppendChain(AIndex: Integer; const AReceiver: string): Boolean;
const
  CAppends: array[0..2] of string = ('Append', 'AppendLine', 'AppendFormat');
begin
  Result:= SameText(AppendChainRoot(AReceiver), Trim(AReceiver));
  var Refs: TList<TReference>;
  if Result or not Assigned(FFileRefs) or not FFileRefs.TryGetValue(FRoutines[AIndex].Id, Refs) then Exit;
  if FAppends = apUnknown then
  begin
    FAppends:= apLibrary;
    for var R: TReference in Refs do
      if (R.Kind = REF_KIND_CALL) and MatchText(R.NameText, CAppends) and
         not SameText(LibTargetOf(FRoutines[AIndex].Id, R), BUILDER_CLASS + R.NameText) then FAppends:= apOther;
  end;
  Result:= FAppends = apLibrary;
end;

{ 2.9 W56: ARef makes a System.SysUtils.TStringBuilder, or uses one the routine made itself and shows to nobody
  (IsOwnBuilder): appends plain values, reads its text or its length, empties it, frees it. The exact class is known there, so the virtual
  ToString and the destructor are the ones of that class; nothing leaves the routine. }
function TPurityRun.IsOwnBuilderUse(AIndex: Integer; const ARef: TReference; const ALines: TArray<string>): Boolean;
const
  CUses: array[0..5] of string = ('ToString', 'Clear', 'Length', 'Capacity', 'Remove', 'EnsureCapacity');
  CMade = 'Create';

  { every TStringBuilder.Create of the routine is the constructor of System.SysUtils }
  function IsRealClass: Boolean;
  begin
    var Refs: TList<TReference>;
    Result:= Assigned(FFileRefs) and FFileRefs.TryGetValue(FRoutines[AIndex].Id, Refs);
    if Result then
      for var R: TReference in Refs do
        if (R.Kind = REF_KIND_MEMBER) and SameText(R.NameText, CMade) and EndsText('TStringBuilder', R.ReceiverText) and
           not SameText(R.ExternalTarget, BUILDER_CLASS + CMade) then Exit(False);
  end;

begin
  var Target: string:= ARef.ExternalTarget;
  if (Target = '') or IsBound(ARef) then Exit(False);
  if SameText(Target, BUILDER_CLASS + CMade) and
     MatchText(ARef.ReceiverText, ['TStringBuilder', 'SysUtils.TStringBuilder', 'System.SysUtils.TStringBuilder']) then
  begin
    var Atoms: TArray<TArgAtom>;
    Result:= ReadPlainArguments(ALines, ARef.StartLine, ARef.StartCol + Length(ARef.NameText), Atoms);
    for var A: TArgAtom in Atoms do Result:= Result and IsPlainAtom(AIndex, A, ALines);
    Exit;
  end;
  var Name: string:= '';
  if SameText(Target, 'System.TObject.Free') or StartsText(BUILDER_CLASS, Target) and
     (MatchText(ARef.NameText, CUses) or AppendsPlainText(AIndex, Target, ARef, ALines)) then
    Name:= if IsAppendChain(AIndex, ARef.ReceiverText) then LowerKey(AppendChainRoot(ARef.ReceiverText)) else ''
  else if SameText(Target, 'System.SysUtils.FreeAndNil') then
  begin
    var Args: TArray<string>;
    if LexCallArguments(ALines, ARef.StartLine, ARef.StartCol + Length(ARef.NameText), Args) and (Length(Args) = 1) then Name:= LowerKey(Args[0]);
  end;
  if (Name = '') or not FCtx[AIndex].OwnLocals.ContainsKey(Name) then Exit(False);
  if FOwnBuilders.TryGetValue(Name, Result) then Exit;
  Result:= IsRealClass and IsOwnBuilder(ALines, FRoutines[AIndex].ImplStartLine, FRoutines[AIndex].ImplEndLine, Name);
  FOwnBuilders.Add(Name, Result);
end;

{ 2.9 W56: the library call appends texts, characters and numbers to a string builder. These overloads of
  System.SysUtils.TStringBuilder are not virtual, format the value and change FData and FLength of the builder, nothing
  else. Append(TObject) calls a virtual ToString and Append(Boolean) fills the lists of the true / false words: the
  arguments must be typed. In a chain every link must be such a call too, it hands its receiver on. }
function TPurityRun.AppendsPlainText(AIndex: Integer; const ATarget: string; const ARef: TReference;
  const ALines: TArray<string>): Boolean;
begin
  Result:= MatchText(ATarget, [BUILDER_CLASS + 'Append', BUILDER_CLASS + 'AppendLine']) and IsAppendChain(AIndex, ARef.ReceiverText);
  if not Result then Exit;
  var Atoms: TArray<TArgAtom>;
  Result:= ReadPlainArguments(ALines, ARef.StartLine, ARef.StartCol + Length(ARef.NameText), Atoms);
  for var A: TArgAtom in Atoms do Result:= Result and IsPlainAtom(AIndex, A, ALines);
end;

{ A local reference passed alone to a var / out parameter comes back pointing anywhere. The calls of ARoutineId and of
  the routines nested in it count. }
procedure TPurityRun.SeedVarArguments(const ARoutine: TSymbol; ARoutineId: Int64; ABody: TPointerBody);
const
  LOOKUP_CALL = 'TryGetValue';
begin
  var OwnReach: TReach:= Default(TReach);
  OwnReach.OwnFields:= True;
  var Refs: TList<TReference>;
  if Assigned(FFileRefs) and FFileRefs.TryGetValue(ARoutineId, Refs) then
    for var R: TReference in Refs do
    begin
      if R.Kind <> REF_KIND_CALL then Continue;
      var B: TEffectSummary;
      if IsIntrinsicReceiver(R.ReceiverText) and (IsPurityAxiom(R.NameText) or BuiltinSummary(R.NameText, B)) then Continue;
      var Args: TArray<string>:= ABody.BareArguments(R.StartLine, R.StartCol);
      var Sigs: TArray<string>:= nil;
      var Asked: Boolean:= False;
      { 2.9 RESOLVE29: what an own container hands out is the routine's own state, as with `N:= FNotes.At(K)` }
      var FromOwn: Boolean:= SameText(R.NameText, LOOKUP_CALL) and (NameInfo(ARoutine, LazyRootKey(R.ReceiverText)).Kind = nkSelf);
      for var K: Integer:= 0 to High(Args) do
      begin
        if (Args[K] = '') or (NameInfo(ARoutine, Args[K]).Kind <> nkAlias) then Continue;
        if not Asked then Sigs:= CalleeSignatures(ARoutineId, R);
        Asked:= True;
        for var Sig: string in Sigs do
          if IsVarOrOutParam(Sig, K) then ABody.Seed(Args[K], if FromOwn then OwnReach else TReach.Anything);
      end;
    end;
  var Nested: TList<Integer>;
  if FChildrenOf.TryGetValue(ARoutineId, Nested) then
    for var C: Integer in Nested do SeedVarArguments(ARoutine, FRoutines[C].Id, ABody);
end;

{ A nested routine sees the enclosing routine's local references with what the enclosing routine assigned to them. The
  enclosing routine's parameters are not this routine's, so they turn into an unknown target. }
procedure TPurityRun.SeedOuterLocals(const ARoutine: TSymbol; const ALines: TArray<string>; ABody: TPointerBody);
begin
  var Up: TSymbol:= SymbolById(ARoutine.ParentId);
  if (Up.Id <= 0) or not (Up.Kind in ROUTINE_KINDS) then Exit;
  var Outer: TPointerBody:= BodyOf(Up, ALines);
  while (Up.Id > 0) and (Up.Kind in ROUTINE_KINDS) do
  begin
    var Names: TNameSet;
    if FLocalsOf.TryGetValue(Up.Id, Names) then
      for var N: string in Names.Keys do
      begin
        var Own: TNameInfo;
        if LocalInfo(ARoutine, N, Own) or (NameInfo(ARoutine, N).Kind <> nkAlias) then Continue;
        var R: TReach:= Outer.ReachOfName(N);
        if Length(R.Params) > 0 then R.Unknown:= True;
        R.Params:= nil;
        ABody.Seed(N, R);
      end;
    Up:= SymbolById(Up.ParentId);
  end;
end;

{ The tokens and assignments of ARoutine, a routine of the file being scanned. }
function TPurityRun.BodyOf(const ARoutine: TSymbol; const ALines: TArray<string>): TPointerBody;
begin
  if FBodies.TryGetValue(ARoutine.Id, Result) then Exit;
  var Nested: TArray<TLineRange>:= nil;
  var Kids: TList<Integer>;
  if FChildrenOf.TryGetValue(ARoutine.Id, Kids) then
    for var C: Integer in Kids do
      if FRoutines[C].ImplStartLine > 0 then
        Nested:= Nested + [TLineRange.Create(FRoutines[C].ImplStartLine, FRoutines[C].ImplEndLine)];
  Result:= TPointerBody.Create(ALines, ARoutine.ImplStartLine, ARoutine.ImplEndLine, Nested);
  FBodies.Add(ARoutine.Id, Result);
  var Sym: TSymbol:= ARoutine;
  Result.Lookup:= function(const AKey: string): TNameInfo
    begin
      Result:= NameInfo(Sym, AKey);
    end;
  Result.IsCast:= function(const AKey: string): Boolean
    begin
      Result:= IsCastName(AKey);
    end;
  SeedOuterLocals(ARoutine, ALines, Result);
  SeedVarArguments(ARoutine, ARoutine.Id, Result);
end;

{ Records in FReach the local references of the routine, and of the routines around it, that can point into memory
  that is not the routine's own. Classify reads it, during the scan and in the fixpoint. }
procedure TPurityRun.CollectReach(AIndex: Integer; const ALines: TArray<string>);
  procedure Keep(const AKey: string);
  begin
    if NameInfo(FRoutines[AIndex], AKey).Kind <> nkAlias then Exit;
    var R: TReach:= BodyOf(FRoutines[AIndex], ALines).ReachOfName(AKey);
    if R.IsForeign or R.OuterFrame then FReach.AddOrSetValue(NameKey(FRoutines[AIndex].Id, AKey), R);
  end;
begin
  if FRoutines[AIndex].ImplStartLine <= 0 then Exit;
  for var O: TPair<string, string> in BodyOf(FRoutines[AIndex], ALines).Overlays do
    FOverlaid.AddOrSetValue(NameKey(FRoutines[AIndex].Id, O.Key), O.Value);
  for var N: string in FCtx[AIndex].Locals.Keys do Keep(N);
  if FRoutines[AIndex].Kind in [skFunction, skMethod] then Keep(NAME_RESULT);
  for var P: TPair<string, Integer> in FCtx[AIndex].Params do
    if (NameInfo(FRoutines[AIndex], P.Key).Kind = nkParam) and not IsVarOrOutParam(FRoutines[AIndex].Signature, P.Value) then
    begin
      var Declared: string;
      if FFileTypes.TryGetValue(NameKey(FRoutines[AIndex].Id, P.Key), Declared) and (TypeClassOf(Declared) = tyReference) then
        FCopiedRefs.AddOrSetValue(NameKey(FRoutines[AIndex].Id, P.Key), True);
    end;
  for var N: string in BodyOf(FRoutines[AIndex], ALines).AddressedNames do
    if NameInfo(FRoutines[AIndex], N).Kind = nkValue then FAddressed.AddOrSetValue(NameKey(FRoutines[AIndex].Id, N), True);
end;

{ The writes through a pointer, an array or a cast, inline assembler, and the calls through an expression. }
procedure TPurityRun.AddPointerWrites(AIndex: Integer; const ALines: TArray<string>; var ASum: TEffectSummary; var AChanged: Boolean);
begin
  if FRoutines[AIndex].ImplStartLine <= 0 then Exit;
  var Body: TPointerBody:= BodyOf(FRoutines[AIndex], ALines);
  if Length(Body.AsmBlocks) > 0 then ASum.AddFlag(efUnknown, WITNESS_ASM, AChanged);
  if Body.CallsExpression then ASum.AddFlag(efUnknown, WITNESS_EXPRESSION_CALL, AChanged);
  if Body.Raises then ASum.AddFlag(efUnknown, WITNESS_RAISES, AChanged);
  for var W: TPointerWrite in Body.PointerWrites do
  begin
    for var K: Integer in W.Reach.Params do
      ASum.AddParam(K, 'writes ' + W.Text + ' (through parameter #' + IntToStr(K) + ')', AChanged);
    { a table the routine also answers from may be a private cache: not proven, and no effect to name either }
    var IsMemo: Boolean:= W.Reach.OwnFields and not W.Reach.GlobalState and EndsStr(']', W.Text) and IsMemoField(AIndex, LazyRootKey(W.Text), ALines);  { 2.9 W56 }
    if IsMemo or W.IsCacheFill and (W.Reach.OwnFields or W.Reach.GlobalState) then
      ASum.AddFlag(efUnknown, 'fills ' + W.Text + WITNESS_MAYBE_CACHE, AChanged)
    else
    begin
      if W.Reach.OwnFields then ASum.AddFlag(efSelfFields, 'writes ' + W.Text + ' (through a field)', AChanged);
      if W.Reach.GlobalState then ASum.AddFlag(efGlobal, 'writes ' + W.Text + ' (non-local)', AChanged);
    end;
    if W.Reach.OuterFrame then ASum.AddFlag(efOuterFrame, 'writes ' + W.Text + WITNESS_OUTER_FRAME, AChanged);
    if W.Reach.Unknown then ASum.AddFlag(efUnknown, 'writes ' + W.Text + ' (target not followed)', AChanged);
  end;
end;

procedure TPurityRun.ScanRoutine(AIndex: Integer; const ALines: TArray<string>; ARefs: TList<TReference>; AShallow: Boolean);
var
  Sum      : TEffectSummary;
  Changed  : Boolean;
  Facts    : TSymbolFacts;
  Scan     : TBodyScan;
  Gated    : Boolean;
  UseList  : TList<TCalleeUse>;
  CallLine : Integer;
  CallCol  : Integer;
begin
  Sum:= Default(TEffectSummary);
  Changed:= False;
  UseList:= TList<TCalleeUse>.Create;
  try
    FRaisesHere:= BodyEndsInRaise(ALines, FRoutines[AIndex].ImplStartLine, FRoutines[AIndex].ImplEndLine);
    FLazyRegions.Clear;
    FMemoLookups.Clear;
    FOwnBuilders.Clear;
    FRefsAt.Clear;
    FAppends:= apUnknown;
    if FFacts.TryGetValue(FRoutines[AIndex].Id, Facts) then
      ApplyFacts(AIndex, ALines, Facts, Sum, Changed);
    var Tk0: Int64:= TStopwatch.GetTimeStamp;
    Scan:= ScanBody(AIndex, ALines);
    Inc(FTkBody, TStopwatch.GetTimeStamp - Tk0);
    if Scan.HasWith then Sum.AddFlag(efUnknown, WITNESS_WITH, Changed);
    if FSharedLines.ContainsKey(FRoutines[AIndex].ImplStartLine) or FSharedLines.ContainsKey(FRoutines[AIndex].ImplEndLine) then
      Sum.AddFlag(efUnknown, WITNESS_SHARED_LINE, Changed);
    Gated:= (Scan.HasVarBlock or Scan.HasInlineVar) and (FCtx[AIndex].OwnLocals.Count = 0);
    if Gated then
    begin
      Sum.AddFlag(efUnknown, WITNESS_GATED, Changed);
      Inc(FStats.GatedIncomplete);
    end;
    if not (AShallow or Gated) then CollectReach(AIndex, ALines);
    if Scan.HasBareInherited then AddInheritedUse(AIndex, Sum, Changed, UseList);
    if ARefs <> nil then
    begin
      Tk0:= TStopwatch.GetTimeStamp;
      CollectEscapes(AIndex, ALines, ARefs);
      Inc(FTkEsc, TStopwatch.GetTimeStamp - Tk0);
      CollectMemoStatics(AIndex, ALines, ARefs);
      CollectSentinelGlobals(AIndex, ALines, ARefs);
      AddSelfLazyFields(AIndex, ALines, ARefs);
      if not Gated then AddVarFieldWrites(AIndex, ALines, ARefs, Sum, Changed);
      Tk0:= TStopwatch.GetTimeStamp;
      CallLine:= 0;
      CallCol:= 0;
      AddOperatorUses(AIndex, ARefs, ALines, Sum, Changed, UseList);
      for var R in ARefs do
      begin
        if (R.Kind = REF_KIND_READ) or (R.Kind = REF_KIND_MEMBER) then SubscriptRef(AIndex, R, ALines, Sum, Changed, UseList);
        if R.Kind = REF_KIND_WRITE then
        begin
          { Under the gate a name absent from the local table proves nothing. }
          if not Gated then NonLocalWrite(AIndex, R, Sum, Changed);
        end
        else if R.Kind = REF_KIND_CALL then
        begin
          CallLine:= R.StartLine;
          CallCol:= R.StartCol;
          CallRef(AIndex, R, ALines, Sum, Changed, UseList);
        end
        else if R.Kind = REF_KIND_READ then
        begin
          { 1.51.1 B04: a bare read the index bound to a LIBRARY function as a paren-less call
            (`if AFlag and BumpCounter then`) is a call -- the library summary, or unbound `?`. }
          if R.ExternalKind = EXTERNAL_KIND_PARENLESS_CALL then
            CallRef(AIndex, R, ALines, Sum, Changed, UseList)
          { PURITYRECV25: a bare read the resolver bound to a PROJECT routine by a call edge is a
            paren-less call too -- most often a receiver (`GetBag.Count`, `Self.GetBag.Count`,
            `GetBag.Bump.Value`). Before, it was dropped and the caller read as effect-free while
            the callee writes state. An 'address' edge (`M:= GetBag`) still runs nothing (CallRef). }
          else if IsBound(R) then
            CallRef(AIndex, R, ALines, Sum, Changed, UseList)
          { 2.8: X:= Random, and without a library index X:= Now: a name nobody resolved may be a function }
          else if MayBeUnknownCall(AIndex, R, ALines) then
            Sum.AddFlag(efUnknown, 'reads ' + R.NameText + ' (unbound name, may be a call)', Changed)
          { FIX-3 part 2: a paren-less read of a procedural-type variable runs
            whatever it holds -- an unknown callee. }
          else if IsProcTypedTarget(R.SymbolId) and IsImplicitProcCall(ALines, R) then
            Sum.AddFlag(efUnknown, 'reads procedural variable ' + R.NameText + ' (implicit call, target not followed)', Changed);
        end
        else if R.Kind = REF_KIND_MEMBER then
        begin
          { `X.Foo(...)` is a call ref AND a member-access ref at one position;
            the call ref carries the binding, the twin carries nothing. }
          if (R.StartLine = CallLine) and (R.StartCol = CallCol) then Continue;
          MemberRef(AIndex, R, ALines, Sum, Changed, UseList);
        end;
      end;
      Inc(FTkRefLoop, TStopwatch.GetTimeStamp - Tk0);
    end;
    { Last, so a concrete witness found above (a field write from the facts)
      keeps the witness slot; the flag alone already makes the verdict '?'. }
    if not (AShallow or Gated) then AddPointerWrites(AIndex, ALines, Sum, Changed);
    if AShallow then Sum.AddFlag(efUnknown, WITNESS_SHALLOW, Changed);
    LocaliseLazyUses(UseList);
    FLocal[AIndex]:= Sum;
    FUses[AIndex]:= UseList.ToArray;
  finally
    UseList.Free;
  end;
end;

{ ------------------------------------------------------------------ fixpoint }

{ Lexes one call site's arguments on first need (P7) and classifies them
  against the CALLER's names; cached on the use so a line is lexed once. }
procedure TPurityRun.LexUse(AIndex, AUse: Integer);
var
  U    : TCalleeUse;
  Lines: TArray<string>;
  Texts: TArray<string>;
  T0   : Int64;
begin
  T0:= TStopwatch.GetTimeStamp;
  U:= FUses[AIndex][AUse];
  if LinesOf(U.FileId, Lines) and LexCallArguments(Lines, U.Line, U.ColAfter, Texts) then
  begin
    SetLength(U.Args, Length(Texts));
    for var K: Integer:= 0 to High(Texts) do
    begin
      U.Args[K]:= if U.IsIntrinsic then ClassifyVariable(AIndex, Texts[K]) else Classify(AIndex, Texts[K]);
      { PURITYLAZY25: the new object a lazy creation block passes to a routine that fills it }
      if (U.Args[K].Cls = acSelfOrField) and MatchStr(LazyRootKey(U.Args[K].Text), U.LazyArgs) then U.Args[K].Cls:= acLocal;
    end;
    U.ArgsKnown:= True;
  end
  else
  begin
    U.Args:= nil;
    U.ArgsKnown:= False;
    Inc(FStats.UnlexableCalls);
  end;
  U.ArgsLexed:= True;
  FUses[AIndex][AUse]:= U;
  Inc(FLexTicks, TStopwatch.GetTimeStamp - T0);
end;

{ Folds use AUse of routine AIndex into ASum: the callee's CURRENT summary,
  translated through the call site. The one place both the fixpoint and the
  witness pass apply a use, so the two cannot disagree on what a use adds. }
procedure TPurityRun.ApplyUse(AIndex, AUse: Integer; var ASum: TEffectSummary; var AChanged: Boolean);
var
  T        : Integer;
  CalleeSum: TEffectSummary;
begin
  if FUses[AIndex][AUse].IsBuiltin then CalleeSum:= FUses[AIndex][AUse].Builtin
  else if FIndexOf.TryGetValue(FUses[AIndex][AUse].TargetId, T) then CalleeSum:= FSummary[T]
  else
  begin
    { BoundCall and AddInheritedUse both admit only targets that own a
      facts row, so this is unreachable today -- and it FAILS CLOSED
      anyway. Skipping the use would drop the callee's effects and move
      the caller TOWARDS proven, which is the one direction a purity
      verdict must never drift on its own. }
    ASum.AddFlag(efUnknown,
      'calls ' + FUses[AIndex][AUse].Name + ' (callee lost its facts row between load and fixpoint)', AChanged);
    Exit;
  end;
  if FUses[AIndex][AUse].DropGlobal then Exclude(CalleeSum.Flags, efGlobal);   { PURITYRAISE25: GlobalDropped }
  if FUses[AIndex][AUse].IsMemoFill and (efSelfFields in CalleeSum.Flags) then
  begin
    Exclude(CalleeSum.Flags, efSelfFields);
    ASum.AddFlag(efUnknown, 'fills ' + FUses[AIndex][AUse].Receiver.Text + WITNESS_MAYBE_CACHE, AChanged);
  end;
  if FUses[AIndex][AUse].IsWordFill and (efGlobal in CalleeSum.Flags) then
  begin
    Exclude(CalleeSum.Flags, efGlobal);
    ASum.AddFlag(efUnknown, 'fills TrueBoolStrs and FalseBoolStrs' + WITNESS_MAYBE_CACHE, AChanged);
  end;
  { 2.8: every enclosing frame is this routine's own or that of a routine nested in it }
  if not FCtx[AIndex].Nested then Exclude(CalleeSum.Flags, efOuterFrame);
  if (Length(CalleeSum.Params) > 0) and not FUses[AIndex][AUse].ArgsLexed then LexUse(AIndex, AUse);
  TranslateCallee(CalleeSum, FUses[AIndex][AUse].Name, FUses[AIndex][AUse].Args, FUses[AIndex][AUse].ArgsKnown,
    FUses[AIndex][AUse].Receiver, ASum, AChanged);
end;

procedure TPurityRun.FixPoint;
var
  CallersOf: TObjectDictionary<Int64, TList<Integer>>;
  Callers  : TList<Integer>;
  Queue    : TQueue<Integer>;
  InQueue  : TArray<Boolean>;
  I        : Integer;
  Changed  : Boolean;
begin
  CallersOf:= TObjectDictionary<Int64, TList<Integer>>.Create([doOwnsValues]);
  Queue:= TQueue<Integer>.Create;
  try
    SetLength(InQueue, Length(FRoutines));
    for I:= 0 to High(FRoutines) do
    begin
      { INCR18 step 4: outside the scope the stored verdict is a CONSTANT -- never queued,
        never a caller of anything queued, read by the uses that target it. }
      if not FInScope[I] then
      begin
        FSummary[I]:= StoredSummary(I);
        Continue;
      end;
      FSummary[I]:= FLocal[I];
      FSummary[I].Params:= Copy(FLocal[I].Params);   { the witness pass reads FLocal again: no shared array }
      for var U in FUses[I] do
        if U.TargetId <> 0 then
        begin
          if not CallersOf.TryGetValue(U.TargetId, Callers) then
          begin
            Callers:= TList<Integer>.Create;
            CallersOf.Add(U.TargetId, Callers);
          end;
          Callers.Add(I);
        end;
      Queue.Enqueue(I);
      InQueue[I]:= True;
    end;
    FVisits:= 0;
    { Monotone over a finite lattice: each visit can only ADD flags or
      ordinals to FSummary[I] (ordinals are bounded by the caller's own
      parameter count, P3), and a caller is re-queued only when its callee
      actually changed -- so the queue drains. }
    while Queue.Count > 0 do
    begin
      I:= Queue.Dequeue;
      InQueue[I]:= False;
      Inc(FVisits);
      Changed:= False;
      for var J:= 0 to High(FUses[I]) do ApplyUse(I, J, FSummary[I], Changed);
      if Changed and CallersOf.TryGetValue(FRoutines[I].Id, Callers) then
        for var C in Callers do
          if not InQueue[C] then
          begin
            Queue.Enqueue(C);
            InQueue[C]:= True;
          end;
    end;
    if FScopeCount > 0 then FStats.Rounds:= (FVisits + FScopeCount - 1) div FScopeCount;
  finally
    Queue.Free;
    CallersOf.Free;
  end;
end;

{ INCR18 step 4: THE WITNESS IS A FUNCTION OF THE FIXPOINT, NOT OF THE QUEUE ORDER.
  AddFlag / AddParam keep the FIRST change as the witness, and inside the
  fixpoint that is whichever callee happened to have grown when the caller was
  visited -- so a scoped run, whose outside callees enter already final, would
  name a different first blocker than a whole run on the same database, for
  the same verdict. Re-deriving each witness here from the routine's own local
  summary plus its callees' FINAL summaries makes it depend on the answer
  alone. The flags are the fixpoint equation itself, so they come out
  unchanged; only the witness is replaced, and only when they agree.

  WHICH USE NAMES THE BLOCKER. Call order alone is not enough: inside a cycle
  it can make every member point at another member (A1 -> "calls B1", B1 ->
  "calls A1") and the chain of witnesses never reaches the write that caused
  them -- run_purity_stage check 9 is exactly that shape. So, per strongly
  connected component of the call graph:
    1. the routine's own LOCAL effect, when it has one;
    2. else a contributing use whose callee is OUTSIDE the component (or a
       built-in), in call order -- such a routine is a source of the component;
    3. else the contributing in-component callee NEAREST a source (BFS over
       the component's contributing edges), ties in call order.
  The witness chain then strictly descends and always ends at a real write.
  An implicit use counts as one that leaves the component (InScopeTarget).
  A component that holds a routine of the scope lies wholly inside it (its
  members are each other's transitive callers), so the components, and with
  them every witness, are the same in a scoped and a whole run.
  This is what changes symbol_facts.effect_witness on a database written by an
  earlier engine, and why the change bills DRAGLINT_RESOLVER_VERSION. }

{ True when use AUse of AIndex calls a routine of the scope; ATarget is it. 2.10: an implicit use never does. A scoped run
  may stand on one side of it only, and the components, and with them the witness, would differ from a whole run's. }
function TPurityRun.InScopeTarget(AIndex, AUse: Integer; out ATarget: Integer): Boolean;
begin
  Result:= (not FUses[AIndex][AUse].IsBuiltin) and (not FUses[AIndex][AUse].IsImplicit) and FIndexOf.TryGetValue(FUses[AIndex][AUse].TargetId, ATarget)  // dl:ok index-possibly-out-of-range@63d3 -- REVIEWED 2026-12-27 (INCR18 step 4): a per-routine parallel array, SetLength'd to Length(FRoutines) (Load, DetermineScope, ComputeComponents, ComputeSourceRanks) before any index over FRoutines reaches it
           and FInScope[ATarget];  // dl:ok index-possibly-out-of-range@9d48 -- REVIEWED 2026-11-19 (INCR18 step 4): a per-routine parallel array, SetLength'd to Length(FRoutines) (Load, DetermineScope, ComputeComponents, ComputeSourceRanks) before any index over FRoutines reaches it
end;

{ True when use AUse of AIndex stays inside AIndex's own component. }
function TPurityRun.SameComp(AIndex, AUse: Integer): Boolean;
var
  T: Integer;
begin
  Result:= InScopeTarget(AIndex, AUse, T) and (FComp[T] = FComp[AIndex]);
end;

{ Strongly connected components of the scope's call graph (Tarjan, iterative:
  a recursive walk would overflow on a deep call chain). FComp[I] is the
  component id, -1 outside the scope. }
procedure TPurityRun.ComputeComponents;
var
  Low, Num: TArray<Integer>;
  OnStack : TArray<Boolean>;
  Stack   : TStack<Integer>;
  Work    : TStack<TPair<Integer, Integer>>;   // (routine, next use to try)
  Counter : Integer;
  NComp   : Integer;
  V, J, T : Integer;

  { Advances V's frame from use J: descends into the first unvisited target
    (True), or lowers V's link over the visited ones and reports done. }
  function Descend: Boolean;
  begin
    Result:= False;
    while J <= High(FUses[V]) do
    begin
      if InScopeTarget(V, J, T) then
      begin
        if Num[T] < 0 then
        begin
          Work.Push(TPair<Integer, Integer>.Create(V, J + 1));
          Work.Push(TPair<Integer, Integer>.Create(T, 0));
          Exit(True);
        end;
        if OnStack[T] then Low[V]:= Min(Low[V], Num[T]);
      end;
      Inc(J);
    end;
  end;

  procedure CloseComponent;
  begin
    repeat
      T:= Stack.Pop;
      OnStack[T]:= False;
      FComp[T]:= NComp;
    until T = V;
    Inc(NComp);
  end;

begin
  SetLength(FComp, Length(FRoutines));
  SetLength(Low, Length(FRoutines));
  SetLength(Num, Length(FRoutines));
  SetLength(OnStack, Length(FRoutines));
  for var I:= 0 to High(FRoutines) do
  begin
    FComp[I]:= -1;
    Num[I]:= -1;
  end;
  Counter:= 0;
  NComp:= 0;
  Stack:= TStack<Integer>.Create;
  Work := TStack<TPair<Integer, Integer>>.Create;
  try
    for var Root:= 0 to High(FRoutines) do
    begin
      if (not FInScope[Root]) or (Num[Root] >= 0) then Continue;
      Work.Push(TPair<Integer, Integer>.Create(Root, 0));
      while Work.Count > 0 do
      begin
        V:= Work.Peek.Key;
        J:= Work.Pop.Value;
        if J = 0 then
        begin
          Num[V]:= Counter;
          Low[V]:= Counter;
          Inc(Counter);
          Stack.Push(V);
          OnStack[V]:= True;
        end;
        if Descend then Continue;
        if Low[V] = Num[V] then CloseComponent;
        { Back in the parent (its resume frame is next): a child still on the
          stack shares the parent's component and lowers its link. }
        if (Work.Count > 0) and OnStack[V] then Low[Work.Peek.Key]:= Min(Low[Work.Peek.Key], Low[V]);
      end;
    end;
  finally
    Work.Free;
    Stack.Free;
  end;
end;

{ FContrib[I][J]: use J adds anything at all. FRank[I]: 0 for a SOURCE of its
  component (a local effect, or a contributing use that leaves the component or
  is a built-in), else the BFS distance to one over contributing in-component
  uses; MaxInt when it has no effect. }
procedure TPurityRun.ComputeSourceRanks;
var
  RevIn  : TObjectDictionary<Integer, TList<Integer>>;
  Queue  : TQueue<Integer>;
  Probe  : TEffectSummary;
  Changed: Boolean;
  Source : Boolean;
  T      : Integer;
  L      : TList<Integer>;
begin
  SetLength(FContrib, Length(FRoutines));
  SetLength(FRank, Length(FRoutines));
  RevIn:= TObjectDictionary<Integer, TList<Integer>>.Create([doOwnsValues]);
  Queue:= TQueue<Integer>.Create;
  try
    for var I:= 0 to High(FRoutines) do
    begin
      FRank[I]:= MaxInt;
      if not FInScope[I] then Continue;
      SetLength(FContrib[I], Length(FUses[I]));
      Source:= not FLocal[I].IsEffectFree;
      for var J:= 0 to High(FUses[I]) do
      begin
        Probe:= Default(TEffectSummary);
        Changed:= False;
        ApplyUse(I, J, Probe, Changed);
        FContrib[I][J]:= Changed;
        if not Changed then Continue;
        if not SameComp(I, J) then
        begin
          Source:= True;
          Continue;
        end;
        InScopeTarget(I, J, T);
        if not RevIn.TryGetValue(T, L) then
        begin
          L:= TList<Integer>.Create;
          RevIn.Add(T, L);
        end;
        L.Add(I);
      end;
      if Source then
      begin
        FRank[I]:= 0;
        Queue.Enqueue(I);
      end;
    end;
    while Queue.Count > 0 do
    begin
      T:= Queue.Dequeue;
      if not RevIn.TryGetValue(T, L) then Continue;
      for var C in L do
        if FRank[C] = MaxInt then
        begin
          FRank[C]:= FRank[T] + 1;
          Queue.Enqueue(C);
        end;
    end;
  finally
    Queue.Free;
    RevIn.Free;
  end;
end;

{ AIndex's summary rebuilt in WITNESS order -- local, then the uses that leave
  the component in call order, then (while the witness is empty or only a gap)
  the in-component uses nearest a source -- and finally every use, so the flags
  are complete. }
function TPurityRun.CanonicalSummaryOf(AIndex: Integer): TEffectSummary;
var
  Changed: Boolean;
  Best   : Integer;
  T      : Integer;
begin
  Result:= FLocal[AIndex];
  Result.Params:= Copy(FLocal[AIndex].Params);   { AddParam must not write through to FLocal }
  Changed:= False;
  for var J:= 0 to High(FUses[AIndex]) do
    if FContrib[AIndex][J] and not SameComp(AIndex, J) then ApplyUse(AIndex, J, Result, Changed);
  if (Result.Witness = '') or Result.WitnessIsGap then
  begin
    Best:= MaxInt;
    for var J:= 0 to High(FUses[AIndex]) do
      if FContrib[AIndex][J] and SameComp(AIndex, J) and InScopeTarget(AIndex, J, T) then Best:= Min(Best, FRank[T]);
    for var J:= 0 to High(FUses[AIndex]) do
      if FContrib[AIndex][J] and SameComp(AIndex, J) and InScopeTarget(AIndex, J, T) and (FRank[T] = Best) then
        ApplyUse(AIndex, J, Result, Changed);
  end;
  for var J:= 0 to High(FUses[AIndex]) do ApplyUse(AIndex, J, Result, Changed);
end;

procedure TPurityRun.CanonicalWitnesses;
var
  W: TEffectSummary;
begin
  ComputeComponents;
  ComputeSourceRanks;
  for var I:= 0 to High(FRoutines) do
  begin
    if not FInScope[I] then Continue;
    W:= CanonicalSummaryOf(I);
    if W.Encode = FSummary[I].Encode then FSummary[I].Witness:= W.Witness;
  end;
end;

{ --------------------------------------------------------------------- write }

procedure TPurityRun.WriteVerdicts;
var
  Rows: TList<TEffectFactRow>;
  Row : TEffectFactRow;
begin
  FStats.Routines:= Length(FRoutines);
  FStats.EffectFree:= 0;
  Rows:= TList<TEffectFactRow>.Create;
  try
    for var I:= 0 to High(FRoutines) do
    begin
      { Counted over EVERY routine, so the summary line means the same thing
        on a scoped run; written for the scope only -- an outside row already
        holds exactly this value. }
      if FSummary[I].IsEffectFree then Inc(FStats.EffectFree);
      if not FInScope[I] then Continue;
      Row.SymbolId:= FRoutines[I].Id;
      Row.EffectFree:= Ord(FSummary[I].IsEffectFree);
      Row.Summary:= FSummary[I].Encode;
      Row.Witness:= FSummary[I].Witness;
      Rows.Add(Row);
    end;
    FStore.PutEffectFacts(Rows.ToArray);
  finally
    Rows.Free;
  end;
  { The stamp the NEXT run compares before it takes a scope (InputsStamp). }
  if FStore.GetMetaValue(META_PURITY_INPUTS) <> FInputsNow then FStore.SetMetaValue(META_PURITY_INPUTS, FInputsNow);
  if FStore.GetMetaValue(META_PURITY_IMPLICIT) <> FImplicitNow then FStore.SetMetaValue(META_PURITY_IMPLICIT, FImplicitNow);
end;

procedure TPurityRun.Report(ALoad, AScope, AScan, AFix, AWrite: Double);
var
  Tally  : TList<TPair<string, Integer>>;
  Top    : string;
  Percent: Integer;
begin
  Tally:= TList<TPair<string, Integer>>.Create;
  try
    for var P in FUnbound do Tally.Add(P);
    Tally.Sort(TComparer<TPair<string, Integer>>.Construct(
      function(const L, R: TPair<string, Integer>): Integer
      begin
        Result:= R.Value - L.Value;
        if Result = 0 then Result:= CompareStr(L.Key, R.Key);
      end));
    SetLength(FStats.TopUnbound, Min(TOP_UNBOUND_COUNT, Tally.Count));
    for var I:= 0 to High(FStats.TopUnbound) do
      FStats.TopUnbound[I]:= Tally[I].Key + ' (' + IntToStr(Tally[I].Value) + ')';
  finally
    Tally.Free;
  end;
  Top:= if Length(FStats.TopUnbound) > 0 then string.Join(', ', FStats.TopUnbound) else TOP_NONE;
  Percent:= if FStats.Routines > 0 then Round(FStats.EffectFree * PERCENT_SCALE / FStats.Routines) else 0;
  Writeln(Format('resolve: purity -- %d routine(s), %d effect-free (%d%%), %d unbound call ref(s) [top: %s], ' +
                 '%d unlexable call(s), %d stale file(s), %d gated (local table incomplete), %d pass(es)',
    [FStats.Routines, FStats.EffectFree, Percent, FStats.UnboundCalls, Top,
     FStats.UnlexableCalls, FStats.StaleFiles, FStats.GatedIncomplete, FStats.Rounds]));
  { INCR18 step 4: its own line, so the line above keeps its shape. On a scoped run the
    unbound / unlexable / stale / gated counts and the passes above are the SCOPE's -- the
    routines this run re-derived; routines and effect-free always count every routine. }
  if FScoped then
    Writeln(Format('resolve: purity scope -- %d of %d routine(s) re-derived in %d file(s)%s',
      [FScopeCount, Length(FRoutines), FScopeFiles, (if FScopeNote <> '' then '; ' + FScopeNote else '')]))
  else if FScopeNote <> '' then
    Writeln('resolve: purity scope -- whole database: ' + FScopeNote);
  Flush(Output);
  if TPurityStage.LibraryEffects <> nil then Writeln(Format('resolve: purity library effects -- %d call ref(s) took a library summary, %d distinct target(s)', [FLibBound, FLibCallees.Count]));
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
    Writeln(ErrOutput, Format('purity: load %.1fs (scope %.1fs)  scan %.1fs  lex %.1fs  fixpoint %.1fs  write %.1fs  ' +
                              '(%d visit(s); lex is part of fixpoint; %d file re-read(s) after a line-cache eviction, %d MB cached at the end)',
      [ALoad, AScope, AScan, FLexTicks / TStopwatch.Frequency, AFix, AWrite, FVisits, FLineReReads,
       Round(FLineChars * SizeOf(Char) / BYTES_PER_MB)]));
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
    Writeln(ErrOutput, Format('purity: scan = file %.1fs  refs %.1fs  body %.1fs  escapes %.1fs  ref-loop %.1fs; symbol lookups %d: single-row fetches %d in %.2fs, per-file preload %d row(s) in %.2fs',
      [FTkFile / TStopwatch.Frequency, FTkRefs / TStopwatch.Frequency, FTkBody / TStopwatch.Frequency,
       FTkEsc / TStopwatch.Frequency, FTkRefLoop / TStopwatch.Frequency,
       FSymLookups, FSymMiss, FTkSym / TStopwatch.Frequency, FPreloadRows, FTkPreload / TStopwatch.Frequency]));
end;

function TPurityRun.Execute: Boolean;
var
  Sw                       : TStopwatch;
  TLoad, TScope, TScan, TFix, TWrite: Double;
begin
  FStats:= Default(TPurityStats);
  Sw:= TStopwatch.StartNew;
  BeatStep('purity load');
  { 2.1 FACTSPEED: the scope, the contexts and the scan ask for the ancestors of every class of the index (one query per
    hop each, 13 s of a one-file library update); one copy of type_ancestors serves them. No type_ancestors
    row is written before WriteVerdicts. }
  FStore.BeginAncestorBulk;
  try
  Load;
  var SwScope: TStopwatch:= TStopwatch.StartNew;
  DetermineScope;
  TScope:= SecondsOf(SwScope);
  LoadBindings;
  BuildContexts;
  TLoad:= SecondsOf(Sw);
  Sw:= TStopwatch.StartNew;
  BeatStep('purity scan', Length(FRoutines));
  ScanFiles;
  TScan:= SecondsOf(Sw);
  Sw:= TStopwatch.StartNew;
  BeatStep('purity fixpoint');
  FixPoint;
  FImplicitNow:= ImplicitStamp;
  if FScoped and (FStore.GetMetaValue(META_PURITY_IMPLICIT) <> FImplicitNow) then Exit(False);
  CanonicalWitnesses;
  TFix:= SecondsOf(Sw);
  finally
    FStore.EndAncestorBulk;
  end;
  Sw:= TStopwatch.StartNew;
  BeatStep('purity write', Length(FRoutines));
  WriteVerdicts;
  TWrite:= SecondsOf(Sw);
  Report(TLoad, TScope, TScan, TFix, TWrite);
  Result:= True;
end;

{ -------------------------------------------------------------- TPurityStage }

class function TPurityStage.Run(const AStore: ISymbolStore): TPurityStats;
var
  R: TPurityRun;
begin
  R:= TPurityRun.Create(AStore);
  try
    if R.Execute then Exit(R.Stats);
  finally
    R.Free;
  end;
  R:= TPurityRun.Create(AStore);
  try
    R.ForcedWhole:= 'the effect of a class operator or of a default property changed (or none was recorded)';
    R.Execute;
    Result:= R.Stats;
  finally
    R.Free;
  end;
end;

end.
