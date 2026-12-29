unit DRagLint.Analysis.DataFlow;

{ Generic monotone data-flow framework (M2). An analysis supplies a lattice
  value type plus Bottom/Boundary/Join/Transfer/Equals and a direction; the
  worklist solver iterates IN/OUT per basic block to a fixpoint. }

interface

uses
  System.Diagnostics,
  System.Generics.Collections,
  DRagLint.Analysis.Cfg;

type
  /// <summary>Iteration direction of a data-flow analysis.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.DataFlow.pas), declaration (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TDefiniteAssignment.Direction (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TFreedState.Direction (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TLiveness.Direction (DRagLint.Analysis.Flow.Lattices.pas) (+13 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFlowDir = (fdForward, fdBackward);

  /// <summary>A monotone data-flow analysis over a CFG.</summary>
  /// <remarks>
  /// TValue is the lattice element (e.g. a variable bitset). `Join`
  /// must be commutative/associative and monotone; `Transfer` monotone. The
  /// solver terminates because the lattice has finite height.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.DataFlow.pas), declaration (DRagLint.Analysis.Flow.Lattices.pas), declaration (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Diagnostics.FlowChecks.TOutAwareLiveness.Create (DRagLint.Diagnostics.FlowChecks.pas) (+19 more)</para>
  /// <para>Used in units: DRagLint.Analysis.DataFlow, DRagLint.Analysis.Flow.Lattices, DRagLint.Diagnostics.FlowChecks, DRagLint.Index.DataFlowFacts, DRagLint.V154.FLOW.Support, DRagLint.V165.DivZeroFlow, DRagLint.V171.HeldFlow, DRagLint.V171.RuleRes, DRagLint.V210.NumFacts, DRagLint.V300.RecordResult</para>
  /// <para>Implemented by: TDefiniteAssignment, TEscape, TFieldsSet, TFreedState, THeldFlow, TLiveness (+4 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IDataFlowAnalysis<TValue> = interface
    /// <summary>Forward (Entry-&gt;Exit) or backward (Exit-&gt;Entry).</summary>
    /// <returns><!-- drag-lint:auto type -->TFlowDir</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Diagnostics.FlowChecks.TOutAwareLiveness.Direction (DRagLint.Diagnostics.FlowChecks.pas)</para>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Direction: TFlowDir;
    /// <summary>The lattice bottom (initial IN/OUT of interior blocks).</summary>
    /// <returns><!-- drag-lint:auto type -->TValue</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Diagnostics.FlowChecks.OpenOnlyBeforeTransferringTry (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TOutAwareLiveness.Bottom (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V300.RecordResult.TRecordResultRun.Look (DRagLint.V300.RecordResult.pas)</para>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Bottom: TValue;
    /// <summary>Value at the boundary block (Entry for forward, Exit for
    /// backward) -- e.g. params assigned-on-entry, or vars live-at-exit.</summary>
    /// <returns><!-- drag-lint:auto type -->TValue</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Diagnostics.FlowChecks.TOutAwareLiveness.Boundary (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V300.RecordResult.TRecordResultRun.Look (DRagLint.V300.RecordResult.pas)</para>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Boundary: TValue;
    /// <summary>Meet of two predecessor/successor contributions.</summary>
    /// <param name="A"><!-- drag-lint:auto type -->const TValue</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TValue</param>
    /// <returns><!-- drag-lint:auto type -->TValue</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TOutAwareLiveness.Join (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V300.RecordResult.TRecordResultRun.Look (DRagLint.V300.RecordResult.pas)</para>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Join(const A, B: TValue): TValue;
    /// <summary>Effect of one block on the in-value.</summary>
    /// <param name="ABlock"><!-- drag-lint:auto type -->const TCfgBlock</param>
    /// <param name="AIn"><!-- drag-lint:auto type -->const TValue</param>
    /// <returns><!-- drag-lint:auto type -->TValue</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Diagnostics.FlowChecks.OpenOnlyBeforeTransferringTry (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.OpenOnlyBeforeTransferringTry.Push (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Step (DRagLint.V154.FLOW.Support.pas), DRagLint.V300.RecordResult.TRecordResultRun.Look (DRagLint.V300.RecordResult.pas)</para>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Transfer(const ABlock: TCfgBlock; const AIn: TValue): TValue;
    /// <summary>Lattice equality (fixpoint test).</summary>
    /// <param name="A"><!-- drag-lint:auto type -->const TValue</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TValue</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas), DRagLint.Diagnostics.FlowChecks.TOutAwareLiveness.Equals (DRagLint.Diagnostics.FlowChecks.pas)</para>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Equals(const A, B: TValue): Boolean;
  end;

  /// <summary>Worklist fixpoint solver over a CFG.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Analysis.Liveness.LiveAtBoundary (DRagLint.Analysis.Liveness.pas), DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine.CheckOutArgLiveness (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Index.DataFlowFacts.TCollector.RunCfg (DRagLint.Index.DataFlowFacts.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Analysis.Liveness, DRagLint.Analysis.OutParams, DRagLint.Diagnostics.FlowChecks, DRagLint.Index.DataFlowFacts, DRagLint.V154.FLOW.Support, DRagLint.V165.DivZeroFlow, DRagLint.V171.RuleRes, DRagLint.V210.NumFacts, DRagLint.V300.RecordResult</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataFlowSolver<TValue> = class
  public
    /// <summary>Solve AAnalysis over ACfg. Returns False (and leaves AIn/AOut
    /// empty) when ACfg.Skipped. Otherwise AIn[b]/AOut[b] hold the per-block
    /// fixpoint values.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->const TCfg</param>
    /// <param name="AAnalysis"><!-- drag-lint:auto type -->const IDataFlowAnalysis&lt;TValue&gt;</param>
    /// <param name="AIn"><!-- drag-lint:auto type -->out TArray&lt;TValue&gt;</param>
    /// <param name="AOut"><!-- drag-lint:auto type -->out TArray&lt;TValue&gt;</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.Liveness.LiveAtBoundary (DRagLint.Analysis.Liveness.pas), DRagLint.Analysis.OutParams.CheckRoutine (DRagLint.Analysis.OutParams.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine.CheckOutArgLiveness (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Index.DataFlowFacts.TCollector.RunCfg (DRagLint.Index.DataFlowFacts.pas) (+6 more)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.TCfg.BlockCount, DRagLint.Analysis.DataFlow.DataFlowRecordSolve, DRagLint.Analysis.DataFlow.DataFlowSweepOrder, DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom, DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary, DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Direction, DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Equals, DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Join, DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Transfer, System.Generics.Collections.TList.GetItem</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 111 lines (full implementation)</para>
    /// <para>Mutates: AIn (out), AOut (out)</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.BlockCount"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.DataFlowRecordSolve"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.DataFlowSweepOrder"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Bottom"/>
    /// <seealso cref="DRagLint.Analysis.DataFlow.IDataFlowAnalysis.Boundary"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Solve(const ACfg: TCfg; const AAnalysis: IDataFlowAnalysis<TValue>;
      out AIn, AOut: TArray<TValue>): Boolean;
  end;

  /// <summary>Worklist counters accumulated across every Solve since process
  /// start, for every lattice instantiation.</summary>
  /// <remarks>
  /// This exists to REFUTE one named hypothesis, not to describe the solver.
  /// INBOX-flowchecker-is-half-of-lint-all measured the two solves at 71.8% of
  /// FlowChecker and proposed seeding the worklist in reverse postorder. That
  /// only pays if blocks are actually RE-visited, so Visits/Blocks is the test.
  /// At ~1.0 the reordering has no iteration to remove and the cost is per-visit
  /// lattice work instead -- which is what TransferSeconds against SolveSeconds
  /// separates. The repo's record on GUESSED flow-perf targets is 100% failure;
  /// this makes the next attempt aimed.
  /// Accumulation is unconditional -- a handful of increments per block visit
  /// and two timestamp reads per Transfer, which walks an AST -- and only the
  /// PRINTING is gated on DRAGLINT_PROFILE. Same rule as FlowPhaseTicks: the
  /// measured code has to be the shipped code.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.DataFlow.pas), DRagLint.Analysis.DataFlow.DataFlowStats (DRagLint.Analysis.DataFlow.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.DataFlow, DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataFlowStats = record
    /// <summary>Solve calls that ran. A Skipped CFG exits before counting.</summary>
    Solves: Int64;
    /// <summary>Sum of BlockCount over those solves -- the denominator.</summary>
    Blocks: Int64;
    /// <summary>Blocks dequeued. Never below Blocks: every block is seeded once.</summary>
    Visits: Int64;
    /// <summary>Re-enqueues caused by a changed lattice value; the seeding pass
    /// is excluded. This is the work an iteration-order change could remove.</summary>
    Reenqueues: Int64;
    /// <summary>Join calls -- one per in-edge per visit.</summary>
    Joins: Int64;
    /// <summary>Transfer calls -- one per visit.</summary>
    Transfers: Int64;
    /// <summary>Equals calls -- one per visit.</summary>
    Comparisons: Int64;
    /// <summary>Highest Visits/BlockCount observed in a single solve.</summary>
    WorstRatio: Double;
    /// <summary>BlockCount of the solve that set WorstRatio.</summary>
    WorstBlocks: Int64;
    /// <summary>Seconds inside Solve.</summary>
    SolveSeconds: Double;
    /// <summary>Seconds inside Transfer. A SUBSET of SolveSeconds.</summary>
    TransferSeconds: Double;
  end;

  /// <summary>The same counters, split by the ANALYSIS that drove the solve.</summary>
  /// <remarks>
  /// The aggregate hides the decision. Four lattices share one solver -- the two
  /// that matter are definite-assignment and escape -- and a fix that memoises a
  /// per-block transfer pays in proportion to THAT lattice's own re-visit ratio,
  /// not the pooled one. An aggregate of 2.388 is consistent with one lattice at
  /// 1.0 and another at 6.0, in which case memoising the first buys nothing.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.DataFlow.pas), DRagLint.Analysis.DataFlow.DataFlowLatticeStats (DRagLint.Analysis.DataFlow.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.DataFlow</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataFlowLatticeStat = record
    /// <summary>Class name of the IDataFlowAnalysis implementation.</summary>
    Name: string;
    /// <summary>Solve calls driven by this analysis.</summary>
    Solves: Int64;
    /// <summary>Sum of BlockCount over them -- the ratio's denominator.</summary>
    Blocks: Int64;
    /// <summary>Blocks dequeued -- the ratio's numerator.</summary>
    Visits: Int64;
    /// <summary>Seconds inside Solve for this analysis.</summary>
    SolveSeconds: Double;
    /// <summary>Seconds inside Transfer for this analysis.</summary>
    TransferSeconds: Double;
  end;

