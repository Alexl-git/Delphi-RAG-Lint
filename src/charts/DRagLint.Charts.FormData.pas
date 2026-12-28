unit DRagLint.Charts.FormData;

{ drag-lint 1.66 -- lane CH2a: the data side of ONE form or data module, read from the index (dfm_objects,
  dfm_properties; nothing is parsed, nothing is extracted). Shared by the chart questions form-data-map and
  table-relations (its per-form filter).

  A form is found by its root object name (FDMForm), its form class (TFDMForm) or the base name of its .dfm
  (FDMForm, FDMForm.dfm, FDMForm.pas), case-insensitive; the first by path wins.

  Roles of a component (DFM shapes as V164.RepoFacts and V151.DFMB read them):
    dataset      class ending in Query, Table, DataSet, MemTable or StoredProc, or any object that states a table
                 (TableName, UpdateTableName, UpdateOptions.UpdateTableName), an SQL list or a MasterSource --
                 never a class ending in DataSource, Field, Provider or View
    data source  class ending in DataSource
    field        class ending in Field (a persistent field; its dataset is the parent object)
  The tables of a dataset: its table properties, and every table named right after FROM / JOIN / UPDATE / INTO in
  its SQL list (quotes, a schema prefix and a Paradox .db suffix dropped), upper case, first seen first. }

interface

uses
  System.Generics.Collections,
  DRagLint.Charts.Index;

