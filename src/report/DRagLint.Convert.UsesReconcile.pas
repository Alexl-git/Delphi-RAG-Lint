unit DRagLint.Convert.UsesReconcile;

{
  C9 (1.27.0): convert-apply's USES RECONCILIATION.

  The editor writes unit rules atomically -- every conversion appends
  '#unuse <From unit>' + '#use <To unit>' -- and leaves "is the unit still
  needed, is it already there" to the engine. This unit answers those
  questions for ONE unit, from a RE-INDEX OF THE CONVERTED OUTPUT (owner ruling
  3, 2026-10-06): the converted .pas and .dfm text are run through the
  indexer's own extractor (IParser.Parse -- TDelphi13Parser / TDFMParser, the
  rows `index` would store) IN MEMORY. No database is written, so the dry run
  shows the same plan --apply writes, and the uses edits stay ordinary plan
  edits in convert-apply's single all-or-nothing write.

  THE VERDICTS (owner rulings 2026-10-06):
    * WATCH LIST. A unit a #unuse / #useswap names is KEPT only while a
      component the converted .dfm streams has a class declared in it. A need
      from .pas code alone does NOT keep it (ruling 1: EDBEngineError, Session,
      a 'var T: TTable' are not valid in the target application; the compile
      errors are the signal) -- the unit is removed and the references left
      dangling are reported on the remove row.
    * A watched unit no --db knows is KEPT (Q3), with a warning.
    * NEW NAMES. A bare name the converted .pas references that the original
      did not (a cast template's routine or enum value), that the unit does not
      declare and that no unit in the post-plan uses (nor System / SysInit)
      declares, gets its declaring unit added -- interface uses when it is
      referenced above 'implementation'. A name two units declare is REPORTED
      (ambiguous) and never picked.
    * Fail-safe is KEEP: a re-index that fails keeps every watched unit and
      adds nothing ('degraded').
}

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Convert.Rules,
  DRagLint.Convert.UnitRules;

const
  /// <summary>uses[].reason of a `kept` row whose unit a .dfm component needs.</summary>
  KEEP_REASON_DFM        = 'still needed by the .dfm';
  /// <summary>uses[].reason of a `kept` row whose unit no --db indexes (Q3).</summary>
  KEEP_REASON_UNVERIFIED = 'no --db indexes this unit';
  /// <summary>uses[].reason of a `kept` row when the re-index failed.</summary>
  KEEP_REASON_DEGRADED   = 're-index of the converted output failed';
  /// <summary>uses_unresolved[].reason: two or more units declare the name.</summary>
  UNRESOLVED_AMBIGUOUS   = 'ambiguous';
  /// <summary>uses_unresolved[].reason: no --db declares the name.</summary>
  UNRESOLVED_NOT_FOUND   = 'not-found';
  /// <summary>needed_by / TUsesNeed.Section of a .dfm component.</summary>
  NEED_SECTION_DFM       = 'dfm';
  /// <summary>How many needed_by entries a row carries at most.</summary>
  NEEDED_BY_MAX          = 5;

