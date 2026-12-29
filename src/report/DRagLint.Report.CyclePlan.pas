unit DRagLint.Report.CyclePlan;  // dl:ok unit-too-large@252c -- one self-contained pipeline (plan, materialise, predict, render) whose ~15 record types are private to it; a split would publish them all for no second caller

// ---------------------------------------------------------------------------
// `drag-lint cycles --plan` -- the circular-dependency refactoring playbook.
//
// Written for the CHEAPEST reader: a model with no project context and no
// index access must be able to follow it to a compiling tree whose `cycles`
// report matches the playbook's own prediction
// (docs\INBOX-test-cycle-playbook-followability-haiku-flash.md). The old
// playbook said "extract the shared contract into a leaf unit"; Haiku moved a
// CLASS declaration without its method bodies (E2065 x5) and was then told the
// cycle "should be gone" when a legal implementation-only cycle remained.
//
// So every step here is concrete: the kind of each symbol and the recipe for
// that kind, exact line ranges, the full text of every new unit, the current
// and the replacement text of every edited line, a per-unit decision on the
// old uses entry, a DONE definition, and a checklist that ends in the exact
// output `cycles` must print afterwards -- computed by replaying the plan on
// the unit graph, not promised.
// ---------------------------------------------------------------------------

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections, System.JSON,
  DRagLint.Core.Interfaces, DRagLint.Core.Model;  // dl:unit DRagLint.Core.Model accepted -- the shared refusal wording constants (REFUSAL_USES_IN_INCLUDE) live in Core.Model by design

const
  /// <summary>Tag `cycles` prints after a group that has interface coupling.
  /// Shared with DoCycles so the playbook's predicted output cannot drift
  /// from what the report really prints.</summary>
  CCycleTagInterface = '(has interface coupling -- widest recompile blast radius)';
  /// <summary>Tag `cycles` prints after an implementation-only group.</summary>
  CCycleTagImplOnly = '(implementation-only -- legal, lower impact)';
  /// <summary>Hint line `cycles` prints after the groups when neither
  /// --edges nor --causes was given.</summary>
  CCycleEdgesHint = '  (add --edges for the uses lines, --causes for the symbols to refactor)';
  /// <summary>What `cycles` prints for an acyclic unit graph.</summary>
  CCycleNone = 'No circular unit dependencies found.';
  /// <summary>First line of a non-empty report; the argument is the group count.</summary>
  CCycleCountFmt = '%d circular unit group(s) found:';
  /// <summary>One group line: size, members joined by ' &lt;-&gt; ', tag.</summary>
  CCycleGroupFmt = '  [%d units] %s   %s';
  /// <summary>2.2 CYCTAG: the heading `cycles` prints before the groups made only of conditional library copies.</summary>
  CCycleCopyHeading = 'library-copy cycles (not fixable here):';
  /// <summary>2.2 CYCTAG: the first line of a report that holds library-copy groups; the arguments are the project
  /// and the copy-only group counts.</summary>
  CCycleCountCopyFmt = '%d circular unit group(s) found (plus %d library-copy group(s)):';
  /// <summary>2.2 CYCTAG2: the suffix `cycles --plan` puts on the heading of a copy-only group.</summary>
  CCyclePlanCopyTag = '   (library-copy cycle -- not fixable here)';
  /// <summary>2.2 CYCTAG2: the line `cycles --plan` prints under its introduction when the index holds copy-only groups;
  /// the arguments are the project and the copy-only group counts.</summary>
  CCyclePlanCountFmt = 'Groups: %d project cycle(s), %d library-copy cycle(s) (not fixable here).';

type
  /// <summary>A read-through memo of the three store reads the `cycles` planners repeat per unit: the
  /// symbols of a file, the references from a file and the symbols of an exact name.</summary>
  /// <remarks>
  /// Lane 150 CY3 (150-CAUSES-SPEED): `cycles --causes --format json` runs three planners over one group
  /// (the edge surfaces, the fix hints, the hub-surface hook) and each asked the store again for the same
  /// files (Loader's 78-unit group: 3 loads of every unit). Built over ONE store -- the project index the
  /// planners read -- for ONE run: the index does not change during it. Every answer is the array that
  /// store returned the first time, SHARED with every later caller: callers read it and never write into
  /// it. Not thread-safe. NewCycleReadMemo makes one; TCycleGraph.Reads carries it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.NewCycleReadMemo (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: DRagLint.Report.CyclePlan</para>
  /// <para>Implemented by: TCycleReadMemo</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ICycleReadMemo = interface
    ['{6E2B4C1A-3F57-4D8E-9A21-7C0B5D3E8F14}']
    /// <summary>ISymbolStore.FindSymbolsByFile, memoised by the path text.</summary>
    /// <param name="pPath">The file path, as the caller would pass it to the store.</param>
    /// <returns>The store's rows (shared; read only).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Report.CyclePlan.CycleSymbolsByFile (DRagLint.Report.CyclePlan.pas)</para>
    /// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.RefsFromFile"/>
    /// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByExactName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SymbolsByFile(const pPath: string): TArray<TSymbol>;
    /// <summary>ISymbolStore.GetReferencesFromFile, memoised by file id.</summary>
    /// <param name="pFid">The file id.</param>
    /// <returns>The store's rows (shared; read only).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Report.CyclePlan.CycleRefsFromFile (DRagLint.Report.CyclePlan.pas)</para>
    /// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByExactName"/>
    /// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RefsFromFile(pFid: Int64): TArray<TReference>;
    /// <summary>ISymbolStore.FindSymbolsByExactName, memoised by the name text (case kept: the store's
    /// exact pass is case-sensitive).</summary>
    /// <param name="pName">The name, as the caller would pass it to the store.</param>
    /// <returns>The store's rows (shared; read only).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Report.CyclePlan.CycleSymbolsByExactName (DRagLint.Report.CyclePlan.pas)</para>
    /// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.RefsFromFile"/>
    /// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SymbolsByExactName(const pName: string): TArray<TSymbol>;
  end;
  /// <summary>The unit-uses graph DoCycles already built, handed to the
  /// playbook renderer.</summary>
  /// <remarks>
  /// Every dictionary is keyed by the LOWER-CASE unit stem (file name
  /// without extension) and is owned by the caller; the renderer only reads
  /// them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.CycleFix.pas), [drag-lint]declaration (DRagLint.Report.CycleHub.pas), [drag-lint]declaration (DRagLint.Report.CycleHubSurface.pas), [drag-lint]declaration (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.CLI.CycleFix.CycleToJson (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.HubSurfaceFixHook (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.IntfEdgeCount (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.R3DefaultGroup (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.R3Predicted (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.R3View (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.RunAll (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.RunAllSelected (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.RunCycleFix (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.RunCycleFixGroups (DRagLint.CLI.CycleFix.pas),
  /// [drag-lint]DRagLint.CLI.CycleFix.RunHubSurfaceFix (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas), [drag-lint]DRagLint.Report.CycleHub.AnalyseCycleHubs (DRagLint.Report.CycleHub.pas), [drag-lint]DRagLint.Report.CycleHub.TGroupFacts.Create (DRagLint.Report.CycleHub.pas), [drag-lint]DRagLint.Report.CycleHubSurface.HubSurfaceCutEdges (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.HubSurfaceFixJson (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.HubSurfaceGroupLines (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.HubSurfaceRewrite (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.RunHubSurface (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.Create (DRagLint.Report.CycleHubSurface.pas),
  /// [drag-lint]DRagLint.Report.CyclePlan.AddCycleEdgeSurfaces (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.BuildCycleGraph (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.ComputeInterfaceSccs (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.ComputeSccs/1 (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.CycleRefsFromFile (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.CycleSymbolsByExactName (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.CycleSymbolsByFile (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.FreeCycleGraph (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.RenderCyclePlaybook (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.Create (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.VisitCyclePlans (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.CycleFix, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.Report.CycleHub, [drag-lint]DRagLint.Report.CycleHubSurface, [drag-lint]DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCycleGraph = record
    /// <summary>Unit stem -> stems it uses, from either uses clause.</summary>
    Adj: TDictionary<string, TList<string>>;
    /// <summary>Holds the key 'a-&gt;b' when a names b in its INTERFACE uses.</summary>
    IntfEdges: TDictionary<string, Boolean>;
    /// <summary>Unit stem -> source path.</summary>
    UnitFile: TDictionary<string, string>;
    /// <summary>Unit stem -> file id in the index.</summary>
    UnitFid: TDictionary<string, Int64>;
    /// <summary>Optional read memo the planners of one run share (NewCycleReadMemo over the same store
    /// they read); nil -- the default of every graph BuildCycleGraph returns -- sends every read to the
    /// store. Reference-counted: FreeCycleGraph leaves it to the record's lifetime.</summary>
    Reads: ICycleReadMemo;
  end;
  /// <summary>One reason a cycle's plan cannot be applied mechanically.</summary>
  /// <remarks>
  /// Kind is one of the strings of the 2026-10-10 contract 4.4:
  /// manual-edit, blocked-symbol, unresolved-edge, directive, leaf-uses-cycle,
  /// qualified-ref, class-ctor, base-class, outside-roots; R1 (E18 T5) adds
  /// signature-in-cycle, signature-unknown, routine-not-called, init-order, finalization-order,
  /// duplicate-identifier, edge-still-used, overloaded-routine, unsupported-directive; R2 (E18 T6) adds
  /// member-write, construction, class-method, class-ref, type-decl, type-cast, other-ref,
  /// multiple-classes (several class names and no `is` / `as` operand; PlanMemberInterface),
  /// member-unsupported, no-iinterface, ref-counted, receiver-unknown,
  /// cast-unseen, with-member, ancestry-unknown, type-unresolved, unresolved-qualified-type, exception-semantics (and reuses leaf-uses-cycle,
  /// qualified-ref, name-shadowed, duplicate-identifier, edge-still-used, manual-edit); coupling-remains (lane cyc4: mutual leaves that
  /// cannot merge, or a prediction that keeps the interface coupling); ctor-inversion-surface (B8: a class a consumer
  /// constructs, whose constructor inversion is outside its closed whitelist; the reason names the line). Line is 0 when the
  /// refusal has no single line (an edge, a unit).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.CycleFix.AnchorRefusal (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.CheckAnchors (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.MakeRefusal (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.MechanisabilityGate (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.StaleRefusals (DRagLint.CLI.CycleFix.pas) (+17 more)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRefusal = record
    Kind    : string;
    Symbol  : string;
    FilePath: string;
    Reason  : string;
    Line    : Integer;
  end;

  /// <summary>One symbol a plan moves into a leaf unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Report.CyclePlan.TCyclePlanner.BuildView (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPlanMove = record
    /// <summary>Declared name.</summary>
    Symbol: string;
    /// <summary>Declaration keyword (record, class, type, ...) or the symbol kind.</summary>
    Kind: string;
    /// <summary>decl, with-bodies, base or blocked.</summary>
    Recipe: string;
    /// <summary>Source file as indexed.</summary>
    FromFile: string;
    /// <summary>Receiving leaf unit; '' when none is named.</summary>
    ToUnit: string;
    /// <summary>First declaration line, as indexed.</summary>
    First: Integer;
    /// <summary>Last declaration line, as indexed.</summary>
    Last: Integer;
  end;

  /// <summary>One decision on a uses entry.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Report.CyclePlan.TCyclePlanner.BuildView (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPlanUse = record
    /// <summary>File whose uses clause is judged.</summary>
    FilePath: string;
    /// <summary>The entry's unit name.</summary>
    UnitName: string;
    /// <summary>interface or implementation.</summary>
    Section: string;
    /// <summary>move, remove or keep.</summary>
    Action: string;
  end;

  /// <summary>A unit file the plan creates.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas) ?, DRagLint.CLI.CycleFix.OtherProjectNote (DRagLint.CLI.CycleFix.pas) ?, DRagLint.CLI.CycleFix.R3View (DRagLint.CLI.CycleFix.pas) ?, DRagLint.Report.CyclePlan.TCyclePlanner.BuildView (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPlanNewUnit = record
    /// <summary>Unit name.</summary>
    UnitName: string;
    /// <summary>Target file path.</summary>
    Path: string;
    /// <summary>The unit's full text, one string per line (no line terminators).</summary>
    Text: TArray<string>;
  end;

  /// <summary>One edit of an existing file.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Report.CyclePlan.TCyclePlanner.BuildView (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Report.CyclePlan.TCyclePlanner.BuildView.AddEdits (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPlanEdit = record
    /// <summary>The edited file.</summary>
    FilePath: string;
    /// <summary>delete, insert, replace or manual.</summary>
    Kind: string;
    /// <summary>First line, as indexed.</summary>
    First: Integer;
    /// <summary>Last line, as indexed.</summary>
    Last: Integer;
    /// <summary>delete/replace: the lines First..Last as the planner read them (the playbook's "Current text"); else empty.</summary>
    CurrentLines: TArray<string>;
    /// <summary>replace/insert: the lines that go in; else empty.</summary>
    NewLines: TArray<string>;
    /// <summary>insert: the full text of line First, the line the lines go after; else ''.</summary>
    AnchorText: string;
  end;

  /// <summary>A plan for one circular group as plain data, for the `cycles --fix` front end.</summary>
  /// <remarks>
  /// Built by VisitCyclePlans from the planner's TCycleFixPlan; it owns nothing.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]declaration (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.AddApplyLines (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.AddGroupLines (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.AddRefusedLines (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.ApplyGroup (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.ApplyTestBreak (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.BaselineGroupRefusals (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.BreakLine (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.BrokenLines (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.CheckAnchors (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.CheckInsertedText (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.CompileAfter (DRagLint.CLI.CycleFix.pas) ?,
  /// [drag-lint]DRagLint.CLI.CycleFix.CycleToJson (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.HasEditOf (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.LeafOf (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.MechanisabilityGate (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.OtherProjectNote (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.PlanFiles (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.R3View (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.ReindexTargetProblem (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.RerunAfterReindex (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.CycleFix.RunCycleFixGroups (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.RunRepairProbe (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.StageFor (DRagLint.CLI.CycleFix.pas) ?,
  /// [drag-lint]DRagLint.CLI.CycleFix.StageShadow (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.StaleRefusals (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.ToTextEdits (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.TryRepair (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.VerifyAfter (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.VerifyAfterCore (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.WriteAll (DRagLint.CLI.CycleFix.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BuildView (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.CycleFix, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCyclePlanView = record
    /// <summary>1-based group index (DoCycles order).</summary>
    CycleIndex: Integer;
    /// <summary>The group's unit stems.</summary>
    Units: TArray<string>;
    /// <summary>True when an interface uses edge is part of the group.</summary>
    HasIntf: Boolean;
    /// <summary>'A' for an interface-coupled group, 'B' for an implementation-only one.</summary>
    Part: Char;
    /// <summary>True when the planner found no refusal.</summary>
    Mechanical: Boolean;
    /// <summary>The planner's refusals.</summary>
    Refusals: TArray<TRefusal>;
    /// <summary>Symbols moved.</summary>
    Moves: TArray<TPlanMove>;
    /// <summary>Uses-entry decisions.</summary>
    UseDecisions: TArray<TPlanUse>;
    /// <summary>Units created.</summary>
    NewUnits: TArray<TPlanNewUnit>;
    /// <summary>Every edit of an existing file, the .dpr and .dproj included.</summary>
    Edits: TArray<TPlanEdit>;
    /// <summary>Paths of every file the plan edits (the .dproj when it is edited).</summary>
    TouchedPaths: TArray<string>;
    /// <summary>move-globals, routine-inversion, member-interface or ''.</summary>
    Recipe: string;
    /// <summary>The cut edge as 'from->to' (Part B), else ''.</summary>
    Edge: string;
    /// <summary>The expected `cycles` output after the plan, one line per #10.</summary>
    Predicted: string;
    /// <summary>member-interface / routine-inversion: the unit that receives the interface or the
    /// pointer declarations (a new `*.Untangle` leaf or an existing unit); else ''.</summary>
    InversionUnit: string;
    /// <summary>member-interface: the extracted interface's name (the first, on an edge through
    /// several classes); else ''.</summary>
    IfaceName: string;
    /// <summary>member-interface: the ancestor a receiver that does not implement IInterface is
    /// cast through, for IfaceName ('' when no line needs a cast); else ''.</summary>
    CastAncestor: string;
    /// <summary>member-interface: every extracted interface's name; else empty.</summary>
    IfaceNames: TArray<string>;
    /// <summary>member-interface: the cast ancestor of each of IfaceNames, parallel to it; else empty.</summary>
    CastAncestors: TArray<string>;
    /// <summary>routine-inversion: the procedural type `T&lt;Routine&gt;Ptr`; else ''.</summary>
    PtrType: string;
    /// <summary>routine-inversion: the variable `&lt;Routine&gt;Ptr`; else ''.</summary>
    PtrVar: string;
    /// <summary>routine-inversion: the type declaration as the plan emits it (no indent), built
    /// from the routine's signature verbatim; else ''.</summary>
    PtrTypeDecl: string;
  end;

  /// <summary>One edge a `Fix it` block names, as the planner weighed it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.AddCycleFixHints.EdgeJson (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.FixHintOf (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.FixHintOf.EdgeOf (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.RenderFixIt.EdgeText (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFixEdge = record
    /// <summary>The using unit's stem.</summary>
    FromUnit: string;
    /// <summary>The used unit's stem.</summary>
    ToUnit: string;
    /// <summary>move-globals, routine-inversion or member-interface.</summary>
    Recipe: string;
    /// <summary>True for the edge `cycles --fix` cuts (the planner's CutEdge).</summary>
    Chosen: Boolean;
    /// <summary>152c INT3b: a routine-inversion edge whose steps are the metaclass hand-over (R1 with a class
    /// type passed as a value); the text says "metaclass hand-over", the JSON `recipe` id stays
    /// routine-inversion.</summary>
    Metaclass: Boolean;
    /// <summary>Lane CYC3: the init-order proof line of a routine-call inversion whose call runs from the consumer's
    /// initialization section ('' otherwise); JSON `init_order`, written only when not empty.</summary>
    InitOrder: string;
    /// <summary>Lane FINPROOF: the finalization-order proof line of a routine-call inversion whose call runs from the
    /// consumer's finalization section while the declaring unit's finalization can be seen ('' otherwise); JSON
    /// `final_order`, written only when not empty.</summary>
    FinalOrder: string;
  end;

  /// <summary>What a `Fix it` block (text) or `fix` object (JSON) says about one circular group.</summary>
  /// <remarks>
  /// Taken only from the planner's plan of the group; nothing is re-derived.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Report.CyclePlan.TCyclePlanner.FixHintOf (DRagLint.Report.CyclePlan.pas)</para>
  /// <para>Used in units: DRagLint.Report.CyclePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCycleFixHint = record
    /// <summary>1-based group index (DoCycles order).</summary>
    CycleIndex: Integer;
    /// <summary>'A' for an interface-coupled group, 'B' for an implementation-only one.</summary>
    Part: Char;
    /// <summary>True when the planner found a mechanical cut with no refusal.</summary>
    Available: Boolean;
    /// <summary>The `cycles --fix` dry-run command.</summary>
    DryRun: string;
    /// <summary>The `cycles --fix --apply` command.</summary>
    Apply: string;
    /// <summary>The first refusal as 'kind: reason', or '' when Available.</summary>
    Reason: string;
    /// <summary>Part B groups: every edge with a recipe, the chosen one first; Part A: empty.</summary>
    Edges: TArray<TFixEdge>;
    /// <summary>Part A groups: True when Part B would cut an edge afterwards (see Followup).</summary>
    HasFollowup: Boolean;
    /// <summary>Part A groups: the edge Part B cuts after Part A (Chosen = True); else empty.</summary>
    Followup: TFixEdge;
  end;

  /// <summary>Called once per planned group by VisitCyclePlans.</summary>
  /// <param name="pView">The group's plan as data; valid during the call only.</param>
  /// <param name="pRender">Returns the playbook of this group, one string per line; call at most once.</param>
  /// <returns>True to continue with the next group, False to stop.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.VisitCyclePlans (DRagLint.Report.CyclePlan.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCyclePlanVisit = reference to function(const pView: TCyclePlanView; const pRender: TFunc<TArray<string>>): Boolean;

  /// <summary>Hub-SCC phase P6 prep (lane 149 CYA, behind `--hub-surface`): another recipe offered one
  /// group before the planner. True = the hook planned it and appended its lines to pOut; the
  /// planner then skips the group (no BuildPlan: on Loader's hub group that is the minutes-long part).</summary>
  /// <param name="pIndex">1-based group, as `cycles` numbers them.</param>
  /// <param name="pOut">Receives the hook's markdown lines.</param>
  /// <returns>True when the hook planned the group.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas), DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas), DRagLint.Report.CyclePlan.RenderCyclePlaybook (DRagLint.Report.CyclePlan.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCycleGroupHook = reference to function(pIndex: Integer; const pOut: TStrings): Boolean;

  /// <summary>As TCycleGroupHook for the `--causes --format json` fix object: True = the hook built it.</summary>
  /// <param name="pIndex">1-based group.</param>
  /// <param name="pFix">Receives the fix object, owned by the caller once True is returned.</param>
  /// <returns>True when the hook built the group's fix object.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.CycleFix.pas), declaration (DRagLint.Report.CyclePlan.pas), DRagLint.CLI.CycleFix.HubSurfaceFixHook (DRagLint.CLI.CycleFix.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCycleFixHook = reference to function(pIndex: Integer; out pFix: TJSONObject): Boolean;

/// <summary>The encoding a source file is read and written in: the one TSourceFile.EncodingOf finds, UTF-8 without a BOM as
/// an encoding of its own whose preamble is empty.</summary>
/// <param name="pBytes">The file's raw bytes.</param>
/// <param name="pPath">The file: it decides the code page (TSourcePage).</param>
/// <returns>The encoding; not owned by the caller.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Report.CyclePlan.DecodeSource (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.EncodingOf, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: TSourceFile.EncodingOf(pBytes, Bom, pPath); GUtf8NoBom</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.EncodingOf"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SourceEncodingOf(const pBytes: TBytes; const pPath: string): TEncoding;

/// <summary>Decodes a source file's bytes in its own encoding.</summary>
/// <param name="pBytes">The file's raw bytes.</param>
/// <param name="pEncoding">Receives the encoding used (SourceEncodingOf).</param>
/// <param name="pPath">The file: it decides the code page (TSourcePage).</param>
/// <returns>The text without the BOM.</returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.StageShadow (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.TRepairFile.Create (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.ExtractInterface.TIfacePlanner.PlaceOwnUnit (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.NarrowParam.BuildGateFiles (DRagLint.Refactor.NarrowParam.pas), DRagLint.Refactor.NarrowParam.BuildNarrowEdits (DRagLint.Refactor.NarrowParam.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.DecodeText, DRagLint.Report.CyclePlan.SourceEncodingOf</para>
/// <para>Returns: TSourceFile.DecodeText(pBytes)</para>
/// <para>Mutates: pEncoding (out)</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.DecodeText"/>
/// <seealso cref="DRagLint.Report.CyclePlan.SourceEncodingOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DecodeSource(const pBytes: TBytes; out pEncoding: TEncoding; const pPath: string): string;

/// <summary>Encodes text for a source file; the inverse of DecodeSource.</summary>
/// <param name="pText">The text.</param>
/// <param name="pEncoding">The file's encoding from DecodeSource.</param>
/// <param name="pPath">The file the bytes are for: the refusal names it.</param>
/// <returns>The bytes, with the BOM the file had.</returns>
/// <exception cref="ETextNotWritten">The text holds U+FFFD (bytes of the file were not valid in its encoding), or a character that
/// the encoding does not have.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.StageShadow (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.TRepairFile.Save (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.ExtractInterface.RunExtractInterface (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.LazyInit.RunLazyInit (DRagLint.Refactor.LazyInit.pas), DRagLint.Refactor.NarrowParam.BuildGateFiles (DRagLint.Refactor.NarrowParam.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.TUnfitText.Reason, System.SysUtils.Exception.Create/1, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetPreamble, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: pEncoding.GetPreamble + pEncoding.GetBytes(pText)</para>
/// <seealso cref="DRagLint.Core.Encoding.TUnfitText.Reason"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TEncoding.GetPreamble"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EncodeSource(const pText: string; pEncoding: TEncoding; const pPath: string): TBytes;

/// <summary>Reads a source file as lines in its own encoding (DecodeSource), the one routine both
/// the planner and the cycle-fix staging use so they agree on every character.</summary>
/// <param name="pPath">The file.</param>
/// <returns>The lines without terminators.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Report.CyclePlan.TCyclePlanner.BuildView (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.GetFile (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.ProvedUnneeded (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.RegisterDeclUnit (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.RegisterLeaves (DRagLint.Report.CyclePlan.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Report.CyclePlan.DecodeSource, System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr, System.Classes.TStrings.ToStringArray</para>
/// <para>Returns: Lines.ToStringArray</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
/// <seealso cref="DRagLint.Report.CyclePlan.DecodeSource"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <seealso cref="System.Classes.TStrings.ToStringArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadSourceLines(const pPath: string): TArray<string>;
/// <summary>Plans each circular group (or one) and hands every plan to pVisit as data.</summary>
/// <param name="pStore">Open index the graph was built from; read only.</param>
/// <param name="pDbPath">Path of that index.</param>
/// <param name="pSccs">The circular groups, lower-case stems.</param>
/// <param name="pGraph">The uses graph the groups were computed from.</param>
/// <param name="pLibStore">Platform library index (read only) or nil.</param>
/// <param name="pVisit">The consumer.</param>
/// <param name="pOnly">1-based group to plan, or 0 for every group in order.</param>
/// <exception cref="EInvalidOpException"><!-- drag-lint:auto exc -->via DRagLint.Report.CyclePlan.TCyclePlanner.RenderPlan: RenderPlan: plan of cycle %d is not the planner's current cycle</exception>
/// <remarks>
/// Writes nothing. Groups after the one that made pVisit return False are not planned.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.RunCycleFixGroups (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas)</para>
/// <para>Calls: DRagLint.Report.CyclePlan.TCycleFixPlan.Release, DRagLint.Report.CyclePlan.TCyclePlanner.BuildPlan, DRagLint.Report.CyclePlan.TCyclePlanner.BuildView, DRagLint.Report.CyclePlan.TCyclePlanner.Create, DRagLint.Report.CyclePlan.TCyclePlanner.RenderPlan, pVisit, System.Classes.TStringList.Clear, System.Classes.TStringList.Create/0, System.Classes.TStrings.ToStringArray</para>
/// <seealso cref="DRagLint.Report.CyclePlan.TCycleFixPlan.Release"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.BuildPlan"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.BuildView"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.Create"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.RenderPlan"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure VisitCyclePlans(const pStore: ISymbolStore; const pDbPath: string;
  const pSccs: TList<TArray<string>>; const pGraph: TCycleGraph;
  const pLibStore: ISymbolStore; const pVisit: TCyclePlanVisit; pOnly: Integer = 0);

/// <summary>Renders the `cycles --plan` markdown playbook for every circular
/// unit group into <paramref name="pOut"/>, one output line per item.</summary>
/// <param name="pStore">Open index the graph was built from; read only.</param>
/// <param name="pDbPath">Path of that index, quoted in the re-check commands.</param>
/// <param name="pSccs">The circular groups (strongly-connected components of
/// more than one unit), as lower-case unit stems.</param>
/// <param name="pGraph">The uses graph the groups were computed from.</param>
/// <param name="pOut">Receives the markdown; lines are appended.</param>
/// <param name="pLibStore">The platform library index, opened read-only by the caller, or nil.
/// Recipe R2 reads class ancestry, inherited members and the units of library types from it;
/// without it R2 refuses wherever the answer needs the library.</param>
/// <param name="pFixProject">The project file named in each cycle's `Fix it` commands, or '' to print
/// the placeholder `&lt;your.dproj&gt;`.</param>
/// <param name="pGroupHook">Hub-SCC P6 prep: asked first for every group; a group it plans is not
/// planned here (nil = none, the default).</param>
/// <param name="pFixNoHubSurface"><!-- drag-lint:auto type -->Boolean = False</param>
/// <remarks>
/// <para>An INTERFACE-coupled group gets Part A: every symbol that one member's
/// interface takes from another moves into a new leaf unit
/// `&lt;Declaring&gt;.Untangle` (an existing one is extended while it is still a
/// leaf for the group, DRagLint.Report.UntangleCatalog) -- a class whose method bodies use the cycle is
/// NOT moved; a base class carrying the members its consumers use is
/// extracted instead. An implementation-only group gets the cheapest edge
/// that can be cut the same way; else an edge that is one routine call (R1,
/// routine-call inversion); else an edge that is `is` / `as` plus member reads
/// of one class (R2, member hand-over through an extracted interface); or a
/// statement that none can.</para>
/// <para>Line numbers are those of the files as indexed. Each file's edits are
/// listed bottom-up so they can be applied in order without renumbering.</para>
/// <para>The expected `cycles` output is predicted by replaying the planned
/// uses changes on the graph; it assumes the other groups are left alone.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas)</para>
/// <para>Calls: DRagLint.Report.CyclePlan.TCyclePlanner.Create, DRagLint.Report.CyclePlan.TCyclePlanner.Run</para>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.Create"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RenderCyclePlaybook(const pStore: ISymbolStore; const pDbPath: string;
  const pSccs: TList<TArray<string>>; const pGraph: TCycleGraph; const pOut: TStrings;
  const pLibStore: ISymbolStore = nil; const pFixProject: string = ''; const pGroupHook: TCycleGroupHook = nil;
  pFixNoHubSurface: Boolean = False);

type
/// <summary>The inputs of AddCycleFixHints bundled in one record (keeps the routine under the parameter limit).</summary>
/// <remarks>
/// Plain value record; every reference is borrowed, none is owned or freed by the record.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Used by: declaration (DRagLint.Report.CyclePlan.pas), DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas), DRagLint.Report.CyclePlan.AddCycleFixHints (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Used in units: DRagLint.CLI.UsesVerbs, DRagLint.Report.CyclePlan</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
TCycleFixHintInput = record
  /// <summary>Open index the graph was built from; read only.</summary>
  Store: ISymbolStore;
  /// <summary>Path of that index, quoted in the commands.</summary>
  DbPath: string;
  /// <summary>The circular groups, as lower-case unit stems.</summary>
  Sccs: TList<TArray<string>>;
  /// <summary>The uses graph the groups were computed from.</summary>
  Graph: TCycleGraph;
  /// <summary>Platform library index (read only) or nil.</summary>
  LibStore: ISymbolStore;
  /// <summary>The project file to name in the commands, or '' for the placeholder.</summary>
  FixProject: string;
  /// <summary>True when the run asked for the planner (--no-hub-surface): its Fix it commands then carry the flag, so they run the planner too (a bare cycles --fix asks R3 first since 1.52).</summary>
  FixNoHubSurface: Boolean;
  /// <summary>When not empty, no planner runs: every fix object is available=false with this text as its reason (the platform library could not be opened).</summary>
  Unavailable: string;
  /// <summary>Hub-SCC P6 prep (`--hub-surface`): asked first per group; a group whose fix object it
  /// builds is not planned (nil = none).</summary>
  FixHook: TCycleFixHook;
  /// <summary>1-based group: only this one is planned and gets a fix object; 0 = every group.</summary>
  Only: Integer;
end;

/// <summary>Adds a `fix` object (TCycleFixHint) to every group object of a `cycles --format json` report.</summary>
/// <param name="pIn">The index, graph, groups and project (see TCycleFixHintInput).</param>
/// <param name="pGroups">The report's group objects, index-aligned with pIn.Sccs; each must be a
/// TJSONObject. The new objects become owned by those objects.</param>
/// <remarks>
/// Runs the planner once per group, so it is only for `--causes`. Writes nothing.
/// Fields: available, part, dry_run, apply, edges[{from,to,recipe,chosen}], reason, and for a
/// Part A group `followup` {from,to,recipe} when Part B cuts an edge afterwards.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas)</para>
/// <para>Calls: DRagLint.Report.CyclePlan.AddCycleFixHints.EdgeJson, DRagLint.Report.CyclePlan.FixCommandText, DRagLint.Report.CyclePlan.TCycleFixPlan.Release, DRagLint.Report.CyclePlan.TCyclePlanner.BuildPlan, DRagLint.Report.CyclePlan.TCyclePlanner.Create, DRagLint.Report.CyclePlan.TCyclePlanner.FixHintOf, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONArray.GetValue, System.JSON.TJSONBool.Create (+6 more)</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 74 lines (full implementation)</para>
/// <seealso cref="DRagLint.Report.CyclePlan.AddCycleFixHints.EdgeJson"/>
/// <seealso cref="DRagLint.Report.CyclePlan.FixCommandText"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCycleFixPlan.Release"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.BuildPlan"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddCycleFixHints(const pIn: TCycleFixHintInput; const pGroups: TJSONArray);

/// <summary>Adds an `edges` array to every group object of a `cycles --format json`
/// report: one entry per uses edge inside the group, with that edge's surface
/// (DRagLint.Report.CycleEdge.EdgeSurfaceToJson).</summary>
/// <param name="pStore">Open index the graph was built from; read only.</param>
/// <param name="pSccs">The circular groups, as lower-case unit stems.</param>
/// <param name="pGraph">The uses graph the groups were computed from.</param>
/// <param name="pGroups">The report's group objects, index-aligned with pSccs; each
/// must be a TJSONObject. The new arrays become owned by those objects.</param>
/// <param name="pOnly">1-based group: only this one gets its edges; 0 = every group.</param>
/// <remarks>
/// Edges are listed member by member in group order (from, then to), the
/// order the impl-cycle planner weighs them. Reads every member_accesses row once.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas)</para>
/// <para>Calls: DRagLint.Report.CycleEdge.EdgeSurfaceToJson, DRagLint.Report.CyclePlan.TCyclePlanner.Create, DRagLint.Report.CyclePlan.TCyclePlanner.EdgeSurfacesOf, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONArray.GetValue, System.JSON.TJSONObject.AddPair/2</para>
/// <seealso cref="DRagLint.Report.CycleEdge.EdgeSurfaceToJson"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.Create"/>
/// <seealso cref="DRagLint.Report.CyclePlan.TCyclePlanner.EdgeSurfacesOf"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <seealso cref="System.JSON.TJSONArray.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddCycleEdgeSurfaces(const pStore: ISymbolStore; const pSccs: TList<TArray<string>>;
  const pGraph: TCycleGraph; const pGroups: TJSONArray; pOnly: Integer = 0);

/// <summary>Builds the unit-uses graph `cycles` works on from every indexed `.pas` file's
/// unit_uses rows.</summary>
/// <param name="pStore">Open index; read only.</param>
/// <returns>A graph whose four dictionaries are NEW and owned by the caller: release them with
/// FreeCycleGraph.</returns>
/// <remarks>
/// Keys are lower-case file stems; an edge's target is the lower-case unit name as
/// written in the uses clause, so a library unit is a node with no outgoing list; a bare name
/// binds to a project unit only as dcc binds it (BareUsesBinding, A3-b). E18 T15b:
/// hoisted out of DoCycles so `lint &lt;file&gt;` builds the same graph.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas), DRagLint.Report.CyclePlan.ComputeSccs/1 (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetUnitFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Report.CycleEdge.BareUsesBinding, DRagLint.Report.CycleEdge.ProjectUnitScopes, DRagLint.Report.CyclePlan.FreeCycleGraph, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue (+9 more)</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 63 lines (full implementation)</para>
/// <para>Catches: Exception (re-raise)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitFileIds"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
/// <seealso cref="DRagLint.Report.CycleEdge.BareUsesBinding"/>
/// <seealso cref="DRagLint.Report.CycleEdge.ProjectUnitScopes"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildCycleGraph(const pStore: ISymbolStore): TCycleGraph;

/// <summary>A new, empty read memo over one store (ICycleReadMemo).</summary>
/// <param name="pStore">The project index the planners read; must stay open while the memo lives.</param>
/// <returns>The memo; set it on TCycleGraph.Reads for one run.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas)</para>
/// <para>Calls: DRagLint.Report.CyclePlan.TCycleReadMemo.Create</para>
/// <para>Returns: TCycleReadMemo.Create(pStore)</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.Report.CyclePlan.TCycleReadMemo.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NewCycleReadMemo(const pStore: ISymbolStore): ICycleReadMemo;

/// <summary>pStore.FindSymbolsByFile(pPath), through pGraph.Reads when the graph carries a memo.</summary>
/// <param name="pGraph">The cycle graph; its Reads may be nil.</param>
/// <param name="pStore">The store the memo was built over.</param>
/// <param name="pPath">The file path.</param>
/// <returns>The rows the store returns; read only when they come from the memo.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Report.CycleHub.TGroupFacts.LoadSymbolsAndRefs (DRagLint.Report.CycleHub.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.FindHubSymbols (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.InvertCalls (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.PlanSpoke (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CyclePlan.TCyclePlanner.GetFile (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByFile</para>
/// <para>Returns: if pGraph.Reads &lt;&gt; nil then pGraph.Reads.SymbolsByFile(pPath)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
/// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CycleSymbolsByFile(const pGraph: TCycleGraph; const pStore: ISymbolStore; const pPath: string): TArray<TSymbol>;

/// <summary>pStore.GetReferencesFromFile(pFid), through pGraph.Reads when the graph carries a memo.</summary>
/// <param name="pGraph">The cycle graph; its Reads may be nil.</param>
/// <param name="pStore">The store the memo was built over.</param>
/// <param name="pFid">The file id.</param>
/// <returns>The rows the store returns; read only when they come from the memo.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Report.CycleHub.TGroupFacts.LoadSymbolsAndRefs (DRagLint.Report.CycleHub.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.CollectKeepers (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.VarArgSites (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CyclePlan.TCyclePlanner.GetFile (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.NeedsOf (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile, DRagLint.Report.CyclePlan.ICycleReadMemo.RefsFromFile</para>
/// <para>Returns: if pGraph.Reads &lt;&gt; nil then pGraph.Reads.RefsFromFile(pFid)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile"/>
/// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.RefsFromFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CycleRefsFromFile(const pGraph: TCycleGraph; const pStore: ISymbolStore; pFid: Int64): TArray<TReference>;

/// <summary>pStore.FindSymbolsByExactName(pName), through pGraph.Reads when the graph carries a memo.</summary>
/// <param name="pGraph">The cycle graph; its Reads may be nil.</param>
/// <param name="pStore">The store the memo was built over.</param>
/// <param name="pName">The name.</param>
/// <returns>The rows the store returns; read only when they come from the memo.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Report.CycleHubSurface.THubSurfacePlanner.NamesClash (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.PlanFormType (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.RoutineOf (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.TypeDeclaredInGroup (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CyclePlan.TCyclePlanner.CandidatesFor (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByExactName</para>
/// <para>Returns: if pGraph.Reads &lt;&gt; nil then pGraph.Reads.SymbolsByExactName(pName)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
/// <seealso cref="DRagLint.Report.CyclePlan.ICycleReadMemo.SymbolsByExactName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CycleSymbolsByExactName(const pGraph: TCycleGraph; const pStore: ISymbolStore; const pName: string): TArray<TSymbol>;
/// <summary>Frees the four dictionaries (and the adjacency lists) of a graph from BuildCycleGraph
/// and sets them to nil.</summary>
/// <param name="pGraph">The graph; safe to call twice.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas), DRagLint.Report.CyclePlan.BuildCycleGraph (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.ComputeSccs/1 (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext, System.SysUtils.FreeAndNil</para>
/// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext"/>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure FreeCycleGraph(var pGraph: TCycleGraph);

/// <summary>The unit names of the conditional library copies an index holds (project_copies).</summary>
/// <param name="pStore">The project index; read only.</param>
/// <returns>One unit name (file name without extension, any case) per copy; empty when the index holds none.</returns>
/// <remarks>2.2 CYCTAG: the same classification `cycles --fix` verification uses (SameCyclesOutputBesideCopies).</remarks>
function CycleCopyUnits(const pStore: ISymbolStore): TArray<string>;

/// <summary>True when every unit of a cycle group is a conditional library copy.</summary>
/// <param name="pMembers">The group's unit stems.</param>
/// <param name="pCopyUnits">CycleCopyUnits of the same index.</param>
/// <returns>True for a non-empty group whose members are all named in pCopyUnits (any case).</returns>
/// <remarks>Such a group is a cycle of the compiled closure that lives inside a library: no project edit can make or
/// break it. A group with one project unit is NOT copy-only. Pure.</remarks>
function IsCopyOnlyGroup(const pMembers, pCopyUnits: TArray<string>): Boolean;

/// <summary>The first line of the `cycles` listing.</summary>
/// <param name="pProject">Number of project cycle groups.</param>
/// <param name="pCopy">Number of copy-only groups.</param>
/// <returns>CCycleCountFmt when pCopy is 0 (the pre-2.2 line, byte for byte), else CCycleCountCopyFmt.</returns>
function CycleCountLine(pProject, pCopy: Integer): string;

/// <summary>The count line of the `cycles --plan` playbook.</summary>
/// <param name="pProject">Number of project cycle groups.</param>
/// <param name="pCopy">Number of copy-only groups.</param>
/// <returns>An empty string when pCopy is 0 (the playbook prints nothing extra, byte for byte as before 2.2), else
/// CCyclePlanCountFmt.</returns>
function PlanCountLine(pProject, pCopy: Integer): string;

/// <summary>The circular unit groups of a graph: Tarjan's strongly-connected components of more
/// than one unit.</summary>
/// <param name="pGraph">A graph from BuildCycleGraph; read only.</param>
/// <returns>A NEW list owned by the caller, one array of lower-case stems per group, in the order
/// `cycles` prints them.</returns>
/// <remarks>
/// The one SCC pass behind `cycles` (DoCycles) and the per-file circular-uses finding of
/// `lint &lt;file&gt;` (E18 T15b), so the two cannot disagree on which units cycle.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles (DRagLint.CLI.UsesVerbs.pas), DRagLint.Report.CyclePlan.ComputeInterfaceSccs (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.ComputeSccs/1 (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: DRagLint.Report.CyclePlan.ComputeSccs.StrongConnect, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator, System.Generics.Collections.TDictionary.TKeyEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TKeyEnumerator.MoveNext, System.Generics.Collections.TList.Create/0, System.SysUtils.FreeAndNil</para>
/// <para>Returns: Sccs</para>
/// <para>Overload 1 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Report.CyclePlan.ComputeSccs.StrongConnect"/>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetKeys"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComputeSccs(const pGraph: TCycleGraph): TList<TArray<string>>; overload;

/// <summary>The circular unit groups of an index (BuildCycleGraph, then ComputeSccs).</summary>
/// <param name="pStore">Open index; read only.</param>
/// <returns>A NEW list owned by the caller, one array of lower-case stems per group.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Communities.ReportCycleGroups (DRagLint.CLI.Communities.pas), DRagLint.CLI.LintRun.CircularUsesForFile (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.CycleMemberFindings (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Report.CyclePlan.BuildCycleGraph, DRagLint.Report.CyclePlan.ComputeSccs/1, DRagLint.Report.CyclePlan.FreeCycleGraph</para>
/// <para>Returns: ComputeSccs(Graph)</para>
/// <para>Overload 2 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Report.CyclePlan.BuildCycleGraph"/>
/// <seealso cref="DRagLint.Report.CyclePlan.ComputeSccs"/>
/// <seealso cref="DRagLint.Report.CyclePlan.FreeCycleGraph"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComputeSccs(const pStore: ISymbolStore): TList<TArray<string>>; overload;

/// <summary>The cycles dcc rejects with F2047: Tarjan's strongly-connected components
/// (of more than one unit) of the INTERFACE-uses edges alone.</summary>
/// <param name="pGraph">A graph from BuildCycleGraph; read only.</param>
/// <returns>A NEW list owned by the caller, one array of lower-case stems per group.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// `cycles --f2047` (N-09). Every group here is also inside one group of
/// ComputeSccs(pGraph); a group there with an implementation edge on every loop is not
/// here, because the compiler accepts it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoCycles.ReportF2047 (DRagLint.CLI.UsesVerbs.pas)</para>
/// <para>Calls: DRagLint.Report.CyclePlan.ComputeSccs/1, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent (+6 more)</para>
/// <para>Returns: ComputeSccs(IntfOnly)</para>
/// <seealso cref="DRagLint.Report.CyclePlan.ComputeSccs"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComputeInterfaceSccs(const pGraph: TCycleGraph): TList<TArray<string>>;

/// <summary>Switches on the wider whitelist of the constructor inversion (`cycles --plan` / `--fix` `--ctor-wide`).</summary>
/// <param name="pOn">True: a store to a field pulled into the base class, `L.Add(TX.Create(..))` on a list that
/// switches and a dotted unit name in a uses clause beside a slot of the same name are planned, and an `override` stays
/// in the class (the base class inherits the same virtual). False, the default: exactly the 1.44 whitelist.</param>
/// <remarks>
/// Process-wide; the CLI sets it once while it parses its arguments, before any planner exists.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ParseArgs (DRagLint.CLI.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SetCycleCtorWide(pOn: Boolean);

/// <summary>Whether SetCycleCtorWide switched the wider whitelist on.</summary>
/// <returns>True when `--ctor-wide` was given; a `--part all` iteration forwards it to its child.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.AllIterationCmd (DRagLint.CLI.CycleFix.pas)</para>
/// <para>Returns: GCtorWide</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CycleCtorWide: Boolean;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Refactor.TextEdit, { TTextFileFormat }
  System.IOUtils, System.StrUtils, System.RegularExpressions, DRagLint.Core.DelphiName, System.Math, System.TypInfo,
  System.Generics.Defaults, System.Diagnostics,
  DRagLint.Convert.UnitRules, DRagLint.Report.CycleEdge,  // dl:unit DRagLint.Report.CycleEdge accepted -- 150 CY1 INT-E1b: the planner reads the edge scanner's unit-qualifier constant, one definition for both
  DRagLint.Report.UntangleCatalog;

var
  GCtorWide: Boolean = False; { --ctor-wide; see SetCycleCtorWide }
  GPlanTiming: Integer = -1;  { lane 148 CY: 1 when DRAGLINT_CYCLE_TIMING=1; -1 = not read yet }

function CycleCopyUnits(const pStore: ISymbolStore): TArray<string>;
begin
  Result:= nil;
  for var Copied: TProjectCopyRow in pStore.GetProjectCopies do
    Result:= Result + [ChangeFileExt(ExtractFileName(StringReplace(Copied.Path, '/', '\', [rfReplaceAll])), '')];
end;

function IsCopyOnlyGroup(const pMembers, pCopyUnits: TArray<string>): Boolean;
begin
  Result:= (Length(pMembers) > 0) and (Length(pCopyUnits) > 0);
  for var M: string in pMembers do
    if IndexText(M, pCopyUnits) < 0 then Exit(False);
end;

function CycleCountLine(pProject, pCopy: Integer): string;
begin
  Result:= if pCopy = 0 then Format(CCycleCountFmt, [pProject]) else Format(CCycleCountCopyFmt, [pProject, pCopy]);
end;

function PlanCountLine(pProject, pCopy: Integer): string;
begin
  Result:= if pCopy = 0 then '' else Format(CCyclePlanCountFmt, [pProject, pCopy]);
end;

{ Lane 148 CY (146 r4 #5, "plan ~6 min on Loader, not profiled"): an opt-in profile of the planner. With
  DRAGLINT_CYCLE_TIMING=1 in a console process, one stderr line `cycles plan timing: <stage> <ms> ms` per stage
  (the time since the previous stage); otherwise nothing. Restarts pWatch. Never on stdout. }
procedure PlanStage(const pName: string; var pWatch: TStopwatch);
const
  CTimingVar = 'DRAGLINT_CYCLE_TIMING';
begin
  if GPlanTiming < 0 then GPlanTiming:= Ord(GetEnvironmentVariable(CTimingVar) = '1');
  if (GPlanTiming = 1) and IsConsole then
    Writeln(ErrOutput, Format('cycles plan timing: %s %d ms', [pName, pWatch.ElapsedMilliseconds]));
  pWatch:= TStopwatch.StartNew;
end;

type
  { lane 150 CY3: see ICycleReadMemo }
  TCycleReadMemo = class(TInterfacedObject, ICycleReadMemo)
  private
    FStore : ISymbolStore;
    FByFile: TDictionary<string, TArray<TSymbol>>;
    FRefs  : TDictionary<Int64, TArray<TReference>>;
    FByName: TDictionary<string, TArray<TSymbol>>;
  public
    constructor Create(const pStore: ISymbolStore);
    destructor Destroy; override;
    function SymbolsByFile(const pPath: string): TArray<TSymbol>;
    function RefsFromFile(pFid: Int64): TArray<TReference>;
    function SymbolsByExactName(const pName: string): TArray<TSymbol>;
  end;

constructor TCycleReadMemo.Create(const pStore: ISymbolStore);
begin
  inherited Create;
  FStore := pStore;
  FByFile:= TDictionary<string, TArray<TSymbol>>.Create;
  FRefs  := TDictionary<Int64, TArray<TReference>>.Create;
  FByName:= TDictionary<string, TArray<TSymbol>>.Create;
end;

destructor TCycleReadMemo.Destroy;
begin
  FByName.Free;
  FRefs.Free;
  FByFile.Free;
  inherited Destroy;
end;

function TCycleReadMemo.SymbolsByFile(const pPath: string): TArray<TSymbol>;
begin
  if FByFile.TryGetValue(pPath, Result) then Exit;
  Result:= FStore.FindSymbolsByFile(pPath);
  FByFile.Add(pPath, Result);
end;

function TCycleReadMemo.RefsFromFile(pFid: Int64): TArray<TReference>;
begin
  if FRefs.TryGetValue(pFid, Result) then Exit;
  Result:= FStore.GetReferencesFromFile(pFid);
  FRefs.Add(pFid, Result);
end;

function TCycleReadMemo.SymbolsByExactName(const pName: string): TArray<TSymbol>;
begin
  if FByName.TryGetValue(pName, Result) then Exit;
  Result:= FStore.FindSymbolsByExactName(pName);
  FByName.Add(pName, Result);
end;

function NewCycleReadMemo(const pStore: ISymbolStore): ICycleReadMemo;
begin
  Result:= TCycleReadMemo.Create(pStore);
end;

function CycleSymbolsByFile(const pGraph: TCycleGraph; const pStore: ISymbolStore; const pPath: string): TArray<TSymbol>;
begin
  Result:= if pGraph.Reads <> nil then pGraph.Reads.SymbolsByFile(pPath) else pStore.FindSymbolsByFile(pPath);
end;

function CycleRefsFromFile(const pGraph: TCycleGraph; const pStore: ISymbolStore; pFid: Int64): TArray<TReference>;
begin
  Result:= if pGraph.Reads <> nil then pGraph.Reads.RefsFromFile(pFid) else pStore.GetReferencesFromFile(pFid);
end;

function CycleSymbolsByExactName(const pGraph: TCycleGraph; const pStore: ISymbolStore; const pName: string): TArray<TSymbol>;
begin
  Result:= if pGraph.Reads <> nil then pGraph.Reads.SymbolsByExactName(pName) else pStore.FindSymbolsByExactName(pName);
end;
procedure SetCycleCtorWide(pOn: Boolean);
begin
  GCtorWide:= pOn;
end;

function CycleCtorWide: Boolean;
begin
  Result:= GCtorWide;
end;
const
  CLeafSuffix    = CUntangleSuffix;
  CBaseSuffix    = 'Base';
  CRefCtorSurface = 'ctor-inversion-surface';
  CCtorFuncPrefix = 'New';   // B8: New<TX> in TX's unit
  CCtorPtrSuffix  = 'Ptr';   // B8: New<TX>Ptr in the leaf, of type TNew<TX>Ptr
  CCodeFence     = '```';
  CPascalFence   = '```pascal';
  CTextFence     = '```text';
  CXmlFence      = '```xml';
  CEntryIndent   = '  ';
  CNotFound      = -1;
  CKeyFmt        = '%d:%d';
  COverrideTail  = ' override;';
  CAbstractTail  = ' virtual; abstract;';
  CMaxNamesShown = 6;
  CIntfMark      = '!';
  CKindPrefix    = 'sk';
  CStepMoves     = 1;
  CStepUses      = 2;
  CStepCreate    = 3;
  CStepEdit      = 4;
  CBlockWords: TArray<string> = ['type', 'var', 'const', 'threadvar', 'resourcestring'];

type
  TSect = (scIntf, scImpl, scProg);

  TLineRange = record
    First: Integer;
    Last : Integer;
  end;

  TPlanFile = record
    Fid      : Int64;
    Path     : string;
    UnitName : string;
    Stem     : string;
    IsProgram: Boolean;
    Lines    : TArray<string>;
    IntfLine : Integer;
    ImplLine : Integer;
    Syms     : TArray<TSymbol>;
    Refs     : TArray<TReference>;
    UsesList : TArray<TUnitUse>;
  end;

  TNeed = record
    Owner    : TSymbol;
    OwnerStem: string;
    Sect     : TSect;
    Line     : Integer;
    RefName  : string;
    RefKind  : TSymbolKind;
    IncFid   : Int64;    // 152c CYC3 item 2: the include the reference sits in (Line = its $I line in the host); 0 = none
    IncLine  : Integer;  // the reference's line inside IncFid
  end;

  TCandidate = record
    Actual : TSymbol;
    Owner  : TSymbol;
    Stem   : string;
    IncHost: Int64;    // 152c CYC3 item 2: Owner is declared in an include of this unit file; 0 = none
    ImplInc: Boolean;  // that include sits in the host's implementation (invisible to other units)
  end;

  /// <summary>152c CYC3 item 2: one include file reached from a unit's text, at any depth.</summary>
  TIncSite = record
    IncFid  : Int64;    // the include file
    HostFid : Int64;    // the unit file whose text includes it
    HostLine: Integer;  // the outermost {$I} directive's line in the host
  end;

  TMoveKind = (mvDecl, mvWithBodies, mvBase, mvBlocked);

  TBaseMember = record
    Sym  : TSymbol;
    Range: TLineRange;
  end;

  TSwitchLine = record
    Fid    : Int64;
    Line   : Integer;
    NewText: string;
  end;

  { B4: a plain field `F: TX;` (B4-b), a local `L: TX` (B4-a) or a parameter of type TX that the F5
    base class may stand in for; RoutineId 0 = a field (its scope is the unit). }
  TObjSlot = record
    Name     : string;
    IsField  : Boolean;
    Fid      : Int64;
    Line     : Integer;
    RoutineId: Int64;
  end;

  TMoveItem = record
    Sym        : TSymbol;
    Stem       : string;
    Kind       : TMoveKind;
    Keyword    : string;
    Header     : Integer;
    Decl       : TLineRange;
    Bodies     : TArray<TLineRange>;
    Drags      : TArray<string>;
    Reason     : string;
    BaseName   : string;
    BaseIndent : string;
    BaseMembers: TArray<TBaseMember>;
    CutFids    : TArray<Int64>;
    HeaderNew  : string;
    Switches   : TArray<TSwitchLine>;
    Refusal    : string;  // mvBlocked by a recipe gate: its refusal kind (F5: 'base-class'); '' otherwise
    SameLine   : Boolean; // W6 C6: the keyword opens the declaration's own line (`var X: T;`); Header = Sym.StartLine
    BaseAncestor: string; // B4-d: the ancestor the base class inherits, as the header writes it; '' = TObject
    CtorName    : string; // B8: the constructor the consumers call through the pointer; '' = no inversion
    CtorSig     : string; // B8: its parameter list verbatim, parentheses included; '' = none
    CtorProof   : string; // lane CYC3: the init-order proof line when the call runs from an initialization section
    CtorFinProof: string; // lane FINPROOF: the finalization-order proof line when the call runs from a finalization section
  end;

  TConsumer = record
    Fid : Int64;
    Sect: TSect;
    Line: Integer;
  end;

  TUsesVerdict = (uvKeep, uvKeepUnseen, uvMove, uvRemove);

  TUsesDecision = record
    Fid        : Int64;
    PartnerStem: string;
    Sect       : TSect;
    Verdict    : TUsesVerdict;
    Still      : string;
  end;

  TEditKind = (ekDelete, ekReplace, ekInsertAfter, ekManual);

  TFileEdit = record
    Kind    : TEditKind;
    First   : Integer;
    Last    : Integer;
    NewLines: TArray<string>;
    Note    : string;
    Refusal : string;  // ekManual only: the refusal kind ('' = manual-edit)
  end;

  TEdgeEval = record
    FromStem: string;
    ToStem  : string;
    Needs   : TArray<TNeed>;
    Movable : Boolean;
    Why     : string;
    Cost    : Integer;
    Surface : TEdgeSurface;  // what FromStem takes from ToStem (E18 T4)
    Recipe  : TCutRecipe;    // the recipe that applies to this edge (E18 T7 R3); crNone = none applies
    Refusal : string;        // the refusal kind when a recipe was tried and refused
    Steps   : TRecipeSteps;  // crRoutineInversion: the R1 steps
    ViaBase : Boolean;       // B4-f: crMoveGlobals through a base class of a class need (the consumer's fid is its cut)
  end;

  TPredGroup = record
    Members: TArray<string>;
    HasIntf: Boolean;
  end;

  /// <summary>Whether a cycle's plan can be applied without a human.</summary>
  TCycleVerdict = (cvMechanical, cvRefused);

  /// <summary>A unit the plan creates: its name, its file and its full text.</summary>
  TNewUnit = record
    UnitName: string;
    Path    : string;
    Text    : TArray<string>;
  end;

  /// <summary>Everything BuildPlan computed for one circular group, as data,
  /// so a caller can render it (RenderPlan) or apply it.</summary>
  /// <remarks>
  /// <para>Ownership: the record owns Edits (created by BuildPlan, owning its
  /// lists). Do not copy the record -- a copy shares the same Edits object --
  /// and call Release exactly once, on the one copy you keep. It holds the edits of every touched unit EXCEPT the project's .dpr,
  /// each list ordered bottom-up (the order the playbook prints them); the .dpr
  /// edits are in DprEdits, the .dproj edits in DprojEdits (index order).
  /// Touched is the file order the playbook prints (cycle members first, the
  /// .dpr last).</para>
  /// <para>A plan with any refusal has Verdict = cvRefused but still carries
  /// every step the playbook prints.</para>
  /// </remarks>
  TCycleFixPlan = record
    CycleIndex: Integer;                          // 1-based, DoCycles order
    Units     : TArray<string>;                   // stems
    HasIntf   : Boolean;
    Part      : Char;                             // 'A' or 'B'
    Verdict   : TCycleVerdict;
    Refusals  : TArray<TRefusal>;
    Items     : TArray<TMoveItem>;
    Decisions : TArray<TUsesDecision>;
    NewUnits  : TArray<TNewUnit>;
    Edits     : TDictionary<Int64, TList<TFileEdit>>;  // fid -> edits, EditOrder applied
    DprojEdits: TArray<TFileEdit>;
    DprEdits  : TArray<TFileEdit>;
    Touched   : TArray<Int64>;                    // fids
    Predicted : TArray<TPredGroup>;
    ExpectedOutput: TArray<string>;
    CutEdge   : TEdgeEval;                        // Part B
    Evals     : TArray<TEdgeEval>;                // Part B: every edge weighed
    /// <summary>Frees Edits (and its lists); safe to call twice.</summary>
    procedure Release;
  end;

  TCyclePlanner = class(TNoRefCountObject, IEdgeSurfaceSource, IEdgeSurfaceCache)  // dl:ok god-class@5bac, high-response@5bac -- implementation-private; one per cycles --plan run, holding the shared per-cycle state that every small step reads; its many methods are the steps, each short
  private
    FAccess     : TDictionary<Int64, TCallEdge>;  // ref id -> member_accesses row, loaded on first use
    FChildMemo  : TDictionary<string, TSymbol>;   // HP2B: '<parent id>:<name>' -> FindChildSymbolByName, on first use
    FStemFids   : TObjectDictionary<string, TList<Int64>>;                 // lane 150 CY3: stem -> every file id of that stem, on first use
    FStemNames  : TObjectDictionary<string, TDictionary<string, Boolean>>;  // lane 150 CY3: CachedNamesOfStem, per stem
    FNeedsTo    : TObjectDictionary<Int64, TDictionary<string, TArray<TNeed>>>;  // HP2B: fid -> owner stem -> NeedsOf rows, in order
    FBodyMemo   : TDictionary<Int64, TArray<TLineRange>>;  // HP2B: symbol id -> BodyRanges, on first use
    FChainMemo  : TDictionary<string, Boolean>;   // HP2B: '<type id>:<name>' -> IsClassChainMember, on first use
    FEnclType   : TDictionary<Int64, Int64>;      // HP2B: enclosing symbol id -> its class / record id (0 = none)
    FStore      : ISymbolStore;
    FLibStore   : ISymbolStore;  // platform library (R2 ancestry), read-only; nil when none
    FDbPath     : string;
    FSccs       : TList<TArray<string>>;
    FGraph      : TCycleGraph;
    FOut        : TStrings;
    FProjectFid : Int64;
    FProjectFile: string;
    FFiles      : TDictionary<Int64, TPlanFile>;
    FPaths      : TDictionary<Int64, string>;
    FStemFid    : TDictionary<string, Int64>;
    FUsersOf    : TObjectDictionary<string, TList<Int64>>;
    FCands      : TDictionary<string, TArray<TCandidate>>;
    FSyms       : TDictionary<Int64, TSymbol>;
    FNeeds      : TDictionary<Int64, TArray<TNeed>>;
    FIncFids    : TDictionary<string, Int64>;   // 152c CYC3 item 2: lower-case path of every non-unit file -> its id
    FIncIds     : TDictionary<Int64, Boolean>;  // the same files by id
    FIncSites   : TDictionary<Int64, TArray<TIncSite>>;  // host fid -> its include sites, on first use
    FIncHosts   : TDictionary<Int64, TArray<TIncSite>>;  // include fid -> the sites that reach it; nil until first use
    // per-cycle state, cleared by ResetCycle
    FComp       : TArray<string>;
    FMembers    : TDictionary<string, Boolean>;
    FItems      : TDictionary<Int64, TMoveItem>;
    FOrder      : TList<Int64>;
    FManual     : TList<TMoveItem>;
    FDeleted    : TDictionary<string, Boolean>;
    FReplaced   : TDictionary<string, string>;
    FExtraEdits : TObjectDictionary<Int64, TList<TFileEdit>>;
    FLeafName   : TDictionary<string, string>;
    FLeafPath   : TDictionary<string, string>;
    FLeafInfo   : TDictionary<string, TUntangleLeaf>;  // source stem -> the catalog's answer
    FLeafDeps   : TObjectDictionary<string, TList<string>>;
    FLeafMerged : TDictionary<string, string>;           // lane cyc4: a stem whose leaf is merged -> the stem that keeps it
    FMergedOrder: TDictionary<string, TArray<Int64>>;    // lane cyc4: keeping stem -> its merged items, in declaration order
    FLeafCycleWhy: string;                               // lane cyc4: why leaves that use each other could not merge
    FQualMoved  : TDictionary<string, Boolean>;          // lane cyc4: QualKey -> a moved `Unit.X` was rewritten there
    FQualStill  : TDictionary<string, string>;           // lane cyc4: QualKey -> a `Unit.X` that stays and needs the entry
    FConsumers  : TObjectDictionary<Int64, TList<TConsumer>>;
    FPulledBy   : TDictionary<Int64, string>;
    FDecisions  : TList<TUsesDecision>;
    FUsesAdd    : TObjectDictionary<string, TList<string>>;
    FUsesDel    : TObjectDictionary<string, TList<string>>;
    FDprojEdits : TList<TFileEdit>;
    FTouched    : TList<Int64>;
    FPredicted  : TList<TPredGroup>;
    FCutEdge    : TEdgeEval;
    FInversion  : TRecipeSteps;  // R1 / R2 steps of FCutEdge; Recipe = crNone otherwise
    FPartBBest  : TEdgeEval;     // Part A groups: the edge Part B cuts after Part A (FromStem = '' when none)
    FPartBDone  : Boolean;       // FPartBBest has been computed for the current group
    FInPartB    : Boolean;       // lane CYC3: Part B is being weighed on the graph predicted after Part A
    FFixProject : string;        // the project named in the Fix it commands; '' = placeholder
    FFixNoHubSurface: Boolean;   // the Fix it commands carry --no-hub-surface (the run asked for the planner)
    FCopyUnits  : TArray<string>;   // 2.2 CYCTAG2: CycleCopyUnits of the index, read once by Run / RenderPlan
    FCopyRead   : Boolean;
    FGroupHook  : TCycleGroupHook;  // hub-SCC P6 prep: a group it plans is skipped by Run; nil = none
    // loading + resolution
    procedure IndexAllFiles;
    function GetFile(pFid: Int64): TPlanFile;
    function PathOf(pFid: Int64): string;
    function StemOfFid(pFid: Int64): string;
    function GetSym(pId: Int64): TSymbol;
    function OwnerOf(const pSym: TSymbol; out pOwner: TSymbol): Boolean;
    function CandidatesFor(const pName: string): TArray<TCandidate>;
    function VisibleStems(const pF: TPlanFile; pSect: TSect): TArray<string>;
    function PickCandidate(const pF: TPlanFile; pSect: TSect; const pCands: TArray<TCandidate>): Integer;
    function IsLocalName(const pR: TReference): Boolean;
    function Resolve(const pF: TPlanFile; const pR: TReference; pSect: TSect; out pNeed: TNeed): Boolean;
    function NeedsOf(pFid: Int64): TArray<TNeed>;
    // 152c CYC3 item 2: include-aware planning
    function IncludeFidOf(const pFromPath, pArgs: string): Int64;
    function IncludeSitesOf(pHostFid: Int64): TArray<TIncSite>;
    function IncludeHostsOf(pIncFid: Int64): TArray<TIncSite>;
    function IncludeDeclSite(const pSym: TSymbol; out pSite: TIncSite): Boolean;
    function IncludeDeclWhy(const pSym: TSymbol; const pSite: TIncSite): string;
    procedure ApplyIncludeRefusals(const pEvals: TList<TEdgeEval>);
    function NeedSite(const pF: TPlanFile; const pN: TNeed): string;
    function DeclSite(const pN: TNeed): string;
    function FidOfStem(const pStem: string): Int64;
    function UnitNameOfStem(const pStem: string): string;
    // closure
    procedure ResetCycle(const pComp: TArray<string>);
    function IsDeclOnly(const pSym: TSymbol): Boolean;
    function BodyRanges(const pSym: TSymbol): TArray<TLineRange>;
    function NeedsInRanges(const pF: TPlanFile; const pRanges: TArray<TLineRange>): TArray<TNeed>;
    function MovedRanges(const pItem: TMoveItem): TArray<TLineRange>;
    function Classify(const pSym: TSymbol; const pCut: TArray<Int64>): TMoveItem;
    procedure ClassifyStructured(const pF: TPlanFile; var pItem: TMoveItem);
    procedure SetHeader(const pF: TPlanFile; var pItem: TMoveItem);
    procedure BuildBase(const pF: TPlanFile; var pItem: TMoveItem);
    function UsedMemberNames(const pChildren: TArray<TSymbol>; const pCut: TArray<Int64>; const pClassName: string = ''): TDictionary<string, Boolean>;
    function PullMembers(const pF: TPlanFile; var pItem: TMoveItem; const pChildren: TArray<TSymbol>;
      pUsed: TDictionary<string, Boolean>): Boolean;
    function BuildSwitches(var pItem: TMoveItem): Boolean;
    function FindCtor(const pItem: TMoveItem; const pName: string; out pSig, pWhy: string): Boolean;
    function InheritedVisibility(const pItem: TMoveItem; const pName: string): string;
    function NextAncestor(const pCur: TSymbol; var pStore: ISymbolStore; out pNext: TSymbol; out pParent: string): Boolean;
    function CtorTypeWhy(const pItem: TMoveItem; const pSig: string): string;
    function TakeCtor(var pItem: TMoveItem; const pF: TPlanFile; pLine: Integer; const pName: string): Boolean;
    function CtorSiteLine(const pItem: TMoveItem; out pFid: Int64): Integer;
    function CtorSiteOk(const pItem: TMoveItem; const pCode: string; pIndex, pLen: Integer; const pSlots: TArray<string>;
      const pLists: TArray<string>): Boolean;
    procedure RefuseCtor(var pItem: TMoveItem; pFid: Int64; pLine: Integer; const pWhy: string);
    procedure AddCtorEdits;
    function BaseSiteRefusal(const pItem: TMoveItem): string;
    function AncestorRefusal(const pF: TPlanFile; const pItem: TMoveItem; const pAnc: string): string;
    function StreamedMemberRefusal(const pF: TPlanFile; const pItem: TMoveItem): string;
    function ClassParentRefusal(const pItem: TMoveItem): string;
    function ClassTestSiteOk(const pCode: string; pIndex, pLen: Integer; const pItem: TMoveItem): Boolean;
    function FieldSiteRefusal(const pItem: TMoveItem; pFid: Int64; pLine: Integer; out pField: string;
      const pSlots: TArray<string> = nil): string;
    function ParamBodyRefusal(pFid: Int64; pLine: Integer; const pParam: string;
      const pFields: TArray<string>; const pSlots: TArray<string> = nil): string;
    function ObjSlotAt(const pItem: TMoveItem; pFid: Int64; pLine, pCol: Integer; out pSlot: TObjSlot): Boolean;
    function ObjSlotRefusal(const pItem: TMoveItem; const pSlot: TObjSlot; const pFields: TArray<string>;
      const pSlots: TArray<TObjSlot>): string;
    function TryAdd(const pSym: TSymbol; const pCut: TArray<Int64>; out pWhy: string): Boolean;
    function AddDependencies(const pItem: TMoveItem; out pWhy: string): Boolean;
    function LeavesHiddenUse(const pItem: TMoveItem; out pWhy: string): Boolean;
    function AddCompanions(const pItem: TMoveItem; out pWhy: string): Boolean;
    procedure NotePulledBy(const pSym, pBy: TSymbol);
    procedure Rollback(pSnap: NativeInt);
    function IsMovedFor(const pOwner: TSymbol; pFid: Int64): Boolean;
    // materialise
    procedure Materialize;
    procedure AssignLeafNames;
    function LeafStems(pDecision: TUntangleDecision): TArray<string>;
    procedure MarkDeleted(pFid: Int64; const pRange: TLineRange);
    function IsDeleted(pFid: Int64; pLine: Integer): Boolean;
    procedure MarkReplaced(pFid: Int64; pLine: Integer; const pText: string);
    procedure MergeLeafCycles;
    function PlanLeafMerge(const pStems: TArray<string>; out pOrder: TArray<Int64>; out pWhy: string): Boolean;
    function LeafNeedBlocks(const pItem: TMoveItem; const pNeed: TNeed; const pStems: TArray<string>; pPlaced: TList<Int64>): Boolean;
    procedure RewriteQualifiedLine(const pF: TPlanFile; pLine: Integer; const pStem, pRx: string;
      const pNames: TArray<string>; pStartBrace, pStartParen: Boolean);
    procedure RewriteQualifiedIn(const pF: TPlanFile; const pStem, pRx: string; const pNames: TArray<string>);
    function MergedStems(const pStem: string): TArray<string>;
    function ForwardText(const pItem: TMoveItem): string;
    function MergedForwards(const pOrder: TArray<Int64>): TArray<string>;
    function ForwardLine(const pItem: TMoveItem): Integer;
    procedure RewriteQualifiedMoved;
    function QualKey(pFid: Int64; pSect: TSect; const pStem: string): string;
    function QualifiedGlobals(const pEv: TEdgeEval): TArray<TSymbol>;
    procedure MarkItemLines;
    procedure DeleteEmptyHeaders;
    procedure CollectConsumers;
    procedure AddConsumer(const pItem: TMoveItem; pFid: Int64; pSect: TSect; pLine: Integer);
    procedure CollectLeafDeps;
    function MovedSccQualifier(const pItem: TMoveItem): string;
    procedure DecideUses;
    procedure DecideOne(const pA: TPlanFile; const pU: TUnitUse);
    procedure DecideUnseenIntfEntries;
    procedure DecideUnseenIntfEntry(const pFrom, pTo: string);
    function IntfEntryDecided(const pFrom, pTo: string): Boolean;
    function LexicalUseOf(const pFrom, pTo: string; pSect: TSect; out pLine: Integer): string;
    procedure RegisterLeaves;
    procedure ExtendLeaves;
    function MergeLeafUses(const pF: TPlanFile; pSect: TSect; pAnchor: Integer;
      const pEntries: TArray<string>): TArray<string>;
    procedure AddUses(pFid: Int64; pSect: TSect; const pEntry: string);
    procedure DelUses(pFid: Int64; pSect: TSect; const pStem: string);
    procedure Touch(pFid: Int64);
    function EntryText(const pF: TPlanFile; const pU: TUnitUse): string;
    function UsesEntryFor(const pF: TPlanFile; const pLeafStem: string): string;
    procedure DedupeAdds;
    procedure BuildUsesEdits;
    procedure BuildClauseEdit(const pF: TPlanFile; pSect: TSect);
    function EntryInRegion(const pF: TPlanFile; pSect: TSect; const pStem: string): Boolean;
    function SectionEntries(const pF: TPlanFile; pSect: TSect): TArray<TUnitUse>;
    function ListOf(pDict: TObjectDictionary<string, TList<string>>; pFid: Int64; pSect: TSect): TList<string>;
    function EditList(pFid: Int64): TList<TFileEdit>;
    function EditsOf(pFid: Int64): TArray<TFileEdit>;
    function EditOrder: TArray<Int64>;
    // prediction
    procedure Predict;
    function PredictedEdges: TObjectDictionary<string, TList<string>>;
    function Targets(pEdges: TObjectDictionary<string, TList<string>>; const pFrom: string): TArray<string>;
    function ExpectedOutput(pSelf: Integer): TArray<string>;
    function GroupHasIntf(const pComp: TArray<string>): Boolean;
    function EvaluateEdge(const pFrom, pTo: string; const pNeeds: TArray<TNeed>; pViaBase: Boolean = False): TEdgeEval;
    procedure PlanBaseHandOver(pEvals: TList<TEdgeEval>);
    function BaseCut(const pSym: TSymbol; const pFrom: string; pViaBase: Boolean): TArray<Int64>;
    procedure RenderEdgeChoices(const pEvals: TArray<TEdgeEval>);
    function RemainingNeeds(const pFrom, pTo: string; pAll: Boolean): TArray<TNeed>;
    // rendering
    procedure Emit(const pText: string);
    procedure EmitFmt(const pFmt: string; const pArgs: array of const);
    procedure EmitBlock(const pFence: string; const pLines: TArray<string>);
    procedure RenderHeader;
    procedure RenderFiles;
    procedure RenderIntfWhy;
    procedure RenderImplWhy;
    procedure RenderMoves(pStep: Integer);
    procedure RenderOneMove(pNo: Integer; const pItem: TMoveItem);
    procedure RenderBaseRecipe(const pItem: TMoveItem);
    procedure RenderConsumers(const pItem: TMoveItem);
    procedure RenderManual;
    procedure RenderDecisions(pStep: Integer);
    procedure RenderLeafUnits(pStep: Integer);
    function LeafUnitText(const pStem: string): TArray<string>;
    function LeafEntries(const pStem: string; pSect: TSect): TArray<string>;
    { 2.9 W3-6: may the new unit do without pUnit? True only when an index knows every name pUnit declares and pWords, the
      identifiers of the moved text, holds none of them; a unit no index knows, one with a helper (its members are found
      without its name) and one with an include file stay. }
    function ProvedUnneeded(const pUnit: string; pWords: TDictionary<string, Boolean>): Boolean;
    { Every identifier of what moves out of pStem, lower case: the bodies, for scIntf the declarations too. nil when the
      moved text includes a file, so not every name is seen. The caller frees it. }
    function MovedWords(const pStem: string; pSect: TSect): TDictionary<string, Boolean>;
    function LeafDeclLines(const pStem: string; pBodies: TList<TLineRange>): TArray<string>;
    function BaseClassText(const pItem: TMoveItem): TArray<string>;
    procedure RenderEdits(pStep: Integer);
    procedure RenderFileEdits(const pTitle: string; const pLines: TArray<string>;
      const pEdits: TArray<TFileEdit>; const pFence: string);
    procedure RenderChecklist(pSelf: Integer);
    procedure RenderCompileHelp;
    procedure RenderDone(pIntf: Boolean);
    procedure RenderPartB;
    procedure CollectPartB(const pEvals: TList<TEdgeEval>; const pTexts: TList<string>);
    function PartBBest: TEdgeEval;
    procedure RenderFixIt(const pPlan: TCycleFixPlan);
    function FixCommand(pCycle: Integer; pApply: Boolean): string;
    function IntfStatusLine: string;
    procedure RenderIntfCycle(const pPlan: TCycleFixPlan);
    procedure RenderImplCycle(const pPlan: TCycleFixPlan);
    // planning (no output)
    procedure PlanIntfCycle;
    function PlanImplCycle: TArray<TEdgeEval>;
    procedure PlanInversion(pEvals: TList<TEdgeEval>);
    function ProbeInversionMoves(var pEv: TEdgeEval; out pMoved: TArray<string>; out pMoveIds: TArray<Int64>;
      out pCount: Integer): Boolean;
    procedure PlanMemberHandOver(pEvals: TList<TEdgeEval>);
    procedure PlanMetaclassValue(pEvals: TList<TEdgeEval>);
    function SplitSurface(const pSurface: TEdgeSurface; pRoutines: Boolean): TEdgeSurface;
    procedure ComposeRoutines(var pSteps: TRecipeSteps; const pR1: TRecipeSteps; var pRefusal: TRecipeRefusal);
    procedure RenderComposedRoutines(const pDecl, pConsumer: string);
    function MetaclassSteps(const pEv: TEdgeEval; out pWhy: string): TRecipeSteps;
    function MetaclassArgType(const pCallee: string; pIndex: Integer; const pUsed: TArray<string>): string;
    function MetaclassTypeUnit(const pA: TPlanFile; pLine: Integer; const pFormal: string; out pWhy: string): TArray<string>;
    function IsMetaclassInversion: Boolean;
    procedure QualifiedClassRef(const pUnitStem: string; var pRefusal: TRecipeRefusal);
    procedure SettleIfaceName(const pSurface: TEdgeSurface; const pLeaf: TUntangleLeaf; const pUnitScopes: TArray<string>;
      var pSteps: TRecipeSteps; var pRefusal: TRecipeRefusal);
    procedure RenderMemberHandOver(pStep: Integer);
    procedure EmitMemberWrites(const pSetters: TArray<string>);
    function SurfaceClassList(const pSep: string): string;
    function SurfaceIfaceList(const pSep: string): string;
    procedure RenderMemberSurface(const pSurf: TMemberSurface);
    function InversionLeaf(const pSteps: TRecipeSteps): TUntangleLeaf;
    function LeavesProgramReason(const pSteps: TRecipeSteps): string;
    procedure RegisterDeclUnit;
    procedure MaterializeInversion;
    function IsInversionStem(const pStem: string): Boolean;
    function InversionDeclLines(const pStem: string): TArray<string>;
    procedure SettleInversionNames(const pEv: TEdgeEval; const pLeaf: TUntangleLeaf; var pSteps: TRecipeSteps;
      var pRefusal: TRecipeRefusal);
    procedure RenderInversion(pStep: Integer);
    function InversionStillUsed: string;
    function InversionNames: string;
    procedure CapturePlan(var pPlan: TCycleFixPlan);
    function BuildView(const pPlan: TCycleFixPlan): TCyclePlanView;
    procedure CaptureRefusals(var pPlan: TCycleFixPlan);
    procedure DumpPlanForTests(const pPlan: TCycleFixPlan);
    procedure RenderNoMechanicalCut(const pEvals: TArray<TEdgeEval>);
    procedure RenderRemedy;
    function ReindexCommand: string;
    function CyclesCommand(pPlan: Boolean): string;
    function KindLabel(const pItem: TMoveItem): string;
    function MemberNames: string;
    // IEdgeSurfaceSource (DRagLint.Report.CycleEdge); FidOfStem above is the fourth
    function Store: ISymbolStore;
    function FileLines(pFid: Int64): TArray<string>;
    function BindName(pFid: Int64; pLine: Integer; const pName: string; out pOwner: TSymbol;
      out pStem: string): Boolean;
    function IsSccStem(const pStem: string): Boolean;
    function MemberAccessOf(pRefId: Int64; out pAccess: TCallEdge): Boolean;
    // IEdgeSurfaceCache (DRagLint.Report.CycleEdge; lane 148 HP2B)
    function CachedRefsFromFile(pFid: Int64): TArray<TReference>;
    function CachedSymbolById(pId: Int64): TSymbol;
    function CachedChildByName(pParentId: Int64; const pName: string): TSymbol;
    function CachedNamesOfStem(const pStem: string): TDictionary<string, Boolean>;
    function NeedsToStem(pFid: Int64; const pStem: string): TArray<TNeed>;
    function ClassChainMember(pEnclosingId: Int64; const pName: string): Boolean;
  public
    constructor Create(const pStore: ISymbolStore; const pDbPath: string;
      const pSccs: TList<TArray<string>>; const pGraph: TCycleGraph; const pOut: TStrings;
      const pLibStore: ISymbolStore = nil);
    destructor Destroy; override;
    /// <summary>Computes the plan for one SCC without rendering.</summary>
    /// <param name="pCycleIndex">1-based index into the circular groups
    /// (DoCycles order).</param>
    /// <returns>The plan; the caller must call its Release.</returns>
    /// <remarks>Resets and refills the planner's per-cycle state, which then
    /// stays that of the returned plan until the next BuildPlan.</remarks>
    function BuildPlan(pCycleIndex: Integer): TCycleFixPlan;
    /// <summary>Renders the playbook for one SCC from a plan built by BuildPlan.</summary>
    /// <param name="pPlan">The plan the LAST BuildPlan call returned.</param>
    /// <exception cref="EInvalidOpException">Raised when pPlan is not the plan of the
    /// planner's current per-cycle state (another BuildPlan ran since).</exception>
    /// <remarks>The detail sections still read the planner's per-cycle state,
    /// which BuildPlan left in place; hence the guard.</remarks>
    procedure RenderPlan(const pPlan: TCycleFixPlan);
    function  IsCopyGroup(const pUnits: TArray<string>): Boolean;
    procedure Run;
    /// <summary>What the Fix it block (text) and fix object (JSON) say about one group.</summary>
    /// <param name="pPlan">The plan the LAST BuildPlan call returned.</param>
    /// <returns>Availability, commands, cuttable edges and the first refusal, all taken from pPlan.</returns>
    /// <remarks>Availability is the planner's verdict: a mechanical cut with no refusal. It does not
    /// build; the dry run checks the baseline. Part A groups run the Part B weighing once, only to
    /// name the follow-up edge.</remarks>
    function FixHintOf(const pPlan: TCycleFixPlan): TCycleFixHint;
    /// <summary>The project named in the Fix it commands; '' prints the placeholder `&lt;your.dproj&gt;`.</summary>
    property FixProject: string read FFixProject write FFixProject;
    /// <summary>True = the Fix it commands name --no-hub-surface, so the suggested command runs the same planner as the plan.</summary>
    property FixNoHubSurface: Boolean read FFixNoHubSurface write FFixNoHubSurface;
    /// <summary>Hub-SCC P6 prep: asked first per group by Run; True = the group is planned already.</summary>
    property GroupHook: TCycleGroupHook read FGroupHook write FGroupHook;
    /// <summary>The surface of every uses edge inside one SCC.</summary>
    /// <param name="pCycleIndex">1-based index into the circular groups.</param>
    /// <returns>One surface per edge A -&gt; B with A, B in the group and B in A's
    /// uses, in group order.</returns>
    /// <remarks>Resets the planner's per-cycle state to that group.</remarks>
    function EdgeSurfacesOf(pCycleIndex: Integer): TArray<TEdgeSurface>;
  end;

{ TCycleFixPlan }

procedure TCycleFixPlan.Release;
begin
  FreeAndNil(Edits);
end;

{ ---------------------------------------------------------------------------
  small text helpers
  --------------------------------------------------------------------------- }

function StemOfPath(const pPath: string): string;
begin
  Result:= LowerCase(ChangeFileExt(ExtractFileName(StringReplace(pPath, '/', '\', [rfReplaceAll])), ''));
end;

function UnitNameOfPath(const pPath: string): string;
begin
  Result:= ChangeFileExt(ExtractFileName(StringReplace(pPath, '/', '\', [rfReplaceAll])), '');
end;

function LineKey(pFid: Int64; pLine: Integer): string;
begin
  Result:= Format(CKeyFmt, [pFid, pLine]);
end;

function SectKey(pFid: Int64; pSect: TSect): string;
begin
  Result:= Format(CKeyFmt, [pFid, Ord(pSect)]);
end;

function IsIndented(const pLine: string): Boolean;
begin
  Result:= (pLine <> '') and CharInSet(pLine[1], [' ', #9]);
end;

function IsCommentOnly(const pLine: string): Boolean;
var
  T: string;
begin
  T:= Trim(pLine);
  if T = '' then Exit(True);
  if StartsStr('//', T) then Exit(True);
  if StartsStr('{', T) and EndsStr('}', T) then Exit(True);
  Result:= StartsStr('(*', T) and EndsStr('*)', T);
end;

/// Text of a line before its first comment (`//`, `{`, `(*`); quotes are honoured.
function CodePart(const pLine: string): string;
var
  InStr: Boolean;
  Pair : string;
begin
  InStr:= False;
  for var I:= 1 to Length(pLine) do
  begin
    if pLine[I] = '''' then InStr:= not InStr;
    if InStr then Continue;
    Pair:= Copy(pLine, I, 2);
    if (pLine[I] = '{') or (Pair = '//') or (Pair = '(*') then Exit(Copy(pLine, 1, I - 1));
  end;
  Result:= pLine;
end;

var
  GUtf8NoBom: TEncoding; // UTF-8 of a file without a BOM: its preamble is empty; owned by this unit

function SourceEncodingOf(const pBytes: TBytes; const pPath: string): TEncoding;
begin
  var Bom: Integer;
  Result:= TSourceFile.EncodingOf(pBytes, Bom, pPath);
  if (Result = TEncoding.UTF8) and (Bom = 0) then Result:= GUtf8NoBom;
end;

function DecodeSource(const pBytes: TBytes; out pEncoding: TEncoding; const pPath: string): string;
begin
  pEncoding:= SourceEncodingOf(pBytes, pPath);
  Result:= TSourceFile.DecodeText(pBytes, pPath);
end;

function EncodeSource(const pText: string; pEncoding: TEncoding; const pPath: string): TBytes;
const
  CUnreadable = #$FFFD; // what stands for bytes that are not valid in the encoding: the file's own are lost
begin
  var Old: TBytes:= if TFile.Exists(pPath) then TSourceFile.ReadAllBytes(pPath) else nil;
  var Why: string:= TSourceWrite.Refusal(pPath, Old, pText, pEncoding);
  if (Why = '') and pText.Contains(CUnreadable) then
    Why:= Format('the file holds a character that is not valid in its encoding and would be lost (line %d)',
      [1 + pText.Substring(0, pText.IndexOf(CUnreadable)).CountChar(#10)]);
  if (Why = '') and (Old <> nil) then
  begin { 2.14: bytes that do not come back, two spellings of one letter for example }
    var OldText: string;
    Why:= TTextFileFormat.Decode(Old, OldText, pPath).LossText;
  end;
  if Why <> '' then raise ETextNotWritten.Create(pPath + ': not written: ' + Why);
  Result:= pEncoding.GetPreamble + pEncoding.GetBytes(pText);
end;

function ReadSourceLines(const pPath: string): TArray<string>;
var
  Enc: TEncoding;
begin
  var Lines:= TStringList.Create;
  try
    Lines.Text:= DecodeSource(TSourceFile.ReadAllBytes(pPath), Enc, pPath);
    Result:= Lines.ToStringArray;
  finally
    Lines.Free;
  end;
end;

function LineAt(const pLines: TArray<string>; pLine: Integer): string;
begin
  Result:= if InRange(pLine, 1, Length(pLines)) then pLines[pLine - 1] else '';
end;

function SliceLines(const pLines: TArray<string>; const pRange: TLineRange): TArray<string>;
begin
  SetLength(Result, pRange.Last - pRange.First + 1);
  for var I:= pRange.First to pRange.Last do Result[I - pRange.First]:= LineAt(pLines, I);
end;

function DocStart(const pLines: TArray<string>; pLine: Integer): Integer;
begin
  Result:= pLine;
  while (Result > 1) and StartsStr('///', Trim(LineAt(pLines, Result - 1))) do Dec(Result);
end;

function FindKeywordLine(const pLines: TArray<string>; const pWord: string): Integer;
begin
  for var I:= 0 to High(pLines) do
    if SameText(Trim(CodePart(pLines[I])), pWord) then Exit(I + 1);
  Result:= 0;
end;

function IsBlockWord(const pText: string): Boolean;
begin
  Result:= MatchText(Trim(CodePart(pText)), CBlockWords);
end;

/// Count of leading blanks / tabs of pLine.
function IndentOf(const pLine: string): Integer;
begin
  Result:= 0;
  while (Result < Length(pLine)) and CharInSet(pLine[Result + 1], [' ', #9]) do Inc(Result);
end;

/// The `type` / `var` / `const` line that opens the block holding pFirst, or 0: the nearest
/// column-1 block word above, or (W6 C6) an indented one indented LESS than pFirst -- a nested
/// class section (`  var` inside a class body) sits at or beyond the declaration's indent.
function HeaderOf(const pLines: TArray<string>; pFirst: Integer): Integer;
var
  L: Integer;
begin
  var Depth:= IndentOf(LineAt(pLines, pFirst));
  L:= pFirst - 1;
  while L >= 1 do
  begin
    var S:= LineAt(pLines, L);
    if not IsCommentOnly(S) then
    begin
      if not IsIndented(S) then Break;
      if (IndentOf(S) < Depth) and IsBlockWord(S) then Exit(L);
    end;
    Dec(L);
  end;
  Result:= if (L >= 1) and IsBlockWord(LineAt(pLines, L)) then L else 0;
end;

/// First line after pHeader that is indented no deeper than pHeader (a column-1 header: the
/// first column-1 construct).
function BlockEnd(const pLines: TArray<string>; pHeader: Integer): Integer;
var
  L: Integer;
begin
  var Depth:= IndentOf(LineAt(pLines, pHeader));
  L:= pHeader + 1;
  while (L <= Length(pLines)) and (IsCommentOnly(LineAt(pLines, L)) or
    (IsIndented(LineAt(pLines, L)) and (IndentOf(LineAt(pLines, L)) > Depth))) do Inc(L);
  Result:= L;
end;

/// W6 C6: the keyword of a declaration that opens its own line (`var GX: Integer = 2;`,
/// `type TR = record`), or ''. A one-line declaration must end the line: `var A: T; B: T;`
/// would carry B along, so it answers ''.
function SameLineKeyword(const pLine, pName: string; pOneLine: Boolean): string;
begin
  var Code:= Trim(CodePart(pLine));
  var M   := TNameRegEx.Match(Code, '^(type|var|const)\s+' + pName + '\b', [roIgnoreCase]);
  if not M.Success then Exit('');
  if pOneLine then
  begin
    var Bare:= TNameRegEx.Replace(Code, '''[^'']*''', '');
    if Pos(';', Bare) <> Length(Bare) then Exit('');
  end;
  Result:= LowerCase(M.Groups[1].Value);
end;

function RangeText(const pRanges: TArray<TLineRange>): string;
var
  S: TStringBuilder;
begin
  S:= TStringBuilder.Create;
  try
    for var R in pRanges do
    begin
      if S.Length > 0 then S.Append(', ');
      if R.First = R.Last then S.Append(R.First)
      else S.Append(R.First).Append('-').Append(R.Last);
    end;
    Result:= S.ToString;
  finally
    S.Free;
  end;
end;

function OneRange(pFirst, pLast: Integer): TLineRange;
begin
  Result.First:= pFirst;
  Result.Last := pLast;
end;

function WithRange(const pFirst: TLineRange; const pRest: TArray<TLineRange>): TArray<TLineRange>;
begin
  SetLength(Result, Length(pRest) + 1);
  Result[0]:= pFirst;
  for var I:= 0 to High(pRest) do Result[I + 1]:= pRest[I];
end;

function PrependBlank(const pLines: TArray<string>): TArray<string>;
begin
  SetLength(Result, Length(pLines) + 1);
  Result[0]:= '';
  for var I:= 0 to High(pLines) do Result[I + 1]:= pLines[I];
end;

function InRanges(pLine: Integer; const pRanges: TArray<TLineRange>): Boolean;
begin
  for var R in pRanges do
    if InRange(pLine, R.First, R.Last) then Exit(True);
  Result:= False;
end;

function QuoteList(const pNames: TArray<string>): string;
var
  Shown: TList<string>;
begin
  Shown:= TList<string>.Create;
  try
    for var I:= 0 to Min(High(pNames), CMaxNamesShown - 1) do Shown.Add('`' + pNames[I] + '`');
    Result:= string.Join(', ', Shown.ToArray);
  finally
    Shown.Free;
  end;
  if Length(pNames) > CMaxNamesShown then Result:= Result + Format(' and %d more', [Length(pNames) - CMaxNamesShown]);
end;

procedure AddUnique(pList: TList<string>; const pText: string);
begin
  for var S in pList do
    if SameText(S, pText) then Exit;
  pList.Add(pText);
end;

function StemOfEntry(const pEntry: string): string;
var
  P: Integer;
begin
  P:= Pos(' in ', LowerCase(pEntry));
  Result:= if P > 0 then LowerCase(Trim(Copy(pEntry, 1, P - 1))) else LowerCase(Trim(pEntry));
end;

function SectLabel(pSect: TSect): string;
begin
  case pSect of
    scIntf: Result:= 'interface';
    scImpl: Result:= 'implementation';
  else
    Result:= 'program uses';
  end;
end;

function FormatUses(const pEntries: TArray<string>): TArray<string>;
begin
  SetLength(Result, Length(pEntries) + 1);
  Result[0]:= 'uses';
  for var I:= 0 to High(pEntries) do
    Result[I + 1]:= CEntryIndent + pEntries[I] + (if I = High(pEntries) then ';' else ',');
end;

{ ---------------------------------------------------------------------------
  E18 T3a: minimal edits to an EXISTING uses clause, computed over TUsesLexer
  tokens. The lexer treats comments as trivia, and only tokens -- plus a BLANK
  gap between two deleted tokens -- are ever deleted, so every comment
  survives. Add = `, <Unit>` after the last entry (before the `;` when a
  directive sits between the two). Remove = the entry and ONE separator: the
  following one (its line then goes away whole), or the preceding one when the
  following side holds a directive or a comment parts the entry from it while the
  preceding one is adjacent; the LAST entry takes the preceding separator and the
  `;`, which moves to the entry before (T17b D3). An entry in a
  conditional region, or a directive inside the span a removal deletes,
  refuses with `directive`; a directive elsewhere in the clause does not.
  Lane 148 CY: a single-branch region whose entries are ALL removed goes whole,
  guard included (DropGuardedBlocks).
  --------------------------------------------------------------------------- }
type
  TOfsSpan = record
    Start: Integer;
    Stop : Integer;
  end;

const
  CClauseBreak = #13#10;
  CRefDirective = 'directive';
  CRefManual    = 'manual-edit';

function OfsSpan(pStart, pStop: Integer): TOfsSpan;
begin
  Result.Start:= pStart;
  Result.Stop := pStop;
end;

{ The first `uses` clause (`contains` in a package) of the lexer's text, read by UnitRules' ParseClause
  (one uses grammar); Present = False when there is none or it does not parse. }
function ScanClause(pLex: TUsesLexer): TUsesClause;
var
  T: TTok;
begin
  Result:= Default(TUsesClause);
  repeat
    T:= pLex.Next;
  until (T.Kind = tkEof) or ((T.Kind = tkIdent) and not T.Escaped and MatchText(T.Text, ['uses', 'contains']));
  if (T.Kind = tkEof) or not ParseClause(pLex, T, Result) then Result.Present:= False;
end;

{ True when the entry span holds anything but its own tokens -- a comment or a
  directive -- asked of the lexer, so an `in 'path'` literal holding `{` or
  `//` is just a string. }
function EntryHasTrivia(const pText: string; const pE: TUsesEntry): Boolean;
var
  Lex : TUsesLexer;
  T   : TTok;
  Body: string;
  At  : Integer;
begin
  Body:= Copy(pText, pE.Start, pE.Stop - pE.Start);
  Lex := TUsesLexer.Create(Body);
  try
    At:= 1;
    Result:= False;
    repeat
      T:= Lex.Next;
      if Trim(Copy(Body, At, T.Start - At)) <> '' then Result:= True;
      At:= T.Stop;
    until Result or (T.Kind = tkEof);
  finally
    Lex.Free;
  end;
end;

{ Deletes the token spans pSpans (ascending) from pText, and every gap between
  two of them that is blank -- a gap holding a comment stays. pEatBlanks also
  deletes the spaces / tabs right after the last span. }
procedure DeleteSpans(var pText: string; const pSpans: array of TOfsSpan; pEatBlanks: Boolean);
var
  Runs: TList<TOfsSpan>;
  Cur : TOfsSpan;
begin
  Runs:= TList<TOfsSpan>.Create;
  try
    Cur:= pSpans[0];
    for var I:= 1 to High(pSpans) do
      if Trim(Copy(pText, Cur.Stop, pSpans[I].Start - Cur.Stop)) = '' then Cur.Stop:= pSpans[I].Stop
      else
      begin
        Runs.Add(Cur);
        Cur:= pSpans[I];
      end;
    if pEatBlanks then
      while (Cur.Stop <= Length(pText)) and CharInSet(pText[Cur.Stop], [' ', #9]) do Inc(Cur.Stop);
    Runs.Add(Cur);
    for var I:= Runs.Count - 1 downto 0 do Delete(pText, Runs[I].Start, Runs[I].Stop - Runs[I].Start);
  finally
    Runs.Free;
  end;
end;

{ Adds pEntry after the last entry; returns the refusal kind or ''. }
function AddClauseEntry(var pText: string; pLex: TUsesLexer; const pScan: TUsesClause; const pEntry: string): string;
var
  L        : TUsesEntry;
  At       : Integer;
  LineStart: Integer;
  Indent   : string;
begin
  if pScan.Semi.Depth > 0 then Exit(CRefDirective);
  L := pScan.Entries[High(pScan.Entries)];
  L.Start:= L.Start - Ord(L.Escaped);
  At:= if pLex.DirectiveIn(L.Stop, pScan.Semi.Start) then pScan.Semi.Start else L.Stop;
  LineStart:= L.Start;
  while (LineStart > 1) and not CharInSet(pText[LineStart - 1], [#10, #13]) do Dec(LineStart);
  Indent:= Copy(pText, LineStart, L.Start - LineStart);
  { one entry per line stays one entry per line; an inline clause stays inline }
  if (Trim(Indent) = '') and (LineStart > pScan.UsesTok.Stop) then Insert(',' + CClauseBreak + Indent + pEntry, pText, At)
  else Insert(', ' + pEntry, pText, At);
  Result:= '';
end;

{ True when entry pIdx has a preceding separator that a removal may take (outside a
  conditional, no directive up to the entry's end) with only blanks between the two. }
function PrevAdjacent(const pText: string; pLex: TUsesLexer; const pScan: TUsesClause; pIdx: Integer): Boolean;
begin
  if pIdx = 0 then Exit(False);
  var S:= pScan.Commas[pIdx - 1];
  var E:= pScan.Entries[pIdx];
  E.Start:= E.Start - Ord(E.Escaped);
  Result:= (S.Depth = 0) and not pLex.DirectiveIn(S.Start, E.Stop) and (Trim(Copy(pText, S.Stop, E.Start - S.Stop)) = '');
end;

{ Removes entry pIdx with one separator; returns the refusal kind or ''. }
function RemoveClauseEntry(var pText: string; pLex: TUsesLexer; const pScan: TUsesClause; pIdx: Integer): string;
var
  E: TUsesEntry;
  S: TTok;
begin
  E:= pScan.Entries[pIdx];
  if E.Depth > 0 then Exit(CRefDirective);
  if EntryHasTrivia(pText, E) then Exit(CRefManual);
  E.Start:= E.Start - Ord(E.Escaped);  { an '&ident' entry's span starts at its '&' }
  Result:= CRefDirective;
  if Length(pScan.Entries) = 1 then
  begin
    { the last entry goes: so does the clause }
    if not pLex.DirectiveIn(pScan.UsesTok.Start, pScan.Semi.Stop) then
    begin
      DeleteSpans(pText, [OfsSpan(pScan.UsesTok.Start, pScan.UsesTok.Stop), OfsSpan(E.Start, E.Stop),
        OfsSpan(pScan.Semi.Start, pScan.Semi.Stop)], True);
      Result:= '';
    end;
  end
  else if (pIdx = High(pScan.Entries)) and (pScan.Commas[pIdx - 1].Depth = 0) and (pScan.Semi.Depth = 0) and
    not pLex.DirectiveIn(pScan.Entries[pIdx - 1].Stop, pScan.Semi.Stop) then
  begin
    { T17b D3: the last entry goes with its separator AND the `;`, which moves to the
      entry before -- so neither a leading-comma clause (`  , X` / `  , Y;`) nor a
      comment line before the entry leaves a line holding only `;` }
    S:= pScan.Commas[pIdx - 1];
    DeleteSpans(pText, [OfsSpan(S.Start, S.Stop), OfsSpan(E.Start, E.Stop),
      OfsSpan(pScan.Semi.Start, pScan.Semi.Stop)], False);
    Insert(';', pText, pScan.Entries[pIdx - 1].Stop);
    Result:= '';
  end
  else if (pIdx < High(pScan.Entries)) and (pScan.Commas[pIdx].Depth = 0) and
    not pLex.DirectiveIn(E.Start, pScan.Commas[pIdx].Stop) and
    ((Trim(Copy(pText, E.Stop, pScan.Commas[pIdx].Start - E.Stop)) = '') or not PrevAdjacent(pText, pLex, pScan, pIdx)) then
  begin
    { the following separator -- unless a comment parts the entry from it while the
      preceding one is adjacent (T17b D3: `  , X` then `  // why` then `  , Y` lost
      X and the comma before Y, leaving a line `  , `) }
    S:= pScan.Commas[pIdx];
    DeleteSpans(pText, [OfsSpan(E.Start, E.Stop), OfsSpan(S.Start, S.Stop)], True);
    Result:= '';
  end
  else if (pIdx > 0) and (pScan.Commas[pIdx - 1].Depth = 0) and not pLex.DirectiveIn(pScan.Commas[pIdx - 1].Start, E.Stop) then
  begin
    S:= pScan.Commas[pIdx - 1];
    DeleteSpans(pText, [OfsSpan(S.Start, S.Stop), OfsSpan(E.Start, E.Stop)], False);
    Result:= '';
  end;
end;

function IndexOfEntry(const pScan: TUsesClause; const pStem: string): Integer;
begin
  for var I:= 0 to High(pScan.Entries) do
    if SameText(pScan.Entries[I].Name, pStem) then Exit(I);
  Result:= -1;
end;

{ Lane 148 CY (fabcyc case 9): a removed entry inside a SINGLE-BRANCH conditional region
  `$IFDEF X ... $ENDIF` (also IFNDEF / IF / IFOPT, closed by ENDIF or IFEND; no ELSE or ELSEIF,
  no nesting, no other directive inside) goes as a block WITH its guard when every entry of the region
  is removed too. Sound: in the configuration the index parsed (the build's), the region is active (its
  entries are edges) and the build proves the result; in the other one the region was never compiled,
  before or after. Deletes the regions from pText (last first), takes their stems out of pDels and
  rescans: the clause must still parse, holding exactly the other entries in order; otherwise pText and
  pDels are left as they were (the caller then refuses `directive` as before). Returns True when one or
  more regions went. }
{ Lane 148 CY: the single-branch region around entry pE of pOrig in pText -- the directive before the entry
  opens it (IFDEF / IFNDEF / IF / IFOPT), the next one after it closes it (ENDIF / IFEND), inside the clause,
  with no other brace (an ELSE, a nested IF, a comment) between the two. pSpan = from the opening brace to
  just past the closing one. False when the shape is anything else. }
function GuardRegionOf(const pText: string; const pOrig: TUsesClause; const pE: TUsesEntry; out pSpan: TOfsSpan): Boolean;
const
  COpenRx  = '^\{\$(IFDEF|IFNDEF|IF|IFOPT)\b[^}]*\}$';
  CCloseRx = '^\{\$(ENDIF|IFEND)\b[^}]*\}$';
begin
  pSpan:= OfsSpan(0, 0);
  var OpenAt := LastDelimiter('{', Copy(pText, 1, pE.Start - 1));
  var CloseAt:= Pos('{$', pText, pE.Stop);
  var OpenEnd := if OpenAt > 0 then Pos('}', pText, OpenAt) else 0;
  var CloseEnd:= if CloseAt > 0 then Pos('}', pText, CloseAt) else 0;
  var InClause:= (OpenAt > pOrig.UsesTok.Stop) and (CloseAt > 0) and (CloseAt < pOrig.Semi.Start);
  var Closed  := (OpenEnd > 0) and (CloseEnd > 0);
  Result:= InClause and Closed;
  Result:= Result and TNameRegEx.IsMatch(Copy(pText, OpenAt, OpenEnd - OpenAt + 1), COpenRx, [roIgnoreCase]);
  Result:= Result and TNameRegEx.IsMatch(Copy(pText, CloseAt, CloseEnd - CloseAt + 1), CCloseRx, [roIgnoreCase]);
  Result:= Result and not Copy(pText, OpenEnd + 1, CloseAt - OpenEnd - 1).Contains('{');
  if Result then pSpan:= OfsSpan(OpenAt, CloseEnd + 1);
end;

{ 150 CY1 (EX2 150 row, cycles half): the 1-based file line of offset pOfs of pText, the clause text that starts on
  file line pFirstLine (lines joined by CClauseBreak). }
function ClauseLineOf(const pText: string; pOfs, pFirstLine: Integer): Integer;
begin
  Result:= pFirstLine;
  var At:= Pos(CClauseBreak, pText);
  while (At > 0) and (At < pOfs) do
  begin
    Inc(Result);
    At:= Pos(CClauseBreak, pText, At + Length(CClauseBreak));
  end;
end;

{ 150 CY1 (EX2 150 row, cycles half): GuardRegionOf with the region's SHAPE read from the pp_regions rows of the file
  (pRegions, non-empty) instead of from the braces alone: the innermost branch holding the entry's line must be branch 0
  of an IFDEF / IFNDEF / IF / IFOPT region with no ELSE / ELSEIF branch and no region nested in it, and the braces
  GuardRegionOf finds must sit on that branch's StartLine (opener) and EndLine (closer). The table carries lines, not
  columns, so the text still locates the braces (pSpan) and still refuses any other brace between them. False when the
  table and the text disagree. }
function GuardRegionByTable(const pText: string; const pOrig: TUsesClause; const pE: TUsesEntry;
  const pRegions: TArray<TPpRegionRow>; pFirstLine: Integer; out pSpan: TOfsSpan): Boolean;
begin
  Result:= GuardRegionOf(pText, pOrig, pE, pSpan);
  if not Result then Exit;
  var Line:= ClauseLineOf(pText, pE.Start, pFirstLine);
  var Hit := -1;
  for var I:= 0 to High(pRegions) do
    if (pRegions[I].StartLine <= Line) and (pRegions[I].EndLine >= Line) and
      ((Hit < 0) or (pRegions[I].Nesting > pRegions[Hit].Nesting)) then Hit:= I;
  Result:= (Hit >= 0) and (pRegions[Hit].Branch = 0) and
    MatchText(pRegions[Hit].Directive, ['ifdef', 'ifndef', 'if', 'ifopt']) and
    (ClauseLineOf(pText, pSpan.Start, pFirstLine) = pRegions[Hit].StartLine) and
    (ClauseLineOf(pText, pSpan.Stop - 1, pFirstLine) = pRegions[Hit].EndLine);
  for var X in pRegions do
    if Result and (Hit >= 0) and (((X.Region = pRegions[Hit].Region) and (X.Branch > 0)) or (X.Parent = pRegions[Hit].Region)) then
      Result:= False;
  if not Result then pSpan:= OfsSpan(0, 0);
end;

{ Lane 148 CY: deletes region pR from pText -- mid-line (`A $IFDEF X, B $ENDIF;`) with the blanks before it,
  at a line start with the blanks after it. }
procedure DeleteRegion(var pText: string; const pR: TOfsSpan);
begin
  var Start:= pR.Start;
  var Stop := pR.Stop;
  while (Start > 1) and CharInSet(pText[Start - 1], [' ', #9]) do Dec(Start);
  if (Start = 1) or CharInSet(pText[Start - 1], [#10, #13]) then
  begin
    Start:= pR.Start;
    while (Stop <= Length(pText)) and CharInSet(pText[Stop], [' ', #9]) do Inc(Stop);
  end;
  Delete(pText, Start, Stop - Start);
end;

{ Lane 148 CY: True when the first uses clause of pText still parses (its `;` outside any conditional) and holds
  exactly the entries of pOrig whose lower-cased names are not in pGone, in their order. }
function ClauseKeepsOthers(const pText: string; const pOrig: TUsesClause; pGone: TList<string>): Boolean;
var
  Lex: TUsesLexer;
  Cur: TUsesClause;
begin
  Lex:= TUsesLexer.Create(pText);
  try
    Cur:= ScanClause(Lex);
  finally
    Lex.Free;
  end;
  Result:= Cur.Present and (Cur.Semi.Depth = 0);
  var K:= 0;
  for var E in pOrig.Entries do
    if Result and not pGone.Contains(LowerCase(E.Name)) then
    begin
      Result:= (K <= High(Cur.Entries)) and SameText(Cur.Entries[K].Name, E.Name);
      Inc(K);
    end;
  Result:= Result and (K = Length(Cur.Entries));
end;

function DropGuardedBlocks(var pText: string; const pOrig: TUsesClause; var pDels: TArray<string>;
  const pAdds: TArray<string>; const pRegions: TArray<TPpRegionRow>; pFirstLine: Integer): Boolean;
var
  Text   : string;
  Dels   : TList<string>;
  Gone   : TList<string>;
  Regions: TList<TOfsSpan>;
begin
  Result:= False;
  if not pOrig.Present or (pOrig.Semi.Depth > 0) then Exit;
  Text   := pText;
  Dels   := TList<string>.Create;
  Gone   := TList<string>.Create;
  Regions:= TList<TOfsSpan>.Create;
  try
    Dels.AddRange(pDels);
    for var I:= 0 to High(pOrig.Entries) do
    begin
      var E:= pOrig.Entries[I];
      if (E.Depth <> 1) or (IndexOfEntry(pOrig, E.Name) <> I) then Continue;
      var Removed:= False;
      for var D in Dels do Removed:= Removed or SameText(D, E.Name);
      for var A in pAdds do Removed:= Removed and not SameText(StemOfEntry(A), E.Name);
      if not Removed then Exit;  { a guarded entry that stays: the block cannot go whole }
      var Span: TOfsSpan;
      { 150 CY1: the pp_regions rows decide the region's shape when the index has them (schema-23 DB / scan: the text) }
      if Length(pRegions) > 0 then
      begin
        if not GuardRegionByTable(Text, pOrig, E, pRegions, pFirstLine, Span) then Exit;
      end
      else if not GuardRegionOf(Text, pOrig, E, Span) then Exit;
      if (Regions.Count > 0) and (Regions.Last.Start = Span.Start) then Continue;  { the region's next entry }
      Regions.Add(Span);
    end;
    { every entry inside a region is removed, and named once }
    var Bad:= Regions.Count = 0;
    for var E in pOrig.Entries do
      for var R in Regions do
        if (E.Start >= R.Start) and (E.Stop <= R.Stop) then
        begin
          Bad:= Bad or (E.Depth <> 1) or Gone.Contains(LowerCase(E.Name));
          Gone.Add(LowerCase(E.Name));
        end;
    for var I:= Regions.Count - 1 downto 0 do DeleteRegion(Text, Regions[I]);
    if Bad or not ClauseKeepsOthers(Text, pOrig, Gone) then Exit;
    for var I:= Dels.Count - 1 downto 0 do
      if Gone.Contains(LowerCase(Dels[I])) then Dels.Delete(I);
    pText:= Text;
    pDels:= Dels.ToArray;
    Result:= True;
  finally
    Regions.Free;
    Gone.Free;
    Dels.Free;
  end;
end;

{ The ONE minimal edit applying pAdds (entry texts) and pDels (stems) to the
  existing uses clause whose `uses` keyword is on line pUsesLine. Adds go
  first, so a removal never empties a clause that gains an entry. First = 0
  when nothing changes; a refusal is an ekManual edit on the line it names,
  its Refusal the kind. }
function ClauseEdit(const pLines: TArray<string>; pUsesLine: Integer; const pSectLabel: string;  // dl:ok cyclomatic-complexity@2343 -- REVIEWED 2026-11-22 SLZ-S07: cyclomatic-complexity measured cyclomatic complexity 38 (max 30), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  const pAdds, pDels: TArray<string>; const pMoved: TArray<string> = nil; const pRegions: TArray<TPpRegionRow> = nil): TFileEdit;
var
  Why   : string;           // lane 149 CYB: a named reason that replaces the generic one
  Old   : TArray<string>;
  Src   : string;           // the clause onward, unedited
  Text  : string;           // the same, as the ops edit it
  Orig  : TUsesClause;
  Cur   : TUsesClause;
  Lex   : TUsesLexer;
  Ops   : TList<string>;  // '+entry' / '-stem', in order
  Kind  : string;
  BadOfs: Integer;
  Pre   : Integer;
  Suf   : Integer;
  Mid   : TList<string>;
begin
  Result:= Default(TFileEdit);
  Old   := Copy(pLines, pUsesLine - 1, MaxInt);
  Src   := string.Join(CClauseBreak, Old);
  Text  := Src;
  Kind  := '';
  Lex   := TUsesLexer.Create(Src);
  try
    Orig:= ScanClause(Lex);
  finally
    Lex.Free;
  end;
  BadOfs:= if Orig.Present then Orig.UsesTok.Start else 1;
  if not Orig.Present then Kind:= CRefManual;
  var Dels:= Copy(pDels);
  Why:= '';
  { lane 149 CYB (case 9 extension): an entry of a conditional region that MOVES to the other section would
    lose its guard there (become unconditional) -- refused with that reason, never dropped with its guard }
  if Kind = '' then
    for var E in Orig.Entries do
      if (Why = '') and (E.Depth > 0) and MatchText(E.Name, pDels) and MatchText(E.Name, pMoved) then
      begin
        Kind  := CRefDirective;
        BadOfs:= E.Start;
        Why   := Format('`%s` moves from this section to the other one but sits in a conditional region: the ' +
          'region would have to move with it, or the entry would become unconditional there', [E.Name]);
      end;
  // lane 148 CY: removed entries of a single-branch $IFDEF region go with their guard
  if Kind = '' then DropGuardedBlocks(Text, Orig, Dels, pAdds, pRegions, pUsesLine);
  Ops:= TList<string>.Create;
  try
    if Kind = '' then
    begin
      for var S in pAdds do
      begin
        var I:= IndexOfEntry(Orig, StemOfEntry(S));
        if I < 0 then Ops.Add('+' + S);
      end;
      { a stem both removed and added again stays where it is }
      for var S in Dels do
        if IndexOfEntry(Orig, S) >= 0 then
        begin
          var Readded:= False;
          for var A in pAdds do Readded:= Readded or SameText(StemOfEntry(A), S);
          if not Readded then Ops.Add('-' + S);
        end;
    end;
    for var Op in Ops do
    begin
      Lex:= TUsesLexer.Create(Text);
      try
        Cur:= ScanClause(Lex);
        if not Cur.Present then Kind:= CRefManual
        else if Op[1] = '+' then
        begin
          Kind:= AddClauseEntry(Text, Lex, Cur, Copy(Op, 2, MaxInt));
          BadOfs:= Orig.Semi.Start;
        end
        else
        begin
          { both indexes exist by construction (a removal is queued only for an
            entry of Orig, and adds never remove one) -- refuse, never index -1 }
          var InCur := IndexOfEntry(Cur, Copy(Op, 2, MaxInt));
          var InOrig:= IndexOfEntry(Orig, Copy(Op, 2, MaxInt));
          if (InCur < 0) or (InOrig < 0) then Kind:= CRefManual
          else
          begin
            Kind  := RemoveClauseEntry(Text, Lex, Cur, InCur);
            BadOfs:= Orig.Entries[InOrig].Start;
          end;
        end;
      finally
        Lex.Free;
      end;
      if Kind <> '' then Break;
    end;
  finally
    Ops.Free;
  end;
  if Kind <> '' then
  begin
    { the line the refusal names, counted in the UNEDITED clause }
    Result.Kind   := ekManual;
    Result.Refusal:= Kind;
    Result.First  := pUsesLine;
    for var I:= 1 to BadOfs - 1 do
      if Src[I] = #10 then Inc(Result.First);
    Result.Last   := Result.First;
    Result.Note   := Format('refused: %s -- the %s uses clause, line %d, cannot be edited token by token (%s). ' +
      'Edit it by hand: remove %s; add %s.', [Kind, pSectLabel, Result.First,
      (if Why <> '' then Why else if Kind = CRefDirective then 'the edit would touch a compiler directive or a conditional entry'
       else 'a comment inside an entry, or a clause shape the lexer does not read'),
      (if Length(pDels) > 0 then QuoteList(pDels) else 'nothing'), (if Length(pAdds) > 0 then QuoteList(pAdds) else 'nothing')]);
    Exit;
  end;
  var Fresh:= Text.Split([CClauseBreak]);
  Pre:= 0;
  while (Pre < Length(Old)) and (Pre < Length(Fresh)) and (Old[Pre] = Fresh[Pre]) do Inc(Pre);
  Suf:= 0;
  while (Suf < Length(Old) - Pre) and (Suf < Length(Fresh) - Pre) and (Old[High(Old) - Suf] = Fresh[High(Fresh) - Suf]) do
    Inc(Suf);
  Mid:= TList<string>.Create;
  try
    { a line an edit left blank goes away with it }
    for var I:= Pre to High(Fresh) - Suf do
      if Trim(Fresh[I]) <> '' then Mid.Add(Fresh[I]);
    if (Length(Old) - Pre - Suf = 0) and (Mid.Count = 0) then Exit;
    Result.NewLines:= Mid.ToArray;
  finally
    Mid.Free;
  end;
  if Length(Old) - Pre - Suf = 0 then
  begin
    Result.Kind := ekInsertAfter;
    Result.First:= pUsesLine + Pre - 1;
    Result.Last := Result.First;
  end
  else
  begin
    Result.Kind := if Length(Result.NewLines) = 0 then ekDelete else ekReplace;
    Result.First:= pUsesLine + Pre;
    Result.Last := pUsesLine + Length(Old) - Suf - 1;
  end;
end;

function SortedInts(pList: TList<Integer>): TArray<Integer>;
begin
  pList.Sort;
  Result:= pList.ToArray;
end;

/// Coarse layer of a path, to flag an inverted dependency (COMMON -> CLIENT/SERVER).
function LayerOfPath(const pPath: string): string;
begin
  if ContainsText(pPath, '\common\') then Exit('COMMON');
  if ContainsText(pPath, '\client\') then Exit('CLIENT');
  if ContainsText(pPath, '\server\') then Exit('SERVER');
  Result:= '';
end;

function SectOf(const pF: TPlanFile; pLine: Integer): TSect;
begin
  if pF.IsProgram then Exit(scProg);
  if (pF.ImplLine > 0) and (pLine >= pF.ImplLine) then Exit(scImpl);
  Result:= scIntf;
end;

type
  TTypeSite = (tsParam, tsResult, tsOther);

{ E18 T7 F5: where the type name at column pCol of line pLine sits. tsParam: a
  parameter of a routine header (pParam = the group before the colon, e.g.
  `const a, b`); tsResult: a function result; tsOther: anything else (a field, a
  variable, a cast, a generic argument, a procedural type's parameter). The header
  is read backwards up to CMaxHeaderLines lines for the unmatched `(`. }
function TypeSiteAt(const pLines: TArray<string>; pLine, pCol: Integer; out pParam: string): TTypeSite;
const
  CMaxHeaderLines = 30;
var
  S, Tail, Head: string;
  Depth, L, Open: Integer;
begin
  pParam:= '';
  S:= TrimRight(Copy(CodePart(LineAt(pLines, pLine)), 1, pCol - 1));
  if not EndsStr(':', S) then Exit(tsOther);
  S:= TrimRight(Copy(S, 1, Length(S) - 1));
  if EndsStr(')', S) or TNameRegEx.IsMatch(S, '\bfunction\s+[\w.<>]+$', [roIgnoreCase]) then Exit(tsResult);
  Tail := '';
  Depth:= 0;
  L    := pLine;
  Open := 0;
  while Open = 0 do
  begin
    for var I:= Length(S) downto 1 do
    begin
      if S[I] = ')' then Inc(Depth)
      else if (S[I] = '(') and (Depth > 0) then Dec(Depth)
      else if S[I] = '(' then
      begin
        Open:= I;
        Break;
      end;
    end;
    if Open > 0 then Break;
    Tail:= S + ' ' + Tail;
    Dec(L);
    if (L < 1) or (pLine - L > CMaxHeaderLines) then Exit(tsOther);
    S:= CodePart(LineAt(pLines, L));
    if IsBlockWord(S) or SameText(Trim(S), 'begin') then Exit(tsOther);
  end;
  Head:= TrimRight(Copy(S, 1, Open - 1));
  if not TNameRegEx.IsMatch(Head, '\b(procedure|function|constructor|destructor|operator)\s+[\w.<>, ]+$', [roIgnoreCase]) then
    Exit(tsOther);
  Tail:= Copy(S, Open + 1, MaxInt) + ' ' + Tail;
  pParam:= Trim(Copy(Tail, LastDelimiter(';', Tail) + 1, MaxInt));
  Result:= tsParam;
end;

{ E18 T7 F5: the end of a routine's implementation header in lines pFirst..pLast:
  the first `;` outside the parameter list (pLine, pCol). False when none. }
function HeaderEnd(const pLines: TArray<string>; pFirst, pLast: Integer; out pLine, pCol: Integer): Boolean;
var
  Depth: Integer;
begin
  Depth:= 0;
  for var L:= pFirst to pLast do
  begin
    var Code:= CodePart(LineAt(pLines, L));
    for var I:= 1 to Length(Code) do
      if Code[I] = '(' then Inc(Depth)
      else if Code[I] = ')' then Dec(Depth)
      else if (Code[I] = ';') and (Depth = 0) then
      begin
        pLine:= L;
        pCol := I;
        Exit(True);
      end;
  end;
  pLine := 0;
  pCol  := 0;
  Result:= False;
end;

{ E18 T7 F5: the occurrence of a name at pIndex (length pLen) in pCode is a
  receiver (`p.`) or one side of a nil test (`p = nil`, `p <> nil`, `nil = p`). }
function IsReceiverOrNilTest(const pCode: string; pIndex, pLen: Integer): Boolean;
begin
  var Rest  := Copy(pCode, pIndex + pLen, MaxInt);
  var Before:= Copy(pCode, 1, pIndex - 1);
  Result:= TNameRegEx.IsMatch(Rest, '^\s*\.') or TNameRegEx.IsMatch(Rest, '^\s*(=|<>)\s*nil\b', [roIgnoreCase]) or
    TNameRegEx.IsMatch(Before, '\bnil\s*(=|<>)\s*$', [roIgnoreCase]);
end;

{ Whether pIds holds pId. }
function HasId(pId: Int64; const pIds: TArray<Int64>): Boolean;
begin
  for var Id in pIds do
    if Id = pId then Exit(True);
  Result:= False;
end;

{ E18 T7 R3: the order the recipes are preferred in (lower first). }
function RecipeRank(pRecipe: TCutRecipe): Integer;
begin
  case pRecipe of
    crMoveGlobals     : Result:= 0;
    crRoutineInversion: Result:= 1;
    crMemberInterface : Result:= 2;
  else
    Result:= MaxInt;
  end;
end;

{ B4-f: a base-class move ranks after R2 (it moves fields out of the class; an interface moves nothing). }
function EvalRank(const pEv: TEdgeEval): Integer;
begin
  Result:= if pEv.ViaBase then RecipeRank(crMemberInterface) + 1 else RecipeRank(pEv.Recipe);
end;

{ E18 T7 R3: pEv is a better cut than pBest -- the preferred recipe, then the
  fewest surface members, then the fewest surface refs, then the lower recipe
  cost; an empty pBest loses to any edge a recipe applies to. }
function BetterCut(const pEv, pBest: TEdgeEval): Boolean;
begin
  if pEv.Recipe = crNone then Exit(False);
  if pBest.FromStem = '' then Exit(True);
  if EvalRank(pEv) <> EvalRank(pBest) then Exit(EvalRank(pEv) < EvalRank(pBest));
  if Length(pEv.Surface.Members) <> Length(pBest.Surface.Members) then
    Exit(Length(pEv.Surface.Members) < Length(pBest.Surface.Members));
  if Length(pEv.Surface.Refs) <> Length(pBest.Surface.Refs) then
    Exit(Length(pEv.Surface.Refs) < Length(pBest.Surface.Refs));
  Result:= pEv.Cost < pBest.Cost;
end;

function RecipeLabel(pRecipe: TCutRecipe): string;
begin
  case pRecipe of
    crMoveGlobals     : Result:= 'move globals';
    crRoutineInversion: Result:= 'routine-call inversion';
    crMemberInterface : Result:= 'member hand-over';
  else
    Result:= 'none';
  end;
end;

{ 152c INT3b: the label of one weighed edge -- RecipeLabel, except that a routine-call inversion whose steps pass a
  class type as a value (ClassTypeName set, the metaclass hand-over) is named as the step text names it. }
function EvalRecipeLabel(const pEv: TEdgeEval): string;
begin
  Result:= if (pEv.Recipe = crRoutineInversion) and (pEv.Steps.ClassTypeName <> '') then 'metaclass hand-over'
    else RecipeLabel(pEv.Recipe);
end;

{ ---------------------------------------------------------------------------
  TCyclePlanner -- construction and loading
  --------------------------------------------------------------------------- }

constructor TCyclePlanner.Create(const pStore: ISymbolStore; const pDbPath: string;
  const pSccs: TList<TArray<string>>; const pGraph: TCycleGraph; const pOut: TStrings;
  const pLibStore: ISymbolStore);
begin
  inherited Create;
  FStore     := pStore;
  FLibStore  := pLibStore;
  FDbPath    := pDbPath;
  FSccs      := pSccs;
  FGraph     := pGraph;
  FOut       := pOut;
  FFiles     := TDictionary<Int64, TPlanFile>.Create;
  FPaths     := TDictionary<Int64, string>.Create;
  FStemFid   := TDictionary<string, Int64>.Create;
  FUsersOf   := TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
  FCands     := TDictionary<string, TArray<TCandidate>>.Create;
  FSyms      := TDictionary<Int64, TSymbol>.Create;
  FNeeds     := TDictionary<Int64, TArray<TNeed>>.Create;
  FIncFids   := TDictionary<string, Int64>.Create;
  FIncIds    := TDictionary<Int64, Boolean>.Create;
  FIncSites  := TDictionary<Int64, TArray<TIncSite>>.Create;
  FMembers   := TDictionary<string, Boolean>.Create;
  FItems     := TDictionary<Int64, TMoveItem>.Create;
  FOrder     := TList<Int64>.Create;
  FManual    := TList<TMoveItem>.Create;
  FDeleted   := TDictionary<string, Boolean>.Create;
  FReplaced  := TDictionary<string, string>.Create;
  FExtraEdits:= TObjectDictionary<Int64, TList<TFileEdit>>.Create([doOwnsValues]);
  FLeafName  := TDictionary<string, string>.Create;
  FLeafPath  := TDictionary<string, string>.Create;
  FLeafInfo  := TDictionary<string, TUntangleLeaf>.Create;
  FLeafDeps  := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FLeafMerged := TDictionary<string, string>.Create;
  FMergedOrder:= TDictionary<string, TArray<Int64>>.Create;
  FQualMoved  := TDictionary<string, Boolean>.Create;
  FQualStill  := TDictionary<string, string>.Create;
  FConsumers := TObjectDictionary<Int64, TList<TConsumer>>.Create([doOwnsValues]);
  FPulledBy  := TDictionary<Int64, string>.Create;
  FDecisions := TList<TUsesDecision>.Create;
  FUsesAdd   := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FUsesDel   := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FDprojEdits:= TList<TFileEdit>.Create;
  FTouched   := TList<Int64>.Create;
  FPredicted := TList<TPredGroup>.Create;
  IndexAllFiles;
end;

destructor TCyclePlanner.Destroy;
begin
  FPredicted.Free;
  FTouched.Free;
  FDprojEdits.Free;
  FUsesDel.Free;
  FUsesAdd.Free;
  FDecisions.Free;
  FPulledBy.Free;
  FConsumers.Free;
  FLeafDeps.Free;
  FLeafInfo.Free;
  FLeafPath.Free;
  FQualStill.Free;
  FQualMoved.Free;
  FMergedOrder.Free;
  FLeafMerged.Free;
  FLeafName.Free;
  FExtraEdits.Free;
  FReplaced.Free;
  FDeleted.Free;
  FManual.Free;
  FOrder.Free;
  FItems.Free;
  FMembers.Free;
  FIncHosts.Free;
  FIncSites.Free;
  FIncIds.Free;
  FIncFids.Free;
  FNeeds.Free;
  FSyms.Free;
  FCands.Free;
  FUsersOf.Free;
  FStemFid.Free;
  FPaths.Free;
  FFiles.Free;
  FAccess.Free;
  FChildMemo.Free;
  FStemNames.Free;
  FStemFids.Free;
  FNeedsTo.Free;
  FBodyMemo.Free;
  FChainMemo.Free;
  FEnclType.Free;
  inherited Destroy;
end;

procedure TCyclePlanner.IndexAllFiles;
var
  Users: TList<Int64>;
begin
  for var Fid in FStore.GetUnitFileIds do
  begin
    var Path:= PathOf(Fid);
    var Ext := LowerCase(ExtractFileExt(Path));
    if not MatchText(Ext, ['.pas', '.dpr', '.dpk']) then
    begin
      FIncFids.AddOrSetValue(LowerCase(Path), Fid);
      FIncIds.AddOrSetValue(Fid, True);
      Continue;
    end;
    FStemFid.AddOrSetValue(StemOfPath(Path), Fid);
    if SameText(Ext, '.dpr') and (FProjectFid = 0) then FProjectFid:= Fid;
    for var U in FStore.GetUnitUsesForFile(Fid) do
    begin
      if not FUsersOf.TryGetValue(LowerCase(U.UnitName), Users) then
      begin
        Users:= TList<Int64>.Create;
        FUsersOf.Add(LowerCase(U.UnitName), Users);
      end;
      if not Users.Contains(Fid) then Users.Add(Fid);
    end;
  end;
  { 2.12: a package lists its units as a program does; a new unit it does not list is found in no folder (F2613), or by luck (W1033) }
  if FProjectFid = 0 then
    for var Fid in FStore.GetUnitFileIds do
      if (FProjectFid = 0) and SameText(ExtractFileExt(PathOf(Fid)), '.dpk') then FProjectFid:= Fid;
  if FProjectFid = 0 then Exit;
  FProjectFile:= ChangeFileExt(PathOf(FProjectFid), '.dproj');
  if not TFile.Exists(FProjectFile) then FProjectFile:= PathOf(FProjectFid);
end;

function TCyclePlanner.PathOf(pFid: Int64): string;
begin
  if FPaths.TryGetValue(pFid, Result) then Exit;
  Result:= FStore.GetFilePath(pFid);
  FPaths.Add(pFid, Result);
end;

function TCyclePlanner.StemOfFid(pFid: Int64): string;
begin
  Result:= StemOfPath(PathOf(pFid));
end;

function TCyclePlanner.FidOfStem(const pStem: string): Int64;
begin
  if not FStemFid.TryGetValue(pStem, Result) then Result:= 0;
end;

function TCyclePlanner.UnitNameOfStem(const pStem: string): string;
var
  Fid: Int64;
begin
  Fid:= FidOfStem(pStem);
  Result:= if Fid > 0 then UnitNameOfPath(PathOf(Fid)) else pStem;
end;

function TCyclePlanner.GetFile(pFid: Int64): TPlanFile;
begin
  if FFiles.TryGetValue(pFid, Result) then Exit;
  Result:= Default(TPlanFile);
  Result.Fid      := pFid;
  Result.Path     := PathOf(pFid);
  Result.UnitName := UnitNameOfPath(Result.Path);
  Result.Stem     := LowerCase(Result.UnitName);
  Result.IsProgram:= MatchText(ExtractFileExt(Result.Path), ['.dpr', '.dpk']);
  if TFile.Exists(Result.Path) then Result.Lines:= ReadSourceLines(Result.Path);
  Result.IntfLine:= FindKeywordLine(Result.Lines, 'interface');
  Result.ImplLine:= FindKeywordLine(Result.Lines, 'implementation');
  Result.Syms    := CycleSymbolsByFile(FGraph, FStore, Result.Path);
  Result.Refs    := CycleRefsFromFile(FGraph, FStore, pFid);
  Result.UsesList:= FStore.GetUnitUsesForFile(pFid);
  FFiles.Add(pFid, Result);
  { lane 150 CY3: the file's rows ARE GetSymbolById's rows (one SELECT *, one row mapper) -- seed the
    symbol memo so a reference into a loaded file costs no query (Loader: 5726 -> 354 GetSymbolById) }
  for var S in Result.Syms do FSyms.TryAdd(S.Id, S);
end;

function TCyclePlanner.GetSym(pId: Int64): TSymbol;
begin
  if FSyms.TryGetValue(pId, Result) then Exit;
  Result:= FStore.GetSymbolById(pId);
  FSyms.Add(pId, Result);
end;

function TCyclePlanner.OwnerOf(const pSym: TSymbol; out pOwner: TSymbol): Boolean;
begin
  pOwner:= pSym;
  if pSym.Kind in [skLocalVar, skParam, skUnit, skProgram, skPackage] then Exit(False);
  if pSym.Kind = skEnumValue then
  begin
    if pSym.ParentId <= 0 then Exit(False);
    pOwner:= GetSym(pSym.ParentId);
  end;
  Result:= (pOwner.ParentId > 0) and (GetSym(pOwner.ParentId).Kind in [skUnit, skProgram, skPackage]);
end;

function TCyclePlanner.CandidatesFor(const pName: string): TArray<TCandidate>;
var
  L: TList<TCandidate>;
  C: TCandidate;
begin
  if FCands.TryGetValue(LowerCase(pName), Result) then Exit;
  C:= Default(TCandidate);
  L:= TList<TCandidate>.Create;
  try
    var Syms:= CycleSymbolsByExactName(FGraph, FStore, pName);
    for var S in Syms do
    begin
      if not OwnerOf(S, C.Owner) then Continue;
      if FIncIds.ContainsKey(C.Owner.FileId) then Continue; { 1.69 INC-QNAME: an include row parented to its host -- below }
      C.Actual:= S;
      C.Stem  := StemOfFid(C.Owner.FileId);
      L.Add(C);
    end;
    { 152c CYC3 item 2: a top-level declaration in an include belongs to every unit that includes it -- one
      candidate per host; a host that declares the name itself keeps its own row (an include holding a
      routine's body repeats a name the unit already declares) }
    if FIncFids.Count > 0 then
      for var S in Syms do
      begin
        C.Owner:= if (S.Kind = skEnumValue) and (S.ParentId > 0) then GetSym(S.ParentId) else S;
        { 1.69 INC-QNAME: a single-host include's top-level row is parented to the host's unit row }
        var TopLevel: Boolean:= (C.Owner.ParentId <= 0)
          or (GetSym(C.Owner.ParentId).Kind in [skUnit, skProgram, skPackage]);
        if not TopLevel or (C.Owner.Kind in [skLocalVar, skParam, skUnit, skProgram, skPackage]) or
          not FIncIds.ContainsKey(C.Owner.FileId) then Continue;
        for var Site in IncludeHostsOf(C.Owner.FileId) do
        begin
          var HostStem:= StemOfFid(Site.HostFid);
          var Own:= False;
          for var K in L do
            if (K.IncHost = 0) and (K.Stem = HostStem) then Own:= True;
          if Own then Continue;
          C.Actual := S;
          C.Stem   := HostStem;
          C.IncHost:= Site.HostFid;
          C.ImplInc:= SectOf(GetFile(Site.HostFid), Site.HostLine) = scImpl;
          L.Add(C);
        end;
      end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
  FCands.Add(LowerCase(pName), Result);
end;

function TCyclePlanner.VisibleStems(const pF: TPlanFile; pSect: TSect): TArray<string>;
var
  L   : TList<string>;
  Take: Boolean;
begin
  L:= TList<string>.Create;
  try
    for var U in pF.UsesList do
    begin
      case U.Section of
        uusInterface     : Take:= pSect in [scIntf, scImpl];
        uusImplementation: Take:= pSect = scImpl;
      else
        Take:= pSect = scProg;
      end;
      if Take then L.Add(LowerCase(U.UnitName));
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TCyclePlanner.PickCandidate(const pF: TPlanFile; pSect: TSect; const pCands: TArray<TCandidate>): Integer;
var
  Vis    : TArray<string>;
  BestPos: Integer;
begin
  for var I:= 0 to High(pCands) do
    if (pCands[I].Owner.FileId = pF.Fid) or (pCands[I].IncHost = pF.Fid) then Exit(I);   { own declaration wins }
  Result := CNotFound;
  BestPos:= CNotFound;
  Vis    := VisibleStems(pF, pSect);
  for var I:= 0 to High(pCands) do
  begin
    if SameText(pCands[I].Owner.Section, 'implementation') or pCands[I].ImplInc then Continue;
    for var P:= 0 to High(Vis) do
      if (Vis[P] = pCands[I].Stem) and (P > BestPos) then
      begin
        BestPos:= P;   { Delphi: the LAST unit in the uses list wins }
        Result := I;
      end;
  end;
end;

function TCyclePlanner.IsLocalName(const pR: TReference): Boolean;
var
  Local: TSymbol;
begin
  if pR.EnclosingSymbolId <= 0 then Exit(False);
  Local:= CachedChildByName(pR.EnclosingSymbolId, pR.NameText);
  Result:= (Local.Id > 0) and (Local.Kind in [skLocalVar, skParam]);
end;

{ HP2B: IsClassChainMember through two memos -- the enclosing routine's type by id, then the answer by
  (type, name); IsClassChainMember with the type's id answers as with the routine's (EnclosingTypeOf).
  A form's methods name the same inherited members over and over, and every hop asks the stores. }
function TCyclePlanner.ClassChainMember(pEnclosingId: Int64; const pName: string): Boolean;
var
  TypeId: Int64;
begin
  if (pEnclosingId <= 0) or (pName = '') then Exit(False);
  if FChainMemo = nil then
  begin
    FChainMemo:= TDictionary<string, Boolean>.Create;
    FEnclType := TDictionary<Int64, Int64>.Create;
  end;
  if not FEnclType.TryGetValue(pEnclosingId, TypeId) then
  begin
    var S:= EnclosingTypeOf(FStore, pEnclosingId);
    TypeId:= if (S.Id > 0) and (S.Kind in [skClass, skRecord]) then S.Id else 0;
    FEnclType.Add(pEnclosingId, TypeId);
  end;
  if TypeId = 0 then Exit(False);
  var Key:= IntToStr(TypeId) + ':' + pName;
  if FChainMemo.TryGetValue(Key, Result) then Exit;
  Result:= IsClassChainMember(FStore, FLibStore, TypeId, pName);
  FChainMemo.Add(Key, Result);
end;

function TCyclePlanner.Resolve(const pF: TPlanFile; const pR: TReference; pSect: TSect; out pNeed: TNeed): Boolean;
var
  Cands: TArray<TCandidate>;
  Best : Integer;
begin
  pNeed:= Default(TNeed);
  if (pR.ReceiverText <> '') or SameText(pR.Kind, 'member-access') then Exit(False);
  Cands:= CandidatesFor(pR.NameText);
  if Length(Cands) = 0 then Exit(False);
  Best:= PickCandidate(pF, pSect, Cands);
  if Best = CNotFound then Exit(False);
  if IsLocalName(pR) then Exit(False);
  { HP2B: a memo by (enclosing symbol, name) -- the walk up the class chain asks the stores every hop, and
    a form's methods name the same inherited members over and over }
  if ClassChainMember(pR.EnclosingSymbolId, pR.NameText) then Exit(False);
  pNeed.Owner    := Cands[Best].Owner;
  pNeed.OwnerStem:= Cands[Best].Stem;
  pNeed.Sect     := pSect;
  pNeed.Line     := pR.StartLine;
  pNeed.RefName  := pR.NameText;
  pNeed.RefKind  := Cands[Best].Actual.Kind;
  Result:= True;
end;

function TCyclePlanner.NeedsOf(pFid: Int64): TArray<TNeed>;
var
  F: TPlanFile;
  L: TList<TNeed>;
  N: TNeed;
begin
  if FNeeds.TryGetValue(pFid, Result) then Exit;
  F:= GetFile(pFid);
  L:= TList<TNeed>.Create;
  try
    for var R in F.Refs do
      if Resolve(F, R, SectOf(F, R.StartLine), N) then L.Add(N);
    { 152c CYC3 item 2: a reference in an include of this unit is a use by this unit, in the section of the
      $I directive; Line is that directive's line, the reference's own line is IncLine }
    for var Site in IncludeSitesOf(pFid) do
    begin
      var Sect:= SectOf(F, Site.HostLine);
      for var R in CycleRefsFromFile(FGraph, FStore, Site.IncFid) do
        if Resolve(F, R, Sect, N) then
        begin
          N.Line   := Site.HostLine;
          N.IncFid := Site.IncFid;
          N.IncLine:= R.StartLine;
          L.Add(N);
        end;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
  FNeeds.Add(pFid, Result);
end;

{ 152c CYC3 item 2: the indexed non-unit file a $I pArgs directive in pFromPath names -- the path relative
  to the including file first (the name as written, then with `.inc` when it has no extension), else the one
  indexed file of that name; 0 when none or more than one matches. }
function TCyclePlanner.IncludeFidOf(const pFromPath, pArgs: string): Int64;
var
  Name: string;
begin
  Name:= Trim(pArgs).DeQuotedString.DeQuotedString('"');
  if Name = '' then Exit(0);
  var Tries: TArray<string>:= [Name];
  if ExtractFileExt(Name) = '' then Tries:= Tries + [Name + '.inc'];
  for var N in Tries do
    if FIncFids.TryGetValue(LowerCase(ExpandFileName(TPath.Combine(ExtractFilePath(pFromPath), N))), Result) then Exit;
  Result:= 0;
  for var N in Tries do
    for var P in FIncFids do
      if SameText(ExtractFileName(P.Key), ExtractFileName(N)) then
      begin
        if Result <> 0 then Exit(0);
        Result:= P.Value;
      end;
end;

{ 152c CYC3 item 2: every include reached from pHostFid's text, at every depth (an include's own $I
  directives are followed), each with the outermost directive's line in the host. Read from the index's
  pp_directives rows (`i` / `include`); a file without rows has no sites. Memoized per host. }
function TCyclePlanner.IncludeSitesOf(pHostFid: Int64): TArray<TIncSite>;
var
  L   : TList<TIncSite>;
  Seen: TDictionary<Int64, Boolean>;

  procedure Walk(pFid: Int64; pTopLine: Integer);
  var
    Site: TIncSite;
  begin
    for var D in FStore.GetPpDirectives(pFid) do
    begin
      if not (SameText(D.Directive, 'i') or SameText(D.Directive, 'include')) then Continue;
      var Inc:= IncludeFidOf(PathOf(pFid), D.Args);
      if (Inc <= 0) or Seen.ContainsKey(Inc) then Continue;
      Seen.Add(Inc, True);
      Site.IncFid  := Inc;
      Site.HostFid := pHostFid;
      Site.HostLine:= if pTopLine > 0 then pTopLine else D.Line;
      L.Add(Site);
      Walk(Inc, Site.HostLine);
    end;
  end;

begin
  if FIncFids.Count = 0 then Exit(nil);
  if FIncSites.TryGetValue(pHostFid, Result) then Exit;
  L   := TList<TIncSite>.Create;
  Seen:= TDictionary<Int64, Boolean>.Create;
  try
    Walk(pHostFid, 0);
    Result:= L.ToArray;
  finally
    Seen.Free;
    L.Free;
  end;
  FIncSites.Add(pHostFid, Result);
end;

{ 152c CYC3 item 2: the unit files whose text reaches the include pIncFid; built for every unit file on first
  use (one pp_directives read per unit), so a project without include declarations never pays it. }
function TCyclePlanner.IncludeHostsOf(pIncFid: Int64): TArray<TIncSite>;
begin
  if FIncHosts = nil then
  begin
    FIncHosts:= TDictionary<Int64, TArray<TIncSite>>.Create;
    for var Host in FStemFid.Values do
      for var Site in IncludeSitesOf(Host) do
      begin
        var Sites: TArray<TIncSite>;
        if not FIncHosts.TryGetValue(Site.IncFid, Sites) then Sites:= nil;
        FIncHosts.AddOrSetValue(Site.IncFid, Sites + [Site]);
      end;
  end;
  if not FIncHosts.TryGetValue(pIncFid, Result) then Result:= nil;
end;

{ 152c CYC3 item 2: pSym is declared in an include that a unit of the current cycle includes; pSite names
  that unit and its $I line. }
function TCyclePlanner.IncludeDeclSite(const pSym: TSymbol; out pSite: TIncSite): Boolean;
begin
  pSite:= Default(TIncSite);
  if not FIncIds.ContainsKey(pSym.FileId) then Exit(False);
  for var Site in IncludeHostsOf(pSym.FileId) do
    if FMembers.ContainsKey(StemOfFid(Site.HostFid)) then
    begin
      pSite:= Site;
      Exit(True);
    end;
  Result:= False;
end;

function TCyclePlanner.IncludeDeclWhy(const pSym: TSymbol; const pSite: TIncSite): string;
begin
  Result:= IncludeEditRefusal(REFUSAL_DECLARATION_IN_INCLUDE, pSym.Name, PathOf(pSym.FileId), pSym.StartLine,
    PathOf(pSite.HostFid), pSite.HostLine);
end;

{ 152c CYC3 item 2: an edge whose cut needs text inside an include is refused -- a need declared in an include
  of the used unit (`declaration-in-include`; nothing of it can move), or, for every recipe but move-globals
  (which edits only the declaring unit and uses clauses), a reference in an include of the using unit
  (`reference-in-include`; R1 / R2 / the hand-overs rewrite the referencing line). }
procedure TCyclePlanner.ApplyIncludeRefusals(const pEvals: TList<TEdgeEval>);
var
  Site : TIncSite;
  Owner: TSymbol;
begin
  for var I:= 0 to pEvals.Count - 1 do
  begin
    var Ev:= pEvals[I];
    var Kind:= '';
    var Why := '';
    Owner:= Default(TSymbol);
    for var N in Ev.Needs do
      if IncludeDeclSite(N.Owner, Site) then
      begin
        Kind := REFUSAL_DECLARATION_IN_INCLUDE;
        Why  := IncludeDeclWhy(N.Owner, Site);
        Owner:= N.Owner;
        Break;
      end;
    if (Kind = '') and (Ev.Recipe <> crMoveGlobals) then
      for var N in Ev.Needs do
        if N.IncFid > 0 then
        begin
          Kind := REFUSAL_REFERENCE_IN_INCLUDE;
          Why  := IncludeEditRefusal(Kind, N.RefName, PathOf(N.IncFid), N.IncLine, PathOf(FidOfStem(Ev.FromStem)),
            N.Line);
          Owner:= N.Owner;
          Break;
        end;
    if Kind = '' then Continue;
    Ev.Recipe := crNone;
    Ev.Movable:= False;
    Ev.Refusal:= Kind;
    Ev.Why    := Format('`%s` (%s): refused: %s -- %s', [Owner.Name, Owner.Kind.ToText, Kind, Why]);
    pEvals[I] := Ev;
  end;
end;

{ ---------------------------------------------------------------------------
  closure: which declarations move, and how
  --------------------------------------------------------------------------- }

procedure TCyclePlanner.ResetCycle(const pComp: TArray<string>);
begin
  FComp:= pComp;
  FMembers.Clear;
  for var S in pComp do FMembers.AddOrSetValue(S, True);
  FItems.Clear;
  FOrder.Clear;
  FManual.Clear;
  FDeleted.Clear;
  FReplaced.Clear;
  FExtraEdits.Clear;
  FLeafName.Clear;
  FLeafPath.Clear;
  FLeafInfo.Clear;
  FLeafDeps.Clear;
  FLeafMerged.Clear;
  FMergedOrder.Clear;
  FLeafCycleWhy:= '';
  FQualMoved.Clear;
  FQualStill.Clear;
  FConsumers.Clear;
  FPulledBy.Clear;
  FDecisions.Clear;
  FUsesAdd.Clear;
  FUsesDel.Clear;
  FDprojEdits.Clear;
  FTouched.Clear;
  FPredicted.Clear;
  FCutEdge  := Default(TEdgeEval);
  FInversion:= Default(TRecipeSteps);
  FPartBBest:= Default(TEdgeEval);
  FPartBDone:= False;
end;

function TCyclePlanner.BodyRanges(const pSym: TSymbol): TArray<TLineRange>;
var
  L: TList<TLineRange>;
begin
  { HP2B: a memo by symbol id -- IsDeclOnly asks again for every need of every class body it weighs }
  if FBodyMemo = nil then FBodyMemo:= TDictionary<Int64, TArray<TLineRange>>.Create;
  if FBodyMemo.TryGetValue(pSym.Id, Result) then Exit;
  L:= TList<TLineRange>.Create;
  try
    for var C in FStore.FindAllChildSymbols(pSym.Id) do
      if (C.ImplStartLine > 0) and (C.ImplEndLine >= C.ImplStartLine) then L.Add(OneRange(C.ImplStartLine, C.ImplEndLine));
    L.Sort(TComparer<TLineRange>.Construct(
      function(const pLeft, pRight: TLineRange): Integer
      begin
        Result:= pLeft.First - pRight.First;
      end));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
  FBodyMemo.Add(pSym.Id, Result);
end;

function TCyclePlanner.IsDeclOnly(const pSym: TSymbol): Boolean;
begin
  if pSym.Kind in [skEnum, skTypeAlias, skInterface, skConstDecl] then Exit(True);
  Result:= (pSym.Kind in [skRecord, skClass]) and (Length(BodyRanges(pSym)) = 0);
end;

function TCyclePlanner.NeedsInRanges(const pF: TPlanFile; const pRanges: TArray<TLineRange>): TArray<TNeed>;
var
  L: TList<TNeed>;
begin
  L:= TList<TNeed>.Create;
  try
    for var N in NeedsOf(pF.Fid) do
      if InRanges(N.Line, pRanges) then L.Add(N);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TCyclePlanner.MovedRanges(const pItem: TMoveItem): TArray<TLineRange>;
begin
  if pItem.Kind = mvBase then
  begin
    SetLength(Result, Length(pItem.BaseMembers));
    for var I:= 0 to High(pItem.BaseMembers) do Result[I]:= pItem.BaseMembers[I].Range;
  end
  else if pItem.Kind = mvWithBodies then Result:= WithRange(pItem.Decl, pItem.Bodies)
  else Result:= WithRange(pItem.Decl, nil);
end;

procedure TCyclePlanner.SetHeader(const pF: TPlanFile; var pItem: TMoveItem);
begin
  var KW:= SameLineKeyword(LineAt(pF.Lines, pItem.Sym.StartLine), pItem.Sym.Name, pItem.Sym.StartLine = pItem.Sym.EndLine);
  if KW <> '' then
  begin
    { W6 C6: `var GX: T;` -- the keyword stays on the line, the declaration moves }
    pItem.Header  := pItem.Sym.StartLine;
    pItem.Keyword := KW;
    pItem.SameLine:= True;
    Exit;
  end;
  pItem.Header:= HeaderOf(pF.Lines, pItem.Decl.First);
  if pItem.Header = 0 then
  begin
    pItem.Kind  := mvBlocked;
    pItem.Reason:= Format('the declaration block around line %d was not recognised (expected a ' +
      '`type` / `var` / `const` line at column 1 above it)', [pItem.Decl.First]);
    Exit;
  end;
  pItem.Keyword:= LowerCase(Trim(CodePart(LineAt(pF.Lines, pItem.Header))));
end;

function TCyclePlanner.Classify(const pSym: TSymbol; const pCut: TArray<Int64>): TMoveItem;
var
  F: TPlanFile;
begin
  Result:= Default(TMoveItem);
  Result.Sym    := pSym;
  Result.Stem   := StemOfFid(pSym.FileId);
  Result.CutFids:= pCut;
  var Site: TIncSite;
  if IncludeDeclSite(pSym, Site) then
  begin
    { 152c CYC3 item 2: drag-lint never edits an include }
    Result.Stem   := StemOfFid(Site.HostFid);
    Result.Kind   := mvBlocked;
    Result.Refusal:= REFUSAL_DECLARATION_IN_INCLUDE;
    Result.Reason := IncludeDeclWhy(pSym, Site);
    Exit;
  end;
  F:= GetFile(pSym.FileId);
  Result.Decl:= OneRange(DocStart(F.Lines, pSym.StartLine), pSym.EndLine);
  case pSym.Kind of
    { 149-CY-7 (lane 149 CYA), skClassRef: the cycle-declared metaclass whose class can move -- `TXClass = class of TX;`
      is a plain declaration; AddDependencies pulls TX along (its own TryAdd decides), so the pair moves into the leaf
      together. A TX that cannot move refuses the classref with TX's reason. }
    skEnum, skTypeAlias, skInterface, skConstDecl, skVarDecl, skClassRef: Result.Kind:= mvDecl;
    skRecord, skClass: ClassifyStructured(F, Result);
    skProcedure, skFunction:
      begin
        Result.Kind  := mvBlocked;
        Result.Reason:= 'it is a routine: its body would have to move together with everything it ' +
          'uses, or be handed over as a parameter / event instead of being called by name';
      end;
  else
    Result.Kind  := mvBlocked;
    Result.Reason:= Format('a %s cannot be moved mechanically', [pSym.Kind.ToText]);
  end;
  if Result.Kind in [mvDecl, mvWithBodies] then SetHeader(F, Result);
end;

procedure TCyclePlanner.ClassifyStructured(const pF: TPlanFile; var pItem: TMoveItem);
var
  Drags: TList<string>;
begin
  pItem.Bodies:= BodyRanges(pItem.Sym);
  if Length(pItem.Bodies) = 0 then
  begin
    pItem.Kind:= mvDecl;
    Exit;
  end;
  Drags:= TList<string>.Create;
  try
    { a body DRAGS a symbol of the cycle that is not a plain declaration --
      a global variable, a routine, a class with code -- because moving the
      body would mean moving that too }
    for var N in NeedsInRanges(pF, WithRange(pItem.Decl, pItem.Bodies)) do
    begin
      if (N.Owner.Id = pItem.Sym.Id) or not FMembers.ContainsKey(N.OwnerStem) then Continue;
      if IsMovedFor(N.Owner, 0) or IsDeclOnly(N.Owner) then Continue;
      AddUnique(Drags, N.Owner.Name);
    end;
    pItem.Drags:= Drags.ToArray;
  finally
    Drags.Free;
  end;
  if Length(pItem.Drags) = 0 then pItem.Kind:= mvWithBodies
  else if (pItem.Sym.Kind = skClass) and (Length(pItem.CutFids) > 0) then
  begin
    BuildBase(pF, pItem);
    { B8: whatever kept the base class from a class a consumer constructs, the kind is the inversion's }
    var Fid: Int64;
    if (pItem.Kind = mvBlocked) and (pItem.Refusal <> CRefCtorSurface) then
    begin
      var Line:= CtorSiteLine(pItem, Fid);
      if Line > 0 then RefuseCtor(pItem, Fid, Line, pItem.Reason.Replace('refused: base-class -- ', ''));
    end;
  end
  else
  begin
    pItem.Kind  := mvBlocked;
    pItem.Reason:= Format('its method bodies use %s, which live in units of this cycle -- they ' +
      'would have to move with it', [QuoteList(pItem.Drags)]);
  end;
end;

const
  { lane CYC3 (cases 14 / 15, fabcyc section 6): why a base class cannot stand in at such a site }
  CReasonVarParam = 'the compiler requires the actual and the formal `%s` parameter to be of the identical type ' +
    '(E2033), so every caller''s variable would have to be retyped';
  CReasonResult = 'every caller''s expression would change type; that is retyping the callers, not a cut';
  CReasonRefCounted = 'an interface reference would count the object and free it when the reference goes out of ' +
    'scope while plain object references still hold it';
  CRefCountRoots: array[0..2] of string = ('TInterfacedObject', 'TAggregatedObject', 'TContainedObject');
{ Lane CYC3 (case 15): '' unless the class descends from a reference-counting root; then the clause appended to
  another base-class refusal, so the "hand over an interface" alternative is not mistaken for a safe one. }
function RefCountedNote(const pStore: ISymbolStore; const pClass: TSymbol; const pAncestor: string): string;
begin
  Result:= '';
  var Root:= '';
  for var R in CRefCountRoots do
    if SameText(pAncestor.Substring(pAncestor.LastIndexOf('.') + 1), R) or
      pStore.IsDescendantOf(pClass.Name, R, pClass.FileId) then Root:= R;
  if Root <> '' then
    Result:= Format('; also, `%s` descends from `%s`: %s', [pClass.Name, Root, CReasonRefCounted]);
end;
{ The F5 base-class plan of a class: `TX = class` or, since B4-d, `TX = class(TAnc[, I1, ...])`
  with TAnc declared outside the cycle -- the leaf gets `TXBase = class(TAnc)`, the class becomes
  `TX = class(TXBase[, I1, ...])` (the interfaces stay on TX: their methods are implemented there). }
procedure TCyclePlanner.BuildBase(const pF: TPlanFile; var pItem: TMoveItem);  // dl:ok too-many-exit-points@2618 -- REVIEWED 2026-11-22 SLZ-S07: too-many-exit-points measured 6 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
const
  CHeritageGroup = 3;  // the header regex's group for the text inside `class(...)`; 1 = indent, 2 = the parentheses
var
  M       : TMatch;
  Children: TArray<TSymbol>;
  Used    : TDictionary<string, Boolean>;
  Comment : string;
  Rest    : string;
  Site    : string;

  procedure RefuseSite(const pSite: string);
  begin
    pItem.Refusal:= 'base-class';
    pItem.Reason := 'refused: base-class -- ' + pSite;
  end;

begin
  pItem.Kind:= mvBlocked;
  if pItem.Sym.IsHelper or (pItem.Sym.GenericParams <> '') then
  begin
    pItem.Reason:= 'it is generic or is a helper, so a base class cannot be slotted in mechanically';
    Exit;
  end;
  var Line:= LineAt(pF.Lines, pItem.Sym.StartLine);
  var Code:= CodePart(Line);
  M:= TNameRegEx.Match(Code, '^(\s*)' + pItem.Sym.Name + '\s*=\s*class\s*(\(([^()]*)\))?\s*$', [roIgnoreCase]);
  if not M.Success then
  begin
    pItem.Reason:= Format('its header (line %d) is not a plain `%s = class` or `%s = class(...)` line ' +
      '(the heritage must close on it)', [pItem.Sym.StartLine, pItem.Sym.Name, pItem.Sym.Name]);
    Exit;
  end;
  pItem.BaseName  := pItem.Sym.Name + CBaseSuffix;
  pItem.BaseIndent:= M.Groups[1].Value;
  Comment:= Trim(Copy(Line, Length(Code) + 1, MaxInt));
  { B4-d: the direct ancestor goes to the base class; the interfaces stay on the class }
  Rest:= '';
  { an unmatched optional group is not in Groups (Count stops at the last group that took part) }
  if (M.Groups.Count > CHeritageGroup) and (Trim(M.Groups[CHeritageGroup].Value) <> '') then
  begin
    var Parts:= SplitHeritage(M.Groups[CHeritageGroup].Value);
    Site:= AncestorRefusal(pF, pItem, Parts[0]);
    if Site <> '' then
    begin
      RefuseSite(Site);
      Exit;
    end;
    pItem.BaseAncestor:= Parts[0];
    for var I:= 1 to High(Parts) do Rest:= Rest + ', ' + Parts[I];
  end;
  pItem.HeaderNew:= pItem.BaseIndent + pItem.Sym.Name + ' = class(' + pItem.BaseName + Rest + ')' +
    (if Comment <> '' then ' ' + Comment else '');
  Children:= FStore.FindAllChildSymbols(pItem.Sym.Id);
  Used:= UsedMemberNames(Children, pItem.CutFids, pItem.Sym.Name);
  try
    if not PullMembers(pF, pItem, Children, Used) then Exit;
  finally
    Used.Free;
  end;
  if not BuildSwitches(pItem) then Exit;
  { E18 T7 F5: the base class stands in for the class only where nothing but a
    member read or a nil test happens to it }
  Site:= BaseSiteRefusal(pItem);
  if Site <> '' then Site:= Site + RefCountedNote(FStore, pItem.Sym, pItem.BaseAncestor);
  { B4-d: a form / data module keeps its streamed members; the RTTI parent must not be observed }
  if Site = '' then Site:= StreamedMemberRefusal(pF, pItem);
  if Site = '' then Site:= ClassParentRefusal(pItem);
  if Site <> '' then
  begin
    RefuseSite(Site);
    Exit;
  end;
  pItem.Kind:= mvBase;
end;


{ B4-d: '' when the ancestor pAnc of the class is declared outside the cycle -- in a project unit
  that is no member of the group, or (no project row) in the platform library; else the site. }
function TCyclePlanner.AncestorRefusal(const pF: TPlanFile; const pItem: TMoveItem; const pAnc: string): string;
var
  Owner: TSymbol;
  Stem : string;
begin
  var Site:= Format('`%s:%d`', [ExtractFileName(pF.Path), pItem.Sym.StartLine]);
  var Bare:= pAnc.Substring(pAnc.LastIndexOf('.') + 1);
  if BindName(pF.Fid, pItem.Sym.StartLine, Bare, Owner, Stem) then
  begin
    if FMembers.ContainsKey(Stem) then
      Exit(Format('%s: its ancestor `%s` is declared in `%s`, a unit of this cycle -- a base class inheriting ' +
        'it would carry the cycle into the leaf', [Site, pAnc, ExtractFileName(PathOf(Owner.FileId))]));
    Exit('');
  end;
  if FLibStore <> nil then
    for var S in FLibStore.FindSymbolsByExactName(Bare) do
      if S.Kind = skClass then Exit('');
  Result:= Format('%s: its ancestor `%s` is declared in no index given (the project index has no row for it%s), ' +
    'so the leaf that would inherit it cannot be checked', [Site, pAnc,
    (if FLibStore = nil then ' and no platform library was read: pass --library-db' else ', nor has the platform library')]);
end;

{ B4-d: a unit with a form resource keeps every published (or unlabelled-section) member in the
  form class -- the designer re-creates component fields there, which would shadow the base's
  field, and streaming would fill the wrong one. '' when nothing streamed is pulled. }
function TCyclePlanner.StreamedMemberRefusal(const pF: TPlanFile; const pItem: TMoveItem): string;
begin
  Result:= '';
  var HasRes:= False;
  for var L in pF.Lines do
    if TNameRegEx.IsMatch(L, '\{\$R\s+\*\.(dfm|fmx)\}', [roIgnoreCase]) then HasRes:= True;
  if not HasRes then Exit;
  for var B in pItem.BaseMembers do
    if SameText(Trim(B.Sym.Modifiers), 'published') or not B.Sym.VisExplicit then
      Exit(Format('`%s:%d`: `%s.%s` is published (or in the unlabelled section) of a unit with a form resource ' +
        '(`{$R *.dfm}` / `{$R *.fmx}`): the designer re-creates published fields in the form class, which would ' +
        'shadow the base''s copy, and streaming would fill the wrong one', [ExtractFileName(pF.Path),
        B.Sym.StartLine, pItem.Sym.Name, B.Sym.Name]));
end;

{ B4-d: `ClassParent` named in the class's unit or in a unit that uses it -- `TX.ClassParent`
  would turn into `TXBase`, an observable change. '' when nothing names it. }
function TCyclePlanner.ClassParentRefusal(const pItem: TMoveItem): string;
var
  Fids : TList<Int64>;
  Users: TList<Int64>;
begin
  Result:= '';
  Fids:= TList<Int64>.Create;
  try
    Fids.Add(pItem.Sym.FileId);
    if FUsersOf.TryGetValue(pItem.Stem, Users) then
      for var Fid in Users do
        if not Fids.Contains(Fid) then Fids.Add(Fid);
    for var Fid in Fids do
    begin
      var F:= GetFile(Fid);
      for var I:= 0 to High(F.Lines) do
        if TNameRegEx.IsMatch(CodePart(F.Lines[I]), '\bClassParent\b', [roIgnoreCase]) then
          Exit(Format('`%s:%d`: `ClassParent` is named here; `%s.ClassParent` would turn from `%s` into `%s`, ' +
            'an observable change', [ExtractFileName(F.Path), I + 1, pItem.Sym.Name,
            (if pItem.BaseAncestor <> '' then pItem.BaseAncestor else 'TObject'), pItem.BaseName]));
    end;
  finally
    Fids.Free;
  end;
end;

function TCyclePlanner.UsedMemberNames(const pChildren: TArray<TSymbol>; const pCut: TArray<Int64>; const pClassName: string): TDictionary<string, Boolean>;
var
  Ids  : TDictionary<Int64, Boolean>;
  Names: TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  Ids   := TDictionary<Int64, Boolean>.Create;
  Names := TDictionary<string, Boolean>.Create;
  try
    for var C in pChildren do
    begin
      if C.Kind in [skConstructor, skDestructor] then Continue;
      Ids.AddOrSetValue(C.Id, True);
      Names.AddOrSetValue(LowerCase(C.Name), True);
    end;
    for var Fid in pCut do
      for var R in GetFile(Fid).Refs do
      begin
        if (R.ReceiverText = '') and not SameText(R.Kind, 'member-access') then Continue;
        if (R.SymbolId > 0) and not Ids.ContainsKey(R.SymbolId) then Continue;
        if Names.ContainsKey(LowerCase(R.NameText)) then Result.AddOrSetValue(LowerCase(R.NameText), True);
      end;
    { B4-f: `(X as TX).M` -- the index records no member access after a parenthesised cast }
    if pClassName <> '' then
      for var Fid in pCut do
        for var Line in GetFile(Fid).Lines do
          for var M in TNameRegEx.Matches(CodePart(Line), '\(\s*[A-Za-z_][\w.]*\s+as\s+' + pClassName + '\s*\)\s*\.\s*([A-Za-z_]\w*)', [roIgnoreCase]) do
            if Names.ContainsKey(LowerCase(M.Groups[1].Value)) then Result.AddOrSetValue(LowerCase(M.Groups[1].Value), True);
  finally
    Names.Free;
    Ids.Free;
  end;
end;

function TCyclePlanner.PullMembers(const pF: TPlanFile; var pItem: TMoveItem;
  const pChildren: TArray<TSymbol>; pUsed: TDictionary<string, Boolean>): Boolean;
var
  L     : TList<TBaseMember>;
  Pulled: TDictionary<Int64, Boolean>;
  Why   : string;

  procedure Pull(const pSym: TSymbol);
  var
    B: TBaseMember;
  begin
    if Pulled.ContainsKey(pSym.Id) then Exit;
    Pulled.Add(pSym.Id, True);
    B.Sym  := pSym;
    B.Range:= OneRange(DocStart(pF.Lines, pSym.StartLine), pSym.EndLine);
    L.Add(B);
  end;

  function FieldNamed(const pName: string; out pField: TSymbol): Boolean;
  begin
    for var C in pChildren do
      if SameText(C.Name, pName) then
      begin
        pField:= C;
        Exit(C.Kind = skField);
      end;
    pField:= Default(TSymbol);
    Result:= False;
  end;

  function PullAccessors(const pProp: TSymbol): Boolean;
  var
    Fld: TSymbol;
  begin
    var Text:= string.Join(' ', SliceLines(pF.Lines, OneRange(pProp.StartLine, pProp.EndLine)));
    for var M in TNameRegEx.Matches(CodePart(Text), '\b(read|write)\s+([A-Za-z_]\w*)', [roIgnoreCase]) do
    begin
      if not FieldNamed(M.Groups[2].Value, Fld) and (Fld.Kind in [skMethod, skFunction, skProcedure]) then
      begin
        { B4-e: a method accessor is pulled too -- the base class declares it `virtual; abstract;` and the
          class overrides it, so its body, and every member that body names, stays in the class }
        if Fld.Directives <> '' then
        begin
          Why:= Format('property `%s` is read or written through method `%s`, which already carries directives (%s)',
            [pProp.Name, Fld.Name, Fld.Directives]);
          Exit(False);
        end;
        Pull(Fld);
        Continue;
      end;
      if Fld.Kind <> skField then
      begin
        Why:= Format('property `%s` is read or written through `%s`, which is not a field',
          [pProp.Name, M.Groups[2].Value]);
        Exit(False);
      end;
      Pull(Fld);
    end;
    Result:= True;
  end;

begin
  Result:= False;
  Why   := '';
  L     := TList<TBaseMember>.Create;
  Pulled:= TDictionary<Int64, Boolean>.Create;
  try
    for var C in pChildren do
    begin
      if not pUsed.ContainsKey(LowerCase(C.Name)) then Continue;
      if (C.Kind = skProperty) and not PullAccessors(C) then Break;
      { --ctor-wide: an `override` stays in the class: the base class inherits the same virtual from the same
        parent, so a call through the base class dispatches to the class's own body. 149-CY-10 (lane 149 CYA): on
        the default path too when the override is protected or private -- no unit outside the class's own could
        call it through the class before, so the parent's declaration seen through the base changes no call
        (Loader TFolderWorker.Execute). A public / published override keeps the refusal below: the parent may
        declare it less visible (TThread.Execute is protected), which only --ctor-wide accepts. }
      { 150-CY-10c (lane 150 CY1): a public / published override stays too when the nearest ancestor that declares
        the method declares it public or published (project index first, then the platform library): a call through
        the base class then compiles exactly as a call through the class did, and dispatches to the same body. }
      var IsOverride:= (C.Kind in [skMethod, skFunction, skProcedure]) and SameText(Trim(C.Directives), 'override');
      var Hidden    : Boolean:= C.VisExplicit and MatchText(VisibilityOfModifiers(C.Modifiers), ['protected', 'private', 'strict protected', 'strict private']);
      var BothPublic: Boolean:= IsOverride and C.VisExplicit and MatchText(VisibilityOfModifiers(C.Modifiers), ['public', 'published']) and
        MatchText(InheritedVisibility(pItem, C.Name), ['public', 'published']);
      if IsOverride and (GCtorWide or Hidden or BothPublic) then Continue;
      { a field in the published section is what a .dfm streams into: FieldAddress finds it on the class that declares it,
        at run time; pulled into the base class it would turn protected (E-CTORINV-DEFAULT-PATH: no longer --ctor-wide only) }
      if (C.Kind = skField) and (ContainsText(C.Modifiers, 'published') or not C.VisExplicit) then
      begin
        Why:= Format('field `%s` is published (or in an unlabelled section): a .dfm streams into it, it cannot move to a base class', [C.Name]);
        Break;
      end;
      if (C.Kind in [skMethod, skFunction, skProcedure]) and (C.Directives <> '') then
      begin
        Why:= Format('method `%s` already carries directives (%s)', [C.Name, C.Directives]);
        Break;
      end;
      if C.Kind in [skField, skProperty, skMethod, skFunction, skProcedure] then Pull(C);
    end;
    if Why <> '' then
    begin
      pItem.Reason:= Why;
      Exit;
    end;
    L.Sort(TComparer<TBaseMember>.Construct(
      function(const pLeft, pRight: TBaseMember): Integer
      begin
        Result:= pLeft.Range.First - pRight.Range.First;
      end));
    pItem.BaseMembers:= L.ToArray;
    Result:= True;
  finally
    Pulled.Free;
    L.Free;
  end;
end;

function TCyclePlanner.BuildSwitches(var pItem: TMoveItem): Boolean;
var
  L : TList<TSwitchLine>;
  SL: TSwitchLine;
begin
  Result:= False;
  L:= TList<TSwitchLine>.Create;
  try
    for var Fid in pItem.CutFids do
    begin
      var F:= GetFile(Fid);
      var Starts:= CodeStarts(F.Lines);  { B11: a string or a comment naming the class stays as written }
      for var I:= 1 to Length(F.Lines) do
      begin
        var Line:= F.Lines[I - 1];
        var Code:= CodeOf(Line, Starts[I - 1]);
        if not TNameRegEx.IsMatch(Code, '\b' + pItem.Sym.Name + '\b', [roIgnoreCase]) then Continue;
        { B8: `TX.<constructor>` goes through the pointer; any other `TX.` stays refused }
        for var CM in TNameRegEx.Matches(Code, '\b' + pItem.Sym.Name + '\s*\.\s*([A-Za-z_]\w*)', [roIgnoreCase]) do
          if not TakeCtor(pItem, F, I, CM.Groups[1].Value) then Exit;
        var Text:= Line;
        if pItem.CtorName <> '' then
        begin
          var Call:= '\b' + pItem.Sym.Name + '\s*\.\s*' + pItem.CtorName + '\b';
          var Ptr := CCtorFuncPrefix + pItem.Sym.Name + CCtorPtrSuffix;
          Text:= ReplaceInCode(Text, Starts[I - 1], Call + '\s*\(', Ptr + '(');
          Text:= ReplaceInCode(Text, Starts[I - 1], Call, Ptr + '()');
        end;
        SL.Fid    := Fid;
        SL.Line   := I;
        SL.NewText:= ReplaceInCode(Text, Starts[I - 1], '\b' + pItem.Sym.Name + '\b', pItem.BaseName);
        L.Add(SL);
      end;
    end;
    pItem.Switches:= L.ToArray;
    Result:= True;
  finally
    L.Free;
  end;
end;

function RoutineAt(const pF: TPlanFile; pLine: Integer): TSymbol; forward;

{ B8: the argument list that forwards the parameters of pSig: `(a, b)`, or '' for none. }
function CtorArgs(const pSig: string): string;
begin
  Result:= '';
  var Inner:= Trim(pSig);
  if StartsStr('(', Inner) and EndsStr(')', Inner) then Inner:= Copy(Inner, 2, Length(Inner) - 2);
  for var Group in Inner.Split([';']) do
  begin
    var Colon:= Pos(':', Group);
    if Colon = 0 then Continue;
    var Names:= Trim(TNameRegEx.Replace(Copy(Group, 1, Colon - 1), '^\s*(\[\s*ref\s*\]\s*)?((const|var|out|constref)\s+)?', '', [roIgnoreCase]));
    Result:= Result + (if Result <> '' then ', ' else '') + Names;
  end;
  if Result <> '' then Result:= '(' + Result + ')';
end;

{ The parent class of pCur (the first heritage name, TObject when none), found by name in pStore (the index pCur came
  from), then in the platform library; the widest class of that name. pStore becomes the index pNext came from; pParent
  is the parent's bare name. False when no index given declares it. Shared by FindCtor and InheritedVisibility. }
function TCyclePlanner.NextAncestor(const pCur: TSymbol; var pStore: ISymbolStore; out pNext: TSymbol;
  out pParent: string): Boolean;
begin
  var Parts:= SplitHeritage(pCur.Heritage);
  pParent:= if Length(Parts) > 0 then Parts[0] else 'TObject';
  pParent:= pParent.Substring(pParent.LastIndexOf('.') + 1);
  pNext  := Default(TSymbol);
  Result := False;
  var From:= pStore;
  for var Source:= 0 to 1 do
  begin
    var S:= if Source = 0 then From else FLibStore;
    if (S = nil) or Result then Continue;
    for var Cand in S.FindSymbolsByExactName(pParent) do
      if (Cand.Kind = skClass) and ((not Result) or (Cand.EndLine - Cand.StartLine > pNext.EndLine - pNext.StartLine)) then
      begin
        pNext := Cand;
        pStore:= S;
        Result:= True;
      end;
  end;
end;
{ B8: the constructor pName of the class of pItem, its own or the nearest ancestor's: pSig is its parameter
  list verbatim. False with pWhy '' when no class of the chain declares a constructor of that name (then
  `TX.pName` is no construction); False with pWhy set when it cannot be told apart or the chain cannot be read. }
function TCyclePlanner.FindCtor(const pItem: TMoveItem; const pName: string; out pSig, pWhy: string): Boolean;
const
  CMaxDepth = 64;
begin
  pSig:= '';
  pWhy:= '';
  var Cur  := pItem.Sym;
  var Store:= FStore;
  for var Depth:= 1 to CMaxDepth do
  begin
    var Hits:= 0;
    for var C in Store.FindAllChildSymbols(Cur.Id) do
      { an ancestor's private one (a `class constructor Create` is stored so) is no candidate of a call from outside }
      if (C.Kind = skConstructor) and SameText(C.Name, pName) and ((Depth = 1) or not ContainsText(C.Modifiers, 'private')) then
      begin
        Inc(Hits);
        pSig:= Trim(C.Signature);
        if ContainsText(C.Directives, 'overload') then Inc(Hits);
      end;
    if Hits > 1 then
    begin
      pWhy:= Format('`%s.%s` is overloaded: the pointer could carry one signature only', [Cur.Name, pName]);
      Exit(False);
    end;
    if Hits = 1 then Exit(True);
    if SameText(Cur.Name, 'TObject') then Exit(False);
    var Parent: string;
    var Next  : TSymbol;
    if not NextAncestor(Cur, Store, Next, Parent) then
    begin
      pWhy:= Format('the ancestor `%s` of `%s` is declared in no index given%s, so the constructor `%s` cannot be read',
        [Parent, Cur.Name, (if FLibStore = nil then ' (no platform library was read: pass --library-db)' else ''), pName]);
      Exit(False);
    end;
    Cur:= Next;
  end;
  Result:= False;
end;

{ 150-CY-10c: the visibility (lower case, e.g. 'public', 'protected') of the method pName as the nearest ANCESTOR of
  pItem's class declares it -- the class itself is skipped, the chain is read like FindCtor (project index first, then
  the platform library; the widest class of a name). '' when no ancestor declares it, the chain cannot be read, or the
  declaration has no explicit section (never guessed). }
function TCyclePlanner.InheritedVisibility(const pItem: TMoveItem; const pName: string): string;
const
  CMaxDepth = 64;
begin
  Result:= '';
  var Cur  := pItem.Sym;
  var Store:= FStore;
  for var Depth:= 1 to CMaxDepth do
  begin
    if Depth > 1 then
      for var C in Store.FindAllChildSymbols(Cur.Id) do
        if (C.Kind in [skMethod, skFunction, skProcedure]) and SameText(C.Name, pName) then
          Exit(if C.VisExplicit then LowerCase(Trim(C.Modifiers)) else '');
    if SameText(Cur.Name, 'TObject') then Exit;
    var Parent: string;
    var Next  : TSymbol;
    if not NextAncestor(Cur, Store, Next, Parent) then Exit;
    Cur:= Next;
  end;
end;

{ B8: '' when every parameter type of pSig can be named in the leaf: a plain name that is a System built-in or is
  declared in a unit outside the cycle that the interface of the class's unit already uses (LeafEntries hands those
  to the leaf). Anything else (an untyped parameter, `array of`, a generic, a type of the cycle) is why not. }
function TCyclePlanner.CtorTypeWhy(const pItem: TMoveItem; const pSig: string): string;
var
  Owner: TSymbol;
  Stem : string;
begin
  Result:= '';
  var Inner:= Trim(pSig);
  if StartsStr('(', Inner) and EndsStr(')', Inner) then Inner:= Copy(Inner, 2, Length(Inner) - 2);
  if Inner = '' then Exit;
  var F:= GetFile(pItem.Sym.FileId);
  for var Group in Inner.Split([';']) do
  begin
    var Colon:= Pos(':', Group);
    if Colon = 0 then Exit(Format('the parameter `%s` has no type', [Trim(Group)]));
    var TypeText:= Trim(Copy(Group, Colon + 1, MaxInt));
    var Eq:= Pos('=', TypeText);
    if Eq > 0 then TypeText:= Trim(Copy(TypeText, 1, Eq - 1));
    if not TNameRegEx.IsMatch(TypeText, '^[A-Za-z_]\w*$') then
      Exit(Format('the parameter type `%s` is not a plain name', [TypeText]));
    if IsBuiltinTypeName(TypeText) then Continue;
    var Seen:= False;
    if BindName(F.Fid, pItem.Sym.StartLine, TypeText, Owner, Stem) then
    begin
      if FMembers.ContainsKey(Stem) then
        Exit(Format('the parameter type `%s` is declared in a unit of this cycle', [TypeText]));
      for var U in SectionEntries(F, scIntf) do
        if SameText(U.UnitName, Stem) then Seen:= True;
    end
    else if FLibStore <> nil then
      for var S in FLibStore.FindSymbolsByExactName(TypeText) do
        for var U in SectionEntries(F, scIntf) do
        begin
          var Lib:= ChangeFileExt(ExtractFileName(FLibStore.GetFilePath(S.FileId)), '');
          if SameText(U.UnitName, Lib) or EndsText('.' + U.UnitName, Lib) then Seen:= True;
        end;
    if not Seen then
      Exit(Format('the parameter type `%s` is not declared in a unit the interface of `%s` uses, so the leaf could not ' +
        'name it', [TypeText, ExtractFileName(F.Path)]));
  end;
end;

{ B8: a refusal of the constructor inversion: its kind, the line, why. }
procedure TCyclePlanner.RefuseCtor(var pItem: TMoveItem; pFid: Int64; pLine: Integer; const pWhy: string);
begin
  pItem.Kind   := mvBlocked;
  pItem.Refusal:= CRefCtorSurface;
  pItem.Reason := Format('refused: %s -- `%s:%d`: `%s` is constructed here, and the constructor inversion does not ' +
    'cover it: %s', [CRefCtorSurface, ExtractFileName(PathOf(pFid)), pLine, pItem.Sym.Name, pWhy]);
end;

{ B8: the first line of a cut unit that calls a constructor of the class; 0 when there is none. }
function TCyclePlanner.CtorSiteLine(const pItem: TMoveItem; out pFid: Int64): Integer;
var
  Sig, Why: string;
begin
  pFid:= 0;
  for var Fid in pItem.CutFids do
  begin
    var F:= GetFile(Fid);
    var Starts:= CodeStarts(F.Lines);
    for var I:= 1 to Length(F.Lines) do
      for var M in TNameRegEx.Matches(CodeOf(F.Lines[I - 1], Starts[I - 1]), '\b' + pItem.Sym.Name + '\s*\.\s*([A-Za-z_]\w*)', [roIgnoreCase]) do
        if FindCtor(pItem, M.Groups[1].Value, Sig, Why) or (Why <> '') then
        begin
          pFid:= Fid;
          Exit(I);
        end;
  end;
  Result:= 0;
end;

{ B8: `TX.pName` at line pLine of pF. True when pName is no constructor (the old refusal text is set, Result False
  below) is not a case: True only when the site can go through the pointer, with the item's constructor set. }
function TCyclePlanner.TakeCtor(var pItem: TMoveItem; const pF: TPlanFile; pLine: Integer; const pName: string): Boolean;
var
  Sig, Why: string;
  Owner   : TSymbol;
  Stem    : string;
begin
  Result:= False;
  if not FindCtor(pItem, pName, Sig, Why) then
  begin
    if Why <> '' then RefuseCtor(pItem, pF.Fid, pLine, Why)
    else pItem.Reason:= Format('`%s` line %d uses `%s.` (the class itself, not an instance)',
      [ExtractFileName(pF.Path), pLine, pItem.Sym.Name]);
    Exit;
  end;
  if (pItem.CtorName <> '') and not SameText(pItem.CtorName, pName) then
  begin
    RefuseCtor(pItem, pF.Fid, pLine, Format('it calls both `%s` and `%s`; the inversion carries one constructor',
      [pItem.CtorName, pName]));
    Exit;
  end;
  Why:= CtorTypeWhy(pItem, Sig);
  var FuncName:= CCtorFuncPrefix + pItem.Sym.Name;
  if (Why = '') and BindName(pItem.Sym.FileId, pItem.Sym.StartLine, FuncName, Owner, Stem) then
    Why:= Format('the name `%s` is taken', [FuncName]);
  if (Why = '') and BindName(pItem.Sym.FileId, pItem.Sym.StartLine, FuncName + CCtorPtrSuffix, Owner, Stem) then
    Why:= Format('the name `%s` is taken', [FuncName + CCtorPtrSuffix]);
  if Why = '' then
  begin
    { nothing uses the class's unit after the cut unless the program lists it: its initialization would never run }
    var Listed:= False;
    if FProjectFid > 0 then
      for var U in SectionEntries(GetFile(FProjectFid), scProg) do
        if SameText(U.UnitName, UnitNameOfStem(pItem.Stem)) then Listed:= True;
    if not Listed then
      Why:= Format('the program does not list `%s`, so its initialization (which assigns the pointer) may never run',
        [UnitNameOfStem(pItem.Stem)]);
  end;
  if Why = '' then
  begin
    var Ref:= Default(TEdgeRef);
    Ref.Line:= pLine;
    Ref.Enclosing:= RoutineAt(pF, pLine).Name;
    var Proof:= '';
    Why:= InitOrderVerdict(FStore, InitOrderWhy(pF.Lines, Ref, pF.UnitName), pF.UnitName, UnitNameOfStem(pItem.Stem),
      FInPartB, Proof);
    if Why = '' then pItem.CtorProof:= Proof;
    { lane FINPROOF: the same finalization-order gate as a routine-call inversion (it used to refuse every call
      written in the finalization section, and missed a routine that section names) }
    var FinProof:= '';
    if Why = '' then
      Why:= FinalOrderVerdict(Self, pF.Lines, Ref, pF.UnitName, pItem.Sym.FileId, FInPartB,
        FinProof);
    if Why = '' then pItem.CtorFinProof:= FinProof;
  end;
  if Why <> '' then
  begin
    RefuseCtor(pItem, pF.Fid, pLine, Why);
    Exit;
  end;
  pItem.CtorName:= pName;
  pItem.CtorSig := Sig;
  Result:= True;
end;

{ B8: the occurrence (pIndex, pLen) of the class name in pCode is `S := TX.<constructor>[(args)]` as a whole
  statement, S a slot that switches: the result lands where the base class type stands. }
function TCyclePlanner.CtorSiteOk(const pItem: TMoveItem; const pCode: string; pIndex, pLen: Integer;
  const pSlots: TArray<string>; const pLists: TArray<string>): Boolean;
begin
  Result:= False;
  if pItem.CtorName = '' then Exit;
  { `L.Add(TX.Create(..))` with L a list field that switches: T of the list is the base class too (--ctor-wide w4; on
    the default path since 150-CY-10b, lane 150 CY1: Loader TFolderWorker) }
  var IntoList:= (Length(pLists) > 0) and TNameRegEx.IsMatch(Copy(pCode, 1, pIndex - 1), '\b(Self\s*\.\s*)?(' +
    string.Join('|', pLists) + ')\s*\.\s*Add\s*\(\s*$', [roIgnoreCase]);
  if not IntoList and ((Length(pSlots) = 0) or not TNameRegEx.IsMatch(Copy(pCode, 1, pIndex - 1),
    '(^|[;\s])(Self\s*\.\s*)?(' + string.Join('|', pSlots) + ')\s*:=\s*$', [roIgnoreCase])) then Exit;
  var Rest:= Copy(pCode, pIndex + pLen, MaxInt);
  var Head:= TNameRegEx.Match(Rest, '^\s*\.\s*' + pItem.CtorName + '\b', [roIgnoreCase]);
  if not Head.Success then Exit;
  Rest:= Copy(Rest, Head.Length + 1, MaxInt);
  var Open:= TNameRegEx.Match(Rest, '^\s*\(');
  if Open.Success then
  begin
    var Depth:= 0;
    var Close:= 0;
    for var I:= Open.Length to Length(Rest) do
    begin
      if Rest[I] = '(' then Inc(Depth)
      else if Rest[I] = ')' then Dec(Depth);
      if Depth = 0 then
      begin
        Close:= I;
        Break;
      end;
    end;
    if Close = 0 then Exit;
    Rest:= Copy(Rest, Close + 1, MaxInt);
  end;
  Result:= TNameRegEx.IsMatch(Rest, (if IntoList then '^\s*\)\s*(;|$|end\b|else\b)' else '^\s*(;|$|end\b|else\b)'), [roIgnoreCase]);
end;

{ The occurrence at pCol of line pLine is a dotted unit name in a uses clause: the slot of the same
  name is not meant (`Loader2025.FolderProcessor` beside a field `FolderProcessor`). }
function InUsesClause(const pLines: TArray<string>; pLine, pCol: Integer): Boolean;
begin
  var Code:= CodePart(LineAt(pLines, pLine));
  if not TNameRegEx.IsMatch(Copy(Code, 1, pCol - 1), '\w\.$') then Exit(False);
  for var L:= pLine downto 1 do
  begin
    var Text:= CodePart(LineAt(pLines, L));
    if TNameRegEx.IsMatch(Text, '^\s*uses\b', [roIgnoreCase]) then Exit(True);
    if (L < pLine) and Text.Contains(';') then Exit(False);
    if (L = pLine) and Copy(Text, 1, pCol - 1).Contains(';') then Exit(False);
  end;
  Result:= False;
end;

{ B4: the routine whose implementation (header to `end`) holds line pLine of pF, else the routine whose
  declaration holds it (a parameter in a class or interface section); Id 0 for none. }
function RoutineAt(const pF: TPlanFile; pLine: Integer): TSymbol;
begin
  Result:= Default(TSymbol);
  for var S in pF.Syms do
    if (S.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]) and
      (S.ImplStartLine > 0) and (S.ImplStartLine <= pLine) and (pLine <= S.ImplEndLine) and
      (S.ImplStartLine > Result.ImplStartLine) then Result:= S;
  if Result.Id = 0 then
    for var S in pF.Syms do
      if (S.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]) and
        (S.StartLine <= pLine) and (pLine <= S.EndLine) then Result:= S;
end;

{ B4: the names of the slots visible in routine pRoutineId -- the fields and that routine's
  locals and parameters; pRoutineId -1 = every slot. }
function SlotNames(const pSlots: TArray<TObjSlot>; pRoutineId: Int64): TArray<string>;
begin
  Result:= nil;
  for var S in pSlots do
    if (pRoutineId = -1) or S.IsField or (S.RoutineId = pRoutineId) then Result:= Result + [S.Name];
end;

{ B4-c: the occurrence (pIndex, pLen) in pCode is the whole last argument of Add / Insert / Remove /
  IndexOf / Contains called on one of the fields pFields (a list that switches): `F.Add(p)`,
  `F.Insert(i, p)`. }
function IsListArg(const pCode: string; pIndex, pLen: Integer; const pFields: TArray<string>): Boolean;
begin
  Result:= (Length(pFields) > 0) and TNameRegEx.IsMatch(Copy(pCode, 1, pIndex - 1), '\b(Self\s*\.\s*)?(' +
    string.Join('|', pFields) + ')\s*\.\s*(Add|Insert|Remove|IndexOf|Contains)\s*\(([^()]*,)?\s*$', [roIgnoreCase]) and
    TNameRegEx.IsMatch(Copy(pCode, pIndex + pLen, MaxInt), '^\s*\)');
end;
{ B4: one occurrence (pIndex, pLen) of a slot's name in pCode that survives the switch of the
  slot's type to the base class, the names in pSlots / pArrays switching too: a receiver or a nil
  test; `Assigned(X)` / `FreeAndNil(X)`; `X := nil | S | A[..]`; `S := X` / `A[..] := X` as a whole
  statement; `for [var] X [: T] in A do`; the argument of `A.Add(X)` and its kin (IsListArg) -- S a slot,
  A a switching array or list field. }
function IsSlotUse(const pCode: string; pIndex, pLen: Integer; const pSlots, pArrays: TArray<string>): Boolean;
begin
  if IsReceiverOrNilTest(pCode, pIndex, pLen) or IsListArg(pCode, pIndex, pLen, pArrays) then Exit(True);
  var Before:= Copy(pCode, 1, pIndex - 1);
  var Rest  := Copy(pCode, pIndex + pLen, MaxInt);
  var SlotRx := if Length(pSlots) > 0 then '(' + string.Join('|', pSlots) + ')' else '(?!)';
  var ArrayRx:= if Length(pArrays) > 0 then '(' + string.Join('|', pArrays) + ')' else '(?!)';
  var StmtEnd:= '\s*(;|$|end\b|else\b)';
  if TNameRegEx.IsMatch(Before, '\b(Assigned|FreeAndNil)\s*\(\s*$', [roIgnoreCase]) and TNameRegEx.IsMatch(Rest, '^\s*\)') then
    Exit(True);
  if TNameRegEx.IsMatch(Before, '(^|[;\s])(Self\s*\.\s*)?$', [roIgnoreCase]) and
    TNameRegEx.IsMatch(Rest, '^\s*:=\s*(nil|(Self\s*\.\s*)?' + SlotRx + '|(Self\s*\.\s*)?' + ArrayRx + '\s*\[[^;]*\])' + StmtEnd,
    [roIgnoreCase]) then Exit(True);
  if TNameRegEx.IsMatch(Before, '(^|[;\s])(Self\s*\.\s*)?(' + SlotRx + '|' + ArrayRx + '\s*\[[^;]*\])\s*:=\s*$', [roIgnoreCase]) and
    TNameRegEx.IsMatch(Rest, '^' + StmtEnd, [roIgnoreCase]) then Exit(True);
  Result:= TNameRegEx.IsMatch(Before, '\bfor\s+(var\s+)?$', [roIgnoreCase]) and
    TNameRegEx.IsMatch(Rest, '^\s*(:\s*[\w.<>]+\s*)?in\s+(Self\s*\.\s*)?' + ArrayRx + '\s+do\b', [roIgnoreCase]);
end;

{ B4-c: pCode is `F := TList<TX>.Create...` (TObjectList too) with F one of the list fields pFields that
  switch (its uses, this one included, are judged by IsListFieldUse). }
function IsListCreation(const pCode, pTypeName: string; const pFields: TArray<string>): Boolean;
begin
  Result:= (Length(pFields) > 0) and TNameRegEx.IsMatch(pCode, '^\s*(Self\s*\.\s*)?(' + string.Join('|', pFields) +
    ')\s*:=\s*T(Object)?List\s*<\s*' + pTypeName + '\s*>\s*\.\s*Create\b', [roIgnoreCase]);
end;
{ B4-f: a class test the base class answers the same: `X is TX` (only TX derives from the new TXBase, so
  `is TXBase` holds exactly when `is TX` did), and `(X as TX).M` with M a member pulled into the base,
  read or called, never assigned (`(X as TX).M :=`). }
function TCyclePlanner.ClassTestSiteOk(const pCode: string; pIndex, pLen: Integer; const pItem: TMoveItem): Boolean;
begin
  var Before:= Copy(pCode, 1, pIndex - 1);
  var Rest  := Copy(pCode, pIndex + pLen, MaxInt);
  if TNameRegEx.IsMatch(Before, '[\w)\]]\s+is\s+$', [roIgnoreCase]) then Exit(True);
  if not TNameRegEx.IsMatch(Before, '\(\s*[A-Za-z_][\w.]*\s+as\s+$', [roIgnoreCase]) then Exit(False);
  var R:= TNameRegEx.Match(Rest, '^\s*\)\s*\.\s*([A-Za-z_]\w*)\b(?!\s*:=)', [roIgnoreCase]);
  if not R.Success then Exit(False);
  for var BM in pItem.BaseMembers do
    if SameText(BM.Sym.Name, R.Groups[1].Value) then Exit(True);
  Result:= False;
end;
{ E18 T7 F5: '' when every switched site of pItem is a const or value parameter
  whose routine body only reads members of it, compares it with nil or stores it
  into a switchable field (`F[..] := p`), or is such a field (FieldSiteRefusal);
  otherwise the first offending site, as "`<file>:<line>` <what>". }
function TCyclePlanner.BaseSiteRefusal(const pItem: TMoveItem): string;  // dl:ok too-many-exit-points@15fe -- REVIEWED 2026-11-22 SLZ-S07: too-many-exit-points measured 6 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
var
  Param : string;
  Field : string;
  Fields: TArray<string>;
  Slots : TArray<TObjSlot>;
  Slot  : TObjSlot;
begin
  { D1: the array fields that switch; B4: the plain fields, locals and parameters -- all
    named first, so a store into one is judged against every slot whatever its order }
  Fields:= nil;
  Slots := nil;
  for var S in pItem.Switches do
  begin
    var F:= GetFile(S.Fid);
    FieldSiteRefusal(pItem, S.Fid, S.Line, Field);
    if Field <> '' then
    begin
      Fields:= Fields + [Field];
      Continue;
    end;
    for var M in TNameRegEx.Matches(CodeOf(LineAt(F.Lines, S.Line), csCode), '\b' + pItem.Sym.Name + '\b', [roIgnoreCase]) do
      case TypeSiteAt(F.Lines, S.Line, M.Index, Param) of
        tsOther: if ObjSlotAt(pItem, S.Fid, S.Line, M.Index, Slot) then Slots:= Slots + [Slot];
        tsParam:
          begin
            var Group:= Trim(TNameRegEx.Replace(Param, '^\[\s*ref\s*\]', '', [roIgnoreCase]));
            var Modifier:= LowerCase(Copy(Group, 1, Pos(' ', Group + ' ') - 1));
            if MatchText(Modifier, ['const', 'constref']) then Group:= Trim(Copy(Group, Length(Modifier) + 1, MaxInt));
            for var Name in Group.Split([',']) do
            begin
              Slot          := Default(TObjSlot);
              Slot.Name     := Trim(Name);
              Slot.Fid      := S.Fid;
              Slot.Line     := S.Line;
              Slot.RoutineId:= RoutineAt(F, S.Line).Id;
              Slots:= Slots + [Slot];
            end;
          end;
      end;
  end;
  for var S in pItem.Switches do
  begin
    var F   := GetFile(S.Fid);
    var Site:= Format('`%s:%d`', [ExtractFileName(F.Path), S.Line]);
    for var M in TNameRegEx.Matches(CodeOf(LineAt(F.Lines, S.Line), csCode), '\b' + pItem.Sym.Name + '\b', [roIgnoreCase]) do
    begin
      case TypeSiteAt(F.Lines, S.Line, M.Index, Param) of
        tsResult: Exit(Format('%s: a function result of type `%s` -- %s', [Site, pItem.Sym.Name, CReasonResult]));
        tsOther :
          begin
            var Why:= FieldSiteRefusal(pItem, S.Fid, S.Line, Field, SlotNames(Slots, -1));
            if (Field = '') and ObjSlotAt(pItem, S.Fid, S.Line, M.Index, Slot) then Why:= ObjSlotRefusal(pItem, Slot, Fields, Slots)
            else if (Field = '') and IsListCreation(CodeOf(LineAt(F.Lines, S.Line), csCode), pItem.Sym.Name, Fields) then Continue
            else if (Field = '') and ClassTestSiteOk(CodeOf(LineAt(F.Lines, S.Line), csCode), M.Index, M.Length, pItem) then Continue
            else if (Field = '') and CtorSiteOk(pItem, CodeOf(LineAt(F.Lines, S.Line), csCode), M.Index, M.Length,
              SlotNames(Slots, RoutineAt(F, S.Line).Id), Fields) then Continue
            else if Field = '' then
            begin
              { lane CYC3 (case 15): a generic type argument says why }
              var Gen:= TNameRegEx.Match(CodeOf(LineAt(F.Lines, S.Line), csCode), '([A-Za-z_][\w.]*)\s*<[^<>;]*\b' +
                TNameRegEx.Escape(pItem.Sym.Name) + '\b[^<>;]*>', [roIgnoreCase]);
              if Gen.Success then
                Exit(Format('%s: `%s` is a generic type argument here (`%s`) -- `%s<%s>` and `%3:s<%5:s>` are different ' +
                  'types (E2010), so every use of the constructed type would have to be retyped', [Site, pItem.Sym.Name,
                  Gen.Value, Gen.Groups[1].Value, pItem.Sym.Name, pItem.BaseName]));
              Exit(Format('%s: `%s` is used here as something other than a parameter type (a field, ' +
                'variable, cast or type argument)', [Site, pItem.Sym.Name]));
            end;
            if Why <> '' then Exit(Why);
            Continue;
          end;
      end;
      var Group:= Trim(TNameRegEx.Replace(Param, '^\[\s*ref\s*\]', '', [roIgnoreCase]));
      var Modifier:= LowerCase(Copy(Group, 1, Pos(' ', Group + ' ') - 1));
      if MatchText(Modifier, ['var', 'out']) then
        Exit(Format('%s: `%s` is a `%s` parameter of type `%s`; a base class cannot stand in for it -- %s',
          [Site, Group, Modifier, pItem.Sym.Name, Format(CReasonVarParam, [Modifier])]));
      if MatchText(Modifier, ['const', 'constref']) then Group:= Trim(Copy(Group, Length(Modifier) + 1, MaxInt));
      for var Name in Group.Split([',']) do
      begin
        var Why:= ParamBodyRefusal(S.Fid, S.Line, Trim(Name), Fields, SlotNames(Slots, RoutineAt(F, S.Line).Id));
        if Why <> '' then Exit(Format('%s: parameter `%s` -- %s', [Site, Trim(Name), Why]));
      end;
    end;
  end;
  Result:= '';
end;

{ B4: whether the switch site at (pLine, pCol) of pFid declares a plain field `F: TX;` (B4-b) or a
  local `L: TX` -- in a routine's `var` section, an inline `var L: TX`, or `for var L: TX in` (B4-a). }
function TCyclePlanner.ObjSlotAt(const pItem: TMoveItem; pFid: Int64; pLine, pCol: Integer; out pSlot: TObjSlot): Boolean;
begin
  pSlot:= Default(TObjSlot);
  var F   := GetFile(pFid);
  var Code:= CodePart(LineAt(F.Lines, pLine));
  var Head:= TNameRegEx.Match(Copy(Code, 1, pCol - 1), '(^|\bvar\s+|\bfor\s+var\s+)\s*([A-Za-z_]\w*)\s*:\s*$', [roIgnoreCase]);
  if not Head.Success or not TNameRegEx.IsMatch(Copy(Code, pCol + Length(pItem.Sym.Name), MaxInt), '^\s*(;|:=|in\b)',
    [roIgnoreCase]) then Exit(False);
  pSlot.Name:= Head.Groups[2].Value;
  pSlot.Fid := pFid;
  pSlot.Line:= pLine;
  var R:= RoutineAt(F, pLine);
  if R.Id > 0 then
  begin
    pSlot.RoutineId:= R.Id;
    Exit(True);
  end;
  for var S in F.Syms do
    if (S.Kind = skField) and (S.StartLine = pLine) and SameText(S.Name, pSlot.Name) then
    begin
      pSlot.IsField:= True;
      Exit(True);
    end;
  Result:= False;
end;

{ B4: '' when the slot pSlot switches -- a field is not published (nor unlabelled, $M+), has no
  ref outside its unit; every use of its name in its scope (the unit for a field, the routine
  body for a local) passes IsSlotUse; a member reached through it is read, or is `Free` called;
  otherwise the first offending site, as "`<file>:<line>`: <what>". }
function TCyclePlanner.ObjSlotRefusal(const pItem: TMoveItem; const pSlot: TObjSlot; const pFields: TArray<string>;  // dl:ok cyclomatic-complexity@155b -- REVIEWED 2026-11-22 SLZ-S07: cyclomatic-complexity measured cyclomatic complexity 35 (max 30), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  const pSlots: TArray<TObjSlot>): string;
var
  MA     : TCallEdge;
  Fld    : TSymbol;
  BodyAt : Integer;
  BodyCol: Integer;
begin
  Result:= '';
  var F   := GetFile(pSlot.Fid);
  var What:= Format('%s `%s` (type `%s`) can switch to the base class only when it is read through, compared ' +
    'with nil, freed, or assigned to / from another slot that switches', [(if pSlot.IsField then 'field' else 'local'),
    pSlot.Name, pItem.Sym.Name]);
  var First:= 1;
  var Last := Length(F.Lines);
  if pSlot.IsField then
  begin
    Fld:= Default(TSymbol);
    for var S in F.Syms do
      if (S.Kind = skField) and (S.StartLine = pSlot.Line) and SameText(S.Name, pSlot.Name) then Fld:= S;
    if ContainsText(Fld.Modifiers, 'published') or not Fld.VisExplicit then
      Exit(Format('`%s:%d`: %s; it is published (or in an unlabelled section, published under {$M+}), so RTTI ' +
        'and streaming see its declared type', [ExtractFileName(F.Path), pSlot.Line, What]));
    for var R in FStore.FindReferencesTo(Fld.Id) do
      if R.FileId <> pSlot.Fid then
        Exit(Format('`%s:%d`: %s; it is referred to here, outside its unit', [ExtractFileName(PathOf(R.FileId)),
          R.StartLine, What]));
  end
  else
  begin
    var R:= Default(TSymbol);
    for var S in F.Syms do
      if S.Id = pSlot.RoutineId then R:= S;
    if not HeaderEnd(F.Lines, R.ImplStartLine, R.ImplEndLine, BodyAt, BodyCol) then
      Exit(Format('`%s:%d`: the header of `%s` could not be read', [ExtractFileName(F.Path), R.ImplStartLine, R.Name]));
    First:= BodyAt;
    Last := R.ImplEndLine;
  end;
  var Starts:= CodeStarts(F.Lines);  { a multi-line comment naming the slot is no use of it }
  for var L:= First to Last do
  begin
    if L = pSlot.Line then Continue;
    var Code:= CodeOf(LineAt(F.Lines, L), Starts[L - 1]);
    var Names:= SlotNames(pSlots, if pSlot.IsField then RoutineAt(F, L).Id else pSlot.RoutineId);
    for var U in TNameRegEx.Matches(Code, '\b' + pSlot.Name + '\b', [roIgnoreCase]) do
      if InUsesClause(F.Lines, L, U.Index) then Continue
      else if not IsSlotUse(Code, U.Index, U.Length, Names, pFields) and not ((pItem.CtorName <> '') and
        TNameRegEx.IsMatch(Copy(Code, U.Index + U.Length, MaxInt), '^\s*:=\s*' + pItem.Sym.Name + '\s*\.\s*' + pItem.CtorName + '\b',
          [roIgnoreCase])) then
        Exit(Format('`%s:%d`: %s', [ExtractFileName(F.Path), L, What]));
  end;
  { B8: a method the base class declares `virtual; abstract;` dispatches to the class's own body }
  var Pulled: TArray<string>:= nil;
  if pItem.CtorName <> '' then
    for var B in pItem.BaseMembers do
      if (B.Sym.Kind in [skMethod, skFunction, skProcedure]) or
        { --ctor-wide: a field pulled into the base class is the same memory: a store through the slot is sound }
        (GCtorWide and (B.Sym.Kind = skField)) then Pulled:= Pulled + [B.Sym.Name];
  var Own: TArray<string>:= nil;
  if pItem.CtorName <> '' then
    for var C in FStore.FindAllChildSymbols(pItem.Sym.Id) do Own:= Own + [C.Name];
  for var R in F.Refs do
  begin
    if (R.StartLine < First) or (R.StartLine > Last) or not SameText(R.ReceiverText, pSlot.Name) then Continue;
    var IsRead:= (SameText(R.Kind, 'member-access') and MemberAccessOf(R.Id, MA) and SameText(MA.MemberMode, 'read')) or
      MatchText(R.NameText, Pulled);
    { a member the class does not declare is what it inherits, and the base class inherits it from the same parent:
      same object, same member (--ctor-wide w4; on the default path since 150-CY-10b: `W.Finished` of a TThread
      child). A store stays refused: its setter was never on the whitelist }
    if not IsRead and (pItem.CtorName <> '') and not MatchText(R.NameText, Own) and not TNameRegEx.IsMatch(CodePart(LineAt(F.Lines, R.StartLine)),
      '\b' + pSlot.Name + '\s*\.\s*' + R.NameText + '\s*:=', [roIgnoreCase]) then IsRead:= True;
    if not IsRead and not SameText(R.NameText, 'Free') then
      Exit(Format('`%s:%d`: %s; `%s.%s` is not a read of a member', [ExtractFileName(F.Path), R.StartLine, What,
        pSlot.Name, R.NameText]));
  end;
end;

{ D1 (owner ruling 2026-10-25, option a+): one use of the field pName at pIndex in
  pCode that survives the switch of its element type to the base class:
  `SetLength(F, ..)`, `Length(F)` / `High(F)` / `Low(F)`, a store `F[..] := x`, or
  a read `F[..].M` of a member in pPulled (not followed by `:=`). The brackets
  must close on the same line. }
function IsSwitchableFieldUse(const pCode: string; pIndex, pLen: Integer; const pPulled: TArray<string>;
  const pSlots: TArray<string> = nil): Boolean;
var
  Depth: Integer;
  Close: Integer;
begin
  var Before:= Copy(pCode, 1, pIndex - 1);
  var Rest  := Copy(pCode, pIndex + pLen, MaxInt);
  var SetLen:= TNameRegEx.IsMatch(Before, '\bSetLength\s*\(\s*$', [roIgnoreCase]) and TNameRegEx.IsMatch(Rest, '^\s*,');
  if SetLen or (TNameRegEx.IsMatch(Before, '\b(Length|High|Low)\s*\(\s*$', [roIgnoreCase]) and TNameRegEx.IsMatch(Rest, '^\s*\)')) then
    Exit(True);
  { B4: `for [var] S in F do` with S a slot that switches }
  if (Length(pSlots) > 0) and TNameRegEx.IsMatch(Before, '\bfor\s+(var\s+)?(' + string.Join('|', pSlots) +
    ')\s*(:\s*[\w.<>]+\s*)?in\s+(Self\s*\.\s*)?$', [roIgnoreCase]) and TNameRegEx.IsMatch(Rest, '^\s+do\b', [roIgnoreCase]) then
    Exit(True);
  var Open:= TNameRegEx.Match(Rest, '^\s*\[');
  if not Open.Success then Exit(False);
  Depth:= 0;
  Close:= 0;
  for var I:= Open.Length to Length(Rest) do
  begin
    if Rest[I] = '[' then Inc(Depth)
    else if Rest[I] = ']' then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        Close:= I;
        Break;
      end;
    end;
  end;
  if Close = 0 then Exit(False);
  var After:= Copy(Rest, Close + 1, MaxInt);
  { B4: `S := F[..]` as a whole statement, S a slot that switches }
  var IntoSlot:= (Length(pSlots) > 0) and TNameRegEx.IsMatch(After, '^\s*(;|$|end\b|else\b)', [roIgnoreCase]) and
    TNameRegEx.IsMatch(Before, '(^|[;\s])(Self\s*\.\s*)?(' + string.Join('|', pSlots) + ')\s*:=\s*(Self\s*\.\s*)?$', [roIgnoreCase]);
  if IntoSlot or TNameRegEx.IsMatch(After, '^\s*:=') then Exit(True);
  var Member:= TNameRegEx.Match(After, '^\s*\.\s*([A-Za-z_]\w*)');
  Result:= Member.Success and MatchText(Member.Groups[1].Value, pPulled) and
    not TNameRegEx.IsMatch(Copy(After, Member.Length + 1, MaxInt), '^\s*:=');
end;

{ B4-c: one use of the TList<TX> / TObjectList<TX> field named at pIndex in pCode that survives the
  switch of its element type to the base class (pTypeName = TX): a use IsSwitchableFieldUse admits
  (`F[..] := x`, `F[..].M`, `S := F[..]`, `for S in F do`), the same through `.Items[..]`, a call or read
  of Add / Insert / Remove / IndexOf / Contains / Delete / Clear / Count / Free, a nil test,
  `Assigned(F)` / `FreeAndNil(F)`, or `F := TList<TX>.Create` (TObjectList too) -- the creation is
  switched with the field. Extract, First, Last, ToArray and every other use refuse. }
function IsListFieldUse(const pCode: string; pIndex, pLen: Integer; const pTypeName: string; const pPulled,  // dl:ok too-many-exit-points@7881 -- REVIEWED 2026-11-22 SLZ-S07: too-many-exit-points measured 7 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  pSlots: TArray<string>): Boolean;
begin
  if IsSwitchableFieldUse(pCode, pIndex, pLen, pPulled, pSlots) then Exit(True);
  var Rest:= Copy(pCode, pIndex + pLen, MaxInt);
  var Items:= TNameRegEx.Match(Rest, '^\s*\.\s*Items\b', [roIgnoreCase]);
  if Items.Success and IsSwitchableFieldUse(Copy(pCode, 1, pIndex + pLen - 1) + Copy(Rest, Items.Length + 1, MaxInt),
    pIndex, pLen, pPulled, pSlots) then Exit(True);
  if TNameRegEx.IsMatch(Rest, '^\s*\.\s*(Add|Insert|Remove|IndexOf|Contains|Delete|Clear|Count|Free)\b', [roIgnoreCase]) then
    Exit(True);
  { `var S: TX := F[..]` as a whole statement, S a slot that switches (--ctor-wide w4; default since 150-CY-10b) }
  if (Length(pSlots) > 0) and TNameRegEx.IsMatch(Copy(pCode, 1, pIndex - 1), '\bvar\s+(' + string.Join('|', pSlots) +
    ')\s*:\s*' + pTypeName + '\s*:=\s*(Self\s*\.\s*)?$', [roIgnoreCase]) and TNameRegEx.IsMatch(Rest, '^\s*\[[^;]*\]\s*(;|$)') then Exit(True);
  { the ownership switch of the list itself names no element type (--ctor-wide w4; default since 150-CY-10b) }
  if TNameRegEx.IsMatch(Rest, '^\s*\.\s*OwnsObjects\b', [roIgnoreCase]) then Exit(True);
  if TNameRegEx.IsMatch(Rest, '^\s*(=|<>)\s*nil\b', [roIgnoreCase]) then Exit(True);
  var Before:= Copy(pCode, 1, pIndex - 1);
  if TNameRegEx.IsMatch(Before, '\b(Assigned|FreeAndNil)\s*\(\s*$', [roIgnoreCase]) and TNameRegEx.IsMatch(Rest, '^\s*\)') then
    Exit(True);
  Result:= TNameRegEx.IsMatch(Rest, '^\s*:=\s*T(Object)?List\s*<\s*' + pTypeName + '\s*>\s*\.\s*Create\b', [roIgnoreCase]);
end;
{ D1 (owner ruling 2026-10-25, option a+): whether the switched line pLine of
  pFid declares a FIELD `F: TArray<TX>` / `F: array of TX` (TX = pItem's class)
  that may become `TArray<TXBase>` -- B4-c: or `TList<TX>` / `TObjectList<TX>`, judged by IsListFieldUse. pField is '' when the line is not such a
  field declaration (the caller keeps its general refusal), else the field's
  name. Returns '' when the field switches: it is not published (nor in an
  unlabelled section, which $M+ publishes), the index shows no reference to it
  outside its unit, and every use of its name in its unit passes
  IsSwitchableFieldUse; otherwise the first offending site, as
  "`<file>:<line>`: <what>". }
function TCyclePlanner.FieldSiteRefusal(const pItem: TMoveItem; pFid: Int64; pLine: Integer; out pField: string;
  const pSlots: TArray<string>): string;
var
  Fld   : TSymbol;
  Pulled: TArray<string>;
begin
  pField:= '';
  Result:= '';
  var F:= GetFile(pFid);
  var M:= TNameRegEx.Match(CodePart(LineAt(F.Lines, pLine)), '^\s*([A-Za-z_]\w*)\s*:\s*(TArray\s*<\s*' + pItem.Sym.Name +
    '\s*>|array\s+of\s+' + pItem.Sym.Name + '|(?:TList|TObjectList)\s*<\s*' + pItem.Sym.Name + '\s*>)\s*;\s*$', [roIgnoreCase]);
  if not M.Success then Exit;
  var IsList:= StartsText('TList', Trim(M.Groups[2].Value)) or StartsText('TObjectList', Trim(M.Groups[2].Value));
  Fld:= Default(TSymbol);
  for var S in F.Syms do
    if (S.Kind = skField) and (S.StartLine = pLine) and SameText(S.Name, M.Groups[1].Value) then Fld:= S;
  if Fld.Id = 0 then Exit;
  pField:= Fld.Name;
  var Site:= Format('`%s:%d`', [ExtractFileName(F.Path), pLine]);
  var Head:= if IsList then Format('field `%s` (`%s`) can switch to the base class only when every use is on the ' +
    'list whitelist (Create, Add, Insert, Remove, IndexOf, Contains, Delete, Clear, Count, Free, a store `%s[..] := x`, ' +
    'a read `%s[..].M` of a member the base class gets, `for S in %s`)', [Fld.Name, Trim(M.Groups[2].Value), Fld.Name,
    Fld.Name, Fld.Name])
  else Format('field `%s` (`%s`) can switch to the base class only when every use is SetLength, ' +
    'Length, High, Low, a store `%s[..] := x` or a read `%s[..].M` of a member the base class gets',
    [Fld.Name, Trim(M.Groups[2].Value), Fld.Name, Fld.Name]);
  if ContainsText(Fld.Modifiers, 'published') or not Fld.VisExplicit then
    Exit(Format('%s: %s; it is published (or in an unlabelled section, published under {$M+}), so RTTI ' +
      'and streaming see its declared type', [Site, Head]));
  for var R in FStore.FindReferencesTo(Fld.Id) do
    if R.FileId <> pFid then
      Exit(Format('`%s:%d`: %s; it is referred to here, outside its unit', [ExtractFileName(PathOf(R.FileId)),
        R.StartLine, Head]));
  Pulled:= nil;
  for var B in pItem.BaseMembers do Pulled:= Pulled + [B.Sym.Name];
  { `F[..].M` with M no member of the class itself reads what the class inherits, and the base class inherits it from
    the same parent (a name it does not have fails the dcc gate, never compiles to something else). A list field: on
    the default path since 150-CY-10b (--ctor-wide w4); an array field: --ctor-wide only, as before }
  var Own: TArray<string>:= nil;
  if (GCtorWide or IsList) and (pItem.CtorName <> '') then
  begin
    for var C in FStore.FindAllChildSymbols(pItem.Sym.Id) do Own:= Own + [C.Name];
    for var L:= 1 to Length(F.Lines) do
      for var E in TNameRegEx.Matches(CodePart(LineAt(F.Lines, L)), '\b' + Fld.Name + '\s*\[[^\]]*\]\s*\.\s*([A-Za-z_]\w*)', [roIgnoreCase]) do
        if not MatchText(E.Groups[1].Value, Own) then Pulled:= Pulled + [E.Groups[1].Value];
  end;
  { a multi-line comment naming the field is no use of it }
  var Starts:= CodeStarts(F.Lines);
  for var L:= 1 to Length(F.Lines) do
  begin
    if L = pLine then Continue;
    var Code:= CodeOf(LineAt(F.Lines, L), Starts[L - 1]);
    for var U in TNameRegEx.Matches(Code, '\b' + Fld.Name + '\b', [roIgnoreCase]) do
      if not (if IsList then IsListFieldUse(Code, U.Index, U.Length, pItem.Sym.Name, Pulled, pSlots)
        else IsSwitchableFieldUse(Code, U.Index, U.Length, Pulled, pSlots)) then
        Exit(Format('`%s:%d`: %s', [ExtractFileName(F.Path), L, Head]));
  end;
end;

{ E18 T7 F5: '' when the routine pLine belongs to uses pParam only to read one
  of its members (member_accesses mode read, receiver = the parameter) or to
  compare it with nil; otherwise what it does, with the line. pLine is in the
  routine's implementation header, or in its declaration (interface or class),
  whose body is then checked through the declaration's implementation range.
  No body at all (abstract, external, a forward never implemented here) is a
  refusal: nothing shows the base class is enough for the overrides or callees.
  Every occurrence of the name in the body is classified by its own column:
  followed by `.` (a receiver: the member ref must be a read) or by `= nil` /
  `<> nil` (or preceded by `nil =` / `nil <>`), or -- D1 -- as the whole right
  side of a store `F[..] := p` into one of pFields (fields that switch to
  the base class too); B4: the argument of `F.Add(p)` and its kin (IsListArg), or the whole
  right side of `S := p` into one of pSlots (plain fields / locals that switch); anything else refuses. }
function TCyclePlanner.ParamBodyRefusal(pFid: Int64; pLine: Integer; const pParam: string;
  const pFields: TArray<string>; const pSlots: TArray<string>): string;
var
  Routine: TSymbol;
  MA     : TCallEdge;
  BodyAt : Integer;
  BodyCol: Integer;
begin
  var F:= GetFile(pFid);
  Routine:= RoutineAt(F, pLine);
  if (Routine.Id = 0) or (Routine.ImplStartLine <= 0) or (Routine.ImplEndLine < Routine.ImplStartLine) then
    Exit(Format('it belongs to no routine body in this file (abstract, external or not ' +
      'implemented here), so nothing shows a base class is enough for `%s`', [pParam]));
  if not HeaderEnd(F.Lines, Routine.ImplStartLine, Routine.ImplEndLine, BodyAt, BodyCol) then Exit(Format('the header of `%s` (line %d) could not be read', [Routine.Name, Routine.ImplStartLine]));
  for var L:= BodyAt to Routine.ImplEndLine do
  begin
    var Code:= CodePart(LineAt(F.Lines, L));
    for var M in TNameRegEx.Matches(Code, '\b' + pParam + '\b', [roIgnoreCase]) do
    begin
      if (L = BodyAt) and (M.Index <= BodyCol) then Continue;
      if IsReceiverOrNilTest(Code, M.Index, M.Length) then Continue;
      if IsListArg(Code, M.Index, M.Length, pFields) then Continue;
      { B4: stored whole into a plain field or local that switches (`S := p`) }
      if (Length(pSlots) > 0) and
        TNameRegEx.IsMatch(Copy(Code, 1, M.Index - 1), '(^|[;\s])(Self\s*\.\s*)?(' + string.Join('|', pSlots) + ')\s*:=\s*$',
          [roIgnoreCase]) and
        TNameRegEx.IsMatch(Copy(Code, M.Index + M.Length, MaxInt), '^\s*(;|$|end\b|else\b)', [roIgnoreCase]) then
        Continue;
      if (Length(pFields) > 0) and
        TNameRegEx.IsMatch(Copy(Code, 1, M.Index - 1), '(^|[;\s])(Self\s*\.\s*)?(' + string.Join('|', pFields) +
          ')\s*\[[^;]*\]\s*:=\s*$', [roIgnoreCase]) and
        TNameRegEx.IsMatch(Copy(Code, M.Index + M.Length, MaxInt), '^\s*(;|$|end\b|else\b)', [roIgnoreCase]) then
        Continue;
      Exit(Format('line %d (column %d) uses `%s` other than to read a member or compare it with nil',
        [L, M.Index, pParam]));
    end;
  end;
  Result:= '';
  for var R in F.Refs do
  begin
    if (R.StartLine < Routine.ImplStartLine) or (R.StartLine > Routine.ImplEndLine) then Continue;
    if SameText(R.ReceiverText, pParam) and
      not (SameText(R.Kind, 'member-access') and MemberAccessOf(R.Id, MA) and SameText(MA.MemberMode, 'read')) then
      Exit(Format('line %d: `%s.%s` is not a read of a member', [R.StartLine, pParam, R.NameText]));
  end;
end;
function TCyclePlanner.TryAdd(const pSym: TSymbol; const pCut: TArray<Int64>; out pWhy: string): Boolean;
var
  Item: TMoveItem;
begin
  pWhy:= '';
  if FItems.TryGetValue(pSym.Id, Item) then
  begin
    { a class that only got a base class extracted has NOT moved }
    if Item.Kind <> mvBase then Exit(True);
    pWhy:= Format('`%s` itself stays in its unit -- only its base class moves', [pSym.Name]);
    Exit(False);
  end;
  { 152c CYC3 item 2: a declaration in an include of a unit of the cycle never moves (its stem is the
    include's, so the member test below would call it "outside the cycle") }
  var Site: TIncSite;
  if IncludeDeclSite(pSym, Site) then
  begin
    pWhy:= IncludeDeclWhy(pSym, Site);
    Exit(False);
  end;
  if not FMembers.ContainsKey(StemOfFid(pSym.FileId)) then Exit(True);
  Item:= Classify(pSym, pCut);
  if Item.Kind = mvBlocked then
  begin
    pWhy:= Item.Reason;
    Exit(False);
  end;
  FItems.Add(pSym.Id, Item);
  FOrder.Add(pSym.Id);
  Result:= AddDependencies(Item, pWhy) and AddCompanions(Item, pWhy) and not LeavesHiddenUse(Item, pWhy);
end;

{ 2.12: a private member is open to its whole unit, a protected one to the unit and to descendants. Code that stays behind while the class moves
  loses that (E2361, E2003), so the class cannot move without it. }
function TCyclePlanner.LeavesHiddenUse(const pItem: TMoveItem; out pWhy: string): Boolean;

  function StaysBehind(pLine: Integer): Boolean;
  begin
    for var Id in FOrder do
    begin
      var Other:= FItems[Id];
      if (Other.Sym.FileId = pItem.Sym.FileId) and (Other.Kind in [mvDecl, mvWithBodies]) and InRanges(pLine, MovedRanges(Other)) then Exit(False);
    end;
    Result:= True;
  end;

  function InDescendant(const pFile: TPlanFile; pLine: Integer): Boolean;
  begin
    var Routine:= RoutineAt(pFile, pLine);
    for var S in pFile.Syms do
      if (Routine.Id > 0) and (S.Id = Routine.ParentId) then Exit(FStore.IsDescendantOf(S.Name, pItem.Sym.Name, S.FileId));
    Result:= False;
  end;

begin
  Result:= False;
  if (pItem.Sym.Kind not in [skClass, skRecord]) or (pItem.Kind not in [mvDecl, mvWithBodies]) then Exit;
  var F:= GetFile(pItem.Sym.FileId);
  for var M in FStore.FindAllChildSymbols(pItem.Sym.Id) do
  begin
    var Vis:= VisibilityOfModifiers(M.Modifiers);
    if not M.VisExplicit or not MatchText(Vis, ['private', 'protected']) then Continue;
    for var R in F.Refs do
      if (R.SymbolId = M.Id) and StaysBehind(R.StartLine) and not (SameText(Vis, 'protected') and InDescendant(F, R.StartLine)) then
      begin
        pWhy:= Format('its %s member `%s` is used at line %d by code that stays in the unit', [LowerCase(Vis), M.Name, R.StartLine]);
        Exit(True);
      end;
  end;
end;

function TCyclePlanner.AddDependencies(const pItem: TMoveItem; out pWhy: string): Boolean;
var
  Why: string;
begin
  pWhy:= '';
  for var N in NeedsInRanges(GetFile(pItem.Sym.FileId), MovedRanges(pItem)) do
  begin
    if (N.Owner.Id = pItem.Sym.Id) or not FMembers.ContainsKey(N.OwnerStem) then Continue;
    NotePulledBy(N.Owner, pItem.Sym);
    if not TryAdd(N.Owner, nil, Why) then
    begin
      pWhy:= Format('it needs `%s` (%s), which cannot move: %s', [N.Owner.Name, N.Owner.Kind.ToText, Why]);
      Exit(False);
    end;
    { 149-CY-7: `class of TX` in the leaf must see TX itself; a TX that only gets a base class extracted stays behind }
    var Moved: TMoveItem;
    if (pItem.Sym.Kind = skClassRef) and FItems.TryGetValue(N.Owner.Id, Moved) and (Moved.Kind = mvBase) then
    begin
      pWhy:= Format('it needs `%s` (%s), which cannot move: only its base class would move, and `class of %0:s` in the ' +
        'leaf cannot name a class left in the cycle (a metaclass of the base needs a virtual-constructor proof: 150)',
        [N.Owner.Name, N.Owner.Kind.ToText]);
      Exit(False);
    end;
  end;
  Result:= True;
end;

function TCyclePlanner.AddCompanions(const pItem: TMoveItem; out pWhy: string): Boolean;
var
  Owner: TSymbol;
  Why  : string;
begin
  pWhy:= '';
  if pItem.Kind = mvBase then Exit(True);
  { every other unit-level declaration on the moved lines moves too }
  for var S in GetFile(pItem.Sym.FileId).Syms do
  begin
    if (S.Id = pItem.Sym.Id) or not InRanges(S.StartLine, WithRange(pItem.Decl, nil)) then Continue;
    if (S.Kind = skEnumValue) or not OwnerOf(S, Owner) or (Owner.Id <> S.Id) then Continue;
    NotePulledBy(S, pItem.Sym);
    if not TryAdd(S, nil, Why) then
    begin
      pWhy:= Format('`%s` is declared on the same lines and cannot move: %s', [S.Name, Why]);
      Exit(False);
    end;
  end;
  Result:= True;
end;

procedure TCyclePlanner.NotePulledBy(const pSym, pBy: TSymbol);
begin
  { overwrites a stale entry of a probe that Rollback undid; an item already planned keeps none }
  if FItems.ContainsKey(pSym.Id) then Exit;
  FPulledBy.AddOrSetValue(pSym.Id, Format('%s `%s`', [(if pBy.Kind = skVarDecl then 'var' else 'declaration'), pBy.Name]));
end;

procedure TCyclePlanner.Rollback(pSnap: NativeInt);
begin
  while FOrder.Count > pSnap do
  begin
    FItems.Remove(FOrder.Last);
    FOrder.Delete(FOrder.Count - 1);
  end;
end;

function TCyclePlanner.IsMovedFor(const pOwner: TSymbol; pFid: Int64): Boolean;
var
  Item: TMoveItem;
begin
  { R1: the consumer's calls of the inverted routine go through the pointer }
  if (FInversion.Recipe in [crRoutineInversion, crMemberInterface]) and (pFid = FInversion.ConsumerFid) then  { 150-CY-11: R2 + R1 }
    for var R in FInversion.Routines do
      if pOwner.Id = R.Id then Exit(True);
  { R2: the consumer names the interface instead of the class }
  if (FInversion.Recipe = crMemberInterface) and (pFid = FInversion.ConsumerFid) then
    for var S in FInversion.Surfaces do
      if pOwner.Id = S.ClassId then Exit(True);
  if not FItems.TryGetValue(pOwner.Id, Item) then Exit(False);
  if Item.Kind in [mvDecl, mvWithBodies] then Exit(True);
  for var Fid in Item.CutFids do
    if Fid = pFid then Exit(True);
  Result:= False;
end;

{ ---------------------------------------------------------------------------
  materialise: leaf names, line edits, consumers, uses decisions
  --------------------------------------------------------------------------- }

procedure TCyclePlanner.Materialize;
begin
  var W:= TStopwatch.StartNew;
  AssignLeafNames;
  PlanStage('AssignLeafNames', W);
  MergeLeafCycles;
  PlanStage('MergeLeafCycles', W);
  MarkItemLines;
  DeleteEmptyHeaders;
  PlanStage('MarkItemLines+DeleteEmptyHeaders', W);
  CollectConsumers;
  PlanStage('CollectConsumers', W);
  RewriteQualifiedMoved;
  PlanStage('RewriteQualifiedMoved', W);
  CollectLeafDeps;
  PlanStage('CollectLeafDeps', W);
  DecideUses;
  DecideUnseenIntfEntries;
  PlanStage('DecideUses+DecideUnseenIntfEntries', W);
  RegisterLeaves;
  ExtendLeaves;
  BuildUsesEdits;
  PlanStage('RegisterLeaves+ExtendLeaves+BuildUsesEdits', W);
  Predict;
  PlanStage('Predict', W);
end;

procedure TCyclePlanner.AssignLeafNames;
begin
  { E18 T4b: the catalog names the leaf `<Source>.Untangle` and finds an existing
    one that is still a leaf for this group (udExtend) }
  var Root:= if FProjectFid > 0 then ExtractFilePath(PathOf(FProjectFid)) else '';
  for var Id in FOrder do
  begin
    var Stem:= FItems[Id].Stem;
    if FLeafName.ContainsKey(Stem) then Continue;
    var Leaf:= ResolveUntangleLeaf(FStore, Stem, FComp, Root);
    FLeafInfo.Add(Stem, Leaf);
    FLeafName.Add(Stem, Leaf.UnitName);
    FLeafPath.Add(Stem, Leaf.Path);
  end;
end;



{ Lane cyc4 (D1): one leaf per source stem is F2047 again when the moved declarations of two stems need each
  other (the leaves would use each other in their interfaces). Stems that form a cycle over those needs share
  the leaf of the first of them (FLeafMerged, FMergedOrder), when PlanLeafMerge can order the declarations;
  otherwise FLeafCycleWhy makes the plan refuse coupling-remains. Runs before CollectConsumers, so every
  uses entry the plan writes already names the merged leaf. }
procedure TCyclePlanner.MergeLeafCycles;
var
  Stems: TList<string>;
  Reach: TDictionary<string, Boolean>;
  Done : TDictionary<string, Boolean>;
  Group: TList<string>;
  Other: TMoveItem;
  Order: TArray<Int64>;
  Why  : string;
begin
  Stems:= TList<string>.Create;
  Reach:= TDictionary<string, Boolean>.Create;
  Done := TDictionary<string, Boolean>.Create;
  Group:= TList<string>.Create;
  try
    for var Id in FOrder do
    begin
      AddUnique(Stems, FItems[Id].Stem);
      for var N in NeedsInRanges(GetFile(FItems[Id].Sym.FileId), MovedRanges(FItems[Id])) do
        if (N.OwnerStem <> FItems[Id].Stem) and FItems.TryGetValue(N.Owner.Id, Other) then
          Reach.AddOrSetValue(FItems[Id].Stem + '>' + Other.Stem, True);
    end;
    { transitive closure: the stems of one cycle are few }
    for var K in Stems do
      for var A in Stems do
        for var B in Stems do
          if Reach.ContainsKey(A + '>' + K) and Reach.ContainsKey(K + '>' + B) then Reach.AddOrSetValue(A + '>' + B, True);
    for var A in Stems do
    begin
      if Done.ContainsKey(A) then Continue;
      Group.Clear;
      Group.Add(A);
      for var B in Stems do
        if (B <> A) and Reach.ContainsKey(A + '>' + B) and Reach.ContainsKey(B + '>' + A) then
        begin
          Group.Add(B);
          Done.AddOrSetValue(B, True);
        end;
      if Group.Count < 2 then Continue;
      if not PlanLeafMerge(Group.ToArray, Order, Why) then
      begin
        FLeafCycleWhy:= Format('the declarations moving out of `%s` need each other, so their new units would use ' +
          'each other in their interfaces (F2047), and one unit cannot hold them: %s',
          [string.Join('`, `', Group.ToArray), Why]);
        Continue;
      end;
      FMergedOrder.AddOrSetValue(A, Order);
      for var I:= 1 to Group.Count - 1 do
      begin
        FLeafMerged.AddOrSetValue(Group[I], A);
        FLeafName[Group[I]]:= FLeafName[A];
        FLeafPath[Group[I]]:= FLeafPath[A];
      end;
    end;
  finally
    Group.Free;
    Done.Free;
    Reach.Free;
    Stems.Free;
  end;
end;

{ Lane cyc4 (D1): whether pNeed keeps pItem from its place in a merged leaf: it names a type of the merge not placed
  yet, and neither is that type a class or interface used by reference (a forward declaration covers it). }
function TCyclePlanner.LeafNeedBlocks(const pItem: TMoveItem; const pNeed: TNeed; const pStems: TArray<string>; pPlaced: TList<Int64>): Boolean;
var
  Other: TMoveItem;
begin
  Result:= False;
  if (pNeed.Owner.Id = pItem.Sym.Id) or pPlaced.Contains(pNeed.Owner.Id) or not FItems.TryGetValue(pNeed.Owner.Id, Other) then Exit;
  if not MatchText(Other.Stem, pStems) then Exit;
  if pNeed.Owner.Kind not in [skClass, skInterface] then Exit(True);
  Result:= TNameRegEx.IsMatch(pItem.Sym.Heritage, '\b' + TNameRegEx.Escape(pNeed.Owner.Name) + '\b', [roIgnoreCase]);
end;

{ Lane cyc4 (D1): the declaration order of one merged leaf, or False with the reason. It holds a single `type`
  block (a forward declaration is resolved only inside its own block), so only plain types without bodies, in
  new leaves, merge. A class or interface used by mere reference can come later behind a forward declaration;
  an ancestor, and any other type, must be complete first. Source order wherever those rules leave a choice. }
function TCyclePlanner.PlanLeafMerge(const pStems: TArray<string>; out pOrder: TArray<Int64>; out pWhy: string): Boolean;
var
  Items : TList<TMoveItem>;
  Placed: TList<Int64>;
begin
  pOrder:= nil;
  pWhy  := '';
  if FInversion.Recipe <> crNone then
  begin
    pWhy:= 'a routine-call inversion or member hand-over shares the leaf';
    Exit(False);
  end;
  Items := TList<TMoveItem>.Create;
  Placed:= TList<Int64>.Create;
  try
    for var Stem in pStems do
    begin
      if FLeafInfo[Stem].Decision <> udCreate then
      begin
        pWhy:= Format('`%s` already exists', [FLeafName[Stem]]);
        Exit(False);
      end;
      var First:= Items.Count;
      for var Id in FOrder do
        if FItems[Id].Stem = Stem then
        begin
          var Item:= FItems[Id];
          if (Item.Kind <> mvDecl) or not SameText(Item.Keyword, 'type') or
            TNameRegEx.IsMatch(LineAt(GetFile(Item.Sym.FileId).Lines, Item.Sym.StartLine), '^\s*\w+\s*<') then
          begin
            pWhy:= Format('`%s` is not a plain type declaration without bodies', [Item.Sym.Name]);
            Exit(False);
          end;
          var At:= First;
          while (At < Items.Count) and (Items[At].Decl.First < Item.Decl.First) do Inc(At);
          Items.Insert(At, Item);
        end;
    end;
    while Items.Count > 0 do
    begin
      var Pick:= -1;
      for var I:= 0 to Items.Count - 1 do
      begin
        var Ready:= True;
        for var N in NeedsInRanges(GetFile(Items[I].Sym.FileId), MovedRanges(Items[I])) do
          if LeafNeedBlocks(Items[I], N, pStems, Placed) then Ready:= False;
        if Ready then
        begin
          Pick:= I;
          Break;
        end;
      end;
      if Pick < 0 then
      begin
        pWhy:= Format('`%s` needs a type that needs it, by value or as an ancestor', [Items[0].Sym.Name]);
        Exit(False);
      end;
      Placed.Add(Items[Pick].Sym.Id);
      Items.Delete(Pick);
    end;
    pOrder:= Placed.ToArray;
    Result:= True;
  finally
    Placed.Free;
    Items.Free;
  end;
end;

{ Lane cyc4 (D1): pStem and the stems merged into its leaf. }
function TCyclePlanner.MergedStems(const pStem: string): TArray<string>;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    L.Add(pStem);
    for var Pair in FLeafMerged do
      if Pair.Value = pStem then L.Add(Pair.Key);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TCyclePlanner.ForwardText(const pItem: TMoveItem): string;
begin
  Result:= Format('  %s = %s;', [pItem.Sym.Name, (if pItem.Sym.Kind = skInterface then 'interface' else 'class')]);
end;

{ Lane cyc4 (D1): the forward declarations of a merged leaf: each class or interface used before its place. }
function TCyclePlanner.MergedForwards(const pOrder: TArray<Int64>): TArray<string>;
var
  L    : TList<string>;
  Other: TMoveItem;
begin
  L:= TList<string>.Create;
  try
    for var I:= 0 to High(pOrder) do
      for var N in NeedsInRanges(GetFile(FItems[pOrder[I]].Sym.FileId), MovedRanges(FItems[pOrder[I]])) do
        if (N.Owner.Id <> pOrder[I]) and FItems.TryGetValue(N.Owner.Id, Other) then
          for var J:= I + 1 to High(pOrder) do
            if pOrder[J] = N.Owner.Id then AddUnique(L, ForwardText(Other));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

{ 2.12: the line that declares the class or interface forward (`TX = class;`) in its unit; 0 when there is none. It goes with the declaration:
  left behind it is a type never completed (E2086), and lost it leaves a declaration that names the type before its place (E2003). }
function TCyclePlanner.ForwardLine(const pItem: TMoveItem): Integer;
begin
  Result:= 0;
  if (pItem.Sym.Kind not in [skClass, skInterface]) or (pItem.Kind = mvBase) then Exit;
  var F:= GetFile(pItem.Sym.FileId);
  for var S in F.Syms do
    if (S.Kind = pItem.Sym.Kind) and SameText(S.Name, pItem.Sym.Name) and (S.StartLine < pItem.Decl.First) and
      TNameRegEx.IsMatch(CodePart(LineAt(F.Lines, S.StartLine)), '^\s*' + S.Name + '\s*=\s*(class|interface|dispinterface)\s*;\s*$', [roIgnoreCase]) then
      Exit(S.StartLine);
end;

function TCyclePlanner.QualKey(pFid: Int64; pSect: TSect; const pStem: string): string;
begin
  Result:= SectKey(pFid, pSect) + '>' + pStem;
end;

{ Lane cyc4 (D3): one line of RewriteQualifiedIn. The current text of the line is built on: an earlier edit of it (R1's
  pointer, a base switch) stays. pStartBrace / pStartParen: the comment state at the start of the line. }
procedure TCyclePlanner.RewriteQualifiedLine(const pF: TPlanFile; pLine: Integer; const pStem, pRx: string;
  const pNames: TArray<string>; pStartBrace, pStartParen: Boolean);
var
  Extra : TList<TFileEdit>;
  Earlier: string;
begin
  var EditAt:= -1;
  if not FExtraEdits.TryGetValue(pF.Fid, Extra) then Extra:= nil;
  if Extra <> nil then
    for var K:= 0 to Extra.Count - 1 do
      if (Extra[K].Kind = ekReplace) and (Extra[K].First = pLine) then EditAt:= K;
  var Text:= pF.Lines[pLine - 1];
  if EditAt >= 0 then Text:= Extra[EditAt].NewLines[0]
  else if FReplaced.TryGetValue(LineKey(pF.Fid, pLine), Earlier) then Text:= Earlier;
  var Sect:= SectOf(pF, pLine);
  var DeclUnit:= UnitNameOfStem(pStem);
  var Changed:= False;
  var Ms:= TNameRegEx.Matches(CodeOnly(Text, pStartBrace, pStartParen), pRx, [roIgnoreCase]);
  for var M:= Ms.Count - 1 downto 0 do
  begin
    var Name:= Ms[M].Groups[1].Value;
    if FidOfStem(LowerCase(DeclUnit + '.' + Name)) > 0 then Continue;  { a dotted unit, e.g. its leaf }
    if MatchText(Name, pNames) then
    begin
      Text:= Copy(Text, 1, Ms[M].Index - 1) + FLeafName[pStem] + '.' + Name + Copy(Text, Ms[M].Index + Ms[M].Length, MaxInt);
      Changed:= True;
    end
    else FQualStill.AddOrSetValue(QualKey(pF.Fid, Sect, pStem), Format('`%s` line %d', [Name, pLine]));
  end;
  if not Changed then Exit;
  FQualMoved.AddOrSetValue(QualKey(pF.Fid, Sect, pStem), True);
  AddUses(pF.Fid, Sect, UsesEntryFor(pF, pStem));
  if EditAt < 0 then
  begin
    MarkReplaced(pF.Fid, pLine, Text);
    Exit;
  end;
  var E:= Extra[EditAt];
  E.NewLines:= [Text];
  Extra[EditAt]:= E;
end;

{ Lane cyc4 (D3): every code occurrence of pRx in pF that is no uses-clause line (a uses clause names units, not
  members: `Unit.Untangle` there is no use of Unit) and no line that moves away. }
procedure TCyclePlanner.RewriteQualifiedIn(const pF: TPlanFile; const pStem, pRx: string; const pNames: TArray<string>);
begin
  var InBrace:= False;
  var InParen:= False;
  for var L:= 1 to Length(pF.Lines) do
  begin
    var StartBrace:= InBrace;
    var StartParen:= InParen;
    var Code:= CodeOnly(pF.Lines[L - 1], InBrace, InParen);
    if IsDeleted(pF.Fid, L) or not TNameRegEx.IsMatch(Code, pRx, [roIgnoreCase]) then Continue;
    var InClause:= False;
    for var U in pF.UsesList do
      if (not U.FromInclude) and (L >= U.StartLine) and (L <= U.EndLine) then InClause:= True;
    if not InClause then RewriteQualifiedLine(pF, L, pStem, pRx, pNames, StartBrace, StartParen);
  end;
end;

{ Lane cyc4 (D3): `Unit.X` is no ref in the index, so a declaration that moves leaves that text behind and the
  build fails. Every code occurrence of `<source unit>.<moved name>`, in the source and in every unit that uses
  it, becomes `<leaf unit>.<name>` (always legal: the name now lives there) and the file gains the leaf. FQualMoved
  and FQualStill tell DecideOne what those lines still need: a `Unit.Y` that does not move keeps the entry. }
procedure TCyclePlanner.RewriteQualifiedMoved;
var
  Names: TList<string>;
  Files: TList<Int64>;
  Users: TList<Int64>;
begin
  Names:= TList<string>.Create;
  Files:= TList<Int64>.Create;
  try
    for var Stem in FComp do
    begin
      Names.Clear;
      for var Id in FOrder do
        if (FItems[Id].Kind <> mvBase) and (FItems[Id].Stem = Stem) then Names.Add(FItems[Id].Sym.Name);
      if Names.Count = 0 then Continue;
      var Decl:= GetFile(FidOfStem(Stem));
      Files.Clear;
      Files.Add(Decl.Fid);
      if FUsersOf.TryGetValue(Stem, Users) then
        for var U in Users do
          if not Files.Contains(U) then Files.Add(U);
      var Parts:= Decl.UnitName.Split(['.']);
      for var I:= 0 to High(Parts) do Parts[I]:= TNameRegEx.Escape(Parts[I]);
      var Rx:= CUnitQualifierStart + string.Join('\s*\.\s*', Parts) + '\s*\.\s*([A-Za-z_]\w*)';
      for var Fid in Files do RewriteQualifiedIn(GetFile(Fid), Stem, Rx, Names.ToArray);
    end;
  finally
    Files.Free;
    Names.Free;
  end;
end;

function TCyclePlanner.LeafStems(pDecision: TUntangleDecision): TArray<string>;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    for var Id in FOrder do
      if FLeafInfo.ContainsKey(FItems[Id].Stem) and (FLeafInfo[FItems[Id].Stem].Decision = pDecision) and
        not FLeafMerged.ContainsKey(FItems[Id].Stem) then
        AddUnique(L, FItems[Id].Stem);
    if IsInversionStem(FInversion.DeclStem) and (FLeafInfo[FInversion.DeclStem].Decision = pDecision) then
      AddUnique(L, FInversion.DeclStem);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

procedure TCyclePlanner.Touch(pFid: Int64);
begin
  if not FTouched.Contains(pFid) then FTouched.Add(pFid);
end;

procedure TCyclePlanner.MarkDeleted(pFid: Int64; const pRange: TLineRange);
begin
  Touch(pFid);
  for var I:= pRange.First to pRange.Last do FDeleted.AddOrSetValue(LineKey(pFid, I), True);
end;

function TCyclePlanner.IsDeleted(pFid: Int64; pLine: Integer): Boolean;
begin
  Result:= FDeleted.ContainsKey(LineKey(pFid, pLine));
end;

procedure TCyclePlanner.MarkReplaced(pFid: Int64; pLine: Integer; const pText: string);
begin
  Touch(pFid);
  FReplaced.AddOrSetValue(LineKey(pFid, pLine), pText);
end;

procedure TCyclePlanner.MarkItemLines;
begin
  for var Id in FOrder do
  begin
    var Item:= FItems[Id];
    var Fid := Item.Sym.FileId;
    if Item.Kind <> mvBase then
    begin
      for var R in MovedRanges(Item) do MarkDeleted(Fid, R);
      var Ahead:= ForwardLine(Item);
      if Ahead > 0 then MarkDeleted(Fid, OneRange(Ahead, Ahead));
      if Item.SameLine then
      begin
        { W6 C6: the keyword line stays (DeleteEmptyHeaders drops it with an emptied block) }
        var Line:= LineAt(GetFile(Fid).Lines, Item.Header);
        FDeleted.Remove(LineKey(Fid, Item.Header));
        MarkReplaced(Fid, Item.Header, Copy(Line, 1, IndentOf(Line)) + Item.Keyword);
      end;
      Continue;
    end;
    var F:= GetFile(Fid);
    MarkReplaced(Fid, Item.Sym.StartLine, Item.HeaderNew);
    for var M in Item.BaseMembers do
      if M.Sym.Kind in [skMethod, skFunction, skProcedure] then
      begin
        var Last:= LineAt(F.Lines, M.Sym.EndLine);
        var Code:= CodePart(Last);
        MarkReplaced(Fid, M.Sym.EndLine, TrimRight(Code) + COverrideTail + Copy(Last, Length(Code) + 1, MaxInt));
      end
      else MarkDeleted(Fid, M.Range);
    for var S in Item.Switches do MarkReplaced(S.Fid, S.Line, S.NewText);
  end;
  AddCtorEdits;
end;

{ B8: per unit that declares an inverted class: the New<TX> bodies in front of the section that closes the
  implementation, and the pointer assignments at the head of its initialization. }
procedure TCyclePlanner.AddCtorEdits;
var
  Fids  : TList<Int64>;
  Bodies: TList<string>;
  Assign: TList<string>;
  R     : TRecipeEdit;
  E     : TFileEdit;
begin
  Fids  := TList<Int64>.Create;
  Bodies:= TList<string>.Create;
  Assign:= TList<string>.Create;
  try
    for var Id in FOrder do
      if (FItems[Id].CtorName <> '') and not Fids.Contains(FItems[Id].Sym.FileId) then Fids.Add(FItems[Id].Sym.FileId);
    for var Fid in Fids do
    begin
      Bodies.Clear;
      Assign.Clear;
      for var Id in FOrder do
      begin
        var Item:= FItems[Id];
        if (Item.CtorName = '') or (Item.Sym.FileId <> Fid) then Continue;
        var Fn:= CCtorFuncPrefix + Item.Sym.Name;
        Bodies.Add(Format('function %s%s: %s;', [Fn, Item.CtorSig, Item.BaseName]));
        Bodies.Add('begin');
        Bodies.Add(Format('  Result := %s.%s%s;', [Item.Sym.Name, Item.CtorName, CtorArgs(Item.CtorSig)]));
        Bodies.Add('end;');
        Bodies.Add('');
        Assign.Add(Format('  %s%s := %s;', [Fn, CCtorPtrSuffix, Fn]));
      end;
      var F:= GetFile(Fid);
      if not AssignmentEdit(F.Lines, Fid, Assign.ToArray, R) then Continue;  { CtorSiteLine's file parsed: it has an `end.` }
      E:= Default(TFileEdit);
      E.First:= R.Line;
      E.Last := R.Line;
      if SameText(Trim(CodePart(LineAt(F.Lines, R.Line))), 'initialization') then
      begin
        E.Kind    := ekInsertAfter;
        E.NewLines:= R.NewLines;
        EditList(Fid).Add(E);
        E.First   := R.Line - 1;
        E.Last    := R.Line - 1;
        E.NewLines:= Bodies.ToArray;
        EditList(Fid).Add(E);
      end
      else
      begin
        E.Kind    := if R.Replace then ekReplace else ekInsertAfter;
        E.NewLines:= Bodies.ToArray + R.NewLines;
        EditList(Fid).Add(E);
      end;
    end;
  finally
    Assign.Free;
    Bodies.Free;
    Fids.Free;
  end;
end;

procedure TCyclePlanner.DeleteEmptyHeaders;
begin
  { a `type` / `var` block whose every declaration moved loses its keyword too }
  for var Id in FOrder do
  begin
    var Item:= FItems[Id];
    if Item.Kind = mvBase then Continue;
    var F    := GetFile(Item.Sym.FileId);
    var Empty:= True;
    for var L:= Item.Header + 1 to BlockEnd(F.Lines, Item.Header) - 1 do
      if not (IsDeleted(F.Fid, L) or IsCommentOnly(LineAt(F.Lines, L))) then Empty:= False;
    if Empty then
    begin
      FReplaced.Remove(LineKey(F.Fid, Item.Header));
      MarkDeleted(F.Fid, OneRange(Item.Header, Item.Header));
    end;
  end;
end;

procedure TCyclePlanner.AddConsumer(const pItem: TMoveItem; pFid: Int64; pSect: TSect; pLine: Integer);
var
  L: TList<TConsumer>;
  C: TConsumer;
begin
  if not FConsumers.TryGetValue(pItem.Sym.Id, L) then
  begin
    L:= TList<TConsumer>.Create;
    FConsumers.Add(pItem.Sym.Id, L);
  end;
  for var I:= 0 to L.Count - 1 do
    if (L[I].Fid = pFid) and (L[I].Sect = pSect) then
    begin
      C:= L[I];
      if pLine < C.Line then C.Line:= pLine;
      L[I]:= C;
      Exit;
    end;
  C.Fid := pFid;
  C.Sect:= pSect;
  C.Line:= pLine;
  L.Add(C);
  AddUses(pFid, pSect, UsesEntryFor(GetFile(pFid), pItem.Stem));
end;

procedure TCyclePlanner.CollectConsumers;
var
  Users: TList<Int64>;
  Files: TList<Int64>;
begin
  Files:= TList<Int64>.Create;
  try
    for var Id in FOrder do
    begin
      var Item:= FItems[Id];
      if Item.Kind = mvBase then
      begin
        AddConsumer(Item, Item.Sym.FileId, scIntf, Item.Sym.StartLine);
        for var S in Item.Switches do AddConsumer(Item, S.Fid, SectOf(GetFile(S.Fid), S.Line), S.Line);
        Continue;
      end;
      Files.Clear;
      Files.Add(Item.Sym.FileId);
      if FUsersOf.TryGetValue(Item.Stem, Users) then
        for var U in Users do
          if not Files.Contains(U) then Files.Add(U);
      for var Fid in Files do
        for var N in NeedsOf(Fid) do
          if (N.Owner.Id = Item.Sym.Id) and not IsDeleted(Fid, N.Line) then AddConsumer(Item, Fid, N.Sect, N.Line);
    end;
  finally
    Files.Free;
  end;
end;

procedure TCyclePlanner.CollectLeafDeps;
var
  Deps : TList<string>;
  Other: TMoveItem;
begin
  for var Id in FOrder do
  begin
    var Item:= FItems[Id];
    if not FLeafDeps.TryGetValue(Item.Stem, Deps) then
    begin
      Deps:= TList<string>.Create;
      FLeafDeps.Add(Item.Stem, Deps);
    end;
    for var N in NeedsInRanges(GetFile(Item.Sym.FileId), MovedRanges(Item)) do
    begin
      if N.OwnerStem = Item.Stem then Continue;
      if FItems.TryGetValue(N.Owner.Id, Other) then AddUnique(Deps, FLeafName[Other.Stem])
      else if not FMembers.ContainsKey(N.OwnerStem) then AddUnique(Deps, UnitNameOfStem(N.OwnerStem));
    end;
    if FLeafCycleWhy = '' then FLeafCycleWhy:= MovedSccQualifier(Item);
  end;
end;

{ Lane 148 CY (144 cycq q10b): a moved line naming another unit of the cycle qualified -- `DUnit.Foo(2)` in a
  method body that moves with its class -- needs that unit in the leaf, so the leaf would be in the cycle; the
  index may not even resolve the name (then no need records it and the leaf's uses lose it: E2003 at the gate).
  Refused up front (coupling-remains) instead of at the compile gate. A qualified name of a declaration the plan
  moves too is not counted (RewriteQualifiedMoved points it at the leaf). Code only: comments and strings are
  stripped per line. Returns the reason, or ''. }
function TCyclePlanner.MovedSccQualifier(const pItem: TMoveItem): string;
begin
  Result:= '';
  var F:= GetFile(pItem.Sym.FileId);
  for var Stem in FComp do
  begin
    if Stem = pItem.Stem then Continue;
    var Parts:= UnitNameOfStem(Stem).Split(['.']);
    for var I:= 0 to High(Parts) do Parts[I]:= TNameRegEx.Escape(Parts[I]);
    var Rx:= '(?<![\w.@])' + string.Join('\s*\.\s*', Parts) + '\s*\.\s*([A-Za-z_]\w*)';
    for var R in MovedRanges(pItem) do
      for var L:= R.First to R.Last do
        for var M in TNameRegEx.Matches(CodePart(LineAt(F.Lines, L)), Rx, [roIgnoreCase]) do
        begin
          var Moved:= False;
          for var Id in FOrder do
            Moved:= Moved or ((FItems[Id].Stem = Stem) and SameText(FItems[Id].Sym.Name, M.Groups[1].Value));
          if not Moved then
            Exit(Format('line %d of `%s` names `%s` qualified by its unit, a unit of the cycle; the line moves to `%s`, ' +
              'which would then use `%s`', [L, ExtractFileName(F.Path), Trim(M.Value), FLeafName[pItem.Stem],
              UnitNameOfStem(Stem)]));
        end;
  end;
end;

procedure TCyclePlanner.DecideUses;
begin
  for var Stem in FComp do
  begin
    var F:= GetFile(FidOfStem(Stem));
    for var U in F.UsesList do
    begin
      var B:= LowerCase(U.UnitName);
      if (B = Stem) or not FMembers.ContainsKey(B) or not FLeafName.ContainsKey(B) then Continue;
      if U.Section in [uusInterface, uusImplementation] then DecideOne(F, U);
    end;
  end;
end;

procedure TCyclePlanner.DecideOne(const pA: TPlanFile; const pU: TUnitUse);
var
  D      : TUsesDecision;
  Had    : array [Boolean] of Boolean;
  Still  : array [Boolean] of TList<string>;
  InImpl : Boolean;
  Partner: string;
begin
  Partner    := LowerCase(pU.UnitName);
  InImpl     := pU.Section = uusImplementation;
  Had[False] := False;
  Had[True]  := False;
  Still[False]:= TList<string>.Create;
  Still[True] := TList<string>.Create;
  try
    for var N in NeedsOf(pA.Fid) do
    begin
      if N.OwnerStem <> Partner then Continue;
      { lane cyc4 (D1): a need on a line that moves away was seen, and needs nothing here any more }
      Had[N.Sect = scImpl]:= True;
      if IsDeleted(pA.Fid, N.Line) or IsMovedFor(N.Owner, pA.Fid) then Continue;
      var Shown:= False;
      for var S in Still[N.Sect = scImpl] do
        if StartsText('`' + N.RefName + '`', S) then Shown:= True;
      if not Shown then Still[N.Sect = scImpl].Add(Format('`%s` line %d', [N.RefName, N.Line]));
    end;
    { lane cyc4 (D3): `Unit.X` is no need of the index: a rewritten one was seen, one that stays needs the entry }
    for var S:= False to True do
    begin
      var Sect:= if S then scImpl else scIntf;
      var Left: string;
      if FQualMoved.ContainsKey(QualKey(pA.Fid, Sect, Partner)) then Had[S]:= True;
      if FQualStill.TryGetValue(QualKey(pA.Fid, Sect, Partner), Left) then
      begin
        Had[S]:= True;
        Still[S].Add(Left);
      end;
    end;
    D.Fid        := pA.Fid;
    D.PartnerStem:= Partner;
    D.Sect       := if InImpl then scImpl else scIntf;
    if not Had[InImpl] then D.Verdict:= uvKeepUnseen
    else if Still[InImpl].Count > 0 then D.Verdict:= uvKeep
    else if (not InImpl) and (Still[True].Count > 0) then D.Verdict:= uvMove
    else D.Verdict:= uvRemove;
    D.Still:= string.Join(', ', Still[InImpl or (D.Verdict = uvMove)].ToArray);
  finally
    Still[True].Free;
    Still[False].Free;
  end;
  FDecisions.Add(D);
  if D.Verdict in [uvMove, uvRemove] then DelUses(pA.Fid, D.Sect, Partner);
  if D.Verdict = uvMove then AddUses(pA.Fid, scImpl, EntryText(pA, pU));
end;

type
  { A3-a: one identifier CodeIdentsIn found, at its 1-based line }
  TLexIdent = record
    Name: string;
    Line: Integer;
  end;


{ A3-a: every identifier of lines pFirst..pLast (1-based) in code (CodeOnly); a dotted name gives
  each of its segments; the unit names of a `uses ... ;` clause are skipped (they name units, not
  exports); numeric literals (`1e5`, `$FF`, `#13`) are not identifiers. }
function CodeIdentsIn(const pLines: TArray<string>; pFirst, pLast: Integer): TArray<TLexIdent>;
var
  L      : TList<TLexIdent>;
  InBrace: Boolean;
  InParen: Boolean;
  InUses : Boolean;
  X      : TLexIdent;
begin
  L:= TList<TLexIdent>.Create;
  try
    InBrace:= False;
    InParen:= False;
    InUses := False;
    for var Ln:= pFirst to pLast do
      for var M in TNameRegEx.Matches(CodeOnly(LineAt(pLines, Ln), InBrace, InParen), '[0-9$#]\w*|[A-Za-z_]\w*|;') do
      begin
        if M.Value = ';' then InUses:= False
        else if SameText(M.Value, 'uses') then InUses:= True
        else if (not InUses) and not CharInSet(M.Value[1], ['0'..'9', '$', '#']) then
        begin
          X.Name:= M.Value;
          X.Line:= Ln;
          L.Add(X);
        end;
      end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;
{ A3-a: the first identifier in section pSect of pFrom's text that names a top-level interface
  export of pTo (an enum value counts) and is not a top-level declaration of pFrom itself; ''
  when none. The cross-check that tells "the interface uses nothing of pTo" from "the index
  missed a use" before an interface entry the index saw no use for is moved or removed. }
function TCyclePlanner.LexicalUseOf(const pFrom, pTo: string; pSect: TSect; out pLine: Integer): string;
var
  Exported: TDictionary<string, Boolean>;
  Owner   : TSymbol;
begin
  Result:= '';
  pLine := 0;
  Owner := Default(TSymbol);
  var FA:= GetFile(FidOfStem(pFrom));
  var FB:= GetFile(FidOfStem(pTo));
  Exported:= TDictionary<string, Boolean>.Create;
  try
    for var S in FB.Syms do
      if OwnerOf(S, Owner) and ((FB.ImplLine = 0) or (Owner.StartLine < FB.ImplLine)) then
        Exported.AddOrSetValue(LowerCase(S.Name), True);
    for var S in FA.Syms do
      if OwnerOf(S, Owner) then Exported.Remove(LowerCase(S.Name));
    var First:= if pSect = scIntf then FA.IntfLine + 1 else FA.ImplLine + 1;
    var Last := if (pSect = scIntf) and (FA.ImplLine > 0) then FA.ImplLine - 1 else Length(FA.Lines);
    if (pSect = scImpl) and (FA.ImplLine = 0) then Exit;
    for var X in CodeIdentsIn(FA.Lines, First, Last) do
      if Exported.ContainsKey(LowerCase(X.Name)) then
      begin
        pLine:= X.Line;
        Exit(X.Name);
      end;
  finally
    Exported.Free;
  end;
end;

{ A3-a: whether DecideUnseenIntfEntries moved or removed pFrom's interface entry for pTo. }
function TCyclePlanner.IntfEntryDecided(const pFrom, pTo: string): Boolean;
begin
  for var D in FDecisions do
    if (D.Fid = FidOfStem(pFrom)) and (D.PartnerStem = pTo) and (D.Sect = scIntf) and
      (D.Verdict in [uvMove, uvRemove]) then Exit(True);
  Result:= False;
end;

{ A3-a (plan 2026-10-25-cycles-fix-refusal-recipes.md): an interface uses entry A -> B between
  units of the cycle for which the index records NO interface need is decided from what the
  implementation needs, as DecideOne decides a partner whose declarations move -- unless the text
  of A's interface names an export of B (LexicalUseOf), which keeps the `unresolved-edge`
  refusal. The implementation uses B (an index need or a lexical use) -> move the entry down;
  nothing does -> remove it. A uvKeepUnseen decision DecideOne made for the same entry is
  replaced. An entry that comes from an include is left alone (BuildClauseEdit refuses it). The
  compile gate rolls back a use both the index and the scan missed (E2003). }
procedure TCyclePlanner.DecideUnseenIntfEntries;
begin
  for var A in FComp do
    for var B in FComp do
      if (A <> B) and FGraph.IntfEdges.ContainsKey(A + '->' + B) and not IntfEntryDecided(A, B) then
        DecideUnseenIntfEntry(A, B);
end;

{ A3-a: DecideUnseenIntfEntries for the one interface edge pFrom -> pTo. }
procedure TCyclePlanner.DecideUnseenIntfEntry(const pFrom, pTo: string);
var
  F       : TPlanFile;
  U       : TUnitUse;
  D       : TUsesDecision;
  Still   : TList<string>;
  Idx     : Integer;
  HitLine : Integer;
  Lex     : string;
  Replaced: Boolean;
begin
  for var N in NeedsOf(FidOfStem(pFrom)) do
    if (N.Sect = scIntf) and (N.OwnerStem = pTo) then Exit;
  if LexicalUseOf(pFrom, pTo, scIntf, HitLine) <> '' then Exit;
  F:= GetFile(FidOfStem(pFrom));
  Idx:= -1;
  for var K:= 0 to High(F.UsesList) do
    if (F.UsesList[K].Section = uusInterface) and not F.UsesList[K].FromInclude and
      ((LowerCase(F.UsesList[K].UnitName) = pTo) or EndsText('.' + LowerCase(F.UsesList[K].UnitName), pTo)) then
      Idx:= K;
  if Idx < 0 then Exit;
  U:= F.UsesList[Idx];
  Still:= TList<string>.Create;
  try
    for var N in NeedsOf(F.Fid) do
      if (N.Sect = scImpl) and (N.OwnerStem = pTo) and not IsDeleted(F.Fid, N.Line) then
        AddUnique(Still, Format('`%s` line %d', [N.RefName, N.Line]));
    Lex:= LexicalUseOf(pFrom, pTo, scImpl, HitLine);
    if (Still.Count = 0) and (Lex <> '') then Still.Add(Format('`%s` line %d', [Lex, HitLine]));
    D:= Default(TUsesDecision);
    D.Fid        := F.Fid;
    D.PartnerStem:= pTo;
    D.Sect       := scIntf;
    D.Verdict    := if Still.Count > 0 then uvMove else uvRemove;
    D.Still      := string.Join(', ', Still.ToArray);
  finally
    Still.Free;
  end;
  Replaced:= False;
  for var K:= 0 to FDecisions.Count - 1 do
    if (FDecisions[K].Fid = F.Fid) and (FDecisions[K].Sect = scIntf) and (FDecisions[K].Verdict = uvKeepUnseen) and
      (FDecisions[K].PartnerStem = LowerCase(U.UnitName)) then
    begin
      FDecisions[K]:= D;
      Replaced:= True;
    end;
  if not Replaced then FDecisions.Add(D);
  DelUses(F.Fid, scIntf, LowerCase(U.UnitName));
  if D.Verdict = uvMove then AddUses(F.Fid, scImpl, EntryText(F, U));
end;

{ E-DPROJ-LEAF-LINEBREAK: the .dproj edit that lists pInclude after the DCCReference on line pAt (0-based) of
  pDproj. A self-closing anchor is copied with its Include swapped. A form or data module is listed with children
  (`<Form>`, `<DesignClass>`, up to `</DCCReference>`): the new line is a self-closing DCCReference at the anchor's
  indent and goes after the element's close, or the .dproj no longer parses (msbuild refuses it and the dcc gate
  rolls the fix back). Was --ctor-wide only (lane 146 r4); RegisterLeaves and RegisterDeclUnit both use it. }
function DprojRefAfter(const pDproj: TArray<string>; pAt: Integer; const pInclude: string): TFileEdit;
begin
  Result:= Default(TFileEdit);
  Result.Kind:= ekInsertAfter;
  var Line:= pDproj[pAt];
  var At  := pAt;
  if Trim(Line).EndsWith('/>') then
    Line:= TNameRegEx.Replace(Line, 'Include="[^"]*"', 'Include="' + pInclude + '"')
  else
  begin
    while (At < High(pDproj)) and not ContainsText(pDproj[At], '</DCCReference>') do Inc(At);
    Line:= Copy(Line, 1, Length(Line) - Length(TrimLeft(Line))) + '<DCCReference Include="' + pInclude + '"/>';
  end;
  Result.First   := At + 1;
  Result.Last    := At + 1;
  Result.NewLines:= [Line];
end;

procedure TCyclePlanner.RegisterLeaves;
var
  Dproj: TArray<string>;
begin
  if FProjectFid = 0 then Exit;
  var Prj:= GetFile(FProjectFid);
  { only a CREATED leaf is registered; an extended one is in the project already }
  var Created:= LeafStems(udCreate);
  for var Stem in Created do AddUses(FProjectFid, scProg, UsesEntryFor(Prj, Stem));
  if not (SameText(ExtractFileExt(FProjectFile), '.dproj') and TFile.Exists(FProjectFile)) then Exit;
  Dproj:= ReadSourceLines(FProjectFile);
  for var U in Prj.UsesList do
  begin
    var Stem:= LowerCase(U.UnitName);
    if (U.InPath = '') or not MatchText(Stem, Created) then Continue;
    for var I:= 0 to High(Dproj) do
      if ContainsText(Dproj[I], 'Include="' + U.InPath + '"') then
      begin
        FDprojEdits.Add(DprojRefAfter(Dproj, I, ExtractFilePath(U.InPath) + FLeafName[Stem] + '.pas'));
        Break;
      end;
  end;
end;

{ The uses entries pEntries for section pSect of the existing leaf pF. A section
  that has a clause gets them through AddUses (the T3a lexer add, which skips an
  entry already there); one without a clause gets a new clause after its keyword
  -- also through AddUses, unless the insert at pAnchor sits on that keyword
  line too: two inserts after one line have no order, so the clause is then
  returned to lead the insert's own text. }
function TCyclePlanner.MergeLeafUses(const pF: TPlanFile; pSect: TSect; pAnchor: Integer;
  const pEntries: TArray<string>): TArray<string>;
begin
  Result:= nil;
  if Length(pEntries) = 0 then Exit;
  var KeyLine:= if pSect = scIntf then pF.IntfLine else pF.ImplLine;
  if (Length(SectionEntries(pF, pSect)) = 0) and (pAnchor = KeyLine) then
    Exit(PrependBlank(FormatUses(pEntries)));
  for var S in pEntries do AddUses(pF.Fid, pSect, S);
end;

procedure TCyclePlanner.ExtendLeaves;
var
  Bodies: TList<TLineRange>;
  E     : TFileEdit;
  Lines : TList<string>;
begin
  { E18 T4b: a leaf the catalog found (udExtend) gets the moved declarations
    inserted after its last interface declaration, the bodies before the end of
    its implementation section, and the uses entries they need merged in }
  Bodies:= TList<TLineRange>.Create;
  Lines := TList<string>.Create;
  try
    for var Stem in LeafStems(udExtend) do
    begin
      var Leaf:= FLeafInfo[Stem];
      var F   := GetFile(Leaf.Fid);
      Bodies.Clear;
      var Decls:= LeafDeclLines(Stem, Bodies);
      var At:= Leaf.InsertAfterLine;
      if At = 0 then
      begin
        { no interface declaration: after the interface uses clause, else the keyword }
        At:= F.IntfLine;
        for var U in SectionEntries(F, scIntf) do
          if U.EndLine > At then At:= U.EndLine;
        while (At > F.IntfLine) and (At < Length(F.Lines)) and not ContainsStr(CodePart(LineAt(F.Lines, At)), ';') do Inc(At);
      end;
      Lines.Clear;
      Lines.AddRange(MergeLeafUses(F, scIntf, At, LeafEntries(Stem, scIntf)));
      Lines.AddRange(Decls);
      if Lines.Count = 0 then Continue;  { W6 C2: a reused pointer declaration inserts nothing }
      E:= Default(TFileEdit);
      E.Kind    := ekInsertAfter;
      E.First   := At;
      E.Last    := At;
      E.NewLines:= Lines.ToArray;
      EditList(F.Fid).Add(E);
      if Bodies.Count = 0 then Continue;
      { the bodies go before `initialization` / `finalization` / `end.` }
      At:= Length(F.Lines);
      for var L:= F.ImplLine + 1 to Length(F.Lines) do
        if MatchText(Trim(CodePart(LineAt(F.Lines, L))), ['initialization', 'finalization', 'end.']) then
        begin
          At:= L;
          Break;
        end;
      Dec(At);
      Lines.Clear;
      Lines.AddRange(MergeLeafUses(F, scImpl, At, LeafEntries(Stem, scImpl)));
      for var R in Bodies do
      begin
        Lines.Add('');
        Lines.AddRange(SliceLines(GetFile(FidOfStem(Stem)).Lines, R));
      end;
      E:= Default(TFileEdit);
      E.Kind    := ekInsertAfter;
      E.First   := At;
      E.Last    := At;
      E.NewLines:= Lines.ToArray;
      EditList(F.Fid).Add(E);
    end;
  finally
    Lines.Free;
    Bodies.Free;
  end;
end;

function TCyclePlanner.ListOf(pDict: TObjectDictionary<string, TList<string>>; pFid: Int64; pSect: TSect): TList<string>;
begin
  if not pDict.TryGetValue(SectKey(pFid, pSect), Result) then
  begin
    Result:= TList<string>.Create;
    pDict.Add(SectKey(pFid, pSect), Result);
  end;
end;

procedure TCyclePlanner.AddUses(pFid: Int64; pSect: TSect; const pEntry: string);
begin
  Touch(pFid);
  AddUnique(ListOf(FUsesAdd, pFid, pSect), pEntry);
end;

procedure TCyclePlanner.DelUses(pFid: Int64; pSect: TSect; const pStem: string);
begin
  Touch(pFid);
  AddUnique(ListOf(FUsesDel, pFid, pSect), pStem);
end;

function TCyclePlanner.EntryText(const pF: TPlanFile; const pU: TUnitUse): string;
var
  S: TStringBuilder;
begin
  { N-06: an include row's coordinates are inside the .inc, not pF.Lines --
    name the unit (with its in-path) rather than copy host text. }
  if pU.FromInclude then
    Exit(if pU.InPath <> '' then Format('%s in ''%s''', [pU.UnitName, pU.InPath]) else pU.UnitName);
  if pU.StartLine = pU.EndLine then
    Exit(Copy(LineAt(pF.Lines, pU.StartLine), pU.StartCol, pU.EndCol - pU.StartCol));
  S:= TStringBuilder.Create;
  try
    S.Append(Copy(LineAt(pF.Lines, pU.StartLine), pU.StartCol, MaxInt));
    for var I:= pU.StartLine + 1 to pU.EndLine - 1 do S.Append(' ').Append(Trim(LineAt(pF.Lines, I)));
    S.Append(' ').Append(TrimLeft(Copy(LineAt(pF.Lines, pU.EndLine), 1, pU.EndCol - 1)));
    Result:= S.ToString;
  finally
    S.Free;
  end;
end;

function TCyclePlanner.UsesEntryFor(const pF: TPlanFile; const pLeafStem: string): string;
begin
  Result:= FLeafName[pLeafStem];
  if not pF.IsProgram then Exit;
  var Keeper: string;
  if not FLeafMerged.TryGetValue(pLeafStem, Keeper) then Keeper:= pLeafStem;
  for var U in pF.UsesList do
    if (LowerCase(U.UnitName) = Keeper) and (U.InPath <> '') then
      Exit(Format('%s in ''%s''', [Result, ExtractFilePath(U.InPath) + Result + '.pas']));
end;

function TCyclePlanner.SectionEntries(const pF: TPlanFile; pSect: TSect): TArray<TUnitUse>;
var
  L: TList<TUnitUse>;
begin
  L:= TList<TUnitUse>.Create;
  try
    for var U in pF.UsesList do
      case pSect of
        scIntf: if U.Section = uusInterface then L.Add(U);
        scImpl: if U.Section = uusImplementation then L.Add(U);
      else
        if U.Section in [uusProgram, uusPackage] then L.Add(U);
      end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

procedure TCyclePlanner.DedupeAdds;
var
  Impl: TList<string>;
  Seen: TList<string>;
begin
  { a unit the interface section already sees must not be named again in the
    implementation uses -- that is E2004 "Identifier redeclared" }
  Seen:= TList<string>.Create;
  try
    for var Fid in FTouched.ToArray do
    begin
      if not FUsesAdd.TryGetValue(SectKey(Fid, scImpl), Impl) then Continue;
      Seen.Clear;
      for var U in SectionEntries(GetFile(Fid), scIntf) do
        if not ListOf(FUsesDel, Fid, scIntf).Contains(LowerCase(U.UnitName)) then Seen.Add(LowerCase(U.UnitName));
      for var S in ListOf(FUsesAdd, Fid, scIntf) do Seen.Add(StemOfEntry(S));
      for var I:= Impl.Count - 1 downto 0 do
        if Seen.Contains(StemOfEntry(Impl[I])) then Impl.Delete(I);
    end;
  finally
    Seen.Free;
  end;
end;

procedure TCyclePlanner.BuildUsesEdits;
begin
  DedupeAdds;
  for var Fid in FTouched.ToArray do
    for var Sect:= Low(TSect) to High(TSect) do
      if (ListOf(FUsesAdd, Fid, Sect).Count > 0) or (ListOf(FUsesDel, Fid, Sect).Count > 0) then
        BuildClauseEdit(GetFile(Fid), Sect);
end;

procedure TCyclePlanner.BuildClauseEdit(const pF: TPlanFile; pSect: TSect);
var
  Entries : TArray<TUnitUse>;
  Adds    : TList<string>;
  Dels    : TList<string>;
  E       : TFileEdit;
  UsesLine: Integer;
begin
  Entries:= SectionEntries(pF, pSect);
  Adds   := ListOf(FUsesAdd, pF.Fid, pSect);
  Dels   := ListOf(FUsesDel, pF.Fid, pSect);
  E      := Default(TFileEdit);
  { found-in-150 (CY2 HANDOVER, guarded_uses n4b): an entry the OTHER section removes from a conditional region is no
    move -- ClauseEdit refuses it there (`directive`, the guard cannot follow), so this section must not gain it
    unconditionally. A copy: the shared list still tells the other section's ClauseEdit that the entry moves. }
  var AddArr:= Adds.ToArray;
  if pSect in [scIntf, scImpl] then
  begin
    var Other:= if pSect = scIntf then scImpl else scIntf;
    var Kept: TArray<string>:= nil;
    for var A in AddArr do
      if not (ListOf(FUsesDel, pF.Fid, Other).Contains(LowerCase(StemOfEntry(A))) and
        EntryInRegion(pF, Other, StemOfEntry(A))) then Kept:= Kept + [A];
    AddArr:= Kept;
  end;
  { N-06: a section whose uses entries come (partly) from an include is never
    edited -- the .inc may be shared, and its coordinates are not this file's.
    ONE manual edit at the include line names the refusal. }
  { name the include entry the plan would remove when there is one, else the first }
  var IncIdx: Integer:= -1;
  for var I:= 0 to High(Entries) do
    if (Entries[I].FromInclude and ((IncIdx < 0) or Dels.Contains(LowerCase(Entries[I].UnitName)))) and ((IncIdx < 0) or not Dels.Contains(LowerCase(Entries[IncIdx].UnitName))) then IncIdx:= I;
  if IncIdx >= 0 then
  begin
    E.Kind   := ekManual;
    E.Refusal:= REFUSAL_USES_IN_INCLUDE;
    E.First  := Entries[IncIdx].IncludeLine;
    E.Last   := E.First;
    E.Note   := IncludeUsesRefusal('cycles --fix', Entries[IncIdx], pF.Path);
    EditList(pF.Fid).Add(E);
    Exit;
  end;
  if Length(Entries) = 0 then
  begin
    if Length(AddArr) = 0 then Exit;
    E.Kind := ekInsertAfter;
    E.First:= if pSect = scIntf then pF.IntfLine else pF.ImplLine;
    E.Last := E.First;
    if (pSect = scProg) or (E.First = 0) then
    begin
      E.Kind:= ekManual;
      E.Note:= Format('Add a `uses` clause naming %s to the %s section.', [QuoteList(AddArr), SectLabel(pSect)]);
    end
    else E.NewLines:= PrependBlank(FormatUses(AddArr));
    EditList(pF.Fid).Add(E);
    Exit;
  end;
  { E18 T3a: an existing clause gets ONE minimal edit computed over its
    TUsesLexer tokens (ClauseEdit), never a whole-clause rewrite: comments
    survive, a directive the edit would touch refuses the cycle }
  UsesLine:= Entries[0].StartLine;
  while (UsesLine > 1) and not TNameRegEx.IsMatch(CodePart(LineAt(pF.Lines, UsesLine)), '\b(uses|contains)\b', [roIgnoreCase]) do
    Dec(UsesLine);
  { lane 149 CYB: the stems the other section gains -- a removed guarded entry among them is a move }
  var Moved: TArray<string>:= nil;
  if pSect in [scIntf, scImpl] then
    for var S in ListOf(FUsesAdd, pF.Fid, if pSect = scIntf then scImpl else scIntf) do Moved:= Moved + [StemOfEntry(S)];
  { 150 CY1 (EX2 150 row, cycles half): case 9 reads the file's pp_regions rows when the index has them; the brace scan
    alone is the fallback (a schema-23 DB, a file indexed before the table, or DRAGLINT_CYCLES_PP=scan -- the identity
    guard run_cyclefix_pp_regions_identity compares both). With DRAGLINT_CYCLES_PP set, stderr names the path taken. }
  var PpMode:= GetEnvironmentVariable('DRAGLINT_CYCLES_PP');
  var Regions: TArray<TPpRegionRow>:= nil;
  if not SameText(PpMode, 'scan') and FStore.HasFileFacts then Regions:= FStore.GetPpRegions(pF.Fid);
  if PpMode <> '' then
    Writeln(ErrOutput, Format('cycles: case 9 %s uses: conditional regions from %s', [ExtractFileName(pF.Path),
      (if Length(Regions) > 0 then 'pp_regions (table)' else 'the brace scan')]));
  E:= ClauseEdit(pF.Lines, UsesLine, SectLabel(pSect), AddArr, Dels.ToArray, Moved, Regions);
  if E.First > 0 then EditList(pF.Fid).Add(E);
end;

{ found-in-150 (CY2 HANDOVER): whether the entry pStem of pF's pSect uses clause sits in a conditional region (the
  clause's TUsesLexer scan puts it at Depth > 0) -- the predicate ClauseEdit refuses a moved entry by. }
function TCyclePlanner.EntryInRegion(const pF: TPlanFile; pSect: TSect; const pStem: string): Boolean;
var
  Lex: TUsesLexer;
begin
  Result:= False;
  var Entries:= SectionEntries(pF, pSect);
  if Length(Entries) = 0 then Exit;
  var UsesLine:= Entries[0].StartLine;
  while (UsesLine > 1) and not TNameRegEx.IsMatch(CodePart(LineAt(pF.Lines, UsesLine)), '\b(uses|contains)\b', [roIgnoreCase]) do
    Dec(UsesLine);
  Lex:= TUsesLexer.Create(string.Join(CClauseBreak, Copy(pF.Lines, UsesLine - 1, MaxInt)));
  try
    for var E in ScanClause(Lex).Entries do
      if SameText(E.Name, pStem) and (E.Depth > 0) then Exit(True);
  finally
    Lex.Free;
  end;
end;

function TCyclePlanner.EditList(pFid: Int64): TList<TFileEdit>;
begin
  Touch(pFid);
  if not FExtraEdits.TryGetValue(pFid, Result) then
  begin
    Result:= TList<TFileEdit>.Create;
    FExtraEdits.Add(pFid, Result);
  end;
end;

function TCyclePlanner.EditsOf(pFid: Int64): TArray<TFileEdit>;
var
  L   : TList<TFileEdit>;
  Dels: TList<Integer>;
  E   : TFileEdit;
  F   : TPlanFile;
  I   : Integer;
  J   : Integer;
begin
  F   := GetFile(pFid);
  L   := TList<TFileEdit>.Create;
  Dels:= TList<Integer>.Create;
  try
    for var K:= 1 to Length(F.Lines) do
      if IsDeleted(pFid, K) then Dels.Add(K);
    var Sorted:= SortedInts(Dels);
    I:= 0;
    while I <= High(Sorted) do
    begin
      J:= I;
      while (J < High(Sorted)) and (Sorted[J + 1] = Sorted[J] + 1) do Inc(J);
      E:= Default(TFileEdit);
      E.Kind := ekDelete;
      E.First:= Sorted[I];
      E.Last := Sorted[J];
      L.Add(E);
      I:= J + 1;
    end;
    for var K:= 1 to Length(F.Lines) do
    begin
      var NewText: string;
      if FReplaced.TryGetValue(LineKey(pFid, K), NewText) then
      begin
        E:= Default(TFileEdit);
        E.Kind    := ekReplace;
        E.First   := K;
        E.Last    := K;
        E.NewLines:= [NewText];
        L.Add(E);
      end;
    end;
    var Extra: TList<TFileEdit>;
    if FExtraEdits.TryGetValue(pFid, Extra) then L.AddRange(Extra);
    { bottom-up; an insert AFTER line N runs before an edit starting AT line N }
    L.Sort(TComparer<TFileEdit>.Construct(
      function(const pLeft, pRight: TFileEdit): Integer
      begin
        Result:= (pRight.First * 2 + Ord(pRight.Kind = ekInsertAfter)) - (pLeft.First * 2 + Ord(pLeft.Kind = ekInsertAfter));
      end));
    Result:= L.ToArray;
  finally
    Dels.Free;
    L.Free;
  end;
end;

function TCyclePlanner.EditOrder: TArray<Int64>;
var
  L: TList<Int64>;
begin
  L:= TList<Int64>.Create;
  try
    for var S in FComp do
      if FTouched.Contains(FidOfStem(S)) then L.Add(FidOfStem(S));
    for var Fid in FTouched do
      if (not L.Contains(Fid)) and (Fid <> FProjectFid) then L.Add(Fid);
    if FTouched.Contains(FProjectFid) then L.Add(FProjectFid);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  prediction: replay the uses changes on the graph
  --------------------------------------------------------------------------- }

function TCyclePlanner.PredictedEdges: TObjectDictionary<string, TList<string>>;
var
  L: TList<string>;
begin
  { edge list per member: 'b' for an implementation edge, 'b!' for an interface one }
  Result:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  for var A in FComp do
  begin
    L:= TList<string>.Create;
    Result.Add(A, L);
    var F:= GetFile(FidOfStem(A));
    for var U in F.UsesList do
    begin
      var B:= LowerCase(U.UnitName);
      if (B = A) or not FMembers.ContainsKey(B) then Continue;
      var Sect:= if U.Section = uusInterface then scIntf else scImpl;
      if ListOf(FUsesDel, F.Fid, Sect).Contains(B) then Continue;
      AddUnique(L, B + (if Sect = scIntf then CIntfMark else ''));
    end;
    for var S in ListOf(FUsesAdd, F.Fid, scImpl) do
      if FMembers.ContainsKey(StemOfEntry(S)) then AddUnique(L, StemOfEntry(S));
  end;
end;

function TCyclePlanner.Targets(pEdges: TObjectDictionary<string, TList<string>>; const pFrom: string): TArray<string>;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    for var S in pEdges[pFrom] do AddUnique(L, S.Replace(CIntfMark, ''));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

procedure TCyclePlanner.Predict;
var
  Edges: TObjectDictionary<string, TList<string>>;
  Reach: TDictionary<string, Boolean>;
  Done : TDictionary<string, Boolean>;
  Queue: TList<string>;
  M    : TList<string>;
  G    : TPredGroup;
begin
  Edges:= PredictedEdges;
  Reach:= TDictionary<string, Boolean>.Create;
  Done := TDictionary<string, Boolean>.Create;
  Queue:= TList<string>.Create;
  M    := TList<string>.Create;
  try
    { breadth-first reachability from every member -- the groups are small }
    for var A in FComp do
    begin
      Queue.Clear;
      Queue.Add(A);
      while Queue.Count > 0 do
      begin
        var X:= Queue[0];
        Queue.Delete(0);
        for var Y in Targets(Edges, X) do
          if not Reach.ContainsKey(A + '>' + Y) then
          begin
            Reach.Add(A + '>' + Y, True);
            Queue.Add(Y);
          end;
      end;
    end;
    for var A in FComp do
    begin
      if Done.ContainsKey(A) then Continue;
      M.Clear;
      M.Add(A);
      for var B in FComp do
        if (B <> A) and Reach.ContainsKey(A + '>' + B) and Reach.ContainsKey(B + '>' + A) then M.Add(B);
      for var S in M do Done.AddOrSetValue(S, True);
      if M.Count < 2 then Continue;
      G.Members:= M.ToArray;
      G.HasIntf:= False;
      for var X in G.Members do
        for var Y in G.Members do
          if (X <> Y) and Edges[X].Contains(Y + CIntfMark) then G.HasIntf:= True;  // dl:ok dictionary-get-without-check@76ed -- REVIEWED 2026-11-19 SLZ-MARK: the map is keyed by the same ids or keys filled in an earlier pass; the lookup cannot miss
      FPredicted.Add(G);
    end;
  finally
    M.Free;
    Queue.Free;
    Done.Free;
    Reach.Free;
    Edges.Free;
  end;
end;

function TCyclePlanner.GroupHasIntf(const pComp: TArray<string>): Boolean;
begin
  for var A in pComp do
    for var B in pComp do
      if (A <> B) and FGraph.IntfEdges.ContainsKey(A + '->' + B) then Exit(True);
  Result:= False;
end;

function TCyclePlanner.ExpectedOutput(pSelf: Integer): TArray<string>;
var
  L: TList<string>;
  N: Integer;
begin
  L:= TList<string>.Create;
  try
    N:= FSccs.Count - 1 + FPredicted.Count;
    if N = 0 then L.Add(CCycleNone)
    else
    begin
      L.Add(Format(CCycleCountFmt, [N]));
      // Prediction order = SCC discovery order (the order DoCycles prints): a
      // group never moves. Untouched SCCs keep their FSccs index; the groups the
      // edited SCC splits into take that SCC's place.
      for var I:= 0 to FSccs.Count - 1 do
        if I <> pSelf then
          L.Add(Format(CCycleGroupFmt, [Length(FSccs[I]), string.Join(' <-> ', FSccs[I]),
            (if GroupHasIntf(FSccs[I]) then CCycleTagInterface else CCycleTagImplOnly)]))
        else
          for var G in FPredicted do
            L.Add(Format(CCycleGroupFmt, [Length(G.Members), string.Join(' <-> ', G.Members),
              (if G.HasIntf then CCycleTagInterface else CCycleTagImplOnly)]));
      L.Add(CCycleEdgesHint);
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TCyclePlanner.RemainingNeeds(const pFrom, pTo: string; pAll: Boolean): TArray<TNeed>;
var
  L   : TList<TNeed>;
  Seen: TDictionary<Int64, Boolean>;
  Fid : Int64;
begin
  L   := TList<TNeed>.Create;
  Seen:= TDictionary<Int64, Boolean>.Create;
  try
    Fid:= FidOfStem(pFrom);
    for var N in NeedsToStem(Fid, pTo) do
    begin
      if (N.OwnerStem <> pTo) or Seen.ContainsKey(N.Owner.Id) then Continue;
      if (not pAll) and (IsMovedFor(N.Owner, Fid) or IsDeleted(Fid, N.Line)) then Continue;
      Seen.Add(N.Owner.Id, True);
      L.Add(N);
    end;
    Result:= L.ToArray;
  finally
    Seen.Free;
    L.Free;
  end;
end;

function TCyclePlanner.EvaluateEdge(const pFrom, pTo: string; const pNeeds: TArray<TNeed>; pViaBase: Boolean): TEdgeEval;
var
  Snap : Integer;
  Why  : string;
  Stems: TArray<string>;
begin
  Result:= Default(TEdgeEval);
  Result.FromStem:= pFrom;
  Result.ToStem  := pTo;
  Result.Needs   := pNeeds;
  Result.Surface := BuildEdgeSurface(Self, FidOfStem(pFrom), pTo);
  Result.ViaBase := pViaBase;
  Result.Movable := Length(pNeeds) > 0;
  if not Result.Movable then Result.Why:= 'the index resolved no symbol for this edge';
  Snap:= FOrder.Count;
  for var N in pNeeds do
    if not TryAdd(N.Owner, BaseCut(N.Owner, pFrom, pViaBase), Why) then
    begin
      Result.Movable:= False;
      Result.Why    := Format('`%s` (%s): %s', [N.Owner.Name, N.Owner.Kind.ToText, Why]);
      if (N.Owner.Kind in [skProcedure, skFunction]) and SigTypesOutsideScc(
        SignatureTypes(Self, N.Owner.FileId, N.Owner.StartLine, N.Owner.Signature), Stems) then
      begin
        for var I:= 0 to High(Stems) do Stems[I]:= UnitNameOfStem(Stems[I]);
        Result.Why:= Format('`%s` (%s) -- a routine; could be called through a pointer declared in %s (not automated)',
          [N.Owner.Name, N.Owner.Kind.ToText, QuoteList(Stems)]);
      end;
      Break;
    end;
  Result.Cost:= FOrder.Count - Snap;
  Rollback(Snap);
end;

{ B4-f: the cut a class need of an implementation edge is judged against -- the consumer's file, so
  BuildBase runs (F5 / B4 site rules over that unit); nil for any other need, or without pViaBase. }
function TCyclePlanner.BaseCut(const pSym: TSymbol; const pFrom: string; pViaBase: Boolean): TArray<Int64>;
begin
  Result:= nil;
  if pViaBase and (pSym.Kind = skClass) then Result:= [FidOfStem(pFrom)];
end;

{ B4-f: every implementation edge no recipe cut, whose needs include a class, is evaluated again with the
  class handed over through a base class (BuildBase, cut = the consumer). Movable -> crMoveGlobals,
  ViaBase (ranked after R2 by EvalRank); else the edge keeps its earlier reason, and the base-class
  refusal is appended when it names a site. }
procedure TCyclePlanner.PlanBaseHandOver(pEvals: TList<TEdgeEval>);
begin
  for var I:= 0 to pEvals.Count - 1 do
  begin
    var Ev:= pEvals[I];
    if Ev.Recipe <> crNone then Continue;
    var HasClass:= False;
    for var N in Ev.Needs do
      if N.Owner.Kind = skClass then HasClass:= True;
    if not HasClass then Continue;
    var Base:= EvaluateEdge(Ev.FromStem, Ev.ToStem, Ev.Needs, True);
    if Base.Movable then
    begin
      Base.Recipe:= crMoveGlobals;
      pEvals[I]  := Base;
    end
    else if ContainsStr(Base.Why, 'base-class') or ContainsStr(Base.Why, CRefCtorSurface) then
    begin
      Ev.Why:= Ev.Why + '; through a base class: ' + Base.Why;
      pEvals[I]:= Ev;
    end;
  end;
end;
{ ---------------------------------------------------------------------------
  rendering
  --------------------------------------------------------------------------- }

procedure TCyclePlanner.Emit(const pText: string);
begin
  FOut.Add(pText);
end;

procedure TCyclePlanner.EmitFmt(const pFmt: string; const pArgs: array of const);
begin
  FOut.Add(Format(pFmt, pArgs));
end;

procedure TCyclePlanner.EmitBlock(const pFence: string; const pLines: TArray<string>);
begin
  Emit(pFence);
  for var S in pLines do Emit(S);
  Emit(CCodeFence);
end;

function TCyclePlanner.MemberNames: string;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    for var S in FComp do L.Add(UnitNameOfStem(S));
    L.Sort;
    Result:= QuoteList(L.ToArray);
  finally
    L.Free;
  end;
end;

function TCyclePlanner.ReindexCommand: string;
begin
  Result:= if FProjectFile <> '' then Format('drag-lint index --project "%s" --db "%s"', [FProjectFile, FDbPath]) else Format('drag-lint index "%s" --db "%s"', [ExcludeTrailingPathDelimiter(ExtractFilePath(PathOf(FidOfStem(FComp[0])))), FDbPath]);
end;

function TCyclePlanner.CyclesCommand(pPlan: Boolean): string;
begin
  Result:= Format('drag-lint cycles --db "%s"', [FDbPath]) + (if pPlan then ' --plan' else '');
end;

procedure TCyclePlanner.RenderHeader;
begin
  Emit('# Cycle refactoring playbook');
  Emit('');
  Emit('Generated by `drag-lint cycles --plan`. Each cycle below is a mechanical');
  Emit('procedure: which declarations move, into which new unit, which uses clauses');
  Emit('change, and the exact text of every edit. Line numbers are those of the files');
  Emit('AS THEY ARE NOW, before any edit. The index can miss a reference (e.g. a `set`');
  Emit('type), so each procedure ends with a compile, a re-check, and what to do about');
  Emit('each error the compile can report. Fix ONE cycle, then re-run');
  Emit('`drag-lint cycles --plan`: after the first edit, the line numbers given for the');
  Emit('other cycles are stale.');
  Emit('');
end;

procedure TCyclePlanner.RenderFiles;
begin
  Emit('Files:');
  for var A in FComp do
  begin
    var P: string:= '';
    FGraph.UnitFile.TryGetValue(A, P);
    EmitFmt('- `%s` -> `%s`', [A, P]);
  end;
  for var A in FComp do
    for var B in FComp do
      if (A <> B) and FGraph.Adj[A].Contains(B) and (LayerOfPath(PathOf(FidOfStem(A))) = 'COMMON') and
        MatchText(LayerOfPath(PathOf(FidOfStem(B))), ['CLIENT', 'SERVER']) then
        EmitFmt('- Note: `%s` (COMMON) uses `%s` (%s) -- a layering inversion. The steps below cut the ' +
          'cycle; that edge should also go, by declaring in COMMON an interface that `%s` implements.',
          [A, B, LayerOfPath(PathOf(FidOfStem(B))), B]);
  Emit('');
end;

{ 152c CYC3 item 2: where a need's reference sits -- `File.pas:line`, or the include line and its $I site }
function TCyclePlanner.NeedSite(const pF: TPlanFile; const pN: TNeed): string;
begin
  Result:= if pN.IncFid > 0 then
    Format('%s:%d` through `{$I}` at `%s:%d', [ExtractFileName(PathOf(pN.IncFid)), pN.IncLine,
      ExtractFileName(pF.Path), pN.Line])
  else Format('%s:%d', [ExtractFileName(pF.Path), pN.Line]);
end;

{ 152c CYC3 item 2: where a need's symbol is declared -- `File.pas:line`, or "`B` through `Inc:line`" with the
  $I site in B for a declaration in an include of B }
function TCyclePlanner.DeclSite(const pN: TNeed): string;
begin
  Result:= Format('`%s:%d`', [ExtractFileName(PathOf(pN.Owner.FileId)), pN.Owner.StartLine]);
  if not FIncIds.ContainsKey(pN.Owner.FileId) then Exit;
  for var Site in IncludeHostsOf(pN.Owner.FileId) do
    if StemOfFid(Site.HostFid) = pN.OwnerStem then
      Exit(Format('`%s` through `%s:%d` (`{$I}` at `%s:%d`)', [UnitNameOfStem(pN.OwnerStem),
        ExtractFileName(PathOf(pN.Owner.FileId)), pN.Owner.StartLine, ExtractFileName(PathOf(Site.HostFid)),
        Site.HostLine]));
end;

procedure TCyclePlanner.RenderIntfWhy;
var
  Seen: TDictionary<Int64, Boolean>;
begin
  Emit('### Why it cycles');
  Seen:= TDictionary<Int64, Boolean>.Create;
  try
    for var A in FComp do
      for var B in FComp do
      begin
        if (A = B) or not FGraph.IntfEdges.ContainsKey(A + '->' + B) then Continue;
        var F:= GetFile(FidOfStem(A));
        Seen.Clear;
        for var N in NeedsOf(F.Fid) do
        begin
          if (N.Sect <> scIntf) or (N.OwnerStem <> B) or Seen.ContainsKey(N.Owner.Id) then Continue;
          Seen.Add(N.Owner.Id, True);
          EmitFmt('- `%s` interface uses `%s` (%s) at `%s`; declared in %s.',
            [A, N.Owner.Name, N.Owner.Kind.ToText, NeedSite(F, N), DeclSite(N)]);
        end;
        if Seen.Count = 0 then
        begin
          { INTROFIX: the uses decision (step 2, and cycles --fix) already knows when nothing from B is used here }
          var Unused:= False;
          for var D in FDecisions do
            if (D.Fid = F.Fid) and (D.PartnerStem = B) and (D.Sect = scIntf) and (D.Verdict = uvRemove) then Unused:= True;
          if Unused then
            EmitFmt('- `%s` interface uses `%s`, but nothing from it is used there: the uses entry is unused ' +
              '(step 2 removes it).', [A, B])
          else
            EmitFmt('- `%s` interface uses `%s` but the index could not resolve the symbol (likely a ' +
              '`set` type). **Open `%s` and find what its interface uses from `%s` by hand.**',
              [A, B, ExtractFileName(F.Path), B]);
        end;
      end;
  finally
    Seen.Free;
  end;
  Emit('');
end;

procedure TCyclePlanner.RenderImplWhy;
var
  Seen: TDictionary<string, Boolean>;
begin
  Emit('### Why it cycles (implementation-section edges)');
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for var A in FComp do
      for var B in FComp do
      begin
        if (A = B) or not FGraph.Adj[A].Contains(B) then Continue;
        var F:= GetFile(FidOfStem(A));
        EmitFmt('- `%s` uses `%s` in its **implementation** section (`%s`) via:', [A, B, ExtractFileName(F.Path)]);
        Seen.Clear;
        for var N in NeedsOf(F.Fid) do
        begin
          if (N.Sect <> scImpl) or (N.OwnerStem <> B) or Seen.ContainsKey(LowerCase(N.RefName)) then Continue;
          Seen.Add(LowerCase(N.RefName), True);
          if N.IncFid > 0 then
            EmitFmt('    - `%s`: `%s`  [%s]  -> declared in `%s`', [NeedSite(F, N), N.RefName, N.RefKind.ToText, B])
          else
            EmitFmt('    - line %d: `%s`  [%s]  -> declared in `%s`', [N.Line, N.RefName, N.RefKind.ToText, B]);
        end;
        if Seen.Count = 0 then
          EmitFmt('    - (no specific symbol resolved -- index gap, e.g. a `set` type; open `%s` and ' +
            'scan its implementation uses of `%s` by hand)', [ExtractFileName(F.Path), B]);
      end;
  finally
    Seen.Free;
  end;
  Emit('');
end;

function TCyclePlanner.KindLabel(const pItem: TMoveItem): string;
begin
  case pItem.Sym.Kind of
    skEnum     : Result:= 'enum';
    skTypeAlias: Result:= 'type';
    skInterface: Result:= 'interface type';
    skConstDecl: Result:= 'constant';
    skVarDecl  : Result:= 'global variable';
    skRecord   : Result:= if Length(pItem.Bodies) > 0 then 'record with methods' else 'record';
    skClass    : Result:= if Length(pItem.Bodies) > 0 then 'class with methods' else 'class';
  else
    Result:= pItem.Sym.Kind.ToText;
  end;
end;

procedure TCyclePlanner.RenderConsumers(const pItem: TMoveItem);
var
  L: TList<TConsumer>;
begin
  if not FConsumers.TryGetValue(pItem.Sym.Id, L) then
  begin
    { a companion pulled in only by another moved declaration has no consumer of its own }
    var By: string;
    if FPulledBy.TryGetValue(pItem.Sym.Id, By) then EmitFmt('   - Used by: only the moved %s', [By]);
    Exit;
  end;
  EmitFmt('   - Used by (each needs `%s` in the uses clause of that section; the edit step does it):',
    [FLeafName[pItem.Stem]]);
  for var C in L do
    EmitFmt('     - `%s` %s (first use: line %d)', [ExtractFileName(PathOf(C.Fid)), SectLabel(C.Sect), C.Line]);
end;

procedure TCyclePlanner.RenderBaseRecipe(const pItem: TMoveItem);
var
  Names: TList<string>;
  Lines: TList<Integer>;
begin
  EmitFmt('   - Recipe: **extract a base class** and keep `%s` where it is. Why: its method bodies use %s, ' +
    'which live in units of this cycle; moving the class would mean moving those bodies (lines %s) ' +
    'AND everything they use.', [pItem.Sym.Name, QuoteList(pItem.Drags), RangeText(pItem.Bodies)]);
  Names:= TList<string>.Create;
  Lines:= TList<Integer>.Create;
  try
    for var M in pItem.BaseMembers do Names.Add(M.Sym.Name);
    EmitFmt('   - New class `%s` in `%s`%s carries exactly what the units below use: %s.',
      [pItem.BaseName, FLeafName[pItem.Stem],
       (if pItem.BaseAncestor <> '' then Format(' (inheriting `%s`, which is declared outside this cycle)', [pItem.BaseAncestor]) else ''),
       (if Names.Count > 0 then QuoteList(Names.ToArray) else 'nothing (an empty base)')]);
    EmitFmt('   - `%s` stays in `%s` and becomes `%s`; the members above are deleted from it.',
      [pItem.Sym.Name, ExtractFileName(PathOf(pItem.Sym.FileId)), Trim(CodePart(pItem.HeaderNew))]);
    if pItem.CtorName <> '' then
      EmitFmt('   - **Constructor inversion:** `%s.%s` is called through the pointer `%2:s%0:s%3:s` of the leaf; `%2:s%0:s` in `%4:s` ' +
        'runs the same constructor with the same arguments and its initialization assigns the pointer.',
        [pItem.Sym.Name, pItem.CtorName, CCtorFuncPrefix, CCtorPtrSuffix, ExtractFileName(PathOf(pItem.Sym.FileId))]);
    if pItem.CtorProof <> '' then EmitFmt('   - %s', [pItem.CtorProof]);
    if pItem.CtorFinProof <> '' then EmitFmt('   - %s', [pItem.CtorFinProof]);
    for var Fid in pItem.CutFids do
    begin
      Lines.Clear;
      for var S in pItem.Switches do
        if S.Fid = Fid then Lines.Add(S.Line);
      var Nums:= TList<string>.Create;
      try
        for var N in SortedInts(Lines) do Nums.Add(IntToStr(N));
        EmitFmt('   - Units that switch to `%s` (the name is replaced on these lines): `%s` lines %s.',
          [pItem.BaseName, ExtractFileName(PathOf(Fid)), string.Join(', ', Nums.ToArray)]);
      finally
        Nums.Free;
      end;
    end;
  finally
    Lines.Free;
    Names.Free;
  end;
end;

procedure TCyclePlanner.RenderOneMove(pNo: Integer; const pItem: TMoveItem);
var
  FileName: string;
begin
  FileName:= ExtractFileName(PathOf(pItem.Sym.FileId));
  EmitFmt('%d. `%s` -- **%s**, declared at `%s` lines %d-%d%s.', [pNo, pItem.Sym.Name, KindLabel(pItem),
    FileName, pItem.Decl.First, pItem.Decl.Last,
    (if Length(pItem.Bodies) > 0 then Format('; method bodies at `%s` lines %s', [FileName, RangeText(pItem.Bodies)]) else '')]);
  case pItem.Kind of
    mvDecl:
      EmitFmt('   - Recipe: %s %s has no code of its own -- move the declaration, unchanged, into `%s`.',
        [(if CharInSet(KindLabel(pItem)[1], ['a', 'e', 'i', 'o', 'u']) then 'an' else 'a'), KindLabel(pItem), FLeafName[pItem.Stem]]);
    mvWithBodies:
      EmitFmt('   - Recipe: **move the whole %s**: its declaration AND its method bodies (lines %s) go ' +
        'into `%s` (the bodies into its implementation section). Why: the bodies use nothing else from ' +
        'this cycle, so they can travel with it.', [KindLabel(pItem), RangeText(pItem.Bodies), FLeafName[pItem.Stem]]);
    mvBase:
      RenderBaseRecipe(pItem);
  end;
  RenderConsumers(pItem);
end;

procedure TCyclePlanner.RenderManual;
begin
  if FManual.Count = 0 then Exit;
  Emit('');
  Emit('**MANUAL -- not mechanical.** These symbols cannot be moved by the recipes above; their ' +
    'edge stays until you cut it by hand:');
  for var M in FManual do
    EmitFmt('- `%s` (%s, `%s` line %d): %s.', [M.Sym.Name, M.Sym.Kind.ToText,
      ExtractFileName(PathOf(M.Sym.FileId)), M.Sym.StartLine, M.Reason]);
end;

procedure TCyclePlanner.RenderMoves(pStep: Integer);
var
  No: Integer;
begin
  EmitFmt('### Step %d: what moves where', [pStep]);
  No:= 0;
  for var Id in FOrder do
  begin
    Inc(No);
    RenderOneMove(No, FItems[Id]);
  end;
  if FOrder.Count = 0 then Emit('Nothing can be moved mechanically.');
  RenderManual;
  Emit('');
end;

procedure TCyclePlanner.RenderDecisions(pStep: Integer);
begin
  EmitFmt('### Step %d: uses clauses -- keep, move or remove the old unit', [pStep]);
  Emit('For each unit of the cycle that uses a unit whose declarations move. A unit can be removed ' +
    'from a section only when nothing else from it is used there.');
  for var D in FDecisions do
  begin
    var Who:= Format('- `%s` / `%s`: ', [ExtractFileName(PathOf(D.Fid)), UnitNameOfStem(D.PartnerStem)]);
    case D.Verdict of
      uvKeep:
        EmitFmt('%s**keep** it in the %s uses; that section still uses %s.', [Who, SectLabel(D.Sect), D.Still]);
      uvKeepUnseen:
        EmitFmt('%s**keep** it in the %s uses (the index saw no symbol from it there -- do not touch it).',
          [Who, SectLabel(D.Sect)]);
      uvMove:
        { found-in-150 (CY2 HANDOVER): a guarded entry is never moved by the plan (BuildClauseEdit / ClauseEdit) }
        if EntryInRegion(GetFile(D.Fid), scIntf, UnitNameOfStem(D.PartnerStem)) then
          EmitFmt('%sthe interface no longer needs it; the implementation still does (%s), but it sits in a ' +
            'conditional region -> **refused**: move it by hand together with its guard.', [Who, D.Still])
        else
          EmitFmt('%sthe interface no longer needs it; the implementation still does (%s) -> **move** it ' +
            'from the interface uses to the implementation uses.', [Who, D.Still]);
      uvRemove:
        EmitFmt('%snothing from it is used there any more -> **remove** it from the %s uses.',
          [Who, SectLabel(D.Sect)]);
    end;
  end;
  if FDecisions.Count = 0 then Emit('- (no uses entry between units of this cycle changes)');
  Emit('');
end;

function TCyclePlanner.BaseClassText(const pItem: TMoveItem): TArray<string>;
var
  L     : TList<string>;
  F     : TPlanFile;
  Ind   : string;
  Header: Boolean;
begin
  F  := GetFile(pItem.Sym.FileId);
  Ind:= pItem.BaseIndent;
  L  := TList<string>.Create;
  try
    L.Add(Ind + '/// <summary>Base class of <c>' + pItem.Sym.Name + '</c>: the members that units');
    L.Add(Ind + '/// outside <c>' + F.UnitName + '</c> use, extracted by drag-lint cycles --plan');
    L.Add(Ind + '/// so those units can depend on this leaf unit instead.</summary>');
    L.Add(Ind + pItem.BaseName + ' = class' + (if pItem.BaseAncestor <> '' then '(' + pItem.BaseAncestor + ')' else ''));
    for var Vis in TArray<string>.Create('protected', 'public', 'published') do
    begin
      Header:= False;
      for var M in pItem.BaseMembers do
      begin
        { --ctor-wide: a public field the consumer stores through the slot stays public }
        var MVis: string:= if (M.Sym.Kind = skField) and not (GCtorWide and ContainsText(M.Sym.Modifiers, 'public')) then 'protected' else VisibilityOfModifiers(M.Sym.Modifiers);
        if not MatchText(MVis, ['public', 'published']) then MVis:= 'protected';
        if MVis <> Vis then Continue;
        if not Header then L.Add(Ind + Vis);
        Header:= True;
        var Body:= SliceLines(F.Lines, M.Range);
        if M.Sym.Kind in [skMethod, skFunction, skProcedure] then
        begin
          var Code:= CodePart(Body[High(Body)]);
          Body[High(Body)]:= TrimRight(Code) + CAbstractTail + Copy(Body[High(Body)], Length(Code) + 1, MaxInt);
        end;
        L.AddRange(Body);
      end;
    end;
    L.Add(Ind + 'end;');
    if pItem.CtorName <> '' then
    begin
      L.Add('');
      L.Add(Ind + '/// <summary>Creates a <c>' + pItem.Sym.Name + '</c>; assigned by <c>' + F.UnitName + '</c>''s initialization.</summary>');
      L.Add(Ind + Format('T%s%s%s = function%s: %s;', [CCtorFuncPrefix, pItem.Sym.Name, CCtorPtrSuffix, pItem.CtorSig, pItem.BaseName]));
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

const
  INCLUDE_DIRECTIVE = '\{\$I(NCLUDE)?\s+[^\s}]|\(\*\$I(NCLUDE)?\s+[^\s*]'; // not the I+ switch of I/O checking

function TCyclePlanner.ProvedUnneeded(const pUnit: string; pWords: TDictionary<string, Boolean>): Boolean;
var
  Path: string;
begin
  Result:= False;
  var From: ISymbolStore:= nil;
  if FGraph.UnitFile.TryGetValue(LowerCase(pUnit), Path) then From:= FStore
  else if FLibStore <> nil then
    for var S: TSymbol in FLibStore.FindSymbolsByNameAnyCase(pUnit) do
      if S.Kind = skUnit then
      begin
        if From <> nil then Exit; { two files of that name: which one is used is not known }
        From:= FLibStore;
        Path:= FLibStore.GetFilePath(S.FileId);
      end;
  if (From = nil) or not TFile.Exists(Path) then Exit;
  var Declared: TArray<TSymbol>:= From.FindSymbolsByFile(Path);
  if Length(Declared) = 0 then Exit;
  for var S: TSymbol in Declared do
    if S.IsHelper or pWords.ContainsKey(LowerCase(S.Name)) then Exit;
  Result:= not TNameRegEx.IsMatch(string.Join(#10, ReadSourceLines(Path)), INCLUDE_DIRECTIVE, [roIgnoreCase]);
end;

function TCyclePlanner.MovedWords(const pStem: string; pSect: TSect): TDictionary<string, Boolean>;
begin
  Result:= nil;
  var Bodies: TList<TLineRange>:= TList<TLineRange>.Create;
  try
    var Text: string:= string.Join(#10, LeafDeclLines(pStem, Bodies));
    if pSect <> scIntf then Text:= '';
    for var R: TLineRange in Bodies do
      Text:= Text + #10 + string.Join(#10, SliceLines(GetFile(FidOfStem(pStem)).Lines, R)); // dl:ok concat-in-loop@479f -- the bodies of one leaf, a handful
    if TNameRegEx.IsMatch(Text, INCLUDE_DIRECTIVE, [roIgnoreCase]) then Exit;
    Result:= TDictionary<string, Boolean>.Create;
    for var M: TMatch in TNameRegEx.Matches(Text, '[A-Za-z_]\w*') do Result.AddOrSetValue(LowerCase(M.Value), True);
  finally
    Bodies.Free;
  end;
end;

{ The uses entries a leaf of pStem needs in section pSect: the source unit's own
  entries of that section that are not members of the cycle and not proved unneeded
  (ProvedUnneeded), plus (interface) the units the moved declarations use. }
function TCyclePlanner.LeafEntries(const pStem: string; pSect: TSect): TArray<string>;
var
  Entries: TList<string>;
begin
  { R1 into an existing unit (J2): its signature types are declared there or are
    System built-ins -- it needs no new uses entry }
  if IsInversionStem(pStem) and (FInversion.LeafStem <> '') then Exit(nil);
  { R2: the units that declare the member types (PlanMemberInterface), nothing else }
  if IsInversionStem(pStem) and ((FInversion.Recipe = crMemberInterface) or IsMetaclassInversion) then  { 150-CY-7b too }
  begin
    Result:= nil;
    if pSect = scIntf then Result:= FInversion.LeafUses;
    Exit;
  end;
  { T17b D2: the source may already use its leaf (a pass after Part A) -- a unit never
    goes into its own uses clause (F2092) }
  var Own: string;
  if not FLeafName.TryGetValue(pStem, Own) then Own:= '';
  Entries:= TList<string>.Create;
  var Words: TDictionary<string, Boolean>:= MovedWords(pStem, pSect);
  try
    { lane cyc4 (D1): a merged leaf needs what each of its sources needed }
    for var Source in MergedStems(pStem) do
    begin
      var SF:= GetFile(FidOfStem(Source));
      for var U in SectionEntries(SF, pSect) do
        if not FMembers.ContainsKey(LowerCase(U.UnitName)) and not SameText(U.UnitName, Own) and
          ((Words = nil) or not ProvedUnneeded(U.UnitName, Words)) then
          AddUnique(Entries, EntryText(SF, U));
      var Deps: TList<string>;
      if (pSect = scIntf) and FLeafDeps.TryGetValue(Source, Deps) then
        for var S in Deps do
          if not SameText(S, Own) then AddUnique(Entries, S);
    end;
    Result:= Entries.ToArray;
  finally
    Words.Free;
    Entries.Free;
  end;
end;

{ 2.12: the switches that say what a type declaration MEANS: whether its enumeration elements need the type name, whether it has RTTI, the size
  of an enumeration, the alignment of a record. A declaration that moves takes them along. }
type
  TDeclSwitch = (dsScopedEnums, dsTypeInfo, dsEnumSize, dsAlign);
  TDeclSwitches = array[TDeclSwitch] of string;

const
  CDeclSwitchOff: TDeclSwitches = ('{$SCOPEDENUMS OFF}', '{$M-}', '{$Z1}', '{$A8}');
  CDeclSwitchRx: TDeclSwitches = ('^SCOPEDENUMS\s+(ON|OFF)$', '^(M[+-]|TYPEINFO\s+(ON|OFF))$', '^(Z[+\-124]|MINENUMSIZE\s+\d+)$',
    '^(A[+\-\d]+|ALIGN\s+\w+)$');

{ The switches in force before line pLine, each as the unit writes it; the default where the unit says nothing. One set inside a conditional region
  that is closed again before pLine is not counted: whether it holds is not known. }
function DeclSwitchesAt(const pLines: TArray<string>; pLine: Integer): TDeclSwitches;
var
  Outer: TStack<TDeclSwitches>;
begin
  Result:= CDeclSwitchOff;
  Outer := TStack<TDeclSwitches>.Create;
  try
    for var I:= 1 to pLine - 1 do
    begin
      if not pLines[I - 1].Contains('$') then Continue;
      for var M in TNameRegEx.Matches(pLines[I - 1], '(?:\{|\(\*)\$(.*?)(?:\}|\*\))') do
      begin
        var Text:= Trim(M.Groups[1].Value);
        if TNameRegEx.IsMatch(Text, '^IF(?!END)', [roIgnoreCase]) then Outer.Push(Result)
        else if TNameRegEx.IsMatch(Text, '^(ENDIF|IFEND)', [roIgnoreCase]) then
        begin
          if Outer.Count > 0 then Result:= Outer.Pop;
        end
        else
          for var S:= Low(TDeclSwitch) to High(TDeclSwitch) do
            if TNameRegEx.IsMatch(Text, CDeclSwitchRx[S], [roIgnoreCase]) then Result[S]:= M.Value;
      end;
    end;
  finally
    Outer.Free;
  end;
end;

{ The lines that turn the switches pNow into pWant; pNow is then pWant. }
procedure AddSwitchLines(pLines: TList<string>; var pNow: TDeclSwitches; const pWant: TDeclSwitches);
begin
  for var S:= Low(TDeclSwitch) to High(TDeclSwitch) do
    if not SameText(pNow[S], pWant[S]) then pLines.Add(pWant[S]);
  pNow:= pWant;
end;

{ The interface text of everything that moves out of pStem, each item led by a
  blank line and, when it changes, its block keyword; pBodies receives the
  method-body ranges of the items that move with their bodies. }
function TCyclePlanner.LeafDeclLines(const pStem: string; pBodies: TList<TLineRange>): TArray<string>;
var
  L      : TList<string>;
  Items  : TList<TMoveItem>;
  Keyword: string;
  P      : TPlanFile;
begin
  L    := TList<string>.Create;
  Items:= TList<TMoveItem>.Create;
  try
    Keyword:= '';
    var Merged: TArray<Int64>;
    if FMergedOrder.TryGetValue(pStem, Merged) then
    begin
      { lane cyc4 (D1): one block, in the merge's order, forward declarations first }
      for var Id in Merged do Items.Add(FItems[Id]);
      var Forwards:= MergedForwards(Merged);
      if Length(Forwards) > 0 then
      begin
        L.Add('');
        L.Add('type');
        L.AddRange(Forwards);
        Keyword:= 'type';
      end;
    end
    else
    begin
      { SOURCE order, not closure order: a variable is added before the type it
        needs, and Delphi requires the type to be declared first }
      for var Id in FOrder do
        if FItems[Id].Stem = pStem then Items.Add(FItems[Id]);
      Items.Sort(TComparer<TMoveItem>.Construct(
        function(const pLeft, pRight: TMoveItem): Integer
        begin
          Result:= pLeft.Decl.First - pRight.Decl.First;
        end));
    end;
    var Before:= 0;
    var Switches:= CDeclSwitchOff;
    for var Item in Items do
    begin
      var KW:= if Item.Kind = mvBase then 'type' else Item.Keyword;
      L.Add('');
      if not SameText(KW, Keyword) then L.Add(KW);
      Keyword:= KW;
      if Item.Kind <> mvBase then AddSwitchLines(L, Switches, DeclSwitchesAt(GetFile(Item.Sym.FileId).Lines, Item.Decl.First));
      { source order keeps a forward declaration in the block of its type; one right before its type is not needed }
      if Length(Merged) = 0 then
      begin
        for var Later in Items do
          if (Later.Decl.First > Item.Decl.First) and (ForwardLine(Later) > Before) and (ForwardLine(Later) < Item.Decl.First) then L.Add(ForwardText(Later));
        Before:= Item.Decl.First;
      end;
      if Item.Kind = mvBase then
      begin
        L.AddRange(BaseClassText(Item));
        if Item.CtorName <> '' then
        begin
          var Ptr:= CCtorFuncPrefix + Item.Sym.Name + CCtorPtrSuffix;
          L.Add('');
          L.Add('var');
          L.Add(Format('  %s: T%s;', [Ptr, Ptr]));
          Keyword:= 'var';
        end;
      end
      else if Item.SameLine then
      begin
        { W6 C6: the leaf's own keyword line opens the block; the declaration loses the keyword }
        P:= GetFile(Item.Sym.FileId);
        var Slice:= SliceLines(P.Lines, Item.Decl);
        var K    := Item.Sym.StartLine - Item.Decl.First;
        Slice[K]:= '  ' + TrimLeft(Copy(TrimLeft(Slice[K]), Length(Item.Keyword) + 1, MaxInt));
        L.AddRange(Slice);
      end
      else L.AddRange(SliceLines(GetFile(Item.Sym.FileId).Lines, Item.Decl));
      if Item.Kind = mvWithBodies then pBodies.AddRange(Item.Bodies);
    end;
    AddSwitchLines(L, Switches, CDeclSwitchOff);
    if IsInversionStem(pStem) then L.AddRange(InversionDeclLines(pStem));
    Result:= L.ToArray;
  finally
    Items.Free;
    L.Free;
  end;
end;

function TCyclePlanner.LeafUnitText(const pStem: string): TArray<string>;
var
  L      : TList<string>;
  P      : TPlanFile;
  Entries: TArray<string>;
  Bodies : TList<TLineRange>;
begin
  P     := GetFile(FidOfStem(pStem));
  L     := TList<string>.Create;
  Bodies:= TList<TLineRange>.Create;
  try
    L.Add('unit ' + FLeafName[pStem] + ';');
    L.Add('');
    if IsInversionStem(pStem) and (FInversion.Recipe = crMemberInterface) then
      L.Add(Format('// Created by `drag-lint cycles --plan`: the interface%s %s (%s) implement%s, extracted',
        [(if Length(FInversion.Surfaces) > 1 then 's' else ''), SurfaceClassList(', '), P.UnitName,
         (if Length(FInversion.Surfaces) > 1 then '' else 's')]))
    else
    begin
      var Sources:= TList<string>.Create;
      try
        for var S in MergedStems(pStem) do Sources.Add(UnitNameOfStem(S));
        L.Add('// Created by `drag-lint cycles --plan`: declarations moved here from ' + string.Join(', ', Sources.ToArray));
      finally
        Sources.Free;
      end;
    end;
    L.Add('// to break a circular unit dependency. This unit may use only units OUTSIDE');
    L.Add('// that cycle -- never ' + MemberNames.Replace('`', '') + '.');
    L.Add('');
    L.Add('interface');
    Entries:= LeafEntries(pStem, scIntf);
    if Length(Entries) > 0 then
    begin
      L.Add('');
      L.AddRange(FormatUses(Entries));
    end;
    L.AddRange(LeafDeclLines(pStem, Bodies));
    L.Add('');
    L.Add('implementation');
    if Bodies.Count > 0 then
    begin
      Entries:= LeafEntries(pStem, scImpl);
      if Length(Entries) > 0 then
      begin
        L.Add('');
        L.AddRange(FormatUses(Entries));
      end;
      for var R in Bodies do
      begin
        L.Add('');
        L.AddRange(SliceLines(P.Lines, R));
      end;
    end;
    L.Add('');
    L.Add('end.');
    Result:= L.ToArray;
  finally
    Bodies.Free;
    L.Free;
  end;
end;

procedure TCyclePlanner.RenderLeafUnits(pStep: Integer);
begin
  EmitFmt('### Step %d: create the new units', [pStep]);
  { E18 T4b: why a `<Source>.Untangle` that exists was passed over, and which
    existing leaves receive declarations instead of a new unit }
  for var D:= Low(TUntangleDecision) to High(TUntangleDecision) do
    for var Stem in LeafStems(D) do
      if FLeafInfo[Stem].Reason <> '' then EmitFmt('- Note: %s.', [FLeafInfo[Stem].Reason]);
  for var Stem in LeafStems(udExtend) do
    if IsInversionStem(Stem) and (FInversion.Recipe = crMemberInterface) then
      EmitFmt('- `%s` already exists (`%s`) and uses no unit of this cycle: it receives the interface%s `%s`. ' +
        'Do not create it again; the edit step lists the insert.', [FLeafName[Stem], FLeafPath[Stem],
        (if Length(FInversion.Surfaces) > 1 then 's' else ''), SurfaceIfaceList('`, `')])
    else if IsInversionStem(Stem) then
      EmitFmt('- `%s` already exists (`%s`) and uses no unit of this cycle: it receives the procedural ' +
        'type and variable of `%s`. Do not create it again; the edit step lists the insert.',
        [FLeafName[Stem], FLeafPath[Stem], InversionNames])
    else
    EmitFmt('- `%s` already exists (`%s`) and uses no unit of this cycle: what moves out of `%s` goes ' +
      'into it. Do not create it again; the edit step lists the insert.', [FLeafName[Stem], FLeafPath[Stem],
      UnitNameOfStem(Stem)]);
  if Length(LeafStems(udCreate)) = 0 then
  begin
    Emit('No new unit is needed.');
    Emit('');
    Exit;
  end;
  EmitFmt('Each new unit may use only RTL / library units and other new `*%s` units -- never a ' +
    'unit of this cycle (%s). Create each file with EXACTLY this text:', [CLeafSuffix, MemberNames]);
  Emit('');
  for var Stem in LeafStems(udCreate) do
  begin
    EmitFmt('#### `%s` -> `%s`', [FLeafName[Stem], FLeafPath[Stem]]);
    EmitBlock(CPascalFence, LeafUnitText(Stem));
    if FProjectFid > 0 then
      EmitFmt('Register it in the project (the edit step spells out both edits): the .dpr uses clause ' +
        'gets `%s`; the .dproj lists it as `<DCCReference Include="%s"/>`.',
        [UsesEntryFor(GetFile(FProjectFid), Stem), ExtractFileName(FLeafPath[Stem])]);
    Emit('');
  end;
end;

procedure TCyclePlanner.RenderFileEdits(const pTitle: string; const pLines: TArray<string>;
  const pEdits: TArray<TFileEdit>; const pFence: string);
var
  No: Integer;
begin
  if Length(pEdits) = 0 then Exit;
  Emit(pTitle);
  No:= 0;
  for var E in pEdits do
  begin
    Inc(No);
    var Span:= if E.First = E.Last then Format('line %d', [E.First]) else Format('lines %d-%d', [E.First, E.Last]);
    case E.Kind of
      ekDelete:
        begin
          EmitFmt('E%d. Delete %s. Current text:', [No, Span]);
          EmitBlock(pFence, SliceLines(pLines, OneRange(E.First, E.Last)));
        end;
      ekReplace:
        begin
          EmitFmt('E%d. Replace %s. Current text:', [No, Span]);
          EmitBlock(pFence, SliceLines(pLines, OneRange(E.First, E.Last)));
          Emit('New text:');
          EmitBlock(pFence, E.NewLines);
        end;
      ekInsertAfter:
        begin
          EmitFmt('E%d. After line %d (`%s`), insert:', [No, E.First, Trim(LineAt(pLines, E.First))]);
          EmitBlock(pFence, E.NewLines);
        end;
      ekManual:
        EmitFmt('E%d. %s', [No, E.Note]);
    end;
  end;
  Emit('');
end;

procedure TCyclePlanner.RenderEdits(pStep: Integer);
begin
  EmitFmt('### Step %d: edit the existing files', [pStep]);
  Emit('Apply each file''s edits in the order listed. They run from the bottom of the file to the ' +
    'top, so the line numbers of the edits still to do do not move. "Current text" is what the lines ' +
    'say before the edit -- if it does not match, stop: the file changed since it was indexed.');
  Emit('');
  for var Fid in EditOrder do
  begin
    var F:= GetFile(Fid);
    RenderFileEdits(Format('#### `%s`  (`%s`)', [ExtractFileName(F.Path), F.Path]), F.Lines, EditsOf(Fid), CPascalFence);
  end;
  if FDprojEdits.Count = 0 then Exit;
  var Arr:= FDprojEdits.ToArray;
  TArray.Sort<TFileEdit>(Arr, TComparer<TFileEdit>.Construct(
    function(const pLeft, pRight: TFileEdit): Integer
    begin
      Result:= pRight.First - pLeft.First;
    end));
  RenderFileEdits(Format('#### `%s`  (`%s`)', [ExtractFileName(FProjectFile), FProjectFile]),
    ReadSourceLines(FProjectFile), Arr, CXmlFence);
end;

procedure TCyclePlanner.RenderCompileHelp;
begin
  Emit('#### If the compile fails');
  Emit('- `E2003 Undeclared identifier: ''X''` in file F at line N: the index missed a use of X. ' +
    'If X is listed in the "what moves where" step, add that step''s new unit to F''s uses clause ' +
    'of the section holding line N (interface above `implementation`, implementation below it). ' +
    'Otherwise X still lives in a unit you moved or removed in the uses step: add that unit back ' +
    'to the same section.');
  Emit('- `E2065 Unsatisfied forward or external declaration`: a class moved without its method ' +
    'bodies. Move the bodies listed for it as well.');
  Emit('- `E2010 Incompatible types: ''TX'' and ''TXBase''` or `E2033 Types of actual and formal ' +
    'var parameters must be identical`: a routine now takes or returns the base class. Cast at that ' +
    'line: `TX(value)`.');
  Emit('- `F2047 Circular unit reference`: a new unit names a unit of this cycle in its uses. ' +
    'Remove that entry -- the new units may use only what the "create the new units" step lists.');
  Emit('- `F1026 File not found`: a new unit''s file name must equal its unit name plus `.pas`.');
  Emit('');
end;

procedure TCyclePlanner.RenderChecklist(pSelf: Integer);
var
  No: Integer;

  procedure Item(const pText: string);
  begin
    Inc(No);
    EmitFmt('%d. [ ] %s', [No, pText]);
  end;

begin
  Emit('### Checklist');
  Emit('Tick each box in order. Do not skip the compile.');
  No:= 0;
  { IDE-9 run 2 (2026-09-23): a cheap model followed the plan 4/4 but saved the
    NEW units with LF endings -- the plan never said how to save them. Say it. }
  for var Stem in LeafStems(udCreate) do
    Item(Format('Create `%s` with the exact text given for `%s`. Save it as plain ASCII with ' +
      'Windows CRLF line endings, like the existing units.', [FLeafPath[Stem], FLeafName[Stem]]));
  for var Fid in EditOrder do
    if Length(EditsOf(Fid)) > 0 then
      Item(Format('Apply every edit listed for `%s`, in the order listed.', [ExtractFileName(PathOf(Fid))]));
  if FDprojEdits.Count > 0 then
    Item(Format('Apply every edit listed for `%s`.', [ExtractFileName(FProjectFile)]));
  if FProjectFile <> '' then
    Item(Format('Compile `%s` (RAD Studio: Project > Build; or `msbuild "%s" /t:Build` from a RAD ' +
      'Studio Command Prompt). Expect 0 errors; on an error see "If the compile fails" below, fix, ' +
      'and compile again.', [ExtractFileName(FProjectFile), FProjectFile]))
  else
    Item('Compile the project. Expect 0 errors; on an error see "If the compile fails" below.');
  Item(Format('Re-index: `%s`', [ReindexCommand]));
  Item(Format('Run `%s`. It must print exactly:', [CyclesCommand(False)]));
  EmitBlock(CTextFence, ExpectedOutput(pSelf));
  Emit('   The units inside a group may be listed in a different order. Lines starting with ' +
    '`(loaded`, `drag-lint: note:` or `  resolver:` are informational -- ignore them.');
  Emit('');
  RenderCompileHelp;
end;

procedure TCyclePlanner.RenderDone(pIntf: Boolean);
var
  Still: Boolean;
begin
  Still:= False;
  for var G in FPredicted do
    if G.HasIntf then Still:= True;
  Emit('### DONE');
  if pIntf then
    Emit('This plan (Part A) removes the INTERFACE-section coupling of this cycle. It is DONE when ' +
      'both hold: (1) the project compiles with 0 errors, and (2) `drag-lint cycles` prints exactly ' +
      'the output given in the last checklist item.')
  else
    EmitFmt('This plan cuts the edge `%s -> %s`, the cheapest edge of this cycle that can be cut ' +
      'mechanically. It is DONE when both hold: (1) the project compiles with 0 errors, and (2) ' +
      '`drag-lint cycles` prints exactly the output given in the last checklist item.',
      [FCutEdge.FromStem, FCutEdge.ToStem]);
  if FPredicted.Count = 0 then
    Emit('After it, these units form no cycle at all.')
  else if Still and (FManual.Count = 0) then
    Emit('After it, some of these units would still use each other in their interfaces, with nothing left to ' +
      'move: the plan is refused (coupling-remains).')
  else if Still then
    Emit('After it, some of these units still use each other in their interfaces: the MANUAL ' +
      'items were not cut. Cut them by hand, or leave them.')
  else
    Emit('After it, these units still form a cycle, but only through IMPLEMENTATION uses. That is ' +
      'LEGAL Delphi: it compiles, and a change to one unit no longer forces the others'' ' +
      'interfaces to recompile. Removing it as well is optional (Part B).');
  if FLeafCycleWhy <> '' then EmitFmt('Refused (coupling-remains): %s.', [FLeafCycleWhy]);
  Emit('');
end;

procedure TCyclePlanner.RenderRemedy;
begin
  Emit('The standard remedy: move the shared GLOBAL variables (and the plain types they need) into a ' +
    'leaf unit that both sides use; a routine can move only together with everything its body uses, ' +
    'or be handed over as a parameter / event instead of being called by name.');
end;

{ E18 T13: Part B's weighing of every remaining edge, shared by the Part B text and the Fix it
  block, so the edge the block names is the edge Part B prints. }
procedure TCyclePlanner.CollectPartB(const pEvals: TList<TEdgeEval>; const pTexts: TList<string>);
var
  Names: TList<string>;
begin
  Names:= TList<string>.Create;
  try
    var W:= TStopwatch.StartNew;
    var TNeeds:= TStopwatch.Create;
    var TEval:= TStopwatch.Create;
    var Pairs:= 0;
    for var G in FPredicted do
      for var A in G.Members do
        for var B in G.Members do
        begin
          if A = B then Continue;
          Inc(Pairs);
          TNeeds.Start;
          var Needs:= RemainingNeeds(A, B, False);
          TNeeds.Stop;
          if Length(Needs) = 0 then Continue;
          TEval.Start;
          var Ev:= EvaluateEdge(A, B, Needs);
          Ev.Surface.Predicted:= True;
          TEval.Stop;
          if Ev.Movable then Ev.Recipe:= crMoveGlobals;
          Names.Clear;
          for var N in Needs do Names.Add(Format('%s (%s)', [N.Owner.Name, N.Owner.Kind.ToText]));
          pEvals.Add(Ev);
          pTexts.Add(QuoteList(Names.ToArray));
        end;
    { HP2B: where Part B's time goes (DRAGLINT_CYCLE_TIMING=1, stderr only) }
    PlanStage(Format('PartB edges (%d pairs, %d edges; RemainingNeeds %d ms, EvaluateEdge %d ms)',
      [Pairs, pEvals.Count, TNeeds.ElapsedMilliseconds, TEval.ElapsedMilliseconds]), W);
    { E18 T7 R3: the same recipes and order the re-run after Part A uses }
    FInPartB:= True;
    try
      PlanInversion(pEvals);
    finally
      FInPartB:= False;
    end;
    PlanStage('PartB PlanInversion', W);
    PlanMemberHandOver(pEvals);
    PlanStage('PartB PlanMemberHandOver', W);
    PlanMetaclassValue(pEvals);  { 150-CY-7b }
    ApplyIncludeRefusals(pEvals);  { 152c CYC3 item 2 }
  finally
    Names.Free;
  end;
  FPartBBest:= Default(TEdgeEval);
  for var Ev in pEvals do
    if BetterCut(Ev, FPartBBest) then FPartBBest:= Ev;
  FPartBDone:= True;
end;

function TCyclePlanner.PartBBest: TEdgeEval;
var
  Evals: TList<TEdgeEval>;
  Texts: TList<string>;
begin
  if not FPartBDone then
  begin
    Evals:= TList<TEdgeEval>.Create;
    Texts:= TList<string>.Create;
    try
      CollectPartB(Evals, Texts);
    finally
      Texts.Free;
      Evals.Free;
    end;
  end;
  Result:= FPartBBest;
end;

procedure TCyclePlanner.RenderPartB;
var
  Evals: TList<TEdgeEval>;
  Texts: TList<string>;
begin
  Emit('### Part B (optional): remove the implementation-only cycle too');
  if FPredicted.Count = 0 then
  begin
    Emit('Nothing to do: after Part A no cycle remains among these units.');
    Emit('');
    Exit;
  end;
  Emit('After Part A these units still use each other through these edges (predicted):');
  Evals:= TList<TEdgeEval>.Create;
  Texts:= TList<string>.Create;
  try
    CollectPartB(Evals, Texts);
    for var I:= 0 to Evals.Count - 1 do
    begin
      var Ev:= Evals[I];
      EmitFmt('- `%s -> %s`: %s -- %s', [Ev.FromStem, Ev.ToStem, Texts[I],
        (if Ev.Recipe = crMoveGlobals then 'mechanical: these can move into a new leaf unit'
         else if Ev.Recipe <> crNone then 'mechanical: recipe: ' + EvalRecipeLabel(Ev)
         else 'not mechanical: ' + Ev.Why)]);
    end;
  finally
    Texts.Free;
    Evals.Free;
  end;
  var Best:= FPartBBest;
  Emit('');
  RenderRemedy;
  if Best.FromStem <> '' then
    EmitFmt('To do it: finish Part A (every checklist item), then run `%s` again. It prints Part B as ' +
      'the same kind of numbered, mechanical steps, with line numbers for the edited files. The edge ' +
      'it will cut is `%s -> %s`. Recipe: %s.', [CyclesCommand(True), Best.FromStem, Best.ToStem,
      EvalRecipeLabel(Best)])
  else
    EmitFmt('No edge above can be cut mechanically as the units stand before Part A. Part A changes what ' +
      'these edges carry, so after it run `%s` again: it weighs move globals, routine-call inversion and ' +
      'member hand-over against the edited units. Leaving the implementation-only cycle is acceptable.',
      [CyclesCommand(True)]);
  Emit('');
end;

function FixCommandText(const pProject, pDbPath: string; pCycle: Integer; pApply, pNoHubSurface: Boolean): string;
begin
  Result:= Format('drag-lint cycles --fix%s --project %s --db "%s" --cycle %d',
    [(if pNoHubSurface then ' --no-hub-surface' else ''), (if pProject <> '' then '"' + pProject + '"' else '<your.dproj>'), pDbPath, pCycle]) +
    (if pApply then ' --apply' else '');
end;

function TCyclePlanner.FixCommand(pCycle: Integer; pApply: Boolean): string;
begin
  Result:= FixCommandText(FFixProject, FDbPath, pCycle, pApply, FFixNoHubSurface);
end;

function TCyclePlanner.FixHintOf(const pPlan: TCycleFixPlan): TCycleFixHint;
const
  CRecipeId: array[TCutRecipe] of string = ('', 'move-globals', 'routine-inversion', 'member-interface');

  function EdgeOf(const pEv: TEdgeEval; pChosen: Boolean): TFixEdge;
  begin
    Result.FromUnit:= pEv.FromStem;
    Result.ToUnit  := pEv.ToStem;
    Result.Recipe  := CRecipeId[pEv.Recipe];
    Result.Chosen  := pChosen;
    Result.Metaclass:= (pEv.Recipe = crRoutineInversion) and (pEv.Steps.ClassTypeName <> '');
    Result.InitOrder:= if pEv.Recipe = crRoutineInversion then pEv.Steps.InitOrderProof else '';
    Result.FinalOrder:= if pEv.Recipe = crRoutineInversion then pEv.Steps.FinalOrderProof else '';
  end;

begin
  Result:= Default(TCycleFixHint);
  Result.CycleIndex:= pPlan.CycleIndex;
  Result.Part      := pPlan.Part;
  Result.Available := pPlan.Verdict = cvMechanical;
  Result.DryRun    := FixCommand(pPlan.CycleIndex, False);
  Result.Apply     := FixCommand(pPlan.CycleIndex, True);
  if Length(pPlan.Refusals) > 0 then
    Result.Reason:= pPlan.Refusals[0].Kind + ': ' + pPlan.Refusals[0].Reason;
  if pPlan.HasIntf then
  begin
    var Best:= PartBBest;
    Result.HasFollowup:= Best.FromStem <> '';
    if Result.HasFollowup then Result.Followup:= EdgeOf(Best, True);
    Exit;
  end;
  { the chosen edge first, then every other edge that has a recipe, in the planner's order }
  var L:= TList<TFixEdge>.Create;
  try
    if pPlan.CutEdge.FromStem <> '' then L.Add(EdgeOf(pPlan.CutEdge, True));
    for var Ev in pPlan.Evals do
      if (Ev.Recipe <> crNone) and not ((Ev.FromStem = pPlan.CutEdge.FromStem) and (Ev.ToStem = pPlan.CutEdge.ToStem)) then
        L.Add(EdgeOf(Ev, False));
    Result.Edges:= L.ToArray;
  finally
    L.Free;
  end;
end;

procedure TCyclePlanner.RenderFixIt(const pPlan: TCycleFixPlan);
const
  CRecipeText: array[TCutRecipe] of string = ('', 'move globals', 'routine-call inversion',
    'member hand-over through an extracted interface');

  function EdgeText(const pEdge: TFixEdge): string;
  begin
    Result:= Format('%s -> %s (%s)', [pEdge.FromUnit, pEdge.ToUnit,
      (if pEdge.Metaclass then 'metaclass hand-over'
       else if pEdge.Recipe = 'routine-inversion' then CRecipeText[crRoutineInversion]
       else if pEdge.Recipe = 'member-interface' then CRecipeText[crMemberInterface]
       else CRecipeText[crMoveGlobals])]);
  end;

begin
  var H:= FixHintOf(pPlan);
  if not H.Available then
  begin
    { the kind only: the full reason is already printed in the refusing step above, and is in the JSON }
    EmitFmt('Fix it: not available -- %s', [(if Length(pPlan.Refusals) > 0 then pPlan.Refusals[0].Kind else 'refused')]);
    Emit('');
    Exit;
  end;
  Emit('Fix it (mechanical, compile-gated):');
  EmitFmt('  dry run : %s', [H.DryRun]);
  EmitFmt('  apply   : %s', [H.Apply]);
  if H.Part = 'A' then
  begin
    { C9: name the Part A recipes the plan really uses -- a base-class cut moves no global }
    var Moves:= False;
    var Bases:= False;
    for var It in pPlan.Items do
      if It.Kind = mvBase then Bases:= True
      else if It.Kind in [mvDecl, mvWithBodies] then Moves:= True;
    EmitFmt('  cuts    : the INTERFACE coupling of this cycle (Part A: %s)',
      [(if Bases and Moves then 'move globals into new leaf units and extract base classes there'
        else if Bases then 'extract base classes into new leaf units'
        else 'move globals into new leaf units')]);
    if H.HasFollowup then
      EmitFmt('  then    : Part B, optional, after Part A: %s', [EdgeText(H.Followup)]);
  end
  else
    for var E in H.Edges do
      EmitFmt('  cuts    : %s%s', [EdgeText(E), (if E.Chosen then ' (chosen)' else '')]);
  Emit('  requires: the project builds with 0 errors before the fix (the dry run checks this)');
  Emit('');
end;
procedure TCyclePlanner.PlanIntfCycle;
var
  Seeds: TList<TNeed>;
  Cut  : TObjectDictionary<Int64, TList<Int64>>;
  Why  : string;
begin
  var W:= TStopwatch.StartNew;
  Seeds:= TList<TNeed>.Create;
  Cut  := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  try
    { every interface edge of the cycle is cut: its symbols are the seeds, and
      the units whose interface names a class are its base-class consumers }
    for var A in FComp do
      for var B in FComp do
      begin
        if (A = B) or not FGraph.IntfEdges.ContainsKey(A + '->' + B) then Continue;
        for var N in NeedsOf(FidOfStem(A)) do
        begin
          if (N.Sect <> scIntf) or (N.OwnerStem <> B) then Continue;
          if not Cut.ContainsKey(N.Owner.Id) then
          begin
            Cut.Add(N.Owner.Id, TList<Int64>.Create);
            Seeds.Add(N);
          end;
          if not Cut[N.Owner.Id].Contains(FidOfStem(A)) then Cut[N.Owner.Id].Add(FidOfStem(A));
        end;
      end;
    PlanStage('PlanIntfCycle seeds', W);
    for var N in Seeds do
    begin
      var Snap:= FOrder.Count;
      if TryAdd(N.Owner, Cut[N.Owner.Id].ToArray, Why) then Continue;
      Rollback(Snap);
      var M:= Classify(N.Owner, Cut[N.Owner.Id].ToArray);
      M.Reason:= Why;
      { B8: what it needs cannot move: the constructor inversion does not cover it }
      if (M.Refusal = '') and (M.CtorName <> '') then
      begin
        var Fid: Int64;
        var Line:= CtorSiteLine(M, Fid);
        if Line > 0 then RefuseCtor(M, Fid, Line, Why);
      end;
      FManual.Add(M);
    end;
    PlanStage(Format('PlanIntfCycle TryAdd/Classify (%d seeds)', [Seeds.Count]), W);
  finally
    Cut.Free;
    Seeds.Free;
  end;
  Materialize;
end;

{ E14: the Status line counts the uses between the cycle's units instead of echoing "interface":
  every use in an INTERFACE clause = an all-interface loop the compiler refuses; otherwise N of M. }
function TCyclePlanner.IntfStatusLine: string;
var
  NIntf, NAll: Integer;
begin
  NIntf:= 0;
  NAll:= 0;
  for var A in FComp do
    for var B in FComp do
    begin
      if (A = B) or not FGraph.Adj.ContainsKey(A) or not FGraph.Adj[A].Contains(B) then Continue;
      Inc(NAll);
      if FGraph.IntfEdges.ContainsKey(A + '->' + B) then Inc(NIntf);
    end;
  Result:= if (NAll > 0) and (NIntf = NAll) then Format('Status: **interface cycle** -- all %d uses between the units of this cycle are in INTERFACE ' + 'uses clauses (the compiler refuses this loop).', [NAll]) else Format('Status: **interface coupling** -- %d of %d uses between the units of this cycle are in ' + 'INTERFACE uses clauses.', [NIntf, NAll]);
end;
procedure TCyclePlanner.RenderIntfCycle(const pPlan: TCycleFixPlan);
begin
  Emit(IntfStatusLine);
  Emit('');
  RenderFiles;
  RenderIntfWhy;
  Emit('### Goal');
  Emit('Part A (steps 1-4, required) removes the INTERFACE coupling: each symbol above -- and ' +
    'whatever it needs -- moves into a new leaf unit, or its class gets a base class there, so no ' +
    'unit of the cycle needs another one in its interface any more. Part B (optional) removes the ' +
    'implementation-only cycle that may remain.');
  Emit('');
  RenderDone(True);
  var W:= TStopwatch.StartNew;  { lane 148 CY: DRAGLINT_CYCLE_TIMING sub-stages of the render }
  RenderMoves(CStepMoves);
  RenderDecisions(CStepUses);
  RenderLeafUnits(CStepCreate);
  RenderEdits(CStepEdit);
  PlanStage('RenderIntfCycle moves/decisions/leaves/edits', W);
  RenderChecklist(pPlan.CycleIndex - 1);
  PlanStage('RenderIntfCycle checklist', W);
  RenderPartB;
  PlanStage('RenderIntfCycle RenderPartB', W);
end;

{ E18 T7 R3: every edge of the cycle with the recipe that applies to it, or the
  reason none does; the cut edge is marked. }
procedure TCyclePlanner.RenderEdgeChoices(const pEvals: TArray<TEdgeEval>);
begin
  Emit('');
  Emit('Every edge of this cycle, weighed in this order: move globals, routine-call inversion, member ' +
    'hand-over; within one recipe the edge whose surface has the fewest members, then the fewest references, ' +
    'wins. One edge is cut per run:');
  for var Ev in pEvals do
    if Ev.Recipe = crNone then
      EmitFmt('- `%s -> %s`: not mechanical: %s', [Ev.FromStem, Ev.ToStem, Ev.Why])
    else
      EmitFmt('- `%s -> %s`: recipe: %s%s', [Ev.FromStem, Ev.ToStem, EvalRecipeLabel(Ev),
        (if (Ev.FromStem = FCutEdge.FromStem) and (Ev.ToStem = FCutEdge.ToStem) then ' -- **cut by this plan**'
         else ' -- also possible, not cut by this plan')]);
end;

procedure TCyclePlanner.RenderNoMechanicalCut(const pEvals: TArray<TEdgeEval>);
begin
  Emit('No edge of this cycle can be cut mechanically:');
  for var Ev in pEvals do
    EmitFmt('- `%s -> %s`: %s', [Ev.FromStem, Ev.ToStem, Ev.Why]);
  Emit('');
  RenderRemedy;
  Emit('This cycle is legal Delphi and compiles; leaving it is acceptable.');
  Emit('');
end;

function TCyclePlanner.PlanImplCycle: TArray<TEdgeEval>;
var
  Evals: TList<TEdgeEval>;
  Why  : string;
begin
  Evals:= TList<TEdgeEval>.Create;
  try
    for var A in FComp do
      for var B in FComp do
        if (A <> B) and FGraph.Adj[A].Contains(B) then
        begin
          var Ev:= EvaluateEdge(A, B, RemainingNeeds(A, B, True));
          if Ev.Movable then Ev.Recipe:= crMoveGlobals;
          Evals.Add(Ev);
        end;
    { E18 T7 R3: every edge that cannot MOVE is tried with R1 (one routine), then
      R2 (`is` / `as` + member reads); each edge keeps its recipe or its reason,
      and the best by BetterCut is the one cut of this run }
    PlanInversion(Evals);
    PlanMemberHandOver(Evals);
    PlanMetaclassValue(Evals);  { 150-CY-7b }
    PlanBaseHandOver(Evals);
    ApplyIncludeRefusals(Evals);  { 152c CYC3 item 2 }
    for var Ev in Evals do
      if BetterCut(Ev, FCutEdge) then FCutEdge:= Ev;
    if FCutEdge.Recipe in [crRoutineInversion, crMemberInterface] then FInversion:= FCutEdge.Steps;
    Result:= Evals.ToArray;
  finally
    Evals.Free;
  end;
  if FCutEdge.FromStem = '' then Exit;
  if FCutEdge.Recipe in [crRoutineInversion, crMemberInterface] then
  begin
    { B3: what moves with the routines goes into the same leaf (ProbeInversionMoves proved it can) }
    for var Id in FInversion.MoveIds do TryAdd(FStore.GetSymbolById(Id), nil, Why);
    MaterializeInversion;
    Exit;
  end;
  for var N in FCutEdge.Needs do TryAdd(N.Owner, BaseCut(N.Owner, FCutEdge.FromStem, FCutEdge.ViaBase), Why);
  Materialize;
end;

const
  CMaxPtrSuffix = 99;  { W6 C2: the highest `FooPtr<N>` suffix tried }

{ The declaration at pSym as comparable text: comments dropped, white space collapsed, a leading
  `type` / `var` keyword dropped. }
function DeclarationText(const pLines: TArray<string>; const pSym: TSymbol): string;
begin
  Result:= '';
  for var L:= pSym.StartLine to Max(pSym.StartLine, pSym.EndLine) do Result:= Result + ' ' + CodePart(LineAt(pLines, L));
  Result:= Trim(TNameRegEx.Replace(Trim(TNameRegEx.Replace(Result, '\s+', ' ')), '^(type|var)\s+', '', [roIgnoreCase]));
end;

{ W6 C2: R2 into an existing leaf that already declares I<Class>Surface. The same code text (comments
  aside; the GUID is derived from leaf + name, so a repeated plan matches) is reused: nothing is
  inserted. A different declaration: the lowest free suffix (`I<Class>Surface2` ...) names the
  interface and the steps are planned again with it. No free suffix below 100: `duplicate-identifier`.
  1.42 cyc2: per interface of the edge; a suffix another interface of the edge holds is not free. }
procedure TCyclePlanner.SettleIfaceName(const pSurface: TEdgeSurface; const pLeaf: TUntangleLeaf;
  const pUnitScopes: TArray<string>; var pSteps: TRecipeSteps; var pRefusal: TRecipeRefusal);
var
  Names: TArray<string>;
begin
  var F:= GetFile(pLeaf.Fid);
  var ClashOf:= function(const pName: string): TSymbol
    begin
      Result:= Default(TSymbol);
      for var S in F.Syms do
        if SameText(S.Name, pName) then Result:= S;
    end;
  var SameDecl:= function(const pSurf: TMemberSurface; const pClash: TSymbol): Boolean
    begin
      var Mine:= '';
      for var T in pSurf.IfaceDecl do Mine:= Mine + ' ' + CodePart(T);
      Result:= SameText(DeclarationText(F.Lines, pClash), Trim(TNameRegEx.Replace(Mine, '\s+', ' ')));
    end;
  Names:= nil;
  for var S in pSteps.Surfaces do Names:= Names + [S.IfaceName];
  var Renamed:= False;
  for var I:= 0 to High(Names) do
  begin
    var Clash:= ClashOf(Names[I]);
    if (Clash.Id = 0) or SameDecl(pSteps.Surfaces[I], Clash) then Continue;
    var Free:= '';
    for var N:= 2 to CMaxPtrSuffix do
    begin
      var Name:= Clash.Name + IntToStr(N);
      if (ClashOf(Name).Id = 0) and not MatchText(Name, Names) then
      begin
        Free:= Name;
        Break;
      end;
    end;
    if Free = '' then
    begin
      pRefusal.Kind  := 'duplicate-identifier';
      pRefusal.Reason:= Format('`%s` already declares `%s` (line %d) differently, and every suffix up to %d is taken',
        [pLeaf.UnitName, Clash.Name, Clash.StartLine, CMaxPtrSuffix]);
      Exit;
    end;
    Names[I]:= Free;
    Renamed := True;
  end;
  if Renamed then
  begin
    pSteps:= PlanMemberInterface(Self, FLibStore, pSurface, pLeaf.UnitName, pUnitScopes, pRefusal, Names);
    if pRefusal.Kind <> '' then Exit;
  end;
  var Reused:= 0;
  for var I:= 0 to High(pSteps.Surfaces) do
  begin
    var Clash:= ClashOf(pSteps.Surfaces[I].IfaceName);
    if (Clash.Id = 0) or not SameDecl(pSteps.Surfaces[I], Clash) then Continue;
    pSteps.Surfaces[I].Reused:= True;
    Inc(Reused);
  end;
  pSteps.ReuseDecl:= Reused = Length(pSteps.Surfaces);
  if (Reused > 0) and not pSteps.ReuseDecl then pSteps.IfaceDecl:= MemberSurfaceDecls(pSteps.Surfaces);
end;
{ W6 C2: R1 into an existing leaf that already declares the pointer's names. The same type and variable
  declarations (text equal) are reused: nothing is inserted, and the assignment is added only when the
  declaring unit does not make it already. Different declarations: the lowest free suffix (`FooPtr2`,
  `FooPtr3` ...) names the pointer, and the steps are planned again with it. No free suffix below 100:
  `duplicate-identifier`. }
procedure TCyclePlanner.SettleInversionNames(const pEv: TEdgeEval; const pLeaf: TUntangleLeaf; var pSteps: TRecipeSteps;
  var pRefusal: TRecipeRefusal);
var
  TypeSym, VarSym, Clash: TSymbol;
  HasType, HasVar       : Boolean;
begin
  var F:= GetFile(pLeaf.Fid);
  HasType:= False;
  HasVar := False;
  TypeSym:= Default(TSymbol);
  VarSym := Default(TSymbol);
  for var S in F.Syms do
    if SameText(S.Name, pSteps.PtrType) then
    begin
      TypeSym:= S;
      HasType:= True;
    end
    else if SameText(S.Name, pSteps.PtrVar) then
    begin
      VarSym:= S;
      HasVar:= True;
    end;
  if not (HasType or HasVar) then Exit;
  if HasType and HasVar and SameText(DeclarationText(F.Lines, TypeSym), Trim(TNameRegEx.Replace(pSteps.TypeDecl, '\s+', ' '))) and
    SameText(DeclarationText(F.Lines, VarSym), Trim(TNameRegEx.Replace(pSteps.VarDecl, '\s+', ' '))) then
  begin
    pSteps.ReuseDecl   := True;
    pSteps.AssignExists:= TNameRegEx.IsMatch(string.Join(#10, GetFile(FidOfStem(pSteps.DeclStem)).Lines),
      '(?im)^\s*' + TNameRegEx.Escape(pSteps.PtrVar) + '\s*:=\s*' + TNameRegEx.Escape(pSteps.RoutineName) + '\s*;');
    if pSteps.AssignExists then SetLength(pSteps.Edits, Length(pSteps.Edits) - 1);  { the assignment edit is the last one }
    Exit;
  end;
  Clash:= if HasType then TypeSym else VarSym;
  for var N:= 2 to CMaxPtrSuffix do
  begin
    var NewVar := pSteps.RoutineName + 'Ptr' + IntToStr(N);
    var NewType:= 'T' + NewVar;
    var Taken  := False;
    for var S in F.Syms do
      if SameText(S.Name, NewVar) or SameText(S.Name, NewType) then Taken:= True;
    if Taken then Continue;
    var Again: TRecipeRefusal;
    var Steps2:= PlanRoutineInversion(Self, pEv.Surface, Again, N);
    if Again.Kind <> '' then pRefusal:= Again
    else pSteps:= Steps2;
    Exit;
  end;
  pRefusal.Kind  := 'duplicate-identifier';
  pRefusal.Reason:= Format('`%s` already declares `%s` (line %d) and every suffix up to 99 of it', [pLeaf.UnitName,
    Clash.Name, Clash.StartLine]);
end;

{ R1 on every edge that cannot move and whose surface binds at least one routine (B3: N
  routines, mixed with movable globals): a refusal is recorded on the edge (its Why is
  what the playbook prints), an applicable edge gets Recipe crRoutineInversion, its Steps
  and Cost = its calls + the declarations that move. PlanImplCycle picks the cut (R3). }
procedure TCyclePlanner.PlanInversion(pEvals: TList<TEdgeEval>);
var
  Refusal: TRecipeRefusal;
  Moved  : TArray<string>;
  MoveIds: TArray<Int64>;
begin
  for var I:= 0 to pEvals.Count - 1 do
  begin
    var Ev:= pEvals[I];
    if (Ev.Recipe <> crNone) or (Length(Ev.Surface.RoutineIds) = 0) then Continue;
    { B3: a non-routine on the edge must move; an edge with something that cannot keeps its Why }
    var MoveCount:= 0;
    if not ProbeInversionMoves(Ev, Moved, MoveIds, MoveCount) then Continue;
    var Steps:= PlanRoutinesInversion(Self, Ev.Surface, Moved, Refusal);
    Steps.MoveIds:= MoveIds;
    if Refusal.Kind = '' then
    begin
      { W6 C2 (one routine, nothing moved): the leaf may declare the pointer's names already -- reuse an
        identical declaration, else a free suffix. B3 (several routines or moves): any such name refuses. }
      var Leaf:= InversionLeaf(Steps);
      if (Leaf.Decision = udExtend) and (Length(Steps.Routines) <= 1) and (Length(MoveIds) = 0) then
        SettleInversionNames(Ev, Leaf, Steps, Refusal)
      else if Leaf.Decision = udExtend then
        for var S in GetFile(Leaf.Fid).Syms do
          for var R in Steps.Routines do
            if SameText(S.Name, R.PtrType) or SameText(S.Name, R.PtrVar) then
            begin
              Refusal.Kind  := 'duplicate-identifier';
              Refusal.Reason:= Format('`%s` already declares `%s` (line %d)', [Leaf.UnitName, S.Name, S.StartLine]);
            end;    end;
    { A2: the old refusal unit-leaves-program named its own fix -- the declaring unit joins the program's uses }
    if Refusal.Kind = '' then Steps.RegisterDecl:= LeavesProgramReason(Steps) <> '';
    if Refusal.Kind <> '' then
    begin
      Ev.Refusal:= Refusal.Kind;
      { the label is the kind of the symbol named, never of the edge's first need (a var read before the call) }
      var Shown:= if Ev.Surface.RoutineName <> '' then Ev.Surface.RoutineName else Refusal.Symbol;
      var Kind := 'routine';
      for var N in Ev.Needs do
        if SameText(N.Owner.Name, Shown) then Kind:= N.Owner.Kind.ToText;
      if (Kind = 'routine') and (Ev.Surface.RoutineName = '') then
        for var S in GetFile(FidOfStem(Ev.Surface.ToStem)).Syms do
          if SameText(S.Name, Shown) and (S.Kind not in [skParam, skLocalVar]) and (Kind = 'routine') then Kind:= S.Kind.ToText;
      Ev.Why    := Format('`%s` (%s): refused: %s -- %s', [Shown, Kind, Refusal.Kind, Refusal.Reason]);
      pEvals[I]:= Ev;
      Continue;
    end;
    Ev.Recipe:= crRoutineInversion;
    Ev.Steps := Steps;
    Ev.Cost  := Ev.Surface.CallCount + MoveCount;
    pEvals[I]:= Ev;
  end;
end;

{ B3: probes what moves with the routines of one edge -- every need that is not one of
  them (TryAdd must succeed), and every signature type of the declaring unit that is a
  plain declaration (mvDecl: an enum, a record or alias without bodies). A type that
  cannot move stays a signature-in-cycle refusal; a need that cannot move, or a routine a
  move would pull along, leaves the edge as EvaluateEdge judged it (False). pMoved gets
  the names of the moved declarations of the declaring unit (with every signature type an
  earlier step already moved -- Part A, when Part B is predicted), pMoveIds the ids to TryAdd
  again at materialisation, pCount the number of declarations moved. Nothing stays added. }
{ Lane cyc4 (D3): the globals of pEv's declaring unit its consumer names qualified, as code. A qualified name is no
  ref, so they are not on the edge's surface; left alone they keep the uses entry the cut removes. }
function TCyclePlanner.QualifiedGlobals(const pEv: TEdgeEval): TArray<TSymbol>;
var
  L    : TList<TSymbol>;
  Owner: TSymbol;
begin
  var F:= GetFile(FidOfStem(pEv.FromStem));
  var D:= GetFile(FidOfStem(pEv.ToStem));
  var Parts:= D.UnitName.Split(['.']);
  for var I:= 0 to High(Parts) do Parts[I]:= TNameRegEx.Escape(Parts[I]);
  var Rx:= CUnitQualifierStart + string.Join('\s*\.\s*', Parts) + '\s*\.\s*([A-Za-z_]\w*)';
  var InBrace:= False;
  var InParen:= False;
  L:= TList<TSymbol>.Create;
  try
    for var Line in F.Lines do
      for var M in TNameRegEx.Matches(CodeOnly(Line, InBrace, InParen), Rx, [roIgnoreCase]) do
        for var S in D.Syms do
          if SameText(S.Name, M.Groups[1].Value) and (S.Kind in [skVarDecl, skConstDecl]) and OwnerOf(S, Owner) and (Owner.Id = S.Id) and
            not L.Contains(S) then L.Add(S);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TCyclePlanner.ProbeInversionMoves(var pEv: TEdgeEval; out pMoved: TArray<string>;
  out pMoveIds: TArray<Int64>; out pCount: Integer): Boolean;
var
  Why    : string;
  Roots  : TList<Int64>;
  Already: TList<string>;
  Owner  : TSymbol;
  Stem   : string;
begin
  pMoved  := nil;
  pMoveIds:= nil;
  pCount  := 0;
  var Snap:= FOrder.Count;
  Roots  := TList<Int64>.Create;
  Already:= TList<string>.Create;
  try
    Result:= True;
    for var N in pEv.Needs do
      if not HasId(N.Owner.Id, pEv.Surface.RoutineIds) then
      begin
        if (N.Owner.Kind in [skProcedure, skFunction]) or not TryAdd(N.Owner, nil, Why) then Exit(False);
        Roots.Add(N.Owner.Id);
      end;
    { lane cyc4 (D3): a global named `Unit.G` moves too, when it can: the plan rewrites that text. One that cannot
      stays out, and CallRefusal refuses qualified-ref }
    var QualNames: TArray<string> := nil;
    for var S in QualifiedGlobals(pEv) do
    begin
      var Before:= FOrder.Count;
      var Pulled:= not TryAdd(S, nil, Why);
      for var Id in pEv.Surface.RoutineIds do
        if FItems.ContainsKey(Id) then Pulled:= True;
      if Pulled then
      begin
        Rollback(Before);
        Continue;
      end;
      if not Roots.Contains(S.Id) then Roots.Add(S.Id);
      QualNames:= QualNames + [S.Name];
    end;
    pEv.Surface.QualifiedMoved:= QualNames;
    var DeclFid:= FidOfStem(pEv.ToStem);
    for var Id in pEv.Surface.RoutineIds do
    begin
      var R:= FStore.GetSymbolById(Id);
      for var T in SignatureTypes(Self, DeclFid, R.StartLine, R.Signature) do
      begin
        if not T.InScc or (T.DeclStem <> pEv.ToStem) or
          not BindName(DeclFid, R.StartLine, T.Name.Substring(T.Name.LastIndexOf('.') + 1), Owner, Stem) then Continue;
        var Item: TMoveItem;
        var Before:= FOrder.Count;
        if not TryAdd(Owner, nil, Why) or not FItems.TryGetValue(Owner.Id, Item) or (Item.Kind <> mvDecl) then
        begin
          Rollback(Before);
          Continue;
        end;
        if not Roots.Contains(Owner.Id) then Roots.Add(Owner.Id);
        { CYCDEMO: a type an earlier step already moved (Part A, before Part B's prediction) adds
          nothing to FOrder, yet it is out of the cycle all the same -- name it, or the signature
          still reads as naming a type of the cycle }
        if (FOrder.Count = Before) and not Already.Contains(Owner.Name) then Already.Add(Owner.Name);
      end;
    end;
    for var Id in pEv.Surface.RoutineIds do
      if FItems.ContainsKey(Id) then Exit(False);
    pCount:= FOrder.Count - Snap;
    var Names:= TList<string>.Create;
    try
      for var K:= Snap to FOrder.Count - 1 do
        if FItems[FOrder[K]].Stem = pEv.ToStem then Names.Add(FItems[FOrder[K]].Sym.Name);
      pMoved:= Names.ToArray + Already.ToArray;
    finally
      Names.Free;
    end;
    pMoveIds:= Roots.ToArray;
  finally
    Rollback(Snap);
    Already.Free;
    Roots.Free;
  end;
end;

{ INT-E1b planner half (lane 150 CY1): a `class-ref` refusal of the member plan whose line names the class qualified by
  its own unit (`X is Unit.TFoo`, `C = Unit.TFoo`) is a `qualified-ref`: dropping the uses entry breaks that spelling
  whatever the hand-over does, and the reason must say so (run_cyclefix_r2 f8 / f8b). Reads the dotted TEXT of the
  refused line (code only), so it holds whether or not the index carries a type_use for the dotted operand (EX3 emits
  one for the `is` right side). Any other refusal, and a line without the qualifier, is left as it is. }
procedure TCyclePlanner.QualifiedClassRef(const pUnitStem: string; var pRefusal: TRecipeRefusal);
begin
  if (pRefusal.Kind <> 'class-ref') or (pRefusal.Fid <= 0) or (pRefusal.Line <= 0) or (pUnitStem = '') then Exit;
  var Parts:= pUnitStem.Split(['.']);
  for var I:= 0 to High(Parts) do Parts[I]:= TNameRegEx.Escape(Parts[I]);
  var Code:= CodePart(LineAt(GetFile(pRefusal.Fid).Lines, pRefusal.Line));
  if not TNameRegEx.IsMatch(Code, '(?<![\w.])' + string.Join('\s*\.\s*', Parts) + '\s*\.\s*' + TNameRegEx.Escape(pRefusal.Symbol) + '\b',
    [roIgnoreCase]) then Exit;
  pRefusal.Kind  := 'qualified-ref';
  pRefusal.Reason:= Format('line %d names `%s` qualified by its unit (`%s`); that use keeps needing the uses entry the ' +
    'cut removes', [pRefusal.Line, pRefusal.Symbol, Trim(LineAt(GetFile(pRefusal.Fid).Lines, pRefusal.Line))]);
end;

{ R2 on every edge that neither moves nor is one routine, and whose surface tests or
  casts against a class with `is` / `as`: as PlanInversion, a refusal is recorded on
  the edge, an applicable edge gets Recipe crMemberInterface, its Steps and Cost = its
  edits. The interface goes into the class unit's Untangle leaf, which must not declare
  its name already. }
procedure TCyclePlanner.PlanMemberHandOver(pEvals: TList<TEdgeEval>);
var
  Refusal: TRecipeRefusal;
begin
  var Root:= if FProjectFid > 0 then ExtractFilePath(PathOf(FProjectFid)) else '';
  var UnitScopes:= EffectiveUnitScopes(if TFile.Exists(FProjectFile) and SameText(ExtractFileExt(FProjectFile), '.dproj')
    then TSourceFile.ReadAllText(FProjectFile) else '');
  for var I:= 0 to pEvals.Count - 1 do
  begin
    var Ev:= pEvals[I];
    var Tested:= False;
    for var R in Ev.Surface.Refs do
      if (R.Kind in [erTypeIs, erTypeAs]) or ((R.Kind = erTypeCast) and (R.SymbolId > 0) and  { lane 149 CYB (149-CY-12): a hard cast to a class }
        (FStore.GetSymbolById(R.SymbolId).Kind = skClass)) then Tested:= True;
    if (Ev.Recipe <> crNone) or (Ev.Surface.RoutineName <> '') or not Tested then Continue;
    var Leaf := ResolveUntangleLeaf(FStore, Ev.Surface.ToStem, FComp, Root);
    { 150-CY-11 (lane 150 CY1): an edge that ALSO calls routines of B -- R1 on the routine refs, R2 on the rest, one
      leaf, one edge-still-used check over the union (ComposeRoutines) }
    var Surf := Ev.Surface;
    var R1   := Default(TRecipeSteps);
    Refusal  := Default(TRecipeRefusal);
    if Length(Surf.RoutineIds) > 0 then
    begin
      R1  := PlanRoutinesInversion(Self, SplitSurface(Surf, True), nil, Refusal);
      Surf:= SplitSurface(Surf, False);
    end;
    var Steps:= Default(TRecipeSteps);
    if Refusal.Kind = '' then Steps:= PlanMemberInterface(Self, FLibStore, Surf, Leaf.UnitName, UnitScopes, Refusal);
    if (Refusal.Kind = '') and (Leaf.Decision = udExtend) then SettleIfaceName(Surf, Leaf, UnitScopes, Steps, Refusal);
    if (Refusal.Kind = '') and (R1.Recipe = crRoutineInversion) then ComposeRoutines(Steps, R1, Refusal);
    QualifiedClassRef(Ev.Surface.ToStem, Refusal);
    if Refusal.Kind <> '' then
    begin
      Ev.Refusal:= Refusal.Kind;
      Ev.Why    := Format('`%s` (%s): refused: %s -- %s', [(if Length(Ev.Surface.ClassNames) > 0 then
        string.Join(', ', Ev.Surface.ClassNames) else Refusal.Symbol),
        (if Length(Ev.Surface.ClassNames) > 0 then 'class' else 'no class'), Refusal.Kind, Refusal.Reason]);
      pEvals[I]:= Ev;
      Continue;
    end;
    Ev.Recipe:= crMemberInterface;
    Ev.Steps := Steps;
    Ev.Cost  := Length(Steps.Edits);
    pEvals[I]:= Ev;
  end;
end;

{ 150-CY-11: the part of pSurface R1 takes (pRoutines: the refs bound to its routines, no class) or R2 takes (every
  other ref, no routine). Flags and member lists stay with the class part. }
function TCyclePlanner.SplitSurface(const pSurface: TEdgeSurface; pRoutines: Boolean): TEdgeSurface;
begin
  Result:= pSurface;
  Result.Refs:= nil;
  for var R in pSurface.Refs do
  begin
    var IsRoutine:= False;
    for var Id in pSurface.RoutineIds do IsRoutine:= IsRoutine or (R.SymbolId = Id);
    if IsRoutine = pRoutines then Result.Refs:= Result.Refs + [R];
  end;
  if pRoutines then
  begin
    Result.ClassNames:= nil;
    Result.Members   := nil;
    Result.HasWrite  := False;
    Result.HasConstruction:= False;
    Result.HasClassMethod := False;
    Result.HasClassRefArg := False;
    Result.HasDecl        := False;
  end
  else
  begin
    Result.RoutineIds:= nil;
    Result.CallCount := 0;
  end;
end;

{ 150-CY-11: R1's routine pointers joined into the R2 steps of the same edge (pSteps stays crMemberInterface; its
  Routines / pointer fields are R1's). Refused (manual-edit) when both rewrite one line, when either reuses an existing
  declaration of the leaf (ReuseDecl is one field for both), or when a routine's signature names a type that is not a
  System built-in (the leaf's uses carry R2's member types only). }
procedure TCyclePlanner.ComposeRoutines(var pSteps: TRecipeSteps; const pR1: TRecipeSteps; var pRefusal: TRecipeRefusal);
begin
  var Why:= '';
  if pSteps.ReuseDecl or pR1.ReuseDecl or pR1.AssignExists then
    Why:= 'the leaf already declares the interface or a pointer of this edge: R1 and R2 cannot share the reuse';
  for var R in pR1.Routines do
    for var M in TNameRegEx.Matches(R.TypeDecl, ':\s*([A-Za-z_][\w.]*)') do
      if (Why = '') and not IsBuiltinTypeName(M.Groups[1].Value) then
        Why:= Format('`%s` names `%s` in its signature: with R2 on the same edge the leaf carries System types only',
          [R.Name, M.Groups[1].Value]);
  for var E in pR1.Edits do
    for var F in pSteps.Edits do
      if (Why = '') and (E.Fid = F.Fid) and (E.Line = F.Line) and E.Replace and F.Replace then
        Why:= Format('line %d is rewritten by both the routine-call inversion and the member hand-over', [E.Line]);
  if Why <> '' then
  begin
    pRefusal:= Default(TRecipeRefusal);
    pRefusal.Kind  := 'manual-edit';
    pRefusal.Symbol:= pR1.RoutineName;
    pRefusal.Fid   := pSteps.ConsumerFid;
    pRefusal.Reason:= 'routine-call inversion and member hand-over on one edge: ' + Why;
    Exit;
  end;
  pSteps.RoutineId   := pR1.RoutineId;
  pSteps.RoutineName := pR1.RoutineName;
  pSteps.PtrType     := pR1.PtrType;
  pSteps.PtrVar      := pR1.PtrVar;
  pSteps.TypeDecl    := pR1.TypeDecl;
  pSteps.VarDecl     := pR1.VarDecl;
  pSteps.Routines    := pR1.Routines;
  pSteps.RegisterDecl:= LeavesProgramReason(pR1) <> '';
  pSteps.Edits       := pSteps.Edits + pR1.Edits;
end;
{ 150-CY-7b (lane 150 CY1, design docs\superpowers\specs\2026-11-09-cy-7b-metaclass-value.md, lane CY2): an edge whose
  only use of B is a class TX of B passed as a call ARGUMENT (`RegisterClass(TX)`) is cut R1-shaped: the leaf declares
  `var <X>Class: <formal metaclass>`, B's initialization assigns `<X>Class := TX;`, A passes the variable. Encoded as
  crRoutineInversion steps with ClassTypeName = TX (IsMetaclassInversion), so the leaf, uses, RegisterDecl and --fix
  machinery of R1 apply unchanged; the renderer names it. Every unprovable case keeps the edge's earlier refusal. }
procedure TCyclePlanner.PlanMetaclassValue(pEvals: TList<TEdgeEval>);
begin
  for var I:= 0 to pEvals.Count - 1 do
  begin
    var Ev:= pEvals[I];
    var S := Ev.Surface;
    var OneValue := (Ev.Recipe = crNone) and (Length(S.ClassNames) = 1) and S.HasClassRefArg;
    var OtherUse := S.HasConstruction or S.HasClassMethod or S.HasDecl or S.HasWrite;
    var OtherDecl:= (Length(S.Members) > 0) or (Length(S.RoutineIds) > 0);
    if not OneValue or OtherUse or OtherDecl then Continue;
    var Why: string;
    var Steps:= MetaclassSteps(Ev, Why);
    if Why <> '' then
    begin
      Ev.Why:= Format('`%s` (class): refused: %s', [S.ClassNames[0], Why]);
      Ev.Refusal:= Copy(Why, 1, Pos(' -- ', Why) - 1);
      pEvals[I]:= Ev;
      Continue;
    end;
    Ev.Recipe:= crRoutineInversion;
    Ev.Steps := Steps;
    Ev.Cost  := Length(S.Refs);
    pEvals[I]:= Ev;
  end;
end;

{ 150-CY-7b: the type of the parameter at 0-based position pIndex of the parameter list pSig (`(A: T1; B, C: T2)`),
  '' when the list has no such position or the parameter is untyped. }
function ParamTypeAt(const pSig: string; pIndex: Integer): string;
begin
  Result:= '';
  var Inner:= Trim(pSig);
  var Open := Pos('(', Inner);
  var Close:= LastDelimiter(')', Inner);
  if (Open = 0) or (Close < Open) then Exit;
  Inner:= Copy(Inner, Open + 1, Close - Open - 1);
  var K:= 0;
  for var Group in Inner.Split([';']) do
  begin
    var Colon:= Pos(':', Group);
    var Names:= if Colon > 0 then Copy(Group, 1, Colon - 1) else Group;
    var Count:= Length(Names.Split([',']));
    if pIndex < K + Count then
    begin
      if Colon = 0 then Exit;
      Result:= Trim(Copy(Group, Colon + 1, MaxInt));
      var Eq:= Pos('=', Result);
      if Eq > 0 then Result:= Trim(Copy(Result, 1, Eq - 1));
      Exit;
    end;
    Inc(K, Count);
  end;
end;

{ 150-CY-7b: the steps of the metaclass hand-over of pEv, or pWhy = '<kind> -- <reason>'. Every ref of the edge must be
  TX as a whole argument of a call; the formal parameter type at that position (every declaration of the callee in the
  project index and the platform library agreeing) types the variable; the call must not run in A's initialization, nor in its finalization once the class's unit may be finalized first
  (lane FINPROOF). }
function TCyclePlanner.MetaclassSteps(const pEv: TEdgeEval; out pWhy: string): TRecipeSteps;
begin
  Result:= Default(TRecipeSteps);
  pWhy  := '';
  var Proof := '';
  var FinProof:= '';
  var S     := pEv.Surface;
  var TX    := S.ClassNames[0];
  var A     := GetFile(FidOfStem(S.FromStem));
  var B     := GetFile(FidOfStem(S.ToStem));
  var Starts:= CodeStarts(A.Lines);
  var Formal:= '';
  var VarName:= (if StartsText('T', TX) and (Length(TX) > 1) then Copy(TX, 2, MaxInt) else TX) + 'Class';
  var Edits: TArray<TRecipeEdit>:= nil;
  var UsedUnits: TArray<string>:= nil;
  for var Sect in [scIntf, scImpl] do
    for var U in SectionEntries(A, Sect) do UsedUnits:= UsedUnits + [U.UnitName];
  for var R in S.Refs do
  begin
    var M:= TNameRegEx.Match(CodePart(LineAt(A.Lines, R.Line)), '(?<![\w.])([A-Za-z_]\w*)\s*\(\s*((?:[^(),]+,\s*)*)' +
      TNameRegEx.Escape(TX) + '\s*[,)]', [roIgnoreCase]);
    var Typ:= if M.Success then MetaclassArgType(M.Groups[1].Value, M.Groups[2].Value.CountChar(','), UsedUnits) else '';
    if not M.Success then
      pWhy:= Format('class-ref -- line %d passes the class `%s` as a value outside a call argument (`%s`)',
        [R.Line, TX, Trim(R.LineText)])
    else if Typ = '' then
      pWhy:= Format('signature-unknown -- line %d passes `%s` to `%s`, whose parameter type at that position could not ' +
        'be read from the indexes given (no declaration, an untyped parameter, or overloads that differ there)%s',
        [R.Line, TX, M.Groups[1].Value, (if FLibStore = nil then ' (no platform library was read: pass --library-db)' else '')])
    else if (Formal <> '') and not SameText(Formal, Typ) then
      pWhy:= Format('signature-unknown -- `%s` is passed where `%s` and `%s` are expected: one variable cannot carry both',
        [TX, Formal, Typ])
    else
    begin
      var IoWhy:= InitOrderVerdict(FStore, InitOrderWhy(A.Lines, R, A.UnitName), A.UnitName, B.UnitName, S.Predicted, Proof);
      if IoWhy <> '' then pWhy:= 'init-order -- ' + IoWhy;
      { lane FINPROOF: a class passed from the finalization section may reach the class's unit after it is finalized }
      var FoWhy:= if IoWhy = '' then FinalOrderVerdict(Self, A.Lines, R, A.UnitName, B.Fid, S.Predicted,
        FinProof) else '';
      if FoWhy <> '' then pWhy:= 'finalization-order -- ' + FoWhy;
    end;
    if pWhy <> '' then Break;
    Formal:= Typ;
    var Edit:= Default(TRecipeEdit);
    Edit.Fid     := A.Fid;
    Edit.Line    := R.Line;
    Edit.Replace := True;
    Edit.NewLines:= [ReplaceInCode(LineAt(A.Lines, R.Line), Starts[R.Line - 1], '(?<![\w.])' + TNameRegEx.Escape(TX) + '\b', VarName)];
    var Dup:= False;
    for var E in Edits do Dup:= Dup or ((E.Fid = Edit.Fid) and (E.Line = Edit.Line));
    if not Dup then Edits:= Edits + [Edit];
  end;
  var LeafUses: TArray<string>:= nil;
  if pWhy = '' then LeafUses:= MetaclassTypeUnit(A, S.Refs[0].Line, Formal, pWhy);
  for var Sym in A.Syms do
    if (pWhy = '') and SameText(Sym.Name, VarName) then
      pWhy:= Format('duplicate-identifier -- `%s` already declares `%s` (line %d)', [A.UnitName, VarName, Sym.StartLine]);
  var Assign: TRecipeEdit;
  if (pWhy = '') and not AssignmentEdit(B.Lines, B.Fid, ['  ' + VarName + ' := ' + TX + ';'], Assign) then
    pWhy:= Format('manual-edit -- `%s` has no final `end.` to put the initialization assignment before', [B.UnitName]);
  if pWhy <> '' then Exit;
  var Inv:= Default(TInvertedRoutine);
  Inv.Id     := S.Refs[0].SymbolId;  { IsMovedFor: the consumer's refs of TX go through the variable }
  Inv.Name   := TX;
  Inv.PtrType:= Formal;
  Inv.PtrVar := VarName;
  Inv.VarDecl:= VarName + ': ' + Formal + ';';
  Result.Recipe       := crRoutineInversion;
  Result.RoutineName  := TX;
  Result.DeclStem     := S.ToStem;
  Result.ConsumerFid  := A.Fid;
  Result.PtrType      := Formal;
  Result.PtrVar       := VarName;
  Result.VarDecl      := Inv.VarDecl;
  Result.ClassTypeName:= TX;
  Result.InitOrderProof:= Proof;
  Result.FinalOrderProof:= FinProof;
  Result.LeafUses     := LeafUses;
  Result.Routines     := [Inv];
  Result.Edits        := Edits + [Assign];
  Result.RegisterDecl := LeavesProgramReason(Result) <> '';
end;

{ 150-CY-7b: the type of parameter pIndex of the routine pCallee a bare call in a unit using pUsed binds: a top-level
  routine of one of those units (or of System), project index then platform library, every declaration agreeing.
  '' when there is none, they disagree, or the type is no plain name. }
function TCyclePlanner.MetaclassArgType(const pCallee: string; pIndex: Integer; const pUsed: TArray<string>): string;
begin
  Result:= '';
  var Seen:= False;
  for var Source:= 0 to 1 do
  begin
    var St:= if Source = 0 then FStore else FLibStore;
    if St = nil then Continue;
    for var C in St.FindSymbolsByExactName(pCallee) do
    begin
      var U:= ChangeFileExt(ExtractFileName(St.GetFilePath(C.FileId)), '');
      if (C.Kind not in [skFunction, skProcedure]) or not (MatchText(U, pUsed) or SameText(U, 'System')) then Continue;
      var P:= ParamTypeAt(C.Signature, pIndex);
      if Seen and not SameText(P, Result) then Exit('');
      Result:= P;
      Seen  := True;
    end;
  end;
  if not TNameRegEx.IsMatch(Result, '^[A-Za-z_]\w*$') then Result:= '';
end;

{ 150-CY-7b: the uses entry the leaf's interface needs for the formal type pFormal (none for a System built-in): the
  project unit that declares it, else the one platform-library unit. pWhy (`<kind> -- <reason>`) when it is declared in
  this cycle or cannot be told. }
function TCyclePlanner.MetaclassTypeUnit(const pA: TPlanFile; pLine: Integer; const pFormal: string; out pWhy: string): TArray<string>;
var
  Owner: TSymbol;
  Stem : string;
begin
  Result:= nil;
  pWhy  := '';
  if IsBuiltinTypeName(pFormal) then Exit;
  var UnitOf:= '';
  if BindName(pA.Fid, pLine, pFormal, Owner, Stem) then
    UnitOf:= if FMembers.ContainsKey(Stem) then '' else UnitNameOfStem(Stem)
  else if FLibStore <> nil then
    for var L in FLibStore.FindSymbolsByExactName(pFormal) do
    begin
      var U:= ChangeFileExt(ExtractFileName(FLibStore.GetFilePath(L.FileId)), '');
      UnitOf:= if (UnitOf <> '') and not SameText(UnitOf, U) then '?' else U;
    end;
  if (Stem <> '') and FMembers.ContainsKey(Stem) then
    pWhy:= Format('signature-in-cycle -- the parameter type `%s` is declared in `%s`, a unit of this cycle', [pFormal, Stem])
  else if (UnitOf = '') or (UnitOf = '?') then
    pWhy:= Format('signature-unknown -- the unit that declares `%s` could not be told', [pFormal])
  else Result:= [UnitOf];
end;
{ 150-CY-7b: the cut edge's steps are a metaclass hand-over (R1-shaped, see PlanMetaclassValue). }
function TCyclePlanner.IsMetaclassInversion: Boolean;
begin
  Result:= (FInversion.Recipe = crRoutineInversion) and (FInversion.ClassTypeName <> '');
end;
{ The unit that receives R1's procedural type and variable: the existing unit J2
  chose, else the catalog's `<Declaring>.Untangle` (created or extended). }
function TCyclePlanner.InversionLeaf(const pSteps: TRecipeSteps): TUntangleLeaf;
begin
  if pSteps.LeafStem = '' then
    Exit(ResolveUntangleLeaf(FStore, pSteps.DeclStem, FComp,
      (if FProjectFid > 0 then ExtractFilePath(PathOf(FProjectFid)) else '')));
  Result:= Default(TUntangleLeaf);
  var F:= GetFile(FidOfStem(pSteps.LeafStem));
  Result.UnitName  := F.UnitName;
  Result.Path      := F.Path;
  Result.SourceStem:= pSteps.DeclStem;
  Result.Decision  := udExtend;
  Result.Fid       := F.Fid;
  for var S in F.Syms do
    if SameText(S.Section, 'interface') and (S.Kind not in [skUnit, skProgram, skPackage]) and
      (S.EndLine > Result.InsertAfterLine) then Result.InsertAfterLine:= S.EndLine;
end;

{ Unit-leaves-program (E18 final review F2; since A2 the plan registers the unit instead of
  refusing, see RegisterDeclUnit): R1 assigns the pointer in the
  declaring unit's initialization section, so that unit must stay in the program
  once the consumer stops naming it. It stays when the program file (.dpr) lists it
  or any unit other than the consumer uses it -- both are unit_uses rows (FUsersOf).
  Otherwise the consumer was its only way in: the linker drops it, its initialization
  never runs and the first call through the pointer is a nil call at run time,
  although the project compiles. A DCCReference alone does not link a unit (dcc
  compiles from the .dpr), so the .dproj is not consulted. With no indexed .dpr
  (a package, a directory index) nothing is decided here. Returns the reason, or ''. }
function TCyclePlanner.LeavesProgramReason(const pSteps: TRecipeSteps): string;
var
  Users: TList<Int64>;
begin
  Result:= '';
  if FProjectFid = 0 then Exit;
  if FUsersOf.TryGetValue(pSteps.DeclStem, Users) then
    for var Fid in Users do
      if Fid <> pSteps.ConsumerFid then Exit;
  Result:= Format('`%s` is used only by `%s` and `%s` does not list it: after the cut it leaves the program, ' +
    'its initialization never assigns `%s` and the call is a nil call at run time -- add it to the program''s uses',
    [UnitNameOfStem(pSteps.DeclStem), ExtractFileName(PathOf(pSteps.ConsumerFid)), ExtractFileName(PathOf(FProjectFid)),
     pSteps.PtrVar]);
end;

{ A2: the declaring unit joins the program's uses (`Name in 'path'`, the path relative to the .dpr) and,
  when the .dproj has no DCCReference for it, gains one after the last DCCReference. }
procedure TCyclePlanner.RegisterDeclUnit;
begin
  if (FProjectFid = 0) or not FInversion.RegisterDecl then Exit;
  var Rel:= ExtractRelativePath(PathOf(FProjectFid), PathOf(FidOfStem(FInversion.DeclStem)));
  AddUses(FProjectFid, scProg, Format('%s in ''%s''', [UnitNameOfStem(FInversion.DeclStem), Rel]));
  if not (SameText(ExtractFileExt(FProjectFile), '.dproj') and TFile.Exists(FProjectFile)) then Exit;
  var Dproj:= ReadSourceLines(FProjectFile);
  var Last := -1;
  for var I:= 0 to High(Dproj) do
    if ContainsText(Dproj[I], 'Include="' + Rel + '"') then Exit
    else if ContainsText(Dproj[I], '<DCCReference') then Last:= I;
  if Last < 0 then Exit;
  FDprojEdits.Add(DprojRefAfter(Dproj, Last, Rel));
end;

function TCyclePlanner.IsInversionStem(const pStem: string): Boolean;
begin
  Result:= (FInversion.Recipe in [crRoutineInversion, crMemberInterface]) and (pStem <> '') and
    (pStem = FInversion.DeclStem) and FLeafInfo.ContainsKey(pStem);
end;

{ R1's file edits and leaf, through the same leaf machinery as a move: the
  leaf is registered under the declaring unit's stem, the consumer's uses entry
  of the declaring unit is decided by DecideOne (IsMovedFor answers for the
  inverted calls), and the rest of Materialize runs unchanged. }
procedure TCyclePlanner.MaterializeInversion;
var
  E: TFileEdit;
begin
  var Stem:= FInversion.DeclStem;
  var Leaf:= InversionLeaf(FInversion);
  FLeafInfo.AddOrSetValue(Stem, Leaf);
  FLeafName.AddOrSetValue(Stem, Leaf.UnitName);
  FLeafPath.AddOrSetValue(Stem, Leaf.Path);
  for var R in FInversion.Edits do
  begin
    E:= Default(TFileEdit);
    E.Kind    := if R.Replace then ekReplace else ekInsertAfter;
    E.First   := R.Line;
    E.Last    := R.Line;
    E.NewLines:= R.NewLines;
    EditList(R.Fid).Add(E);
  end;
  var Consumer:= GetFile(FInversion.ConsumerFid);
  for var R in FInversion.Edits do
    if R.Fid = Consumer.Fid then AddUses(Consumer.Fid, SectOf(Consumer, R.Line), UsesEntryFor(Consumer, Stem));
  var Decl:= GetFile(FidOfStem(Stem));
  if FInversion.Recipe = crMemberInterface then
  begin
    { R2: the heritage names the interface, so the class unit's INTERFACE uses the leaf;
      the consumer gains Supports' unit / a cast ancestor's unit when it does not see them }
    AddUses(Decl.Fid, scIntf, UsesEntryFor(Decl, Stem));
    for var U in FInversion.ConsumerUses do AddUses(Consumer.Fid, scImpl, U);
  end
  else AddUses(Decl.Fid, scImpl, UsesEntryFor(Decl, Stem));
  RegisterDeclUnit;
  Materialize;
end;

{ The leaf text of R1: the procedural type (the routine's signature verbatim,
  J3) and the variable. Inside an existing unit's `type` block the keyword is
  not repeated. }
function TCyclePlanner.InversionDeclLines(const pStem: string): TArray<string>;
var
  L: TList<string>;
begin
  if FInversion.ReuseDecl then Exit(nil);  { W6 C2: the leaf declares the pointer identically already }
  var Leaf  := FLeafInfo[pStem];
  var InType:= False;
  if (Leaf.Decision = udExtend) and (Leaf.InsertAfterLine > 0) then
  begin
    var Lines:= GetFile(Leaf.Fid).Lines;
    var H    := HeaderOf(Lines, Leaf.InsertAfterLine + 1);
    InType:= (H > 0) and SameText(Trim(CodePart(LineAt(Lines, H))), 'type');
  end;
  L:= TList<string>.Create;
  try
    if IsMetaclassInversion then
    begin
      { 150-CY-7b: no type, only the variable of the formal metaclass type }
      L.Add('');
      L.Add('var');
      L.Add(Format('  /// <summary>Holds the class %s, assigned by %s in its initialization section; the units of ' +
        'its former cycle pass it instead of naming the class.</summary>', [FInversion.ClassTypeName, UnitNameOfStem(pStem)]));
      L.Add('  ' + FInversion.VarDecl);
      Exit(L.ToArray);
    end;
    L.Add('');
    if not InType then L.Add('type');
    if FInversion.Recipe = crMemberInterface then
    begin
      { R2: the extracted interface; 150-CY-11: R1's pointers follow when the edge also calls routines }
      L.AddRange(FInversion.IfaceDecl);
      if Length(FInversion.Routines) = 0 then Exit(L.ToArray);
    end;
    for var R in FInversion.Routines do
    begin
      L.Add(Format('  /// <summary>Signature of %s (%s), copied verbatim.</summary>', [R.Name, UnitNameOfStem(pStem)]));
      L.Add('  ' + R.TypeDecl);
    end;
    L.Add('');
    L.Add('var');
    for var R in FInversion.Routines do
    begin
      L.Add(Format('  /// <summary>Holds %s, assigned by %s in its initialization section; the units of ' +
        'its former cycle call it instead of naming the routine.</summary>', [R.Name, UnitNameOfStem(pStem)]));
      L.Add('  ' + R.VarDecl);
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

{ The names of the routines R1 inverts, joined as `a`, `b` (the caller supplies the outer backticks). }
function TCyclePlanner.InversionNames: string;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    for var R in FInversion.Routines do L.Add(R.Name);
    if L.Count = 0 then L.Add(FInversion.RoutineName);
    Result:= string.Join('`, `', L.ToArray);
  finally
    L.Free;
  end;
end;
{ Why the R1 consumer keeps the declaring unit's uses entry (its section still
  uses another name the planner binds to that unit), or '' when it drops it. }
function TCyclePlanner.InversionStillUsed: string;
begin
  Result:= '';
  for var D in FDecisions do
    if (D.Fid = FInversion.ConsumerFid) and (D.PartnerStem = FInversion.DeclStem) and
      (D.Verdict in [uvKeep, uvKeepUnseen]) then
      Exit(Format('the %s section of `%s` still uses `%s`%s', [SectLabel(D.Sect), ExtractFileName(PathOf(D.Fid)),
        UnitNameOfStem(D.PartnerStem), (if D.Still <> '' then ': ' + D.Still else '')]));
end;

procedure TCyclePlanner.RenderInversion(pStep: Integer);
var
  Calls: TList<string>;
begin
  EmitFmt('### Step %d: what moves where', [pStep]);
  Calls:= TList<string>.Create;
  try
    var Decl:= UnitNameOfStem(FInversion.DeclStem);
    if IsMetaclassInversion then
    begin
      { 150-CY-7b: the metaclass hand-over }
      for var E in FInversion.Edits do
        if E.Fid = FInversion.ConsumerFid then Calls.Add(IntToStr(E.Line));
      EmitFmt('Nothing moves. Recipe: **metaclass hand-over** -- the class `%s` stays in `%s`; units outside this ' +
        'cycle keep naming it.', [FInversion.ClassTypeName, Decl]);
      EmitFmt('- `%s` gets the variable `%s` (the type of the parameter the class is passed to).',
        [FLeafName[FInversion.DeclStem], FInversion.VarDecl]);
      EmitFmt('- `%s` assigns `%s := %s;` as the first statement of its initialization section.',
        [Decl, FInversion.PtrVar, FInversion.ClassTypeName]);
      { found-in-152c (CYC3F): with a proved init order the consumer's initialization DOES reach the calls --
        say so and print the proof, as the routine-call inversion below does }
      if FInversion.InitOrderProof <> '' then
      begin
        EmitFmt('- `%s` passes `%s` instead of `%s` (line %s); its initialization section reaches these calls.',
          [ExtractFileName(PathOf(FInversion.ConsumerFid)), FInversion.PtrVar, FInversion.ClassTypeName,
           string.Join(', ', Calls.ToArray)]);
        EmitFmt('- %s', [FInversion.InitOrderProof]);
      end
      else
        EmitFmt('- `%s` passes `%s` instead of `%s` (line %s). Checked: its own initialization section makes none ' +
          'of these calls and does not name the routine that makes them. NOT checked: an initialization section of ' +
          'another unit that reaches them through a call chain.', [ExtractFileName(PathOf(FInversion.ConsumerFid)),
          FInversion.PtrVar, FInversion.ClassTypeName, string.Join(', ', Calls.ToArray)]);
      if FInversion.FinalOrderProof <> '' then EmitFmt('- %s', [FInversion.FinalOrderProof]);
      if FInversion.RegisterDecl then
        EmitFmt('- `%s` joins the program''s uses (`%s`) so it stays linked and its initialization assigns `%s`.',
          [Decl, ExtractFileName(PathOf(FProjectFid)), FInversion.PtrVar]);
      Emit('');
      Exit;
    end;
    if Length(FInversion.MoveIds) = 0 then
      EmitFmt('Nothing moves. Recipe: **routine-call inversion** -- `%s` stays in `%s`; callers outside ' +
        'this cycle keep calling it by name.', [InversionNames, Decl])
    else
    begin
      { B3: the declarations that move with the routines, then the pointers }
      EmitFmt('Recipe: **routine-call inversion** -- `%s` stays in `%s`; callers outside this cycle keep calling ' +
        'it by name. These declarations move into `%s` first:', [InversionNames, Decl, FLeafName[FInversion.DeclStem]]);
      var No:= 0;
      for var Id in FOrder do
      begin
        Inc(No);
        RenderOneMove(No, FItems[Id]);
      end;
    end;
    for var R in FInversion.Routines do
    begin
      Calls.Clear;
      for var E in FInversion.Edits do
        if (E.Fid = FInversion.ConsumerFid) and (Length(E.NewLines) > 0) and
          TNameRegEx.IsMatch(E.NewLines[0], '(?<![\w.])' + TNameRegEx.Escape(R.PtrVar) + '\b', [roIgnoreCase]) then
          Calls.Add(IntToStr(E.Line));
      if FInversion.ReuseDecl then
        EmitFmt('- `%s` already declares the procedural type `%s` and the variable `%s` with exactly this text: they ' +
          'are reused, nothing is inserted there.', [FLeafName[FInversion.DeclStem], R.PtrType, R.PtrVar])
      else
        EmitFmt('- `%s` gets the procedural type `%s` -- the routine''s own signature, copied verbatim (keep ' +
          'every `const` and parameter name) -- and the variable `%s`.', [FLeafName[FInversion.DeclStem],
          R.PtrType, R.PtrVar]);
      if FInversion.AssignExists then
        EmitFmt('- `%s` already assigns `%s := %s;` in its initialization section: no second assignment is added.',
          [Decl, R.PtrVar, R.Name])
      else
        EmitFmt('- `%s` assigns `%s := %s;` as the first statement of its initialization section.',
          [Decl, R.PtrVar, R.Name]);
      if FInversion.InitOrderProof <> '' then
      begin
        EmitFmt('- `%s` calls `%s` instead of `%s` (line %s); its initialization section reaches the call.',
          [ExtractFileName(PathOf(FInversion.ConsumerFid)), R.PtrVar, R.Name, string.Join(', ', Calls.ToArray)]);
        EmitFmt('- %s', [FInversion.InitOrderProof]);
      end
      else
        EmitFmt('- `%s` calls `%s` instead of `%s` (line %s). Checked: its own initialization section ' +
          'makes none of these calls and does not name the routine that makes them. NOT checked: an ' +
          'initialization section of another unit that reaches them through a call chain.',
          [ExtractFileName(PathOf(FInversion.ConsumerFid)), R.PtrVar, R.Name, string.Join(', ', Calls.ToArray)]);
      { lane FINPROOF: a call from the finalization section that is safe only by the program order }
      if FInversion.FinalOrderProof <> '' then
        EmitFmt('- %s', [FInversion.FinalOrderProof]);
    end;
    if FInversion.RegisterDecl then
      EmitFmt('- `%s` joins the program''s uses (`%s`) so it stays linked and its initialization assigns `%s`: ' +
        'after the cut only `%s` used it, and the program did not list it.', [Decl, ExtractFileName(PathOf(FProjectFid)),
        FInversion.PtrVar, ExtractFileName(PathOf(FInversion.ConsumerFid))]);
  finally
    Calls.Free;
  end;
  Emit('');
end;

{ B1: the members the consumer of an R2 cut WRITES -- read/write properties with a one-line
  setter each; nothing when it only reads. }
procedure TCyclePlanner.EmitMemberWrites(const pSetters: TArray<string>);
begin
  if Length(pSetters) = 0 then Exit;
  EmitFmt('- The members `%s` writes are read/write properties instead, each with a one-line setter that ' +
    'assigns the member itself (%s); a property with its own setter still runs it.',
    [ExtractFileName(PathOf(FInversion.ConsumerFid)), string.Join(', ', pSetters)]);
end;

{ The class names of an R2 cut, joined by pSep (one name for an edge through one class). }
function TCyclePlanner.SurfaceClassList(const pSep: string): string;
begin
  Result:= '';
  for var S in FInversion.Surfaces do Result:= Result + (if Result <> '' then pSep else '') + S.ClassTypeName;
end;

{ The interface names of an R2 cut, joined by pSep. }
function TCyclePlanner.SurfaceIfaceList(const pSep: string): string;
begin
  Result:= '';
  for var S in FInversion.Surfaces do Result:= Result + (if Result <> '' then pSep else '') + S.IfaceName;
end;

{ One class of an R2 cut: its interface, its class edits and its consumer lines. On an edge through
  one class every `is` / `as` / cast ref is that class's. }
procedure TCyclePlanner.RenderMemberSurface(const pSurf: TMemberSurface);
var
  IsLines, AsLines, CastLines: TList<string>;
begin
  IsLines  := TList<string>.Create;
  AsLines  := TList<string>.Create;
  CastLines:= TList<string>.Create;
  try
    for var R in FCutEdge.Surface.Refs do
      if (Length(FInversion.Surfaces) > 1) and not SameText(R.Name, pSurf.ClassTypeName) then Continue
      else if (R.Kind = erTypeIs) and not IsLines.Contains(IntToStr(R.Line)) then IsLines.Add(IntToStr(R.Line))
      else if (R.Kind = erTypeAs) and not AsLines.Contains(IntToStr(R.Line)) then AsLines.Add(IntToStr(R.Line))
      else if (R.Kind = erTypeCast) and not CastLines.Contains(IntToStr(R.Line)) then CastLines.Add(IntToStr(R.Line));
    var Consumer:= ExtractFileName(PathOf(FInversion.ConsumerFid));
    if pSurf.Reused then
      EmitFmt('- `%s` already declares the interface `%s` (GUID `%s`) with exactly this text: it is reused, nothing ' +
        'is inserted there. Its properties are the members `%s` reads: %s.', [FLeafName[FInversion.DeclStem],
        pSurf.IfaceName, pSurf.IfaceGuid, Consumer, string.Join(', ', pSurf.MemberSigs)])
    else
      EmitFmt('- `%s` gets the interface `%s` (GUID `%s`), with a read-only property for each member `%s` reads: %s.',
        [FLeafName[FInversion.DeclStem], pSurf.IfaceName, pSurf.IfaceGuid, Consumer,
         string.Join(', ', pSurf.MemberSigs)]);
    EmitMemberWrites(pSurf.Setters);
    if Length(pSurf.MethodSigs) > 0 then
      EmitFmt('- The interface also declares each method `%s` calls on it, the signature copied verbatim: %s. `%s` ' +
        'needs no edit for them: its own methods implement them, and a virtual one still dispatches to the override.',
        [Consumer, string.Join(', ', pSurf.MethodSigs), pSurf.ClassTypeName]);
    EmitFmt('- `%s` implements it: `%s` is appended to its heritage, and a getter per member is declared before ' +
      'the class''s `end;` and implemented in its implementation section%s.', [pSurf.ClassTypeName,
      pSurf.IfaceName,
      (if Length(pSurf.KeptGetters) > 0 then Format(' -- except %s, which the class already declares and the ' +
        'interface reuses as is', [QuoteList(pSurf.KeptGetters)]) else '')]);
    if IsLines.Count > 0 then
      EmitFmt('- `%s`: `X is %s` becomes `Supports(X, %s)` (line %s).', [Consumer, pSurf.ClassTypeName,
        pSurf.IfaceName, string.Join(', ', IsLines.ToArray)]);
    if AsLines.Count > 0 then
      EmitFmt('- `%s`: `X as %s` becomes `X as %s` (line %s)%s.', [Consumer, pSurf.ClassTypeName,
        pSurf.IfaceName, string.Join(', ', AsLines.ToArray),
        (if pSurf.CastAncestor <> '' then Format('; a receiver whose type does not implement IInterface ' +
          'is cast through `%s` first', [pSurf.CastAncestor]) else '')]);
    if CastLines.Count > 0 then
      EmitFmt('- `%s`: the hard cast `%s(X).M` becomes `(X as %s).M` (line %s)%s. Behaviour change, stated: a ' +
        'cast of an object that is no `%s` used to read through the wrong object; it now raises EIntfCastError.',
        [Consumer, pSurf.ClassTypeName, pSurf.IfaceName, string.Join(', ', CastLines.ToArray),
         (if pSurf.CastAncestor <> '' then Format(' -- through `%s` when X''s type does not implement IInterface',
           [pSurf.CastAncestor]) else ''), pSurf.ClassTypeName]);
  finally
    CastLines.Free;
    AsLines.Free;
    IsLines.Free;
  end;
end;

{ 150-CY-11: the R1 lines of an R2 cut that also inverts routines (ComposeRoutines); nothing for a plain R2 cut. }
procedure TCyclePlanner.RenderComposedRoutines(const pDecl, pConsumer: string);
begin
  for var R in FInversion.Routines do
  begin
    var Calls:= '';
    for var E in FInversion.Edits do
      if (E.Fid = FInversion.ConsumerFid) and (Length(E.NewLines) > 0) and
        TNameRegEx.IsMatch(E.NewLines[0], '(?<![\w.])' + TNameRegEx.Escape(R.PtrVar) + '\b', [roIgnoreCase]) then
        Calls:= Calls + (if Calls <> '' then ', ' else '') + IntToStr(E.Line);
    EmitFmt('- The edge also calls the routine `%s` of `%s`: **routine-call inversion** on the same edge -- `%s` gets ' +
      'the procedural type `%s` (the routine''s signature, verbatim) and the variable `%s`; `%s` assigns `%s := %s;` ' +
      'as the first statement of its initialization section; `%s` calls `%s` instead (line %s).',
      [R.Name, pDecl, FLeafName[FInversion.DeclStem], R.PtrType, R.PtrVar, pDecl, R.PtrVar, R.Name, pConsumer,
      R.PtrVar, Calls]);
  end;
  if (Length(FInversion.Routines) > 0) and FInversion.RegisterDecl then
    EmitFmt('- `%s` joins the program''s uses so it stays linked and its initialization assigns the pointers.', [pDecl]);
end;
procedure TCyclePlanner.RenderMemberHandOver(pStep: Integer);
begin
  EmitFmt('### Step %d: what moves where', [pStep]);
  var Decl    := UnitNameOfStem(FInversion.DeclStem);
  var Consumer:= ExtractFileName(PathOf(FInversion.ConsumerFid));
  if Length(FInversion.Surfaces) > 1 then
    EmitFmt('Nothing moves. Recipe: **member hand-over through an extracted interface**, one interface per class -- ' +
      '`%s` stay in `%s`; units outside this cycle keep using them as before.', [SurfaceClassList('`, `'), Decl])
  else
    EmitFmt('Nothing moves. Recipe: **member hand-over through an extracted interface** -- `%s` stays in `%s`; ' +
      'units outside this cycle keep using it as before.', [FInversion.ClassTypeName, Decl]);
  for var S in FInversion.Surfaces do RenderMemberSurface(S);
  Emit('- Checked: no name inside a `with` body changes what it binds to; the members carried are fields and ' +
    'properties of the class itself, read only.');
  for var S in FInversion.Surfaces do
    if (S.AsHelper <> '') and not S.HandlesInvalidCast then  { lane 149 CYB (149-CY-8b) }
      EmitFmt('- Exceptions: `%s` casts with `as %s` on a receiver whose static type is not known, so every such `as` ' +
        'goes through `%s(X)` (a TObject parameter), a helper the plan adds to `%s`: nil for nil, else the interface, ' +
        'else `raise EInvalidCast.CreateRes(@SInvalidCast)` -- the class and message the failed class cast raised; ' +
        'only the raise address differs.', [Consumer, S.ClassTypeName, S.AsHelper, Consumer])
    else if S.AsHelper <> '' then  { lane 148 CY (fabcyc case 8) }
      EmitFmt('- Exceptions: `%s` handles EInvalidCast and casts with `as %s` unguarded, so every such `as` goes ' +
        'through `%s(X)`, a helper the plan adds to `%s`: nil for nil, else the interface, else ' +
        '`raise EInvalidCast.CreateRes(@SInvalidCast)` -- the class and message the failed class cast raised; ' +
        'only the raise address differs.', [Consumer, S.ClassTypeName, S.AsHelper, Consumer])
    else
      EmitFmt('- Exceptions: a failed `as %s` raises EIntfCastError, not EInvalidCast as `as %s` did -- a handler ' +
        'for EInvalidCast no longer catches it. Checked: `%s` handles no EInvalidCast, or each `as` follows its ' +
        '`is` guard.', [S.IfaceName, S.ClassTypeName, Consumer]);
  RenderComposedRoutines(Decl, Consumer);  { 150-CY-11 }
  for var S in FInversion.Surfaces do
    if S.HardCastChange then  { lane 149 CYB (149-CY-8b): a stated behaviour change }
      EmitFmt('- Behaviour change: `%s` handles EInvalidCast and reads through a hard cast `%s(X).M`, which becomes ' +
        '`(X as %s).M`: a wrong X now raises EIntfCastError, which that handler does not catch, where the old code ' +
        'read through the wrong object.', [Consumer, S.ClassTypeName, S.IfaceName]);
  Emit('');
end;

procedure TCyclePlanner.RenderImplCycle(const pPlan: TCycleFixPlan);
begin
  Emit('Status: **implementation-only** (legal in Delphi, low impact -- no interface-recompile ' +
    'blast radius). Optional to fix; the steps below are for when you want a fully acyclic uses-graph.');
  Emit('');
  RenderFiles;
  RenderImplWhy;
  Emit('### Recommended fix (optional)');
  if pPlan.CutEdge.FromStem = '' then
  begin
    RenderNoMechanicalCut(pPlan.Evals);
    Exit;
  end;
  if pPlan.CutEdge.Recipe = crRoutineInversion then
  begin
    if IsMetaclassInversion then  { 150-CY-7b }
      EmitFmt('Cut the edge `%s -> %s` by **metaclass hand-over**: `%s` takes from `%s` only the class `%s`, ' +
        'passed as a value. `%s` passes the variable `%s` declared in `%s` instead, assigned in the initialization ' +
        'of `%s`. No edge of this cycle can be cut by moving declarations.', [pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem,
        pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem, FInversion.ClassTypeName, pPlan.CutEdge.FromStem, FInversion.PtrVar,
        FLeafName[FInversion.DeclStem], pPlan.CutEdge.ToStem])
    else if (Length(FInversion.Routines) > 1) or (Length(FInversion.MoveIds) > 0) then
      { B3: several routines, or routines and declarations that move }
      EmitFmt('Cut the edge `%s -> %s` by **routine-call inversion**: `%s` takes from `%s` the routines `%s`%s; every ' +
      'type of their signatures is declared outside this cycle or moves too. `%s` calls them through procedural ' +
      'variables declared in `%s` instead. No edge of this cycle can be cut by moving declarations alone.',
      [pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem, pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem, InversionNames,
      (if Length(FInversion.MoveIds) > 0 then Format(' and declarations that move into `%s`',
      [FLeafName[FInversion.DeclStem]]) else ''), pPlan.CutEdge.FromStem, FLeafName[FInversion.DeclStem]])
    else
    EmitFmt('Cut the edge `%s -> %s` by **routine-call inversion**: `%s` takes only the routine `%s` from ' +
      '`%s`, and every type of its signature is declared outside this cycle. `%s` calls it through a ' +
      'procedural variable declared in `%s` instead. No edge of this cycle can be cut by moving ' +
      'declarations.', [pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem, pPlan.CutEdge.FromStem,
      FInversion.RoutineName, pPlan.CutEdge.ToStem, pPlan.CutEdge.FromStem, FLeafName[FInversion.DeclStem]]);
    var Still:= InversionStillUsed;
    if Still <> '' then
      EmitFmt('refused: edge-still-used -- %s. The steps below keep that uses entry, so the edge stays: ' +
        'do not follow them.', [Still]);
    RenderEdgeChoices(pPlan.Evals);
    Emit('');
    RenderDone(False);
    RenderInversion(CStepMoves);
    RenderDecisions(CStepUses);
    RenderLeafUnits(CStepCreate);
    RenderEdits(CStepEdit);
    RenderChecklist(pPlan.CycleIndex - 1);
    Exit;
  end;
  if pPlan.CutEdge.Recipe = crMemberInterface then
  begin
    if Length(FInversion.Surfaces) > 1 then
      EmitFmt('Cut the edge `%s -> %s` by **member hand-over through an extracted interface**, one per class: `%s` ' +
        'takes from `%s` only `is` / `as` tests against `%s` and reads of their members. Each class implements its ' +
        'own new interface (`%s`, in that order), declared in `%s`, and `%s` tests and casts against those instead. ' +
        'No edge of this cycle can be cut by moving declarations or by routine-call inversion.',
        [pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem, pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem,
        SurfaceClassList('`, `'), SurfaceIfaceList('`, `'), FLeafName[FInversion.DeclStem], pPlan.CutEdge.FromStem])
    else
    EmitFmt('Cut the edge `%s -> %s` by **member hand-over through an extracted interface**: `%s` takes from ' +
      '`%s` only `is` / `as` tests against `%s` and reads of its members. `%s` implements a new interface `%s`, ' +
      'declared in `%s`, and `%s` tests and casts against that instead. No edge of this cycle can be cut by ' +
      'moving declarations or by routine-call inversion.', [pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem,
      pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem, FInversion.ClassTypeName, FInversion.ClassTypeName,
      FInversion.IfaceName, FLeafName[FInversion.DeclStem], pPlan.CutEdge.FromStem]);
    if Length(FInversion.Routines) > 0 then  { 150-CY-11 }
      EmitFmt('On the same edge, **routine-call inversion** of `%s`: `%s` calls it through a procedural variable ' +
        'declared in `%s`.', [InversionNames, pPlan.CutEdge.FromStem, FLeafName[FInversion.DeclStem]]);
    var Still:= InversionStillUsed;
    if Still <> '' then
      EmitFmt('refused: edge-still-used -- %s. The steps below keep that uses entry, so the edge stays: ' +
        'do not follow them.', [Still]);
    RenderEdgeChoices(pPlan.Evals);
    Emit('');
    RenderDone(False);
    RenderMemberHandOver(CStepMoves);
    RenderDecisions(CStepUses);
    RenderLeafUnits(CStepCreate);
    RenderEdits(CStepEdit);
    RenderChecklist(pPlan.CycleIndex - 1);
    Exit;
  end;
  EmitFmt('Cut the edge `%s -> %s`: everything `%s` uses from `%s` can move into a new leaf unit, ' +
    'the smallest mechanical cut in this cycle.', [pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem,
    pPlan.CutEdge.FromStem, pPlan.CutEdge.ToStem]);
  RenderEdgeChoices(pPlan.Evals);
  Emit('');
  RenderDone(False);
  RenderMoves(CStepMoves);
  RenderDecisions(CStepUses);
  RenderLeafUnits(CStepCreate);
  RenderEdits(CStepEdit);
  RenderChecklist(pPlan.CycleIndex - 1);
end;

procedure TCyclePlanner.CaptureRefusals(var pPlan: TCycleFixPlan);
var
  L: TList<TRefusal>;

  procedure Add(const pKind, pSymbol, pFilePath, pReason: string; pLine: Integer);
  var
    R: TRefusal;
  begin
    R.Kind    := pKind;
    R.Symbol  := pSymbol;
    R.FilePath:= pFilePath;
    R.Reason  := pReason;
    R.Line    := pLine;
    L.Add(R);
  end;

begin
  L:= TList<TRefusal>.Create;
  try
    { the facts the playbook already prints: MANUAL items (a base class the F5
      gate refused is one, kind base-class; an allowed extraction is mechanical
      since E18 T7), interface edges the index could not resolve, and the
      per-file steps it can only describe. A symbol is named at its declaration
      line (Sym.StartLine), as the plan, outline and query name it -- not at
      Decl.First, the start of the move range, which includes its doc-comment }
    for var M in FManual do
      Add((if M.Refusal <> '' then M.Refusal else if M.Kind = mvBlocked then 'blocked-symbol' else 'manual-edit'),
        M.Sym.Name, PathOf(M.Sym.FileId), M.Reason, M.Sym.StartLine);
    { lane cyc4 (D1): a plan that would leave F2047 behind, or that its own prediction says did not cut the interface
      coupling, is no mechanical plan: it would build a rollback, or report DONE with the coupling in place }
    if FLeafCycleWhy <> '' then Add('coupling-remains', '', PathOf(FidOfStem(FComp[0])), FLeafCycleWhy, 0)
    else if pPlan.HasIntf and (FManual.Count = 0) then
      for var G in FPredicted do
        if G.HasIntf then
          Add('coupling-remains', string.Join(', ', G.Members), PathOf(FidOfStem(G.Members[0])),
            Format('after this plan `%s` would still use each other in their interfaces', [string.Join('`, `', G.Members)]), 0);
    if pPlan.HasIntf then
    begin
      for var A in FComp do
        for var B in FComp do
        begin
          if (A = B) or not FGraph.IntfEdges.ContainsKey(A + '->' + B) then Continue;
          var Resolved:= False;
          for var N in NeedsOf(FidOfStem(A)) do
            if (N.Sect = scIntf) and (N.OwnerStem = B) then Resolved:= True;
          if Resolved or IntfEntryDecided(A, B) then Continue;
          var HitLine: Integer;
          var Hit:= LexicalUseOf(A, B, scIntf, HitLine);
          Add('unresolved-edge', A + ' -> ' + B, PathOf(FidOfStem(A)),
            (if Hit = '' then 'the index could not resolve what the interface uses'
             else Format('`%s` at line %d names an interface export of %s that the index did not record: ' +
               'extractor gap', [Hit, HitLine, UnitNameOfStem(B)])), HitLine);
        end;
    end
    else if pPlan.CutEdge.FromStem = '' then
    begin
      for var Ev in pPlan.Evals do
        Add((if Ev.Refusal <> '' then Ev.Refusal else if Length(Ev.Needs) = 0 then 'unresolved-edge' else 'manual-edit'),
          Ev.FromStem + ' -> ' + Ev.ToStem, PathOf(FidOfStem(Ev.FromStem)), Ev.Why, 0);
    end
    else if pPlan.CutEdge.Recipe in [crRoutineInversion, crMemberInterface] then
    begin
      { R1 / R2 cut the edge only when the consumer drops the uses entry }
      var Still:= InversionStillUsed;
      if Still <> '' then
        Add('edge-still-used', (if FInversion.Recipe = crMemberInterface then SurfaceClassList(', ')
          else FInversion.RoutineName), PathOf(FInversion.ConsumerFid), Still, 0);
    end;
    for var Fid in pPlan.Touched do
      for var E in EditsOf(Fid) do
        if E.Kind = ekManual then
          Add((if E.Refusal <> '' then E.Refusal else 'manual-edit'), '', PathOf(Fid), E.Note, E.First);
    for var E in pPlan.DprojEdits do
      if E.Kind = ekManual then Add('manual-edit', '', FProjectFile, E.Note, E.First);
    { 152c CYC3 item 2: an include refusal is named first -- moving the text into the unit is what the user
      does next, and the plan run after it is the one that can weigh the other refusals }
    var IncFirst:= 0;
    for var I:= 0 to L.Count - 1 do
      if MatchStr(L[I].Kind, [REFUSAL_DECLARATION_IN_INCLUDE, REFUSAL_REFERENCE_IN_INCLUDE]) then
      begin
        L.Move(I, IncFirst);
        Inc(IncFirst);
      end;
    pPlan.Refusals:= L.ToArray;
  finally
    L.Free;
  end;
  pPlan.Verdict:= if Length(pPlan.Refusals) > 0 then cvRefused else cvMechanical;
end;

procedure TCyclePlanner.CapturePlan(var pPlan: TCycleFixPlan);
var
  Items : TList<TMoveItem>;
  Leaves: TList<TNewUnit>;
begin
  Items := TList<TMoveItem>.Create;
  Leaves:= TList<TNewUnit>.Create;
  try
    for var Id in FOrder do Items.Add(FItems[Id]);
    pPlan.Items:= Items.ToArray;
    for var Stem in LeafStems(udCreate) do
    begin
      var U:= Default(TNewUnit);
      U.UnitName:= FLeafName[Stem];
      U.Path    := FLeafPath[Stem];
      U.Text    := LeafUnitText(Stem);
      Leaves.Add(U);
    end;
    pPlan.NewUnits:= Leaves.ToArray;
  finally
    Leaves.Free;
    Items.Free;
  end;
  pPlan.Decisions:= FDecisions.ToArray;
  pPlan.Touched  := EditOrder;
  pPlan.Edits    := TObjectDictionary<Int64, TList<TFileEdit>>.Create([doOwnsValues]);
  for var Fid in pPlan.Touched do
    if (FProjectFid > 0) and (Fid = FProjectFid) then pPlan.DprEdits:= EditsOf(Fid)
    else
    begin
      var L:= TList<TFileEdit>.Create;
      pPlan.Edits.Add(Fid, L);
      L.AddRange(EditsOf(Fid));
    end;
  pPlan.DprojEdits    := FDprojEdits.ToArray;
  pPlan.Predicted     := FPredicted.ToArray;
  pPlan.ExpectedOutput:= ExpectedOutput(pPlan.CycleIndex - 1);
  pPlan.CutEdge       := FCutEdge;
  CaptureRefusals(pPlan);
end;

function TCyclePlanner.BuildPlan(pCycleIndex: Integer): TCycleFixPlan;
begin
  ResetCycle(FSccs[pCycleIndex - 1]);
  Result:= Default(TCycleFixPlan);
  Result.CycleIndex:= pCycleIndex;
  Result.Units     := FComp;
  Result.HasIntf   := GroupHasIntf(FComp);
  Result.Part      := if Result.HasIntf then 'A' else 'B';
  if Result.HasIntf then PlanIntfCycle
  else Result.Evals:= PlanImplCycle;
  try
    CapturePlan(Result);
  except
    Result.Release;
    raise;
  end;
end;

function TCyclePlanner.BuildView(const pPlan: TCycleFixPlan): TCyclePlanView;
const
  CMoveRecipe: array[TMoveKind] of string = ('decl', 'with-bodies', 'base', 'blocked');
  CEditKind  : array[TEditKind] of string = ('delete', 'replace', 'insert', 'manual');
  CSection   : array[TSect] of string = ('interface', 'implementation', 'implementation');
  CUseAction : array[TUsesVerdict] of string = ('keep', 'keep', 'move', 'remove');
var
  Edits  : TList<TPlanEdit>;
  Paths  : TList<string>;
  Moves  : TList<TPlanMove>;
  UseList: TList<TPlanUse>;
  Created: TList<TPlanNewUnit>;

  procedure AddEdits(const pPath: string; const pList: TArray<TFileEdit>; const pLines: TArray<string>);
  begin
    for var E in pList do
    begin
      var V:= Default(TPlanEdit);
      V.FilePath:= pPath;
      V.Kind    := CEditKind[E.Kind];
      V.First   := E.First;
      V.Last    := E.Last;
      V.NewLines:= E.NewLines;
      case E.Kind of
        ekDelete, ekReplace: V.CurrentLines:= SliceLines(pLines, OneRange(E.First, E.Last));
        ekInsertAfter      : V.AnchorText  := LineAt(pLines, E.First);
      end;
      Edits.Add(V);
    end;
  end;

begin
  Result:= Default(TCyclePlanView);
  Result.CycleIndex:= pPlan.CycleIndex;
  Result.Units     := pPlan.Units;
  Result.HasIntf   := pPlan.HasIntf;
  Result.Part      := pPlan.Part;
  Result.Mechanical:= pPlan.Verdict = cvMechanical;
  Result.Refusals  := pPlan.Refusals;
  Edits  := TList<TPlanEdit>.Create;
  Paths  := TList<string>.Create;
  Moves  := TList<TPlanMove>.Create;
  UseList:= TList<TPlanUse>.Create;
  Created:= TList<TPlanNewUnit>.Create;
  try
    for var Fid in pPlan.Touched do
    begin
      Paths.Add(PathOf(Fid));
      var Own: TList<TFileEdit>;
      if pPlan.Edits.TryGetValue(Fid, Own) then AddEdits(PathOf(Fid), Own.ToArray, GetFile(Fid).Lines)
      else if Fid = FProjectFid then AddEdits(PathOf(Fid), pPlan.DprEdits, GetFile(Fid).Lines);
    end;
    if Length(pPlan.DprojEdits) > 0 then
    begin
      Paths.Add(FProjectFile);
      { the playbook's order (RenderEdits), so a consumer applying them in list order does what a follower of the text does }
      var Sorted:= Copy(pPlan.DprojEdits);
      TArray.Sort<TFileEdit>(Sorted, TComparer<TFileEdit>.Construct(
        function(const pLeft, pRight: TFileEdit): Integer
        begin
          Result:= pRight.First - pLeft.First;
        end));
      AddEdits(FProjectFile, Sorted, ReadSourceLines(FProjectFile));
    end;
    for var It in pPlan.Items do
    begin
      var M:= Default(TPlanMove);
      M.Symbol  := It.Sym.Name;
      M.Kind    := if It.Keyword <> '' then It.Keyword else LowerCase(Copy(GetEnumName(TypeInfo(TSymbolKind), Ord(It.Sym.Kind)), Succ(Length(CKindPrefix))));
      M.Recipe  := CMoveRecipe[It.Kind];
      M.FromFile:= PathOf(It.Sym.FileId);
      M.First   := It.Decl.First;
      M.Last    := It.Decl.Last;
      var Leaf: string;
      if FLeafName.TryGetValue(It.Stem, Leaf) then M.ToUnit:= Leaf;
      Moves.Add(M);
    end;
    for var D in pPlan.Decisions do
    begin
      var U:= Default(TPlanUse);
      U.FilePath:= PathOf(D.Fid);
      U.UnitName:= UnitNameOfStem(D.PartnerStem);
      U.Section := CSection[D.Sect];
      U.Action  := CUseAction[D.Verdict];
      UseList.Add(U);
    end;
    for var N in pPlan.NewUnits do
    begin
      var V:= Default(TPlanNewUnit);
      V.UnitName:= N.UnitName;
      V.Path    := N.Path;
      V.Text    := N.Text;
      Created.Add(V);
    end;
    Result.Edits       := Edits.ToArray;
    Result.TouchedPaths:= Paths.ToArray;
    Result.Moves       := Moves.ToArray;
    Result.UseDecisions:= UseList.ToArray;
    Result.NewUnits    := Created.ToArray;
  finally
    Created.Free;
    UseList.Free;
    Moves.Free;
    Paths.Free;
    Edits.Free;
  end;
  if pPlan.HasIntf then Result.Recipe:= 'move-globals'
  else if pPlan.CutEdge.FromStem <> '' then
  begin
    Result.Edge:= pPlan.CutEdge.FromStem + '->' + pPlan.CutEdge.ToStem;
    case pPlan.CutEdge.Recipe of
      crRoutineInversion: Result.Recipe:= 'routine-inversion';
      crMemberInterface : Result.Recipe:= 'member-interface';
    else Result.Recipe:= 'move-globals';
    end;
    var Steps:= pPlan.CutEdge.Steps;
    if Steps.Recipe in [crRoutineInversion, crMemberInterface] then
    begin
      Result.InversionUnit:= InversionLeaf(Steps).UnitName;
      Result.IfaceName    := Steps.IfaceName;
      Result.CastAncestor := Steps.CastAncestor;
      for var S in Steps.Surfaces do
      begin
        Result.IfaceNames   := Result.IfaceNames + [S.IfaceName];
        Result.CastAncestors:= Result.CastAncestors + [S.CastAncestor];
      end;
      Result.PtrType      := Steps.PtrType;
      Result.PtrVar       := Steps.PtrVar;
      Result.PtrTypeDecl  := Steps.TypeDecl;
    end;
  end;
  Result.Predicted:= string.Join(#10, pPlan.ExpectedOutput);
end;

procedure TCyclePlanner.RenderPlan(const pPlan: TCycleFixPlan);
begin
  if (pPlan.CycleIndex < 1) or (pPlan.CycleIndex > FSccs.Count) or
    (string.Join(',', pPlan.Units) <> string.Join(',', FComp)) then
    raise EInvalidOpException.CreateFmt('RenderPlan: plan of cycle %d is not the planner''s current cycle',
      [pPlan.CycleIndex]);
  var CopyOnly:= IsCopyGroup(pPlan.Units);
  EmitFmt('## Cycle %d: %s%s', [pPlan.CycleIndex, string.Join(' <-> ', pPlan.Units), (if CopyOnly then CCyclePlanCopyTag else '')]);
  Emit('');
  if CopyOnly then
  begin
    { 2.2 CYCTAG2: every unit is a conditional library copy -- a cycle inside a library, no project edit breaks it }
    Emit('Every unit of this group is a conditional library copy: the cycle lives inside a library, so no edit to the');
    Emit('project can break it. No procedure is planned.');
    Emit('');
    Exit;
  end;
  if pPlan.HasIntf then RenderIntfCycle(pPlan)
  else RenderImplCycle(pPlan);
  RenderFixIt(pPlan);
end;

{ E18 T1 fix round 1: TEST SEAM, inert unless the environment variable names a
  file. With DRAGLINT_TEST_DUMP_PLAN=<path>, every plan Run builds appends one
  tab-separated line of its counts and names to <path>, so
  run_cycle_plan_split_identity.ps1 can check the plan DATA against the playbook
  TEXT rendered in the same run -- RenderPlan still prints the details from the
  planner's live state, and later tasks APPLY the plan's arrays. }
procedure TCyclePlanner.DumpPlanForTests(const pPlan: TCycleFixPlan);
const
  CDumpPlanVar = 'DRAGLINT_TEST_DUMP_PLAN';
  CVerdictText: array[TCycleVerdict] of string = ('mechanical', 'refused');
var
  Path : string;
  Kinds: TList<string>;
  Names: TList<string>;
  Files: TList<string>;
begin
  Path:= GetEnvironmentVariable(CDumpPlanVar);
  if Path = '' then Exit;
  Kinds:= TList<string>.Create;
  Names:= TList<string>.Create;
  Files:= TList<string>.Create;
  try
    for var R in pPlan.Refusals do
      if not Kinds.Contains(R.Kind) then Kinds.Add(R.Kind);
    for var U in pPlan.NewUnits do Names.Add(U.UnitName);
    var Own: TList<TFileEdit>;
    for var Fid in pPlan.Touched do
      if pPlan.Edits.TryGetValue(Fid, Own) then
        Files.Add(Format('%s:%d', [ExtractFileName(PathOf(Fid)), Own.Count]));
    TFile.AppendAllText(Path, Format('cycle=%d'#9'verdict=%s'#9'refusals=%s'#9'items=%d'#9'decisions=%d'#9 +
      'newunits=%s'#9'edits=%s'#9'dpr=%d'#9'dproj=%d'#9'predicted=%d',
      [pPlan.CycleIndex, CVerdictText[pPlan.Verdict], string.Join(',', Kinds.ToArray), Length(pPlan.Items),
       Length(pPlan.Decisions), string.Join('|', Names.ToArray), string.Join('|', Files.ToArray),
       Length(pPlan.DprEdits), Length(pPlan.DprojEdits), Length(pPlan.Predicted)]) + sLineBreak, TEncoding.ASCII);
  finally
    Files.Free;
    Names.Free;
    Kinds.Free;
  end;
end;

function TCyclePlanner.IsCopyGroup(const pUnits: TArray<string>): Boolean;
begin
  if not FCopyRead then
  begin
    FCopyUnits:= CycleCopyUnits(FStore);
    FCopyRead := True;
  end;
  Result:= IsCopyOnlyGroup(pUnits, FCopyUnits);
end;

procedure TCyclePlanner.Run;
begin
  RenderHeader;
  var CopyGroups:= 0;
  for var Comp: TArray<string> in FSccs do
    if IsCopyGroup(Comp) then Inc(CopyGroups);
  if CopyGroups > 0 then
  begin
    Emit(PlanCountLine(FSccs.Count - CopyGroups, CopyGroups));
    Emit('');
  end;
  if FSccs.Count = 0 then
  begin
    Emit('No circular unit dependencies. Nothing to do.');
    Exit;
  end;
  for var I:= 1 to FSccs.Count do
  begin
    if Assigned(FGroupHook) and FGroupHook(I, FOut) then Continue;  { hub-SCC P6 prep: R3 planned it }
    var W:= TStopwatch.StartNew;
    var Plan:= BuildPlan(I);
    PlanStage(Format('cycle %d BuildPlan total', [I]), W);
    try
      DumpPlanForTests(Plan);
      RenderPlan(Plan);
      PlanStage(Format('cycle %d RenderPlan', [I]), W);
    finally
      Plan.Release;
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  IEdgeSurfaceSource -- the index access DRagLint.Report.CycleEdge reads
  --------------------------------------------------------------------------- }

function TCyclePlanner.Store: ISymbolStore;
begin
  Result:= FStore;
end;

function TCyclePlanner.FileLines(pFid: Int64): TArray<string>;
begin
  Result:= GetFile(pFid).Lines;
end;

function TCyclePlanner.BindName(pFid: Int64; pLine: Integer; const pName: string; out pOwner: TSymbol;
  out pStem: string): Boolean;
var
  Cands: TArray<TCandidate>;
  Best : Integer;
  F    : TPlanFile;
begin
  pOwner:= Default(TSymbol);
  pStem := '';
  Cands := CandidatesFor(pName);
  if Length(Cands) = 0 then Exit(False);
  F   := GetFile(pFid);
  Best:= PickCandidate(F, SectOf(F, pLine), Cands);
  if Best = CNotFound then Exit(False);
  pOwner:= Cands[Best].Owner;
  pStem := Cands[Best].Stem;
  Result:= True;
end;

function TCyclePlanner.IsSccStem(const pStem: string): Boolean;
begin
  Result:= FMembers.ContainsKey(pStem);
end;

function TCyclePlanner.MemberAccessOf(pRefId: Int64; out pAccess: TCallEdge): Boolean;
begin
  if FAccess = nil then
  begin
    FAccess:= TDictionary<Int64, TCallEdge>.Create;
    for var E in FStore.DumpAllMemberAccesses do FAccess.AddOrSetValue(E.RefId, E);
  end;
  Result:= FAccess.TryGetValue(pRefId, pAccess);
end;

{ Lane 148 HP2B (149-CY-PERF): BuildEdgeSurface used to ask the store again for every edge of the same
  consumer -- on Loader's 78-unit group 189 Part B edges spent 94 of 146 s there. The memos below return
  what the store returns (the index does not change during a plan; GetFile and GetSym already memoize
  the same calls). }
function TCyclePlanner.CachedRefsFromFile(pFid: Int64): TArray<TReference>;
begin
  Result:= GetFile(pFid).Refs;
end;

function TCyclePlanner.CachedSymbolById(pId: Int64): TSymbol;
begin
  Result:= GetSym(pId);
end;

{ Lane 150 CY3: the names behind BindName's stems -- CandidatesFor reports StemOfFid(owner's file), the
  owner sits in the declaring symbol's file (an enum value's type too), so the set covers every file of
  the stem (any extension, as StemOfFid does), read through GetFile like the rest of the planner. }
function TCyclePlanner.CachedNamesOfStem(const pStem: string): TDictionary<string, Boolean>;
var
  Fids: TList<Int64>;
begin
  if FStemNames = nil then
  begin
    FStemNames:= TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
    FStemFids := TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
    for var Fid in FStore.GetAllFileIds do
    begin
      var Stem:= StemOfFid(Fid);
      if not FStemFids.TryGetValue(Stem, Fids) then
      begin
        Fids:= TList<Int64>.Create;
        FStemFids.Add(Stem, Fids);
      end;
      Fids.Add(Fid);
    end;
  end;
  if FStemNames.TryGetValue(pStem, Result) then Exit;
  Result:= TDictionary<string, Boolean>.Create;
  FStemNames.Add(pStem, Result);
  if FStemFids.TryGetValue(pStem, Fids) then
    for var Fid in Fids do
      for var S in GetFile(Fid).Syms do Result.AddOrSetValue(LowerCase(S.Name), True);
end;

function TCyclePlanner.CachedChildByName(pParentId: Int64; const pName: string): TSymbol;
begin
  if FChildMemo = nil then FChildMemo:= TDictionary<string, TSymbol>.Create;
  var Key:= IntToStr(pParentId) + ':' + pName;
  if FChildMemo.TryGetValue(Key, Result) then Exit;
  Result:= FStore.FindChildSymbolByName(pParentId, pName);
  FChildMemo.Add(Key, Result);
end;

{ HP2B: NeedsOf(pFid) restricted to the needs whose owner lives in pStem, in NeedsOf's order; built for
  every stem of pFid on first use (NeedsOf is itself a memo, so this never goes stale). }
function TCyclePlanner.NeedsToStem(pFid: Int64; const pStem: string): TArray<TNeed>;
var
  ByStem: TDictionary<string, TArray<TNeed>>;
begin
  if FNeedsTo = nil then FNeedsTo:= TObjectDictionary<Int64, TDictionary<string, TArray<TNeed>>>.Create([doOwnsValues]);
  if not FNeedsTo.TryGetValue(pFid, ByStem) then
  begin
    ByStem:= TDictionary<string, TArray<TNeed>>.Create;
    FNeedsTo.Add(pFid, ByStem);
    var Lists:= TObjectDictionary<string, TList<TNeed>>.Create([doOwnsValues]);
    try
      for var N in NeedsOf(pFid) do
      begin
        var L: TList<TNeed>;
        if not Lists.TryGetValue(N.OwnerStem, L) then
        begin
          L:= TList<TNeed>.Create;
          Lists.Add(N.OwnerStem, L);
        end;
        L.Add(N);
      end;
      for var P in Lists do ByStem.Add(P.Key, P.Value.ToArray);
    finally
      Lists.Free;
    end;
  end;
  if not ByStem.TryGetValue(pStem, Result) then Result:= nil;
end;

function TCyclePlanner.EdgeSurfacesOf(pCycleIndex: Integer): TArray<TEdgeSurface>;
var
  L   : TList<TEdgeSurface>;
  Used: TList<string>;
begin
  ResetCycle(FSccs[pCycleIndex - 1]);
  L:= TList<TEdgeSurface>.Create;
  try
    for var A in FComp do
      if FGraph.Adj.TryGetValue(A, Used) then
      begin
        { 150-CAUSES-SPEED (CY2 HANDOVER): every edge FROM A in one pass (BuildEdgeSurfaces), same surfaces, same order }
        var Tos: TArray<string>:= nil;
        for var B in FComp do
          if (A <> B) and Used.Contains(B) then Tos:= Tos + [B];
        L.AddRange(BuildEdgeSurfaces(Self, FidOfStem(A), Tos));
      end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

procedure RenderCyclePlaybook(const pStore: ISymbolStore; const pDbPath: string;  // dl:ok too-many-parameters@69ee -- REVIEWED 2026-11-22 SLZ-S07: too-many-parameters measured 9 parameters (max 7), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
  const pSccs: TList<TArray<string>>; const pGraph: TCycleGraph; const pOut: TStrings;
  const pLibStore: ISymbolStore; const pFixProject: string; const pGroupHook: TCycleGroupHook;
  pFixNoHubSurface: Boolean);
var
  Planner: TCyclePlanner;
begin
  Planner:= TCyclePlanner.Create(pStore, pDbPath, pSccs, pGraph, pOut, pLibStore);
  try
    Planner.FixProject:= pFixProject;
    Planner.FixNoHubSurface:= pFixNoHubSurface;
    Planner.GroupHook := pGroupHook;
    Planner.Run;
  finally
    Planner.Free;
  end;
end;

procedure VisitCyclePlans(const pStore: ISymbolStore; const pDbPath: string;
  const pSccs: TList<TArray<string>>; const pGraph: TCycleGraph;
  const pLibStore: ISymbolStore; const pVisit: TCyclePlanVisit; pOnly: Integer);
var
  Planner: TCyclePlanner;
  Lines  : TStringList;
begin
  Lines  := TStringList.Create;
  Planner:= TCyclePlanner.Create(pStore, pDbPath, pSccs, pGraph, Lines, pLibStore);
  try
    for var I:= 1 to pSccs.Count do
    begin
      if (pOnly > 0) and (I <> pOnly) then Continue;
      var Plan:= Planner.BuildPlan(I);
      try
        if not pVisit(Planner.BuildView(Plan),
          function: TArray<string>
          begin
            Lines.Clear;
            Planner.RenderPlan(Plan);
            Result:= Lines.ToStringArray;
          end) then Break;
      finally
        Plan.Release;
      end;
    end;
  finally
    Planner.Free;
    Lines.Free;
  end;
end;

procedure AddCycleFixHints(const pIn: TCycleFixHintInput; const pGroups: TJSONArray);

  function EdgeJson(const pEdge: TFixEdge; pWithChosen: Boolean): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('from', pEdge.FromUnit);
    Result.AddPair('to', pEdge.ToUnit);
    Result.AddPair('recipe', pEdge.Recipe);
    if pWithChosen then Result.AddPair('chosen', TJSONBool.Create(pEdge.Chosen));
    if pEdge.InitOrder <> '' then Result.AddPair('init_order', pEdge.InitOrder);
    if pEdge.FinalOrder <> '' then Result.AddPair('final_order', pEdge.FinalOrder);
  end;

var
  Planner: TCyclePlanner;
begin
  if pIn.Unavailable <> '' then
  begin
    for var I:= 1 to pIn.Sccs.Count do
    begin
      var Fix:= TJSONObject.Create;
      Fix.AddPair('available', TJSONBool.Create(False));
      Fix.AddPair('part', '');
      Fix.AddPair('dry_run', FixCommandText(pIn.FixProject, pIn.DbPath, I, False, pIn.FixNoHubSurface));
      Fix.AddPair('apply', FixCommandText(pIn.FixProject, pIn.DbPath, I, True, pIn.FixNoHubSurface));
      Fix.AddPair('edges', TJSONArray.Create);
      Fix.AddPair('reason', pIn.Unavailable);
      (pGroups[I - 1] as TJSONObject).AddPair('fix', Fix);
    end;
    Exit;
  end;
  Planner:= TCyclePlanner.Create(pIn.Store, pIn.DbPath, pIn.Sccs, pIn.Graph, nil, pIn.LibStore);
  try
    Planner.FixProject:= pIn.FixProject;
    Planner.FixNoHubSurface:= pIn.FixNoHubSurface;
    for var I:= 1 to pIn.Sccs.Count do
    begin
      if (pIn.Only > 0) and (I <> pIn.Only) then Continue;
      var HookFix: TJSONObject;
      if Assigned(pIn.FixHook) and pIn.FixHook(I, HookFix) then
      begin
        { lane v1511 CYC (T06): a hub-surface (R3) object names the GATED commands -- `cycles --fix --hub-surface`
          builds before and after the write and rolls back -- not the ungated `cycles --plan --hub-surface --apply` }
        if HookFix.GetValue<string>('recipe', '') = 'hub-surface' then
        begin
          HookFix.RemovePair('dry_run').Free;
          HookFix.RemovePair('apply').Free;
          HookFix.AddPair('dry_run', FixCommandText(pIn.FixProject, pIn.DbPath, I, False, False).Replace('cycles --fix ', 'cycles --fix --hub-surface '));
          HookFix.AddPair('apply', FixCommandText(pIn.FixProject, pIn.DbPath, I, True, False).Replace('cycles --fix ', 'cycles --fix --hub-surface '));
        end;
        (pGroups[I - 1] as TJSONObject).AddPair('fix', HookFix);  { hub-SCC P6 prep: no planner for this group }
        Continue;
      end;
      var Plan:= Planner.BuildPlan(I);
      try
        var H:= Planner.FixHintOf(Plan);
        var Fix:= TJSONObject.Create;
        Fix.AddPair('available', TJSONBool.Create(H.Available));
        Fix.AddPair('part', LowerCase(H.Part));
        Fix.AddPair('dry_run', H.DryRun);
        Fix.AddPair('apply', H.Apply);
        var Edges:= TJSONArray.Create;
        for var E in H.Edges do Edges.AddElement(EdgeJson(E, True));
        Fix.AddPair('edges', Edges);
        if H.HasFollowup then Fix.AddPair('followup', EdgeJson(H.Followup, False));
        Fix.AddPair('reason', H.Reason);
        (pGroups[I - 1] as TJSONObject).AddPair('fix', Fix);
      finally
        Plan.Release;
      end;
    end;
  finally
    Planner.Free;
  end;
end;

procedure AddCycleEdgeSurfaces(const pStore: ISymbolStore; const pSccs: TList<TArray<string>>;
  const pGraph: TCycleGraph; const pGroups: TJSONArray; pOnly: Integer);
var
  Planner: TCyclePlanner;
begin
  Planner:= TCyclePlanner.Create(pStore, '', pSccs, pGraph, nil);
  try
    for var I:= 1 to pSccs.Count do
    begin
      if (pOnly > 0) and (I <> pOnly) then Continue;
      var Edges:= TJSONArray.Create;
      (pGroups[I - 1] as TJSONObject).AddPair('edges', Edges);
      for var S in Planner.EdgeSurfacesOf(I) do Edges.AddElement(EdgeSurfaceToJson(S));
    end;
  finally
    Planner.Free;
  end;
end;

function BuildCycleGraph(const pStore: ISymbolStore): TCycleGraph;
var
  Fid  : Int64        ;
  Path : string       ;
  UFrom: string       ;
  UTo  : string       ;
  L    : TList<string>;
  Uo   : TUnitUse     ;
  Units: TDictionary<string, string>; { = Result.UnitFile, for the BareUsesBinding test }
begin
  Result.Adj      := TDictionary<string, TList<string>>.Create;
  Result.IntfEdges:= TDictionary<string, Boolean>.Create;
  Result.UnitFile := TDictionary<string, string>.Create;
  Result.UnitFid  := TDictionary<string, Int64>.Create;
  Units:= Result.UnitFile;
  try
    var Scopes:= ProjectUnitScopes(pStore);
    var IsUnit: TProjectUnitTest:=
      function(const pUnitLower: string): Boolean
      begin
        Result:= Units.ContainsKey(pUnitLower);
      end;
    for Fid in pStore.GetUnitFileIds do
    begin
      Path:= pStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      { indexed paths may use '/' -- normalise so ExtractFileName strips the dir }
      UFrom:= LowerCase(ChangeFileExt(ExtractFileName(StringReplace(Path, '/', '\', [rfReplaceAll])), ''));
      if UFrom = '' then Continue;
      Result.UnitFile.AddOrSetValue(UFrom, Path);
      Result.UnitFid .AddOrSetValue(UFrom, Fid );
    end;
    for Fid in pStore.GetUnitFileIds do
    begin
      Path:= pStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      UFrom:= LowerCase(ChangeFileExt(ExtractFileName(StringReplace(Path, '/', '\', [rfReplaceAll])), ''));
      if UFrom = '' then Continue;
      if not Result.Adj.TryGetValue(UFrom, L) then
      begin
        L:= TList<string>.Create;
        Result.Adj.AddOrSetValue(UFrom, L);
      end;
      for Uo in pStore.GetUnitUsesForFile(Fid) do
      begin
        UTo:= LowerCase(Uo.UnitName);
        if UTo = '' then Continue;
        { A3-b: a bare name binds as dcc binds it -- the exact project unit, else the first
          unit scope of the project (DCC_Namespace) that makes one; otherwise it is an
          external unit, taken as written (a node with no outgoing list). Dotted: as written. }
        var Mapped:= BareUsesBinding(UTo, Scopes, IsUnit);
        if (Mapped <> '') and (Mapped <> UFrom) then UTo:= Mapped;
        if not L.Contains(UTo) then L.Add(UTo);
        if Uo.Section = uusInterface then Result.IntfEdges.AddOrSetValue(UFrom + '->' + UTo, True);
      end;
    end;
  except
    on Exception do
    begin
      FreeCycleGraph(Result); { fix round 1: a raise midway must not leak the partial graph }
      raise;
    end;
  end;
end;

procedure FreeCycleGraph(var pGraph: TCycleGraph);
begin
  if pGraph.Adj <> nil then
    for var L in pGraph.Adj.Values do L.Free;
  FreeAndNil(pGraph.Adj);
  FreeAndNil(pGraph.IntfEdges);
  FreeAndNil(pGraph.UnitFile);
  FreeAndNil(pGraph.UnitFid);
end;

function ComputeSccs(const pGraph: TCycleGraph): TList<TArray<string>>;
var
  Index  : TDictionary<string, Integer>;
  Lowlink: TDictionary<string, Integer>;
  OnStack: TDictionary<string, Boolean>;
  Stack  : TList<string>               ;
  Counter: Integer                     ;
  Sccs   : TList<TArray<string>>       ;
  Done   : Boolean                     ;

  procedure StrongConnect(const AV: string);
  var
    W        : string       ;
    Comp     : TList<string>;
    Top      : string       ;
    Neighbors: TList<string>;
  begin
    Index  .AddOrSetValue(AV, Counter);
    Lowlink.AddOrSetValue(AV, Counter);
    Inc(Counter);
    Stack.Add(AV);
    OnStack.AddOrSetValue(AV, True);
    if pGraph.Adj.TryGetValue(AV, Neighbors) then
      for W in Neighbors do
      begin
        if not Index.ContainsKey(W) then
        begin
          { external/library unit -- a leaf, cannot be part of a cycle }
          if not pGraph.Adj.ContainsKey(W) then Continue;
          StrongConnect(W);
          if Lowlink[W] < Lowlink[AV] then Lowlink[AV]:= Lowlink[W];
        end
        else if (OnStack.ContainsKey(W) and OnStack[W]) and (Index[W] < Lowlink[AV]) then Lowlink[AV]:= Index[W];
      end;
    if Lowlink[AV] = Index[AV] then
    begin
      Comp:= TList<string>.Create;
      try
        repeat
          Top:= Stack.Last;
          Stack.Delete(Stack.Count - 1);
          OnStack.AddOrSetValue(Top, False);
          Comp.Add(Top);
        until Top = AV;
        if Comp.Count > 1 then Sccs.Add(Comp.ToArray);
      finally
        Comp.Free;
      end;
    end;
  end;

begin
  Sccs   := TList<TArray<string>>.Create;
  Index  := TDictionary<string, Integer>.Create;
  Lowlink:= TDictionary<string, Integer>.Create;
  OnStack:= TDictionary<string, Boolean>.Create;
  Stack  := TList<string>.Create;
  Done   := False;
  try
    Counter:= 0;
    for var K in pGraph.Adj.Keys do
      if not Index.ContainsKey(K) then StrongConnect(K);
    Done:= True;
  finally
    Stack.Free;
    OnStack.Free;
    Lowlink.Free;
    Index.Free;
    if not Done then FreeAndNil(Sccs); { a raise must not leak the caller's list }
  end;
  Result:= Sccs;
end;

function ComputeSccs(const pStore: ISymbolStore): TList<TArray<string>>;
var
  Graph: TCycleGraph;
begin
  Graph:= BuildCycleGraph(pStore);
  try
    Result:= ComputeSccs(Graph);
  finally
    FreeCycleGraph(Graph);
  end;
end;

function ComputeInterfaceSccs(const pGraph: TCycleGraph): TList<TArray<string>>;
var
  IntfOnly: TCycleGraph;
begin
  IntfOnly          := pGraph; { IntfEdges / UnitFile / UnitFid aliased, read only }
  IntfOnly.Adj      := TDictionary<string, TList<string>>.Create;
  try
    for var Pair in pGraph.Adj do
    begin
      { every unit stays a node (ComputeSccs treats a stem with no Adj key as a library leaf) }
      var Kept:= TList<string>.Create;
      IntfOnly.Adj.Add(Pair.Key, Kept);
      for var Used in Pair.Value do
        if pGraph.IntfEdges.ContainsKey(Pair.Key + '->' + Used) then Kept.Add(Used);
    end;
    Result:= ComputeSccs(IntfOnly);
  finally
    for var L in IntfOnly.Adj.Values do L.Free;
    IntfOnly.Adj.Free;
  end;
end;

initialization
  GUtf8NoBom:= TUTF8Encoding.Create(False);

finalization
  GUtf8NoBom.Free;

end.
