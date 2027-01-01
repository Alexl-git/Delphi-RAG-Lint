unit DRagLint.Analysis.Cfg;

{ Per-routine control-flow graph for drag-lint's flow-sensitive analyses (M2).
  Analysis-agnostic: builds basic blocks + edges from a tree-sitter `defProc`
  node. Compound statements (if/while/for/case/try/repeat/with) are decomposed
  into edges; basic blocks hold only SIMPLE items (assignments, call/expression
  statements, and the condition expressions of branches/loops) so the data-flow
  transfer functions interpret one node at a time. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  TreeSitter;

type
  /// <summary>One element of a basic block: a simple-statement or condition AST
  /// node, plus an opacity flag.</summary>
  /// <remarks>
  /// Opaque items live inside a `with` statement; their identifier
  /// reads are not trusted (a `with` aliases fields), so definite-assignment
  /// ignores their uses and liveness treats them as using everything.
  /// WithEntity marks the entity expression of a `with` statement itself (the
  /// `F` in `with F do`); it is set ONLY by the `with` branch of the builder, so
  /// definite-assignment can treat a bare RECORD entity as a definition rather
  /// than a read (B-14) -- see ApplyWithRecordEntity.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Cfg.pas), declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Cfg.TCfgBlock.AddItem (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TCfgBlock.Create (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Flow.Lattices.ApplyWithRecordEntity (DRagLint.Analysis.Flow.Lattices.pas) (+38 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Cfg, DRagLint.Analysis.Flow.Lattices, DRagLint.Analysis.Liveness, DRagLint.Analysis.OutParams, DRagLint.Diagnostics.FlowChecks, DRagLint.Diagnostics.LeakProof, DRagLint.Diagnostics.UnassignedProof, DRagLint.Doc.SymbolFacts, DRagLint.Index.DataFlowFacts, DRagLint.V154.FLOW.Support (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCfgItem = record
    Node      : TTSNode;
    Opaque    : Boolean;
    WithEntity: Boolean;
  end;

  /// <summary>A `for`-loop control variable plus the index of the block control
  /// reaches after the loop, for the loop-var-after-loop check.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TBuilderState.EmitStmt (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TCfg.Create (DRagLint.Analysis.Cfg.pas), DRagLint.V210.NumFacts.FlowRoutine (DRagLint.V210.NumFacts.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.Cfg, DRagLint.V210.NumFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCfgForVar = record
    VarName  : string;
    FollowIdx: Integer;
    Loop     : TTSNode;
  end;

  /// <summary>A maximal run of simple items with a single entry and single
  /// exit, plus its CFG successor/predecessor block indices.</summary>
  /// <remarks>
  /// Block 0 is the synthetic Entry, block 1 the synthetic Exit; both
  /// have empty `Items`. `EntryDefs` names vars defined unconditionally on
  /// entry to this block (used for the `foreach` iterator).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Cfg.pas) ?, declaration (DRagLint.Analysis.DataFlow.pas) ?, DRagLint.Analysis.Cfg.TCfg.Create (DRagLint.Analysis.Cfg.pas) ?, DRagLint.Analysis.Cfg.TCfg.NewBlock (DRagLint.Analysis.Cfg.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Step (DRagLint.V154.FLOW.Support.pas) (+40 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Cfg, DRagLint.Analysis.DataFlow, DRagLint.Analysis.Flow.Lattices, DRagLint.Analysis.Liveness, DRagLint.Analysis.OutParams, DRagLint.Diagnostics.FlowChecks, DRagLint.Diagnostics.LeakProof, DRagLint.Diagnostics.UnassignedProof, DRagLint.Index.DataFlowFacts, DRagLint.Refactor.ExtractMethod (+7 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCfgBlock = class
  public
    Index    : Integer;  // dl:ok public-field@689d -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    Items    : TList<TCfgItem>;  // dl:ok public-field@5df0 -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    EntryDefs: TArray<string>;  // dl:ok public-field@c1cf -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    Succ     : TList<Integer>;  // dl:ok public-field@091a -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    Pred     : TList<Integer>;  // dl:ok public-field@4792 -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    /// <summary>True when this block ends in a statement that never returns
    /// to the caller normally -- <c>raise</c> (including a bare re-raise),
    /// the RTL <c>Halt</c>, the RTL <c>Abort</c>, or (1.56, only when the caller
    /// of TCfgBuilder.Build passes a TCfgNoReturnCall oracle) a call to a routine
    /// the index stores as <c>noreturn</c>.</summary>
    /// <remarks>Such a block still carries its edge to the synthetic Exit
    /// block (the leak and liveness analyses rely on it), so an analysis
    /// asking "what does the CALLER see on return" -- function-result-not-set,
    /// out-param-not-set -- must leave these predecessors out of its meet at
    /// Exit. Plain <c>Exit</c> is NOT a no-return: it returns.
    /// <para>NOT set for a <c>raise</c> or <c>Abort</c> inside the body of a
    /// try..except whose handler is EMPTY: that handler swallows the exception
    /// and control returns to the caller, and the empty handler emits no block
    /// that could carry the state there. Not set for a bare <c>Abort</c> /
    /// <c>Halt</c> the unit could have redeclared (a method of the enclosing
    /// class or a visible ancestor, a unit-level or local routine of that name,
    /// an ancestor outside the unit, or inside a <c>with</c>) -- then it is an
    /// ordinary call that falls through. <c>System.SysUtils.Abort</c>,
    /// <c>SysUtils.Abort</c> and <c>System.Halt</c> are always the RTL.</para></remarks>
    NoReturn : Boolean;  // dl:ok public-field@f60f -- TCfgBlock is a plain CFG node whose public fields ARE its data surface, same shape as Index/Items/Succ/Pred above
    /// <summary>True when this block ends in the RTL <c>Halt</c>: the process
    /// ends here. Always implies <see cref="NoReturn"/>.</summary>
    /// <remarks>object-leak leaves these predecessors out of its meet at Exit
    /// -- an object still open when the process ends is not a leak a Free could
    /// fix. A <c>raise</c> block is NOT one: an exception unwinds into the
    /// caller, and the object is lost.</remarks>
    EndsProcess: Boolean;  // dl:ok public-field@53da -- same data-surface shape as NoReturn above
    /// <summary><!-- drag-lint:auto sum -->TCfgBlock</summary>
    /// <param name="AIndex"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Cfg.TCfg.NewBlock (DRagLint.Analysis.Cfg.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Step (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: Index, Items, Succ, Pred</para>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.AddItem"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.AddSucc"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AIndex: Integer);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: Items, Succ, Pred</para>
    /// <para>Pure</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.AddItem"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.AddSucc"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Append an item (an assignment / call / condition node).</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AOpaque"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AWithEntity">True only for the entity expression of a
    /// <c>with</c> statement (see TCfgItem.WithEntity).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Cfg.TBuilderState.EmitStmt (DRagLint.Analysis.Cfg.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add</para>
    /// <para>Reads: Items</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.AddSucc"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.Create"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddItem(const ANode: TTSNode; AOpaque: Boolean; AWithEntity: Boolean = False);
    /// <summary>Record an edge from this block to block AToIdx (no duplicates).</summary>
    /// <param name="AToIdx"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Cfg.TBuilderState.DivertVia (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TBuilderState.EmitStmt (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TCfgBuilder.Build (DRagLint.Analysis.Cfg.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.IndexOf</para>
    /// <para>Reads: Succ</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.IndexOf"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.AddItem"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.Create"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddSucc(AToIdx: Integer);
  end;

  /// <summary>The control-flow graph of one routine body.</summary>
  /// <remarks>
  /// Caller owns the instance and must Free it. When `Skipped` is True
  /// the routine contains `goto`/labels/`asm` and analyses must bail (return no
  /// findings) -- the graph would otherwise need unsound edges.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Cfg.pas) ?, declaration (DRagLint.Analysis.DataFlow.pas) ?, DRagLint.Analysis.Cfg.TBuilderState.Create (DRagLint.Analysis.Cfg.pas) ?, DRagLint.Analysis.Cfg.TCfgBuilder.Build (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.DataFlow.DataFlowSweepOrder (DRagLint.Analysis.DataFlow.pas) ? (+52 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Cfg, DRagLint.Analysis.DataFlow, DRagLint.Analysis.Liveness, DRagLint.Analysis.OutParams, DRagLint.Charts.Q.ControlFlow, DRagLint.Diagnostics.FlowChecks, DRagLint.Diagnostics.LeakProof, DRagLint.Diagnostics.UnassignedProof, DRagLint.Doc.SymbolFacts, DRagLint.Index.DataFlowFacts (+9 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCfg = class
  public
    Blocks     : TObjectList<TCfgBlock>;  // dl:ok public-field@a64f -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    EntryIdx   : Integer;  // dl:ok public-field@859a -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    ExitIdx    : Integer;  // dl:ok public-field@b73d -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    RoutineNode: TTSNode;  // dl:ok public-field@0684 -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    Src        : TBytes;  // dl:ok public-field@6180 -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    Skipped    : Boolean;  // dl:ok public-field@01c1 -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    ForVars    : TList<TCfgForVar>;  // dl:ok public-field@824f -- record-like CFG node class read by the dataflow stages; properties would add no invariant -- SLZ-S10 2026-11-22
    /// <summary>Opt-in (default False = the historic shape): when True, while-True and until-False loops
    /// get no test-exit edge, so only a Break reaches the follow block. Set by lint callers via
    /// TCfgBuilder.Build(..., True): the flow lint and, since 1.42, the index-time dataflow facts (CFG-CONSTLOOP).</summary>
    /// <summary>Opt-in (default False = the historic shape): when True a case WITHOUT an else arm is assumed
    /// exhaustive, so the selector-matches-nothing edge to the join is not emitted. Rule parameter
    /// case-else-assumed-exhaustive; set once by TCfgBuilder.Build.</summary>
    CaseElseExhaustive: Boolean;  // dl:ok public-field@547f -- same record-style public state as PruneConstLoops; set once by TCfgBuilder.Build
    /// <summary>True: of `with A, B do` only the first target is an item, the graph of 2.11. Set once by TCfgBuilder.Build.</summary>
    FirstWithTargetOnly: Boolean;  // dl:ok public-field@30f8 -- same record-style public state as PruneConstLoops; set once by TCfgBuilder.Build
    PruneConstLoops: Boolean;  // dl:ok public-field@22e9 -- same record-style public state as Src/Skipped/ForVars; set once by TCfgBuilder.Build
    /// <summary><!-- drag-lint:auto sum -->TCfg</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Cfg.TCfgBuilder.Build (DRagLint.Analysis.Cfg.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: Blocks, ForVars</para>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.BlockCount"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: ForVars, Blocks</para>
    /// <para>Pure</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.BlockCount"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.Create"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.NewBlock"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Create a fresh empty block, append it, and return it.</summary>
    /// <returns><!-- drag-lint:auto -->TCfgBlock -- Observed:
    /// TCfgBlock.Create(Blocks.Count).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Cfg.TBuilderState.DivertVia (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TBuilderState.EmitStmt (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TCfgBuilder.Build (DRagLint.Analysis.Cfg.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.TCfgBlock.Create, System.Generics.Collections.TList.Add</para>
    /// <para>Reads: Blocks</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBlock.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.BlockCount"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NewBlock: TCfgBlock;
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: Blocks.Count.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.DataFlow.DataFlowSweepOrder (DRagLint.Analysis.DataFlow.pas), DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Analysis.Liveness.LiveAtBoundary (DRagLint.Analysis.Liveness.pas), DRagLint.Charts.Q.ControlFlow.DrawOrder (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas) (+17 more)</para>
    /// <para>Reads: Blocks</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.Create"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.Destroy"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.NewBlock"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BlockCount: Integer;
    /// <summary>Fill every block's `Pred` list from the `Succ` lists. Call once
    /// after construction; required by backward analyses (liveness).</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Cfg.TCfgBuilder.Build (DRagLint.Analysis.Cfg.pas), DRagLint.Refactor.ExtractMethod.ResolveExtractSelection (DRagLint.Refactor.ExtractMethod.pas), DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build (DRagLint.Refactor.ExtractMethod.pas), DRagLint.V154.FLOW.Support.TFlowRun.CutRaising (DRagLint.V154.FLOW.Support.pas), DRagLint.V171.RuleRes.TResRoutine.Graph (DRagLint.V171.RuleRes.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.GetItem</para>
    /// <para>Reads: Blocks</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Clear"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.BlockCount"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ComputePreds;
  end;

  /// <summary>Oracle of <see cref="TCfgBuilder.Build"/>: True when the call statement AStatement
  /// never returns to its caller (its callee is a <c>noreturn</c> routine).</summary>
  /// <param name="AStatement"><!-- drag-lint:auto type -->const TTSNode</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// AStatement is the node the builder stores as the block item: a <c>statement</c>,
  /// <c>exprCall</c>, <c>exprDot</c> or <c>identifier</c> node in statement position. Must answer
  /// False when it does not know the callee: a wrong True cuts a real path out of the graph.
  /// Called on the building thread only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.Cfg.pas), declaration (DRagLint.V156.FACTA.Support.pas), DRagLint.Analysis.Cfg.TCfgBuilder.Build (DRagLint.Analysis.Cfg.pas), DRagLint.V156.FACTA.Support.TNoReturnFacts.Oracle (DRagLint.V156.FACTA.Support.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCfgNoReturnCall = reference to function(const AStatement: TTSNode): Boolean;

  /// <summary>Builds a <see cref="TCfg"/> from a `defProc` node.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.Diagnostics.FlowChecks.CalleeAlwaysDisposes (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Doc.SymbolFacts.AnalyzeMustWrites (DRagLint.Doc.SymbolFacts.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.Analysis.OutParams, DRagLint.Charts.Q.ControlFlow, DRagLint.Diagnostics.FlowChecks, DRagLint.Doc.SymbolFacts, DRagLint.Index.DataFlowFacts, DRagLint.Query.HappensBefore.Intra, DRagLint.Refactor.ExtractMethod, DRagLint.V154.FLOW.Support, DRagLint.V156.FACTA.Support, DRagLint.V165.DivZeroFlow, DRagLint.V166.VariantPunning, DRagLint.V171.RuleRes, DRagLint.V210.NumFacts, DRagLint.V300.RecordResult</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCfgBuilder = class
  public
    /// <summary>Build the CFG of the routine AProc (a `defProc`). Returns a CFG
    /// whose Skipped is True for goto/asm routines.</summary>
    /// <param name="AProc">The `defProc` AST node, or (1.52 EXTGAPS) a program's main `block`
    /// node, which is then its own body. Any other node yields an empty CFG.</param>
    /// <param name="ASrc">The unit's source bytes (for identifier text).</param>
    /// <param name="APruneConstLoops">True: while-True / until-False loops get no test-exit edge
    /// (see TCfg.PruneConstLoops). False (default) keeps the historic shape (refactorings).</param>
    /// <param name="ACaseElseExhaustive">True: a case without else gets no selector-matches-nothing edge (see TCfg.CaseElseExhaustive). Default False.</param>
    /// <param name="ANoReturnCall">Optional oracle for calls that never return (the stored
    /// noreturn fact of the index, see DRagLint.V156.FACTA.Support.TNoReturnFacts); nil = none.</param>
    /// <param name="AFirstWithTargetOnly">True: of <c>with A, B do</c> only the first target is in the graph. The two callers that write index rows
    /// pass True, so their rows stay those of 2.11 until the extractor version is raised. Default False: every target.</param>
    /// <returns><!-- drag-lint:auto -->TCfg -- Observed: TCfg.Create.</returns>
    /// <remarks>
    /// <para>1.56 FA-1 (G-13): with ANoReturnCall given, a call statement the oracle answers
    /// True for ends its block like a <c>raise</c>: an edge to Exit marked
    /// <see cref="TCfgBlock.NoReturn"/> (not marked inside a try whose except handler is empty),
    /// and the statements after it in the same list get no block. The oracle is asked once per
    /// REACHABLE call statement, in source order, never for exit / break / continue, raise, or
    /// the RTL Halt / Abort the builder already knows. Without an oracle the graph is the
    /// historic one, bit for bit -- the index-time callers must stay on that.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.Diagnostics.FlowChecks.CalleeAlwaysDisposes (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Doc.SymbolFacts.AnalyzeMustWrites (DRagLint.Doc.SymbolFacts.pas) (+12 more)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.RoutineHasGotoOrAsm, DRagLint.Analysis.Cfg.TBuilderState.Create, DRagLint.Analysis.Cfg.TBuilderState.EmitStmt, DRagLint.Analysis.Cfg.TCfg.ComputePreds, DRagLint.Analysis.Cfg.TCfg.Create, DRagLint.Analysis.Cfg.TCfg.NewBlock, DRagLint.Analysis.Cfg.TCfgBlock.AddSucc, System.Generics.Collections.TList.GetItem, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.RoutineHasGotoOrAsm"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TBuilderState.Create"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TBuilderState.EmitStmt"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Build(const AProc: TTSNode; const ASrc: TBytes; APruneConstLoops: Boolean = False;
      const ANoReturnCall: TCfgNoReturnCall = nil; ACaseElseExhaustive: Boolean = False; AFirstWithTargetOnly: Boolean = False): TCfg;
  end;