type
  /// <summary>One component of a .dfm with its own (depth 0) properties.</summary>
  /// <remarks>
  /// A list property (SQL.Strings) holds its items joined by one space. Owned by its TFormDfm.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.Chain.StepDesignerTable (DRagLint.Charts.Chain.pas) ?, DRagLint.Charts.DataModule.RoleOf (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.DataModule.TDataModuleModel.BuildCodeAt (DRagLint.Charts.DataModule.pas), DRagLint.Charts.FormData.LoadFormDfm (DRagLint.Charts.FormData.pas) (+21 more)</para>
  /// <para>Used in units: DRagLint.Charts.Chain, DRagLint.Charts.DataModule, DRagLint.Charts.FormData, DRagLint.Charts.Trace.Anchor, DRagLint.V167.RCG4</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFormObject = class
  strict private
    FProps: TDictionary<string, string>;
    FOrdinal, FLine: Integer;
    FName, FClsName, FParentName: string;
  public
    /// <summary>Creates an object with no property.</summary>
    /// <param name="pOrdinal">dfm_objects.ordinal.</param>
    /// <param name="pLine">Where the object starts in the .dfm (1-based).</param>
    /// <param name="pName">Component name.</param>
    /// <param name="pClsName">Class name.</param>
    /// <param name="pParentName">The enclosing object; '' for the root.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.TDataModuleModel.BuildCodeAt (DRagLint.Charts.DataModule.pas), DRagLint.Charts.FormData.LoadFormDfm (DRagLint.Charts.FormData.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FOrdinal, FLine, FName, FClsName, FParentName, FProps</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.AddProp"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Destroy"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.FirstValue"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Value"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(pOrdinal, pLine: Integer; const pName, pClsName, pParentName: string);
    /// <summary>Frees the property map.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FProps</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.AddProp"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.FirstValue"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Value"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Sets a property (a later value of the same name is appended after one space: list items).</summary>
    /// <param name="pName">Dotted property name.</param>
    /// <param name="pValue">The value as stored.</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.SetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.FormData.LoadFormDfm (DRagLint.Charts.FormData.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FProps   Writes: FProps</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.SetItem"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddProp(const pName, pValue: string);
    /// <summary>The value of a property, case-insensitive.</summary>
    /// <param name="pName">Dotted property name.</param>
    /// <returns>The value; '' when the DFM does not state it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.FillComponents (DRagLint.Charts.DataModule.pas), DRagLint.Charts.FormData.TFormDfm.IsDataset (DRagLint.Charts.FormData.pas), DRagLint.Charts.FormData.TFormDfm.TablesOf (DRagLint.Charts.FormData.pas), DRagLint.Charts.FormData.TFormObject.FirstValue (DRagLint.Charts.FormData.pas), DRagLint.Charts.Q.DataModuleMap.TDataModuleMap.LoadEdges (DRagLint.Charts.Q.DataModuleMap.pas) (+7 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: ''</para>
    /// <para>Reads: FProps</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.AddProp"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Destroy"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.FirstValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Value(const pName: string): string;
    /// <summary>The first of several properties the DFM states.</summary>
    /// <param name="pNames">Dotted property names, in order of preference.</param>
    /// <returns>The value; '' when none is stated.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.FillComponents (DRagLint.Charts.DataModule.pas), DRagLint.Charts.DataModule.SqlHeadOf (DRagLint.Charts.DataModule.pas), DRagLint.Charts.FormData.TFormDfm.IsDataset (DRagLint.Charts.FormData.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadEdges (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadNodes (DRagLint.Charts.Q.FormDataMap.pas)</para>
    /// <para>Calls: DRagLint.Charts.FormData.TFormObject.Value, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Returns: ''; Value(N).Trim</para>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Value"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.AddProp"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FirstValue(const pNames: array of string): string;
    /// <summary>dfm_objects.ordinal.</summary>
    property Ordinal: Integer read FOrdinal;
    /// <summary>Where the object starts in the .dfm (1-based).</summary>
    property Line: Integer read FLine;
    /// <summary>Component name.</summary>
    property Name: string read FName;
    /// <summary>Class name.</summary>
    property ClsName: string read FClsName;
    /// <summary>The enclosing object; '' for the root.</summary>
    property ParentName: string read FParentName;
  end;

  /// <summary>One .dfm of the index with its components.</summary>
  /// <remarks>
  /// Owns its objects. Built by LoadFormDfm; read-only afterwards.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.Chain.StepDesignerTable (DRagLint.Charts.Chain.pas), DRagLint.Charts.DataModule.TDataModuleModel.BuildCodeAt (DRagLint.Charts.DataModule.pas), DRagLint.Charts.DataModule.TDataModuleReport.Create (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.FormData.LoadFormDfm (DRagLint.Charts.FormData.pas) (+15 more)</para>
  /// <para>Used in units: DRagLint.Charts.Chain, DRagLint.Charts.DataModule, DRagLint.Charts.FormData, DRagLint.Charts.Q.FormDataMap, DRagLint.Charts.Q.RoundTrip, DRagLint.Charts.Trace.Anchor</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFormDfm = class
  private
    { set by LoadFormDfm only }
    FObjects: TObjectList<TFormObject>;
    FFileId: Integer;
    FPath, FRootName, FRootClass: string;
  public
    /// <summary>Constructor: an empty form.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.TDataModuleModel.BuildCodeAt (DRagLint.Charts.DataModule.pas), DRagLint.Charts.FormData.LoadFormDfm (DRagLint.Charts.FormData.pas), DRagLint.Charts.FormData.TFormDfm.CreateCode (DRagLint.Charts.FormData.pas)</para>
    /// <para>Calls: System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FObjects</para>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.CreateCode"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Destroy"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Find"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.IsDataset"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <summary>A form with no .dfm, built from code (1.67 DATAMOD-2: a ViewModel or factory unit whose classes
    /// own datasets as fields); the caller adds one object per such field to Objects.</summary>
    /// <param name="pFileId">files.id of the .pas unit.</param>
    /// <param name="pPath">files.path of the .pas unit.</param>
    /// <param name="pRootName">The name the holder is known by (the class, or the unit when it declares several).</param>
    /// <param name="pRootClass">The holder class; '' for a unit-level holder.</param>
    constructor CreateCode(pFileId: Integer; const pPath, pRootName, pRootClass: string);
    /// <summary>Frees every object.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FObjects</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.CreateCode"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Find"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.IsDataset"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.IsDataSource"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Every component, root included, in DFM order.</summary>
    /// <returns>The owned list; do not free.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.FillComponents (DRagLint.Charts.DataModule.pas), DRagLint.Charts.DataModule.TDataModuleModel.BuildCodeAt (DRagLint.Charts.DataModule.pas), DRagLint.Charts.FormData.LoadFormDfm (DRagLint.Charts.FormData.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadEdges (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadNodes (DRagLint.Charts.Q.FormDataMap.pas) (+1 more)</para>
    /// <para>Returns: FObjects</para>
    /// <para>Reads: FObjects</para>
    /// <para>Owns returned: borrowed</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.CreateCode"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Destroy"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Find"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.IsDataset"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Objects: TObjectList<TFormObject>;
    /// <summary>The component of that name, case-insensitive.</summary>
    /// <param name="pName">Component name.</param>
    /// <returns>nil when the form has none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Chain.StepDesignerTable (DRagLint.Charts.Chain.pas), DRagLint.Charts.Q.DataModuleMap.TDataModuleMap.LoadEdges (DRagLint.Charts.Q.DataModuleMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.ExternalDetail (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadEdges (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.TargetNode (DRagLint.Charts.Q.FormDataMap.pas) (+2 more)</para>
    /// <para>Calls: System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Returns: nil; O</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Find(const pName: string): TFormObject;
    /// <summary>True for a dataset component (see the unit header).</summary>
    /// <param name="pObj">A component of this form.</param>
    /// <returns>False for nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.RoleOf (DRagLint.Charts.DataModule.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadEdges (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadNodes (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.TableRelations.TTableRelations.LoadForm (DRagLint.Charts.Q.TableRelations.pas)</para>
    /// <para>Calls: DRagLint.Charts.FormData.EndsWithAny, DRagLint.Charts.FormData.TFormObject.FirstValue, DRagLint.Charts.FormData.TFormObject.Value</para>
    /// <para>Returns: False</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Charts.FormData.EndsWithAny"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.FirstValue"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Value"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.CreateCode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsDataset(pObj: TFormObject): Boolean; static;
    /// <summary>True for a data source component (class ending in DataSource).</summary>
    /// <param name="pObj">A component of this form.</param>
    /// <returns>False for nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.RoleOf (DRagLint.Charts.DataModule.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.ExternalDetail (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadEdges (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadNodes (DRagLint.Charts.Q.FormDataMap.pas)</para>
    /// <para>Calls: System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.UpperCase/1</para>
    /// <para>Returns: (pObj &lt;&gt; nil) and UpperCase(pObj.ClsName).EndsWith(DATASOURCE_SUFFIX)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
    /// <seealso cref="System.SysUtils.UpperCase"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.CreateCode"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsDataSource(pObj: TFormObject): Boolean; static;
    /// <summary>True for a persistent field (class ending in Field).</summary>
    /// <param name="pObj">A component of this form.</param>
    /// <returns>False for nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.DataModule.RoleOf (DRagLint.Charts.DataModule.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadEdges (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadNodes (DRagLint.Charts.Q.FormDataMap.pas)</para>
    /// <para>Calls: System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.UpperCase/1</para>
    /// <para>Returns: (pObj &lt;&gt; nil) and UpperCase(pObj.ClsName).EndsWith(FIELD_SUFFIX)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
    /// <seealso cref="System.SysUtils.UpperCase"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Create"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.CreateCode"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsField(pObj: TFormObject): Boolean; static;
    /// <summary>The tables a dataset reads (see the unit header).</summary>
    /// <param name="pObj">A dataset of this form.</param>
    /// <returns>Upper-case table names, first seen first; empty when none is stated.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Chain.StepDesignerTable (DRagLint.Charts.Chain.pas), DRagLint.Charts.DataModule.FillComponents (DRagLint.Charts.DataModule.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.ExternalDetail (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.LoadNodes (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.TableRelations.TTableRelations.LoadForm (DRagLint.Charts.Q.TableRelations.pas)</para>
    /// <para>Calls: DRagLint.Charts.FormData.SqlTablesOf, DRagLint.Charts.FormData.TableKeyOf, DRagLint.Charts.FormData.TFormObject.Value, System.Classes.TStringList.Add, System.Classes.TStringList.Create/3, System.Classes.TStringList.IndexOf, System.Classes.TStrings.ToStringArray</para>
    /// <para>Returns: []; Seen.ToStringArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Charts.FormData.SqlTablesOf"/>
    /// <seealso cref="DRagLint.Charts.FormData.TableKeyOf"/>
    /// <seealso cref="DRagLint.Charts.FormData.TFormObject.Value"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function TablesOf(pObj: TFormObject): TArray<string>; static;
    /// <summary>files.id of the .dfm.</summary>
    property FileId: Integer read FFileId;
    /// <summary>files.path of the .dfm.</summary>
    property Path: string read FPath;
    /// <summary>The root object's name.</summary>
    property RootName: string read FRootName;
    /// <summary>The root object's class.</summary>
    property RootClass: string read FRootClass;
  end;

