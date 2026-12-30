unit DRagLint.Analysis.Flow.Lattices;  // dl:ok unit-too-large@5352 -- measured 2705 lines (limit 2000); a unit split changes the uses graph, outside the mechanical SLZ batch -- SLZ-S10 2026-11-22

{ Per-routine variable table + concrete data-flow analyses (M2). The variable
  table indexes a routine's locals, params and Result to 0..N-1; lattice values
  are bitsets over those indices. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  TreeSitter,
  DRagLint.Analysis.Cfg,
  DRagLint.Analysis.DataFlow;

type
  /// <summary>Storage class of a routine-scoped variable.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), declaration (DRagLint.Index.DataFlowFacts.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs (DRagLint.Analysis.Flow.Lattices.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TVarKind = (vkLocal, vkParamVar, vkParamOut, vkParamConst, vkParamValue, vkResult);

  /// <summary>A routine-scoped variable: name (lowercased), kind, declared-type
  /// text, declaration position, and whether it is captured by a nested routine.</summary>
  /// <remarks>
  /// v(ADP3 T11): Display carries the ORIGINAL-CASE spelling from the
  /// declaration, which Name deliberately does not -- Name is lowercased because
  /// every lookup here is case-insensitive (Pascal identifiers are). A consumer
  /// that RENDERS a variable to a human needs the spelling the author wrote, and
  /// recovering it from Name is impossible, so it is captured once at Build time
  /// beside it. Every existing consumer matches on Name and is unaffected;
  /// Display is set at every construction site, so it is never ''. Added for
  /// DRagLint.Doc.SymbolFacts' Mutates fact, which names var/out parameters.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddDeclVars (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddInline (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Index.DataFlowFacts.TCollector.ScanBody (DRagLint.Index.DataFlowFacts.pas) (+29 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Flow.Lattices, DRagLint.Analysis.OutParams, DRagLint.Diagnostics.FlowChecks, DRagLint.Doc.SymbolFacts, DRagLint.Index.AliasFacts, DRagLint.Index.DataFlowFacts, DRagLint.Refactor.ExtractMethod</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRoutineVar = record
    Name    : string;
    Display : string;
    Kind    : TVarKind;
    TypeText: string;
    DeclLine: Integer;
    DeclCol : Integer;
    Captured: Boolean;
    { Byte range [ScopeStart, ScopeEnd) in which THIS declaration owns its name.
      ScopeEnd = 0 means the whole routine (params, Result, the var section).
      An inline declaration's scope runs from its name to the end of the
      enclosing block, so a re-declared name gets its own slot (B-14). }
    ScopeStart: Integer;
    ScopeEnd  : Integer;
    { 1.67 EXT-CATCH UBA-1: byte range [HoleStart, HoleEnd) inside the scope where the name is
      NOT this declaration -- the initializer of `var X := <expr>`: dcc reads X there in the
      scope outside the new local (`var Syn:= Lines(SYN)` reads the constant SYN). HoleEnd = 0:
      no hole. }
    HoleStart : Integer;
    HoleEnd   : Integer;
  end;

  /// <summary>Maps a routine's locals/params/Result to dense indices 0..N-1.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.ProcessDefProcs (DRagLint.Diagnostics.DeadCodeChecks.pas), DRagLint.Diagnostics.DeclParityChecks.TParityRun.CheckAccessorBody (DRagLint.Diagnostics.DeclParityChecks.pas), DRagLint.Diagnostics.FlowChecks.CalleeAlwaysDisposes (DRagLint.Diagnostics.FlowChecks.pas) (+104 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Flow.Lattices, DRagLint.Analysis.Liveness, DRagLint.Analysis.OutParams, DRagLint.Diagnostics.DeadCodeChecks, DRagLint.Diagnostics.DeclParityChecks, DRagLint.Diagnostics.FlowChecks, DRagLint.Diagnostics.LeakProof, DRagLint.Diagnostics.UnassignedProof, DRagLint.Doc.SymbolFacts, DRagLint.Index.AliasFacts (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRoutineVarTable = class
  strict private
    FVars  : TList<TRoutineVar>;
    FByName: TDictionary<string, Integer>;
    FMultiDecl: TDictionary<string, Boolean>; { names with more than one declaration slot }
  public
    /// <summary><!-- drag-lint:auto sum -->----- TRoutineVarTable -----</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FVars, FByName, FMultiDecl</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Alias"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FMultiDecl, FByName, FVars</para>
    /// <para>Pure</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Alias"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: FVars.Count.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.ApplyEntryDefs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.EmptyVal (DRagLint.Analysis.Flow.Lattices.pas) (+32 more)</para>
    /// <para>Reads: FVars</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Alias"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Count: Integer;
    /// <summary>Index of ALowerName, or -1 if not a routine-scoped var.</summary>
    /// <param name="ALowerName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: -1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.ApplyEntryDefs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.RegisterRedeclaredDefs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt (DRagLint.Analysis.Flow.Lattices.pas) (+28 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FByName</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Alias"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexOf(const ALowerName: string): Integer;
    /// <summary>The slot of the declaration of ALowerName that is in scope at
    /// byte offset APos: the inline declaration with the latest ScopeStart whose
    /// [ScopeStart, ScopeEnd) contains APos, else the name's first slot.</summary>
    /// <param name="ALowerName">Lower-cased identifier text.</param>
    /// <param name="APos">Byte offset of the referencing identifier in the source.</param>
    /// <returns>Slot index, or -1 when the name is not a routine variable.</returns>
    /// <remarks>
    /// Equals IndexOf unless the routine declares the name more than
    /// once (inline `var` in disjoint blocks) -- each declaration is its own
    /// slot, with its own type and its own assigned-ness (B-14).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.ApplyArrayHandOver (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.ApplyCallArgRebinds (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.ApplyWithRecordEntity (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.Walk (DRagLint.Analysis.Flow.Lattices.pas) (+25 more)</para>
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOf, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt.InHole, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.GetItem</para>
    /// <para>Returns: IndexOf(ALowerName); -1; I</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 34 lines (full implementation)</para>
    /// <para>Reads: FMultiDecl, FVars</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOf"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt.InHole"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexOfAt(const ALowerName: string; APos: Integer): Integer;
    function Get(AIdx: Integer): TRoutineVar;
    /// <param name="AVar"><!-- drag-lint:auto type -->const TRoutineVar</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddDeclVars (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddInline (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Index.DataFlowFacts.TCollector.ScanBody (DRagLint.Index.DataFlowFacts.pas) (+2 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.GetItem</para>
    /// <para>Reads: FByName, FVars, FMultiDecl</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Add(const AVar: TRoutineVar);
    /// <summary>Alias an extra lowercased name to an existing var index (e.g. the
    /// function name -> the Result slot for the `F := value` definition form).</summary>
    /// <param name="ALowerName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIdx"><!-- drag-lint:auto type -->Integer</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddDeclVars (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey</para>
    /// <para>Reads: FByName</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Alias(const ALowerName: string; AIdx: Integer);
    /// <summary>Mark the var at AIdx as captured by a nested routine.</summary>
    /// <param name="AIdx"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.MarkCaptures (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.SetItem</para>
    /// <para>Reads: FVars   Writes: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="System.Generics.Collections.TList.SetItem"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Alias"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure MarkCaptured(AIdx: Integer);
    /// <summary>Build from a `defProc` node: params (with var/out/const modes),
    /// the var sections, inline `var x` decls, an implicit Result for functions,
    /// and capture flags for outer vars referenced inside nested routines.</summary>
    /// <param name="AProc"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="ASkipForeignOverlays">True leaves out a local that is <c>absolute</c> over a field, Self or a global. For the lint rules; what the index stores keeps it.</param>
    /// <returns><!-- drag-lint:auto -->TRoutineVarTable -- Observed: Tbl.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.ProcessDefProcs (DRagLint.Diagnostics.DeadCodeChecks.pas), DRagLint.Diagnostics.DeclParityChecks.TParityRun.CheckAccessorBody (DRagLint.Diagnostics.DeclParityChecks.pas), DRagLint.Diagnostics.FlowChecks.CalleeAlwaysDisposes (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas) (+8 more)</para>
    /// <para>Calls: AbsoluteTargetIdx, AddInline, Default, DRagLint.Analysis.Flow.Lattices.NodeStr, DRagLint.Analysis.Flow.Lattices.OwnNameSegment, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Alias, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddDeclVars, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddInlineVars (+15 more)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeStr"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.OwnNameSegment"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Add"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Alias"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const AProc: TTSNode; const ASrc: TBytes; ASkipForeignOverlays: Boolean = False): TRoutineVarTable;
  end;

  /// <summary>Raised by the DRAGLINT_VERIFY_GEN self-check when the memoised
  /// block gen-set disagrees with a direct transfer.</summary>
  /// <remarks>
  /// Never raised in normal operation. It fires only when TDefiniteAssignment
  /// .Transfer has stopped being gen-only -- the property the memoisation rests
  /// on -- which is a code change, not a data condition. See the remarks on
  /// GenOf.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Transfer (DRagLint.Analysis.Flow.Lattices.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.Flow.Lattices</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EDefAsgnGenMismatch = class(Exception);

  /// <summary>Definite-assignment lattice value: `Must`[i] = var i assigned on
  /// EVERY path here; `May`[i] = on SOME path.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Join (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect (DRagLint.Analysis.Flow.Lattices.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Flow.Lattices, DRagLint.Diagnostics.FlowChecks, DRagLint.V154.FLOW.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDefAsgnVal = record
    Must: TArray<Boolean>;
    May : TArray<Boolean>;
  end;

  /// <summary>Callback answering whether AMemberName, invoked via the dot operator
  /// on a local declared as ATypeText, should count as a DEFINITION of that local
  /// (fed into ACallDefs) rather than a plain read.</summary>
  /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AMemberName"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// Backs the used-before-assignment fix for a record local initialised
  /// through its own method (e.g. <c>St.Reset;</c> before any field of St is
  /// read) -- see CollectReadsAndCallDefs. A CLASS reference is deliberately NOT
  /// eligible for this treatment anywhere this predicate is implemented: a method
  /// call on an uninitialised class reference is a genuine nil-dereference bug and
  /// must keep being flagged, whereas a record is stack memory that always exists,
  /// so a method call on it is a normal (and idiomatic, parameterless-constructor-
  /// style) way to establish its initial state. Nil on every store-free
  /// CollectReadsAndCallDefs caller -- every dot-access then keeps today's
  /// plain-read behaviour, so the bare lint path (no ISymbolStore) is unaffected.
  /// An EMPTY AMemberName asks only whether ATypeText is a record type (used by
  /// ApplyWithRecordEntity for `with Rec do`, B-14).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.ApplyWithRecordEntity (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.AssignmentDefIndex (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create (DRagLint.Analysis.Flow.Lattices.pas) (+5 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRecordMethodDefPredicate = reference to function(const ATypeText, AMemberName: string): Boolean;

const
  /// <summary>The member name that asks a TRecordMethodDefPredicate whether the type is a static array of records.</summary>
  RECORD_ELEMENT = '[]';

type

  /// <summary>How a callee receives one parameter: by reference (var/out, so
  /// passing a local DEFINES it) or by value (value/const, so passing a local
  /// READS it). pmUnknown when the callee or that position cannot be
  /// resolved.</summary>
  /// <remarks>
  /// pmUnknown is not a third policy -- it selects TODAY'S conservative
  /// behaviour, in which the argument goes into BOTH lists. That is what makes
  /// this change gap-free: an unresolvable callee cannot lose a true positive.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), declaration (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.OracleCheckPM (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.OracleHitPM (DRagLint.Diagnostics.FlowChecks.pas) (+18 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParamMode = (pmUnknown, pmValue, pmConst, pmVar, pmOut);

  /// <summary>Resolve the parameter mode at 0-based position AIndex of the
  /// routine named ACalleeName.</summary>
  /// <param name="ACalleeName"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AIndex"><!-- drag-lint:auto type -->Integer</param>
  /// <returns><!-- drag-lint:auto type -->TParamMode</returns>
  /// <remarks>
  /// Backs the used-before-assignment fix for SHAPE C
  /// (INBOX-used-before-assignment-false-positives): `ReadFile(H, Buf[0], ...)`
  /// reported Buf as used-before-assignment on the very line that FILLS it,
  /// because an indexed argument takes the generic read walk while only a BARE
  /// identifier was treated as a possible var/out def. Nothing SYNTACTIC
  /// separates `ReadFile(H, Buf[0], ...)` from `Writeln(Arr[0])`, which must
  /// keep firing -- only the callee's signature does, and it is already in the
  /// index.
  /// It closes the mirror-image FALSE NEGATIVE at the same time, which is why
  /// the two were fixed together: a bare identifier passed BY VALUE was recorded
  /// as a possible def and never as a read, so a never-assigned local passed to
  /// a value parameter reported nothing at all.
  /// Nil on every store-free caller (the bare `lint &lt;file>` path has no
  /// ISymbolStore), and nil returns pmUnknown everywhere, so that path keeps
  /// today's behaviour exactly.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.ApplyCallArgRebinds (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.ForEachRebindingArg (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.PointerOnlyReads (DRagLint.Analysis.Flow.Lattices.pas) (+23 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParamModeLookup = reference to function(const ACalleeName: string; AIndex: Integer): TParamMode;

  /// <summary>Forward must+may definite-assignment analysis.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.JudgeAll (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Step (DRagLint.V154.FLOW.Support.pas)</para>
  /// <para>Used in units: DRagLint.Diagnostics.FlowChecks, DRagLint.V154.FLOW.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDefiniteAssignment = class(TInterfacedObject, IDataFlowAnalysis<TDefAsgnVal>)
  strict private
    FVars: TRoutineVarTable;
    FSrc : TBytes;
    FIsRecordMethodDef: TRecordMethodDefPredicate;
    { Forwarded verbatim to every CollectReadsAndCallDefs call Transfer makes.
      Deliberately NOT given to the liveness/escape/freed lattices: those back
      other rules (dead-store, escape), and reclassifying a call argument there
      would move findings this change has no evidence about. }
    FParamMode: TParamModeLookup;
    { PER-BLOCK GEN-SET MEMO, keyed by TCfgBlock.Index. One entry per block of
      the ONE CFG this instance serves (TDefiniteAssignment is constructed fresh
      per routine, immediately before its solve), so block indices cannot
      collide across routines. }
    FGen: TArray<TDefAsgnVal>;
    FGenValid: TArray<Boolean>;
    /// <returns><!-- drag-lint:auto type -->TDefAsgnVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.GenOf (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Direction"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EmptyVal: TDefAsgnVal;
    /// <param name="ABlock"><!-- drag-lint:auto type -->const TCfgBlock</param>
    /// <param name="AIn"><!-- drag-lint:auto type -->const TDefAsgnVal</param>
    /// <returns><!-- drag-lint:auto type -->TDefAsgnVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.GenOf (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Transfer (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.IsValuedExit, DRagLint.Analysis.Flow.Lattices.ApplyArrayHandOver, DRagLint.Analysis.Flow.Lattices.ApplyEntryDefs, DRagLint.Analysis.Flow.Lattices.ApplyWithRecordEntity, DRagLint.Analysis.Flow.Lattices.AssignmentDefIndex, DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOf, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FVars, FSrc, FIsRecordMethodDef, FParamMode</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.IsValuedExit"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.ApplyArrayHandOver"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.ApplyEntryDefs"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.ApplyWithRecordEntity"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.AssignmentDefIndex"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TransferDirect(const ABlock: TCfgBlock; const AIn: TDefAsgnVal): TDefAsgnVal;
    /// <param name="ABlock"><!-- drag-lint:auto type -->const TCfgBlock</param>
    /// <returns><!-- drag-lint:auto -->TDefAsgnVal -- Observed: FGen[ABlock.Index].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Transfer (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.EmptyVal, DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect</para>
    /// <para>Reads: FGen, FGenValid   Writes: FGen, FGenValid</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.EmptyVal"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GenOf(const ABlock: TCfgBlock): TDefAsgnVal;
  public
    /// <summary>----- TDefiniteAssignment -----</summary>
    /// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
    /// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="AIsRecordMethodDef">Optional (nil on the store-free path);
    /// forwarded verbatim to every CollectReadsAndCallDefs call Transfer makes, so
    /// a record local initialised through its own method is Must-assigned from
    /// that call onward (see TRecordMethodDefPredicate).</param>
    /// <param name="AParamMode"><!-- drag-lint:auto type -->const TParamModeLookup = nil</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.JudgeAll (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Step (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FVars, FSrc, FIsRecordMethodDef, FParamMode</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.EmptyVal"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Equals"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AVars: TRoutineVarTable; const ASrc: TBytes;
      const AIsRecordMethodDef: TRecordMethodDefPredicate = nil;
      const AParamMode: TParamModeLookup = nil);
    /// <returns><!-- drag-lint:auto -->TFlowDir -- Observed: fdForward.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.EmptyVal"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Equals"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Direction: TFlowDir;
    /// <returns><!-- drag-lint:auto type -->TDefAsgnVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.EmptyVal"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Bottom: TDefAsgnVal;
    /// <returns><!-- drag-lint:auto type -->TDefAsgnVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Direction"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Boundary: TDefAsgnVal;
    /// <param name="A"><!-- drag-lint:auto type -->const TDefAsgnVal</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TDefAsgnVal</param>
    /// <returns><!-- drag-lint:auto type -->TDefAsgnVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Direction"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Join(const A, B: TDefAsgnVal): TDefAsgnVal;
    /// <param name="ABlock"><!-- drag-lint:auto type -->const TCfgBlock</param>
    /// <param name="AIn"><!-- drag-lint:auto type -->const TDefAsgnVal</param>
    /// <returns><!-- drag-lint:auto type -->TDefAsgnVal</returns>
    /// <exception cref="EDefAsgnGenMismatch"><!-- drag-lint:auto exc -->block %d: memoised gen-set disagrees with a direct transfer --</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Equals, DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.GenOf, DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, DRagLint.Analysis.Flow.Lattices.VerifyGenMode, System.SysUtils.Exception.CreateFmt</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.GenOf"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.VerifyGenMode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Transfer(const ABlock: TCfgBlock; const AIn: TDefAsgnVal): TDefAsgnVal;
    /// <param name="A"><!-- drag-lint:auto type -->const TDefAsgnVal</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TDefAsgnVal</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Transfer (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.EmptyVal"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Equals(const A, B: TDefAsgnVal): Boolean;
  end;

  /// <summary>Freed-var lattice value: `Must`[i] = var i is DANGLING (freed via
  /// a raw `.Free`/`.DisposeOf` and not since nil-ed or reassigned) on EVERY
  /// path here; `May`[i] = dangling on SOME path.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Bottom (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Boundary (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Join (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Transfer (DRagLint.Analysis.Flow.Lattices.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Flow.Lattices, DRagLint.Diagnostics.FlowChecks</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFreedVal = record
    Must: TArray<Boolean>;
    May : TArray<Boolean>;
  end;

  /// <summary>Forward must+may "dangling pointer" analysis for double-free
  /// detection. A raw `X.Free`/`X.DisposeOf` frees the object but leaves X
  /// non-nil (dangling); `FreeAndNil(X)` frees AND nils X (safe to re-Free);
  /// any whole-identifier assignment to X re-points it (safe). See
  /// `DetectFreedVarKind` for the free-site classification this Transfer
  /// consumes.</summary>
  /// <remarks>
  /// This lattice only tracks STATE (dangling or not) between CFG
  /// items; it does not itself emit findings -- the double-free rule replays
  /// items per block (mirroring TDefiniteAssignment's used-before-assignment
  /// replay) so it can check the IN-state at each free site BEFORE advancing,
  /// distinguishing "this free's own effect" from "a prior free's effect".
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas)</para>
  /// <para>Used in units: DRagLint.Diagnostics.FlowChecks</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFreedState = class(TInterfacedObject, IDataFlowAnalysis<TFreedVal>)
  strict private
    FVars     : TRoutineVarTable;
    FSrc      : TBytes;
    FParamMode: TParamModeLookup;
  public
    /// <summary><!-- drag-lint:auto sum -->----- TFreedState -----</summary>
    /// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
    /// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="AParamMode">Optional callee parameter-mode lookup (2.5 FPFIX25-3): a local passed WHOLE as a
    /// var / out argument is re-pointed by the call (ApplyCallArgRebinds). Nil = no call re-points anything.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FVars, FSrc, FParamMode</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AVars: TRoutineVarTable; const ASrc: TBytes; const AParamMode: TParamModeLookup = nil);  // dl:ok default-parameter@20bf -- REVIEWED 2026-12-23 FPFIX25-3: same optional-lookup shape as TDefiniteAssignment.Create / CollectReadsAndCallDefs; nil = the store-free path, one in-unit caller
    /// <returns><!-- drag-lint:auto -->TFlowDir -- Observed: fdForward.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Direction: TFlowDir;
    /// <returns><!-- drag-lint:auto type -->TFreedVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Equals"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Bottom: TFreedVal;
    /// <returns><!-- drag-lint:auto type -->TFreedVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Equals"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Boundary: TFreedVal;
    /// <param name="A"><!-- drag-lint:auto type -->const TFreedVal</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TFreedVal</param>
    /// <returns><!-- drag-lint:auto type -->TFreedVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Direction"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Join(const A, B: TFreedVal): TFreedVal;
    /// <param name="ABlock"><!-- drag-lint:auto type -->const TCfgBlock</param>
    /// <param name="AIn"><!-- drag-lint:auto type -->const TFreedVal</param>
    /// <returns><!-- drag-lint:auto type -->TFreedVal</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.ApplyCallArgRebinds, DRagLint.Analysis.Flow.Lattices.ApplyEntryDefs, DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex, DRagLint.Analysis.Flow.Lattices.DetectFreedVarKind, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer</para>
    /// <para>Reads: FVars, FSrc, FParamMode</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.ApplyCallArgRebinds"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.ApplyEntryDefs"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.DetectFreedVarKind"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Transfer(const ABlock: TCfgBlock; const AIn: TFreedVal): TFreedVal;
    /// <param name="A"><!-- drag-lint:auto type -->const TFreedVal</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TFreedVal</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TFreedState.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Equals(const A, B: TFreedVal): Boolean;
  end;

  /// <summary>Backward may-live-variables analysis: `live`[i] = var i may be read
  /// on some path after this point before being reassigned. Powers dead-store
  /// (overwrite-before-read) and write-only-local detection.</summary>
  /// <remarks>
  /// Transfer receives the block's live-OUT and returns its live-IN.
  /// An opaque (`with`-body) item conservatively marks every local live.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.Liveness.LiveAtBoundary (DRagLint.Analysis.Liveness.pas), DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.Liveness, DRagLint.Analysis.OutParams, DRagLint.Diagnostics.FlowChecks</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLiveness = class(TInterfacedObject, IDataFlowAnalysis<TArray<Boolean>>)
  strict private
    FVars: TRoutineVarTable;
    FSrc : TBytes;
  public
    /// <summary><!-- drag-lint:auto sum -->----- TLiveness -----</summary>
    /// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
    /// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Liveness.LiveAtBoundary (DRagLint.Analysis.Liveness.pas), DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FVars, FSrc</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AVars: TRoutineVarTable; const ASrc: TBytes);
    /// <returns><!-- drag-lint:auto -->TFlowDir -- Observed: fdBackward.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Direction: TFlowDir;
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Boolean&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Equals"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Bottom: TArray<Boolean>;
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Boolean&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Direction"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Boundary: TArray<Boolean>;
    /// <param name="A"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Boolean&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Direction"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Join(const A, B: TArray<Boolean>): TArray<Boolean>;
    /// <param name="ABlock"><!-- drag-lint:auto type -->const TCfgBlock</param>
    /// <param name="AIn"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;Boolean&gt; -- Observed: Copy(AIn).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Copy, DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex, DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 46 lines (full implementation)</para>
    /// <para>Reads: FVars, FSrc</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
    /// <seealso cref="System.Generics.Collections.TList.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
    /// <param name="A"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TLiveness.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Equals(const A, B: TArray<Boolean>): Boolean;
  end;

  /// <summary>Ownership oracle: returns True if a call to ACalleeName OWNS its
  /// argument at AArgIdx (the arg escapes), False if the callee is clearly
  /// non-owning (the arg may leak). Supplied by TFlowChecker when a store is
  /// present; nil => store-free (any pass-to-call escapes).</summary>
  /// <param name="ACalleeName"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AArgIdx"><!-- drag-lint:auto type -->Integer</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TEscape.Create (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.FreedByOwnExceptArm (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.FreedInFinallyBlock (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.GivesAway (DRagLint.Diagnostics.FlowChecks.pas) (+4 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallArgOwns = reference to function(const ACalleeName: string; AArgIdx: Integer): Boolean;

  /// <summary>True when calling this member of an object of this class neither frees the object nor hands it to anybody.</summary>
  /// <param name="ATypeName">Declared type of the variable; may be empty.</param>
  /// <param name="AMember">Name of the member.</param>
  /// <returns>False when the class or the member is not known.</returns>
  TMemberKeepsObject = reference to function(const ATypeName, AMember: string): Boolean;

  /// <summary>A variable passed as a call argument: the callee's bare-identifier
  /// name (empty for method calls), the 0-based argument position, and the var.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectCallArgs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectCallArgs.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TEscape.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.SelfLinkedConstruction (DRagLint.Diagnostics.FlowChecks.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.Flow.Lattices, DRagLint.Diagnostics.FlowChecks</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallArgRef = record CalleeName: string; ArgIdx, VarIdx: Integer; end;

  /// <summary>Forward "may-open" escape analysis for object-leak detection:
  /// `MaybeOpen`[i] = local i was assigned from a constructor and, on some path,
  /// has not since been freed (`x.Free`/`FreeAndNil`/`x.DisposeOf`) or escaped
  /// (returned via Result, stored in a field, passed to a call, or aliased).</summary>
  /// <remarks>
  /// Store-free default: ANY pass-to-call counts as escape. With an
  /// ownership oracle (store-backed), a pass to a clearly non-owning unit proc
  /// does NOT escape, so a genuine interprocedural leak surfaces.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas)</para>
  /// <para>Used in units: DRagLint.Diagnostics.FlowChecks</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEscape = class(TInterfacedObject, IDataFlowAnalysis<TArray<Boolean>>)
  strict private
    FVars: TRoutineVarTable;
    FSrc : TBytes;
    FOwns: TCallArgOwns;
    FKeeps: TMemberKeepsObject;
  public
    /// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
    /// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="AOwns"><!-- drag-lint:auto type -->TCallArgOwns = nil</param>
    /// <param name="AKeeps">Tells a method named Release that ends nothing from one that ends the object; nil = every
    /// Release ends it.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FKeeps, FVars, FSrc, FOwns</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AVars: TRoutineVarTable; const ASrc: TBytes; AOwns: TCallArgOwns = nil; AKeeps: TMemberKeepsObject = nil);
    /// <returns><!-- drag-lint:auto -->TFlowDir -- Observed: fdForward.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Direction: TFlowDir;
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Boolean&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TEscape.Boundary (DRagLint.Analysis.Flow.Lattices.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Equals"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Bottom: TArray<Boolean>;
    /// <returns><!-- drag-lint:auto -->TArray&lt;Boolean&gt; -- Observed: Bottom.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TEscape.Bottom</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Equals"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Boundary: TArray<Boolean>;
    /// <param name="A"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Boolean&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join</para>
    /// <para>Reads: FVars</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Direction"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Join(const A, B: TArray<Boolean>): TArray<Boolean>;
    /// <param name="ABlock"><!-- drag-lint:auto type -->const TCfgBlock</param>
    /// <param name="AIn"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;Boolean&gt; -- Observed: Copy(AIn).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Copy, DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex, DRagLint.Analysis.Flow.Lattices.CollectCallArgs, DRagLint.Analysis.Flow.Lattices.DetectFreedVar, DRagLint.Analysis.Flow.Lattices.EndsItsOwnLife, DRagLint.Analysis.Flow.Lattices.ExprIsConstructor, DRagLint.Analysis.Flow.Lattices.HandedOverIn, DRagLint.Analysis.Flow.Lattices.NodeStr, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt (+10 more)</para>
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 72 lines (full implementation)</para>
    /// <para>Reads: FSrc, FVars, FKeeps, FOwns</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.CollectCallArgs"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.DetectFreedVar"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.EndsItsOwnLife"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.ExprIsConstructor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
    /// <param name="A"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TArray&lt;Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Create"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Direction"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TEscape.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Equals(const A, B: TArray<Boolean>): Boolean;
  end;

/// <summary>True if the expression subtree is a constructor call (`T.Create...`):
/// it contains an `exprDot` whose member identifier is `Create`. The dynamic-array
/// constructor intrinsic `TArray&lt;T&gt;.Create(..)` / `System.TArray&lt;T&gt;.Create(..)` is
/// NOT a constructor here: it yields a reference-counted array, never an object to
/// free (B-08).</summary>
/// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: False;
/// (NodeText(N.ChildByField('rhs'), ASrc) = 'create') and not ReceiverIsDynArrayType(N,
/// ASrc); (NodeText(Ent.ChildByField('rhs'), ASrc) = 'create') and not
/// ReceiverIsDynArrayType(Ent, ASrc).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TEscape.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.ConstructedObjectHasOtherOwner (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.LeakProof.LeakProof.EffectOf (DRagLint.Diagnostics.LeakProof.pas), DRagLint.Diagnostics.LeakProof.LeakProof.ReadCreations (DRagLint.Diagnostics.LeakProof.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.NodeText, DRagLint.Analysis.Flow.Lattices.ReceiverIsDynArrayType, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeText"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.ReceiverIsDynArrayType"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExprIsConstructor(const N: TTSNode; const ASrc: TBytes): Boolean;

/// <summary>If ANode is `x.Free` / `x.DisposeOf` / `FreeAndNil(x)`, return the
/// freed local's index, else -1.</summary>
/// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: -1;
/// LeftmostBaseVar(Inner.ChildByField('lhs'), ASrc, AVars);
/// LeftmostBaseVar(Ent.ChildByField('lhs'), ASrc, AVars);
/// LeftmostBaseVar(ArgsN.NamedChild(0), ASrc, AVars).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TEscape.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Doc.SymbolFacts.WalkReturnsOwnerSites (DRagLint.Doc.SymbolFacts.pas)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.LeftmostBaseVar, DRagLint.Analysis.Flow.Lattices.NodeText, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 29 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.LeftmostBaseVar"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeText"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DetectFreedVar(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): Integer;

  /// <summary>Kind of free site: a raw `.Free`/`.DisposeOf` leaves the pointer
  /// DANGLING (non-nil); `FreeAndNil` nils it (safe to re-Free afterwards).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.DetectFreedVarKind (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.ItemDisposesOf (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.FreedOnlyLastInTry.FreesAnywhere (DRagLint.Diagnostics.FlowChecks.pas) (+2 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
type
  TFreeKind = (fkRawFree, fkNiling);

/// <summary>Same detection as `DetectFreedVar`, plus AKind telling the caller
/// whether the site is a raw free (`x.Free`/`x.DisposeOf`, dangling result) or
/// a nil-ing free (`FreeAndNil(x)`, safe result). Returns -1 (AKind undefined)
/// when ANode is not a free site.</summary>
/// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
/// <param name="AKind"><!-- drag-lint:auto type -->out TFreeKind</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: -1;
/// FreedOperandVar(Inner.ChildByField('lhs'), ASrc, AVars);
/// FreedOperandVar(Ent.ChildByField('lhs'), ASrc, AVars);
/// FreedOperandVar(ArgsN.NamedChild(0), ASrc, AVars).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TFreedState.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.ItemDisposesOf (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.FreedOnlyLastInTry.FreesAnywhere (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.FreedOnlyLastInTry.FreesWithin (DRagLint.Diagnostics.FlowChecks.pas)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.FreedOperandVar, DRagLint.Analysis.Flow.Lattices.NodeText, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Complexity: 19 (cyclomatic, outer body), 44 lines (full implementation)</para>
/// <para>Mutates: AKind (out)</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.FreedOperandVar"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeText"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DetectFreedVarKind(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable;
  out AKind: TFreeKind): Integer;

