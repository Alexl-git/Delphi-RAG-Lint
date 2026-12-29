unit DRagLint.Charts.Index;

{ In-process index queries for the ported chart emitters (spec P1, P5). Each
  routine ports the named function in charts\src\Emit-Common.ps1 (line numbers of
  2026-10-10). The PowerShell asked the engine's `sql` verb for every answer; this
  unit runs the same SQL on the engine's own FireDAC connection instead, so an
  emitter never starts the engine executable (P5) -- and because nothing crosses
  a JSON boundary, the 200-row cap and the 180-row paging the PS carried are gone.
  The exception texts are the PS `throw` texts, verbatim. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  ;

const
  /// <summary>The PS default of Resolve-MemberSelection -Hint.</summary>
  RESOLVE_HINT_DEFAULT = 'ask who-calls instead';
  /// <summary>The PS default of Get-EdgelessFiles -MinCallRefs.</summary>
  EDGELESS_MIN_CALL_REFS = 50;

type
  /// <summary>One result row, read by column name the way the PS read a pscustomobject.</summary>
  /// <remarks>
  /// Port of the row objects Invoke-IndexQuery (Emit-Common.ps1:336) zipped from
  /// sql/1 columns and positional rows. PS traps closed: property access is case-insensitive
  /// (SameText lookup); `[string]$null` is '' and `[int]$null` is 0. Immutable once built.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.ArchDiagram.BuildArchModel (DRagLint.Charts.ArchDiagram.pas) ?, DRagLint.Charts.ArchDiagram.CommonRootOf (DRagLint.Charts.ArchDiagram.pas) ?, DRagLint.Charts.Chain.BindingRow (DRagLint.Charts.Chain.pas) ?, DRagLint.Charts.Chain.DataSourceRows (DRagLint.Charts.Chain.pas) ?, DRagLint.Charts.Index.TChartsIndex.Query (DRagLint.Charts.Index.pas) (+186 more)</para>
  /// <para>Used in units: DRagLint.Charts.ArchDiagram, DRagLint.Charts.Chain, DRagLint.Charts.DataModule, DRagLint.Charts.Index, DRagLint.Charts.Q.Architecture, DRagLint.Charts.Q.ChangeImpact, DRagLint.Charts.Q.ClassDiagram, DRagLint.Charts.Q.Consumers, DRagLint.Charts.Q.CrossesBoundary, DRagLint.Charts.Q.Cycles (+27 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndexRow = class
  private
    FNames : TArray<string>;
    FValues: TArray<string>;
    FNulls : TArray<Boolean>;
    /// <param name="pCol"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: K; -1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Index.TIndexRow.Has (DRagLint.Charts.Index.pas), DRagLint.Charts.Index.TIndexRow.Put (DRagLint.Charts.Index.pas), DRagLint.Charts.Index.TIndexRow.S (DRagLint.Charts.Index.pas), DRagLint.Charts.Q.ArchDelta.Emit (DRagLint.Charts.Q.ArchDelta.pas) ?, DRagLint.Charts.Q.Architecture.Emit (DRagLint.Charts.Q.Architecture.pas) ? (+1 more)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: FNames</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Create"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Has"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Put"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexOf(const pCol: string): Integer;
  public
    /// <summary>Builds a row from parallel column arrays.</summary>
    /// <param name="pNames">Column names, in select order.</param>
    /// <param name="pValues">Text of each value; ignored where pNulls is True.</param>
    /// <param name="pNulls">True where the column is SQL NULL.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Index.TChartsIndex.Query (DRagLint.Charts.Index.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FNames, FValues, FNulls</para>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Has"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.IndexOf"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Put"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.S"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pNames, pValues: TArray<string>; const pNulls: TArray<Boolean>);
    /// <summary>A column as text.</summary>
    /// <param name="pCol">Column name, any case.</param>
    /// <returns>The value's text; '' for NULL or an absent column.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Tests.LoadIndexedTests (DRagLint.CLI.Tests.pas), DRagLint.CLI.TypeFacts.LoadSites (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.TypeFacts.SitesOfSavedUnit (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyEdit.Column (DRagLint.CLI.VerifyEdit.pas), DRagLint.CLI.VerifyEdit.CountUnresolved (DRagLint.CLI.VerifyEdit.pas) (+317 more)</para>
    /// <para>Calls: DRagLint.Charts.Index.TIndexRow.IndexOf</para>
    /// <para>Returns: if (K &lt; 0) or FNulls[K] then ''</para>
    /// <para>Reads: FNulls, FValues</para>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.IndexOf"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Create"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Has"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Put"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function S(const pCol: string): string;
    /// <summary>Replaces the value of a column; nothing happens for an absent column.</summary>
    /// <param name="pCol">Column name, any case.</param>
    /// <param name="pValue">The new text; the column is no longer NULL.</param>
    /// <remarks>For a reader that corrects what a row says before others see it (a call written without parentheses).</remarks>
    procedure Put(const pCol, pValue: string);
    /// <summary>A column as an integer.</summary>
    /// <param name="pCol">Column name, any case.</param>
    /// <returns>The value; 0 for NULL, an absent column or non-integer text.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.ArchDiagram.BuildArchModel (DRagLint.Charts.ArchDiagram.pas), DRagLint.CLI.Tests.LoadIndexedTests (DRagLint.CLI.Tests.pas), DRagLint.CLI.TypeFacts.LoadSites (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.TypeFacts.SitesOfSavedUnit (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyIndex.LoadSample (DRagLint.CLI.VerifyIndex.pas) (+249 more)</para>
    /// <para>Calls: DRagLint.Charts.Index.TIndexRow.S, System.SysUtils.StrToIntDef</para>
    /// <para>Returns: StrToIntDef(S(pCol), 0)</para>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.S"/>
    /// <seealso cref="System.SysUtils.StrToIntDef"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Create"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Has"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.IndexOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function I(const pCol: string): Integer;
    /// <summary>Whether the row has the column at all (NULL or not).</summary>
    /// <param name="pCol">Column name, any case.</param>
    /// <returns>True when the select list named it.</returns>
    /// <remarks>
    /// The PS `$row.PSObject.Properties.Name -contains $name`, case-insensitive.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Charts.Index.TIndexRow.IndexOf</para>
    /// <para>Returns: IndexOf(pCol) &gt;= 0</para>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.IndexOf"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Create"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Put"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.S"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Has(const pCol: string): Boolean;
  end;

  /// <summary>Where a symbol is, preferring its body. Port of the Get-SymbolLocation result.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Index.pas) ?, DRagLint.Charts.Index.TChartsIndex.SymbolLocation (DRagLint.Charts.Index.pas), DRagLint.Charts.Q.WhoCalls.EmitTree (DRagLint.Charts.Q.WhoCalls.pas) ?</para>
  /// <para>Used in units: DRagLint.Charts.Index, DRagLint.Charts.Q.WhoCalls</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolLocation = record
    /// <summary>symbols.id.</summary>
    Id       : Integer;
    /// <summary>symbols.kind.</summary>
    Kind     : string;
    /// <summary>files.path of the declaring file.</summary>
    Path     : string;
    /// <summary>symbols.start_line (the declaration).</summary>
    DeclLine : Integer;
    /// <summary>symbols.impl_start_line, 0 when there is none.</summary>
    ImplStart: Integer;
    /// <summary>symbols.impl_end_line, 0 when there is none.</summary>
    ImplEnd  : Integer;
    /// <summary>ImplStart when set, else DeclLine: the line a caller should open.</summary>
    FocusLine: Integer;
  end;

  /// <summary>One resolved member. Port of the Resolve-MemberSelection result.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Index.pas) ?, declaration (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.Index.TChartsIndex.ResolveMemberSelection (DRagLint.Charts.Index.pas), DRagLint.Charts.MemberAccess.FormatAccessCount (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.MemberAccess.UnreportedTail (DRagLint.Charts.MemberAccess.pas) ? (+8 more)</para>
  /// <para>Used in units: DRagLint.Charts.Index, DRagLint.Charts.MemberAccess, DRagLint.Charts.Q.ExceptionPaths, DRagLint.Charts.Q.MemberAccess, DRagLint.Charts.Q.ValueFlow, DRagLint.Charts.Q.Wiring</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemberSelection = record
    /// <summary>symbols.id.</summary>
    Id        : Integer;
    /// <summary>symbols.kind.</summary>
    Kind      : string;
    /// <summary>files.path of the declaring file.</summary>
    Path      : string;
    /// <summary>symbols.qualified_name.</summary>
    QName     : string;
    /// <summary>symbols.name.</summary>
    Name      : string;
    /// <summary>symbols.prop_access, '' when NULL.</summary>
    PropAccess: string;
    /// <summary>symbols.start_line.</summary>
    DeclLine  : Integer;
    /// <summary>symbols.impl_start_line, 0 when there is none.</summary>
    ImplStart : Integer;
    /// <summary>symbols.impl_end_line, 0 when there is none.</summary>
    ImplEnd   : Integer;
    /// <summary>ImplStart when set, else DeclLine.</summary>
    FocusLine : Integer;
  end;

  /// <summary>A refused index question; the message is the PS `throw` text, verbatim.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Chain.StepLocateForm (DRagLint.Charts.Chain.pas), DRagLint.Charts.Columns.SqlColumnState (DRagLint.Charts.Columns.pas), DRagLint.Charts.Index.TChartsIndex.QualifiedTarget (DRagLint.Charts.Index.pas), DRagLint.Charts.Index.TChartsIndex.ResolveMemberSelection (DRagLint.Charts.Index.pas), DRagLint.Charts.Index.TChartsIndex.SymbolLocation (DRagLint.Charts.Index.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.Charts.Chain, DRagLint.Charts.Columns, DRagLint.Charts.Index, DRagLint.Charts.Producer.Delphi, DRagLint.Charts.Source, DRagLint.Charts.Sql</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EChartsIndex = class(Exception);

  /// <summary>Read-only, in-process access to one drag-lint index for the chart emitters.</summary>
  /// <remarks>
  /// Owns a TSQLiteSymbolStore opened read-only and runs SQL on its FireDAC
  /// connection (spec P5: no process is started). Not thread-safe; one owning thread.
  /// Lines the PS wrote with Write-Host ' NOTE: ...' are collected in Notes instead.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.CallGraph.DoCallGraph (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.MarkConditions (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.DataModule.Execute (DRagLint.CLI.DataModule.pas), DRagLint.CLI.PathConditions.ConditionsOnPath (DRagLint.CLI.PathConditions.pas), DRagLint.CLI.Tests.LoadIndexedTests (DRagLint.CLI.Tests.pas) (+315 more)</para>
  /// <para>Used in units: DRagLint.Charts.ArchDiagram, DRagLint.Charts.Ask, DRagLint.Charts.CallCond, DRagLint.Charts.Chain, DRagLint.Charts.Columns, DRagLint.Charts.DataModule, DRagLint.Charts.Exceptions, DRagLint.Charts.FieldEvents, DRagLint.Charts.FormData, DRagLint.Charts.MemberAccess (+69 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TChartsIndex = class
  private
    FStore: TSQLiteSymbolStore;
    FNotes: TStrings;
    FOwnsStore: Boolean;
    { Every symbol a typed target may mean, any case: the whole qualified name or the bare name; when neither fits, Class.Member
      without its unit. By qualified name; the caller frees the list. }
    function RowsNamed(const pTyped: string): TObjectList<TIndexRow>;
  public
    /// <summary>Wraps a store that is already open, without owning it (1.67 DATAMOD-2: a lint rule reads the
    /// data-module model through the project index lint-all opened).</summary>
    /// <param name="pStore">An open project index; must not be nil and must outlive this object.</param>
    /// <remarks>
    /// Destroy frees the notes only, never pStore.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Report.CodeLists.KnowsCalls (DRagLint.Report.CodeLists.pas), DRagLint.Report.CodeLists.TCodeListReader.Create (DRagLint.Report.CodeLists.pas), DRagLint.V167.DataModule.TV167DataModuleRules.AddUnused (DRagLint.V167.DataModule.pas), DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas)</para>
    /// <para>Calls: System.Classes.TStringList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FNotes, FStore</para>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallSitesSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallsOnlySql"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor CreateOn(pStore: TSQLiteSymbolStore);
    /// <summary>The FireDAC connection of the index (for readers that take one, DRagLint.Query.DfmRefs).</summary>
    /// <returns>The store's connection; owned by the store.</returns>
    function Connection: TFDConnection;
    /// <summary>Opens the index read-only.</summary>
    /// <param name="pDbPath">Path of an existing .sqlite index.</param>
    /// <exception cref="ESchemaUnreadable"><!-- drag-lint:auto exc -->via DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable: :</exception>
    /// <remarks>
    /// The store is owned and freed by Destroy. Errors opening it propagate.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CallGraph.DoCallGraph (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.MarkConditions (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.DataModule.Execute (DRagLint.CLI.DataModule.pas), DRagLint.CLI.PathConditions.ConditionsOnPath (DRagLint.CLI.PathConditions.pas), DRagLint.CLI.Tests.LoadIndexedTests (DRagLint.CLI.Tests.pas) (+59 more)</para>
    /// <para>Calls: DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable, System.Classes.TStringList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FNotes, FStore, FOwnsStore</para>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable"/>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallSitesSql"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pDbPath: string);
    /// <summary>Frees the store and the notes.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FOwnsStore, FStore, FNotes</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallSitesSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallsOnlySql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Connection"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Runs one SELECT and returns every row.</summary>
    /// <param name="pSql">The statement; it may carry its own ORDER BY / LIMIT.</param>
    /// <returns>A new list the caller frees; it owns its rows. Empty for zero rows.</returns>
    /// <remarks>
    /// Port of Invoke-IndexQuery (Emit-Common.ps1:336). The PS row cap (200),
    /// -FailOnTruncate and the truncation NOTE have no counterpart: FetchOptions.Mode is fmAll,
    /// so nothing is cut. PS trap closed: the unary-comma contract (a 0- or 1-row result must
    /// stay an array) does not exist here -- a list is always a list.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Tests.LoadIndexedTests (DRagLint.CLI.Tests.pas), DRagLint.CLI.TypeFacts.LoadSites (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.TypeFacts.SitesOfSavedUnit (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyEdit.Column (DRagLint.CLI.VerifyEdit.pas), DRagLint.CLI.VerifyEdit.CountUnresolved (DRagLint.CLI.VerifyEdit.pas) (+246 more)</para>
    /// <para>Calls: DRagLint.Charts.Index.TIndexRow.Create, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TList.Add, System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>Returns: TObjectList&lt;TIndexRow&gt;.Create(True)</para>
    /// <para>Reads: FStore</para>
    /// <para>Catches: Exception (re-raise)</para>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.Create"/>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Query(const pSql: string): TObjectList<TIndexRow>;
    /// <summary>Every row of a population query in a total order.</summary>
    /// <param name="pSql">The statement WITHOUT its own ORDER BY / LIMIT.</param>
    /// <param name="pOrderKey">ORDER BY expression; end it in a unique column.</param>
    /// <returns>A new owning list the caller frees.</returns>
    /// <remarks>
    /// Port of Get-AllIndexRows (Emit-Common.ps1:384): ' ORDER BY &lt;key&gt;' is
    /// appended exactly as the PS did; its LIMIT 180 OFFSET paging is dropped (no cap here).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.ArchDiagram.BuildArchModel (DRagLint.Charts.ArchDiagram.pas), DRagLint.Charts.ArchDiagram.CountOf (DRagLint.Charts.ArchDiagram.pas), DRagLint.Charts.ArchDiagram.MetaValue (DRagLint.Charts.ArchDiagram.pas), DRagLint.Charts.Chain.TChainWalker.FieldBindingChains (DRagLint.Charts.Chain.pas), DRagLint.Charts.Exceptions.TExceptionIndex.FactIndexStats (DRagLint.Charts.Exceptions.pas) (+34 more)</para>
    /// <para>Calls: DRagLint.Charts.Index.TChartsIndex.Query</para>
    /// <para>Returns: Query(pSql + ' ORDER BY ' + pOrderKey)</para>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Query"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallSitesSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallsOnlySql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Connection"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AllRows(const pSql, pOrderKey: string): TObjectList<TIndexRow>;
    /// <summary>Doubles single quotes for an SQL string literal.</summary>
    /// <param name="pS">Raw text.</param>
    /// <returns>pS with every ' doubled.</returns>
    /// <remarks>
    /// Port of ConvertTo-SqlText (Emit-Common.ps1:375).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.ArchDiagram.MetaValue (DRagLint.Charts.ArchDiagram.pas), DRagLint.Charts.CallCond.TCallConditions.BodyAt (DRagLint.Charts.CallCond.pas), DRagLint.Charts.Chain.AccessorField (DRagLint.Charts.Chain.pas), DRagLint.CLI.VerifyEdit.FileIs (DRagLint.CLI.VerifyEdit.pas), DRagLint.CLI.VerifyEdit.UnresolvedSql (DRagLint.CLI.VerifyEdit.pas) (+103 more)</para>
    /// <para>Calls: System.SysUtils.StringReplace</para>
    /// <para>Returns: StringReplace(pS, '''', '''''', [rfReplaceAll])</para>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallSitesSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallsOnlySql"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SqlText(const pS: string): string;
    /// <summary>"'a','b','c'" for an SQL IN-list.</summary>
    /// <param name="pValues">Raw values.</param>
    /// <returns>The quoted, comma-joined list; '' for no values.</returns>
    /// <remarks>
    /// Port of ConvertTo-SqlInList (Emit-Common.ps1:400).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Chain.LoadTableLiterals (DRagLint.Charts.Chain.pas), DRagLint.Charts.Chain.TChainWalker.DataSetTableLiterals (DRagLint.Charts.Chain.pas), DRagLint.Charts.Chain.TChainWalker.RePointSites (DRagLint.Charts.Chain.pas), DRagLint.Charts.DataModule.SqlList (DRagLint.Charts.DataModule.pas), DRagLint.Charts.DataModule.TDataModuleModel.LoadNameCounts (DRagLint.Charts.DataModule.pas) (+37 more)</para>
    /// <para>Calls: DRagLint.Charts.Index.TChartsIndex.SqlText, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: string.Join(',', Quoted)</para>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.SqlText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallSitesSql"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SqlInList(const pValues: TArray<string>): string;
    /// <summary>The condition for a reference that calls a routine, the calls without parentheses of the library functions that write
    /// included (`Errors:= Orders.ApplyUpdates;` is stored as a member access, not as a call).</summary>
    /// <param name="pAlias">The alias of refs in the query.</param>
    /// <returns>A condition in brackets, true once for each call.</returns>
    class function CallRefSql(const pAlias: string): string;
    /// <summary>Collapses a type's forward declarations to its one real declaration row.</summary>
    /// <param name="pRows">Symbol rows carrying qualified_name, generic_params, start_line and end_line.</param>
    /// <returns>A new list the caller frees; it BORROWS its rows from pRows (pRows must outlive it).
    /// One row per (qualified_name, generic_params) group, case-insensitively: the widest
    /// end_line - start_line span, then the smallest start_line, then the first seen.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Port of Select-DeclarationRows (Emit-Common.ps1:448). The groups come out
    /// SORTED BY KEY, not in first-seen order -- see the implementation note.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Index.TChartsIndex.QualifiedTarget (DRagLint.Charts.Index.pas), DRagLint.Charts.Index.TChartsIndex.ResolveMemberSelection (DRagLint.Charts.Index.pas), DRagLint.Charts.Q.Hierarchy.Emit (DRagLint.Charts.Q.Hierarchy.pas)</para>
    /// <para>Calls: DRagLint.Charts.Index.CompareGroupKeys, DRagLint.Charts.Index.DeclGroupKey, DRagLint.Charts.Index.TIndexRow.I, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/1, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.SetItem, System.Generics.Collections.TList.Sort/1, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Returns: TList&lt;TIndexRow&gt;.Create</para>
    /// <seealso cref="DRagLint.Charts.Index.CompareGroupKeys"/>
    /// <seealso cref="DRagLint.Charts.Index.DeclGroupKey"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SelectDeclarationRows(const pRows: TObjectList<TIndexRow>): TList<TIndexRow>;
    /// <summary>Where a qualified name lives, preferring the body line.</summary>
    /// <param name="pQName">Exact qualified name (SQL '=' -- case-sensitive, as in the PS).</param>
    /// <returns>The first matching symbol's location.</returns>
    /// <exception cref="EChartsIndex">'&lt;name&gt; is not in this index' when nothing matches.</exception>
    /// <remarks>
    /// Port of Get-SymbolLocation (Emit-Common.ps1:405). First row wins; more than
    /// one adds a NOTE line to Notes. PS trap closed: `[int]$null` is 0, so a NULL
    /// impl_start_line yields ImplStart 0 and FocusLine = DeclLine (I returns 0).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.TouchesTables.Emit (DRagLint.Charts.Q.TouchesTables.pas), DRagLint.Charts.Q.WhoCalls.EmitTree (DRagLint.Charts.Q.WhoCalls.pas)</para>
    /// <para>Calls: Default, DRagLint.Charts.Index.TChartsIndex.Query, DRagLint.Charts.Index.TChartsIndex.SqlText, DRagLint.Charts.Index.TIndexRow.I, DRagLint.Charts.Index.TIndexRow.S, System.Classes.TStrings.Add, System.Generics.Collections.TList.GetItem, System.SysUtils.Exception.Create/1, System.SysUtils.Format/2</para>
    /// <para>Returns: Default(TSymbolLocation)</para>
    /// <para>Reads: FNotes</para>
    /// <para>SQL: reads FILES, SYMBOLS</para>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Query"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.SqlText"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.S"/>
    /// <seealso cref="System.Classes.TStrings.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SymbolLocation(const pQName: string): TSymbolLocation;
    /// <summary>Resolves a member selection, REFUSING an ambiguous name.</summary>
    /// <param name="pQName">A qualified or bare name; one that nothing has in this spelling is matched without case.</param>
    /// <param name="pKinds">Acceptable kinds, any case; empty accepts every kind.</param>
    /// <param name="pAllowMissing">When True, nothing matching returns with pFound False
    /// instead of raising; ambiguity still raises.</param>
    /// <param name="pHint">Advice appended to the wrong-kind refusal (RESOLVE_HINT_DEFAULT is the PS default).</param>
    /// <param name="pFound">False only for the allowed-missing case.</param>
    /// <returns>The one member; Default(TMemberSelection) when pFound is False.</returns>
    /// <exception cref="EChartsIndex">Not in this index; ambiguous (with up to six candidates
    /// and '; +N more'); or the wrong kind (with pHint).</exception>
    /// <remarks>
    /// Port of Resolve-MemberSelection (Emit-Common.ps1:486) and Select-DeclarationRows
    /// (:448). PS traps closed: Group-Object on "qualified_name|generic_params" is
    /// case-insensitive (TIStringComparer.Ordinal dictionary), and Group-Object sorts its groups by key,
    /// case-insensitively (ICU root order, not first-seen -- so the six named candidates match);
    /// `-eq` for the exact qualified hit and `-contains` / `-notcontains` for kinds are
    /// case-insensitive (SameText); the qualified-name grouping behind "they share a
    /// qualified name" is case-insensitive too.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.MemberAccess.CollectMemberAccess (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassDiagram.Emit (DRagLint.Charts.Q.ClassDiagram.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas) (+11 more)</para>
    /// <para>Calls: Default, DRagLint.Charts.Index.AmbiguityText, DRagLint.Charts.Index.HasKind, DRagLint.Charts.Index.TChartsIndex.RowsNamed, DRagLint.Charts.Index.TChartsIndex.SelectDeclarationRows, DRagLint.Charts.Index.TIndexRow.I, DRagLint.Charts.Index.TIndexRow.S, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Clear (+9 more)</para>
    /// <para>Returns: Default(TMemberSelection)</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 65 lines (full implementation)</para>
    /// <para>Mutates: pFound (out)</para>
    /// <seealso cref="DRagLint.Charts.Index.AmbiguityText"/>
    /// <seealso cref="DRagLint.Charts.Index.HasKind"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.RowsNamed"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.SelectDeclarationRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveMemberSelection(const pQName: string; const pKinds: TArray<string>; pAllowMissing: Boolean;
      const pHint: string; out pFound: Boolean): TMemberSelection;
    /// <summary>The qualified name a typed target stands for: `Save` or `TShop.Save` for `Shop.TShop.Save`.</summary>
    /// <param name="pTyped">A name, a Class.Member or a qualified name, in any case.</param>
    /// <param name="pKinds">The kinds the question reads; other kinds count only when no symbol of these has the name.</param>
    /// <returns>The qualified name as the index spells it; pTyped itself when no symbol has that name, so that the question
    /// refuses it in its own words.</returns>
    /// <exception cref="EChartsIndex">Several qualified names fit; the text lists them with file and line.</exception>
    /// <remarks>Overloads share one qualified name, so they are one hit here.</remarks>
    function QualifiedTarget(const pTyped: string; const pKinds: TArray<string>): string;
    /// <summary>The refusal of a name that several symbols carry.</summary>
    /// <param name="pQName">The qualified name.</param>
    /// <returns>AmbiguityText over every symbol of exactly that qualified name; overloads are listed one by one.</returns>
    function SharedNameText(const pQName: string): string;
    /// <summary>Files that hold at least pMinCallRefs call references and no call edge.</summary>
    /// <param name="pMinCallRefs">Threshold on call references.</param>
    /// <returns>(path, call-ref count) pairs, most references first, then by path.</returns>
    /// <remarks>
    /// Port of Get-EdgelessFiles (Emit-Common.ps1:634); SQL and order key verbatim.
    /// A heuristic, not a cause -- see Get-EdgelessDisclosure.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.CrossesBoundary.Emit (DRagLint.Charts.Q.CrossesBoundary.pas), DRagLint.Charts.Q.ExceptionPaths.TExceptionPathsChart.DrawFocus (DRagLint.Charts.Q.ExceptionPaths.pas), DRagLint.Charts.Q.TestedBy.Emit (DRagLint.Charts.Q.TestedBy.pas)</para>
    /// <para>Calls: DRagLint.Charts.Index.TChartsIndex.AllRows, DRagLint.Charts.Index.TIndexRow.I, DRagLint.Charts.Index.TIndexRow.S, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TPair.Create, System.SysUtils.IntToStr/1</para>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
    /// <seealso cref="DRagLint.Charts.Index.TIndexRow.S"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="System.Generics.Collections.TPair.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EdgelessFiles(pMinCallRefs: Integer = EDGELESS_MIN_CALL_REFS): TArray<TPair<string, Integer>>;
    /// <summary>The one sentence every chart prints for EdgelessFiles.</summary>
    /// <param name="pRows">EdgelessFiles' result.</param>
    /// <returns>The disclosure naming up to three files and '+N more', or '' when empty.</returns>
    /// <remarks>
    /// Port of Get-EdgelessDisclosure (Emit-Common.ps1:658). States the observation,
    /// not the cause. PS trap closed: `$null` / an empty list read as healthy ('').
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.CrossesBoundary.Emit (DRagLint.Charts.Q.CrossesBoundary.pas), DRagLint.Charts.Q.ExceptionPaths.TExceptionPathsChart.DrawFocus (DRagLint.Charts.Q.ExceptionPaths.pas), DRagLint.Charts.Q.TestedBy.Emit (DRagLint.Charts.Q.TestedBy.pas)</para>
    /// <para>Calls: DRagLint.Charts.Text.FileNameOf, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: ''</para>
    /// <seealso cref="DRagLint.Charts.Text.FileNameOf"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function EdgelessDisclosure(const pRows: TArray<TPair<string, Integer>>): string;
    /// <summary>The JOIN that maps a refs row to its enclosing routine.</summary>
    /// <param name="pRefAlias">Alias of the refs (or member_accesses) table in the query.</param>
    /// <param name="pJoinAlias">Alias for the joined symbols row.</param>
    /// <returns>'LEFT JOIN symbols &lt;j&gt; ON &lt;j&gt;.id = &lt;r&gt;.enclosing_symbol_id'.</returns>
    /// <remarks>
    /// Port of the Join half of Get-EnclosingRoutineSql (Emit-Common.ps1:697); its
    /// Select half is just '&lt;j&gt;.qualified_name'.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.MemberAccess.SiteSql (DRagLint.Charts.MemberAccess.pas)</para>
    /// <para>Calls: System.SysUtils.Format/2</para>
    /// <para>Returns: Format('LEFT JOIN symbols %s ON %s.id = %s.enclosing_symbol_id', [pJoinAlias, pJoinAlias, pRefAlias])</para>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.AllRows"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallRefSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallSitesSql"/>
    /// <seealso cref="DRagLint.Charts.Index.TChartsIndex.CallsOnlySql"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function EnclosingRoutineJoin(const pRefAlias: string; const pJoinAlias: string = 'encl'): string;
    /// <summary>1.68 READ168 (GitHub #24): the predicate a chart that means "calls" adds over its
    /// call_edges alias -- (<alias>.edge_kind IS NULL), or '(1 = 1)' on an index written before 1.68.</summary>
    /// <param name="pAlias">The call_edges alias in the chart's SQL.</param>
    /// <returns>A parenthesised predicate, safe after AND / WHERE.</returns>
    function CallsOnlySql(const pAlias: string): string;
    /// <summary>CallSiteSql of DRagLint.Index.CallSites for this index: the refs row is a call, with or without parentheses.</summary>
    /// <param name="pRefAlias">Alias of refs in the caller's SQL.</param>
    /// <returns>A condition in parentheses.</returns>
    function CallSitesSql(const pRefAlias: string): string;
    /// <summary>The store behind the queries, for a reader shared with another consumer (the lint rules).</summary>
    /// <remarks>Owned by the index when it opened it, else by the caller of CreateOn: never free it through this property.</remarks>
    property Store: TSQLiteSymbolStore read FStore;
    /// <summary>The NOTE lines the PS wrote to the host, oldest first.</summary>
    property Notes: TStrings read FNotes;
  end;