/// <summary>The .dfm a chart target names: root object name, form class or .dfm base name (case-insensitive).</summary>
/// <param name="pIndex">The open index.</param>
/// <param name="pTarget">The target as given; a .dfm / .pas extension is ignored.</param>
/// <returns>files.id of the .dfm, the first by path; -1 when none matches.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Chain.StepDesignerTable (DRagLint.Charts.Chain.pas), DRagLint.Charts.DataModule.TDataModuleModel.Find (DRagLint.Charts.DataModule.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.ExternalDetail (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.Run (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.TableRelations.TTableRelations.Run (DRagLint.Charts.Q.TableRelations.pas) (+2 more)</para>
/// <para>Calls: DRagLint.Charts.Index.TChartsIndex.Query, DRagLint.Charts.Index.TChartsIndex.SqlText, DRagLint.Charts.Index.TIndexRow.I, System.Generics.Collections.TList.GetItem, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Trim/0, System.SysUtils.UpperCase/1</para>
/// <para>Returns: NOT_FOUND; Rows[0].I('fid')</para>
/// <para>SQL: reads DFM_OBJECTS, FILES</para>
/// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Query"/>
/// <seealso cref="DRagLint.Charts.Index.TChartsIndex.SqlText"/>
/// <seealso cref="DRagLint.Charts.Index.TIndexRow.I"/>
/// <seealso cref="System.Generics.Collections.TList.GetItem"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindFormFile(pIndex: TChartsIndex; const pTarget: string): Integer;