type
  /// <summary>One unit that declares a name, and the --db it was found in.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.ConvertApplyJson.EmitApplyJson (DRagLint.CLI.ConvertApplyJson.pas) ?, DRagLint.CLI.ConvertApplyJson.PrintApplyReport (DRagLint.CLI.ConvertApplyJson.pas) ?, DRagLint.Convert.Apply.BuildApplyPlan.PickTieCandidate (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.UsesReconcile.TUsesUnitIndex.DeclaringUnits (DRagLint.Convert.UsesReconcile.pas) (+10 more)</para>
  /// <para>Used in units: DRagLint.CLI.ConvertApplyJson, DRagLint.Convert.Apply, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesCandidate = record
    UnitName: string;
    Db      : string;
  end;

  /// <summary>A name the conversion introduced whose unit was NOT added
  /// (apply/1 uses_unresolved[]).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.Apply.pas) ?, DRagLint.CLI.ConvertApplyJson.EmitApplyJson (DRagLint.CLI.ConvertApplyJson.pas) ?, DRagLint.CLI.ConvertApplyJson.PrintApplyReport (DRagLint.CLI.ConvertApplyJson.pas) ?, DRagLint.Convert.Apply.BuildApplyPlan.ReportTie (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.TReconciler.PlanNewNames (DRagLint.Convert.UsesReconcile.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.ConvertApplyJson, DRagLint.Convert.Apply, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesUnresolved = record
    Name      : string;
    Line      : Integer;
    Section   : string;
    Reason    : string;   { UNRESOLVED_AMBIGUOUS / UNRESOLVED_NOT_FOUND }
    Candidates: TArray<TUsesCandidate>;
  end;

  /// <summary>The indexed unit set of a run's --db stores, with the
  /// declaring-unit lookups the reconciler makes. One per convert-apply run,
  /// shared by every unit of a batch.</summary>
  /// <remarks>
  /// Not thread-safe. Unit names are the indexed .pas files' base
  /// names ('Bde.DBTables'). Built lazily on first use: one files-table read
  /// per store.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.Apply.pas) ?, declaration (DRagLint.Convert.UsesReconcile.pas) ?, DRagLint.Convert.Apply.TConvertTreeCache.UnitIndex (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.ReconcileUses (DRagLint.Convert.UsesReconcile.pas) ?, DRagLint.Convert.UsesReconcile.TReconciler.Create (DRagLint.Convert.UsesReconcile.pas) ?</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesUnitIndex = class
  private
    FStores   : TArray<ISymbolStore>;
    FDbs      : TArray<string>;
    FBuilt    : Boolean;
    FStems    : TDictionary<string, string>;            { lower stem -> stem }
    FByTail   : TObjectDictionary<string, TList<string>>; { lower last segment -> stems }
    FDeclMemo : TDictionary<string, TArray<TUsesCandidate>>;
    FPathMemo : TDictionary<string, string>;
    FLevelMemo: TDictionary<string, Boolean>;
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.IsKnown (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Resolve (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TUsesUnitIndex.SameUnit (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.SysUtils.ExtractFileExt, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.LastIndexOf/1, System.SysUtils.TStringHelper.Substring/1</para>
    /// <para>Reads: FBuilt, FStores, FStems, FByTail   Writes: FBuilt</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Build;
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed:
    /// TPath.GetFileNameWithoutExtension(FStores[AStore].GetFilePath(AFileId)).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.DeclaringUnits (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TUsesUnitIndex.ExportSymbol (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IntToStr/1</para>
    /// <para>Reads: FPathMemo, FStores</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StemOf(AStore: Integer; AFileId: Int64): string;
    /// <summary><!-- drag-lint:auto sum -->A7-7: ASym is declared AT UNIT LEVEL -- its
    /// parent is the unit, or (an unscoped enum value) a unit-level enum. A class-level
    /// const / var / nested type is a MEMBER, not a declarer a uses entry can bring into
    /// scope. A symbol with no readable parent counts as unit level (the 1.27.0 answer).</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True; AtUnitLevel(AStore,
    /// Parent); False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TUsesUnitIndex.DeclaringUnits (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.Format/2</para>
    /// <para>Reads: FLevelMemo, FStores</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AtUnitLevel(AStore: Integer; const ASym: TSymbol): Boolean;
  public
    /// <summary>Wraps the run's stores.</summary>
    /// <param name="AStores">The --db stores, in --db order. Not owned.</param>
    /// <param name="ADbs">Their paths, index-aligned (may be shorter: '' then).</param>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.Apply.TConvertTreeCache.UnitIndex (DRagLint.Convert.Apply.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TObjectDictionary.Create/2</para>
    /// <para>constructor</para>
    /// <para>Writes: FStores, FDbs, FStems, FByTail, FDeclMemo, FPathMemo, FLevelMemo</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectDictionary.Create"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.DeclaringUnits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStores: TArray<ISymbolStore>; const ADbs: TArray<string>);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FLevelMemo, FPathMemo, FDeclMemo, FByTail, FStems</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Create"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.DeclaringUnits"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.ExportNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The indexed unit a uses spelling names, or '' when none or
    /// more than one alias matches.</summary>
    /// <param name="AName">A uses entry or rule spelling ('DBTables').</param>
    /// <returns>The indexed stem ('Bde.DBTables'), or ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TReconciler.HelperProvided (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TReconciler.PlanDangling (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TUsesUnitIndex.IsKnown (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.GetItem, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.LastIndexOf/1, System.SysUtils.TStringHelper.Substring/1</para>
    /// <para>Returns: ''; L[0]</para>
    /// <para>Reads: FStems, FByTail</para>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Resolve(const AName: string): string;
    /// <summary>True when some --db indexes the unit AName names (exactly or
    /// as a scope alias).</summary>
    /// <param name="AName">A uses entry spelling.</param>
    /// <returns>True when known.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TReconciler.DecideWatch (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build, DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Resolve, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
    /// <para>Returns: Resolve(AName) &lt;&gt; ''; FByTail.TryGetValue(LowerCase(Trim(AName)), L) and (L.Count &gt; 0)</para>
    /// <para>Reads: FByTail</para>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Resolve"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsKnown(const AName: string): Boolean;
    /// <summary>C9 R9: two spellings name one unit -- equal, or one is
    /// '&lt;scope&gt;.&lt;other&gt;' and they are not two distinct indexed units.</summary>
    /// <param name="A">One spelling.</param>
    /// <param name="B">The other.</param>
    /// <returns>True when they are the same unit.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.Apply.BuildApplyPlan.BuildToTypeAdd (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.BuildApplyPlan.PickTieCandidate (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.BuildApplyPlan.PickTieCandidate.Choose (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.DemoteOnlySkips (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas) (+11 more)</para>
    /// <para>Calls: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build, System.Generics.Collections.TDictionary.ContainsKey, System.StrUtils.EndsStr, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
    /// <para>Returns: not (FStems.ContainsKey(Short) and FStems.ContainsKey(Long))</para>
    /// <para>Reads: FStems</para>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.Build"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.StrUtils.EndsStr"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SameUnit(const A, B: string): Boolean;
    /// <summary>The distinct units that declare AName at unit level (its
    /// parent is the unit, or a unit-level enum for an enum value -- never a
    /// class / record member) and visibly (not in an implementation section),
    /// across every store.</summary>
    /// <param name="AName">A bare identifier.</param>
    /// <param name="AClassesOnly">True: class/interface/record declarations only.</param>
    /// <returns>Candidates in store order; memoised.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.Apply.BuildApplyPlan.PlanUsesAdditions (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.TReconciler.ComponentUnits (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TReconciler.PlanDangling (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TReconciler.PlanNewNames (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: Default, DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel, DRagLint.Convert.UsesReconcile.TUsesUnitIndex.StemOf, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.SysUtils.BoolToStr, System.SysUtils.ExtractFileExt, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 33 lines (full implementation)</para>
    /// <para>Reads: FDeclMemo, FStores, FDbs</para>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.StemOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DeclaringUnits(const AName: string; AClassesOnly: Boolean): TArray<TUsesCandidate>;
    /// <summary>The lowercase names unit AUnit exports: its interface-level
    /// declarations, unscoped enum values, and (AHelpers) its type-helper
    /// members.</summary>
    /// <param name="AUnit">An indexed stem.</param>
    /// <param name="AHelpers">True for the helper-member half only.</param>
    /// <returns>The names (a new array per call).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TReconciler.HelperProvided (DRagLint.Convert.UsesReconcile.pas), DRagLint.Convert.UsesReconcile.TReconciler.PlanDangling (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, DRagLint.Core.Interfaces.ISymbolStore.FindHelperMemberNamesInUnit, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Substring/2</para>
    /// <para>Reads: FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindHelperMemberNamesInUnit"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ExportNames(const AUnit: string; AHelpers: Boolean): TArray<string>;
    /// <summary>The symbol named AName that unit AUnit declares, and the type
    /// it is a member of when it is one (a type-helper member).</summary>
    /// <param name="AUnit">An indexed stem.</param>
    /// <param name="AName">The name, as ExportNames returned it.</param>
    /// <param name="ASym">The first such symbol in store order.</param>
    /// <param name="AParent">Its class / record parent's name, else ''.</param>
    /// <returns>False when no store holds such a symbol.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TReconciler.PlanDangling (DRagLint.Convert.UsesReconcile.pas)</para>
    /// <para>Calls: Default, DRagLint.Convert.UsesReconcile.TUsesUnitIndex.StemOf, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, System.SysUtils.SameText/2</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: FStores</para>
    /// <para>Mutates: ASym (out), AParent (out)</para>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.StemOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ExportSymbol(const AUnit, AName: string; out ASym: TSymbol; out AParent: string): Boolean;
  end;

  /// <summary>What ReconcileUses needs to know about one unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UsesReconcile.pas) ?, DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.ReconcileUses (DRagLint.Convert.UsesReconcile.pas) ?, DRagLint.Convert.UsesReconcile.TReconciler.Create (DRagLint.Convert.UsesReconcile.pas) ?</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesReconcileInput = record
    UnitPas     : string;              { the unit's path }
    OrigPas     : string;              { its text as read from disk }
    ConvPas     : string;              { its text after every non-uses plan edit }
    ConvDfm     : string;              { the sibling .dfm after the plan; '' when none }
    Rules       : TConversionRuleSet;  { the book }
    ExtraAdds   : TArray<string>;      { units the #convert surface adds (To types) }
    HandledNames: TArray<string>;      { names the #convert surface resolves itself (To types) }
    /// <summary>C9 A7-9: the units of ExtraAdds the planner puts in (or moves
    /// to) the INTERFACE uses -- a To type whose retyped field is declared
    /// there. Decides which post-plan units an interface reference can see.</summary>
    InterfaceAdds: TArray<string>;
  end;

  /// <summary>One name a REMOVED unit exports that the converted .pas still
  /// references -- the same verdict as a remove row's needed_by, uncapped and
  /// with every line (apply/1 pas_uses[] status global-dangling, 1.27.0).</summary>
  /// <remarks>
  /// Lines are 1-based lines of the converted text, which differs
  /// from the unit as read by in-line edits only, so they are the unit's own
  /// lines; sorted, distinct. Kind is the declaring symbol's kind when the
  /// index holds it (KindKnown). DeclaredIn is the helper type of a
  /// type-helper member, '' for a unit-level name.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.Apply.pas) ?, declaration (DRagLint.Convert.UsesReconcile.pas) ?, DRagLint.Convert.Apply.DanglingPasUses (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.UsesReconcile.TReconciler.PlanDangling (DRagLint.Convert.UsesReconcile.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesDangling = record
    UnitName  : string;           { the removed uses entry, as spelled }
    DeclUnit  : string;           { the indexed unit that declares Name }
    Name      : string;
    Kind      : TSymbolKind;
    KindKnown : Boolean;
    DeclaredIn: string;
    Lines     : TArray<Integer>;
  end;

  /// <summary>ReconcileUses' answer.</summary>
  /// <remarks>
  /// Status is 'on' or 'degraded' (Detail says why). Needs goes to
  /// PlanUnitRules; Unresolved to apply/1 uses_unresolved[]. Dangling is the
  /// uncapped form of Needs.Dangling (empty when degraded).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.UsesReconcile.pas) ?, DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.UsesReconcile.ReconcileUses (DRagLint.Convert.UsesReconcile.pas) ?, DRagLint.Convert.UsesReconcile.TReconciler.Run (DRagLint.Convert.UsesReconcile.pas)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Convert.UsesReconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesReconcileResult = record
    Status    : string;
    Detail    : string;
    Needs     : TUsesNeeds;
    Unresolved: TArray<TUsesUnresolved>;
    Dangling  : TArray<TUsesDangling>;
  end;

/// <summary>Reconciles one unit's uses clauses against the re-indexed
/// converted output (see the unit header for the verdicts).</summary>
/// <param name="AIndex">The run's unit index. Not owned.</param>
/// <param name="AIn">The unit, its original and converted text, the book.</param>
/// <returns>The verdicts; never raises (a failure is Status 'degraded').</returns>
/// <remarks>
/// Reads the stores only; writes nothing. Pinned by
/// tests\autotest\run_convert_apply_uses_reconcile.ps1.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.ReconcileUnitUses (DRagLint.Convert.Apply.pas)</para>
/// <para>Calls: DRagLint.Convert.UsesReconcile.TReconciler.Create, DRagLint.Convert.UsesReconcile.TReconciler.Run</para>
/// <para>Returns: R.Run</para>
/// <seealso cref="DRagLint.Convert.UsesReconcile.TReconciler.Create"/>
/// <seealso cref="DRagLint.Convert.UsesReconcile.TReconciler.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReconcileUses(AIndex: TUsesUnitIndex; const AIn: TUsesReconcileInput): TUsesReconcileResult;

/// <summary>Runs the indexer's extractor over text in memory -- the rows
/// `index` would store for it, written nowhere.</summary>
/// <param name="APath">The file's path; its extension picks the parser
/// (.dfm -> TDFMParser, else TDelphi13Parser with usage refs).</param>
/// <param name="AText">The text to parse.</param>
/// <returns>The parse result.</returns>
/// <remarks>
/// A parser failure propagates; ReconcileUses turns it into 'degraded'.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.UsesReconcile.TReconciler.Reconcile (DRagLint.Convert.UsesReconcile.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.IParser.Parse, DRagLint.Parser.Delphi13.TDelphi13Parser.Create, DRagLint.Parser.DFM.TDFMParser.Create, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: Parser.Parse(TEncoding.UTF8.GetBytes(AText), APath)</para>
/// <seealso cref="DRagLint.Core.Interfaces.IParser.Parse"/>
/// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.Create"/>
/// <seealso cref="DRagLint.Parser.DFM.TDFMParser.Create"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReindexText(const APath, AText: string): TParseResult;

/// <summary>The 1-based character column of an index (tree-sitter) column in
/// ALine.</summary>
/// <param name="ALine">The source line as read (a Delphi string).</param>
/// <param name="AByteCol">A 1-based column as the index stores it for a .pas file. Until 1.52 that was UTF-8
/// BYTES; since 1.52 EXTGAPS2 it is already a CHARACTER column, so only the end clamp applies.</param>
/// <returns>The 1-based character column in ALine; a column past the line's
/// end maps to Length(ALine) + 1.</returns>
/// <remarks>
/// Pure. Shared by the uses reconciliation and convert-apply's
/// access-site rewrites (C9 lesson: a CP1252 character in a string before a
/// reference shifted every splice on its line).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.BuildApplyPlan.PlanAccessSites (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.ClassifyValueCastSite (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.FindMemberAccessSites (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.PlanMigrateSites.PlanSite (DRagLint.Convert.Apply.pas), DRagLint.Convert.UsesReconcile.TReconciler.CollectNames (DRagLint.Convert.UsesReconcile.pas)</para>
/// <para>Calls: System.Math.EnsureRange/3</para>
/// <para>Returns: EnsureRange(AByteCol, 1, Length(ALine) + 1)</para>
/// <seealso cref="System.Math.EnsureRange"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CharColumn(const ALine: string; AByteCol: Integer): Integer;

implementation

uses
  System.StrUtils,
  System.Math,
  System.IOUtils,
  System.Generics.Defaults,
  DRagLint.Parser.Delphi13,
  DRagLint.Parser.DFM;

const
  SECTION_INTF = 'interface';
  SECTION_IMPL = 'implementation';
  IMPLICIT_UNITS: array[0..1] of string = ('System', 'SysInit');
  STATUS_ON       = 'on';
  STATUS_DEGRADED = 'degraded';

{ ---- TUsesUnitIndex ---------------------------------------------------------- }

constructor TUsesUnitIndex.Create(const AStores: TArray<ISymbolStore>; const ADbs: TArray<string>);
begin
  inherited Create;
  FStores  := AStores;
  FDbs     := ADbs;
  FStems   := TDictionary<string, string>.Create;
  FByTail  := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  FDeclMemo:= TDictionary<string, TArray<TUsesCandidate>>.Create;
  FPathMemo:= TDictionary<string, string>.Create;
  FLevelMemo:= TDictionary<string, Boolean>.Create;
end;

destructor TUsesUnitIndex.Destroy;
begin
  FLevelMemo.Free;
  FPathMemo.Free;
  FDeclMemo.Free;
  FByTail.Free;
  FStems.Free;
  inherited Destroy;
end;

procedure TUsesUnitIndex.Build;
var
  Stem, Tail: string;
  L         : TList<string>;
begin
  if FBuilt then Exit;
  FBuilt:= True;
  for var St: ISymbolStore in FStores do
    for var Id: Int64 in St.GetUnitFileIds do
    begin
      var Path: string:= St.GetFilePath(Id);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      Stem:= TPath.GetFileNameWithoutExtension(Path);
      if FStems.ContainsKey(LowerCase(Stem)) then Continue;
      FStems.Add(LowerCase(Stem), Stem);
      Tail:= LowerCase(Stem);
      if Tail.Contains('.') then Tail:= Tail.Substring(Tail.LastIndexOf('.') + 1);
      if not FByTail.TryGetValue(Tail, L) then
      begin
        L:= TList<string>.Create;
        FByTail.Add(Tail, L);
      end;
      L.Add(Stem);
    end;
end;

function TUsesUnitIndex.Resolve(const AName: string): string;
var
  L   : TList<string>;
  Low : string;
begin
  Build;
  Low:= LowerCase(Trim(AName));
  if FStems.TryGetValue(Low, Result) then Exit;
  Result:= '';
  if Low.Contains('.') then
  begin
    { 'Bde.DBTables' written, 'DBTables' indexed }
    var Tail: string:= Low.Substring(Low.LastIndexOf('.') + 1);
    if FStems.TryGetValue(Tail, Result) then Exit;
    Exit('');
  end;
  if FByTail.TryGetValue(Low, L) and (L.Count = 1) then Result:= L[0];
end;

function TUsesUnitIndex.IsKnown(const AName: string): Boolean;
var
  L: TList<string>;
begin
  Result:= Resolve(AName) <> '';
  if not Result then
  begin
    Build;
    Result:= FByTail.TryGetValue(LowerCase(Trim(AName)), L) and (L.Count > 0);
  end;
end;

function TUsesUnitIndex.SameUnit(const A, B: string): Boolean;
var
  LA, LB, Short, Long: string;
begin
  LA:= LowerCase(Trim(A));
  LB:= LowerCase(Trim(B));
  if LA = LB then Exit(True);
  if EndsStr('.' + LB, LA) then
  begin
    Long := LA;
    Short:= LB;
  end
  else if EndsStr('.' + LA, LB) then
  begin
    Long := LB;
    Short:= LA;
  end
  else Exit(False);
  Build;
  { 'DB' and 'Data.DB' are one unit -- unless the index holds BOTH as units }
  Result:= not (FStems.ContainsKey(Short) and FStems.ContainsKey(Long));
end;

function TUsesUnitIndex.StemOf(AStore: Integer; AFileId: Int64): string;
var
  Key: string;
begin
  Key:= IntToStr(AStore) + ':' + IntToStr(AFileId);
  if FPathMemo.TryGetValue(Key, Result) then Exit;
  Result:= TPath.GetFileNameWithoutExtension(FStores[AStore].GetFilePath(AFileId));
  FPathMemo.Add(Key, Result);
end;

{ A7-7: ASym is declared AT UNIT LEVEL -- its parent is the unit, or (an
  unscoped enum value) a unit-level enum. A class-level const / var / nested
  type is a MEMBER, not a declarer a uses entry can bring into scope. A symbol
  with no readable parent counts as unit level (the 1.27.0 answer). }
function TUsesUnitIndex.AtUnitLevel(AStore: Integer; const ASym: TSymbol): Boolean;
var
  Key   : string;
  Parent: TSymbol;
begin
  if ASym.ParentId <= 0 then Exit(True);
  Key:= Format('%d:%d:%d', [AStore, ASym.ParentId, Ord(ASym.Kind = skEnumValue)]);
  if FLevelMemo.TryGetValue(Key, Result) then Exit;
  Parent:= FStores[AStore].GetSymbolById(ASym.ParentId);
  if Parent.Id <> ASym.ParentId then Result:= True   { Default(TSymbol).Kind is skUnit: check the id }
  else if Parent.Kind = skUnit then Result:= True
  else if (ASym.Kind = skEnumValue) and (Parent.Kind = skEnum) then Result:= AtUnitLevel(AStore, Parent)
  else Result:= False;
  FLevelMemo.AddOrSetValue(Key, Result);
end;

function TUsesUnitIndex.DeclaringUnits(const AName: string; AClassesOnly: Boolean): TArray<TUsesCandidate>;
const
  CLASS_KINDS: set of TSymbolKind = [skClass, skInterface, skRecord];
  UNIT_LEVEL : set of TSymbolKind = [skClass, skInterface, skRecord, skEnum, skEnumValue, skProcedure,
                                     skFunction, skVarDecl, skConstDecl, skTypeAlias];
var
  Key : string;
  Seen: TList<string>;
begin
  Key:= LowerCase(AName) + '|' + BoolToStr(AClassesOnly, True);
  if FDeclMemo.TryGetValue(Key, Result) then Exit;
  Result:= nil;
  Seen  := TList<string>.Create;
  try
    for var I: Integer:= 0 to High(FStores) do
      for var S: TSymbol in FStores[I].FindSymbolsByExactName(AName) do
      begin
        if (S.FileId <= 0) or SameText(S.Section, SECTION_IMPL) then Continue;
        if AClassesOnly and (S.Kind not in CLASS_KINDS) then Continue;
        if (S.Kind not in UNIT_LEVEL) or not AtUnitLevel(I, S) then Continue;
        var Stem: string:= StemOf(I, S.FileId);
        if not SameText(ExtractFileExt(FStores[I].GetFilePath(S.FileId)), '.pas') then Continue;
        if (Stem = '') or Seen.Contains(LowerCase(Stem)) then Continue;
        Seen.Add(LowerCase(Stem));
        var C: TUsesCandidate:= Default(TUsesCandidate);
        C.UnitName:= Stem;
        C.Db      := if I <= High(FDbs) then FDbs[I] else '';
        Result:= Result + [C];
      end;
  finally
    Seen.Free;
  end;
  FDeclMemo.Add(Key, Result);
end;

function TUsesUnitIndex.ExportNames(const AUnit: string; AHelpers: Boolean): TArray<string>;
begin
  Result:= nil;
  for var St: ISymbolStore in FStores do
  begin
    for var U: TSymbol in St.FindSymbolsByExactName(AUnit) do
    begin
      if U.Kind <> skUnit then Continue;
      if AHelpers then
        Exit(St.FindHelperMemberNamesInUnit(U.Id));
      for var Ch: TSymbol in St.FindAllChildSymbols(U.Id) do
      begin
        if not SameText(Ch.Section, SECTION_INTF) or (Ch.Name = '') then Continue;
        var N: string:= Ch.Name;
        if N.Contains('<') then N:= N.Substring(0, N.IndexOf('<'));
        Result:= Result + [LowerCase(N)];
        if Ch.Kind = skEnum then
          for var V: TSymbol in St.FindAllChildSymbols(Ch.Id) do
            if V.Kind = skEnumValue then Result:= Result + [LowerCase(V.Name)];
      end;
      Exit;
    end;
  end;
end;

function TUsesUnitIndex.ExportSymbol(const AUnit, AName: string; out ASym: TSymbol; out AParent: string): Boolean;
const
  PARENT_KINDS: set of TSymbolKind = [skClass, skRecord, skInterface];
begin
  ASym   := Default(TSymbol);
  AParent:= '';
  for var I: Integer:= 0 to High(FStores) do
    for var S: TSymbol in FStores[I].FindSymbolsByExactName(AName) do
    begin
      if (S.FileId <= 0) or not SameText(StemOf(I, S.FileId), AUnit) then Continue;
      ASym:= S;
      if S.ParentId > 0 then
      begin
        var P: TSymbol:= FStores[I].GetSymbolById(S.ParentId);
        if P.Kind in PARENT_KINDS then AParent:= P.Name;
      end;
      Exit(True);
    end;
  Result:= False;
end;

{ ---- the re-index ------------------------------------------------------------ }

function ReindexText(const APath, AText: string): TParseResult;
var
  Parser: IParser;
begin
  if SameText(ExtractFileExt(APath), '.dfm') then
    Parser:= TDFMParser.Create
  else
  begin
    var DP: TDelphi13Parser:= TDelphi13Parser.Create;
    DP.EmitUsageRefs:= True;  { a project index is deep: usage refs included }
    Parser:= DP;
  end;
  { the parsers take UTF-8 (the indexer transcodes with EnsureUtf8Bytes first):
    ANSI bytes of a CP1252 '(c)' raised EEncodingError on real data (JobLayout) }
  Result:= Parser.Parse(TEncoding.UTF8.GetBytes(AText), APath);
end;

{ ---- the reconciler ----------------------------------------------------------- }

type
  { One name a .pas references, where it first appears, and whether any
    occurrence is bare (not after a '.') / above 'implementation'. }
  TNameUse = record
    Name     : string;
    Line     : Integer;
    Bare     : Boolean;
    BareLine : Integer;
    InIntf   : Boolean;
    Lines    : TArray<Integer>;  { every line it is referenced on }
    BareLines: TArray<Integer>;  { every line it is referenced on BARE }
  end;

  TReconciler = class  // dl:ok high-response@0a35 -- REVIEWED 2026-10-10: 57 since the fail-safe Degrade path (Reconcile/Degrade/SpelledSame) joined; one unit's verdicts over shared parse state -- splitting it would pass that state between classes
  private
    FIx      : TUsesUnitIndex;
    FIn      : TUsesReconcileInput;
    FRes     : TUsesReconcileResult;
    FEntries : TArray<TUsesEntryInfo>;
    FWatch   : TArray<TWatchUnit>;
    FRemoved : TList<string>;           { entries the reconciler removes }
    FPostPlan: TList<string>;           { the unit names reachable after the plan }
    FPostIntf: TList<string>;           { A7-9: those an INTERFACE reference reaches }
    FHelpers : TDictionary<string, TArray<string>>;  { A7-8: stem -> its helper member names }
    FConvUses: TDictionary<string, TNameUse>;
    FOrigUses: TDictionary<string, TNameUse>;
    FOwn     : TDictionary<string, Boolean>;
    FPlain   : Boolean;                 { degraded past the index: match watched entries by spelling }
    function WatchedBy(const AEntry: string): Boolean;
    procedure Degrade(const AReason: string);
    procedure Reconcile;
    class procedure CollectNames(const AText: string; const AParse: TParseResult; ADict: TDictionary<string, TNameUse>); static;
    function ComponentUnits(const AClass: string): TArray<TUsesCandidate>;
    procedure DecideWatch(const ADfm: TParseResult; ADfmOk: Boolean);
    procedure BuildPostPlan;
    function Reachable(const ACands: TArray<TUsesCandidate>; AIntf: Boolean): Boolean;
    function HelperProvided(const AName, ARemovedStem: string; AIntf: Boolean): Boolean;
    procedure PlanNewNames;
    procedure PlanDangling;
  public
    constructor Create(AIndex: TUsesUnitIndex; const AIn: TUsesReconcileInput);
    destructor Destroy; override;
    function Run: TUsesReconcileResult;
  end;

function Need(const AName: string; ALine: Integer; const ASection: string): TUsesNeed;
begin
  Result.Name   := AName;
  Result.Line   := ALine;
  Result.Section:= ASection;
end;

{ The line of the 'implementation' keyword (MaxInt when none): a reference
  above it is in the interface. Token level (A8-3): a line match missed the
  keyword with a brace comment glued to it and then counted every name as
  interface. }
function ImplementationLine(const AText: string): Integer;
begin
  Result:= ImplementationKeywordLine(AText);
  if Result = 0 then Result:= MaxInt;
end;

constructor TReconciler.Create(AIndex: TUsesUnitIndex; const AIn: TUsesReconcileInput);
begin
  inherited Create;
  FIx      := AIndex;
  FIn      := AIn;
  FRemoved := TList<string>.Create;
  FPostPlan:= TList<string>.Create;
  FPostIntf:= TList<string>.Create;
  FHelpers := TDictionary<string, TArray<string>>.Create;
  FConvUses:= TDictionary<string, TNameUse>.Create;
  FOrigUses:= TDictionary<string, TNameUse>.Create;
  FOwn     := TDictionary<string, Boolean>.Create;
end;

destructor TReconciler.Destroy;
begin
  FOwn.Free;
  FOrigUses.Free;
  FConvUses.Free;
  FHelpers.Free;
  FPostIntf.Free;
  FPostPlan.Free;
  FRemoved.Free;
  inherited Destroy;
end;

{ Two uses spellings name one unit by text alone: equal, or one is '<scope>.<other>'. }
function SpelledSame(const A, B: string): Boolean;
begin
  Result:= SameText(A, B) or EndsText('.' + B, A) or EndsText('.' + A, B);
end;

function TReconciler.WatchedBy(const AEntry: string): Boolean;
begin
  for var W: TWatchUnit in FWatch do
    if (if FPlain then SpelledSame(W.UnitName, AEntry) else FIx.SameUnit(W.UnitName, AEntry)) then Exit(True);
  Result:= False;
end;


function CharColumn(const ALine: string; AByteCol: Integer): Integer;
begin
  Result:= EnsureRange(AByteCol, 1, Length(ALine) + 1); { 1.52 EXTGAPS2: .pas index columns are characters }
end;

{ Every name a ref of AParse names, with its first line, whether one
  occurrence is BARE (the character before it, blanks skipped, is not a '.')
  and whether one sits above 'implementation'. }
class procedure TReconciler.CollectNames(const AText: string; const AParse: TParseResult;
  ADict: TDictionary<string, TNameUse>);
var
  Lines  : TArray<string>;
  ImplAt : Integer;
  U      : TNameUse;
begin
  Lines := AText.Replace(#13#10, #10).Split([#10]);
  ImplAt:= ImplementationLine(AText);
  for var R: TReference in AParse.References do
  begin
    if (R.NameText = '') or (R.StartLine < 1) or (R.StartLine > Length(Lines)) then Continue;
    var S: string:= Lines[R.StartLine - 1];
    var P: Integer:= Min(CharColumn(S, R.StartCol) - 1, Length(S));
    while (P >= 1) and CharInSet(S[P], [' ', #9]) do Dec(P);
    var IsBare: Boolean:= not ((P >= 1) and (S[P] = '.'));
    var Key: string:= LowerCase(R.NameText);
    if not ADict.TryGetValue(Key, U) then
    begin
      U:= Default(TNameUse);
      U.Name:= R.NameText;
      U.Line:= R.StartLine;
    end;
    if IsBare and not U.Bare then
    begin
      U.Bare    := True;
      U.BareLine:= R.StartLine;
    end;
    if IsBare and (R.StartLine < ImplAt) then U.InIntf:= True;
    U.Lines:= U.Lines + [R.StartLine];
    if IsBare then U.BareLines:= U.BareLines + [R.StartLine];
    ADict.AddOrSetValue(Key, U);
  end;
end;

{ The units a .dfm component's class AClass can come from. When several units
  declare it and the #convert surface settled it to one of them (ExtraAdds --
  a To type whose tie a #use picked, review F2), only that one: the other
  declarer does not keep a unit the book removes. }
function TReconciler.ComponentUnits(const AClass: string): TArray<TUsesCandidate>;
var
  Settled: TArray<TUsesCandidate>;
begin
  Result:= FIx.DeclaringUnits(AClass, True);
  if Length(Result) < 2 then Exit;
  Settled:= nil;
  for var C: TUsesCandidate in Result do
    for var U: string in FIn.ExtraAdds do
      if FIx.SameUnit(C.UnitName, U) then
      begin
        Settled:= Settled + [C];
        Break;
      end;
  if Length(Settled) > 0 then Result:= Settled;
end;

procedure TReconciler.DecideWatch(const ADfm: TParseResult; ADfmOk: Boolean);
var
  Keeps: TList<TUsesKeep>;
begin
  Keeps:= TList<TUsesKeep>.Create;
  try
    for var E: TUsesEntryInfo in FEntries do
    begin
      if not WatchedBy(E.Name) then Continue;
      var K: TUsesKeep:= Default(TUsesKeep);
      K.UnitName:= E.Name;
      K.Action  := 'kept';
      if not ADfmOk then
        K.Reason:= KEEP_REASON_DEGRADED
      else if not FIx.IsKnown(E.Name) then
        K.Reason:= KEEP_REASON_UNVERIFIED
      else
        { ruling 2: only a .dfm component keeps a watched unit }
        for var S: TSymbol in ADfm.Symbols do
        begin
          if S.Kind <> skComponent then Continue;
          for var C: TUsesCandidate in ComponentUnits(S.Signature) do
            if FIx.SameUnit(C.UnitName, E.Name) then
            begin
              K.Reason:= KEEP_REASON_DFM;
              var N: TUsesNeed:= Need(S.Name + ': ' + S.Signature, S.StartLine, NEED_SECTION_DFM);
              K.Keepers:= K.Keepers + [N];
              if Length(K.NeededBy) < NEEDED_BY_MAX then K.NeededBy:= K.NeededBy + [N];
              Break;
            end;
        end;
      if K.Reason <> '' then Keeps.Add(K)
      else FRemoved.Add(E.Name);
    end;
    FRes.Needs.Keeps:= Keeps.ToArray;
  finally
    Keeps.Free;
  end;
end;

{ The units in scope after the plan, and (A7-9) the subset an INTERFACE
  reference reaches -- the section each lands in, as PlanUnitRules places it:
  an entry stays where it is, a #convert To unit goes to the interface when an
  interface field needs it (moved there when only in the implementation), else
  to the implementation unless only the interface has a clause, a #use to the
  implementation, a #useswap New to Old's section; System, SysInit and the
  unit itself are visible everywhere. }
procedure TReconciler.BuildPostPlan;
var
  IntfHas, ImplHas: Boolean;

  procedure Add(const AUnit: string; AIntf: Boolean);
  begin
    FPostPlan.Add(AUnit);
    if AIntf then FPostIntf.Add(AUnit);
  end;

begin
  IntfHas:= False;
  ImplHas:= False;
  for var E: TUsesEntryInfo in FEntries do
    if SameText(E.Section, SECTION_INTF) then IntfHas:= True else ImplHas:= True;
  for var E: TUsesEntryInfo in FEntries do
    if not FRemoved.Contains(E.Name) then Add(E.Name, SameText(E.Section, SECTION_INTF));
  for var U: string in FIn.ExtraAdds do
    Add(U, MatchText(U, FIn.InterfaceAdds) or (IntfHas and not ImplHas));
  for var U: string in IMPLICIT_UNITS do Add(U, True);
  Add(TPath.GetFileNameWithoutExtension(FIn.UnitPas), True);
  for var R: TConversionRule in FIn.Rules.Rules do
    case R.Kind of
      rkUse: Add(R.UnitName, False);
      rkUseSwap:
        for var E: TUsesEntryInfo in FEntries do
          if FIx.SameUnit(E.Name, R.UnitName) then
            for var N: string in R.UnitsAdd do Add(N, SameText(E.Section, SECTION_INTF));
    end;
end;

{ A candidate unit is in scope after the plan -- for an interface reference
  (AIntf), in the INTERFACE uses (A7-9: a unit only the implementation uses
  does not satisfy a name declared above 'implementation'). }
function TReconciler.Reachable(const ACands: TArray<TUsesCandidate>; AIntf: Boolean): Boolean;
begin
  for var C: TUsesCandidate in ACands do
    for var U: string in (if AIntf then FPostIntf else FPostPlan) do
      if FIx.SameUnit(C.UnitName, U) then Exit(True);
  Result:= False;
end;

{ A7-8: a unit still in scope after the plan, other than ARemovedStem, has a
  type helper providing the member AName (lowercase) -- so the reference does
  not dangle when ARemovedStem goes. }
function TReconciler.HelperProvided(const AName, ARemovedStem: string; AIntf: Boolean): Boolean;
var
  Names: TArray<string>;
begin
  for var U: string in (if AIntf then FPostIntf else FPostPlan) do
  begin
    var Stem: string:= FIx.Resolve(U);
    if (Stem = '') or SameText(Stem, ARemovedStem) then Continue;
    if not FHelpers.TryGetValue(LowerCase(Stem), Names) then
    begin
      Names:= FIx.ExportNames(Stem, True);
      FHelpers.Add(LowerCase(Stem), Names);
    end;
    if MatchText(AName, Names) then Exit(True);
  end;
  Result:= False;
end;

{ R7 / R8: a bare name the converted .pas references and the original did not.

  UNREACHABLE THROUGH convert-apply since 1.27.0 (C9 A8-5, measured
  2026-10-11), kept for the day a .pas surface writes a new bare name. What
  each .pas surface writes: the field and creator retypes write the To type
  (HandledNames, skipped below); the access-site rewrite writes a member token
  after a '.', never bare; a value cast writes a string literal (no reference);
  the creator's marker is a comment; a cast link writes no .pas site at all
  (cast-not-applied). Enum casts act on the .dfm only. So no name reaches the
  add / ambiguous / not-found verdicts here, and the ToInterface placement and
  the PlanMoves reconcile branch they feed are unreachable too -- the live
  interface placement and move are the #convert surface's (IntfAdds, A8-1/4).
  The unit tests of these verdicts were the cast-template arms A1 / A1b / A2 /
  A4, retired in 1.27.0. }
procedure TReconciler.PlanNewNames;
var
  Adds: TList<TUsesReconAdd>;
  Orig: TNameUse;
begin
  Adds:= TList<TUsesReconAdd>.Create;
  try
    for var P: TPair<string, TNameUse> in FConvUses do
    begin
      var U: TNameUse:= P.Value;
      if not U.Bare or FOwn.ContainsKey(P.Key) then Continue;
      if FOrigUses.TryGetValue(P.Key, Orig) and Orig.Bare then Continue;
      if MatchText(U.Name, FIn.HandledNames) then Continue;
      var Cands: TArray<TUsesCandidate>:= nil;
      for var C: TUsesCandidate in FIx.DeclaringUnits(U.Name, False) do
        if not SameText(C.UnitName, TPath.GetFileNameWithoutExtension(FIn.UnitPas)) then Cands:= Cands + [C];
      if Reachable(Cands, U.InIntf) then Continue;
      { a unit the book removes is never added back (ADD would win over it) }
      var Kept: TArray<TUsesCandidate>:= nil;
      for var C: TUsesCandidate in Cands do
      begin
        var Removed: Boolean:= False;
        for var R: string in FRemoved do
          if FIx.SameUnit(R, C.UnitName) then Removed:= True;
        if not Removed then Kept:= Kept + [C];
      end;
      if (Length(Cands) > 0) and (Length(Kept) = 0) then Continue;
      var Section: string:= if U.InIntf then SECTION_INTF else SECTION_IMPL;
      if Length(Kept) = 1 then
      begin
        var Merged: Boolean:= False;
        for var I: Integer:= 0 to Adds.Count - 1 do
          if SameText(Adds[I].UnitName, Kept[0].UnitName) then
          begin
            var A: TUsesReconAdd:= Adds[I];
            A.ToInterface:= A.ToInterface or U.InIntf;
            if Length(A.NeededBy) < NEEDED_BY_MAX then A.NeededBy:= A.NeededBy + [Need(U.Name, U.BareLine, Section)];
            Adds[I]:= A;
            Merged:= True;
          end;
        if not Merged then
        begin
          var A: TUsesReconAdd:= Default(TUsesReconAdd);
          A.UnitName   := Kept[0].UnitName;
          A.ToInterface:= U.InIntf;
          A.NeededBy   := [Need(U.Name, U.BareLine, Section)];
          Adds.Add(A);
        end;
        Continue;
      end;
      var Un: TUsesUnresolved:= Default(TUsesUnresolved);
      Un.Name      := U.Name;
      Un.Line      := U.BareLine;
      Un.Section   := Section;
      Un.Reason    := if Length(Kept) = 0 then UNRESOLVED_NOT_FOUND else UNRESOLVED_AMBIGUOUS;
      Un.Candidates:= Kept;
      FRes.Unresolved:= FRes.Unresolved + [Un];
    end;
    FRes.Needs.Adds:= Adds.ToArray;
  finally
    Adds.Free;
  end;
end;

{ The distinct values of ALines, ascending. }
function SortedLines(const ALines: TArray<Integer>): TArray<Integer>;
begin
  Result:= nil;
  for var L: Integer in ALines do
    if TArray.IndexOf<Integer>(Result, L) < 0 then Result:= Result + [L];
  TArray.Sort<Integer>(Result);
end;

{ Ruling 1: a removed unit's exports the converted .pas still references --
  reported on the remove row, never a reason to keep it. 1.27.0: the same
  verdicts, uncapped and with every line, go to FRes.Dangling (pas_uses[]). }
procedure TReconciler.PlanDangling;
var
  U     : TNameUse;
  Parent: string;
  Sym   : TSymbol;
begin
  for var E: string in FRemoved do
  begin
    var Stem: string:= FIx.Resolve(E);
    if Stem = '' then Continue;
    var D: TUsesKeep:= Default(TUsesKeep);
    D.UnitName:= E;
    for var Pass: Integer:= 0 to 1 do
      for var N: string in FIx.ExportNames(Stem, Pass = 1) do
      begin
        if not FConvUses.TryGetValue(N, U) then Continue;
        if (Pass = 0) and not U.Bare then Continue;
        if FOwn.ContainsKey(N) then Continue;
        { still declared by a unit that stays -- visible from where it is
          referenced (A7-9) -- or still provided by another kept unit's type
          helper (A7-8): not dangling }
        if (Pass = 0) and Reachable(FIx.DeclaringUnits(U.Name, False), U.InIntf) then Continue;
        if (Pass = 1) and HelperProvided(N, Stem, U.InIntf) then Continue;
        var Line: Integer:= if Pass = 0 then U.BareLine else U.Line;
        var Dup: Boolean:= False;
        for var X: TUsesDangling in FRes.Dangling do
          if SameText(X.UnitName, E) and SameText(X.Name, U.Name) then Dup:= True;
        if Dup then Continue;
        var G: TUsesDangling:= Default(TUsesDangling);
        G.UnitName := E;
        G.DeclUnit := Stem;
        G.Name     := U.Name;
        G.Lines    := SortedLines(if Pass = 0 then U.BareLines else U.Lines);
        G.KindKnown:= FIx.ExportSymbol(Stem, U.Name, Sym, Parent);
        G.Kind     := Sym.Kind;
        G.DeclaredIn:= Parent;
        FRes.Dangling:= FRes.Dangling + [G];
        if Length(D.NeededBy) >= NEEDED_BY_MAX then Continue;
        D.NeededBy:= D.NeededBy + [Need(U.Name, Line,
          if Line < ImplementationLine(FIn.ConvPas) then SECTION_INTF else SECTION_IMPL)];
      end;
    if Length(D.NeededBy) > 0 then
    begin
      TArray.Sort<TUsesNeed>(D.NeededBy, TComparer<TUsesNeed>.Construct(
        function(const A, B: TUsesNeed): Integer begin Result:= A.Line - B.Line; end));
      FRes.Needs.Dangling:= FRes.Needs.Dangling + [D];
    end;
  end;
end;

{ Fail-safe KEEP: every watched entry is kept, nothing is added and no
  reference is reported dangling. When the unit index itself is what failed,
  the watched entries are matched by spelling alone (FPlain). }
procedure TReconciler.Degrade(const AReason: string);
begin
  FRes.Status       := STATUS_DEGRADED;
  FRes.Detail       := AReason;
  FRes.Needs.Keeps  := nil;
  FRes.Needs.Adds   := nil;
  FRes.Needs.Dangling:= nil;
  FRes.Dangling     := nil;
  FRes.Unresolved   := nil;
  FRemoved.Clear;
  try
    DecideWatch(Default(TParseResult), False);
  except
    on Ex: Exception do
    begin
      FRes.Detail:= Format('%s; the unit index failed too (%s: %s) -- watched units matched by spelling',
        [FRes.Detail, Ex.ClassName, Ex.Message]);
      FRemoved.Clear;
      FPlain:= True;
      FWatch:= UnitRuleWatchList(FIn.Rules, FIn.ExtraAdds, nil);
      DecideWatch(Default(TParseResult), False);
    end;
  end;
end;

procedure TReconciler.Reconcile;
var
  ConvParse, OrigParse, DfmParse: TParseResult;
begin
  if not ReadUsesEntries(FIn.UnitPas, FIn.OrigPas, FEntries) then
  begin
    Degrade('the uses clauses of the unit could not be read');
    Exit;
  end;
  FWatch:= UnitRuleWatchList(FIn.Rules, FIn.ExtraAdds, FIx.SameUnit);
  DfmParse:= Default(TParseResult);
  ConvParse:= ReindexText(FIn.UnitPas, FIn.ConvPas);
  OrigParse:= ReindexText(FIn.UnitPas, FIn.OrigPas);
  if FIn.ConvDfm <> '' then
  begin
    DfmParse:= ReindexText(ChangeFileExt(FIn.UnitPas, '.dfm'), FIn.ConvDfm);
    var HasRoot: Boolean:= False;
    for var S: TSymbol in DfmParse.Symbols do
      if S.Kind = skForm then HasRoot:= True;
    if not HasRoot then
    begin
      Degrade('the converted .dfm yields no root object');
      Exit;
    end;
  end;
  for var S: TSymbol in ConvParse.Symbols do
    if S.Name <> '' then FOwn.AddOrSetValue(LowerCase(S.Name), True);
  CollectNames(FIn.ConvPas, ConvParse, FConvUses);
  CollectNames(FIn.OrigPas, OrigParse, FOrigUses);
  DecideWatch(DfmParse, True);
  BuildPostPlan;
  PlanNewNames;
  PlanDangling;
end;

function TReconciler.Run: TUsesReconcileResult;
begin
  FRes:= Default(TUsesReconcileResult);
  FRes.Status        := STATUS_ON;
  FRes.Needs.Enabled := True;
  FRes.Needs.SameUnit:= FIx.SameUnit;
  try
    Reconcile;
  except
    on Ex: Exception do Degrade(Ex.ClassName + ': ' + Ex.Message);
  end;
  Result:= FRes;
end;

function ReconcileUses(AIndex: TUsesUnitIndex; const AIn: TUsesReconcileInput): TUsesReconcileResult;
var
  R: TReconciler;
begin
  R:= TReconciler.Create(AIndex, AIn);
  try
    Result:= R.Run;
  finally
    R.Free;
  end;
end;

end.