/// <summary>PowerShell's Group-Object / Sort-Object key order for text: case-insensitive,
/// culture-aware (ICU root), weight by weight, then the shorter key first.</summary>
/// <param name="pA">First key.</param>
/// <param name="pB">Second key.</param>
/// <returns>Negative, zero or positive, as pA sorts before, with or after pB.</returns>
/// <remarks>
/// Zero only for keys equal ignoring ASCII case. Exact for 7-bit ASCII (measured on
/// 160k index keys); an approximation beyond it (see GROUP_KEY_ORDER). Public since step 2:
/// every `Sort-Object` / `Sort-Object -Unique` over names the SQL helpers port sorts with it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Chain.SortNames (DRagLint.Charts.Chain.pas), DRagLint.Charts.Index.TChartsIndex.SelectDeclarationRows (DRagLint.Charts.Index.pas), DRagLint.Charts.MemberAccess.GroupRoutines (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.Q.Architecture.Emit (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.Butterfly.GroupByKey (DRagLint.Charts.Q.Butterfly.pas) (+23 more)</para>
/// <para>Calls: DRagLint.Charts.Index.GroupKeyWeight</para>
/// <para>Returns: GroupKeyWeight(pA[K]) - GroupKeyWeight(pB[K]); Length(pA) - Length(pB)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.Charts.Index.GroupKeyWeight"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompareGroupKeys(const pA, pB: string): Integer;