/// <summary>Snapshot of the solver counters accumulated since process start.</summary>
/// <returns>A copy. The counters keep accumulating after the call.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DataFlowStats: TDataFlowStats;

/// <summary>The per-analysis split of the same counters, heaviest first.</summary>
/// <returns>One entry per IDataFlowAnalysis class that has run, sorted by
/// SolveSeconds descending. Empty before the first solve.</returns>
function DataFlowLatticeStats: TArray<TDataFlowLatticeStat>;

/// <summary>Fold one finished Solve into the process-wide counters.</summary>
/// <param name="AName">Class name of the analysis that drove the solve.</param>
/// <param name="ABlocks">BlockCount of the CFG just solved.</param>
/// <param name="AVisits">Blocks dequeued during that solve.</param>
/// <param name="AReenqueues">Re-enqueues caused by a changed lattice value.</param>
/// <param name="AJoins">Join calls made.</param>
/// <param name="ATransfers">Transfer calls made.</param>
/// <param name="AComparisons">Equals calls made.</param>
/// <param name="ASolveTicks">Stopwatch ticks spent in Solve.</param>
/// <param name="ATransferTicks">Stopwatch ticks spent inside Transfer.</param>
/// <remarks>
/// DECLARED HERE, NOT IN THE IMPLEMENTATION, AND THAT IS LOAD-BEARING. Solve is
/// a method of a PARAMETERIZED type declared in the interface section, so the
/// compiler forbids it touching an implementation-section symbol (E2506 --
/// "must not use local symbol"). Accumulating straight into the counter
/// variables therefore does not compile, however natural it looks. The counters
/// stay private to the implementation and this is their one door.
/// Not thread-safe, and deliberately so -- see the counter block's remarks.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.DataFlow.TDataFlowSolver.Solve (DRagLint.Analysis.DataFlow.pas)</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure DataFlowRecordSolve(const AName: string; ABlocks, AVisits, AReenqueues,  // dl:ok unused-public-symbol@dfbd -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: same E2506 rule as DataFlowSweepOrder (see this declaration's remarks); the generic Solve is its only caller
  AJoins, ATransfers, AComparisons, ASolveTicks, ATransferTicks: Int64);