/// <summary>The expression a call argument PASSES: the value of an Automation
/// named argument `Foo(Name := Value)` (grammar v1.4.9 node exprArgNamed), else
/// AArg itself.</summary>
/// <param name="AArg">One named child of an exprArgs node; may be null.</param>
/// <returns>The `value` field of an exprArgNamed (null when the parse has none);
/// AArg unchanged for every other node.</returns>
/// <remarks>
/// The label of a named argument is never a read of a same-named local
/// or field, and its position says nothing about the callee's parameter order:
/// every reader that judges what an argument hands on looks at this node, never
/// the wrapper (lane 152b GF1; the wrapper read made object-leak and
/// field-created-not-freed miss the handed-on object). Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.CollectCallArgs.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.ForEachRebindingArg.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.ControlFlowChecks.TCfRun.CollectCondIdents (DRagLint.Diagnostics.ControlFlowChecks.pas), DRagLint.Diagnostics.ControlFlowChecks.TCfRun.ExprCallsSelf (DRagLint.Diagnostics.ControlFlowChecks.pas) (+10 more)</para>
/// <para>Calls: TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Returns: if (not AArg.IsNull) and (AArg.NodeType = 'exprArgNamed') then AArg.ChildByField('value')</para>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ArgValueNode(const AArg: TTSNode): TTSNode;

/// <summary>Collect every routine var passed as a call argument anywhere under
/// ANode, with the callee's bare-identifier name (empty for method calls) and
/// the 0-based argument position. A named argument `Foo(Name := V)` records the
/// var of its VALUE with an empty callee name: its position is not the callee's
/// parameter index, so the ownership oracle is not asked and the pass is an
/// escape (the conservative reading, as RG2 chose for the def/read walk).</summary>
/// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;TCallArgRef&gt; -- Observed: Acc.ToArray.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TEscape.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.SelfLinkedConstruction (DRagLint.Diagnostics.FlowChecks.pas)</para>
/// <para>Calls: ArgValueNode, DRagLint.Analysis.Flow.Lattices.CollectCallArgs.Walk, LeftmostBaseVar, NodeStr, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, Trim</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.CollectCallArgs.Walk"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectCallArgs(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable): TArray<TCallArgRef>;

/// <summary>Lowercased identifier text of N, trimmed.</summary>
/// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: LowerCase(Trim(NodeStr(N, ASrc))).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.ApplyArrayHandOver (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.DetectFreedVar (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.DetectFreedVarKind (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.EndsItsOwnLife (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.ExprIsConstructor (DRagLint.Analysis.Flow.Lattices.pas) (+15 more)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.NodeStr, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeStr"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NodeText(const N: TTSNode; const ASrc: TBytes): string;