implementation

uses
  System.Generics.Defaults
  , FireDAC.Stan.Option
  , DRagLint.Charts.Text
  , DRagLint.Core.Model
  , DRagLint.Index.CallSites
  ;

const
  { Select-Object -First 6 in the ambiguity refusal }
  CANDIDATE_CAP = 6;
  { Select-Object -First 3 in Get-EdgelessDisclosure }
  EDGELESS_NAMED = 3;

{ ---- TIndexRow ---- }

constructor TIndexRow.Create(const pNames, pValues: TArray<string>; const pNulls: TArray<Boolean>);
begin
  inherited Create;
  FNames:= pNames;
  FValues:= pValues;
  FNulls:= pNulls;
end;

function TIndexRow.IndexOf(const pCol: string): Integer;
begin
  for var K:= 0 to High(FNames) do
    if SameText(FNames[K], pCol) then
      Exit(K);
  Result:= -1;
end;

function TIndexRow.S(const pCol: string): string;
begin
  var K:= IndexOf(pCol);
  Result:= if (K < 0) or FNulls[K] then '' else FValues[K];
end;

procedure TIndexRow.Put(const pCol, pValue: string);
begin
  var K:= IndexOf(pCol);
  if K < 0 then
    Exit;
  FValues[K]:= pValue;
  FNulls[K]:= False;