/// <summary>Reads one .dfm of the index: its objects and their own properties.</summary>
/// <param name="pIndex">The open index.</param>
/// <param name="pFileId">files.id of the .dfm.</param>
/// <returns>A new form the caller frees; nil when the file has no object row.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Chain.StepDesignerTable (DRagLint.Charts.Chain.pas), DRagLint.Charts.DataModule.TDataModuleModel.Build (DRagLint.Charts.DataModule.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.ExternalDetail (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.Run (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.TableRelations.TTableRelations.LoadForm (DRagLint.Charts.Q.TableRelations.pas) (+2 more)</para>
/// <para>Calls: DRagLint.Charts.FormData.TFormDfm.Create, DRagLint.Charts.FormData.TFormDfm.Objects, DRagLint.Charts.FormData.TFormObject.AddProp, DRagLint.Charts.FormData.TFormObject.Create, DRagLint.Charts.Index.TChartsIndex.Query, DRagLint.Charts.Index.TIndexRow.I, DRagLint.Charts.Index.TIndexRow.S, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue (+6 more)</para>
/// <para>Returns: nil; TFormDfm.Create</para>
/// <para>SQL: reads DFM_OBJECTS, DFM_PROPERTIES, FILES</para>
/// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Create"/>
/// <seealso cref="DRagLint.Charts.FormData.TFormDfm.Objects"/>
/// <seealso cref="DRagLint.Charts.FormData.TFormObject.AddProp"/>
/// <seealso cref="DRagLint.Charts.FormData.TFormObject.Create"/>
/// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Query"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadFormDfm(pIndex: TChartsIndex; pFileId: Integer): TFormDfm;

/// <summary>A table property value as a bare upper-case table name: quotes, brackets, a schema prefix and a
/// Paradox .db suffix dropped.</summary>
/// <param name="pValue">TableName / UpdateTableName value.</param>
/// <returns>The table key; '' for a blank value.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.FormData.SqlTablesOf (DRagLint.Charts.FormData.pas), DRagLint.Charts.FormData.TFormDfm.TablesOf (DRagLint.Charts.FormData.pas), DRagLint.Charts.Q.LandsWhere.TLandsWhereChart.AddStatement (DRagLint.Charts.Q.LandsWhere.pas), DRagLint.Charts.Q.TableRelations.TTableRelations.Run (DRagLint.Charts.Q.TableRelations.pas), DRagLint.Charts.Trace.Anchor.TTraceAnchorResolver.DesignerTable (DRagLint.Charts.Trace.Anchor.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.GetLength, System.SysUtils.TStringHelper.LastIndexOf/1, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.Substring/2, System.SysUtils.TStringHelper.Trim/0, System.SysUtils.UpperCase/1</para>
/// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
/// <seealso cref="System.SysUtils.TStringHelper.GetLength"/>
/// <seealso cref="System.SysUtils.TStringHelper.LastIndexOf"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TableKeyOf(const pValue: string): string;