/// <summary>Leftmost-identifier base var of an expression: `x`, `x.f`, `x[i]`,
/// `x.f.g` -> the routine-var index of `x`. Returns -1 when the base is not a
/// routine var (a literal, a type name, an unresolvable expression, ...).</summary>
/// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: -1;
/// AVars.IndexOfAt(LowerCase(NodeStr(Cur, ASrc)), Integer(Cur.StartByte));
/// AVars.IndexOfAt(LowerCase(NodeStr(IdN, ASrc)), Integer(IdN.StartByte)).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.ApplyWithRecordEntity (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.AssignmentBaseIndex (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.AssignmentDefIndex (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectCallArgs.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.AddressTakenOf (DRagLint.Analysis.Flow.Lattices.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.FirstIdentChild, DRagLint.Analysis.Flow.Lattices.FirstOperandChild, DRagLint.Analysis.Flow.Lattices.NodeStr, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt, Integer, System.SysUtils.LowerCase/1, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 37 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.FirstIdentChild"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.FirstOperandChild"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeStr"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LeftmostBaseVar(const N: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): Integer;

/// <summary>Collect lowercased identifier reads in an expression subtree that
/// resolve to a routine var. Skips the member-name child after a `.` (kDot) and
/// treats call arguments / `@x` as POSSIBLE defs (FP-safe), not reads -- so
/// AReads holds only genuine value reads, ACallDefs the indices possibly written
/// via a call argument or address-of. When AIsRecordMethodDef is assigned and
/// answers True for a `X.Member` dot-expression (X a routine var, Member the
/// dot's rhs identifier text, original case), X's index is added to ACallDefs
/// INSTEAD of AReads for that occurrence -- the call is treated as the point
/// that establishes X, not a read of X's not-yet-assigned state.</summary>
/// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
/// <param name="AReads"><!-- drag-lint:auto type -->TList&lt;Integer&gt;</param>
/// <param name="ACallDefs"><!-- drag-lint:auto type -->TList&lt;Integer&gt;</param>
/// <param name="AIsRecordMethodDef">Optional; nil on every store-free caller
/// (see TRecordMethodDefPredicate).</param>
/// <param name="AParamMode"><!-- drag-lint:auto type -->const TParamModeLookup = nil</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TLiveness.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Liveness.ApplyItemBackward (DRagLint.Analysis.Liveness.pas), DRagLint.Diagnostics.FlowChecks.CollectAndOrLeftDefs.Walk (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.CollectInterfaceDerefs.CollectLocalCallDefs (DRagLint.Diagnostics.FlowChecks.pas) (+9 more)</para>
/// <para>Calls: AddressTakenOf, AIsRecordMethodDef, AParamMode, ArgValueNode, CalleeName, CastOperand, DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.Walk, EndsText, FillsOwnStorage, FirstOperandChild (+14 more)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.Walk"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CollectReadsAndCallDefs(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable; AReads, ACallDefs: TList<Integer>;
  const AIsRecordMethodDef: TRecordMethodDefPredicate = nil;
  const AParamMode: TParamModeLookup = nil);

/// <summary>Reclassifies the entity of `with F do` from a READ of F to a
/// DEFINITION of F when F is a bare RECORD local: moves its index from AReads to
/// ACallDefs. No-op for any other item.</summary>
/// <param name="AItem">The CFG item whose reads/defs were just collected into
/// AReads / ACallDefs; only an item with WithEntity set qualifies.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="AVars">The routine's variable table.</param>
/// <param name="AReads">Read indices collected for AItem; edited in place.</param>
/// <param name="ACallDefs">Possible-def indices collected for AItem; edited in place.</param>
/// <param name="AIsRecordMethodDef">The record-method seam predicate; asked with an
/// EMPTY member name, which means "is ATypeText a record type". Nil (store-free
/// lint) makes this a no-op, so the bare path keeps today's behaviour.</param>
/// <remarks>
/// B-14. `with` on a record takes its address and reads no value; the
/// with-body is opaque, and filling the fields in it is how such a record gets its
/// value -- the same assumption the record-method-call seam makes for `F.Init`. A
/// CLASS entity (`with Obj do`) dereferences Obj, so it never qualifies and an
/// unassigned class local in a `with` keeps being reported. Only a bare
/// `identifier` entity qualifies; `with A.B do` / `with TFoo.Create do` are left
/// alone. Pinned by DLTester DLT.T4fs9.UbaWithRecord.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.UnsetOnlyWhenFalse.AfterItem (DRagLint.Diagnostics.FlowChecks.pas)</para>
/// <para>Calls: AIsRecordMethodDef, DRagLint.Analysis.Flow.Lattices.LeftmostBaseVar, DRagLint.Analysis.Flow.Lattices.NodeStr, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt, Integer, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.IndexOf, System.Generics.Collections.TList.Remove, System.SysUtils.LowerCase/1 (+8 more)</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 28 lines (full implementation)</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.LeftmostBaseVar"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeStr"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ApplyWithRecordEntity(const AItem: TCfgItem; const ASrc: TBytes;
  AVars: TRoutineVarTable; AReads, ACallDefs: TList<Integer>;
  const AIsRecordMethodDef: TRecordMethodDefPredicate);

/// <summary>Index of the variable an `assignment` node defines as a WHOLE
/// (its plain lhs), or -1 when the lhs is an indexed/qualified write (a[i] / x.f)
/// rather than a whole-variable definition. Used by liveness (a partial write
/// must NOT kill the whole var).</summary>
/// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: -1;
/// AVars.IndexOfAt(LowerCase(NodeStr(Lhs, ASrc)), Integer(Lhs.StartByte));
/// AVars.IndexOfAt(LowerCase(NodeStr(IdN, ASrc)), Integer(IdN.StartByte)).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.ApplyArrayHandOver (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.PointerOnlyReads (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TEscape.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TLiveness.Transfer (DRagLint.Analysis.Flow.Lattices.pas) (+16 more)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.FirstIdentChild, DRagLint.Analysis.Flow.Lattices.NodeStr, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt, Integer, System.SysUtils.LowerCase/1, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.FirstIdentChild"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.NodeStr"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOfAt"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AssignmentTargetIndex(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable): Integer;

/// <summary>Index of the routine var at the BASE of an assignment's lhs --
/// the leftmost identifier of `x`, `x.f`, `x[i]`, `x.f.g := ...`. For
/// definite-assignment a partial write (`Result.Must := ...`) still counts as
/// assigning the base (`Result`), preventing false function-result-not-set /
/// used-before findings. Returns -1 when the base is not a routine var.</summary>
/// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
/// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
/// <param name="AVars"><!-- drag-lint:auto type -->TRoutineVarTable</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed:
/// LeftmostBaseVar(ANode.ChildByField('lhs'), ASrc, AVars).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.AssignmentDefIndex (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine.CheckOutArgLiveness (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.UnassignedProof.UnassignedProved.Assigns (DRagLint.Diagnostics.UnassignedProof.pas), DRagLint.V210.NumFacts.TNumConstFlow.Apply (DRagLint.V210.NumFacts.pas)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.LeftmostBaseVar, TreeSitter.TTSNodeHelper.ChildByField/1</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.LeftmostBaseVar"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AssignmentBaseIndex(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable): Integer;

/// <summary>Apply a block's synthetic entry defs -- today just the
/// <c>for X in C</c> iterator, recorded by the CFG as
/// <c>TCfgBlock.EntryDefs</c> -- to a Must/May pair, writing AValue into both.
/// Names not present in AVars are skipped.</summary>
/// <param name="ABlock">The block being entered; only its EntryDefs are read.</param>
/// <param name="AVars">Routine var table used to resolve each name to an index.</param>
/// <param name="AMust">Must-side bit vector, updated in place.</param>
/// <param name="AMay">May-side bit vector, updated in place.</param>
/// <param name="AValue">Value written for each resolved entry def.</param>
/// <remarks>
/// Two lattices need this and they differ ONLY in AValue, which is why
/// it is one routine: definite-assignment marks the iterator ASSIGNED (True),
/// the freed-state lattice marks it NOT-DANGLING (False), because the loop
/// rebinds it to a different object on every pass. A lattice that ignores
/// EntryDefs reads the loop back-edge as if the body saw the same object twice
/// -- which is how <c>for L in List do L.Free</c> came to be reported as a
/// double free. The replays in DRagLint.Diagnostics.FlowChecks must call this
/// too: they restart from the JOIN of the predecessors, which still carries the
/// back-edge state. Not thread-safe beyond its arguments; it mutates them.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Transfer (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.UnassignedProof.UnassignedProved.EntersAssigned (DRagLint.Diagnostics.UnassignedProof.pas), DRagLint.V165.DivZeroFlow.ApplyEntry (DRagLint.V165.DivZeroFlow.pas)</para>
/// <para>Calls: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOf</para>
/// <para>Mutates: AMust (var), AMay (var)</para>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Count"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
/// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ApplyEntryDefs(const ABlock: TCfgBlock; AVars: TRoutineVarTable;
  var AMust, AMay: TArray<Boolean>; AValue: Boolean);

/// <summary>Marks NOT-DANGLING (False in AMust and AMay) every routine var that ANode passes WHOLE (a bare
/// identifier argument) to a call whose parameter at that position is var or out, per AParamMode.</summary>
/// <param name="ANode">One CFG item's node; its whole subtree is searched for calls, nested routines and
/// anonymous methods excluded.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="AVars">The routine's variable table.</param>
/// <param name="AParamMode">Callee parameter-mode lookup by bare callee name; nil makes this a no-op.</param>
/// <param name="AMust">Must-dangling bit vector, updated in place.</param>
/// <param name="AMay">May-dangling bit vector, updated in place.</param>
/// <remarks>2.5 FPFIX25-3, double-free: `LoadPlan(Id, P); P.Free; LoadPlan(Id2, P); P.Free;` frees two
/// objects -- the var parameter re-points P exactly as `P := ...` does -- and was reported as a double free (all
/// 10 sampled ORM3 findings, CPSched.pas). Only a KNOWN var / out mode re-points: pmUnknown (a method call, a
/// callee the store cannot resolve) and by-value / const leave the state alone, so `P.Free; Show(P); P.Free;`
/// keeps firing; so does `P.Free; if Assigned(P) then P.Free;` (System.Assigned's untyped var only tests P). Only a bare identifier argument counts; `P.Child` or `P[I]` is not P re-pointed. Pure apart
/// from AMust / AMay.</remarks>
procedure ApplyCallArgRebinds(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable;
  const AParamMode: TParamModeLookup; const AMust, AMay: TArray<Boolean>);

/// <summary>The variable an assignment gives a value to, also through a hard cast: <c>WordRec(V).Hi := 1</c>,
/// <c>TMethod(E).Code := P</c>, <c>Cardinal(N) := 0</c>. Otherwise the answer of AssignmentBaseIndex.</summary>
/// <param name="ANode">The assignment node.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="AVars">The routine's variable table.</param>
/// <param name="AIsRecordMethodDef">Tells whether the cast names a record; may be nil, then only the overlay
/// records of the RTL are known.</param>
/// <returns>The slot in AVars, or -1.</returns>
/// <remarks>For definite assignment only. <c>TButton(Sender).Caption := S</c> READS Sender: a cast to anything
/// but a record is no write of its operand.</remarks>
function AssignmentDefIndex(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable;
  const AIsRecordMethodDef: TRecordMethodDefPredicate): Integer;

/// <summary><c>P := Buf</c> with a character array Buf and a pointer P hands over the address of Buf: moves Buf from
/// AReads to ACallDefs. No-op for any other assignment.</summary>
/// <param name="ANode">The assignment node whose right side was just collected.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="AVars">The routine's variable table.</param>
/// <param name="AReads">Read indices of the right side; edited in place.</param>
/// <param name="ACallDefs">Possible-def indices of the right side; edited in place.</param>
/// <remarks>Both sides must be plain locals with a written type; <c>S := Buf</c> into a string reads Buf.</remarks>
procedure ApplyArrayHandOver(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable; AReads, ACallDefs: TList<Integer>);

/// <summary>True for the array in `P := Buf` when nothing can fill it any more: the routine only reads through the local
/// pointer P and does not name the array again.</summary>
/// <param name="AValue">The right side of the assignment, a plain name.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="AVars">Variables of the routine.</param>
/// <returns>False when the pointer is handed on, written through or not a local.</returns>
function ArrayOnlyReadAsText(const AValue: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): Boolean;

implementation

uses
  DRagLint.Core.Encoding,
  System.StrUtils { MatchText },
  System.RegularExpressions;

const
  { the overlay records of System and System.SysUtils: known without an index }
  OVERLAY_RECORDS: array[0..4] of string = ('TMethod', 'WordRec', 'LongRec', 'Int64Rec', 'TVarData');

function NodeStr(const N: TTSNode; const ASrc: TBytes): string;
var S, E, L: Integer;
begin
  Result := '';
  if N.IsNull then Exit;
  S := Integer(N.StartByte);
  E := Integer(N.EndByte);
  L := E - S;
  if (L <= 0) or (S < 0) or (E > Length(ASrc)) then Exit;
  Result := TEncoding.UTF8.GetString(ASrc, S, L);
end;