end;

function TIndexRow.I(const pCol: string): Integer;
begin
  Result:= StrToIntDef(S(pCol), 0);
end;

function TIndexRow.Has(const pCol: string): Boolean;
begin
  Result:= IndexOf(pCol) >= 0;
end;

{ ---- TChartsIndex ---- }

constructor TChartsIndex.Create(const pDbPath: string);
begin
  inherited Create;
  FNotes:= TStringList.Create;
  FStore:= TSQLiteSymbolStore.CreateReadable(pDbPath, True);
  FOwnsStore:= True;
end;

constructor TChartsIndex.CreateOn(pStore: TSQLiteSymbolStore);
begin
  inherited Create;
  FNotes:= TStringList.Create;
  FStore:= pStore; { FOwnsStore stays False: the caller frees it }
end;

function TChartsIndex.Connection: TFDConnection;
begin
  Result:= FStore.GetConnection;
end;

destructor TChartsIndex.Destroy;
begin
  if FOwnsStore then FStore.Free;
  FNotes.Free;
  inherited Destroy;
end;

function TChartsIndex.Query(const pSql: string): TObjectList<TIndexRow>;
var
  Q: TFDQuery;
begin
  Result:= TObjectList<TIndexRow>.Create(True);
  try
    Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FStore.GetConnection;
      Q.FetchOptions.Mode:= fmAll;
      Q.SQL.Text:= pSql;
      Q.Open;
      var Names: TArray<string>;
      SetLength(Names, Q.FieldCount);
      for var K:= 0 to Q.FieldCount - 1 do
        Names[K]:= Q.Fields[K].FieldName;
      while not Q.Eof do
      begin
        var Values: TArray<string>;
        var Nulls: TArray<Boolean>;
        SetLength(Values, Q.FieldCount);
        SetLength(Nulls, Q.FieldCount);
        for var K:= 0 to Q.FieldCount - 1 do
        begin
          Nulls[K]:= Q.Fields[K].IsNull;
          Values[K]:= if Nulls[K] then '' else Q.Fields[K].AsString;
        end;
        Result.Add(TIndexRow.Create(Names, Values, Nulls));
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TChartsIndex.AllRows(const pSql, pOrderKey: string): TObjectList<TIndexRow>;
begin
  Result:= Query(pSql + ' ORDER BY ' + pOrderKey);