/// <summary>Does the grammar give an if the else part of the case around it?</summary>
/// <param name="AIfElse">An ifElse node; any other node answers False.</param>
/// <returns>True when a `;` ends the then part: `case N of 1: if A then if B then X; else Y; end`. Delphi closes both ifs at that
/// `;`, so the else is the one of the case, and nothing may be read from, or written to, it as a branch of the if.</returns>
/// <remarks>The else of an except part behind a handler (`on E: EOne do if A then if B then X; else Y; end`) is such an else too.</remarks>
function IsElseOfCase(const AIfElse: TTSNode): Boolean;

/// <summary>The else branch of an if, as Delphi reads the code.</summary>
/// <param name="AIf">An if or ifElse node.</param>
/// <returns>The statement behind the else; a null node when the if has none or when the else is the one of the case (IsElseOfCase).</returns>
function OwnElse(const AIf: TTSNode): TTSNode;

/// <summary>Finds the if that holds the else part of the case, or of the except part, in an arm of it.</summary>
/// <param name="ABody">The statement of the arm or handler.</param>
/// <returns>The ifElse node for which IsElseOfCase holds; a null node when the arm holds only its own code. ChildByField('else') of it is
/// the first statement of the else part, null for an empty one.</returns>
function IfWithElseOfCase(const ABody: TTSNode): TTSNode;

/// <summary>Has a case an else part, its own or one that the grammar gave to an if in its last arm?</summary>
/// <param name="ACase">A case node.</param>
/// <returns>True when the code says what happens to a value without an arm, also when the else part is empty.</returns>
function CaseHasElse(const ACase: TTSNode): Boolean;

/// <summary>Collect every `defProc` node anywhere under ARoot.</summary>
/// <param name="ARoot"><!-- drag-lint:auto type -->const TTSNode</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;TTSNode&gt; -- Observed: Acc.ToArray.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.ControlFlow.FindRoutineNode (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.Diagnostics.FlowChecks.NamedProcsOf (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Doc.SymbolFacts.TSymbolFactsScope.Procs (DRagLint.Doc.SymbolFacts.pas), DRagLint.Query.HappensBefore.Intra.FindDefProc (DRagLint.Query.HappensBefore.Intra.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Analysis.Cfg.CfgFindProcs.Walk, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Cfg.CfgFindProcs.Walk"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CfgFindProcs(const ARoot: TTSNode): TArray<TTSNode>;

/// <summary>True when ANode is a VALUED exit -- `exit(v)` -- which assigns
/// Result. A bare `exit;` is False: it leaves Result as it stands.</summary>
/// <param name="ANode">Either the `exprCall` itself or the `statement` node
/// wrapping it. Both shapes are accepted deliberately -- see the remarks.</param>
/// <param name="ASrc">The unit's source bytes.</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; (not A.IsNull) and
/// (A.NamedChildCount &gt; 0).</returns>
/// <remarks>
/// THE SINGLE SOURCE for this question, because asking it in one place
/// and answering it in another is exactly how it broke. TDefiniteAssignment
/// carried its own copy that tested `NodeType = 'exprCall'`, but a CFG block
/// stores the STATEMENT node, so the copy never fired once and every `exit(v)`
/// looked like it left Result unset. It was invisible only because `exit` did
/// not divert either, so no path ever reached the routine exit through one.
/// Fixing the divert made it visible immediately, on three real routines.
/// <para>The name test is case-INSENSITIVE: Delphi identifiers are, and `Exit`
/// is written both ways in the same file.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.TransferDirect (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.FlowChecks.UnsetOnlyWhenFalse.AfterItem (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Doc.SymbolFacts.TMustWriteSolver.TargetOf (DRagLint.Doc.SymbolFacts.pas), DRagLint.V300.RecordResult.TFieldsSet.Transfer (DRagLint.V300.RecordResult.pas)</para>
/// <para>Calls: DRagLint.Analysis.Cfg.LowerText, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Cfg.LowerText"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsValuedExit(const ANode: TTSNode; const ASrc: TBytes): Boolean;

/// <summary>The leading identifier of a <c>statement</c> node, lowercased, or
/// '' when the statement does not begin with one.</summary>
/// <param name="ANode">The statement node to inspect.</param>
/// <param name="ASrc">Source bytes backing the node.</param>
/// <returns>'exit', 'break', 'continue', 'halt', any other leading identifier,
/// or '' when the statement does not start with a plain identifier.</returns>
/// <remarks>
/// <para>EXPORTED so that the ONE definition serves every caller. Its
/// implementation comment records why the obvious version is wrong (a statement
/// node includes its terminating semicolon, so comparing whole text against
/// 'exit' is always false, and 'exit(0)' never resembles 'exit' at all); a
/// second hand-rolled copy elsewhere would re-derive exactly that bug, which is
/// what IsValuedExit above already had to be fixed for.</para>
/// <para>Callers outside the CFG use it to ask whether a block of statements
/// FALLS THROUGH -- see OverwrittenInsideFollowingTry in
/// DRagLint.Diagnostics.FlowChecks, where an except handler ending in
/// <c>Continue</c> means the code after the try is unreachable on the exception
/// path.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.Cfg.TBuilderState.EmitStmt (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.StructWalk.TStructWalk.ExecKind (DRagLint.Analysis.StructWalk.pas), DRagLint.Analysis.StructWalk.TStructWalk.HasJump (DRagLint.Analysis.StructWalk.pas), DRagLint.Diagnostics.FlowChecks.OverwrittenInsideFollowingTry.HasTopLevelTransfer (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.KeepsCompilerQuiet (DRagLint.V156.FACTA.Support.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Analysis.Cfg.LowerText, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Returns: ''; LowerText(C, ASrc)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Analysis.Cfg.LowerText"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StatementKeyword(const ANode: TTSNode; const ASrc: TBytes): string;