/// <summary>Text for a double-quoted DOT attribute (label, tooltip): backslash and double quote escaped.</summary>
/// <param name="pText">Plain text.</param>
/// <returns>The escaped text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.DataModuleMap.TDataModuleMap.BuildDot (DRagLint.Charts.Q.DataModuleMap.pas), DRagLint.Charts.Q.FormDataMap.TFormDataMap.BuildDot (DRagLint.Charts.Q.FormDataMap.pas), DRagLint.Charts.Q.TableRelations.TTableRelations.BuildDot (DRagLint.Charts.Q.TableRelations.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Replace/2</para>
/// <para>Returns: pText.Replace('\', '\\').Replace('"', '\"')</para>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DotEscape(const pText: string): string;

/// <summary>The tables an SQL text names after FROM, JOIN, UPDATE or INTO.</summary>
/// <param name="pSql">SQL text, whole or a part.</param>
/// <returns>Bare upper-case names, first seen first; empty when it names none.</returns>
function SqlTablesOf(const pSql: string): TArray<string>;

/// <summary>The line of the .dfm that states a property of a component.</summary>
/// <param name="pIndex">The open index.</param>
/// <param name="pForm">The form.</param>
/// <param name="pObj">A component of pForm.</param>
/// <param name="pName">The dotted property name.</param>
/// <returns>1-based; the first line of the component when the property has no row.</returns>
function DfmPropertyLine(pIndex: TChartsIndex; pForm: TFormDfm; pObj: TFormObject; const pName: string): Integer;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Generics.Defaults, System.RegularExpressions;

const
  NOT_FOUND = -1;
  ROOT_DEPTH = 0;
  PROP_DEPTH = 0;
  PARADOX_SUFFIX = '.DB';
  DATASET_SUFFIXES: array[0..4] of string = ('QUERY', 'TABLE', 'DATASET', 'MEMTABLE', 'STOREDPROC');
  NOT_DATASET_SUFFIXES: array[0..3] of string = ('DATASOURCE', 'FIELD', 'PROVIDER', 'VIEW');
  DATASOURCE_SUFFIX = 'DATASOURCE';
  FIELD_SUFFIX = 'FIELD';
  TABLE_PROPS: array[0..2] of string = ('TableName', 'UpdateTableName', 'UpdateOptions.UpdateTableName');
  SQL_PROPS: array[0..3] of string = ('SQL.Strings', 'SelectSQL.Strings', 'SQL', 'SelectSQL');
  PROP_MASTER = 'MasterSource';
  { FROM / JOIN / UPDATE / INTO, an optional "schema". prefix, then the table (group 1), quoted or not }
  SQL_TABLES_RX = '(?i)\b(?:FROM|JOIN|UPDATE|INTO)\s+(?:["\[]?[\w$]+["\]]?\.)?["\[]?([\w$]+)';

function EndsWithAny(const pText: string; const pSuffixes: array of string): Boolean;
begin
  Result:= False;
  var U:= UpperCase(pText);
  for var S in pSuffixes do
    if U.EndsWith(S) then
      Exit(True);
end;

function TableKeyOf(const pValue: string): string;
begin
  Result:= UpperCase(pValue.Trim).Replace('"', '').Replace('[', '').Replace(']', '').Replace('`', '');
  if Result.EndsWith(PARADOX_SUFFIX) then
    Result:= Result.Substring(0, Result.Length - PARADOX_SUFFIX.Length);
  var Dot:= Result.LastIndexOf('.');
  if Dot >= 0 then
    Result:= Result.Substring(Dot + 1);
end;

function SqlTablesOf(const pSql: string): TArray<string>;
begin
  Result:= [];
  for var M in TRegEx.Matches(pSql, SQL_TABLES_RX) do
  begin
    var T:= TableKeyOf(M.Groups[1].Value);
    if (T <> '') and not TArray.Contains<string>(Result, T) then
      Result:= Result + [T];
  end;
end;