end;

class function TChartsIndex.SqlText(const pS: string): string;
begin
  Result:= StringReplace(pS, '''', '''''', [rfReplaceAll]);
end;

class function TChartsIndex.SqlInList(const pValues: TArray<string>): string;
var
  Quoted: TArray<string>;
begin
  SetLength(Quoted, Length(pValues));
  for var K:= 0 to High(pValues) do
    Quoted[K]:= '''' + SqlText(pValues[K]) + '''';
  Result:= string.Join(',', Quoted);
end;

function TChartsIndex.SymbolLocation(const pQName: string): TSymbolLocation;
begin
  Result:= Default(TSymbolLocation);
  var Rows:= Query(
    'SELECT s.id AS id, s.kind AS kind, s.start_line AS start_line,' + sLineBreak +
    '       s.impl_start_line AS impl_start_line, s.impl_end_line AS impl_end_line,' + sLineBreak +
    '       f.path AS path' + sLineBreak +
    '  FROM symbols s JOIN files f ON f.id = s.file_id' + sLineBreak +
    ' WHERE s.qualified_name = ''' + SqlText(pQName) + '''');
  try
    if Rows.Count = 0 then
      raise EChartsIndex.Create(pQName + ' is not in this index');
    var R:= Rows[0];
    if Rows.Count > 1 then
      FNotes.Add(Format('NOTE: %s resolves to %d symbols; using the first (id %s)', [pQName, Rows.Count, R.S('id')]));
    Result.Id:= R.I('id');
    Result.Kind:= R.S('kind');
    Result.Path:= R.S('path');
    Result.DeclLine:= R.I('start_line');
    Result.ImplStart:= R.I('impl_start_line');
    Result.ImplEnd:= R.I('impl_end_line');
    Result.FocusLine:= if Result.ImplStart <> 0 then Result.ImplStart else Result.DeclLine;
  finally
    Rows.Free;
  end;
end;

const
  { Group-Object's key order for 7-bit ASCII. PS TRAP: Group-Object SORTS ITS GROUPS BY KEY,
    case-insensitively and culture-aware (String.Compare with CurrentCulture + IgnoreCase,
    which on .NET 5+ is ICU root collation) -- it does NOT keep first-seen order. ICU root is
    neither ordinal nor CompareText nor Windows NLS (AnsiCompareText): '_' sorts before '.',
    and every punctuation mark and '|' before the digits and letters. This string is that
    order for printable ASCII, letters case-folded; measured 2026-10-11 by sorting 0x20..0x7E
    with [string]::Compare(a, b, en-US, IgnoreCase) under pwsh 7.6, and verified to reproduce
    Group-Object's order exactly on all 160k (qualified_name|generic_params) keys of the nine
    charts\scratch\db clones (OrdinalIgnoreCase disagreed on 38k of CLIENT's). }
  GROUP_KEY_ORDER = ' _-,;:!?.''"()[]{}@*/\&#%`^+<=>|~$0123456789abcdefghijklmnopqrstuvwxyz';
  { Weight base for any character outside GROUP_KEY_ORDER above the control range: after
    every ASCII weight, by code point. An approximation of ICU for non-ASCII -- index keys
    are identifiers and none of the 160k measured carried one. }
  GROUP_KEY_OTHER_BASE = 1000;

{ The ICU-root primary weight of one character, case-folded (see GROUP_KEY_ORDER).
  Control characters weigh their code point, below the space. }
function GroupKeyWeight(const pC: Char): Integer;
begin
  if Ord(pC) < Ord(' ') then
    Exit(Ord(pC));
  var C:= if CharInSet(pC, ['A'..'Z']) then Chr(Ord(pC) + (Ord('a') - Ord('A'))) else pC;
  var At:= Pos(C, GROUP_KEY_ORDER);
  Result:= if At > 0 then Ord(' ') + At else GROUP_KEY_OTHER_BASE + Ord(pC);
end;

function CompareGroupKeys(const pA, pB: string): Integer;
begin
  var N:= if Length(pA) < Length(pB) then Length(pA) else Length(pB);
  for var K:= 1 to N do
  begin
    Result:= GroupKeyWeight(pA[K]) - GroupKeyWeight(pB[K]);
    if Result <> 0 then
      Exit;
  end;
  Result:= Length(pA) - Length(pB);
end;

{ The Select-DeclarationRows group key: "qualified_name|generic_params". }
function DeclGroupKey(const pRow: TIndexRow): string;
begin
  Result:= pRow.S('qualified_name') + '|' + pRow.S('generic_params');
end;

{ Select-DeclarationRows (Emit-Common.ps1:448): per (qualified_name, generic_params) group
  -- case-insensitive, as Group-Object is -- the row with the widest end_line - start_line
  span, then the smallest start_line. A linear pick of that minimum keeps the first of
  equal rows, exactly what [0] of the PS's stable two-key Sort-Object returns (a group's
  members stay in input order). The groups are then SORTED BY KEY with CompareGroupKeys,
  because Group-Object sorts its groups by key, case-insensitively -- NOT first-seen order,
  which here would be the SQL's binary ORDER BY (uppercase before lowercase) and put e.g.
  MSCTYPES.ID ahead of abc.ID in the ambiguity refusal's six named candidates. Keys are
  unique per group, so the unstable TList.Sort cannot reorder ties. Rows are borrowed
  from pRows, not copied. }
class function TChartsIndex.SelectDeclarationRows(const pRows: TObjectList<TIndexRow>): TList<TIndexRow>;
var
  Slot: TDictionary<string, Integer>;
begin
  Result:= TList<TIndexRow>.Create;
  Slot:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  try
    for var R in pRows do
    begin
      var Key:= DeclGroupKey(R);
      var At: Integer;
      if not Slot.TryGetValue(Key, At) then
      begin
        Slot.Add(Key, Result.Count);
        Result.Add(R);
        Continue;
      end;
      var Best:= Result[At];
      var Span:= R.I('end_line') - R.I('start_line');
      var BestSpan:= Best.I('end_line') - Best.I('start_line');
      if (Span > BestSpan) or ((Span = BestSpan) and (R.I('start_line') < Best.I('start_line'))) then
        Result[At]:= R;
    end;
    Result.Sort(TComparer<TIndexRow>.Construct(
      function(const pLeft, pRight: TIndexRow): Integer
      begin
        Result:= CompareGroupKeys(DeclGroupKey(pLeft), DeclGroupKey(pRight));
      end));
  finally
    Slot.Free;
  end;
end;

function HasKind(const pKinds: TArray<string>; const pKind: string): Boolean;
begin
  { PS -contains is case-insensitive }
  for var K in pKinds do
    if SameText(K, pKind) then
      Exit(True);
  Result:= False;
end;

function DistinctQNames(const pRows: TList<TIndexRow>): Integer;
var
  Seen: THashSet<string>;
begin
  { PS Group-Object on qualified_name is case-insensitive }
  Seen:= THashSet<string>.Create(TIStringComparer.Ordinal);
  try
    for var R in pRows do
      Seen.Add(R.S('qualified_name'));
    Result:= Seen.Count;
  finally
    Seen.Free;
  end;
end;

function AmbiguityText(const pQName: string; const pCand: TList<TIndexRow>): string;
var
  Head: TArray<string>;
begin
  SetLength(Head, 0);
  for var K:= 0 to pCand.Count - 1 do
  begin
    if K >= CANDIDATE_CAP then
      Break;
    var R:= pCand[K];
    var G:= R.S('generic_params');
    Head:= Head + [R.S('qualified_name') + (if G <> '' then '<' + G + '>' else '') + ' at ' +
      FileNameOf(R.S('path')) + ':' + R.S('start_line')];
  end;
  var Tail:= if pCand.Count > CANDIDATE_CAP then Format('; +%d more', [pCand.Count - CANDIDATE_CAP]) else '';
  var Advice:= 'Pass a fully qualified name.';
  if DistinctQNames(pCand) = 1 then
  begin
    var Generic:= False;
    for var R in pCand do
      Generic:= Generic or (R.S('generic_params') <> '');
    Advice:= if Generic
      then 'They share a qualified name, so qualifying will not separate them -- they differ by generic parameters.'
      else 'They are overloads (or a repeated declaration) with one qualified name, so no spelling picks one of them.';
  end;
  Result:= Format('%s is ambiguous -- %d symbols share that name: %s%s. %s',
    [pQName, pCand.Count, string.Join('; ', Head), Tail, Advice]);
end;

function TChartsIndex.RowsNamed(const pTyped: string): TObjectList<TIndexRow>;
const
  COLUMNS = 'SELECT s.id AS id, s.kind AS kind, s.qualified_name AS qualified_name,' + sLineBreak +
    '       s.name AS name, s.start_line AS start_line, s.end_line AS end_line,' + sLineBreak +
    '       s.impl_start_line AS impl_start_line, s.impl_end_line AS impl_end_line,' + sLineBreak +
    '       s.prop_access AS prop_access, s.generic_params AS generic_params,' + sLineBreak +
    '       f.path AS path' + sLineBreak +
    '  FROM symbols s JOIN files f ON f.id = s.file_id' + sLineBreak;
  BY_NAME = ' ORDER BY s.qualified_name';
begin
  var Q:= SqlText(pTyped);
  Result:= Query(COLUMNS + ' WHERE s.qualified_name = ''' + Q + ''' COLLATE NOCASE OR s.name = ''' + Q + ''' COLLATE NOCASE' + BY_NAME);
  var Dot:= pTyped.LastIndexOf('.');
  if (Result.Count > 0) or (Dot < 0) then
    Exit;
  { Class.Member without its unit: the name index finds the member, the tail of the qualified name decides }
  FreeAndNil(Result);
  Result:= Query(COLUMNS + ' WHERE s.name = ''' + SqlText(pTyped.Substring(Dot + 1)) + ''' COLLATE NOCASE' + sLineBreak +
    '   AND substr(s.qualified_name, -' + IntToStr(Length(pTyped) + 1) + ') = ''.' + Q + ''' COLLATE NOCASE' + BY_NAME);
end;

{ The rows of pRows whose kind is one of pKinds; every row when that leaves none. The caller frees the list, not the rows. }
function RowsOfKinds(const pRows: TObjectList<TIndexRow>; const pKinds: TArray<string>): TObjectList<TIndexRow>;
begin
  Result:= TObjectList<TIndexRow>.Create(False);
  for var R in pRows do
    if HasKind(pKinds, R.S('kind')) then
      Result.Add(R);
  if Result.Count = 0 then
    Result.AddRange(pRows);
end;

function TChartsIndex.QualifiedTarget(const pTyped: string; const pKinds: TArray<string>): string;
begin
  Result:= pTyped;
  var Rows:= RowsNamed(pTyped);
  var Kept:= RowsOfKinds(Rows, pKinds);
  var Decls:= SelectDeclarationRows(Kept);
  try
    for var R in Decls do
      if SameText(R.S('qualified_name'), pTyped) then
        Exit(R.S('qualified_name'));
    if Decls.Count = 0 then
      Exit;
    if DistinctQNames(Decls) > 1 then
      raise EChartsIndex.Create(AmbiguityText(pTyped, Decls));
    Result:= Decls[0].S('qualified_name');
  finally
    Decls.Free;
    Kept.Free;
    Rows.Free;
  end;
end;

function TChartsIndex.SharedNameText(const pQName: string): string;
begin
  var Same:= TList<TIndexRow>.Create;
  var Rows:= RowsNamed(pQName);
  try
    for var R in Rows do
      if SameText(R.S('qualified_name'), pQName) then
        Same.Add(R);
    Result:= AmbiguityText(pQName, Same);
  finally
    Rows.Free;
    Same.Free;
  end;
end;

function TChartsIndex.ResolveMemberSelection(const pQName: string; const pKinds: TArray<string>;
  pAllowMissing: Boolean; const pHint: string; out pFound: Boolean): TMemberSelection;
begin
  pFound:= False;
  Result:= Default(TMemberSelection);
  var Rows:= RowsNamed(pQName);
  try
    if Rows.Count = 0 then
    begin
      if pAllowMissing then
        Exit;
      raise EChartsIndex.Create(pQName + ' is not in this index');
    end;
    { forward declarations are not alternatives to choose between }
    var Decls:= SelectDeclarationRows(Rows);
    var Exact:= TList<TIndexRow>.Create;
    var Cand:= TList<TIndexRow>.Create;
    try
      { PS -eq: an exact QUALIFIED hit wins, compared case-insensitively }
      for var R in Decls do
        if SameText(R.S('qualified_name'), pQName) then
          Exact.Add(R);
      Cand.AddRange(if Exact.Count > 0 then Exact else Decls);
      { narrow a BARE name to the asked kinds, only when that leaves something }
      if (Exact.Count = 0) and (Length(pKinds) > 0) then
      begin
        var OfKind:= TList<TIndexRow>.Create;
        try
          for var R in Cand do
            if HasKind(pKinds, R.S('kind')) then
              OfKind.Add(R);
          if OfKind.Count > 0 then
          begin
            Cand.Clear;
            Cand.AddRange(OfKind);
          end;
        finally
          OfKind.Free;
        end;
      end;
      if Cand.Count > 1 then
        raise EChartsIndex.Create(AmbiguityText(pQName, Cand));
      var R:= Cand[0];
      if (Length(pKinds) > 0) and not HasKind(pKinds, R.S('kind')) then
        raise EChartsIndex.CreateFmt('%s is a %s, not a %s -- %s',
          [R.S('qualified_name'), R.S('kind'), string.Join(' or ', pKinds), pHint]);
      Result.Id:= R.I('id');
      Result.Kind:= R.S('kind');
      Result.Path:= R.S('path');
      Result.QName:= R.S('qualified_name');
      Result.Name:= R.S('name');
      Result.PropAccess:= R.S('prop_access');
      Result.DeclLine:= R.I('start_line');
      Result.ImplStart:= R.I('impl_start_line');
      Result.ImplEnd:= R.I('impl_end_line');
      Result.FocusLine:= if Result.ImplStart <> 0 then Result.ImplStart else Result.DeclLine;
      pFound:= True;
    finally
      Cand.Free;
      Exact.Free;
      Decls.Free;
    end;
  finally
    Rows.Free;
  end;
end;

function TChartsIndex.EdgelessFiles(pMinCallRefs: Integer): TArray<TPair<string, Integer>>;
begin
  var Rows:= AllRows(
    'SELECT p, n FROM (' + sLineBreak +
    '  SELECT f.path AS p,' + sLineBreak +
    '         (SELECT COUNT(*) FROM refs r WHERE r.file_id = f.id AND r.kind = ''call'') AS n,' + sLineBreak +
    '         (SELECT COUNT(*) FROM call_edges ce JOIN refs r2 ON r2.id = ce.ref_id' + sLineBreak +
    '           WHERE r2.file_id = f.id) AS e' + sLineBreak +
    '    FROM files f)' + sLineBreak +
    ' WHERE n >= ' + IntToStr(pMinCallRefs) + ' AND e = 0', 'n DESC, p');
  try
    SetLength(Result, Rows.Count);
    for var K:= 0 to Rows.Count - 1 do
      Result[K]:= TPair<string, Integer>.Create(Rows[K].S('p'), Rows[K].I('n'));
  finally
    Rows.Free;
  end;
end;

class function TChartsIndex.EdgelessDisclosure(const pRows: TArray<TPair<string, Integer>>): string;
var
  Names: TArray<string>;
begin
  if Length(pRows) = 0 then
    Exit('');
  SetLength(Names, 0);
  for var K:= 0 to High(pRows) do
  begin
    if K >= EDGELESS_NAMED then
      Break;
    Names:= Names + [FileNameOf(pRows[K].Key)];
  end;
  var More:= if Length(pRows) > EDGELESS_NAMED then Format(' +%d more', [Length(pRows) - EDGELESS_NAMED]) else '';
  Result:= Format('%d file(s) here have call references but NO call edges (%s%s) -- either their calls all ' +
    'target code outside this index, or a partial resolve cleared them; either way, edges out of symbols in ' +
    'those files are missing', [Length(pRows), string.Join(', ', Names), More]);
end;

class function TChartsIndex.EnclosingRoutineJoin(const pRefAlias, pJoinAlias: string): string;
begin
  Result:= Format('LEFT JOIN symbols %s ON %s.id = %s.enclosing_symbol_id', [pJoinAlias, pJoinAlias, pRefAlias]);
end;

class function TChartsIndex.CallRefSql(const pAlias: string): string;
begin
  Result:= Format('(%0:s.kind = ''call'' OR (%0:s.kind = ''member-access'' AND %0:s.name_text IN (''ApplyUpdates'', ''ExecSQL'') AND NOT EXISTS ' +
    '(SELECT 1 FROM refs bc WHERE bc.file_id = %0:s.file_id AND bc.start_line = %0:s.start_line AND bc.start_col = %0:s.start_col ' +
    'AND bc.kind = ''call'')))', [pAlias]);
end;

function TChartsIndex.CallsOnlySql(const pAlias: string): string;
begin
  Result:= CallsOnlyEdgeSql(pAlias, FStore.HasCallEdgeKind);
end;

function TChartsIndex.CallSitesSql(const pRefAlias: string): string;
begin
  Result:= CallSiteSql(pRefAlias, FStore.HasCallEdgeKind);
end;

end.