/// <summary>The order TDataFlowSolver.Solve sweeps the blocks in: reverse postorder of a depth-first
/// walk from the boundary block along the flow direction, then every block that walk did not reach (in
/// index order, each followed by what it alone reaches, again in reverse postorder).</summary>
/// <param name="ACfg">The CFG to order; must not be nil.</param>
/// <param name="AForward">True: walk from EntryIdx along Succ; False: from ExitIdx along Pred.</param>
/// <returns>A permutation of 0 .. ACfg.BlockCount - 1.</returns>
/// <remarks>
/// 1.69 PERF-DATAFLOW. In this order every block's forward-edge predecessors come before it, so one
/// sweep carries a change through the whole acyclic part and only back edges cost another sweep. The
/// FIFO queue it replaces re-visited each nested join of an N-arm else-if chain once per arm (O(N^2):
/// DRagLint.CLI.ParseArgs made 377k visits on 1123 blocks).
/// ORDER INDEPENDENCE (1.69 PERF-DATAFLOW3): the order decides how many visits a solve takes, never its
/// answer. A monotone analysis has one least fixpoint whatever the visit order, and the index-time
/// analysis TTaintReach (DRagLint.Index.DataFlowFacts, the data_flows rows) is kept monotone and
/// order-free: its per-routine DF_ROW_CAP keeps rows by source position, not by the first-visit token
/// numbering, and a state-dependent gate adds to MAY only. DLTester area v169perfdataflow (D1-D4) indexes
/// the same sources under every TDataFlowSweep and asserts identical data_flows. An analysis that cannot
/// pass that test must not be solved here. The unit stays hashed by the extractor version guard.
/// Iterative (an explicit stack), so a deep CFG cannot overflow the call stack. Declared in the interface
/// for the same E2506 reason as DataFlowRecordSolve.
/// </remarks>
function DataFlowSweepOrder(const ACfg: TCfg; AForward: Boolean): TArray<Integer>;  // dl:ok unused-public-symbol@fdbb -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: called only by the generic TDataFlowSolver.Solve, which E2506 forbids from touching an implementation-section routine; the interface is its only possible home