function NodeText(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result := LowerCase(Trim(NodeStr(N, ASrc)));
end;

{ The first `identifier` named child of N (e.g. the var name in a `varAssignDef`,
  whose first named child is the `kVar` keyword, not the identifier). }
function FirstIdentChild(const N: TTSNode): TTSNode;
var I: Integer;
begin
  Result := Default(TTSNode);
  for I := 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType = 'identifier' then Exit(N.NamedChild(I));
end;

{ True for a grammar KEYWORD/OPERATOR node -- kAt, kIf, kThen, kElse, kOf, kEnd.
  These are NAMED children in tree-sitter-delphi13, so "the first named child" is
  frequently the operator rather than the operand. That trap is already recorded
  twice in this tree (the `case` arm in DRagLint.Analysis.Cfg names it in as many
  words, and the dangling-else `exprIf` fix hit it again); this is the third. }
function IsKeywordNode(const N: TTSNode): Boolean;
var T: string;
begin
  T := N.NodeType;
  Result := (Length(T) >= 2) and (T[1] = 'k') and CharInSet(T[2], ['A'..'Z']);
end;

{ The first named child that is an OPERAND rather than an operator. }
function FirstOperandChild(const N: TTSNode): TTSNode;
var I: Integer;
begin
  Result := Default(TTSNode);
  for I := 0 to N.NamedChildCount - 1 do
    if not IsKeywordNode(N.NamedChild(I)) then Exit(N.NamedChild(I));
end;

{ True for an address-of expression: `@X`, `@Buf[0]`, `@Rec.Field`. Shape verified
  with tools\dumpnode -- exprUnary whose first named child is the kAt operator. }
function IsAddrOfExpr(const N: TTSNode): Boolean;
begin
  Result := (not N.IsNull) and (N.NodeType = 'exprUnary')
            and (N.NamedChildCount > 0) and (N.NamedChild(0).NodeType = 'kAt');
end;

{ The operand of a hard cast `T(X)` (casts of casts too); any other node is answered as it is. The caller knows from
  the position that N names a variable -- a call with one argument can only be a cast there. }
function CastOperand(const N: TTSNode): TTSNode;
var Args: TTSNode;
begin
  Result := N;
  while (not Result.IsNull) and (Result.NodeType = 'exprCall') do
  begin
    Args := Result.ChildByField('args');
    if Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
    Result := Args.NamedChild(0);
  end;
end;

{ True when the text names a pointer type: `^T`, `Pointer`, or the P-prefix convention (`PByte`, `PChar`). }
function IsPointerTypeText(const ATypeText: string): Boolean;
var T: string;
begin
  T := Trim(ATypeText);
  Result := (T <> '') and ((T[1] = '^') or SameText(T, 'Pointer')
    or ((Length(T) > 1) and CharInSet(T[1], ['P', 'p']) and CharInSet(T[2], ['A'..'Z'])));
end;

{ ----- TRoutineVarTable ----- }

constructor TRoutineVarTable.Create;
begin
  inherited;
  FVars := TList<TRoutineVar>.Create;
  FByName := TDictionary<string, Integer>.Create;
  FMultiDecl := TDictionary<string, Boolean>.Create;
end;

destructor TRoutineVarTable.Destroy;
begin
  FMultiDecl.Free;
  FByName.Free;
  FVars.Free;
  inherited;
end;

function TRoutineVarTable.Count: Integer; begin Result := FVars.Count; end;
function TRoutineVarTable.Get(AIdx: Integer): TRoutineVar; begin Result := FVars[AIdx]; end;

function TRoutineVarTable.IndexOf(const ALowerName: string): Integer;
begin if not FByName.TryGetValue(ALowerName, Result) then Result := -1; end;

function TRoutineVarTable.IndexOfAt(const ALowerName: string; APos: Integer): Integer;
var I, BestStart: Integer; V: TRoutineVar;

  { 1.67 EXT-CATCH UBA-1: APos lies in the declaration's own initializer. }
  function InHole(const AVar: TRoutineVar): Boolean;
  begin
    Result := (APos >= AVar.HoleStart) and (APos < AVar.HoleEnd);
  end;

begin
  Result := IndexOf(ALowerName);
  if Result < 0 then Exit;
  if not FMultiDecl.ContainsKey(ALowerName) then
  begin
    { B02: a name declared ONCE, by an inline `var`, is that local only inside its scope. A read
      before the declaration (the `E` of `on E: Exception do` ahead of a later `var E := ..`) is
      another binding, not a use of this unassigned local. Nor is a read in its own initializer. }
    V := FVars[Result];
    if (V.ScopeEnd > 0) and ((APos < V.ScopeStart) or (APos >= V.ScopeEnd) or InHole(V)) then Result := -1;
    Exit;
  end;
  BestStart := -1;
  for I := 0 to FVars.Count - 1 do
  begin
    V := FVars[I];
    if (V.ScopeEnd > 0) and (V.Name = ALowerName) and (APos >= V.ScopeStart)
       and (APos < V.ScopeEnd) and not InHole(V) and (V.ScopeStart > BestStart) then
    begin
      BestStart := V.ScopeStart;
      Result := I;
    end;
  end;
  { The first-slot fallback is never the declaration whose own initializer holds APos. }
  if (BestStart < 0) and InHole(FVars[Result]) then Result := -1;
end;

procedure TRoutineVarTable.Add(const AVar: TRoutineVar);
var I: Integer;
begin
  if FByName.ContainsKey(AVar.Name) then
  begin
    { A second declaration of the name gets its OWN slot only when it is an
      inline one (it has a scope); a re-visit of the same declaration does not. }
    if AVar.ScopeEnd <= 0 then Exit;
    for I := 0 to FVars.Count - 1 do
      if (FVars[I].Name = AVar.Name) and (FVars[I].DeclLine = AVar.DeclLine)
         and (FVars[I].DeclCol = AVar.DeclCol) then Exit;
    FMultiDecl.AddOrSetValue(AVar.Name, True);
    FVars.Add(AVar);
    Exit;
  end;
  FByName.Add(AVar.Name, FVars.Count);
  FVars.Add(AVar);
end;

procedure TRoutineVarTable.Alias(const ALowerName: string; AIdx: Integer);
begin
  if (ALowerName <> '') and not FByName.ContainsKey(ALowerName) then
    FByName.Add(ALowerName, AIdx);
end;

procedure TRoutineVarTable.MarkCaptured(AIdx: Integer);
var V: TRoutineVar;
begin
  if (AIdx < 0) or (AIdx >= FVars.Count) then Exit;
  V := FVars[AIdx];
  V.Captured := True;
  FVars[AIdx] := V;
end;

{ The bare, lower-cased routine name a body can assign to set Result, from the
  header's `name` text: generic argument lists are dropped (at any depth) and
  the last dotted segment kept, so `TFoo.Bar` -> `bar`, `TBox<T>.Get` -> `get`,
  `TFoo.Map<U>` -> `map`, `F` -> `f`. declProc.name is identifier | genericDot |
  genericTpl, and only the bare segment is what `Bar := X` writes (D21). }
function OwnNameSegment(const AHeaderName: string): string;
var
  I, Depth, Len: Integer;
  Plain: string;
begin
  SetLength(Plain, Length(AHeaderName));
  Len := 0;
  Depth := 0;
  for I := 1 to Length(AHeaderName) do
    case AHeaderName[I] of
      '<': Inc(Depth);
      '>': if Depth > 0 then Dec(Depth);
    else
      if Depth = 0 then
      begin
        Inc(Len);
        Plain[Len] := AHeaderName[I];
      end;
    end;
  SetLength(Plain, Len);
  Result := LowerCase(Trim(Copy(Plain, Plain.LastIndexOf('.') + 2, MaxInt)));
end;

class function TRoutineVarTable.Build(const AProc: TTSNode; const ASrc: TBytes; ASkipForeignOverlays: Boolean): TRoutineVarTable;
var
  Tbl: TRoutineVarTable;
  Header, Args, Ret, NameN: TTSNode;
  I, ResultIdx: Integer;
  Sec: TTSNode;
  RV: TRoutineVar;
  PendingDefs: TArray<TTSNode>;   { bare inline `var X: T;` nodes, in source order }

  { The `absolute <ident>` target of a declVar, as a slot index in Tbl, or -1.

    `Overlay: cardinal absolute InVal;` binds Overlay to InVal's STORAGE. They
    are one cell: assigning either assigns both, reading either reads both. The
    table used to record two unrelated locals, so an assignment through one was
    invisible to the other -- and that is not a latent gap, it SHIPS false
    findings in three rules at once (measured on ORM3's MStreams.pas):
    used-before-assignment, overwrite-before-read ("dead store" on a store the
    alias's target then reads) and write-only-local.

    THE GRAMMAR WAS PROBED, NOT ASSUMED (tools\dumpnode) -- this repo has been
    wrong about node names five times, and `kAbsolute` is one more instance of
    the rule that KEYWORDS ARE NAMED NODES:

        declVar: identifier 'Overlay' | ':' | type 'cardinal'
                 | kAbsolute 'absolute' | identifier 'InVal' | ';'

    So the clause is a plain child of declVar and this is an ANALYSIS fix, not a
    grammar one: no extractor-version bump, no reindex.

    Returns -1 when there is no `absolute`, or when its target is not something
    this table knows -- a GLOBAL, or a unit-level var. Those keep today's
    behaviour rather than being half-modelled. A target that IS in the table may
    be a local or a PARAMETER, and a parameter is admitted deliberately: the
    storage really is shared, and a parameter is assigned on entry, so aliasing
    to it removes a false positive rather than creating a false negative. }
  { AForeign: there is an `absolute`, but its target is no variable of this routine (Self, a field, a global). Such a name
    is storage of somebody else, so the lint rules do not track it (2.8 PREC28-B); the index does, as an origin. }
  function AbsoluteTargetIdx(const ADeclVar: TTSNode; var ALimit: Integer; out AForeign: Boolean): Integer;
  var K: Integer; C, Abs_, Tgt: TTSNode;
  begin
    Result := -1;
    AForeign := False;
    Abs_ := Default(TTSNode);
    Tgt := Default(TTSNode);
    for K := 0 to ADeclVar.ChildCount - 1 do
    begin
      C := ADeclVar.Child(K);
      if C.NodeType = 'kAbsolute' then Abs_ := C
      else if (not Abs_.IsNull) and Tgt.IsNull and (C.NodeType = 'identifier') then Tgt := C;
    end;
    if Abs_.IsNull then Exit;
    { The declared NAMES stop at `absolute`, not only at the type. Without this
      an untyped or unusually-shaped declaration would take the target itself
      for a declared name. }
    if Integer(Abs_.StartByte) < ALimit then ALimit := Integer(Abs_.StartByte);
    if not Tgt.IsNull then Result := Tbl.IndexOfAt(LowerCase(NodeStr(Tgt, ASrc)), Integer(Tgt.StartByte));
    AForeign := Result < 0;
  end;

  procedure AddDeclVars(const ASection: TTSNode);
  var I, J, TypeStart, NameLimit, AbsIdx: Integer; DV, TypeNode, NameId: TTSNode; R: TRoutineVar;
  begin
    if ASection.IsNull then Exit;
    for I := 0 to ASection.NamedChildCount - 1 do
    begin
      DV := ASection.NamedChild(I);
      if DV.NodeType <> 'declVar' then Continue;
      TypeNode := DV.ChildByField('type');
      TypeStart := MaxInt;
      if not TypeNode.IsNull then TypeStart := Integer(TypeNode.StartByte);
      NameLimit := TypeStart;
      var Foreign: Boolean;
      AbsIdx := AbsoluteTargetIdx(DV, NameLimit, Foreign);
      if Foreign and ASkipForeignOverlays then Continue;
      for J := 0 to DV.NamedChildCount - 1 do
      begin
        NameId := DV.NamedChild(J);
        if (NameId.NodeType = 'identifier') and (Integer(NameId.StartByte) < NameLimit) then
        begin
          R := Default(TRoutineVar);
          R.Name := LowerCase(NodeStr(NameId, ASrc));
          R.Display := NodeStr(NameId, ASrc);
          R.Kind := vkLocal;
          R.TypeText := Trim(NodeStr(TypeNode, ASrc));
          R.DeclLine := Integer(NameId.StartPoint.Row) + 1;
          R.DeclCol  := Integer(NameId.StartPoint.Column) + 1;
          { ONE CELL, ONE SLOT. Aliasing rather than adding is what makes every
            lattice alias-aware for free -- they all index by slot. Same
            mechanism the routine's own name already uses to reach Result. }
          if AbsIdx >= 0 then Tbl.Alias(R.Name, AbsIdx) else Tbl.Add(R);
        end;
      end;
    end;
  end;

  procedure AddArgs(const AArgs: TTSNode);
  var I, J: Integer; DA, TypeNode, NameId, Modi: TTSNode; R: TRoutineVar; Mode: TVarKind; MText: string;
  begin
    if AArgs.IsNull then Exit;
    for I := 0 to AArgs.NamedChildCount - 1 do
    begin
      DA := AArgs.NamedChild(I);
      if DA.NodeType <> 'declArg' then Continue;
      Mode := vkParamValue;
      for J := 0 to DA.ChildCount - 1 do
      begin
        Modi := DA.Child(J);
        MText := Modi.NodeType;
        if MText = 'kVar'   then Mode := vkParamVar;
        if MText = 'kOut'   then Mode := vkParamOut;
        if MText = 'kConst' then Mode := vkParamConst;
      end;
      TypeNode := DA.ChildByField('type');
      for J := 0 to DA.NamedChildCount - 1 do
      begin
        NameId := DA.NamedChild(J);
        if NameId.NodeType = 'identifier' then
        begin
          R := Default(TRoutineVar);
          R.Name := LowerCase(NodeStr(NameId, ASrc));
          R.Display := NodeStr(NameId, ASrc);
          R.Kind := Mode;
          R.TypeText := Trim(NodeStr(TypeNode, ASrc));
          R.DeclLine := Integer(NameId.StartPoint.Row) + 1;
          R.DeclCol  := Integer(NameId.StartPoint.Column) + 1;
          Tbl.Add(R);
        end;
      end;
    end;
  end;

  { End byte of the statement list an inline declaration lives in: its scope
    ends there (B-14). Falls back to the whole routine. }
  function EnclosingListEnd(const N: TTSNode): Integer;
  var P: TTSNode;
  begin
    P := N.Parent;
    while not P.IsNull do
    begin
      if (P.NodeType = 'block') or (P.NodeType = 'statements') then Exit(Integer(P.EndByte));
      P := P.Parent;
    end;
    Result := MaxInt;
  end;

  { One slot per inline DECLARATION: the name owns this slot from AIdN to
    AScopeEnd, so a later re-declaration of the name in another block is a
    different variable with its own type and assigned-ness (B-14). }
  procedure AddInline(const AIdN, ATypeN: TTSNode; AScopeEnd: Integer; AInitEnd: Integer = 0);
  var R: TRoutineVar;
  begin
    R := Default(TRoutineVar);
    R.Name := LowerCase(NodeStr(AIdN, ASrc));
    R.Display := NodeStr(AIdN, ASrc);
    R.Kind := vkLocal;
    if not ATypeN.IsNull then R.TypeText := Trim(NodeStr(ATypeN, ASrc));
    R.DeclLine := Integer(AIdN.StartPoint.Row) + 1;
    R.DeclCol  := Integer(AIdN.StartPoint.Column) + 1;
    R.ScopeStart := Integer(AIdN.StartByte);
    R.ScopeEnd := AScopeEnd;
    { 1.67 EXT-CATCH UBA-1: the initializer after the name is not the new local's scope. }
    if AInitEnd > 0 then
    begin
      R.HoleStart := Integer(AIdN.EndByte);
      R.HoleEnd   := AInitEnd;
    end;
    Tbl.Add(R);
  end;

  { inline `var x := e` / `var x: T;` / nested declVars in the body. }
  procedure AddInlineVars(const N: TTSNode);
  var I: Integer; Lhs, IdN: TTSNode; T: string;
  begin
    if N.IsNull then Exit;
    T := N.NodeType;
    if (T = 'defProc') or (T = 'lambda') then Exit; { own scope }
    if T = 'declVars' then AddDeclVars(N);
    if T = 'varDef' then
      PendingDefs := PendingDefs + [N];   { registered after the walk, see below }
    if T = 'foreach' then
    begin
      { `for var X in` declares an inline loop variable }
      var ItN := N.ChildByField('iterator');
      if (not ItN.IsNull) and (ItN.NodeType = 'varAssignDef') then
      begin
        IdN := FirstIdentChild(ItN);
        if not IdN.IsNull then AddInline(IdN, Default(TTSNode), Integer(N.EndByte));
      end;
    end;
    if T = 'assignment' then
    begin
      Lhs := N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'varAssignDef') then
      begin
        IdN := Lhs.ChildByField('name');
        if IdN.IsNull then IdN := FirstIdentChild(Lhs);
        if not IdN.IsNull then AddInline(IdN, Lhs.ChildByField('type'), EnclosingListEnd(N), Integer(N.EndByte));
      end;
    end;
    for I := 0 to N.NamedChildCount - 1 do AddInlineVars(N.NamedChild(I));
  end;

  { A bare inline `var X: T;` gets a slot ONLY when its name is declared more
    than once in the routine -- that is the B-14 case, where it must not share
    the other declaration's slot. A name declared once by a varDef stays
    unregistered, as before: registering every varDef widens all flow rules to
    a new population (measured 2026-10-19 on drag-lint itself: +3
    overwrite-before-read, one of them a try/except false positive), which is a
    separate decision from B-14. }
  procedure RegisterRedeclaredDefs;
  var K, M, Hits: Integer; IdN: TTSNode; Nm: string;
  begin
    for K := 0 to High(PendingDefs) do
    begin
      IdN := FirstIdentChild(PendingDefs[K]);
      if IdN.IsNull then Continue;
      Nm := LowerCase(NodeStr(IdN, ASrc));
      Hits := 0;
      for M := 0 to High(PendingDefs) do
        if (M <> K) and (LowerCase(NodeStr(FirstIdentChild(PendingDefs[M]), ASrc)) = Nm) then Inc(Hits);
      if (Hits > 0) or (Tbl.IndexOf(Nm) >= 0) then
        AddInline(IdN, PendingDefs[K].ChildByField('type'), EnclosingListEnd(PendingDefs[K]));
    end;
  end;

  { mark outer vars referenced inside any nested defProc as captured. }
  procedure MarkCaptures(const N: TTSNode; ADepth: Integer);
  var I, Idx: Integer;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'identifier') and (ADepth > 0) then
    begin
      Idx := Tbl.IndexOfAt(LowerCase(NodeStr(N, ASrc)), Integer(N.StartByte));
      if Idx >= 0 then Tbl.MarkCaptured(Idx);
    end;
    for I := 0 to N.NamedChildCount - 1 do
      if (N.NamedChild(I).NodeType = 'defProc') or (N.NamedChild(I).NodeType = 'lambda') then
        MarkCaptures(N.NamedChild(I), ADepth + 1)
      else MarkCaptures(N.NamedChild(I), ADepth);
  end;

begin
  Tbl := TRoutineVarTable.Create;
  Header := AProc.ChildByField('header');
  if not Header.IsNull then
  begin
    Args := Header.ChildByField('args');
    AddArgs(Args);
    Ret := Header.ChildByField('type');
    if not Ret.IsNull then
    begin
      RV := Default(TRoutineVar);
      RV.Name := 'result';
      RV.Display := 'Result';
      RV.Kind := vkResult;
      RV.TypeText := Trim(NodeStr(Ret, ASrc));
      RV.DeclLine := Integer(Header.StartPoint.Row) + 1;
      RV.DeclCol  := Integer(Header.StartPoint.Column) + 1;
      Tbl.Add(RV);
      ResultIdx := Tbl.IndexOf('result');
      NameN := Header.ChildByField('name');
      { Alias BOTH the full header name and its bare last segment: a method
        `TFoo.Bar` sets Result by `Bar := X`. No local or parameter can
        legally share the routine's name, so the alias shadows nothing. }
      if (not NameN.IsNull) and (ResultIdx >= 0) then
      begin
        Tbl.Alias(LowerCase(NodeStr(NameN, ASrc)), ResultIdx);
        Tbl.Alias(OwnNameSegment(NodeStr(NameN, ASrc)), ResultIdx);
      end;
    end;
  end;
  for I := 0 to AProc.NamedChildCount - 1 do
  begin
    Sec := AProc.NamedChild(I);
    if Sec.NodeType = 'declVars' then AddDeclVars(Sec);
  end;
  PendingDefs := nil;
  AddInlineVars(AProc.ChildByField('body'));
  RegisterRedeclaredDefs;
  { nested routines are `local:` defProc siblings of the body (declared before
    `begin`), so walk the whole defProc -- not just the body -- to find captures. }
  MarkCaptures(AProc, 0);
  Result := Tbl;
end;

{ ----- read/def collection ----- }

{ Leftmost-identifier base var of an expression: `x`, `x.f`, `x[i]`, `x.f.g` -> x.
  Returns -1 when the base is not a routine var. }
function LeftmostBaseVar(const N: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): Integer;
var Cur, Nxt, IdN: TTSNode; Guard: Integer;
begin
  Result := -1;
  Cur := N;
  Guard := 0;
  while (not Cur.IsNull) and (Guard < 32) do  // dl:ok magic-literal@bb9d -- measured literal is a local bound/weight used once, documented by its line -- SLZ-S10 2026-11-22
  begin
    Inc(Guard);
    if Cur.NodeType = 'identifier' then
      Exit(AVars.IndexOfAt(LowerCase(NodeStr(Cur, ASrc)), Integer(Cur.StartByte)));
    if Cur.NodeType = 'varAssignDef' then
    begin
      IdN := Cur.ChildByField('name');
      if IdN.IsNull then IdN := FirstIdentChild(Cur);
      if IdN.IsNull then Exit(-1);
      Exit(AVars.IndexOfAt(LowerCase(NodeStr(IdN, ASrc)), Integer(IdN.StartByte)));
    end;
    Nxt := Cur.ChildByField('lhs');
    if Nxt.IsNull then Nxt := Cur.ChildByField('entity');
    { FirstOperandChild, not NamedChild(0). `@Buf[0]` parses as
      exprUnary(kAt, exprSubscript) -- verified with tools\dumpnode -- and the
      operator is a NAMED child, so NamedChild(0) was kAt, which has no
      identifier beneath it, so this returned -1 and the address-of was not
      treated as a possible def of Buf at all. CollectReadsAndCallDefs then fell
      through to its read walk and recorded Buf as a READ.

      That inverted the meaning of the line: `Reader.GetText(Pos, @Chunk[0], N)`
      FILLS the buffer, and used-before-assignment reported it as a use before
      assignment (YADFOT.Wizard.pas:243 and :247, where 243 is the fill call, so
      a dl:ok there would have recorded something untrue). Note this function's
      own doc-comment already claimed `@x` was treated as a possible def -- the
      intent was right and only the descent was wrong. }
    if Nxt.IsNull then Nxt := FirstOperandChild(Cur);
    if Nxt.IsNull then Exit(-1);
    Cur := Nxt;
  end;
end;

procedure ApplyWithRecordEntity(const AItem: TCfgItem; const ASrc: TBytes;
  AVars: TRoutineVarTable; AReads, ACallDefs: TList<Integer>;
  const AIsRecordMethodDef: TRecordMethodDefPredicate);
var Idx: Integer;
begin
  if not AItem.WithEntity then Exit;
  if not Assigned(AIsRecordMethodDef) then Exit;
  { 2.9 GUARDS28: `with Result do`, `with Item, Result do`, `with Result.Head do`: the fields of the result are filled here.
    The flow graph has an item for the first entity only, so the others are read from the statement. }
  if not AItem.Node.Parent.IsNull then
    for var K: Integer := 0 to AItem.Node.Parent.NamedChildCount - 1 do
    begin
      var Entity: TTSNode := AItem.Node.Parent.NamedChild(K);
      if Entity.NodeType = 'kDo' then Break;
      Idx := LeftmostBaseVar(Entity, ASrc, AVars);
      if (Idx < 0) or (AVars.Get(Idx).Kind <> vkResult) or NodeStr(Entity, ASrc).Contains('^') then Continue;
      AReads.Remove(Idx);
      if ACallDefs.IndexOf(Idx) < 0 then ACallDefs.Add(Idx);
    end;
  var Name: TTSNode := AItem.Node;
  var Element: Boolean := Name.NodeType = 'exprSubscript'; { 2.8 PREC28-B: `with Stack[Top] do` }
  if Element then Name := Name.ChildByField('entity');
  if Name.IsNull or (Name.NodeType <> 'identifier') then Exit;
  Idx := AVars.IndexOfAt(LowerCase(NodeStr(Name, ASrc)), Integer(Name.StartByte));
  if Idx < 0 then Exit;
  if not AIsRecordMethodDef(AVars.Get(Idx).TypeText, if Element then RECORD_ELEMENT else '') then Exit;
  AReads.Remove(Idx);
  if ACallDefs.IndexOf(Idx) < 0 then ACallDefs.Add(Idx);
end;

{ 2.9 GUARDS28: AValue is the right side of `P := ..` with P a local pointer the routine only reads through: every other mention
  of P is P^ or P[I] in a place that reads, or P in a Write. Then nothing fills what P points to by way of P. }
function PointerOnlyReads(const AValue: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable; const AParamMode: TParamModeLookup): Boolean;
var
  Pointer: Integer;

  function IsPlainWrite(const ACall: TTSNode): Boolean;
  begin
    Result := MatchText(Trim(NodeStr(ACall.ChildByField('entity'), ASrc)), ['Write', 'WriteLn']);
  end;

  { ATop is the pointer with everything that is read through it: P^.Next, P[3] }
  function OnlyRead(const AName: TTSNode): Boolean;
  begin
    var Top: TTSNode := AName;
    while MatchStr(Top.Parent.NodeType, ['exprUnary', 'exprSubscript', 'exprDot']) and (Top.Parent.StartByte = AName.StartByte) do
      Top := Top.Parent;
    var Up: TTSNode := Top.Parent;
    var Bare: Boolean := Top = AName;
    if Up.NodeType = 'exprArgs' then
    begin
      if IsPlainWrite(Up.Parent) then Exit(True);
      if Bare or not Assigned(AParamMode) or (Up.Parent.ChildByField('entity').NodeType <> 'identifier') then Exit(False);
      for var K: Integer := 0 to Up.NamedChildCount - 1 do
        if Up.NamedChild(K) = Top then Exit(AParamMode(Trim(NodeStr(Up.Parent.ChildByField('entity'), ASrc)), K) in [pmConst, pmValue]);
      Exit(False);
    end;
    if Up.NodeType = 'assignment' then Exit((Up.ChildByField('lhs') = Top) = Bare);
    Result := not Bare and (Up.NodeType = 'exprBinary');
  end;

  function Walk(const N: TTSNode): Boolean;
  begin
    if (N.NodeType = 'identifier') and (AVars.IndexOfAt(NodeText(N, ASrc), Integer(N.StartByte)) = Pointer)
       and not StartsText('decl', N.Parent.NodeType) then Exit(OnlyRead(N));
    Result := True;
    for var K: Integer := 0 to N.NamedChildCount - 1 do
      if not Walk(N.NamedChild(K)) then Exit(False);
  end;

begin
  var Up: TTSNode := AValue.Parent;
  if Up.IsNull or (Up.NodeType <> 'assignment') or (Up.ChildByField('rhs').StartByte <> AValue.StartByte) or (Up.ChildByField('lhs').NodeType <> 'identifier') then Exit(False);
  Pointer := AssignmentTargetIndex(Up, ASrc, AVars);
  if (Pointer < 0) or (AVars.Get(Pointer).Kind <> vkLocal) or AVars.Get(Pointer).Captured then Exit(False);
  var Routine: TTSNode := Up;
  while not Routine.Parent.IsNull and (Routine.NodeType <> 'defProc') and (Routine.NodeType <> 'lambda') do Routine := Routine.Parent;
  Result := Walk(Routine);
end;

procedure CollectReadsAndCallDefs(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable; AReads, ACallDefs: TList<Integer>;
  const AIsRecordMethodDef: TRecordMethodDefPredicate = nil;
  const AParamMode: TParamModeLookup = nil);

  { The whole right side `@Buf[0]` that the address operator N starts. }
  function WholeAddress(const N: TTSNode): TTSNode;
  begin
    Result := N;
    while not Result.Parent.IsNull and MatchStr(Result.Parent.NodeType, ['exprSubscript', 'exprDot']) and (Result.Parent.StartByte = N.StartByte) do
      Result := Result.Parent;
  end;

  { 2.8 PREC28-B: `P := @Buf[0]` takes the ADDRESS of the local, it reads nothing, and the callee or the pointer
    usually fills it. Only the local's own storage counts: `@Ptr^.F`, `@Ptr[0]` and `@Obj.F` read the pointer / the
    reference first, so a base that is dereferenced, a pointer that is indexed and a dot on anything but a record
    stay reads. Asked in the definite-assignment walk only (AIsRecordMethodDef assigned): liveness must keep the read. }
  function AddressTakenOf(const N: TTSNode; out AIdx: Integer): Boolean;
  begin
    AIdx := -1;
    if not IsAddrOfExpr(N) then Exit(False);
    AIdx := LeftmostBaseVar(N, ASrc, AVars);
    if (AIdx < 0) or NodeStr(N, ASrc).Contains('^') then Exit(False);
    var Base: TTSNode := FirstOperandChild(N);
    var TypeText: string := Trim(AVars.Get(AIdx).TypeText);
    { the grammar binds @ first: @Obj.F is (@Obj).F and @Ptr[0] is (@Ptr)[0], so the parent decides }
    if Base.NodeType = 'identifier' then
    begin
      if N.Parent.NodeType = 'exprUnary' then Exit(False); { (@Ptr)^ }
      if N.Parent.NodeType = 'exprDot' then Exit(AIsRecordMethodDef(TypeText, ''));
      if N.Parent.NodeType = 'exprSubscript' then Exit(not IsPointerTypeText(TypeText));
      Exit(True);
    end;
    if NodeStr(N, ASrc).Contains('.') then Exit(AIsRecordMethodDef(TypeText, ''));
    Result := (Base.NodeType = 'exprSubscript') and (Base.ChildByField('entity').NodeType = 'identifier') and not IsPointerTypeText(TypeText);
  end;

  { 2.8 PREC28-B: `Read(Bytes[0], SizeOf(Bytes))` and `S.ReadBuffer(Buf[0], N)` with several overloads: no signature
    answers, but a routine named Read.. or Recv.. that also gets a size fills the array element it is handed; so do Read and
    ReadLn. Definite assignment only. }
  function IsReadBuffer(const AEntity, AArg: TTSNode): Boolean;
  begin
    if AEntity.IsNull or (AArg.NodeType <> 'exprSubscript') or not Assigned(AIsRecordMethodDef) then Exit(False);
    var Name: string := NodeStr(if AEntity.NodeType = 'exprDot' then AEntity.ChildByField('rhs') else AEntity, ASrc);
    Result := MatchText(Name, ['Read', 'ReadLn'])
      or ((StartsText('Read', Name) or StartsText('Recv', Name)) and (AArg.Parent.NamedChildCount > 1));
  end;

  { 2.8 PREC28-B: `Move(Src[0], Key[1], 16)` / `FillChar(Rec.Tail, 5, 0)` write into the storage of the local. A dynamic
    array has none before SetLength, an object field reads the reference: those stay reads. }
  function FillsOwnStorage(const ACallee: string; AArgIndex, AIdx: Integer; const AArg: TTSNode): Boolean;
  begin
    if not Assigned(AIsRecordMethodDef) or NodeStr(AArg, ASrc).Contains('^') then Exit(False);
    if not ((SameText(ACallee, 'Move') and (AArgIndex = 1)) or (SameText(ACallee, 'FillChar') and (AArgIndex = 0))) then Exit(False);
    var TypeText: string := Trim(AVars.Get(AIdx).TypeText);
    if AIsRecordMethodDef(TypeText, '') then Exit(True);
    Result := (AArg.NodeType = 'exprSubscript') and not NodeStr(AArg.ChildByField('entity'), ASrc).Contains('.')
      and not IsPointerTypeText(TypeText) and not StartsText('array of', TypeText) and not StartsText('TArray<', TypeText)
      and not SameText(TypeText, 'TBytes') and not EndsText('string', TypeText);
  end;

  { 2.8 PREC28-B: the bare name of a call, also for `Windows.LookupPrivilegeValue(..)`: the unit in front changes nothing }
  function CalleeName(const AEntity: TTSNode): string;
  begin
    Result := '';
    if AEntity.IsNull then Exit;
    if AEntity.NodeType = 'identifier' then Exit(Trim(NodeStr(AEntity, ASrc)));
    if (AEntity.NodeType = 'exprDot') and MatchText(NodeStr(AEntity.ChildByField('lhs'), ASrc),
      ['System', 'Windows', 'Winapi.Windows', 'SysUtils', 'System.SysUtils']) then
      Result := Trim(NodeStr(AEntity.ChildByField('rhs'), ASrc));
  end;
  procedure Walk(const N: TTSNode; AAfterDot: Boolean);  // dl:ok deep-nesting@c288, too-many-exit-points@17f3, cyclomatic-complexity@77f0, cognitive-complexity@c3d0 -- REVIEWED 2026-12-27 INT29: now cyclomatic-complexity 66, cognitive-complexity 128, more branches of the same kind, the reason stands; REVIEWED 2026-12-26 SELFLZ29: grown to too-many-exit-points 9, cyclomatic-complexity 65, cognitive-complexity 127, the reason stands; deep-nesting: measured 6 deep (max 5), too-many-exit-points: measured 6 Exits (max 5), cyclomatic-complexity: measured 45 (max 30), cognitive-complexity: measured 88 (max 65); one walker routine, a split is outside the mechanical SLZ batch -- SLZ-S10 2026-11-22
  var I, Idx: Integer; K: string; ArgsN, Arg, Lhs, Ent: TTSNode;
      CalleeNm: string; Mode: TParamMode; IsNamedArg: Boolean;
  begin
    if N.IsNull then Exit;
    K := N.NodeType;
    { A TYPE ANNOTATION IS NEVER A VARIABLE READ.

      `var Opt: A.B.C.TThing;` parses as
        varDef(kVar, identifier, type: (type (typeref (typerefDot ...))))
      -- verified with tools\dumptree, NOT read off the grammar comments, which
      this repo has been wrong about five times. Note typerefDot, not exprDot:
      the exprDot case below suppresses the rhs of a dot, but a typerefDot fell
      through to the generic walk at the bottom, which counted EVERY component
      of the dotted name as a bare identifier read.

      What that cost: DRagLint.CLI.pas:21160 declares
      `var ProxyOpt: DRagLint.LSP.Proxy.TLspProxyOptions;`, and the same routine
      declares a local `LSP` twenty lines further down. The middle component of
      the TYPE was read as a use of that local before assignment, at ERROR
      severity, on a line that assigns nothing at all.

      Gap-free, and that matters on this rule -- its author refused two wider
      suppressions in writing because any gap hides a TRUE positive. There is no
      gap here: nothing inside a Delphi type annotation can read a local. Array
      bounds and generic arguments are constant expressions, and a value read
      lives in the initialiser, which is a sibling of this node, not a child.

      Pinned by DLTester DLT.T4fs1.FlowTyperefNotARead, whose K1/K2
      cases are genuine reads of the SAME name and must keep firing. }
    if (K = 'type') or (K = 'typeref') then Exit;
    { AN INLINE DECLARATION IS NOT A READ OF THE NAME IT DECLARES. `var Why:
      string;` parses as varDef(kVar, identifier, type) -- dumped, not guessed --
      and the identifier is the declared name. With an initialiser the node is
      an assignment's varAssignDef lhs instead, which never reaches this walk.
      The cost of walking it (gap log 2026-10-14T07:04:18): an earlier
      `var Why := ...` in an inner block owns the slot for the name, so the
      outer declaration read as a use of the inner one, "may be used before it
      is assigned", on a line that assigns and reads nothing. }
    if K = 'varDef' then Exit;
    if Assigned(AIsRecordMethodDef) and AddressTakenOf(N, Idx) then
    begin
      { 2.9 GUARDS28: a pointer that is only read through fills nothing: no read, and no definition either }
      if (ACallDefs.IndexOf(Idx) < 0) and not PointerOnlyReads(WholeAddress(N), ASrc, AVars, AParamMode) then ACallDefs.Add(Idx);
      var WasRead: Boolean := AReads.IndexOf(Idx) >= 0;
      for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), False);  { the index expressions }
      if not WasRead then AReads.Remove(Idx);
      Exit;
    end;
    if K = 'identifier' then
    begin
      if not AAfterDot then
      begin
        Idx := AVars.IndexOfAt(LowerCase(NodeStr(N, ASrc)), Integer(N.StartByte));
        if (Idx >= 0) and (AReads.IndexOf(Idx) < 0) then AReads.Add(Idx);
      end;
      Exit;
    end;
    { 2.8 PREC28-B: `inherited;` / `Result := inherited;` hands every parameter on under its own mode: out and var ones
      come back assigned, the others are read. }
    if (K = 'inherited') and SameText(Trim(NodeStr(N, ASrc)), 'inherited') then
    begin
      for I := 0 to AVars.Count - 1 do
        case AVars.Get(I).Kind of
          vkParamOut: if ACallDefs.IndexOf(I) < 0 then ACallDefs.Add(I);
          vkParamVar:
            begin
              if AReads.IndexOf(I) < 0 then AReads.Add(I);
              if ACallDefs.IndexOf(I) < 0 then ACallDefs.Add(I);
            end;
          vkParamValue: if AReads.IndexOf(I) < 0 then AReads.Add(I);
        end;
      Exit;
    end;
    if K = 'exprDot' then
    begin
      Lhs := N.ChildByField('lhs');
      { A method invoked on a record local (`St.Reset`, or the entity of
        `St.SkipNonCode(Line, k)` reached via the exprCall case below) is a
        DEFINITION of St, not a read of its not-yet-assigned state -- the
        idiomatic way a record establishes its own initial value, since it has
        no constructor. Only a bare-identifier receiver qualifies (a chained
        `Foo.St.Reset` falls through to the plain read walk below, same as
        today) and only when AIsRecordMethodDef actually confirms BOTH that the
        receiver's declared type is a record AND that the dot's rhs resolves to
        a callable member of it -- a plain field access (`St.Total`) is left as
        a read, so a genuinely uninitialised record field access still flags. }
      if Assigned(AIsRecordMethodDef) and (Lhs.NodeType = 'identifier') then
      begin
        Idx := AVars.IndexOfAt(LowerCase(NodeStr(Lhs, ASrc)), Integer(Lhs.StartByte));
        if (Idx >= 0) and AIsRecordMethodDef(AVars.Get(Idx).TypeText, NodeStr(N.ChildByField('rhs'), ASrc)) then
        begin
          if ACallDefs.IndexOf(Idx) < 0 then ACallDefs.Add(Idx);
          Exit; { rhs is a member name, not a var read }
        end;
      end;
      Walk(Lhs, False);
      Walk(N.ChildByField('rhs'), True); { member name, not a var read }
      Exit;
    end;
    if K = 'exprCall' then
    begin
      ArgsN := N.ChildByField('args');
      { The callee's bare name, for the parameter-mode lookup. Same derivation as
        CollectCallArgs: only a bare-identifier entity is resolvable by name, so
        a method call (exprDot entity) yields '' and every argument then keeps
        the pmUnknown/conservative path. }
      Ent := N.ChildByField('entity');
      CalleeNm := CalleeName(Ent);
      { 2.8 PREC28-B: the operand of SizeOf is never evaluated: `Fill(@R.Year, SizeOf(R.Year))` neither reads nor sets R. }
      if Assigned(AIsRecordMethodDef) and SameText(CalleeNm, 'SizeOf') then Exit;
      if not ArgsN.IsNull then
        for I := 0 to ArgsN.NamedChildCount - 1 do
        begin
          Arg := ArgsN.NamedChild(I);
          { An Automation NAMED argument Foo(Name := Value) (grammar v1.4.9, node exprArgNamed)
            is a label plus a value: the label is NOT a read of a same-named local, and its
            position says nothing about the callee's parameter order (RG2, wave 150). Judge the
            value only, with the conservative pmUnknown mode. }
          IsNamedArg := Arg.NodeType = 'exprArgNamed';
          Arg := ArgValueNode(Arg);
          if Arg.IsNull then Continue;
          { WHAT THE CALLEE DOES WITH THIS ARGUMENT, when it can be known.
            var/out -> passing a local DEFINES it. value/const -> READS it.
            pmUnknown -> both, which is what this code did for every argument
            before the signature was consulted. See TParamModeLookup. }
          Mode := pmUnknown;
          if Assigned(AParamMode) and (CalleeNm <> '') and (not IsNamedArg) then Mode := AParamMode(CalleeNm, I);
          { 2.8 PREC28-B: only a variable can stand in a var / out position, so a call there is a cast: `Word(R.Year)`. }
          if (Mode = pmVar) or (Mode = pmOut) then Arg := CastOperand(Arg);
          { the arg's base var may be assigned by the callee (var/out param, e.g.
            SetLength(Result.Must,..) / SetLength(arr,..)) -> a possible def.
            NOT recorded when the signature says the parameter is by value: that
            is the half that was manufacturing shape C's false positives. }
          Idx := LeftmostBaseVar(Arg, ASrc, AVars);
          { THE POSSIBLE-DEF IS NEVER WITHDRAWN, not even when the signature says
            "by value". This is the SAFE DIRECTION and it was established by
            measurement, after the unsafe one was tried and rejected.

            "By value" does not mean "not written" in Delphi, because a by-value
            POINTER parameter is the standard Win32 out-buffer idiom. Two cases
            from the ORM3 A/B, both reported at the line that FILLS the buffer:

              GetTempFileName(PathBuf, 'mco', 0, NameBuf)   lpTempFileName: LPWSTR
              RtlCaptureStackBackTrace(0, N, @Frames[0], nil)   a plain Pointer

            The second is caught by IsAddrOfExpr; the FIRST is not, because
            Delphi takes the array's address implicitly and there is no `@` to
            see. There is no syntactic signal, and the signature actively
            misleads. So this change only ever ADDS certainty (a KNOWN var/out
            withdraws a spurious READ, below) and never removes a def -- which
            makes it a strict false-positive reduction that cannot manufacture a
            finding. }
          if (Idx >= 0) and (ACallDefs.IndexOf(Idx) < 0) then ACallDefs.Add(Idx);
          { A BARE IDENTIFIER PASSED BY VALUE IS A READ. Stage 2 of
            INBOX-used-before-assignment-false-positives, and it was BLOCKED on
            `absolute` aliasing until that shipped: `Overlay: cardinal absolute
            InVal` is assigned through its alias, and turning this into a read
            reported all three MStreams.pas ReverseBytes overloads as false
            ERRORS while the aliasing was unmodelled.

            Recorded HERE because the walk below deliberately skips bare
            identifiers. The possible-def above is still recorded and is NEVER
            withdrawn -- "by value" does not mean "not written" in Delphi -- so
            this adds a read without removing the protection a genuinely
            out-writing callee relies on.

            pmUnknown keeps the old silence, and that now includes every
            POINTER-typed parameter: see LooksLikePointerType in FlowChecks,
            where `GetTempFileName(..., NameBuf)` is the measured case. }
          if (Idx >= 0) and ((Mode = pmValue) or (Mode = pmConst))
             and (Arg.NodeType = 'identifier') and (AReads.IndexOf(Idx) < 0) then
            AReads.Add(Idx);
          { still walk non-identifier args for reads of OTHER vars (indices etc.) }
          if Arg.NodeType <> 'identifier' then
          begin
            { `@X` is a WRITE of X, so the base must not come back out of that
              walk as a read. The walk still has to happen -- an index expression
              (`@Buf[Ofs]`) can read other variables -- so the base's read is
              removed afterwards, and ONLY when this walk is what introduced it,
              so an earlier genuine read of X in the same item survives.

              Without this, fixing LeftmostBaseVar was not enough: the CallDef was
              recorded correctly and then the very next line put the same variable
              in AReads, and FlowChecks tests reads against the state BEFORE the
              item's own CallDefs are applied. So `GetModuleFileNameA(0, @Buf[0],
              Length(Buf))` still reported Buf as used-before-assignment on the
              line that fills it.

              Scoped to address-of deliberately. Dropping every read that is also
              a CallDef would silence the genuine case too -- `Writeln(Arr[0])`
              with Arr never assigned adds Arr to BOTH lists, and that one must
              keep firing. }
            var BaseWasRead: Boolean := (Idx >= 0) and (AReads.IndexOf(Idx) >= 0);
            Walk(Arg, False);
            { SHAPE C. `ReadFile(H, Buf[0], ...)`: the walk above put Buf in
              AReads because `Buf[0]` is not a bare identifier, and FlowChecks
              tests reads against the state BEFORE this item's own CallDefs
              apply -- so Buf reported used-before-assignment on the line that
              fills it. When the signature SAYS the parameter is var/out, the
              base is being written, not read, exactly as for `@X`. The
              BaseWasRead guard is unchanged: only a read this walk introduced
              is withdrawn, so an earlier genuine read of X in the same item
              survives. }
            if (Idx >= 0) and (not BaseWasRead)
               and (IsAddrOfExpr(Arg) or (Mode = pmVar) or (Mode = pmOut) or ((Mode = pmUnknown) and (IsReadBuffer(Ent, Arg) or FillsOwnStorage(CalleeNm, I, Idx, Arg)))) then
            begin
              var RP: Integer := AReads.IndexOf(Idx);
              if RP >= 0 then AReads.Delete(RP);
            end;
          end;
        end;
      Walk(N.ChildByField('entity'), False);
    end
    else if K = 'exprIf' then
    begin
      { THE CONDITION RUNS BEFORE EITHER BRANCH. An inline-if is ONE item, and
        FlowChecks tests the item's reads against the state BEFORE its call defs
        apply -- so `var Key := if FindRoutine(F, L, Rt) then Rt.Id else -F;`
        reported Rt as used before assignment, on the line whose condition
        assigns it (gap log 2026-10-14T11:31:44). Written as two statements --
        `Found := FindRoutine(F, L, Rt); if Found then Key := Rt.Id` -- the
        call def lands first and nothing fires; this restores that order inside
        the expression. Withdrawn: only a branch read the BRANCH walk introduced,
        of a var the CONDITION walk newly call-defined. A read of the same var
        already present before the condition (`X.A + (if G(X) ...)`) survives. }
      var DefsFrom: Integer := ACallDefs.Count;
      Walk(N.ChildByField('condition'), False);
      var CondDefs: TArray<Integer> := nil;
      for I := DefsFrom to ACallDefs.Count - 1 do CondDefs := CondDefs + [ACallDefs[I]];
      for I := 0 to N.NamedChildCount - 1 do
      begin
        Arg := N.NamedChild(I);
        if Arg = N.ChildByField('condition') then Continue;
        var ReadsBefore: Integer := AReads.Count;
        Walk(Arg, False);
        { AReads only ever APPENDS, so what this branch introduced is the tail }
        for Idx in CondDefs do
        begin
          var RP: Integer := AReads.IndexOf(Idx);
          if RP >= ReadsBefore then AReads.Delete(RP);
        end;
      end;
    end
    else
      { The generic arm, now an ELSE rather than a fall-through. Behaviour is
        identical -- the exprCall arm ended in Exit -- and it keeps this routine
        inside the five-exit budget after the type guard above added one. }
      for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), False);
  end;

begin
  Walk(ANode, False);
end;

function AssignmentTargetIndex(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable): Integer;
var Lhs, IdN: TTSNode;
begin
  Result := -1;
  Lhs := ANode.ChildByField('lhs');
  if Lhs.IsNull then Exit;
  if Lhs.NodeType = 'identifier' then
    Result := AVars.IndexOfAt(LowerCase(NodeStr(Lhs, ASrc)), Integer(Lhs.StartByte))
  else if Lhs.NodeType = 'varAssignDef' then
  begin
    IdN := Lhs.ChildByField('name');
    { FirstIdentChild, not NamedChild(0). An inline declaration parses as
      varAssignDef(kVar, identifier) -- verified with tools\dumpnode -- and the
      kVar keyword is a NAMED child, so NamedChild(0) was the keyword and this
      looked up a routine var literally called "var", which never exists. Every
      inline `var X := Expr` therefore failed to register as a whole-var
      definition, so the freed/dangling state of X survived the loop back-edge
      and `X.Free` inside the loop body was reported as a double free. }
    if IdN.IsNull then IdN := FirstIdentChild(Lhs);
    if not IdN.IsNull then Result := AVars.IndexOfAt(LowerCase(NodeStr(IdN, ASrc)), Integer(IdN.StartByte));
  end;
  { indexed/qualified writes (a[i] := / x.f :=) are NOT whole-var definitions }
end;

function AssignmentBaseIndex(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable): Integer;
begin
  Result := LeftmostBaseVar(ANode.ChildByField('lhs'), ASrc, AVars);
end;

function AssignmentDefIndex(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable;
  const AIsRecordMethodDef: TRecordMethodDefPredicate): Integer;
var Lhs, Cast: TTSNode; CastName: string;
begin
  Result := AssignmentBaseIndex(ANode, ASrc, AVars);
  if Result >= 0 then Exit;
  Lhs := ANode.ChildByField('lhs');
  if Lhs.IsNull then Exit;
  Cast := if Lhs.NodeType = 'exprDot' then Lhs.ChildByField('lhs') else Lhs;
  { 2.8 PREC28-B: `TSlots(AElements)[I] := V` fills an untyped parameter; there is no other way to write one }
  if (Lhs.NodeType = 'exprSubscript') and (Lhs.NamedChildCount > 0) and (Lhs.NamedChild(0).NodeType = 'exprCall') then
  begin
    Result := LeftmostBaseVar(CastOperand(Lhs.NamedChild(0)), ASrc, AVars);
    if (Result >= 0) and (Trim(AVars.Get(Result).TypeText) <> '') then Result := -1;
    Exit;
  end;
  { 2.11: `PDWord(@Block[0])^ := V` writes into the storage of the local. A pointer, a dynamic array and an object field are read
    first to find the place, so those stay reads. }
  if (Lhs.NodeType = 'exprUnary') and (Lhs.ChildByField('operator').NodeType = 'kHat') and Assigned(AIsRecordMethodDef) then
  begin
    Cast := Lhs.ChildByField('operand');
    if Cast.IsNull or (Cast.NodeType <> 'exprCall') then Exit;
    var Place: string := Trim(NodeStr(CastOperand(Cast), ASrc));
    if not StartsText('@', Place) or Place.Contains('^') or Place.Contains('.') then Exit;
    Result := LeftmostBaseVar(CastOperand(Cast), ASrc, AVars);
    if Result < 0 then Exit;
    var Held: string := Trim(AVars.Get(Result).TypeText);
    var IsElsewhere: Boolean := IsPointerTypeText(Held) or StartsText('array of', Held) or StartsText('TArray<', Held)
      or SameText(Held, 'TBytes') or EndsText('string', Held);
    if Place.Contains('[') and IsElsewhere then Result := -1;
    Exit;
  end;
  if Cast.IsNull or (Cast.NodeType <> 'exprCall') then Exit;
  if Lhs.NodeType = 'exprDot' then
  begin
    CastName := Trim(NodeStr(Cast.ChildByField('entity'), ASrc));
    if (not MatchText(CastName, OVERLAY_RECORDS)) and not (Assigned(AIsRecordMethodDef) and AIsRecordMethodDef(CastName, '')) then Exit;
  end;
  Result := LeftmostBaseVar(CastOperand(Cast), ASrc, AVars);
end;

{ True when the routine around AName names the same variable again behind it. }
function NamedLater(const AName: TTSNode; const ASrc: TBytes): Boolean;
begin
  var Routine: TTSNode := AName;
  while not Routine.Parent.IsNull and (Routine.NodeType <> 'defProc') and (Routine.NodeType <> 'lambda') do Routine := Routine.Parent;
  var Rest: string := TSourcePage.ByteText(ASrc, Integer(AName.EndByte), Integer(Routine.EndByte) - Integer(AName.EndByte));
  Result := TRegEx.IsMatch(Rest, '\b' + NodeText(AName, ASrc) + '\b', [roIgnoreCase]);
end;

function ArrayOnlyReadAsText(const AValue: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): Boolean;
begin
  Result := PointerOnlyReads(AValue, ASrc, AVars, nil) and not NamedLater(AValue, ASrc);
end;

procedure ApplyArrayHandOver(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable; AReads, ACallDefs: TList<Integer>);
var Rhs: TTSNode; Src, Dst: Integer; T: string;
begin
  Rhs := ANode.ChildByField('rhs');
  if Rhs.IsNull or (Rhs.NodeType <> 'identifier') then Exit;
  Src := AVars.IndexOfAt(NodeText(Rhs, ASrc), Integer(Rhs.StartByte));
  Dst := AssignmentTargetIndex(ANode, ASrc, AVars);
  if (Src < 0) or (Dst < 0) then Exit;
  T := LowerCase(AVars.Get(Src).TypeText);
  if not (T.StartsWith('array') and T.Contains('[') and T.EndsWith('char') and IsPointerTypeText(AVars.Get(Dst).TypeText)) then Exit;
  if ArrayOnlyReadAsText(Rhs, ASrc, AVars) then Exit;
  AReads.Remove(Src);
  if ACallDefs.IndexOf(Src) < 0 then ACallDefs.Add(Src);
end;

procedure ApplyEntryDefs(const ABlock: TCfgBlock; AVars: TRoutineVarTable;
  var AMust, AMay: TArray<Boolean>; AValue: Boolean);
var Idx: Integer;
begin
  { EntryDefs carry a NAME, not a position: a name declared in several blocks
    (B-14, one slot per declaration) is defined in every slot it owns. Only the
    block's own slot is live here; the others are out of scope and unread. }
  for var Item in ABlock.EntryDefs do
    for Idx := 0 to AVars.Count - 1 do
      if (AVars.Get(Idx).Name = Item)
         or (Idx = AVars.IndexOf(Item)) then { an alias name }
      begin
        AMust[Idx] := AValue;
        AMay[Idx] := AValue;
      end;
end;

/// <summary>Visits every bare identifier argument that a call re-points: one passed WHOLE to a var or out parameter, per
/// AParamMode, of a call under ANode.</summary>
/// <param name="ANode">Any node; its whole subtree is searched for calls, nested routines and anonymous methods excluded.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="AParamMode">Callee parameter-mode lookup by bare callee name; nil makes this a no-op.</param>
/// <param name="AIsTracked">Asked first for each identifier argument; False skips it without a signature lookup (the lookup
/// is the expensive step). Nil = every identifier is asked.</param>
/// <param name="AOnRebind">Called with the identifier node of each re-pointed argument.</param>
/// <remarks>2.5 USEAFTERFREE25: the ONE statement of the refill rule, shared by double-free (ApplyCallArgRebinds) and
/// use-after-free (DRagLint.Diagnostics.AstChecks). Only a KNOWN var / out mode counts (pmUnknown, by-value and const do
/// not); System.Assigned is excluded (its untyped var only tests the argument); a named argument and a non-identifier
/// (`P.Child`, `P[I]`) never count.</remarks>
procedure ForEachRebindingArg(const ANode: TTSNode; const ASrc: TBytes; const AParamMode: TParamModeLookup;
  const AIsTracked: TFunc<TTSNode, Boolean>; const AOnRebind: TProc<TTSNode>);

  procedure Walk(const N: TTSNode);
  var
    I       : Integer;
    Ent     : TTSNode;
    ArgsN   : TTSNode;
    V       : TTSNode;
    Arg     : TTSNode;
    CalleeNm: string;
  begin
    if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Ent := N.ChildByField('entity');
      ArgsN := N.ChildByField('args');
      CalleeNm := if (not Ent.IsNull) and (Ent.NodeType = 'identifier') then Trim(NodeStr(Ent, ASrc)) else '';
      { 2.11: List.GetData(.., Body): a method is asked for as `.GetData`; a lookup that knows free routines only answers nothing }
      if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then CalleeNm := '.' + Trim(NodeStr(Ent.ChildByField('rhs'), ASrc));
      { System.Assigned is declared `Assigned(var P)` -- an untyped var that only TESTS P. Answered pmVar by the
        intrinsic table, it would hide `P.Free; if Assigned(P) then P.Free;`, the classic double free. }
      if SameText(CalleeNm, 'Assigned') then CalleeNm := '';
      if (CalleeNm <> '') and (not ArgsN.IsNull) then
        for I := 0 to ArgsN.NamedChildCount - 1 do
        begin
          Arg := ArgsN.NamedChild(I);
          { a named argument's position says nothing about the signature }
          if Arg.NodeType = 'exprArgNamed' then Continue;
          V := ArgValueNode(Arg);
          if V.IsNull or (V.NodeType <> 'identifier') then Continue;
          if Assigned(AIsTracked) and (not AIsTracked(V)) then Continue;
          if AParamMode(CalleeNm, I) in [pmVar, pmOut] then AOnRebind(V);
        end;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  if Assigned(AParamMode) then Walk(ANode);
end;

procedure ApplyCallArgRebinds(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable;  // dl:ok data-clump@8279 -- REVIEWED 2026-12-23 FPFIX25-3: (node, source, var table) is this unit's free-routine convention, shared by the 10 lattice helpers it names; a record for it is a unit-wide refactor
  const AParamMode: TParamModeLookup; const AMust, AMay: TArray<Boolean>);
var
  Must: TArray<Boolean>;
  May : TArray<Boolean>;
begin
  { TArray is a reference: Must / May are the caller's arrays under another name, so the writes below land there }
  Must := AMust;
  May  := AMay;
  ForEachRebindingArg(ANode, ASrc, AParamMode,
    function(AId: TTSNode): Boolean
    begin
      Result := AVars.IndexOfAt(LowerCase(Trim(NodeStr(AId, ASrc))), Integer(AId.StartByte)) >= 0;
    end,
    procedure(AId: TTSNode)
    var
      Idx: Integer;
    begin
      Idx := AVars.IndexOfAt(LowerCase(Trim(NodeStr(AId, ASrc))), Integer(AId.StartByte));
      { AMust / AMay are sized AVars.Count, the table Idx comes from }
      Must[Idx] := False;
      May[Idx] := False;
    end);
end;
{ ----- TDefiniteAssignment ----- }

{ DRAGLINT_VERIFY_GEN turns on the gen-set self-check in Transfer.

    1      -- check, and raise EDefAsgnGenMismatch on a disagreement.
    break  -- check, AND deliberately corrupt the checked value so the check
              MUST fire. This is the self-check's POSITIVE CONTROL.

  `break` exists because a verifier that has never been observed to fail is
  indistinguishable from one that is not wired up, and this repo has shipped
  exactly that mistake more than once -- a guard passing by comparing two empty
  sets, a scrub whose mismatch branch returned its raw input and so never ran at
  all. There is no way to plant a fault from OUTSIDE this unit (the property
  under test is a property of this source file), so the fault injection lives
  here, behind a value nobody sets by accident, and DLTester DLT.D2b1.DefasgnGenMemo
  asserts that it does fail.

  Read once and cached: the check is the expensive part, not the env lookup. }
var
  GVerifyGen: Integer = -1;   { -1 unread | 0 off | 1 check | 2 check + inject }

function VerifyGenMode: Integer;
var V: string;
begin
  if GVerifyGen < 0 then
  begin
    V := LowerCase(GetEnvironmentVariable('DRAGLINT_VERIFY_GEN'));
    if V = 'break' then GVerifyGen := 2
    else if V = '1' then GVerifyGen := 1
    else GVerifyGen := 0;
  end;
  Result := GVerifyGen;
end;

constructor TDefiniteAssignment.Create(AVars: TRoutineVarTable; const ASrc: TBytes;
  const AIsRecordMethodDef: TRecordMethodDefPredicate; const AParamMode: TParamModeLookup);
begin
  inherited Create;
  FVars := AVars;
  FSrc := ASrc;
  FIsRecordMethodDef := AIsRecordMethodDef;
  FParamMode := AParamMode;
end;

function TDefiniteAssignment.Direction: TFlowDir; begin Result := fdForward; end;

function TDefiniteAssignment.Bottom: TDefAsgnVal;
var I: Integer;
begin
  { Bottom for MUST (intersection) is "all assigned"; MAY (union) is "none". }
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do begin Result.Must[I] := True;
  Result.May[I] := False; end;
end;

function TDefiniteAssignment.Boundary: TDefAsgnVal;
var I: Integer; V: TRoutineVar;
begin
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do
  begin
    V := FVars.Get(I);
    if V.Kind in [vkParamVar, vkParamConst, vkParamValue] then
    begin Result.Must[I] := True;
    Result.May[I] := True; end
    else begin Result.Must[I] := False;
    Result.May[I] := False; end;
    { captured-by-nested-routine locals: treated as assigned-on-entry (FP guard --
      a nested routine may assign them; prefer suppression over a false positive) }
    if V.Captured then begin Result.Must[I] := True;
    Result.May[I] := True; end;
  end;
end;

function TDefiniteAssignment.Join(const A, B: TDefAsgnVal): TDefAsgnVal;
var I: Integer;
begin
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do
  begin
    Result.Must[I] := A.Must[I] and B.Must[I]; { intersection }
    Result.May[I]  := A.May[I] or B.May[I];     { union }
  end;
end;

{ THE ORIGINAL TRANSFER, unchanged, and now called at most ONCE PER BLOCK.

  MEASURED, session 47. TDefiniteAssignment ran 59.44 s of a 240 s lint-all with
  Transfer at 99.7% of it and blocks re-visited 2.880 times each -- so 65% of
  this walk was recomputing a value that could not have changed. (TEscape sits
  at 1.156 visits/block, which is why the same treatment is NOT applied there:
  it would win 13%, and its transfer is not gen-only anyway.)

  WHY THE MEMO IS SOUND, stated so the next editor can check it in one read:
  after the initial copy of AIn, EVERY write below is `:= True`. Nothing is ever
  cleared, and the SET of indices written depends only on ABlock, FVars, FSrc,
  FIsRecordMethodDef and FParamMode -- never on AIn. So
  Transfer(B, In) = In OR Gen(B), with Gen(B) = TransferDirect(B, all-False).

  IF YOU ADD A `:= False` HERE, OR MAKE A WRITE DEPEND ON AIn, THE MEMO IS
  WRONG. Set DRAGLINT_VERIFY_GEN=1 and the mismatch raises instead of silently
  producing a wrong fixpoint; DLTester DLT.D2b1.DefasgnGenMemo does exactly that. }
function TDefiniteAssignment.TransferDirect(const ABlock: TCfgBlock; const AIn: TDefAsgnVal): TDefAsgnVal;
var
  I, Tgt, Idx: Integer; It: TCfgItem; Reads, CallDefs: TList<Integer>;
begin
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do begin Result.Must[I] := AIn.Must[I];
  Result.May[I] := AIn.May[I]; end;
  { synthetic entry defs (foreach iterator): assigned on entry to the body }
  ApplyEntryDefs(ABlock, FVars, Result.Must, Result.May, True);
  Reads := TList<Integer>.Create;
  CallDefs := TList<Integer>.Create;
  try
    for It in ABlock.Items do
    begin
      Reads.Clear;
      CallDefs.Clear;
      if It.Node.NodeType = 'assignment' then
      begin
        { reads on the rhs happen BEFORE the def of the lhs }
        CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), FSrc, FVars, Reads, CallDefs, FIsRecordMethodDef, FParamMode);
        ApplyArrayHandOver(It.Node, FSrc, FVars, Reads, CallDefs);
        { a var passed to a call (or @x) may be a var/out param the callee assigns
          (e.g. SetLength(Result,..)); treat as assigned to suppress the finding }
        for var Item in CallDefs do begin Result.Must[Item] := True;
        Result.May[Item] := True; end;
        { base index: a partial write (Result.f := / a[i] :=) still defines the base }
        Tgt := AssignmentDefIndex(It.Node, FSrc, FVars, FIsRecordMethodDef);
        if Tgt >= 0 then begin Result.Must[Tgt] := True;
        Result.May[Tgt] := True; end;
      end
      else
      begin
        CollectReadsAndCallDefs(It.Node, FSrc, FVars, Reads, CallDefs, FIsRecordMethodDef, FParamMode);
        ApplyWithRecordEntity(It, FSrc, FVars, Reads, CallDefs, FIsRecordMethodDef); { B-14: `with Rec do` }
        { a var passed to a call (or @x) may be a var/out param the callee assigns
          (e.g. SetLength(Result,..)); treat as assigned to suppress the finding }
        for var LItem in CallDefs do begin Result.Must[LItem] := True;
        Result.May[LItem] := True; end;
        { `exit(v)` assigns Result. IsValuedExit rather than a local test: this
          site used to ask for NodeType = 'exprCall', but a CFG block stores the
          STATEMENT node, so it never fired -- see the remarks on IsValuedExit. }
        if IsValuedExit(It.Node, FSrc) then
        begin
          Idx := FVars.IndexOf('result');
          if Idx >= 0 then begin Result.Must[Idx] := True;
          Result.May[Idx] := True; end;
        end;
      end;
    end;
  finally
    Reads.Free;
    CallDefs.Free;
  end;
end;

function TDefiniteAssignment.EmptyVal: TDefAsgnVal;
var I: Integer;
begin
  { NOT Bottom: Bottom's Must is all-TRUE (intersection identity). The gen-set
    seed has to be all-FALSE in BOTH fields or Gen would come back saturated. }
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do begin Result.Must[I] := False;
  Result.May[I] := False; end;
end;

function TDefiniteAssignment.GenOf(const ABlock: TCfgBlock): TDefAsgnVal;
begin
  if ABlock.Index >= Length(FGen) then
  begin
    SetLength(FGen, ABlock.Index + 1);
    SetLength(FGenValid, ABlock.Index + 1);
  end;
  if not FGenValid[ABlock.Index] then
  begin
    FGen[ABlock.Index] := TransferDirect(ABlock, EmptyVal);
    FGenValid[ABlock.Index] := True;
  end;
  Result := FGen[ABlock.Index];
end;

function TDefiniteAssignment.Transfer(const ABlock: TCfgBlock; const AIn: TDefAsgnVal): TDefAsgnVal;
var I: Integer; G, Direct: TDefAsgnVal;
begin
  G := GenOf(ABlock);
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do
  begin
    Result.Must[I] := AIn.Must[I] or G.Must[I];
    Result.May[I]  := AIn.May[I]  or G.May[I];
  end;
  { SELF-CHECK, off by default. The memo's soundness is a property of the code
    above TransferDirect, not of the data, so it cannot be established by any
    corpus A/B -- only by re-deriving the answer and comparing. Gated because it
    costs exactly what the memo saves. }
  if VerifyGenMode > 0 then
  begin
    { Fault injection perturbs the CHECKED value, not the gen-set: flipping a
      gen bit can be absorbed (if AIn already carries it the two sides still
      agree, so the control would pass vacuously on some blocks). Flipping the
      result is unconditionally observable whenever the routine has a variable
      at all. }
    if (VerifyGenMode = 2) and (FVars.Count > 0) then
      Result.May[0] := not Result.May[0];
    Direct := TransferDirect(ABlock, AIn);
    if not Equals(Direct, Result) then
      raise EDefAsgnGenMismatch.CreateFmt(
        'block %d: memoised gen-set disagrees with a direct transfer -- ' +
        'TDefiniteAssignment.Transfer is no longer gen-only, so the memo in ' +
        'GenOf is unsound. See the remarks above TransferDirect.', [ABlock.Index]);
  end;
end;

function TDefiniteAssignment.Equals(const A, B: TDefAsgnVal): Boolean;
var I: Integer;
begin
  Result := False;
  if (Length(A.Must) <> Length(B.Must)) or (Length(A.May) <> Length(B.May)) then Exit;
  for I := 0 to High(A.Must) do
    if (A.Must[I] <> B.Must[I]) or (A.May[I] <> B.May[I]) then Exit;
  Result := True;
end;

{ ----- TFreedState ----- }

constructor TFreedState.Create(AVars: TRoutineVarTable; const ASrc: TBytes; const AParamMode: TParamModeLookup);
begin inherited Create;
FVars := AVars;
FSrc := ASrc;
FParamMode := AParamMode; end;

function TFreedState.Direction: TFlowDir; begin Result := fdForward; end;

function TFreedState.Bottom: TFreedVal;
var I: Integer;
begin
  { Bottom for MUST (intersection) is "all dangling"; MAY (union) is "none". }
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do begin Result.Must[I] := True;
  Result.May[I] := False; end;
end;

function TFreedState.Boundary: TFreedVal;
var I: Integer;
begin
  { on entry no var is dangling (params/locals start un-freed). }
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do begin Result.Must[I] := False;
  Result.May[I] := False; end;
end;

function TFreedState.Join(const A, B: TFreedVal): TFreedVal;
var I: Integer;
begin
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do
  begin
    Result.Must[I] := A.Must[I] and B.Must[I]; { dangling on EVERY incoming path }
    Result.May[I]  := A.May[I] or B.May[I];    { dangling on SOME incoming path }
  end;
end;

function TFreedState.Transfer(const ABlock: TCfgBlock; const AIn: TFreedVal): TFreedVal;
var
  I, Tgt, FreedV: Integer; It: TCfgItem; Kind: TFreeKind;
begin
  SetLength(Result.Must, FVars.Count);
  SetLength(Result.May, FVars.Count);
  for I := 0 to FVars.Count - 1 do begin Result.Must[I] := AIn.Must[I];
  Result.May[I] := AIn.May[I]; end;
  { The foreach iterator is REBOUND at the top of the body, so it is not
    dangling here whatever the back-edge carried: `for L in List do L.Free`
    frees a different object each pass. False, where definite-assignment
    writes True -- same fact, opposite polarity. }
  ApplyEntryDefs(ABlock, FVars, Result.Must, Result.May, False);
  for It in ABlock.Items do
  begin
    if It.Opaque then Continue; { with-body: conservative, state unchanged }
    FreedV := DetectFreedVarKind(It.Node, FSrc, FVars, Kind);
    if FreedV >= 0 then
    begin
      case Kind of
        fkRawFree: begin Result.Must[FreedV] := True;
        Result.May[FreedV] := True;  end;  { now dangling }
        fkNiling:  begin Result.Must[FreedV] := False;
        Result.May[FreedV] := False; end;  { nil-ed / safe }
      end;
      Continue; { a free site is not also a whole-var assignment }
    end;
    ApplyCallArgRebinds(It.Node, FSrc, FVars, FParamMode, Result.Must, Result.May);
    if It.Node.NodeType = 'assignment' then
    begin
      Tgt := AssignmentTargetIndex(It.Node, FSrc, FVars); { whole-identifier lhs only }
      if Tgt >= 0 then begin Result.Must[Tgt] := False;
      Result.May[Tgt] := False; end; { re-pointed }
    end;
  end;
end;

function TFreedState.Equals(const A, B: TFreedVal): Boolean;
var I: Integer;
begin
  Result := False;
  if (Length(A.Must) <> Length(B.Must)) or (Length(A.May) <> Length(B.May)) then Exit;
  for I := 0 to High(A.Must) do
    if (A.Must[I] <> B.Must[I]) or (A.May[I] <> B.May[I]) then Exit;
  Result := True;
end;

{ ----- TLiveness ----- }

constructor TLiveness.Create(AVars: TRoutineVarTable; const ASrc: TBytes);
begin inherited Create;
FVars := AVars;
FSrc := ASrc; end;

function TLiveness.Direction: TFlowDir; begin Result := fdBackward; end;

function TLiveness.Bottom: TArray<Boolean>;
var I: Integer;
begin
  SetLength(Result, FVars.Count);
  for I := 0 to FVars.Count - 1 do Result[I] := False;
end;

function TLiveness.Boundary: TArray<Boolean>;
var I: Integer; V: TRoutineVar;
begin
  SetLength(Result, FVars.Count);
  for I := 0 to FVars.Count - 1 do
  begin
    V := FVars.Get(I);
    { the caller observes out/var params and the function Result after return }
    Result[I] := V.Kind in [vkParamOut, vkParamVar, vkResult];
  end;
end;

function TLiveness.Join(const A, B: TArray<Boolean>): TArray<Boolean>;
var I: Integer;
begin
  SetLength(Result, FVars.Count);
  for I := 0 to FVars.Count - 1 do Result[I] := A[I] or B[I];
end;

function TLiveness.Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
var I, J, Tgt: Integer; It: TCfgItem; Reads, CallDefs: TList<Integer>;
begin
  Result := Copy(AIn); { AIn is the block's live-OUT; we return live-IN }
  Reads := TList<Integer>.Create;
  CallDefs := TList<Integer>.Create;
  try
    for I := ABlock.Items.Count - 1 downto 0 do
    begin
      It := ABlock.Items[I];
      if It.Opaque then
      begin
        for J := 0 to FVars.Count - 1 do
          { 2.8 PREC28-B: a value parameter too: `Count := -1; with T.Create do FCount := Count` }
          if FVars.Get(J).Kind in [vkLocal, vkParamValue] then Result[J] := True;
        Continue;
      end;
      Reads.Clear;
      CallDefs.Clear;
      if It.Node.NodeType = 'assignment' then
      begin
        Tgt := AssignmentTargetIndex(It.Node, FSrc, FVars); { whole-var def kills }
        if Tgt >= 0 then Result[Tgt] := False;
        CollectReadsAndCallDefs(It.Node.ChildByField('rhs'), FSrc, FVars, Reads, CallDefs);
        for J := 0 to Reads.Count - 1 do Result[Reads[J]] := True;     { gen reads }
        for J := 0 to CallDefs.Count - 1 do Result[CallDefs[J]] := True; { rhs call args are uses }
        { a partial write (a[i] := / x.f :=) reads its base + index -> live }
        if Tgt < 0 then
        begin
          Reads.Clear;
          CallDefs.Clear;
          CollectReadsAndCallDefs(It.Node.ChildByField('lhs'), FSrc, FVars, Reads, CallDefs);
          for J := 0 to Reads.Count - 1 do Result[Reads[J]] := True;
          for J := 0 to CallDefs.Count - 1 do Result[CallDefs[J]] := True;
        end;
      end
      else
      begin
        CollectReadsAndCallDefs(It.Node, FSrc, FVars, Reads, CallDefs);
        { for liveness a call argument IS a use (callee may read it) }
        for var Item in Reads do Result[Item] := True;
        for var LItem in CallDefs do Result[LItem] := True;
      end;
    end;
  finally Reads.Free;
  CallDefs.Free; end;
end;

function TLiveness.Equals(const A, B: TArray<Boolean>): Boolean;
var I: Integer;
begin
  Result := False;
  if Length(A) <> Length(B) then Exit;
  for I := 0 to High(A) do if A[I] <> B[I] then Exit;
  Result := True;
end;

{ ----- escape / object-leak helpers + TEscape ----- }

{ B-08: `TArray<T>.Create(..)` (also `System.TArray<T>`) is the dynamic-array
  constructor intrinsic -- a reference-counted array, nothing to free. The
  receiver text is compared with whitespace removed so `TArray< string >` counts. }
function ReceiverIsDynArrayType(const ADot: TTSNode; const ASrc: TBytes): Boolean;
var R: string;
begin
  R := StringReplace(NodeText(ADot.ChildByField('lhs'), ASrc), ' ', '', [rfReplaceAll]);
  if R.StartsWith('system.') then R := Copy(R, Length('system.') + 1, MaxInt);
  Result := R.StartsWith('tarray<');
end;

function ExprIsConstructor(const N: TTSNode; const ASrc: TBytes): Boolean;
var Ent: TTSNode;
begin
  Result := False;
  if N.IsNull then Exit;
  if N.NodeType = 'exprDot' then
    Exit((NodeText(N.ChildByField('rhs'), ASrc) = 'create') and not ReceiverIsDynArrayType(N, ASrc));
  if N.NodeType = 'exprCall' then
  begin
    Ent := N.ChildByField('entity');
    if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
      Exit((NodeText(Ent.ChildByField('rhs'), ASrc) = 'create') and not ReceiverIsDynArrayType(Ent, ASrc));
  end;
end;

{ The freed operand resolved STRICTLY: the expression must BE the routine
  variable, not merely start with it. `X.Free` yields X; `X.Value.Free`,
  `X[I].Free` and `X.Fields.Free` yield -1, because what those free is a
  member or an element -- a different object on every iteration -- and
  attributing them to X made the double-free rule report the canonical
  `for Kv in Map do Kv.Value.Free` cleanup as a double free.

  Deliberately NOT used by DetectFreedVar (the ownership/escape lattice behind
  object-leak): there, crediting a member free to its base var only ever
  SUPPRESSES a leak report, so the loose reading is the conservative one.
  Here it fabricates findings, so the strict reading is correct. }
function FreedOperandVar(const N: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable): Integer;
begin
  Result := -1;
  if N.IsNull then Exit;
  if N.NodeType <> 'identifier' then Exit;
  Result := AVars.IndexOfAt(LowerCase(NodeStr(N, ASrc)), Integer(N.StartByte));
end;

function DetectFreedVar(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): Integer;
var Inner, Ent, ArgsN: TTSNode; M: string;
begin
  Result := -1;
  if ANode.IsNull then Exit;
  Inner := ANode;
  if (Inner.NodeType = 'statement') and (Inner.NamedChildCount > 0) then Inner := Inner.NamedChild(0);
  if Inner.NodeType = 'exprDot' then
  begin
    M := NodeText(Inner.ChildByField('rhs'), ASrc);
    if (M = 'free') or (M = 'disposeof') then
      Exit(LeftmostBaseVar(Inner.ChildByField('lhs'), ASrc, AVars));
  end;
  if Inner.NodeType = 'exprCall' then
  begin
    Ent := Inner.ChildByField('entity');
    if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
    begin
      M := NodeText(Ent.ChildByField('rhs'), ASrc);
      if (M = 'free') or (M = 'disposeof') then
        Exit(LeftmostBaseVar(Ent.ChildByField('lhs'), ASrc, AVars));
    end;
    if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and (NodeText(Ent, ASrc) = 'freeandnil') then
    begin
      ArgsN := Inner.ChildByField('args');
      if (not ArgsN.IsNull) and (ArgsN.NamedChildCount > 0) then
        Exit(LeftmostBaseVar(ArgsN.NamedChild(0), ASrc, AVars));
    end;
  end;
end;

function DetectFreedVarKind(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable;
  out AKind: TFreeKind): Integer;
var Inner, Ent, ArgsN: TTSNode; M: string;
begin
  Result := -1;
  AKind := fkRawFree;
  if ANode.IsNull then Exit;
  Inner := ANode;
  if (Inner.NodeType = 'statement') and (Inner.NamedChildCount > 0) then Inner := Inner.NamedChild(0);
  { v151 WID-FLOW: a direct `.Destroy` frees exactly like `.Free` (minus the
    nil test) and leaves the pointer dangling, so `X.Destroy; X.Free;` is a
    double free. Only this double-free detector learns it; DetectFreedVar
    (doc facts, escape lattice) is unchanged. }
  if Inner.NodeType = 'exprDot' then
  begin
    M := NodeText(Inner.ChildByField('rhs'), ASrc);
    if (M = 'free') or (M = 'disposeof') or (M = 'destroy') then
    begin
      AKind := fkRawFree; { raw .Free / .DisposeOf: object freed, pointer left dangling }
      Exit(FreedOperandVar(Inner.ChildByField('lhs'), ASrc, AVars));
    end;
  end;
  if Inner.NodeType = 'exprCall' then
  begin
    Ent := Inner.ChildByField('entity');
    if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
    begin
      M := NodeText(Ent.ChildByField('rhs'), ASrc);
      if (M = 'free') or (M = 'disposeof') or (M = 'destroy') then
      begin
        AKind := fkRawFree;
        Exit(FreedOperandVar(Ent.ChildByField('lhs'), ASrc, AVars));
      end;
    end;
    if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and (NodeText(Ent, ASrc) = 'freeandnil') then
    begin
      ArgsN := Inner.ChildByField('args');
      if (not ArgsN.IsNull) and (ArgsN.NamedChildCount > 0) then
      begin
        AKind := fkNiling; { FreeAndNil: object freed AND pointer nil-ed -> safe }
        Exit(FreedOperandVar(ArgsN.NamedChild(0), ASrc, AVars));
      end;
    end;
  end;
end;

function ArgValueNode(const AArg: TTSNode): TTSNode;
begin
  Result := if (not AArg.IsNull) and (AArg.NodeType = 'exprArgNamed') then AArg.ChildByField('value') else AArg;
end;

function CollectCallArgs(const ANode: TTSNode; const ASrc: TBytes;
  AVars: TRoutineVarTable): TArray<TCallArgRef>;
var Acc: TList<TCallArgRef>;
  procedure Walk(const N: TTSNode);
  var I, VI: Integer; Ent, Args, Arg: TTSNode; Nm: string; Rec: TCallArgRef; IsNamed: Boolean;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Ent := N.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'identifier') then  // dl:ok ifthen-to-if-expression@9686 -- fixer d8ebefa10 declines this site (a shape dcc rejects as an if-expression, e.g. TValue / array branches); hand rewrite deferred -- SLZ-S10 2026-11-22
        Nm := Trim(NodeStr(Ent, ASrc)) { original case: the store keys on it }
      else Nm := ''; { method call (exprDot entity) -> not resolvable by bare name }
      Args := N.ChildByField('args');
      if not Args.IsNull then
        for I := 0 to Args.NamedChildCount - 1 do
        begin
          Arg := Args.NamedChild(I);
          IsNamed := Arg.NodeType = 'exprArgNamed';
          Arg := ArgValueNode(Arg); { a named argument hands on its VALUE, never its label }
          if Arg.IsNull then Continue;
          VI := LeftmostBaseVar(Arg, ASrc, AVars);
          if VI >= 0 then
          begin
            Rec.CalleeName := if IsNamed then '' else Nm; { named: position unknown -> escape }
            Rec.ArgIdx := I;
            Rec.VarIdx := VI;
            Acc.Add(Rec);
          end;
          Walk(Arg); { nested calls inside the argument }
        end;
      Walk(Ent);   { the receiver may itself contain a call }
      Exit;
    end;
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;
begin
  Acc := TList<TCallArgRef>.Create;
  try
    Walk(ANode);
    Result := Acc.ToArray;
  finally Acc.Free; end;
end;

{ 2.8 PREC28-B: the variables ANode hands over without a call: `raise X` (the RTL frees the exception), `X as IFoo`
  (the reference count takes over) and `List := List + [X]`. Nested routines and closures are not entered. }
function HandedOverIn(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable): TArray<Integer>;
var Found: TArray<Integer>;

  procedure Take(const N: TTSNode);
  begin
    if N.IsNull or (N.NodeType <> 'identifier') then Exit;
    var Idx: Integer := AVars.IndexOfAt(NodeText(N, ASrc), Integer(N.StartByte));
    if Idx >= 0 then Found := Found + [Idx];
  end;

  procedure Walk(const N: TTSNode);
  var K, Target: string;
  begin
    if N.IsNull then Exit;
    K := N.NodeType;
    if (K = 'defProc') or (K = 'lambda') then Exit;
    if K = 'raise' then Take(FirstOperandChild(N))
    else if (K = 'exprBinary') and (N.ChildByField('operator').NodeType = 'kAs') then
    begin
      Target := Trim(NodeStr(N.ChildByField('rhs'), ASrc));
      if (Length(Target) > 1) and (Target[1] = 'I') and CharInSet(Target[2], ['A'..'Z']) then Take(N.ChildByField('lhs'));
    end;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
    begin
      if K = 'exprBrackets' then Take(N.NamedChild(I));
      Walk(N.NamedChild(I));
    end;
  end;

begin
  Found := nil;
  Walk(ANode);
  Result := Found;
end;

{ 2.8 PREC28-B: `X.Destroy`, `X.Release` (forms, COM objects) and `Thread.FreeOnTerminate := True` end the care for X as
  Free does. Known to the leak lattice only: the double-free rule has its own list, the doc facts keep theirs. 2.9 GUARDS28:
  a Release whose body AKeeps has read and that frees nothing (a lock, a counter of its own) ends nothing. }
function EndsItsOwnLife(const ANode: TTSNode; const ASrc: TBytes; AVars: TRoutineVarTable; const AKeeps: TMemberKeepsObject): Integer;
begin
  Result := -1;
  if ANode.IsNull then Exit;
  var Call: TTSNode := ANode;
  if (Call.NodeType = 'statement') and (Call.NamedChildCount > 0) then Call := Call.NamedChild(0);
  var OnThread: Boolean := (Call.NodeType = 'assignment') and (NodeText(Call.ChildByField('rhs'), ASrc) = 'true');
  if OnThread then Call := Call.ChildByField('lhs')
  else if Call.NodeType = 'exprCall' then Call := Call.ChildByField('entity');
  if Call.IsNull or (Call.NodeType <> 'exprDot') then Exit;
  var Member: string := NodeText(Call.ChildByField('rhs'), ASrc);
  if (if OnThread then Member = 'freeonterminate' else (Member = 'destroy') or (Member = 'release')) then
    Result := FreedOperandVar(Call.ChildByField('lhs'), ASrc, AVars);
  if (Result >= 0) and (Member = 'release') and Assigned(AKeeps) and AKeeps(Trim(AVars.Get(Result).TypeText), Member) then Result := -1;
end;

constructor TEscape.Create(AVars: TRoutineVarTable; const ASrc: TBytes; AOwns: TCallArgOwns; AKeeps: TMemberKeepsObject);
begin inherited Create;
FKeeps := AKeeps;
FVars := AVars;
FSrc := ASrc;
FOwns := AOwns; end;

function TEscape.Direction: TFlowDir; begin Result := fdForward; end;

function TEscape.Bottom: TArray<Boolean>;
var I: Integer;
begin SetLength(Result, FVars.Count);
for I := 0 to FVars.Count - 1 do Result[I] := False; end;

function TEscape.Boundary: TArray<Boolean>;
begin Result := Bottom; end;

function TEscape.Join(const A, B: TArray<Boolean>): TArray<Boolean>;
var I: Integer;
begin
  SetLength(Result, FVars.Count);
  for I := 0 to FVars.Count - 1 do Result[I] := A[I] or B[I]; { may-open: union }
end;

function TEscape.Transfer(const ABlock: TCfgBlock; const AIn: TArray<Boolean>): TArray<Boolean>;
var
  Tgt, FreedV, SrcIdx: Integer; It: TCfgItem; Rhs: TTSNode;
  CA: TCallArgRef; Owns: Boolean;
begin
  Result := Copy(AIn);
  begin
    for It in ABlock.Items do
    begin
      FreedV := DetectFreedVar(It.Node, FSrc, FVars);
      if FreedV >= 0 then Result[FreedV] := False;            { freed }
      var Gone: Integer := EndsItsOwnLife(It.Node, FSrc, FVars, FKeeps);
      if Gone >= 0 then Result[Gone] := False;
      { passed to a call -> escaped, UNLESS the oracle proves the callee non-owning }
      for CA in CollectCallArgs(It.Node, FSrc, FVars) do
      begin
        if CA.VarIdx = FreedV then Continue;
        Owns := True;
        if Assigned(FOwns) and (CA.CalleeName <> '') then Owns := FOwns(CA.CalleeName, CA.ArgIdx);
        if Owns then Result[CA.VarIdx] := False;
      end;
      for var Given: Integer in HandedOverIn(It.Node, FSrc, FVars) do Result[Given] := False;
      if It.Node.NodeType = 'assignment' then
      begin
        Rhs := It.Node.ChildByField('rhs');
        Tgt := AssignmentTargetIndex(It.Node, FSrc, FVars);
        if (Tgt >= 0) and (FVars.Get(Tgt).Kind = vkLocal) then
        begin
          if ExprIsConstructor(Rhs, FSrc) then
          begin
            { SELF-LINKING CONSTRUCTION IS NOT OWNERSHIP -- it is a node joining
              a structure. `Cur := TGroup.Create(kind, i, k, Cur)` passes the
              variable being assigned as an ARGUMENT to its own constructor: the
              new node takes the old one as its parent and links itself into the
              tree, so it is reachable from the root the routine returns and is
              freed with it. Reported as a leak, this is the exact shape
              INBOX-object-leak-is-systematically-false calls "a tree cursor
              whose nodes escape via the returned root".

              The arg-escape pass a few lines above ALREADY marked this variable
              transferred; the constructor branch then overwrote it with
              `created`, so the escape was computed and discarded in the same
              statement. Detect the self-reference and keep the escape.

              Narrow on purpose: it fires only when the assignment TARGET itself
              appears among the constructor's arguments. `A := T.Create(B)` is
              untouched -- that really is a fresh object A owns. }
            var SelfLinked: Boolean := False;
            for CA in CollectCallArgs(It.Node, FSrc, FVars) do
              if CA.VarIdx = Tgt then begin SelfLinked := True;
              Break; end;
            Result[Tgt] := not SelfLinked;  { False = linked into a structure, True = created }
          end
          else if (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') then
          begin
            SrcIdx := FVars.IndexOfAt(LowerCase(NodeStr(Rhs, FSrc)), Integer(Rhs.StartByte));
            if SrcIdx >= 0 then
            begin Result[Tgt] := Result[SrcIdx];
            Result[SrcIdx] := False; end { alias: ownership moves }
            else Result[Tgt] := False;
          end
          else Result[Tgt] := False;                                { reassigned to other }
        end
        else if (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') then
        begin
          { lhs is Result / a field / a partial write -> a bare local rhs escapes }
          SrcIdx := FVars.IndexOfAt(LowerCase(NodeStr(Rhs, FSrc)), Integer(Rhs.StartByte));
          if SrcIdx >= 0 then Result[SrcIdx] := False;
        end;
      end;
    end;
  end;
end;

function TEscape.Equals(const A, B: TArray<Boolean>): Boolean;
var I: Integer;
begin
  Result := False;
  if Length(A) <> Length(B) then Exit;
  for I := 0 to High(A) do if A[I] <> B[I] then Exit;
  Result := True;
end;

end.
