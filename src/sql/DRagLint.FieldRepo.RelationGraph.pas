unit DRagLint.FieldRepo.RelationGraph;

{ drag-lint 1.55 -- lane XTABLE slice X2: the relation graph and the path finder of cross-table fields (design
  docs\superpowers\specs\2026-11-26-cross-table-fields-design.md section 3.2, rulings XQ2, XQ5, XQ6). Pure: no
  repository connection, no I/O; DRagLint.FieldRepo.RelationRepo loads the graph from a repository. }

interface

uses
  System.Generics.Collections;

const
  /// <summary>Default search depth of the path finder, in steps (design 3.2, ruling XQ5 A).</summary>
  PATH_DEPTH_DEFAULT = 3;

type
  /// <summary>One N:1 step of the relation graph: a child row reaches ONE parent row (design 2.2, 3.2).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoPaths.PairText (DRagLint.CLI.RepoPaths.pas) ?, DRagLint.CLI.RepoPaths.StepJson (DRagLint.CLI.RepoPaths.pas) ?, DRagLint.CLI.RepoPaths.StepText (DRagLint.CLI.RepoPaths.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.OfferFor (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.RelationRepo.LoadRelationGraph (DRagLint.FieldRepo.RelationRepo.pas) (+21 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoPaths, DRagLint.FieldRepo.DfmReadDerived, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.RelationGraph, DRagLint.FieldRepo.RelationRepo</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrRelation = record
    /// <summary>Role name: DL_RELATIONS.RELATION_NAME, else the FK constraint name.</summary>
    Name: string;
    /// <summary>Table of the child rows.</summary>
    ChildTable: string;
    /// <summary>Table of the one parent row.</summary>
    ParentTable: string;
    /// <summary>FK, FORM or HAND (DL_RELATIONS.SOURCE).</summary>
    Source: string;
    /// <summary>The FK constraint behind an FK relation; '' for FORM / HAND.</summary>
    ConstraintName: string;
    /// <summary>The PK / UNIQUE constraint of the parent the parent columns match; '' = no key (never an edge).</summary>
    ParentKey: string;
    /// <summary>True = the stored answer of P1 B for (ChildTable, ParentTable).</summary>
    IsDefault: Boolean;
    /// <summary>Child columns, in key order.</summary>
    ChildColumns: TArray<string>;
    /// <summary>Parent columns, position for position with ChildColumns.</summary>
    ParentColumns: TArray<string>;
  end;

  /// <summary>A simple path of relations from a home table up to a target table.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.DatasetGraph (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.RelationGraph.ComparePaths (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.FindPaths (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Walk (DRagLint.FieldRepo.RelationGraph.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.RelationGraph</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrRelationPath = record
    /// <summary>The steps in order; Steps[0].ChildTable is the home table.</summary>
    Steps: TArray<TFrRelation>;
    /// <summary>The DL_FIELD_INPUTS.PATH form of the path.</summary>
    /// <returns>Relation names joined by REPO_PATH_SEPARATOR; '' for no step.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoPaths.RunPaths (DRagLint.CLI.RepoPaths.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Place (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.RelationGraph.ComparePaths (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Choose (DRagLint.FieldRepo.RelationGraph.pas)</para>
    /// <para>Calls: System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: string.Join(REPO_PATH_SEPARATOR, VNames)</para>
    /// <para>Reads: Steps</para>
    /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationPath.Tables"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Text: string;
    /// <summary>The tables the path visits.</summary>
    /// <returns>Home table first, target table last; empty for no step.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: Steps</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationPath.Text"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Tables: TArray<string>;
  end;

  /// <summary>Which rule of design 3.2 chose a path.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoPaths.pas), declaration (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.FieldRepo.RelationGraph.PathRuleName (DRagLint.FieldRepo.RelationGraph.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrPathRule = (
    /// <summary>No path within the depth.</summary>
    prNone,
    /// <summary>Rule 1: the binding already stored for the field.</summary>
    prStored,
    /// <summary>Rule 2: the path the form's own joins use.</summary>
    prForm,
    /// <summary>Rule 3: the IS_DEFAULT relations.</summary>
    prDefault,
    /// <summary>Rule 4: exactly one path.</summary>
    prSingle,
    /// <summary>Rule 5: several paths, none chosen (asked once; the answer becomes IS_DEFAULT).</summary>
    prAmbiguous);

  /// <summary>The paths between two tables and the one chosen, if any (design 3.2).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.CLI.RepoPaths.RunPaths (DRagLint.CLI.RepoPaths.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Place (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlaceSeveral (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Choose (DRagLint.FieldRepo.RelationGraph.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoPaths, DRagLint.FieldRepo.DfmReadDerived, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.RelationGraph</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrPathChoice = record
    /// <summary>Every simple path within the depth, shortest first, then by Text.</summary>
    Paths: TArray<TFrRelationPath>;
    /// <summary>The rule that decided.</summary>
    Rule: TFrPathRule;
    /// <summary>Index into Paths; -1 for prNone and prAmbiguous.</summary>
    Chosen: Integer;
  end;

  /// <summary>Reachability over every ordered table pair at one depth (design 3.2 measured check).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RelationGraph.pas) ?, DRagLint.CLI.RepoPaths.RunStats (DRagLint.CLI.RepoPaths.pas) ?, DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Stats (DRagLint.FieldRepo.RelationGraph.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoPaths, DRagLint.FieldRepo.RelationGraph</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrReachStats = record
    /// <summary>The depth counted, in steps.</summary>
    Depth: Integer;
    /// <summary>Ordered pairs (from, to), from &lt;&gt; to, with at least one path of at most Depth steps.</summary>
    Pairs: Integer;
    /// <summary>Of those, the pairs with more than one such path.</summary>
    Ambiguous: Integer;
  end;

  /// <summary>Directed graph child -&gt; parent over N:1 relations (design 3.2): nodes are tables, edges are
  /// relations whose parent side is a PK / UNIQUE key.</summary>
  /// <remarks>
  /// Table and relation names compare case-insensitively. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Q.TableRelations.TTableRelations.LoadRepository (DRagLint.Charts.Q.TableRelations.pas) ?, DRagLint.CLI.RepoPaths.RunPaths (DRagLint.CLI.RepoPaths.pas) ?, DRagLint.CLI.RepoPaths.RunStats (DRagLint.CLI.RepoPaths.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.DatasetGraph (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.RelationRepo.LoadRelationGraph (DRagLint.FieldRepo.RelationRepo.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Charts.Q.TableRelations, DRagLint.CLI.RepoPaths, DRagLint.FieldRepo.DfmReadDerived, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.RelationRepo</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrRelationGraph = class
  private
    FEdges: TObjectDictionary<string, TList<TFrRelation>>;
    FTables: TDictionary<string, string>;
    FRelationCount: Integer;
    /// <param name="pNode"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pTarget"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pDepth"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pVisited"><!-- drag-lint:auto type -->TDictionary&lt;string, Boolean&gt;</param>
    /// <param name="pStack"><!-- drag-lint:auto type -->TList&lt;TFrRelation&gt;</param>
    /// <param name="pOut"><!-- drag-lint:auto type -->TList&lt;TFrRelationPath&gt;</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.FindPaths (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Stats (DRagLint.FieldRepo.RelationGraph.pas), DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Walk (DRagLint.FieldRepo.RelationGraph.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Walk, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Remove, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.Generics.Collections.TList.ToArray, System.SysUtils.UpperCase/1</para>
    /// <para>Reads: FEdges</para>
    /// <para>Recursive</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Remove"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Walk(const pNode, pTarget: string; pDepth: Integer; pVisited: TDictionary<string, Boolean>;
      pStack: TList<TFrRelation>; pOut: TList<TFrRelationPath>);
    /// <param name="pStep"><!-- drag-lint:auto type -->const TFrRelation</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Choose (DRagLint.FieldRepo.RelationGraph.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.SameText/2, System.SysUtils.UpperCase/1</para>
    /// <para>Reads: FEdges</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Overridden(const pStep: TFrRelation): Boolean;
  public
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.DatasetGraph (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.RelationRepo.LoadRelationGraph (DRagLint.FieldRepo.RelationRepo.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TObjectDictionary.Create/2</para>
    /// <para>constructor</para>
    /// <para>Writes: FEdges, FTables</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectDictionary.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.AddRelation"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Choose"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FTables, FEdges</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.AddRelation"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Choose"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.FindPaths"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Overridden"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Adds one relation as an edge (design 3.2: a relation whose parent side has no key is never an
    /// edge).</summary>
    /// <param name="pRelation">The relation; ParentKey must name the parent's PK / UNIQUE constraint.</param>
    /// <returns>False, and nothing added, when ParentKey is '', a table name is '', or the column lists are empty
    /// or of different lengths.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.DatasetGraph (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.RelationRepo.LoadRelationGraph (DRagLint.FieldRepo.RelationRepo.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.SysUtils.UpperCase/1</para>
    /// <para>Reads: FEdges, FTables   Writes: FRelationCount</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AddRelation(const pRelation: TFrRelation): Boolean;
    /// <summary>Every simple path from pFrom up to pTo of at most pDepth steps (design 3.2 "Search").</summary>
    /// <param name="pFrom">Home table.</param>
    /// <param name="pTo">Target table; pFrom itself gives no path.</param>
    /// <param name="pDepth">Maximum steps (ruling XQ5: 3).</param>
    /// <returns>Shortest first, then by Text; two relations between the same tables (roles) are two paths.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.DatasetGraph (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlaceSeveral (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Choose (DRagLint.FieldRepo.RelationGraph.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Walk, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Create/1, System.Generics.Collections.TList.Sort/0, System.Generics.Collections.TList.ToArray, System.SysUtils.SameText/2, System.SysUtils.UpperCase/1</para>
    /// <para>Returns: nil; VOut.ToArray</para>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Walk"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Sort"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindPaths(const pFrom, pTo: string; pDepth: Integer = PATH_DEPTH_DEFAULT): TArray<TFrRelationPath>;
    /// <summary>Finds the paths and applies the choice of design 3.2, first rule that applies: 1 stored binding,
    /// 2 the form's joins, 3 IS_DEFAULT, 4 exactly one path, 5 several = ambiguous (never chosen by data).</summary>
    /// <param name="pFrom">Home table.</param>
    /// <param name="pTo">Target table.</param>
    /// <param name="pStored">The PATH already stored for the field; '' = none. Taken when it is one of the
    /// paths found.</param>
    /// <param name="pFormRelations">Relation names the form's joins match; the path taken by rule 2 is the only
    /// one whose every step is among them.</param>
    /// <param name="pDepth">Maximum steps.</param>
    /// <returns>The paths, the rule and the chosen index (-1 when none or ambiguous).</returns>
    /// <remarks>
    /// Rule 3 takes the only path whose every step IS_DEFAULT; else the only path with no step
    /// overridden (a step that is not default while another relation between the same two tables is).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoPaths.RunPaths (DRagLint.CLI.RepoPaths.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Place (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlaceSeveral (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.RelationGraph.InNames, DRagLint.FieldRepo.RelationGraph.OnlyMatch, DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.FindPaths, DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Overridden, DRagLint.FieldRepo.RelationGraph.TFrRelationPath.Text, System.SysUtils.SameText/2</para>
    /// <para>Returns: True; False</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 70 lines (full implementation)</para>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.InNames"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.OnlyMatch"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.FindPaths"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Overridden"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationPath.Text"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Choose(const pFrom, pTo, pStored: string; const pFormRelations: TArray<string>;
      pDepth: Integer = PATH_DEPTH_DEFAULT): TFrPathChoice;
    /// <summary>Counts reachable and ambiguous ordered pairs over every table (design 3.2 measured check).</summary>
    /// <param name="pDepth">Maximum steps.</param>
    /// <returns>Pairs with at least one path, and with more than one path, of at most pDepth steps.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.SetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoPaths.RunStats (DRagLint.CLI.RepoPaths.pas)</para>
    /// <para>Calls: Default, DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Walk, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator, System.Generics.Collections.TDictionary.TKeyEnumerator.GetCurrent (+11 more)</para>
    /// <para>Returns: Default(TFrReachStats)</para>
    /// <para>Reads: FEdges</para>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Walk"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetKeys"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Stats(pDepth: Integer): TFrReachStats;
    /// <summary>The tables named by any edge, sorted.</summary>
    /// <returns>Names as first added.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoPaths.RunStats (DRagLint.CLI.RepoPaths.pas)</para>
    /// <para>Calls: System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.ToArray</para>
    /// <para>Returns: FTables.Values.ToArray</para>
    /// <para>Reads: FTables</para>
    /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.ToArray"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.AddRelation"/>
    /// <seealso cref="DRagLint.FieldRepo.RelationGraph.TFrRelationGraph.Choose"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Tables: TArray<string>;
    /// <summary>Every edge added (design 3.2), e.g. to copy the graph and add a form's offered relations to the copy
    /// only (X3: an offered FORM relation is no edge for other forms until it is stored, ruling XQ6).</summary>
    /// <returns>The relations sorted by name (case-insensitive).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.TableRelations.TTableRelations.LoadRepository (DRagLint.Charts.Q.TableRelations.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.LoadCrossTable (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
    /// <para>Calls: System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext, System.Generics.Collections.TList.ToArray, System.SysUtils.CompareText/2</para>
    /// <para>Reads: FEdges</para>
    /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Relations: TArray<TFrRelation>;
    /// <summary>Number of edges added.</summary>
    property RelationCount: Integer read FRelationCount;
  end;

/// <summary>The default input alias of a target table (ruling XQ2 A): the table name for the first path a field
/// uses to reach it, `TABLE_n` for the n-th.</summary>
/// <param name="pTarget">Target table.</param>
/// <param name="pOrdinal">1 for the first path, 2 for the second, ...</param>
/// <returns>pTarget, or pTarget + '_' + pOrdinal when pOrdinal &gt; 1.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPaths.RunPaths (DRagLint.CLI.RepoPaths.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Place (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlaceSeveral (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Calls: System.SysUtils.IntToStr/1</para>
/// <para>Returns: if pOrdinal &gt; 1 then pTarget + '_' + IntToStr(pOrdinal)</para>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DefaultInputAlias(const pTarget: string; pOrdinal: Integer): string;

/// <summary>Lower-case name of a rule, as `repo paths` prints it.</summary>
/// <param name="pRule">The rule.</param>
/// <returns>none, stored, form, default, single or ambiguous.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPaths.RunPaths (DRagLint.CLI.RepoPaths.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Place (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlaceSeveral (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Returns: RULE_NAMES[pRule]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PathRuleName(pRule: TFrPathRule): string;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- repo_path_separator is the one path-text separator the schema facts use; the unit has no other need of the schema unit

const
  NO_CHOICE = -1;
  RULE_NAMES: array[TFrPathRule] of string = ('none', 'stored', 'form', 'default', 'single', 'ambiguous');

function TFrRelationPath.Text: string;
var
  VNames: TArray<string>;
  VI: Integer;
begin
  SetLength(VNames, Length(Steps));
  for VI := 0 to High(Steps) do
    VNames[VI] := Steps[VI].Name;
  Result := string.Join(REPO_PATH_SEPARATOR, VNames);
end;

function TFrRelationPath.Tables: TArray<string>;
var
  VStep: TFrRelation;
begin
  Result := nil;
  if Length(Steps) = 0 then
    Exit;
  Result := [Steps[0].ChildTable];
  for VStep in Steps do
    Result := Result + [VStep.ParentTable];
end;

function DefaultInputAlias(const pTarget: string; pOrdinal: Integer): string;
begin
  Result := if pOrdinal > 1 then pTarget + '_' + IntToStr(pOrdinal) else pTarget;
end;

function PathRuleName(pRule: TFrPathRule): string;
begin
  Result := RULE_NAMES[pRule];
end;

constructor TFrRelationGraph.Create;
begin
  inherited Create;
  FEdges := TObjectDictionary<string, TList<TFrRelation>>.Create([doOwnsValues]);
  FTables := TDictionary<string, string>.Create;
end;

destructor TFrRelationGraph.Destroy;
begin
  FTables.Free;
  FEdges.Free;
  inherited Destroy;
end;

function TFrRelationGraph.AddRelation(const pRelation: TFrRelation): Boolean;
var
  VList: TList<TFrRelation>;
  VKey: string;
begin
  Result := (pRelation.ParentKey <> '') and (pRelation.ChildTable <> '') and (pRelation.ParentTable <> '') and
    (Length(pRelation.ChildColumns) > 0) and (Length(pRelation.ChildColumns) = Length(pRelation.ParentColumns));
  if not Result then
    Exit;
  VKey := UpperCase(pRelation.ChildTable);
  if not FEdges.TryGetValue(VKey, VList) then
  begin
    VList := TList<TFrRelation>.Create;
    FEdges.Add(VKey, VList);
  end;
  VList.Add(pRelation);
  if not FTables.ContainsKey(VKey) then
    FTables.Add(VKey, pRelation.ChildTable);
  if not FTables.ContainsKey(UpperCase(pRelation.ParentTable)) then
    FTables.Add(UpperCase(pRelation.ParentTable), pRelation.ParentTable);
  Inc(FRelationCount);
end;

procedure TFrRelationGraph.Walk(const pNode, pTarget: string; pDepth: Integer;
  pVisited: TDictionary<string, Boolean>; pStack: TList<TFrRelation>; pOut: TList<TFrRelationPath>);
var
  VList: TList<TFrRelation>;
  VEdge: TFrRelation;
  VParent: string;
  VPath: TFrRelationPath;
begin
  if (pDepth <= 0) or not FEdges.TryGetValue(pNode, VList) then
    Exit;
  for VEdge in VList do
  begin
    VParent := UpperCase(VEdge.ParentTable);
    if pVisited.ContainsKey(VParent) then
      Continue;
    pStack.Add(VEdge);
    try
      if (pTarget = '') or (VParent = pTarget) then
      begin
        VPath.Steps := pStack.ToArray;
        pOut.Add(VPath);
      end;
      if VParent <> pTarget then
      begin
        pVisited.Add(VParent, True);
        try
          Walk(VParent, pTarget, pDepth - 1, pVisited, pStack, pOut);
        finally
          pVisited.Remove(VParent);
        end;
      end;
    finally
      pStack.Delete(pStack.Count - 1);
    end;
  end;
end;

function ComparePaths(const pLeft, pRight: TFrRelationPath): Integer;
begin
  Result := Length(pLeft.Steps) - Length(pRight.Steps);
  if Result = 0 then
    Result := CompareText(pLeft.Text, pRight.Text);
end;

function TFrRelationGraph.FindPaths(const pFrom, pTo: string; pDepth: Integer): TArray<TFrRelationPath>;
var
  VVisited: TDictionary<string, Boolean>;
  VStack: TList<TFrRelation>;
  VOut: TList<TFrRelationPath>;
begin
  Result := nil;
  if (pTo = '') or SameText(pFrom, pTo) then
    Exit;
  VVisited := TDictionary<string, Boolean>.Create;
  VStack := TList<TFrRelation>.Create;
  VOut := TList<TFrRelationPath>.Create(TComparer<TFrRelationPath>.Construct(ComparePaths));
  try
    VVisited.Add(UpperCase(pFrom), True);
    Walk(UpperCase(pFrom), UpperCase(pTo), pDepth, VVisited, VStack, VOut);
    VOut.Sort;
    Result := VOut.ToArray;
  finally
    VOut.Free;
    VStack.Free;
    VVisited.Free;
  end;
end;

function InNames(const pName: string; const pNames: TArray<string>): Boolean;
var
  VName: string;
begin
  Result := False;
  for VName in pNames do
    if SameText(VName, pName) then
      Exit(True);
end;

function OnlyMatch(const pPaths: TArray<TFrRelationPath>; const pTest: TFunc<TFrRelationPath, Boolean>): Integer;
var
  VI: Integer;
begin
  Result := NO_CHOICE;
  for VI := 0 to High(pPaths) do
    if pTest(pPaths[VI]) then
    begin
      if Result <> NO_CHOICE then
        Exit(NO_CHOICE);
      Result := VI;
    end;
end;

function TFrRelationGraph.Overridden(const pStep: TFrRelation): Boolean;
var
  VOther: TFrRelation;
begin
  Result := False;
  if pStep.IsDefault then
    Exit;
  for VOther in FEdges[UpperCase(pStep.ChildTable)] do
    if VOther.IsDefault and SameText(VOther.ParentTable, pStep.ParentTable) then
      Exit(True);
end;

function TFrRelationGraph.Choose(const pFrom, pTo, pStored: string; const pFormRelations: TArray<string>;
  pDepth: Integer): TFrPathChoice;

var

  VIndex: Integer;
begin
  Result.Paths := FindPaths(pFrom, pTo, pDepth);
  Result.Rule := prNone;
  Result.Chosen := NO_CHOICE;
  if Length(Result.Paths) = 0 then
    Exit;
  Result.Rule := prStored;
  VIndex := NO_CHOICE;
  if pStored <> '' then
    VIndex := OnlyMatch(Result.Paths,
      function(pPath: TFrRelationPath): Boolean
      begin
        Result := SameText(pPath.Text, pStored);
      end);
  if (VIndex = NO_CHOICE) and (Length(pFormRelations) > 0) then
  begin
    Result.Rule := prForm;
    VIndex := OnlyMatch(Result.Paths,
      function(pPath: TFrRelationPath): Boolean
      var
        VStep: TFrRelation;
      begin
        Result := True;
        for VStep in pPath.Steps do
          if not InNames(VStep.Name, pFormRelations) then
            Exit(False);
      end);
  end;
  if (VIndex = NO_CHOICE) and (Length(Result.Paths) > 1) then
  begin
    Result.Rule := prDefault;
    VIndex := OnlyMatch(Result.Paths,
      function(pPath: TFrRelationPath): Boolean
      var
        VStep: TFrRelation;
      begin
        Result := True;
        for VStep in pPath.Steps do
          if not VStep.IsDefault then
            Exit(False);
      end);
    if VIndex = NO_CHOICE then
      VIndex := OnlyMatch(Result.Paths,
        function(pPath: TFrRelationPath): Boolean
        var
          VStep: TFrRelation;
        begin
          Result := True;
          for VStep in pPath.Steps do
            if Overridden(VStep) then
              Exit(False);
        end);
  end;
  if VIndex = NO_CHOICE then
  begin
    if Length(Result.Paths) = 1 then
    begin
      Result.Rule := prSingle;
      VIndex := 0;
    end
    else
      Result.Rule := prAmbiguous;
  end;
  Result.Chosen := VIndex;
end;

function TFrRelationGraph.Stats(pDepth: Integer): TFrReachStats;
var
  VTable: string;
  VCounts: TDictionary<string, Integer>;
  VVisited: TDictionary<string, Boolean>;
  VStack: TList<TFrRelation>;
  VOut: TList<TFrRelationPath>;
  VPath: TFrRelationPath;
  VTarget: string;
  VCount: Integer;
begin
  Result := Default(TFrReachStats);
  Result.Depth := pDepth;
  VVisited := TDictionary<string, Boolean>.Create;
  VStack := TList<TFrRelation>.Create;
  VOut := TList<TFrRelationPath>.Create;
  VCounts := TDictionary<string, Integer>.Create;
  try
    for VTable in FEdges.Keys do
    begin
      VOut.Clear;
      VCounts.Clear;
      VVisited.Clear;
      VVisited.Add(VTable, True);
      Walk(VTable, '', pDepth, VVisited, VStack, VOut);
      for VPath in VOut do
      begin
        VTarget := UpperCase(VPath.Steps[High(VPath.Steps)].ParentTable);
        if VCounts.TryGetValue(VTarget, VCount) then
          VCounts[VTarget] := VCount + 1
        else
          VCounts.Add(VTarget, 1);
      end;
      for VCount in VCounts.Values do
      begin
        Inc(Result.Pairs);
        if VCount > 1 then
          Inc(Result.Ambiguous);
      end;
    end;
  finally
    VCounts.Free;
    VOut.Free;
    VStack.Free;
    VVisited.Free;
  end;
end;

function TFrRelationGraph.Tables: TArray<string>;
begin
  Result := FTables.Values.ToArray;
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

function TFrRelationGraph.Relations: TArray<TFrRelation>;
var
  VList: TList<TFrRelation>;
begin
  Result := nil;
  for VList in FEdges.Values do
    Result := Result + VList.ToArray;
  TArray.Sort<TFrRelation>(Result, TComparer<TFrRelation>.Construct(
    function(const pLeft, pRight: TFrRelation): Integer
    begin
      Result := CompareText(pLeft.Name, pRight.Name);
    end));
end;

end.