type
  /// <summary>Which permutation DataFlowSweepOrder hands the solver: the production reverse postorder, or
  /// one of two test orders that prove an analysis's answer does not depend on the visit order.</summary>
  /// <remarks>
  /// 1.69 PERF-DATAFLOW3. dsIndexOrder sweeps 0 .. N - 1, dsReverseIndexOrder N - 1 .. 0 (the
  /// adversarial order: on a forward analysis most blocks are met before their predecessors).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.DataFlow.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataFlowSweep = (dsReversePostorder, dsIndexOrder, dsReverseIndexOrder);  // dl:ok unused-enum-value@34ae -- REVIEWED 2026-12-15 v169 INT-ROLL6: a test order: DLTester v169perfdataflow sets it through GDataFlowSweep, DataFlowSweepOrder reaches it as its else case

var
  /// <summary>TEST SEAM: the sweep order every TDataFlowSolver.Solve uses. Production never writes it
  /// (dsReversePostorder).</summary>
  /// <remarks>1.69 PERF-DATAFLOW3: DLTester area v169perfdataflow indexes one fixture under all three
  /// orders and asserts identical data_flows rows -- the visit order must not reach the index. Not
  /// thread-safe: set it only while no solve runs.</remarks>
  GDataFlowSweep: TDataFlowSweep = dsReversePostorder;  // dl:ok mutable-global-variable@36c8 -- REVIEWED 2026-12-15 v169 PERF-DATAFLOW3: a white-box test seam (DLTester sets it, DataFlowSweepOrder reads it); production never writes it

implementation

{ SOLVER COUNTERS. Unit-level, so every TDataFlowSolver<T> instantiation
  accumulates into the SAME totals -- which is the point: the two dominant
  phases are different instantiations of one algorithm, and the question is
  about the algorithm. Plain Inc, not Interlocked: lint-all is single-threaded
  (no TParallel/TTask anywhere on that path), and a torn count would be a
  measurement bug, not a correctness one. }
type
  TLatticeBucket = record
    Name: string;
    Solves, Blocks, Visits, SolveTicks, TransferTicks: Int64;
  end;