implementation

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

{ The index of the last child that is code in front of the child ABefore; -1 when there is none. }
function LastCodeChild(const ANode: TTSNode; ABefore: Integer): Integer;
begin
  Result:= ABefore - 1;
  while (Result >= 0) and (ANode.Child(Result).NodeType = 'comment') do Dec(Result);
end;

function IsElseOfCase(const AIfElse: TTSNode): Boolean;
begin
  Result:= False;
  if AIfElse.IsNull or (AIfElse.NodeType <> 'ifElse') then Exit;
  var At: Integer:= 0;
  while (At < Integer(AIfElse.ChildCount)) and (AIfElse.Child(At).NodeType <> 'kElse') do Inc(At);
  { down to the last token of the then part }
  var Tail: TTSNode:= AIfElse;
  At:= LastCodeChild(Tail, At);
  while At >= 0 do
  begin
    Tail:= Tail.Child(At);
    At:= LastCodeChild(Tail, Integer(Tail.ChildCount));
  end;
  Result:= Tail.NodeType = ';';
end;

function OwnElse(const AIf: TTSNode): TTSNode;
begin
  Result:= if AIf.IsNull or IsElseOfCase(AIf) then Default(TTSNode) else AIf.ChildByField('else');
end;

function IfWithElseOfCase(const ABody: TTSNode): TTSNode;
begin
  Result:= ABody;
  while not (Result.IsNull or IsElseOfCase(Result)) do
  begin
    { the if stands at the end of the arm: an `end`, `until` or `;` there closes everything before it }
    var Last: Integer:= Integer(Result.NamedChildCount) - 1;
    while (Last >= 0) and (Result.NamedChild(Last).NodeType = 'comment') do Dec(Last);
    Result:= if Last < 0 then Default(TTSNode) else Result.NamedChild(Last);
  end;
end;