function DfmPropertyLine(pIndex: TChartsIndex; pForm: TFormDfm; pObj: TFormObject; const pName: string): Integer;
begin
  Result:= pObj.Line;
  var Rows:= pIndex.Query(Format('SELECT start_line AS line FROM dfm_properties WHERE file_id = %d AND object_ordinal = %d AND depth = %d ' +
    'AND UPPER(name) = UPPER(''%s'') LIMIT 1', [pForm.FileId, pObj.Ordinal, PROP_DEPTH, TChartsIndex.SqlText(pName)]));
  try
    if Rows.Count > 0 then
      Result:= Rows[0].I('line');
  finally
    Rows.Free;
  end;
end;

function DotEscape(const pText: string): string;
begin
  Result:= pText.Replace('\', '\\').Replace('"', '\"');
end;

{ TFormObject }

constructor TFormObject.Create(pOrdinal, pLine: Integer; const pName, pClsName, pParentName: string);
begin
  inherited Create;
  FOrdinal:= pOrdinal;
  FLine:= pLine;
  FName:= pName;
  FClsName:= pClsName;
  FParentName:= pParentName;
  FProps:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
end;

destructor TFormObject.Destroy;
begin
  FProps.Free;
  inherited;
end;

procedure TFormObject.AddProp(const pName, pValue: string);
var
  Old: string;
begin
  if FProps.TryGetValue(pName, Old) then
    FProps[pName]:= Old + ' ' + pValue
  else
    FProps.Add(pName, pValue);
end;

function TFormObject.Value(const pName: string): string;
begin
  if not FProps.TryGetValue(pName, Result) then
    Result:= '';
end;

function TFormObject.FirstValue(const pNames: array of string): string;
begin
  Result:= '';
  for var N in pNames do
  begin
    Result:= Value(N).Trim;
    if Result <> '' then
      Exit;
  end;
end;

{ TFormDfm }

constructor TFormDfm.Create;
begin
  inherited Create;
  FObjects:= TObjectList<TFormObject>.Create(True);
end;

constructor TFormDfm.CreateCode(pFileId: Integer; const pPath, pRootName, pRootClass: string);
begin
  Create;
  FFileId:= pFileId;
  FPath:= pPath;
  FRootName:= pRootName;
  FRootClass:= pRootClass;
end;

destructor TFormDfm.Destroy;
begin
  FObjects.Free;
  inherited;
end;

function TFormDfm.Objects: TObjectList<TFormObject>;
begin
  Result:= FObjects;
end;

function TFormDfm.Find(const pName: string): TFormObject;
begin
  Result:= nil;
  for var O in FObjects do
    if SameText(O.Name, pName.Trim) then
      Exit(O);
end;

class function TFormDfm.IsDataSource(pObj: TFormObject): Boolean;
begin
  Result:= (pObj <> nil) and UpperCase(pObj.ClsName).EndsWith(DATASOURCE_SUFFIX);
end;

class function TFormDfm.IsField(pObj: TFormObject): Boolean;
begin
  Result:= (pObj <> nil) and UpperCase(pObj.ClsName).EndsWith(FIELD_SUFFIX);
end;

class function TFormDfm.IsDataset(pObj: TFormObject): Boolean;  // dl:ok method-order@17a0 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: carried from 1.66 (the line was only touched by LOOPZERO-DL); moving method bodies is a move-only refactor with a merge-conflict cost, out of scope for a lint pass
begin
  if (pObj = nil) or (pObj.ParentName = '') or EndsWithAny(pObj.ClsName, NOT_DATASET_SUFFIXES) then
    Exit(False);
  Result:= EndsWithAny(pObj.ClsName, DATASET_SUFFIXES) or (pObj.FirstValue(TABLE_PROPS) <> '') or
    (pObj.FirstValue(SQL_PROPS) <> '') or (pObj.Value(PROP_MASTER) <> '');
end;

class function TFormDfm.TablesOf(pObj: TFormObject): TArray<string>;
begin
  Result:= [];
  if pObj = nil then
    Exit;
  var Seen:= TStringList.Create(dupIgnore, False, False);
  try
    for var P in TABLE_PROPS do
    begin
      var T:= TableKeyOf(pObj.Value(P));
      if (T <> '') and (Seen.IndexOf(T) < 0) then
        Seen.Add(T);
    end;
    for var P in SQL_PROPS do
      for var T in SqlTablesOf(pObj.Value(P)) do
        if Seen.IndexOf(T) < 0 then
          Seen.Add(T);
    Result:= Seen.ToStringArray;
  finally
    Seen.Free;
  end;
end;

function FindFormFile(pIndex: TChartsIndex; const pTarget: string): Integer;
begin
  Result:= NOT_FOUND;
  var T:= pTarget.Trim;
  var Ext:= LowerCase(TPath.GetExtension(T));
  if (Ext = '.dfm') or (Ext = '.pas') then
    T:= TPath.GetFileNameWithoutExtension(T);
  if T = '' then
    Exit;
  var Q:= TChartsIndex.SqlText(UpperCase(T));
  var Rows:= pIndex.Query(
    'SELECT o.file_id AS fid, f.path AS p FROM dfm_objects o JOIN files f ON f.id = o.file_id' + sLineBreak +  // dl:ok sql-injection-concat@e234 -- REVIEWED 2026-12-03 CH2a: the one variable is the chart target through TChartsIndex.SqlText (quotes doubled) on a read-only index connection that has no parameter API
    ' WHERE o.depth = ' + IntToStr(ROOT_DEPTH) + sLineBreak +
    '   AND (UPPER(o.name) = ''' + Q + ''' OR UPPER(o.class_name) = ''' + Q + '''' + sLineBreak +
    '        OR UPPER(f.path) LIKE ''%\' + Q + '.DFM'')' + sLineBreak +
    ' ORDER BY CASE WHEN UPPER(o.name) = ''' + Q + ''' THEN 0 WHEN UPPER(o.class_name) = ''' + Q + ''' THEN 1 ELSE 2 END,' +
    ' f.path LIMIT 1');
  try
    if Rows.Count > 0 then
      Result:= Rows[0].I('fid');
  finally
    Rows.Free;
  end;
end;

function LoadFormDfm(pIndex: TChartsIndex; pFileId: Integer): TFormDfm;
begin
  Result:= nil;
  var Rows:= pIndex.Query(
    'SELECT o.ordinal AS ord, o.name AS n, o.class_name AS c, o.parent_name AS up, o.depth AS d,' + sLineBreak +
    '       o.start_line AS line, f.path AS p' + sLineBreak +
    '  FROM dfm_objects o JOIN files f ON f.id = o.file_id' + sLineBreak +
    ' WHERE o.file_id = ' + IntToStr(pFileId) + ' ORDER BY o.ordinal');
  try
    if Rows.Count = 0 then
      Exit;
    Result:= TFormDfm.Create;
    Result.FFileId:= pFileId;
    Result.FPath:= Rows[0].S('p');
    for var R in Rows do
    begin
      var O:= TFormObject.Create(R.I('ord'), R.I('line'), R.S('n'), R.S('c'), R.S('up'));
      Result.FObjects.Add(O);
      if (R.I('d') = ROOT_DEPTH) and (Result.RootName = '') then
      begin
        Result.FRootName:= O.Name;
        Result.FRootClass:= O.ClsName;
      end;
    end;
  finally
    Rows.Free;
  end;
  { own properties, and the items of a list property (children of a depth-0 property) joined onto it }
  var Props:= pIndex.Query(
    'SELECT p.object_ordinal AS ord, COALESCE(l.name, p.name) AS n, p.value_text AS v' + sLineBreak +
    '  FROM dfm_properties p' + sLineBreak +
    '  LEFT JOIN dfm_properties l ON l.file_id = p.file_id AND l.ordinal = p.parent AND l.depth = ' + IntToStr(PROP_DEPTH) + sLineBreak +
    ' WHERE p.file_id = ' + IntToStr(pFileId) + sLineBreak +
    '   AND (p.depth = ' + IntToStr(PROP_DEPTH) + ' OR l.ordinal IS NOT NULL)' + sLineBreak +
    ' ORDER BY p.ordinal');
  try
    var ByOrd:= TDictionary<Integer, TFormObject>.Create;
    try
      for var O in Result.Objects do
        ByOrd.AddOrSetValue(O.Ordinal, O);
      for var R in Props do
      begin
        var O: TFormObject;
        if ByOrd.TryGetValue(R.I('ord'), O) and (R.S('n') <> '') then
          O.AddProp(R.S('n'), R.S('v'));
      end;
    finally
      ByOrd.Free;
    end;
  finally
    Props.Free;
  end;
end;

end.