var
  GBuckets: TArray<TLatticeBucket>;
  GSolves, GBlocks, GVisits, GReenq: Int64;
  GJoins, GTransfers, GComparisons: Int64;
  GSolveTicks, GTransferTicks: Int64;
  GWorstRatio: Double;
  GWorstBlocks: Int64;
  GStatsLock  : TObject; { 1.71 PARWALK: the indexer's extraction workers solve in parallel }

function DataFlowStats: TDataFlowStats;
begin
  Result.Solves      := GSolves;
  Result.Blocks      := GBlocks;
  Result.Visits      := GVisits;
  Result.Reenqueues  := GReenq;
  Result.Joins       := GJoins;
  Result.Transfers   := GTransfers;
  Result.Comparisons := GComparisons;
  Result.WorstRatio  := GWorstRatio;
  Result.WorstBlocks := GWorstBlocks;
  Result.SolveSeconds    := GSolveTicks    / TStopwatch.Frequency;
  Result.TransferSeconds := GTransferTicks / TStopwatch.Frequency;
end;

function DataFlowLatticeStats: TArray<TDataFlowLatticeStat>;
var I, J: Integer; T: TDataFlowLatticeStat;
begin
  SetLength(Result, Length(GBuckets));
  for I := 0 to High(GBuckets) do
  begin
    Result[I].Name            := GBuckets[I].Name;
    Result[I].Solves          := GBuckets[I].Solves;
    Result[I].Blocks          := GBuckets[I].Blocks;
    Result[I].Visits          := GBuckets[I].Visits;
    Result[I].SolveSeconds    := GBuckets[I].SolveTicks    / TStopwatch.Frequency;
    Result[I].TransferSeconds := GBuckets[I].TransferTicks / TStopwatch.Frequency;
  end;
  { Insertion sort, descending by cost. A handful of lattices exist, so the
    simplest correct thing beats reaching for a comparer. }
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J].SolveSeconds < T.SolveSeconds) do
    begin Result[J + 1] := Result[J];
    Dec(J); end;
    Result[J + 1] := T;
  end;
end;

procedure DataFlowRecordSolve(const AName: string; ABlocks, AVisits, AReenqueues,  // dl:ok too-many-parameters@b6bf -- measured 9 parameters (max 7); the solver's in/out state, grouping it into a record is outside the mechanical SLZ batch -- SLZ-S10 2026-11-22
  AJoins, ATransfers, AComparisons, ASolveTicks, ATransferTicks: Int64);
var I, K: Integer;
begin
  TMonitor.Enter(GStatsLock);
  try
  K := -1;
  for I := 0 to High(GBuckets) do
    if GBuckets[I].Name = AName then begin K := I;
    Break; end;
  if K < 0 then
  begin
    K := Length(GBuckets);
    SetLength(GBuckets, K + 1);
    GBuckets[K].Name := AName;
  end;
  Inc(GBuckets[K].Solves);
  Inc(GBuckets[K].Blocks, ABlocks);
  Inc(GBuckets[K].Visits, AVisits);
  Inc(GBuckets[K].SolveTicks, ASolveTicks);
  Inc(GBuckets[K].TransferTicks, ATransferTicks);
  Inc(GSolves);
  Inc(GBlocks, ABlocks);
  Inc(GVisits, AVisits);
  Inc(GReenq, AReenqueues);
  Inc(GJoins, AJoins);
  Inc(GTransfers, ATransfers);
  Inc(GComparisons, AComparisons);
  Inc(GSolveTicks, ASolveTicks);
  Inc(GTransferTicks, ATransferTicks);
  { WorstRatio is tracked per SOLVE, not derived from the totals: an aggregate
    near 1.00 can still hide a handful of pathological routines, and if it does
    then THOSE are the target rather than the iteration order. }
  if (ABlocks > 0) and (AVisits / ABlocks > GWorstRatio) then
  begin GWorstRatio := AVisits / ABlocks;
  GWorstBlocks := ABlocks; end;
  finally
    TMonitor.Exit(GStatsLock);
  end;
end;

function DataFlowSweepOrder(const ACfg: TCfg; AForward: Boolean): TArray<Integer>;
var
  N, R, Root, Top, B, S, Filled: Integer;
  Seen: TArray<Boolean>;
  StackB, StackI: TArray<Integer>;
  Post: TArray<Integer>;
  PostN: Integer;
  Adj: TList<Integer>;