function CaseHasElse(const ACase: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to ACase.ChildCount - 1 do
    Result:= Result or (ACase.Child(I).NodeType = 'kElse')
      or ((ACase.Child(I).NodeType = 'caseCase') and not IfWithElseOfCase(ACase.Child(I).ChildByField('body')).IsNull);
end;

function LowerText(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result := LowerCase(Trim(NodeStr(N, ASrc)));
end;
{ True when N's text, ignoring parentheses and case, is exactly the literal ALit
  ('true' / 'false'). Used to see that `while True` / `until False` cannot exit by
  their own test. }
function IsBoolLiteral(const N: TTSNode; const ASrc: TBytes; const ALit: string): Boolean;
begin
  Result := (not N.IsNull) and
    SameText(StringReplace(StringReplace(Trim(LowerText(N, ASrc)), '(', '', [rfReplaceAll]), ')', '', [rfReplaceAll]), ALit);
end;

{ The leading identifier of a `statement` node, lowercased -- '' when it does not
  begin with one.

  B9. EmitStmt used to ask "is this a divert?" by comparing the statement's WHOLE
  TEXT against 'exit'. A statement node INCLUDES its terminating semicolon, so
  that comparison read 'exit;' = 'exit' and was always false: no bare `exit;`,
  `exit(v);`, `break;` or `continue;` had ever left the flow. Each fell through
  to whatever followed it.

  It stayed invisible because a guard clause's join block normally holds the very
  assignment the fall-through would have skipped, so the wrong edge changed no
  answer. It became visible where the assignment sits BEYOND the join -- DataCopy
  CopyFileVerified, where an `except` handler ending in `exit` let the "exception
  fired before SrcSize was set" state reach the code after the try and produced
  used-before-assignment on a variable that is plainly set.

  Reading the leading child rather than stripping the semicolon is what also
  fixes `exit(0);`, whose text never resembled 'exit' at all. An entity that is
  not a plain identifier -- `obj.Exit;` -- yields '' and correctly does not
  divert. }
function StatementKeyword(const ANode: TTSNode; const ASrc: TBytes): string;
var
  C: TTSNode;
begin
  Result := '';
  if ANode.NamedChildCount = 0 then Exit;
  C := ANode.NamedChild(0);
  if C.NodeType      = 'identifier' then Result := LowerText(C, ASrc)
  else if C.NodeType = 'exprCall' then
  begin
    C := C.ChildByField('entity');
    if (not C.IsNull) and (C.NodeType = 'identifier') then Result := LowerText(C, ASrc);
  end;
end;

function IsValuedExit(const ANode: TTSNode; const ASrc: TBytes): Boolean;
var
  C, E, A: TTSNode;
begin
  Result := False;
  if ANode.IsNull then Exit;
  C := ANode;
  { accept the statement wrapper as well as the bare call -- a CFG block stores
    the statement, every other caller has the call }
  if C.NodeType = 'statement' then
  begin
    if C.NamedChildCount = 0 then Exit;
    C := C.NamedChild(0);
  end;
  if C.NodeType <> 'exprCall' then Exit;
  E := C.ChildByField('entity');
  if E.IsNull or (E.NodeType <> 'identifier') or (LowerText(E, ASrc) <> 'exit') then Exit;
  A := C.ChildByField('args');
  Result := (not A.IsNull) and (A.NamedChildCount > 0);
end;

{ True when a `for` loop provably runs its body AT LEAST ONCE -- both bounds are
  integer literals and the direction agrees with them.

  Why it matters: the CFG gives every for-loop a header->follow edge, so control
  may skip the body entirely, and nothing the body MUST-assigns survives to the
  code after the loop. For the overwhelmingly common
  `for I := 0 to 2 do Arr[I] := ...` that is simply false -- the loop always runs
  -- and every use of Arr afterwards was reported as possibly-used-before-
  assigned (29 such findings on one real project).

  Deliberately literal-only and direction-explicit: if the bounds are not
  literals (`0 to List.Count - 1`) the loop genuinely CAN run zero times and the
  warning is legitimate, and if the direction cannot be read from the source the
  optimisation is skipped rather than guessed. Both fallbacks keep today's
  behaviour, so this can only remove false positives, never create them.

  The direction is read from the loop HEADER text only -- ANode.StartByte up to
  the body -- so a nested `downto` inside the body cannot be mistaken for this
  loop's own. }
{ `Fn(Arg)` with exactly one bare-identifier argument -> Arg, lowercased.
  Anything else (a different callee, no args, two args, an expression argument)
  returns ''. Shape, from the real tree:
    (exprCall entity: (identifier "Low") args: (exprArgs (identifier "TGrade"))) }
function SingleIdentArgOf(const ANode: TTSNode; const AFnName: string; const ASrc: TBytes): string;  // dl:ok too-many-exit-points@c2bf -- measured 7 Exits (max 5); guard clauses, each refusal exits with its own result -- SLZ-S10 2026-11-22
var
  Ent, Args: TTSNode;
begin
  Result := '';
  if ANode.IsNull then Exit;
  if not SameText(ANode.NodeType, 'exprCall') then Exit;
  Ent := ANode.ChildByField('entity');
  if Ent.IsNull or (not SameText(Ent.NodeType, 'identifier')) then Exit;
  if LowerText(Ent, ASrc) <> LowerCase(AFnName) then Exit;
  Args := ANode.ChildByField('args');
  if Args.IsNull or (not SameText(Args.NodeType, 'exprArgs')) then Exit;
  if Args.NamedChildCount <> 1 then Exit;
  if not SameText(Args.NamedChild(0).NodeType, 'identifier') then Exit;
  Result := LowerText(Args.NamedChild(0), ASrc);
end;

{ The declared type name of a local var or parameter of ARoutine, lowercased,
  or '' when it cannot be determined.

  Deliberately does NOT descend into a nested routine: a nested procedure may
  declare its own variable of the same name with a different type, and answering
  from that one would be worse than answering nothing -- '' simply means "do not
  widen", which is the safe direction here.

  A multi-name declaration (`G, H: TGrade`) exposes only its first `name` field,
  so asking about H returns '' and no widening happens. Also the safe direction. }
function DeclaredTypeOfVar(const ARoutine: TTSNode; const AVarNameLower: string; const ASrc: TBytes): string;

  function TyperefNameOf(const ATypeField: TTSNode): string;
  var
    Tr: TTSNode;
  begin
    Result := '';
    if ATypeField.IsNull or (ATypeField.NamedChildCount = 0) then Exit;
    Tr := ATypeField.NamedChild(0);
    if not SameText(Tr.NodeType, 'typeref') then Exit;
    if Tr.NamedChildCount = 0 then Exit;
    if not SameText(Tr.NamedChild(0).NodeType, 'identifier') then Exit;
    Result := LowerText(Tr.NamedChild(0), ASrc);
  end;

  function Visit(const N: TTSNode): string;
  var
    I: Integer;
  begin
    Result := '';
    if N.IsNull then Exit;
    if SameText(N.NodeType, 'defProc') and (not (N = ARoutine)) then Exit;  // dl:ok nonminimal-bool@b962 -- TTSNode defines = but no <>; the rewritten form fails dcc E2015 -- fixer d8ebefa10 declines -- SLZ-S10 2026-11-22
    if (SameText(N.NodeType, 'declVar') or SameText(N.NodeType, 'declArg')) and (LowerText(N.ChildByField('name'), ASrc) = AVarNameLower) then Exit(TyperefNameOf(N.ChildByField('type')));
    for I := 0 to N.NamedChildCount - 1 do
    begin
      Result := Visit(N.NamedChild(I));
      if Result <> '' then Exit;
    end;
  end;

begin
  Result := Visit(ARoutine);
end;

function ForLoopAlwaysExecutes(const ANode, AStartN, ABodyN, ARoutineN: TTSNode; const ASrc: TBytes): Boolean;
var
  LowTxt, HighTxt: string;
  LowVal, HighVal, I: Integer;
  LowN, BoundN: TTSNode;
  IsDownto: Boolean;
  ArgA, ArgB, CtrlVar, DeclTy: string;
begin
  Result := False;
  if AStartN.IsNull or ABodyN.IsNull then Exit;

  { low bound = the start assignment's rhs }
  LowN   := AStartN.ChildByField('rhs');
  LowTxt := LowerText(LowN, ASrc);

  { High bound = the named child that is neither start nor body AND is not a
    KEYWORD TOKEN. The grammar exposes `for` / `to` / `downto` / `do` as named
    children (kFor, kTo, kDownto, kDo -- the same 'k' prefix convention the try
    lowering already relies on for kFinally/kEnd), so "the first child that is
    not start or body" lands on the `for` keyword, not the bound. Direction
    comes from the same place: a kDownto child, which is exact where scanning
    the header text for the word would not be. }
  BoundN := Default(TTSNode);
  IsDownto := False;
  for I := 0 to ANode.NamedChildCount - 1 do
  begin
    if ANode.NamedChild(I) = AStartN then Continue;
    if ANode.NamedChild(I) = ABodyN then Continue;
    if SameText(ANode.NamedChild(I).NodeType, 'kDownto') then IsDownto := True;
    if SameText(Copy(ANode.NamedChild(I).NodeType, 1, 1), 'k') then Continue; { keyword token }
    if BoundN.IsNull then BoundN := ANode.NamedChild(I);
  end;
  if BoundN.IsNull then Exit;
  HighTxt := LowerText(BoundN, ASrc);

  { 1. Both bounds are integer literals -- the original rule, unchanged. }
  if TryStrToInt(LowTxt, LowVal) and TryStrToInt(HighTxt, HighVal) then
  begin
    Result := if IsDownto then LowVal >= HighVal else LowVal <= HighVal;
    Exit;
  end;

  { 2. `for G := Low(T) to High(T)` (or the downto mirror) where T is the control
    variable's own declared type.

    This is a theorem, not a heuristic: Low(T) <= High(T) holds for every ordinal
    type in the language, so the range is never empty and the body runs at least
    once. Without it every such loop got the zero-trip shape, its body's writes
    were may-defs, and a following read was reported "may be used before
    assigned" -- seven times in DRagLint.Report.Deps.pas alone, all of the form
    `for G:= Low(TDepsGroup) to High(TDepsGroup) do ProjUnitsPerGroup[G]:= nil`.

    WHY THE CONTROL-VARIABLE'S-DECLARED-TYPE CLAUSE IS LOAD-BEARING. The unsound
    neighbour is `Low(V) to High(V)` where V is a dynamic array, open array or
    string VARIABLE: High(V) is -1 when V is empty, so that loop CAN run zero
    times. Widening to it would SUPPRESS true positives -- the wrong failure
    direction. Requiring the argument to be the control variable's declared type
    settles it without a symbol table, because `Low(T)`/`High(T)` on a
    dynamic-array or string TYPE is not legal Delphi (those need an instance):
    if the unit compiles and T is a variable's declared type, T is ordinal.
    DLTester DLT.T4as1.ForOverOrdinalTypeExecutes pins both arms. }
  if IsDownto then
  begin
    ArgA := SingleIdentArgOf(LowN  , 'High', ASrc);
    ArgB := SingleIdentArgOf(BoundN, 'Low' , ASrc);
  end
  else
  begin
    ArgA := SingleIdentArgOf(LowN  , 'Low' , ASrc);
    ArgB := SingleIdentArgOf(BoundN, 'High', ASrc);
  end;
  if (ArgA = '') or (ArgA <> ArgB) then Exit;

  CtrlVar := LowerText(AStartN.ChildByField('lhs'), ASrc);
  if CtrlVar = '' then Exit;
  DeclTy := DeclaredTypeOfVar(ARoutineN, CtrlVar, ASrc);
  Result := (DeclTy <> '') and (DeclTy = ArgA);
end;

{ TCfgBlock }

constructor TCfgBlock.Create(AIndex: Integer);
begin
  inherited Create;
  Index := AIndex;
  Items := TList<TCfgItem>.Create;
  Succ  := TList<Integer>.Create;
  Pred  := TList<Integer>.Create;
end;

destructor TCfgBlock.Destroy;
begin
  Items.Free;
  Succ.Free;
  Pred.Free;
  inherited;
end;

procedure TCfgBlock.AddItem(const ANode: TTSNode; AOpaque: Boolean; AWithEntity: Boolean);
var It: TCfgItem;
begin
  It.Node := ANode;
  It.Opaque := AOpaque;
  It.WithEntity := AWithEntity;
  Items.Add(It);
end;

procedure TCfgBlock.AddSucc(AToIdx: Integer);
begin
  if Succ.IndexOf(AToIdx) < 0 then Succ.Add(AToIdx);
end;

{ TCfg }

constructor TCfg.Create;
begin
  inherited Create;
  Blocks  := TObjectList<TCfgBlock>.Create(True);
  ForVars := TList<TCfgForVar>.Create;
end;

destructor TCfg.Destroy;
begin
  ForVars.Free;
  Blocks.Free;
  inherited;
end;

function TCfg.NewBlock: TCfgBlock;
begin
  Result := TCfgBlock.Create(Blocks.Count);
  Blocks.Add(Result);
end;

function TCfg.BlockCount: Integer;
begin
  Result := Blocks.Count;
end;

procedure TCfg.ComputePreds;
var B, S: Integer;
begin
  for B := 0 to Blocks.Count - 1 do Blocks[B].Pred.Clear;
  for B := 0 to Blocks.Count - 1 do
    for S := 0 to Blocks[B].Succ.Count - 1 do
      Blocks[Blocks[B].Succ[S]].Pred.Add(B);
end;

{ CfgFindProcs }

function CfgFindProcs(const ARoot: TTSNode): TArray<TTSNode>;
var
  Acc: TList<TTSNode>;
  procedure Walk(const N: TTSNode);
  var I: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then Acc.Add(N);
    for I := 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;
begin
  Acc := TList<TTSNode>.Create;
  try
    Walk(ARoot);
    Result := Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

{ True if the routine contains a goto/label/asm node -- analyses must skip it. }
function RoutineHasGotoOrAsm(const N: TTSNode): Boolean;
var I: Integer; K: string;
begin
  Result := False;
  if N.IsNull then Exit;
  K := N.NodeType;
  if (K = 'goto') or (K = 'label') or (K = 'declLabels') or K.StartsWith('asm') then
    Exit(True);
  for I := 0 to N.NamedChildCount - 1 do
    if RoutineHasGotoOrAsm(N.NamedChild(I)) then Exit(True);
end;

{ TBuilderState -- threads a "current" block through the routine body, emitting
  edges for control-flow constructs. EmitStmt returns the block where control
  continues, or -1 when control diverged (Exit/Break/Continue/raise). }
type
  { FinallyDepth = how many try..finally blocks enclosed the statement that
    opened this loop. A break/continue replays only the finallys ABOVE that mark
    -- the ones inside the loop. A try..finally wrapping the whole loop is below
    it and must NOT run when the loop merely breaks. }
  TLoopCtx = record ContinueIdx, BreakIdx, FinallyDepth: Integer; end;

  TBuilderState = class
  public
    Cfg      : TCfg;
    Loops    : TStack<TLoopCtx>;
    WithDepth: Integer;
    { Finally BODIES of the try..finally blocks currently enclosing the statement
      being emitted, outermost first. See DivertVia. }
    Finallys : TList<TTSNode>;
    { >0 while emitting an exit-path copy of a finally body, which suspends the
      list so a divert INSIDE a finally cannot recurse into itself forever. }
    CopyDepth: Integer;
    { C1: every block DivertVia emitted as an exit-path COPY of a finally body.
      Those blocks sit inside the try body's index range but are NOT part of its
      normal statement flow, and an exception raised in one is not caught by the
      try's own handler -- the divert has already left the region. The
      body->handler edges added for C1 must skip them, or the handler becomes
      reachable from the inlined finally and the finally's statements are
      analysed twice on ONE path (measured: 5 phantom double-frees on DataCopy
      CSVRoutines.pas, where each object is freed exactly once). }
    DivertBlocks: TDictionary<Integer, Boolean>;
    { C14: >0 while emitting the BODY of a try..except whose handler is empty.
      A raise / Abort there is swallowed and control returns to the caller, so
      it is not marked NoReturn -- see TCfgBlock.NoReturn. }
    SwallowDepth: Integer;
    { C14: whether a BARE `Abort` / `Halt` in this routine may be a user routine
      rather than the RTL one. Computed on first need (a bare Abort/Halt is rare
      and the answer walks the whole unit): 0 = not yet, 1 = RTL, 2 = maybe user. }
    BareAbortKind: Integer;
    BareHaltKind : Integer;
    { 1.56 FA-1 (G-13): the caller's oracle for calls to noreturn routines, nil = none.
      See TCfgNoReturnCall. }
    NoReturnCall : TCfgNoReturnCall;
    function BareIsRtl(const AName: string): Boolean;
    constructor Create(ACfg: TCfg);
    destructor Destroy; override;
    function EmitStmt(ACur: Integer; const ANode: TTSNode): Integer;
    function EmitList(ACur: Integer; const AContainer: TTSNode): Integer;
    /// <summary>Emits the ELSE part of an except block, node (exceptionElse kElse &lt;statement&gt;*):
    /// its statements in order, the kElse keyword node skipped.</summary>
    /// <param name="ACur">The handler block the first statement is emitted into.</param>
    /// <param name="AElse">The exceptionElse node.</param>
    /// <returns>The block control falls out of, or -1 when the else part diverts.</returns>
    function EmitExceptElse(ACur: Integer; const AElse: TTSNode): Integer;
    function WaysOf(const AHandler: TTSNode): TArray<TTSNode>;
    /// <summary>The block a divert should jump to, running every enclosing
    /// finally on the way.</summary>
    function DivertVia(ATarget, AFromDepth: Integer): Integer;
  end;

{ C14. AText lowercased with every generic argument list removed and split on
  '.': 'TBox<T>.Get' -> ['tbox', 'get']. }
function DottedSegments(const AText: string): TArray<string>;
var
  SB   : TStringBuilder;
  Depth: Integer;
  Ch   : Char;
begin
  Depth:= 0;
  SB   := TStringBuilder.Create(Length(AText));
  try
    for Ch in LowerCase(AText) do
      if Ch = '<' then Inc(Depth)
      else if Ch = '>' then Dec(Depth)
      else if (Depth = 0) and (Ch > ' ') then SB.Append(Ch);
    Result := SB.ToString.Split(['.']);
  finally
    SB.Free;
  end;
end;

{ C14. The last segment of a (possibly qualified, possibly generic) name. }
function LastSegment(const AText: string): string;
var
  Parts: TArray<string>;
begin
  Parts := DottedSegments(AText);
  Result := if Length(Parts) = 0 then '' else Parts[High(Parts)];
end;

{ C14. True when a routine declared in the tree under ARoot is named AName
  (lowercase). With AUnitLevel only UNIT-LEVEL routines count: class members
  and method bodies are skipped, and a routine body is not entered (its
  nested routines are local to it). Without it, every declaration under ARoot
  counts -- the members of one class, or the local routines of one routine.
  A wrong True only keeps a bare Abort/Halt an ordinary call, which is the
  pre-C14 behaviour; a wrong False would cut a real path out of the CFG. }
function TreeDeclaresRoutine(const ARoot: TTSNode; const ASrc: TBytes; const AName: string;
  AUnitLevel: Boolean): Boolean;
var
  I    : Integer;
  Parts: TArray<string>;
begin
  Result := False;
  if ARoot.IsNull then Exit;
  if ARoot.NodeType = 'declProc' then
  begin
    Parts := DottedSegments(NodeStr(ARoot.ChildByField('name'), ASrc));
    Exit((Length(Parts) > 0) and (Parts[High(Parts)] = AName)
         and ((not AUnitLevel) or (Length(Parts) = 1)));
  end;
  if AUnitLevel and (ARoot.NodeType = 'declClass') then Exit;
  if AUnitLevel and (ARoot.NodeType = 'defProc') then
    Exit(TreeDeclaresRoutine(ARoot.ChildByField('header'), ASrc, AName, True));
  for I := 0 to ARoot.NamedChildCount - 1 do
    if TreeDeclaresRoutine(ARoot.NamedChild(I), ASrc, AName, AUnitLevel) then Exit(True);
end;

{ C14. The declClass node of the class type named AClass (lowercase, bare)
  declared anywhere under ARoot, or a null node. }
function FindClassDecl(const ARoot: TTSNode; const ASrc: TBytes; const AClass: string): TTSNode;
var
  I       : Integer;
  TypeNode: TTSNode;
begin
  Result := Default(TTSNode);
  if ARoot.IsNull then Exit;
  if (ARoot.NodeType = 'declType')
     and (LastSegment(NodeStr(ARoot.ChildByField('name'), ASrc)) = AClass) then
  begin
    TypeNode := ARoot.ChildByField('type');
    if not TypeNode.IsNull then
      for I := 0 to TypeNode.ChildCount - 1 do
        if TypeNode.Child(I).NodeType = 'declClass' then Exit(TypeNode.Child(I));
  end;
  for I := 0 to ARoot.NamedChildCount - 1 do
  begin
    Result := FindClassDecl(ARoot.NamedChild(I), ASrc, AClass);
    if not Result.IsNull then Exit;
  end;
end;

{ C14. True when every ancestor of the class named AClass is declared in the
  unit under ARoot, up to an implicit or explicit TObject / TInterfacedObject
  (neither declares Abort or Halt), and no class on that chain declares a
  member named AName. False when the chain leaves the unit, or the class
  itself is not found: the members it inherits there are unknown. }
function ClassChainLacks(const ARoot: TTSNode; const ASrc: TBytes; const AClass, AName: string): Boolean;
const
  MAX_CHAIN = 32; { a cycle guard; no real hierarchy in one unit is this deep }
var
  Name, Parent: string;
  Decl        : TTSNode;
  Hop, I      : Integer;
begin
  Result := False;
  Name   := AClass;
  for Hop := 1 to MAX_CHAIN do
  begin
    Decl := FindClassDecl(ARoot, ASrc, Name);
    if Decl.IsNull or TreeDeclaresRoutine(Decl, ASrc, AName, False) then Exit;
    Parent := '';
    for I := 0 to Decl.NamedChildCount - 1 do
      if Decl.NamedChild(I).NodeType = 'typeref' then
      begin
        Parent := LastSegment(NodeStr(Decl.NamedChild(I), ASrc));
        Break;
      end;
    if (Parent = '') or (Parent = 'tobject') or (Parent = 'tinterfacedobject') then Exit(True);
    Name := Parent;
  end;
end;

{ C14. The callee of a dotted call statement, lowercased with whitespace
  removed -- 'system.sysutils.abort' for `System.SysUtils.Abort;` and
  'system.halt' for `System.Halt(1)` -- or '' when ANode is not one. }
function DottedCalleeText(const ANode: TTSNode; const ASrc: TBytes): string;
var
  C: TTSNode;
begin
  Result := '';
  C := ANode;
  if (C.NodeType = 'statement') and (C.NamedChildCount > 0) then C := C.NamedChild(0);
  if C.NodeType = 'exprCall' then C := C.ChildByField('entity');
  if (not C.IsNull) and (C.NodeType = 'exprDot') then
    Result := string.Join('.', DottedSegments(NodeStr(C, ASrc)));
end;

function TBuilderState.BareIsRtl(const AName: string): Boolean;
var
  Root, Outer, P: TTSNode;
  Parts         : TArray<string>;
  Kind          : Integer;
begin
  Kind := if AName = 'abort' then BareAbortKind else BareHaltKind;
  if Kind = 0 then
  begin
    { The unit root, and the OUTERMOST routine: a nested routine inherits the
      class scope of the method it is nested in. }
    Root  := Cfg.RoutineNode;
    Outer := Cfg.RoutineNode;
    P     := Root.Parent;
    while not P.IsNull do
    begin
      if P.NodeType = 'defProc' then Outer := P;
      Root := P;
      P    := P.Parent;
    end;
    { Maybe a user routine when the unit declares one at unit level, the
      outermost routine has a local one (or is itself a method that cannot be
      told apart), or the method's class chain declares or may inherit one. }
    Kind := 1;
    if TreeDeclaresRoutine(Root, Cfg.Src, AName, True)
       or TreeDeclaresRoutine(Outer, Cfg.Src, AName, False) then Kind := 2
    else
    begin
      P := Outer.ChildByField('header');
      Parts := if P.IsNull then nil else DottedSegments(NodeStr(P.ChildByField('name'), Cfg.Src));
      if (Length(Parts) >= 2) and not ClassChainLacks(Root, Cfg.Src, Parts[High(Parts) - 1], AName) then
        Kind := 2;
    end;
    if AName = 'abort' then BareAbortKind := Kind else BareHaltKind := Kind;
  end;
  Result := Kind = 1;
end;

constructor TBuilderState.Create(ACfg: TCfg);
begin
  inherited Create;
  Cfg := ACfg;
  Loops := TStack<TLoopCtx>.Create;
  Finallys := TList<TTSNode>.Create;
  DivertBlocks := TDictionary<Integer, Boolean>.Create;
end;

destructor TBuilderState.Destroy;
begin
  DivertBlocks.Free;
  Finallys.Free;
  Loops.Free;
  inherited;
end;

{ Delphi runs every enclosing finally before an exit/break/continue leaves the
  region, so the CFG has to as well -- otherwise the resource a finally releases
  looks unreleased on the divert path. Making `exit` divert at all (B9) is what
  exposed this: on DataCopy it turned one CSVRoutines guard clause into a phantom
  object-leak, because the exit reached the routine exit without passing the
  finally that frees the list.

  A COPY of the finally body is emitted on the divert path rather than an edge
  into the block the normal path uses. Sharing that block would let the divert
  state flow onward into the code AFTER the try -- the very fall-through this
  change removes, reintroduced one level up. The copy is on a DIFFERENT path, so
  it is not the duplicate-on-one-path defect that B1 was.

  AFromDepth is where replay STOPS: 0 for exit (every enclosing finally runs),
  and the loop's own mark for break/continue (only the finallys inside the loop
  run -- one wrapping the loop keeps running afterwards). }
function TBuilderState.DivertVia(ATarget, AFromDepth: Integer): Integer;
var
  I, First, Cur, Nxt: Integer;
begin
  Result := ATarget;
  if (Finallys.Count <= AFromDepth) or (CopyDepth > 0) then Exit;
  First := -1;
  Cur := -1;
  Inc(CopyDepth);
  var CopyFrom: Integer := Cfg.Blocks.Count;
  try
    for I := Finallys.Count - 1 downto AFromDepth do { innermost first }
    begin
      Nxt := Cfg.NewBlock.Index;
      if First < 0 then First := Nxt else Cfg.Blocks[Cur].AddSucc(Nxt);
      Cur := EmitStmt(Nxt, Finallys[I]);
      { the finally body itself diverts -- it never reaches ATarget }
      if Cur < 0 then Exit(First);
    end;
  finally
    Dec(CopyDepth);
    { C1: register everything emitted above as divert-copy, INCLUDING the blocks
      EmitStmt created for the copied body's own control flow. Registered in a
      finally so the `Exit(First)` above -- a finally body that itself diverts --
      cannot leave a half-registered range behind. }
    for var DIdx: Integer := CopyFrom to Cfg.Blocks.Count - 1 do
      DivertBlocks.AddOrSetValue(DIdx, True);
  end;
  Cfg.Blocks[Cur].AddSucc(ATarget);
  Result := First;
end;

function TBuilderState.EmitList(ACur: Integer; const AContainer: TTSNode): Integer;
var I, Cur: Integer;
begin
  Cur := ACur;
  if AContainer.IsNull then Exit(Cur);
  for I := 0 to AContainer.NamedChildCount - 1 do
  begin
    if Cur < 0 then Break; { unreachable tail }
    Cur := EmitStmt(Cur, AContainer.NamedChild(I));
  end;
  Result := Cur;
end;

function TBuilderState.EmitExceptElse(ACur: Integer; const AElse: TTSNode): Integer;
var
  I: Integer;
begin
  Result := ACur;
  for I := 0 to AElse.NamedChildCount - 1 do
  begin
    if AElse.NamedChild(I).NodeType = 'kElse' then Continue;
    if Result < 0 then Break; { unreachable tail -- same rule as EmitList }
    Result := EmitStmt(Result, AElse.NamedChild(I));
  end;
end;

{ A handler, and with it the else part of the except part when the grammar gave that to an if in the handler. }
function TBuilderState.WaysOf(const AHandler: TTSNode): TArray<TTSNode>;
begin
  Result := [AHandler];
  if Cfg.FirstWithTargetOnly or (AHandler.NodeType <> 'exceptionHandler') then Exit;
  var Lent: TTSNode := IfWithElseOfCase(AHandler.ChildByField('body'));
  if not (Lent.IsNull or Lent.ChildByField('else').IsNull) then Result := Result + [Lent.ChildByField('else')];
end;

function TBuilderState.EmitStmt(ACur: Integer; const ANode: TTSNode): Integer;  // dl:ok too-many-locals@9138, method-too-long@a685, deep-nesting@ab51, too-many-exit-points@563f, cyclomatic-complexity@d358, cognitive-complexity@be18 -- SELFLZ29: grown to too-many-locals 36, the reason stands; too-many-locals: measured 26 locals (max 25), method-too-long: measured 571 lines (max 250), deep-nesting: measured 6 deep (max 5), too-many-exit-points: measured 19 Exits (max 5), cyclomatic-complexity: measured 121 (max 30), cognitive-complexity: measured 236 (max 65); one walker routine, a split is outside the mechanical SLZ batch -- SLZ-S10 2026-11-22; re-measured 2026-11-27 (v156 FA-2: the except-else arm, +8 lines, same review)
var
  K, EntTxt: string;
  Cond, ThenN, ElseN, StartN, EntityN, IterN, LhsN: TTSNode;
  ThenAfter, ElseAfter, JoinIdx, HdrIdx, BodyIdx, FollowIdx, TestIdx, BodyAfter: Integer;
  ElseIdx: Integer; { index of a case's kElse among its named children, -1 = none }
  Lent: TTSNode;    { the ifElse of an arm that holds the else part of the case }
  TryAfter, FinAfter, ExcAfter: Integer;
  TryNode, FinNode: TTSNode;
  Ctx: TLoopCtx;
  Rec: TCfgForVar;
  I: Integer;
begin
  Result := ACur;
  if ANode.IsNull then Exit;
  K := ANode.NodeType;

  { ----- containers ----- }
  if (K = 'block') or (K = 'statements') then Exit(EmitList(ACur, ANode));

  { A single-statement branch body arrives wrapped in a `statement` node. For a
    LEAF that is harmless -- the wrapper becomes the block item, exactly as
    before -- but a nested if/else is not a leaf, and the grammar does not type
    that one `ifElse`. For the DANGLING ELSE

      if A then if B then S1 else S2

    tree-sitter-delphi13 emits statement(exprIf(...)). Verified with
    tools\dumpnode, not assumed -- see the `case` arm below for what assuming a
    node shape costs in this file.

    Neither 'statement' nor 'exprIf' had an arm here, so the WHOLE nested
    construct fell through to the opaque-item path at the end of this routine
    and every dataflow rule saw one indivisible statement. That is how
    used-before-assignment came to report an `out` argument DEFINED in the inner
    condition as read-before-assignment in a branch that the condition
    dominates: DataCopy uZeissRoutines.pas:1375 and :1675, where the line the
    finding pointed at is a WRITE. Bisected over 13 variants
    (tests\autotest\run_dangling_else_cfg.ps1); an if/else nested in a `for`,
    `while`, `case` or `begin..end` is a plain `ifElse` and always came through
    here correctly, which is why only this one shape was ever wrong. }
  if (K = 'statement') and (ANode.NamedChildCount = 1)
     and (ANode.NamedChild(0).NodeType = 'exprIf') then
    Exit(EmitStmt(ACur, ANode.NamedChild(0)));

  { ----- conditionals ----- }
  if (K = 'if') or (K = 'ifElse') or (K = 'exprIf') then
  begin
    Cond := ANode.ChildByField('condition');
    ThenN := ANode.ChildByField('then');
    ElseN := ANode.ChildByField('else');
    { `exprIf` carries the same kIf / cond / kThen / then [/ kElse / else] child
      sequence as `ifElse`, but it is not guaranteed to DECLARE those fields, so
      resolve positionally whenever the fields come back null. The keywords are
      NAMED children here -- the same trap the `case` arm documents -- so they
      have to be skipped by type rather than by index. }
    if Cond.IsNull or ThenN.IsNull then
      for I := 0 to ANode.NamedChildCount - 1 do
      begin
        EntTxt := ANode.NamedChild(I).NodeType;
        if (EntTxt = 'kIf') or (EntTxt = 'kThen') or (EntTxt = 'kElse') then Continue;
        if Cond.IsNull then Cond := ANode.NamedChild(I)
        else if ThenN.IsNull then ThenN := ANode.NamedChild(I)
        else if ElseN.IsNull then ElseN := ANode.NamedChild(I);
      end;
    if not Cfg.FirstWithTargetOnly and IsElseOfCase(ANode) then ElseN := Default(TTSNode); { the arm of the case emits it }
    if not Cond.IsNull then Cfg.Blocks[ACur].AddItem(Cond, WithDepth > 0);
    JoinIdx := Cfg.NewBlock.Index;
    BodyIdx := Cfg.NewBlock.Index;
    Cfg.Blocks[ACur].AddSucc(BodyIdx);
    ThenAfter := EmitStmt(BodyIdx, ThenN);
    if ThenAfter >= 0 then Cfg.Blocks[ThenAfter].AddSucc(JoinIdx);
    { Branch on the PRESENCE of an else, not on the node's type name: `ifElse`
      always has one, `if` never does, and `exprIf` may go either way. }
    if ElseN.IsNull then
      Cfg.Blocks[ACur].AddSucc(JoinIdx)
    else
    begin
      BodyIdx := Cfg.NewBlock.Index;
      Cfg.Blocks[ACur].AddSucc(BodyIdx);
      ElseAfter := EmitStmt(BodyIdx, ElseN);
      if ElseAfter >= 0 then Cfg.Blocks[ElseAfter].AddSucc(JoinIdx);
    end; { no else -> false path skips to join }
    Exit(JoinIdx);
  end;

  if K = 'case' then
  begin
    { The named-child shape, verified against tree-sitter-delphi13 rather than
      assumed. Both bugs below came from assuming it, so the probe that settled
      it is checked in: tools\dumpcase\dumpcase.dpr prints the named children of
      every `case` node in any file. The shape is:

        kCase, <selector>, kOf, caseCase*, [ kElse, <else statement>* ,] kEnd

      Two things about it are easy to get wrong, and both were:
        - KEYWORDS ARE NAMED NODES here (kCase/kOf/kElse/kEnd), so "the first
          named child" is the `case` keyword, not the selector.
        - THE ELSE ARM IS NOT A NODE and not a field. Unlike `ifElse`, which
          answers ChildByField('else'), a case's else body is a run of BARE
          SIBLINGS between kElse and kEnd. }

    { SELECTOR -- a READ of everything it names. This used to be "the first
      named child that is not a caseCase", which is kCase: the keyword was
      recorded as the block item and the selector expression was never added at
      all. Every read that happens in a case selector was therefore invisible to
      the data-flow rules -- write-only-local called CurLineLast "assigned but
      never read" at YADF.Layout.pas:3325 while line 3512 reads it as
      `case CurLineLast of`. Take what sits between kCase and kOf. }
    for I := 0 to ANode.NamedChildCount - 1 do
    begin
      { Either terminator ends the selector. kOf is the real one; caseCase is a
        guard for a malformed/partially-parsed case, so a missing kOf cannot
        turn this into "add every arm as an item". }
      if (ANode.NamedChild(I).NodeType = 'kOf') or (ANode.NamedChild(I).NodeType = 'caseCase') then Break;
      if ANode.NamedChild(I).NodeType = 'kCase' then Continue;
      Cfg.Blocks[ACur].AddItem(ANode.NamedChild(I), WithDepth > 0);
    end;

    JoinIdx := Cfg.NewBlock.Index;
    ElseIdx := -1;
    Lent := Default(TTSNode);
    for I := 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType = 'caseCase' then
      begin
        BodyIdx := Cfg.NewBlock.Index;
        Cfg.Blocks[ACur].AddSucc(BodyIdx);
        ThenAfter := EmitStmt(BodyIdx, ANode.NamedChild(I).ChildByField('body'));
        if ThenAfter >= 0 then Cfg.Blocks[ThenAfter].AddSucc(JoinIdx);
        if Cfg.FirstWithTargetOnly then Continue;
        Lent := IfWithElseOfCase(ANode.NamedChild(I).ChildByField('body'));
        if Lent.IsNull then Continue;
        ElseIdx := I; { the later statements of the else part follow as arms without a label }
        Break;
      end;

    { ELSE ARM. This used to be a single `AddSucc(JoinIdx)` -- a fall-through
      edge and nothing else -- so the else BODY was never emitted. Two bugs in
      one line: assignments inside `case..else` were invisible, and the CFG
      carried a path through the case that assigns nothing. That path is what
      made function-result-not-set fire on YADF.Options.pas:593 EncodingOf,
      whose every arm (else included) sets Result.
      The correct shape is the `if` handler above: emit the body as its own
      block and join it. }
    if Lent.IsNull then
      for I := 0 to ANode.NamedChildCount - 1 do
        if ANode.NamedChild(I).NodeType = 'kElse' then
        begin
          ElseIdx := I;
          Break;
        end;

    if ElseIdx >= 0 then
    begin
      BodyIdx := Cfg.NewBlock.Index;
      Cfg.Blocks[ACur].AddSucc(BodyIdx);
      ElseAfter := if Lent.IsNull then BodyIdx else EmitStmt(BodyIdx, Lent.ChildByField('else'));
      for I := ElseIdx + 1 to ANode.NamedChildCount - 1 do
      begin
        if ANode.NamedChild(I).NodeType = 'kEnd' then Break;
        if ElseAfter < 0 then Break; { unreachable tail -- same rule as EmitList }
        ElseAfter := EmitStmt(ElseAfter, ANode.NamedChild(I));
      end;
      if ElseAfter >= 0 then Cfg.Blocks[ElseAfter].AddSucc(JoinIdx);
      { NO direct ACur -> JoinIdx edge here: a case WITH an else is exhaustive.
        Leaving it would keep exactly the assigns-nothing path this fix exists
        to remove, and function-result-not-set would go on firing. }
    end
    else if not (Cfg.CaseElseExhaustive and (Cfg.Blocks[ACur].Succ.Count > 0)) then
      Cfg.Blocks[ACur].AddSucc(JoinIdx); { no else -> an unmatched selector skips to the join }
    Exit(JoinIdx);
  end;

  { ----- loops ----- }
  if K = 'while' then
  begin
    HdrIdx := Cfg.NewBlock.Index;
    Cfg.Blocks[ACur].AddSucc(HdrIdx);
    Cond := ANode.ChildByField('condition');
    if not Cond.IsNull then Cfg.Blocks[HdrIdx].AddItem(Cond, WithDepth > 0);
    FollowIdx := Cfg.NewBlock.Index;
    BodyIdx := Cfg.NewBlock.Index;
    Cfg.Blocks[HdrIdx].AddSucc(BodyIdx);
    { `while True do` never tests its way out: the follow block is reachable only via a
      Break, so a function whose every path leaves by Exit(x) is not a missing-Result
      path (INBOX-function-result-while-true-exit). }
    if not (Cfg.PruneConstLoops and IsBoolLiteral(Cond, Cfg.Src, 'true')) then
      Cfg.Blocks[HdrIdx].AddSucc(FollowIdx);
    Ctx.ContinueIdx := HdrIdx;
    Ctx.BreakIdx := FollowIdx;
    Ctx.FinallyDepth := Finallys.Count;
    Loops.Push(Ctx);
    TestIdx := EmitStmt(BodyIdx, ANode.ChildByField('body'));
    if TestIdx >= 0 then Cfg.Blocks[TestIdx].AddSucc(HdrIdx); { back-edge }
    Loops.Pop;
    Exit(FollowIdx);
  end;

  if K = 'for' then
  begin
    StartN := ANode.ChildByField('start'); { assignment: defines the loop var }
    if not StartN.IsNull then Cfg.Blocks[ACur].AddItem(StartN, WithDepth > 0);
    { The BOUND expression is a read, and it was being dropped on the floor: only
      'start' and 'body' were ever emitted, so `for J := 1 to LCount` never
      recorded a read of LCount and write-only-local reported a variable the loop
      plainly consumes. Every named child that is neither start nor body is the
      bound (Delphi evaluates it ONCE, before the loop -- hence ACur, not the
      header). Same rule ExtractMethod already applies. }
    for I := 0 to ANode.NamedChildCount - 1 do
      if (not (ANode.NamedChild(I) = StartN)) and (not (ANode.NamedChild(I) = ANode.ChildByField('body'))) then  // dl:ok nonminimal-bool@a7c9 -- TTSNode defines = but no <>; the rewritten form fails dcc E2015 -- fixer d8ebefa10 declines -- SLZ-S10 2026-11-22
        Cfg.Blocks[ACur].AddItem(ANode.NamedChild(I), WithDepth > 0);
    HdrIdx := Cfg.NewBlock.Index;
    { The loop READS its control variable on every test/increment. Without this
      the variable is 'assigned' by start and read nowhere, so a counter whose
      body never mentions it -- `for J := 1 to N do <work not using J>` -- was
      reported as write-only. Emitting the start assignment's lhs identifier into
      the header block models that read exactly where it happens. }
    if not StartN.IsNull then
    begin
      LhsN := StartN.ChildByField('lhs');
      if not LhsN.IsNull then Cfg.Blocks[HdrIdx].AddItem(LhsN, WithDepth > 0);
    end;
    FollowIdx := Cfg.NewBlock.Index;
    BodyIdx := Cfg.NewBlock.Index;
    Cfg.Blocks[HdrIdx].AddSucc(BodyIdx);
    Cfg.Blocks[HdrIdx].AddSucc(FollowIdx);
    { ENTRY EDGE. A loop with literal bounds that provably runs at least once
      gets a DO-WHILE shape: fall straight into the body, and let the header
      decide only whether to go round AGAIN. The body then dominates the follow
      block, so whatever it must-assigns is still must-assigned afterwards.
      Without this, `for I := 0 to 2 do Arr[I] := ...` left Arr
      possibly-unassigned at every later use -- 29 such findings on one real
      project, none of them reachable. A loop we cannot prove keeps the ordinary
      zero-trip entry, where the warning is legitimate. }
    if ForLoopAlwaysExecutes(ANode, StartN, ANode.ChildByField('body'), Cfg.RoutineNode, Cfg.Src) then
      Cfg.Blocks[ACur].AddSucc(BodyIdx)
    else
      Cfg.Blocks[ACur].AddSucc(HdrIdx);
    Ctx.ContinueIdx := HdrIdx;
    Ctx.BreakIdx := FollowIdx;
    Ctx.FinallyDepth := Finallys.Count;
    Loops.Push(Ctx);
    TestIdx := EmitStmt(BodyIdx, ANode.ChildByField('body'));
    if TestIdx >= 0 then Cfg.Blocks[TestIdx].AddSucc(HdrIdx);
    Loops.Pop;
    { record the control var (start assignment lhs) for loop-var-after-loop }
    if not StartN.IsNull then
    begin
      Rec.VarName := LowerText(StartN.ChildByField('lhs'), Cfg.Src);
      Rec.FollowIdx := FollowIdx;
      Rec.Loop      := ANode;
      if Rec.VarName <> '' then Cfg.ForVars.Add(Rec);
    end;
    Exit(FollowIdx);
  end;

  if K = 'foreach' then
  begin
    EntityN := ANode.ChildByField('iterable');
    if not EntityN.IsNull then Cfg.Blocks[ACur].AddItem(EntityN, WithDepth > 0);
    HdrIdx := Cfg.NewBlock.Index;
    Cfg.Blocks[ACur].AddSucc(HdrIdx);
    FollowIdx := Cfg.NewBlock.Index;
    BodyIdx := Cfg.NewBlock.Index;
    IterN := ANode.ChildByField('iterator');
    { `for var X in` -> the iterator is a varAssignDef; use its identifier child }
    if (not IterN.IsNull) and (IterN.NodeType = 'varAssignDef') then
      for I := 0 to IterN.NamedChildCount - 1 do
        if IterN.NamedChild(I).NodeType = 'identifier' then
        begin IterN := IterN.NamedChild(I);
        Break; end;
    if not IterN.IsNull then Cfg.Blocks[BodyIdx].EntryDefs := [LowerText(IterN, Cfg.Src)];
    Cfg.Blocks[HdrIdx].AddSucc(BodyIdx);
    Cfg.Blocks[HdrIdx].AddSucc(FollowIdx);
    Ctx.ContinueIdx := HdrIdx;
    Ctx.BreakIdx := FollowIdx;
    Ctx.FinallyDepth := Finallys.Count;
    Loops.Push(Ctx);
    TestIdx := EmitStmt(BodyIdx, ANode.ChildByField('body'));
    if TestIdx >= 0 then Cfg.Blocks[TestIdx].AddSucc(HdrIdx);
    Loops.Pop;
    Exit(FollowIdx);
  end;

  if K = 'repeat' then
  begin
    BodyIdx := Cfg.NewBlock.Index;
    Cfg.Blocks[ACur].AddSucc(BodyIdx);
    FollowIdx := Cfg.NewBlock.Index;
    TestIdx := Cfg.NewBlock.Index; { holds the until-condition }
    Cond := ANode.ChildByField('condition');
    if not Cond.IsNull then Cfg.Blocks[TestIdx].AddItem(Cond, WithDepth > 0);
    Cfg.Blocks[TestIdx].AddSucc(BodyIdx);   { loop continues }
    { `until False` never exits by its test; only a Break reaches the follow block. }
    if not (Cfg.PruneConstLoops and IsBoolLiteral(Cond, Cfg.Src, 'false')) then
      Cfg.Blocks[TestIdx].AddSucc(FollowIdx); { loop exits }
    Ctx.ContinueIdx := TestIdx;
    Ctx.BreakIdx := FollowIdx;
    Ctx.FinallyDepth := Finallys.Count;
    Loops.Push(Ctx);
    BodyAfter := EmitStmt(BodyIdx, ANode.ChildByField('body'));
    if BodyAfter >= 0 then Cfg.Blocks[BodyAfter].AddSucc(TestIdx);
    Loops.Pop;
    Exit(FollowIdx);
  end;

  { ----- try ----- }
  if K = 'try' then
  begin
    TryNode := ANode.ChildByField('try');
    { the grammar labels BOTH the `kFinally` token and the finally statements with
      the field name 'finally', so ChildByField returns the token -- scan for the
      finally body after kFinally.

      MATCH ON THE NODE TYPE, NOT ON "first thing that is not kEnd".

      A COMMENT WRITTEN AS THE FIRST THING INSIDE THE FINALLY IS A NAMED CHILD OF
      THE `try` NODE ITSELF -- the shape is
      (kTry)(statements)(kFinally)(comment)(statements)(kEnd) -- so the old
      not-kEnd test picked the COMMENT as the finally body. EmitStmt then hit its
      opaque default and the real `statements` node never entered the CFG at all:
      the whole finally block vanished, and the comment was additionally pushed
      as the finally body so every exit-path replay replayed a comment.

      That is a WRONG-ANSWER bug across every CFG-based rule, not one rule's
      quirk. Measured 2026-09-02 on the same shape: write-only-local FALSELY
      fires on a local whose only read is in the block, while
      used-before-assignment and overwrite-before-read FALSELY go silent. It was
      reported from DataCopy as `X := Create; try ... finally X.Free; end` with a
      comment in the finally -- the commonest resource shape in Delphi, and the
      one this project's own rules mandate.

      A comment INSIDE the block is harmless: it lives within the single
      `statements` node and does not split it. Exactly one `statements` child
      follows kFinally regardless of how many comments precede it, so this stays
      a single node and Finallys/DivertVia replay is unchanged.

      `except` never had the bug because its scan (below) already filters by node
      type and iterates all matches. This makes `finally` agree with it.

      A finally containing ONLY comments leaves FinNode null, which is treated as
      try-without-finally -- correct, because such a block is semantically empty. }
    FinNode := Default(TTSNode);
    var SeenFinally := False;
    for I := 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType = 'kFinally' then SeenFinally := True
      else if SeenFinally and (ANode.NamedChild(I).NodeType = 'statements') then
      begin FinNode := ANode.NamedChild(I);
      Break; end;
    BodyIdx := Cfg.NewBlock.Index; { try region entry }
    Cfg.Blocks[ACur].AddSucc(BodyIdx);
    FollowIdx := Cfg.NewBlock.Index;
    { While the TRY BODY is being emitted, this finally is in scope for any
      exit/break/continue inside it -- see DivertVia. Pushed only around the
      body: a divert in the FINALLY itself does not re-run it. }
    { C1: remember which blocks the TRY BODY occupies, so the handler edges
      below can come from all of them and not only from the region entry. Every
      block created while the body is emitted belongs to the body -- BodyIdx and
      FollowIdx both already exist, so neither is caught by this range. }
    var BodyFirst: Integer := Cfg.Blocks.Count;
    { C14: an `except end` with NO handler swallows every exception, and emits no
      handler block below to carry the "raised part-way" state on to the follow
      block. Inside its body a raise therefore stays an ordinary edge to Exit
      (not NoReturn) -- the pre-C14 model, under which that state still reaches
      the caller's view. See TCfgBlock.NoReturn. }
    var Swallows := False;
    if FinNode.IsNull then
    begin
      var InExcept := False;
      for I := 0 to ANode.NamedChildCount - 1 do
        if ANode.NamedChild(I).NodeType = 'kExcept' then
        begin
          InExcept := True;
          Swallows := True;
        end
        else if InExcept and ((ANode.NamedChild(I).NodeType = 'exceptionHandler')
                              or (ANode.NamedChild(I).NodeType = 'statements')) then
          Swallows := False;
    end;
    if Swallows then Inc(SwallowDepth);
    try
      if FinNode.IsNull then TryAfter := EmitStmt(BodyIdx, TryNode)
      else
      begin
        Finallys.Add(FinNode);
        try
          TryAfter := EmitStmt(BodyIdx, TryNode);
        finally
          Finallys.Delete(Finallys.Count - 1);
        end;
      end;
    finally
      if Swallows then Dec(SwallowDepth);
    end;
    var BodyLast: Integer := Cfg.Blocks.Count - 1;
    if FinNode.IsNull then
    begin
      if TryAfter >= 0 then Cfg.Blocks[TryAfter].AddSucc(FollowIdx); { normal completion }
      { THE HANDLERS BEGIN AFTER kExcept, and nothing before it is one.

        The scan used to accept any 'statements' child at index > 0. The try
        node's children are (kTry) (statements = the TRY BODY) (kExcept)
        (statements = the handler) (kEnd), so index 1 -- the try body itself --
        satisfied that test. EVERY try..except therefore emitted its try body
        into the CFG a SECOND time, as a pseudo-handler wired from the try
        entry and on into the follow block. One statement was analysed as two
        on a single path: a lone `X.Free;` inside a try body was reported as a
        double free (DataCopy DPPRoutines 302-303), and the duplicate reached
        the follow block, which is the second merge route that survived the
        earlier fix to the diverting-handler edge below.

        It was never conditional on what the handler does -- the bare-handler,
        fall-through and `on E: ... do` shapes were all wrong, and all three are
        pinned in tests/lint/double-free.pas (P7-P9) with the genuine double
        frees kept as controls (P10-P11) so a fix that simply stopped analysing
        try bodies fails instead of shipping.

        Tracking the token, rather than skipping index 1, is what makes this
        structural: it says what the grammar means. If kExcept is somehow absent
        no handler is emitted at all, which loses handler analysis but cannot
        invent a path -- the safe direction. }
      var SeenExcept := False;
      for I := 0 to ANode.NamedChildCount - 1 do
      begin
        if ANode.NamedChild(I).NodeType = 'kExcept' then
        begin
          SeenExcept := True;
          Continue;
        end;
        { v156 FA-2: the ELSE part of an except block is a handler too. Its node is
          (exceptionElse kElse <statement>*), neither an exceptionHandler nor a
          'statements' list, so it got no block at all: nothing in it was analysed and
          the data-flow walk emitted no row from it (repro: Sink(P) after `else` in
          tests/fixtures/v156-fa2-cfg/uExceptElse.pas). }
        if SeenExcept and ((ANode.NamedChild(I).NodeType = 'exceptionHandler')
                           or (ANode.NamedChild(I).NodeType = 'exceptionElse')
                           or (ANode.NamedChild(I).NodeType = 'statements')) then
        for var Way: TTSNode in WaysOf(ANode.NamedChild(I)) do
        begin
          HdrIdx := Cfg.NewBlock.Index;
          Cfg.Blocks[BodyIdx].AddSucc(HdrIdx); { try entry block -> handler }
          { B-30/B4: BodyIdx is not empty -- the body's leading statements are
            emitted INTO it -- so its out-state already holds their assignments
            (`Result := StrToInt(S)`), and a handler fed only from it never saw
            "the body raised before anything ran". A swallowing handler then
            returned with Result unset and function-result-not-set stayed
            silent. The block BEFORE the try carries exactly that state. Kept
            in addition to the BodyIdx edge: dropping that one would make a
            store in the first body block read only by the handler look dead
            (the C1 class below). Pinned: tests/lint/function-result-not-set.pas
            T1/T2 fire, T3-T5 stay silent. }
          Cfg.Blocks[ACur].AddSucc(HdrIdx);

          { C1: AN EXCEPTION CAN BE RAISED AT ANY STATEMENT IN THE BODY, NOT ONLY
            BEFORE THE FIRST ONE. The entry edge above models "it threw before
            anything ran", which is the right MOST-CONSERVATIVE state but is not
            the only one, and on its own it makes every assignment in a later
            basic block unable to reach the handler at all. A local assigned
            after a branch and read ONLY by the handler therefore looked dead:

              LOpened := False;   // later block, because of an earlier if/exit
              ...
              except on E: Exception do
                if LOpened and (not RollBackOutput) then ...   // the reader

            Measured on DataCopy: 7 such findings when this note was written,
            11 today (uMahrRoutines.pas, DPPRoutines.pas and the newer
            uMarpossRoutines.pas), every one of them a FALSE POSITIVE on a store
            the handler genuinely consumes -- and a dangerous class of FP,
            because acting on it deletes the assignment the error path depends
            on.

            Adding the remaining body blocks can only make MORE reads reachable
            from an assignment; it never removes an assignment from a path. So
            it cannot manufacture a used-before-assignment: the "nothing in the
            body ran" state still arrives via the entry edge above and remains
            the dominating one for that rule (from the pre-try block -- B-30).

            NOT extended to `finally` -- that edge is refused deliberately just
            above, and for a different reason (it would route the skipped-body
            state into the normal post-finally exit and fire
            function-result-not-set on routines that set Result in the try). }
          for var BIdx := BodyFirst to BodyLast do
            if not DivertBlocks.ContainsKey(BIdx) then
              Cfg.Blocks[BIdx].AddSucc(HdrIdx);
          ExcAfter := if Way.NodeType = 'exceptionElse' then EmitExceptElse(HdrIdx, Way)
                      else if Way.NodeType = 'exceptionHandler' then EmitStmt(HdrIdx, Way.ChildByField('body'))
                      else EmitStmt(HdrIdx, Way);
          { A handler that DIVERTS (exit / raise / break / continue -> EmitStmt
            returns -1) has no fallthrough, and wiring its ENTRY to the follow
            block anyway re-created the very path that cannot happen: the
            "exception fired, so the try body's assignments never ran" state
            flowed past the handler into the code after the try, and every local
            assigned in the try body was reported as possibly-used-before-
            assignment. Measured on DataCopy uFileUtils.pas: SrcSize is assigned
            in the try and the handler ends with `exit`, yet its later use was
            flagged.

            Note this is NOT the same as the finally case above, where the
            equivalent edge is deliberate -- a finally block always runs. }
          if ExcAfter >= 0 then Cfg.Blocks[ExcAfter].AddSucc(FollowIdx);
        end; { for -- this child is a handler }
      end; { for }
      Exit(FollowIdx);
    end
    else
    begin
      HdrIdx := Cfg.NewBlock.Index; { finally entry }
      { Normal completion flows try-body -> finally -> follow. We deliberately do
        NOT add an exceptional tryEntry->finally edge: it would route the
        "try-body assignments skipped" state into the normal post-finally exit and
        falsely flag function-result-not-set on routines that set Result in the
        try. FP policy: prefer missing a used-before INSIDE a finally over that FP. }
      if TryAfter >= 0 then Cfg.Blocks[TryAfter].AddSucc(HdrIdx)  { normal completion }
      else Cfg.Blocks[BodyIdx].AddSucc(HdrIdx);                   { try always diverts: keep finally reachable }
      FinAfter := EmitStmt(HdrIdx, FinNode);
      if FinAfter >= 0 then Cfg.Blocks[FinAfter].AddSucc(FollowIdx)
      else Cfg.Blocks[HdrIdx].AddSucc(FollowIdx);
      Exit(FollowIdx);
    end;
  end;

  { ----- with ----- }
  if K = 'with' then
  begin
    { 2.12: `with A, B do` is one node with a field for each target; ChildByField gives the first one only }
    var WithBody: TTSNode := ANode.ChildByField('body');
    for var WithIx: Integer := 0 to ANode.NamedChildCount - 1 do
    begin
      EntityN := ANode.NamedChild(WithIx);
      if (EntityN = WithBody) or EntityN.NodeType.StartsWith('k') or (EntityN.NodeType = 'comment') then Continue;
      Cfg.Blocks[ACur].AddItem(EntityN, WithDepth > 0, True);
      if Cfg.FirstWithTargetOnly then Break;
    end;
    Inc(WithDepth);
    try
      Result := EmitStmt(ACur, WithBody);
    finally
      Dec(WithDepth);
    end;
    Exit;
  end;

  { ----- simple statements ----- }
  if K = 'assignment' then
  begin
    Cfg.Blocks[ACur].AddItem(ANode, WithDepth > 0);
    Exit(ACur);
  end;

  if K = 'raise' then
  begin
    Cfg.Blocks[ACur].AddItem(ANode, WithDepth > 0);
    Cfg.Blocks[ACur].AddSucc(Cfg.ExitIdx);
    Cfg.Blocks[ACur].NoReturn := SwallowDepth = 0; { C14 -- see TCfgBlock.NoReturn }
    Exit(-1);
  end;

  if (K = 'statement') or (K = 'exprCall') or (K = 'exprDot') or (K = 'identifier') then
  begin
    if K      = 'exprCall'  then EntTxt := LowerText(ANode.ChildByField('entity'), Cfg.Src)
    else if K = 'statement' then EntTxt := StatementKeyword(ANode, Cfg.Src) { B9 -- see its header }
    else EntTxt := LowerText(ANode, Cfg.Src);
    Cfg.Blocks[ACur].AddItem(ANode, WithDepth > 0);
    { DivertVia, not a bare edge: every enclosing finally runs before control
      leaves. exit replays them all (depth 0); break/continue replay only those
      opened INSIDE their loop. }
    if EntTxt = 'exit' then
    begin Cfg.Blocks[ACur].AddSucc(DivertVia(Cfg.ExitIdx, 0));
    Exit(-1); end;
    { C14. The RTL `Halt` / `Halt(n)` ends the process and the RTL `Abort`
      raises EAbort: neither falls through. Modelled like `raise` -- an edge to
      Exit marked NoReturn (Halt also EndsProcess). A BARE name is the RTL one
      only when nothing in the unit could redeclare it (BareIsRtl) and no `with`
      could bring a member of that name into scope; otherwise it is an ordinary
      call. `System.SysUtils.Abort` / `SysUtils.Abort` / `System.Halt` are always
      the RTL; `Self.Abort` / `Obj.Abort` never are. }
    var Dotted := DottedCalleeText(ANode, Cfg.Src);
    var IsHalt  := (Dotted = 'system.halt')
                   or ((EntTxt = 'halt') and (WithDepth = 0) and BareIsRtl('halt'));
    var IsAbort := (Dotted = 'system.sysutils.abort') or (Dotted = 'sysutils.abort')
                   or ((EntTxt = 'abort') and (WithDepth = 0) and BareIsRtl('abort'));
    if IsHalt or IsAbort then
    begin
      Cfg.Blocks[ACur].AddSucc(Cfg.ExitIdx);
      { Abort raises, so an empty handler swallows it; Halt raises nothing. }
      Cfg.Blocks[ACur].NoReturn    := IsHalt or (SwallowDepth = 0);
      Cfg.Blocks[ACur].EndsProcess := IsHalt;
      Exit(-1);
    end;
    { 1.56 FA-1 (G-13). A call the caller's oracle knows as never returning (the
      stored noreturn fact) is modelled like Abort: it may raise, so an empty
      handler swallows it. break / continue are words of the language, not calls. }
    if Assigned(NoReturnCall) and (EntTxt <> 'break') and (EntTxt <> 'continue') and NoReturnCall(ANode) then
    begin
      Cfg.Blocks[ACur].AddSucc(Cfg.ExitIdx);
      Cfg.Blocks[ACur].NoReturn := SwallowDepth = 0;
      Exit(-1);
    end;
    if (EntTxt = 'break') and (Loops.Count > 0) then
    begin Cfg.Blocks[ACur].AddSucc(DivertVia(Loops.Peek.BreakIdx, Loops.Peek.FinallyDepth));
    Exit(-1); end;
    if (EntTxt = 'continue') and (Loops.Count > 0) then
    begin Cfg.Blocks[ACur].AddSucc(DivertVia(Loops.Peek.ContinueIdx, Loops.Peek.FinallyDepth));
    Exit(-1); end;
    Exit(ACur);
  end;

  { default: opaque statement, no control change }
  Cfg.Blocks[ACur].AddItem(ANode, WithDepth > 0);
  Result := ACur;
end;

{ TCfgBuilder }

class function TCfgBuilder.Build(const AProc: TTSNode; const ASrc: TBytes; APruneConstLoops: Boolean;
  const ANoReturnCall: TCfgNoReturnCall; ACaseElseExhaustive, AFirstWithTargetOnly: Boolean): TCfg;
var
  St: TBuilderState;
  Body: TTSNode;
  First, Last: Integer;
begin
  Result := TCfg.Create;
  Result.RoutineNode := AProc;
  Result.Src := ASrc;
  Result.PruneConstLoops := APruneConstLoops;
  Result.CaseElseExhaustive := ACaseElseExhaustive;
  Result.FirstWithTargetOnly := AFirstWithTargetOnly;
  if AProc.IsNull then Exit;
  { 1.52 EXTGAPS: a program's MAIN BLOCK (`begin ... end.` of a .dpr) is its own body -- the
    data_flows pass hands the block node itself; every other caller hands a defProc. }
  if AProc.NodeType = 'block' then Body := AProc
  else if AProc.NodeType <> 'defProc' then Exit
  else Body := AProc.ChildByField('body');
  if Body.IsNull then Exit;
  if RoutineHasGotoOrAsm(AProc) then begin Result.Skipped := True;
  Exit; end;

  Result.EntryIdx := Result.NewBlock.Index; { 0 = Entry }
  Result.ExitIdx  := Result.NewBlock.Index; { 1 = Exit }
  St := TBuilderState.Create(Result);
  try
    St.NoReturnCall := ANoReturnCall;
    First := Result.NewBlock.Index;
    Result.Blocks[Result.EntryIdx].AddSucc(First);
    Last := St.EmitStmt(First, Body);
    if Last >= 0 then Result.Blocks[Last].AddSucc(Result.ExitIdx);
  finally
    St.Free;
  end;
  Result.ComputePreds;
end;

end.