begin
  N:= ACfg.BlockCount;
  SetLength(Result, N);
  if GDataFlowSweep <> dsReversePostorder then
  begin
    for B:= 0 to N - 1 do
      Result[B]:= if GDataFlowSweep = dsIndexOrder then B else N - 1 - B;
    Exit;
  end;
  SetLength(Seen, N);
  SetLength(StackB, N);
  SetLength(StackI, N);
  SetLength(Post, N);
  Filled:= 0;
  for R:= -1 to N - 1 do
  begin
    { R = -1 is the boundary block; then every block not reached yet, in index order }
    Root:= if R < 0 then (if AForward then ACfg.EntryIdx else ACfg.ExitIdx) else R;
    if (Root < 0) or (Root >= N) or Seen[Root] then Continue;
    { Top and PostN stay below N: Seen admits each block to the stack, and so to Post, at most once }
    PostN:= 0;  // dl:ok index-possibly-out-of-range@74b1 -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: Post has N slots and Seen admits each block once, so PostN < N at every write
    Top:= 0;  // dl:ok index-possibly-out-of-range@a5a3 -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: StackB / StackI have N slots and Seen pushes each block once, so Top < N
    StackB[0]:= Root;
    StackI[0]:= 0;
    Seen[Root]:= True;
    while Top >= 0 do
    begin
      B:= StackB[Top];
      Adj:= if AForward then ACfg.Blocks[B].Succ else ACfg.Blocks[B].Pred;
      if StackI[Top] < Adj.Count then
      begin
        S:= Adj[StackI[Top]];
        Inc(StackI[Top]);
        if (S >= 0) and (S < N) and not Seen[S] then
        begin
          Seen[S]:= True;
          Inc(Top);  // dl:ok index-possibly-out-of-range@f820 -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: S was not Seen, so this is its one push; at most N blocks are ever on the stack
          StackB[Top]:= S;
          StackI[Top]:= 0;
        end;
      end
      else
      begin
        Post[PostN]:= B;
        Inc(PostN);
        Dec(Top);
      end;
    end;
    { this tree's reverse postorder goes after every earlier tree's }
    for B:= PostN - 1 downto 0 do
    begin
      Result[Filled]:= Post[B];
      Inc(Filled);
    end;
  end;
end;

class function TDataFlowSolver<TValue>.Solve(const ACfg: TCfg;
  const AAnalysis: IDataFlowAnalysis<TValue>; out AIn, AOut: TArray<TValue>): Boolean;
var
  N, B, P, I, R, Pending: Integer;
  Order: TArray<Integer>;
  InQueue: TArray<Boolean>;
  Acc, NewVal: TValue;
  Fwd: Boolean;
  Boundary: Integer;
  Adj: TList<Integer>;
  T0, TX, LocalVisits, LocalJoins, LocalReenq, LocalTransferTicks: Int64;
  LocalTransfers, LocalEquals: Int64;
  LatticeName: string;
  Keep: IDataFlowAnalysis<TValue>;
begin
  { 2.6 KNOWN26: a const interface parameter takes no reference, so an analysis created in the argument list
    (Solve(Cfg, TLiveness.Create(..), ..)) was never freed: one lattice leaked per solved routine. }
  Keep := AAnalysis;
  AIn := nil;
  AOut := nil;
  if ACfg.Skipped then Exit(False);
  T0 := TStopwatch.GetTimeStamp;
  LocalVisits := 0;
  LocalJoins := 0;
  LocalReenq := 0;
  LocalTransferTicks := 0;
  LocalTransfers := 0;
  LocalEquals := 0;
  { Interface-to-object cast: the lattices are all TInterfacedObject descendants,
    and this is the only way to tell them apart without threading a tag through
    every call site. Once per solve, never per visit. }
  LatticeName := (Keep as TObject).ClassName;
  N := ACfg.BlockCount;
  SetLength(AIn, N);
  SetLength(AOut, N);
  SetLength(InQueue, N);
  Fwd := AAnalysis.Direction = fdForward;
  Boundary := if Fwd then ACfg.EntryIdx else ACfg.ExitIdx;
  for B := 0 to N - 1 do begin AIn[B] := AAnalysis.Bottom;
  AOut[B] := AAnalysis.Bottom; end;

  { 1.69 PERF-DATAFLOW: sweep the blocks in DataFlowSweepOrder until none is pending (a FIFO queue
    here was O(N^2) visits on a long else-if chain in a loop). InQueue = pending. }
  Order := DataFlowSweepOrder(ACfg, Fwd);
  Pending := N;
  R := 0;  // dl:ok index-possibly-out-of-range@2bc1 -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: R starts at 0 and only ever becomes (R + 1) mod N, so it stays in 0 .. N - 1 (the loop runs only while Pending > 0, i.e. N > 0)
  try
    for B := 0 to N - 1 do InQueue[B] := True;
    { one cursor that wraps: a back edge's target is met on the next lap, so this is the repeated sweep }
    while Pending > 0 do
    begin
      B := Order[R];  // dl:ok index-possibly-out-of-range@8805 -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: Order is a permutation of 0 .. N - 1 (DataFlowSweepOrder), so B indexes every per-block array
      R := (R + 1) mod N;
      if not InQueue[B] then Continue;
      InQueue[B] := False;
      Dec(Pending);
      Inc(LocalVisits);
      { gather predecessors (forward) or successors (backward) }
      if Fwd then Adj := ACfg.Blocks[B].Pred else Adj := ACfg.Blocks[B].Succ;  // dl:ok ifthen-to-if-expression@ca8f -- fixer d8ebefa10 declines this site (a shape dcc rejects as an if-expression, e.g. TValue / array branches); hand rewrite deferred -- SLZ-S10 2026-11-22
      if B = Boundary then Acc := AAnalysis.Boundary  // dl:ok ifthen-to-if-expression@a880 -- fixer d8ebefa10 declines this site (a shape dcc rejects as an if-expression, e.g. TValue / array branches); hand rewrite deferred -- SLZ-S10 2026-11-22
      else Acc := AAnalysis.Bottom;
      for I := 0 to Adj.Count - 1 do
      begin
        P := Adj[I];  // dl:ok index-possibly-out-of-range@49d2 -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: a CFG edge list holds block indexes only (TCfgBuilder), so P is in 0 .. N - 1; pre-existing line, reached by the rule now the loop around it changed
        Inc(LocalJoins);
        if Fwd then Acc := AAnalysis.Join(Acc, AOut[P])  // dl:ok ifthen-to-if-expression@21e5 -- fixer d8ebefa10 declines this site (a shape dcc rejects as an if-expression, e.g. TValue / array branches); hand rewrite deferred -- SLZ-S10 2026-11-22
        else Acc := AAnalysis.Join(Acc, AIn[P]);
      end;
      if Fwd then
      begin
        AIn[B] := Acc;
        TX := TStopwatch.GetTimeStamp;
        NewVal := AAnalysis.Transfer(ACfg.Blocks[B], AIn[B]);
        Inc(LocalTransferTicks, TStopwatch.GetTimeStamp - TX);
        Inc(LocalTransfers);
        Inc(LocalEquals);
        if not AAnalysis.Equals(NewVal, AOut[B]) then
        begin
          AOut[B] := NewVal;
          for I := 0 to ACfg.Blocks[B].Succ.Count - 1 do
            if not InQueue[ACfg.Blocks[B].Succ[I]] then
            begin InQueue[ACfg.Blocks[B].Succ[I]] := True;
            Inc(Pending);
            Inc(LocalReenq); end;
        end;
      end
      else
      begin
        AOut[B] := Acc;
        TX := TStopwatch.GetTimeStamp;
        NewVal := AAnalysis.Transfer(ACfg.Blocks[B], AOut[B]);
        Inc(LocalTransferTicks, TStopwatch.GetTimeStamp - TX);
        Inc(LocalTransfers);
        Inc(LocalEquals);
        if not AAnalysis.Equals(NewVal, AIn[B]) then
        begin
          AIn[B] := NewVal;
          for I := 0 to ACfg.Blocks[B].Pred.Count - 1 do
            if not InQueue[ACfg.Blocks[B].Pred[I]] then
            begin InQueue[ACfg.Blocks[B].Pred[I]] := True;
            Inc(Pending);
            Inc(LocalReenq); end;
        end;
      end;
    end;
    Result := True;
  finally
    { In the finally, so an exception mid-solve still records the work done. }
    DataFlowRecordSolve(LatticeName, N, LocalVisits, LocalReenq, LocalJoins,
      LocalTransfers, LocalEquals, TStopwatch.GetTimeStamp - T0, LocalTransferTicks);
  end;
end;

initialization
  GStatsLock:= TObject.Create;

finalization
  GStatsLock.Free;

end.
