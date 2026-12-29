unit DRagLint.MenuDrift;

/// <summary>menu-drift (spec docs\superpowers\specs\2026-10-23-code-built-menu-reader-design.md,
/// sections 7 and 8): compares the code-built menu tree (DRagLint.MenuTree)
/// with the ide-menu surfaces of the feature registry and classifies every
/// difference as missing, moved or unregistered, plus notes.</summary>
/// <remarks>Engine only; the CLI verb menu-drift is a thin wrapper. Keys come
/// from MenuCaptionKey / MenuPathKey, which equal featuregen's CaptionKey /
/// MenuKey. Not thread-safe.</remarks>

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.MenuTree
  ;

type
  /// <summary>One ide-menu surface of the registry, or (dxBar spec decision 6)
  /// an app-menu surface of an application's registry.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuRegistry.AddSurface (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuRegistry.Create (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuRegistry.HasAppMenus (DRagLint.MenuDrift.pas)</para>
  /// <para>Used in units: DRagLint.MenuDrift</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRegistrySurface = record
    /// <summary>Id of the entry that owns the surface.</summary>
    EntryId: string;
    /// <summary>The path as written in the entry.</summary>
    Path   : string;
    /// <summary>Form class of an app-menu surface; '' for ide-menu.</summary>
    Form   : string;
    /// <summary>MenuFormPathKey(Form, Path).</summary>
    Key    : string;
  end;

  /// <summary>The registry side of the comparison: ide-menu surfaces and the
  /// exempted captions.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.MenuDrift.pas) ?, DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas), DRagLint.MenuDrift.AddEntrySurfaces (DRagLint.MenuDrift.pas) ?, DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.Workspace, DRagLint.MenuDrift</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMenuRegistry = class
  private
    FSurfaces: TList<TRegistrySurface>;
    FExempt  : TList<string>;
  public
    /// <summary><!-- drag-lint:auto sum -->---- TMenuRegistry ----</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FSurfaces, FExempt</para>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.AddSurface"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.Destroy"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.HasAppMenus"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.LoadFamilies"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FExempt, FSurfaces</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.AddSurface"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.Create"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.HasAppMenus"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.LoadFamilies"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.LoadFromDir"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Reads pDir\entries\*.json (surfaces of type ide-menu, and app-menu with its form), the family
    /// children of pDir\generated\manifest.json and pDir\exemptions.json (the keys of "captions").</summary>
    /// <param name="pDir">A features directory (the repo's features\, or a fixture's registry\).</param>
    /// <exception cref="EMenuDriftSetup">pDir\entries is missing or an entry is not valid JSON.</exception>
    /// <exception cref="EJSONParseException"><!-- drag-lint:auto exc -->via System.JSON.TJSONValue.ParseJSONValue</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadUserText, DRagLint.MenuDrift.AddEntrySurfaces, DRagLint.MenuDrift.TMenuRegistry.LoadFamilies, System.Generics.Collections.TList.Add, System.JSON.TJSONObject.GetEnumerator, System.JSON.TJSONObject.TEnumerator.GetCurrent, System.JSON.TJSONObject.TEnumerator.MoveNext, System.JSON.TJSONString.Value, System.JSON.TJSONValue.GetValue/2, System.JSON.TJSONValue.ParseJSONValue/3, System.JSON.TJSONValue.TryGetValue/2, System.SysUtils.Exception.CreateFmt, TJSONObject</para>
    /// <para>Reads: FExempt</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadUserText"/>
    /// <seealso cref="DRagLint.MenuDrift.AddEntrySurfaces"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.LoadFamilies"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.JSON.TJSONObject.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadFromDir(const pDir: string);
    /// <summary>Adds one surface (tests, or a loader).</summary>
    /// <param name="pEntryId">Owning entry id.</param>
    /// <param name="pPath">The path as written.</param>
    /// <param name="pForm">Form class of an app-menu surface; '' for ide-menu.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.MenuDrift.AddEntrySurfaces (DRagLint.MenuDrift.pas)</para>
    /// <para>Calls: DRagLint.MenuDrift.MenuFormPathKey, System.Generics.Collections.TList.Add</para>
    /// <para>Reads: FSurfaces</para>
    /// <seealso cref="DRagLint.MenuDrift.MenuFormPathKey"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.Create"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.Destroy"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.HasAppMenus"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddSurface(const pEntryId, pPath: string; const pForm: string = '');
    /// <summary>True when any surface is an app-menu one (has a form): menu-drift
    /// then compares the .dfm menus too (implies --with-dfm).</summary>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Reads: FSurfaces</para>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.AddSurface"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuRegistry.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasAppMenus: Boolean;
    /// <summary>Adds the ide-menu surfaces of the family children in a generated
    /// manifest.json ("families": { name: [ child entries ] }) -- e.g. the
    /// chart-questions children, one per Reports item. A missing file adds nothing.</summary>
    /// <param name="pManifest">Path of features\generated\manifest.json.</param>
    /// <exception cref="EJSONParseException"><!-- drag-lint:auto exc -->via System.JSON.TJSONValue.ParseJSONValue</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.MenuDrift.TMenuRegistry.LoadFromDir (DRagLint.MenuDrift.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadUserText, DRagLint.MenuDrift.AddEntrySurfaces, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONObject.GetEnumerator, System.JSON.TJSONObject.TEnumerator.GetCurrent, System.JSON.TJSONObject.TEnumerator.MoveNext, System.JSON.TJSONString.Value, System.JSON.TJSONValue.GetValue/2, System.JSON.TJSONValue.ParseJSONValue/3, System.JSON.TJSONValue.TryGetValue/2, TJSONArray, TJSONObject</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadUserText"/>
    /// <seealso cref="DRagLint.MenuDrift.AddEntrySurfaces"/>
    /// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
    /// <seealso cref="System.JSON.TJSONArray.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.JSON.TJSONArray.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadFamilies(const pManifest: string);
    /// <summary>The ide-menu surfaces, in load order.</summary>
    property Surfaces: TList<TRegistrySurface> read FSurfaces;
    /// <summary>Exempted captions as written.</summary>
    property Exempt: TList<string> read FExempt;
  end;

  /// <summary>A registered path the live tree does not have (spec 7).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.Create (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.ToJson (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.ToText (DRagLint.MenuDrift.pas)</para>
  /// <para>Used in units: DRagLint.MenuDrift</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDriftMissing = record
    Path : string;
    Entry: string;
    /// <summary>'renamed? -> ''caption''' when a live leaf under the same parent shares >= 12 leading key characters; else ''.</summary>
    Hint : string;
  end;

  /// <summary>A registered path whose leaf caption lives under another parent.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.Create (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.ToJson (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.ToText (DRagLint.MenuDrift.pas)</para>
  /// <para>Used in units: DRagLint.MenuDrift</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDriftMoved = record
    Path : string;
    Entry: string;
    NowAt: string;
  end;

  /// <summary>A live leaf no registry surface covers.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.Create (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.ToJson (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuDriftReport.ToText (DRagLint.MenuDrift.pas)</para>
  /// <para>Used in units: DRagLint.MenuDrift</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDriftUnregistered = record
    Path    : string;
    Handler : string;
    Source  : string;
    Skeleton: string;
  end;

  /// <summary>The drift report (spec 7/8). Owns its lists.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.MenuDrift.pas) ?, DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas) ?, DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Workspace, DRagLint.MenuDrift</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMenuDriftReport = class
  private
    FMissing     : TList<TDriftMissing>;
    FMoved       : TList<TDriftMoved>;
    FUnregistered: TList<TDriftUnregistered>;
    FNotes       : TList<string>;
  public
    /// <summary><!-- drag-lint:auto sum -->---- TMenuDriftReport ----</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FMissing, FMoved, FUnregistered, FNotes</para>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.Destroy"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.HasDrift"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.SummaryLine"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.ToJson"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FNotes, FUnregistered, FMoved, FMissing</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.Create"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.HasDrift"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.SummaryLine"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.ToJson"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.ToText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    property Missing: TList<TDriftMissing> read FMissing;
    property Moved: TList<TDriftMoved> read FMoved;
    property Unregistered: TList<TDriftUnregistered> read FUnregistered;
    property Notes: TList<string> read FNotes;
    /// <summary>True when any missing, moved or unregistered finding exists (notes never count).</summary>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (FMissing.Count &gt; 0) or
    /// (FMoved.Count &gt; 0) or (FUnregistered.Count &gt; 0).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas)</para>
    /// <para>Reads: FMissing, FMoved, FUnregistered</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.Create"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.Destroy"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.SummaryLine"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.ToJson"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.ToText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasDrift: Boolean;
    /// <summary>'menu-drift: missing=N unregistered=N moved=N notes=N'.</summary>
    /// <returns>The one-line drift summary.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.MenuDrift.TMenuDriftReport.ToText (DRagLint.MenuDrift.pas)</para>
    /// <para>Calls: System.SysUtils.Format/2</para>
    /// <para>Reads: FMissing, FUnregistered, FMoved, FNotes</para>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.Create"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.Destroy"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.HasDrift"/>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.ToJson"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SummaryLine: string;
    /// <summary>MISSING / MOVED / UNREGISTERED / NOTE lines, then the summary line.</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: SB.ToString.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas)</para>
    /// <para>Calls: DRagLint.MenuDrift.TMenuDriftReport.SummaryLine, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Reads: FMissing, FMoved, FUnregistered, FNotes</para>
    /// <seealso cref="DRagLint.MenuDrift.TMenuDriftReport.SummaryLine"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToText: string;
    /// <summary>menu-drift/1 JSON (spec 8).</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: O.Format(2).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas)</para>
    /// <para>Calls: DRagLint.Core.JsonFile.JsonDocText, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
    /// <para>Reads: FMissing, FMoved, FUnregistered, FNotes</para>
    /// <seealso cref="DRagLint.Core.JsonFile.JsonDocText"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="System.JSON.TJSONArray.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToJson: string;
  end;

  /// <summary>Raised when the registry cannot be read (the CLI maps it to exit 2).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas) ?, DRagLint.MenuDrift.TMenuRegistry.LoadFromDir (DRagLint.MenuDrift.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Workspace, DRagLint.MenuDrift</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EMenuDriftSetup = class(Exception);

/// <summary>Classifies the drift between a live tree and a registry (spec 7).</summary>
/// <param name="pTree">The live tree; only non-external roots are compared.</param>
/// <param name="pRegistry">The registry side.</param>
/// <returns>A new report; the caller owns it.</returns>
/// <remarks>
/// A registered path under a parent that holds a dynamic leaf is
/// never reported missing (the dynamic item may be it; its note says so).
/// Order inside a submenu is not compared.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Workspace.DoMenuDrift (DRagLint.CLI.Workspace.pas)</para>
/// <para>Calls: DRagLint.MenuDrift.CaptionMatch, DRagLint.MenuDrift.CollectContainers, DRagLint.MenuDrift.CollectStructural, DRagLint.MenuDrift.CommonPrefix, DRagLint.MenuDrift.JsonText, DRagLint.MenuDrift.LeafKey, DRagLint.MenuDrift.MenuFormPathKey, DRagLint.MenuDrift.ParentKey, DRagLint.MenuDrift.TMenuDriftReport.Create, DRagLint.MenuTree.MenuCaptionKey (+19 more)</para>
/// <para>Returns: TMenuDriftReport.Create</para>
/// <para>Complexity: 26 (cyclomatic, outer body), 133 lines (full implementation)</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.MenuDrift.CaptionMatch"/>
/// <seealso cref="DRagLint.MenuDrift.CollectContainers"/>
/// <seealso cref="DRagLint.MenuDrift.CollectStructural"/>
/// <seealso cref="DRagLint.MenuDrift.CommonPrefix"/>
/// <seealso cref="DRagLint.MenuDrift.JsonText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComputeMenuDrift(pTree: TMenuTree; pRegistry: TMenuRegistry): TMenuDriftReport;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.JsonFile, { JsonDocText }
  System.IOUtils
  , System.JSON
  ;

const
  MIN_CAPTION_PREFIX = 12;  { FeatureGen.Check.pas MIN_CAPTION_PREFIX: the same prefix rule }
  PATH_SEP = ' > ';

{ ---- TMenuRegistry ---- }

constructor TMenuRegistry.Create;
begin
  inherited Create;
  FSurfaces:= TList<TRegistrySurface>.Create;
  FExempt  := TList<string>.Create;
end;

destructor TMenuRegistry.Destroy;
begin
  FExempt.Free;
  FSurfaces.Free;
  inherited Destroy;
end;

/// <summary>The drift key of a path on a form: MenuPathKey(pPath), prefixed
/// with the lowercased form class and '|' when pForm is not ''. ide-menu
/// surfaces and code roots have no form, so their keys are unchanged.</summary>
/// <param name="pForm">Form class ('' for none).</param>
/// <param name="pPath">A display path.</param>
/// <returns>The key; an app-menu key never equals an ide-menu key.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.MenuDrift.CollectContainers (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.ComputeMenuDrift (DRagLint.MenuDrift.pas), DRagLint.MenuDrift.TMenuRegistry.AddSurface (DRagLint.MenuDrift.pas)</para>
/// <para>Calls: DRagLint.MenuTree.MenuPathKey, LowerCase</para>
/// <para>Returns: if pForm = '' then MenuPathKey(pPath)</para>
/// <seealso cref="DRagLint.MenuTree.MenuPathKey"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MenuFormPathKey(const pForm, pPath: string): string;
begin
  Result:= if pForm = '' then MenuPathKey(pPath) else LowerCase(pForm) + '|' + MenuPathKey(pPath);
end;

procedure TMenuRegistry.AddSurface(const pEntryId, pPath: string; const pForm: string = '');
var
  S: TRegistrySurface;
begin
  S.EntryId:= pEntryId;
  S.Path   := pPath;
  S.Form   := pForm;
  S.Key    := MenuFormPathKey(pForm, pPath);
  FSurfaces.Add(S);
end;

function TMenuRegistry.HasAppMenus: Boolean;
var
  S: TRegistrySurface;
begin
  Result:= False;
  for S in FSurfaces do
    if S.Form <> '' then Exit(True);
end;

{ an ide-menu surface, or an app-menu one with its form }
procedure AddEntrySurfaces(pReg: TMenuRegistry; const pId: string; pArr: TJSONArray);
var
  Item: TJSONValue;
  Typ : string;
begin
  for Item in pArr do
    if (Item is TJSONObject) and TJSONObject(Item).TryGetValue<string>('type', Typ) then
    begin
      if SameText(Typ, 'ide-menu') then pReg.AddSurface(pId, TJSONObject(Item).GetValue<string>('path', ''))
      else if SameText(Typ, 'app-menu') then
        pReg.AddSurface(pId, TJSONObject(Item).GetValue<string>('path', ''), TJSONObject(Item).GetValue<string>('form', ''));
    end;
end;

procedure TMenuRegistry.LoadFromDir(const pDir: string);
var
  F, Id     : string;
  V         : TJSONValue;
  Arr       : TJSONArray;
  Caps      : TJSONObject;
  Pair      : TJSONPair;
begin
  if not TDirectory.Exists(TPath.Combine(pDir, 'entries')) then
    raise EMenuDriftSetup.CreateFmt('registry has no entries folder: %s', [TPath.Combine(pDir, 'entries')]);
  for F in TDirectory.GetFiles(TPath.Combine(pDir, 'entries'), '*.json') do
  begin
    V:= TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(F));
    if (V is not TJSONObject) then
    begin
      V.Free;
      raise EMenuDriftSetup.CreateFmt('registry entry is not a JSON object: %s', [F]);
    end;
    try
      Id:= TJSONObject(V).GetValue<string>('id', TPath.GetFileNameWithoutExtension(F));
      if TJSONObject(V).TryGetValue<TJSONArray>('surfaces', Arr) then AddEntrySurfaces(Self, Id, Arr);
    finally
      V.Free;
    end;
  end;
  LoadFamilies(TPath.Combine(TPath.Combine(pDir, 'generated'), 'manifest.json'));
  F:= TPath.Combine(pDir, 'exemptions.json');
  if not TFile.Exists(F) then Exit;
  V:= TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(F));
  try
    if (V is TJSONObject) and TJSONObject(V).TryGetValue<TJSONObject>('captions', Caps) then
      for Pair in Caps do FExempt.Add(Pair.JsonString.Value);
  finally
    V.Free;
  end;
end;

procedure TMenuRegistry.LoadFamilies(const pManifest: string);
var
  V       : TJSONValue;
  Fams    : TJSONObject;
  Fam     : TJSONPair;
  Child   : TJSONValue;
  Arr     : TJSONArray;
  Id      : string;
begin
  if not TFile.Exists(pManifest) then Exit;
  V:= TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(pManifest));
  try
    if not ((V is TJSONObject) and TJSONObject(V).TryGetValue<TJSONObject>('families', Fams)) then Exit;
    for Fam in Fams do
      if Fam.JsonValue is TJSONArray then
        for Child in TJSONArray(Fam.JsonValue) do
          if (Child is TJSONObject) and TJSONObject(Child).TryGetValue<TJSONArray>('surfaces', Arr) then
          begin
            Id:= TJSONObject(Child).GetValue<string>('id', Fam.JsonString.Value);
            AddEntrySurfaces(Self, Id, Arr);
          end;
  finally
    V.Free;
  end;
end;

{ ---- TMenuDriftReport ---- }

constructor TMenuDriftReport.Create;
begin
  inherited Create;
  FMissing     := TList<TDriftMissing>.Create;
  FMoved       := TList<TDriftMoved>.Create;
  FUnregistered:= TList<TDriftUnregistered>.Create;
  FNotes       := TList<string>.Create;
end;

destructor TMenuDriftReport.Destroy;
begin
  FNotes.Free;
  FUnregistered.Free;
  FMoved.Free;
  FMissing.Free;
  inherited Destroy;
end;

function TMenuDriftReport.HasDrift: Boolean;
begin
  Result:= (FMissing.Count > 0) or (FMoved.Count > 0) or (FUnregistered.Count > 0);
end;

function TMenuDriftReport.SummaryLine: string;
begin
  Result:= Format('menu-drift: missing=%d unregistered=%d moved=%d notes=%d',
    [FMissing.Count, FUnregistered.Count, FMoved.Count, FNotes.Count]);
end;

function TMenuDriftReport.ToText: string;
var
  SB: TStringBuilder;
  M : TDriftMissing;
  V : TDriftMoved;
  U : TDriftUnregistered;
  N : string;
begin
  SB:= TStringBuilder.Create;
  try
    for M in FMissing do
    begin
      SB.Append('MISSING ').Append(M.Path).Append('  (entry ').Append(M.Entry).Append(')');
      if M.Hint <> '' then SB.Append('  ').Append(M.Hint);
      SB.Append(sLineBreak);
    end;
    for V in FMoved do
      SB.Append('MOVED ').Append(V.Path).Append('  (entry ').Append(V.Entry).Append(')  now at ').Append(V.NowAt).Append(sLineBreak);
    for U in FUnregistered do
    begin
      SB.Append('UNREGISTERED ').Append(U.Path).Append('  -> ').Append(U.Handler).Append('  (').Append(U.Source).Append(')').Append(sLineBreak);
      SB.Append('  skeleton: ').Append(U.Skeleton).Append(sLineBreak);
    end;
    for N in FNotes do SB.Append('NOTE ').Append(N).Append(sLineBreak);
    SB.Append(SummaryLine).Append(sLineBreak);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function TMenuDriftReport.ToJson: string;
var
  O, Row, Sum: TJSONObject;
  Arr        : TJSONArray;
  M          : TDriftMissing;
  V          : TDriftMoved;
  U          : TDriftUnregistered;
  N          : string;
begin
  O:= TJSONObject.Create;
  try
    O.AddPair('schema', 'menu-drift/1');
    Arr:= TJSONArray.Create;
    for M in FMissing do
    begin
      Row:= TJSONObject.Create;
      Row.AddPair('path', M.Path);
      Row.AddPair('entry', M.Entry);
      Row.AddPair('hint', M.Hint);
      Arr.AddElement(Row);
    end;
    O.AddPair('missing', Arr);
    Arr:= TJSONArray.Create;
    for V in FMoved do
    begin
      Row:= TJSONObject.Create;
      Row.AddPair('path', V.Path);
      Row.AddPair('entry', V.Entry);
      Row.AddPair('nowAt', V.NowAt);
      Arr.AddElement(Row);
    end;
    O.AddPair('moved', Arr);
    Arr:= TJSONArray.Create;
    for U in FUnregistered do
    begin
      Row:= TJSONObject.Create;
      Row.AddPair('path', U.Path);
      Row.AddPair('handler', U.Handler);
      Row.AddPair('source', U.Source);
      Row.AddPair('skeleton', U.Skeleton);
      Arr.AddElement(Row);
    end;
    O.AddPair('unregistered', Arr);
    Arr:= TJSONArray.Create;
    for N in FNotes do Arr.Add(N);
    O.AddPair('notes', Arr);
    Sum:= TJSONObject.Create;
    Sum.AddPair('missing', TJSONNumber.Create(FMissing.Count));
    Sum.AddPair('unregistered', TJSONNumber.Create(FUnregistered.Count));
    Sum.AddPair('moved', TJSONNumber.Create(FMoved.Count));
    Sum.AddPair('notes', TJSONNumber.Create(FNotes.Count));
    O.AddPair('summary', Sum);
    Result:= JsonDocText(O);
  finally
    O.Free;
  end;
end;

{ ---- ComputeMenuDrift ---- }

function ParentKey(const pPathKey: string): string;
var
  I: Integer;
begin
  I:= pPathKey.LastIndexOf(PATH_SEP);
  Result:= if I >= 0 then pPathKey.Substring(0, I) else '';
end;

function LeafKey(const pPathKey: string): string;
var
  I: Integer;
begin
  I:= pPathKey.LastIndexOf(PATH_SEP);
  Result:= if I >= 0 then pPathKey.Substring(I + Length(PATH_SEP)) else pPathKey;
end;

{ FeatureGen.Check RegistryCaptionMatch: equal, or one a prefix of the other
  with the shorter at least MIN_CAPTION_PREFIX characters. }
function CaptionMatch(const pA, pB: string): Boolean;
var
  Short: Integer;
begin
  if (pA = '') or (pB = '') then Exit(False);
  if pA = pB then Exit(True);
  Short:= if Length(pA) < Length(pB) then Length(pA) else Length(pB);
  Result:= (Short >= MIN_CAPTION_PREFIX) and (pA.StartsWith(pB) or pB.StartsWith(pA));
end;

function CommonPrefix(const pA, pB: string): Integer;
begin
  Result:= 0;
  while (Result < Length(pA)) and (Result < Length(pB)) and (pA.Chars[Result] = pB.Chars[Result]) do Inc(Result);
end;

function JsonText(const pS: string): string;
var
  S: TJSONString;
begin
  S:= TJSONString.Create(pS);
  try
    Result:= S.ToJSON;
  finally
    S.Free;
  end;
end;

{ stale-looking exemption (spec 7 note row): an exempted caption that the
  kind model now sees as a container / header / root -- it no longer needs exempting }
procedure CollectContainers(pNode: TMenuNode; const pPrefix, pForm: string; pAcc: TList<string>);
var
  C   : TMenuNode;
  Path: string;
begin
  Path:= if pPrefix = '' then pNode.DisplayCaption else pPrefix + PATH_SEP + pNode.DisplayCaption;
  if pNode.Kind in [mnkRoot, mnkSubmenu] then pAcc.Add(MenuFormPathKey(pForm, Path));
  for C in pNode.Children do CollectContainers(C, Path, pForm, pAcc);
end;

procedure CollectStructural(pNode: TMenuNode; pAcc: TDictionary<string, TMenuNodeKind>);
var
  C: TMenuNode;
begin
  if pNode.Kind in [mnkRoot, mnkSubmenu, mnkHeader] then pAcc.AddOrSetValue(pNode.CaptionKey, pNode.Kind);
  for C in pNode.Children do CollectStructural(C, pAcc);
end;

function ComputeMenuDrift(pTree: TMenuTree; pRegistry: TMenuRegistry): TMenuDriftReport;
var
  Live      : TList<TMenuLeaf>;
  L         : TMenuLeaf;
  LiveKeys  : TDictionary<string, Integer>;
  RegKeys   : TDictionary<string, Integer>;
  DynParents: TList<string>;
  MovedTo   : TList<string>;
  Containers: TList<string>;
  Struct    : TDictionary<string, TMenuNodeKind>;
  R         : TRegistrySurface;
  I, Best, P: Integer;
  K, PK, LK : string;
  Miss      : TDriftMissing;
  Mov       : TDriftMoved;
  Unr       : TDriftUnregistered;
  Covered   : Boolean;
  Exempt    : Boolean;
  E         : string;
  N         : TMenuNode;
  Kind      : TMenuNodeKind;
begin
  Result:= TMenuDriftReport.Create;
  Live      := TList<TMenuLeaf>.Create;
  LiveKeys  := TDictionary<string, Integer>.Create;
  RegKeys   := TDictionary<string, Integer>.Create;
  DynParents:= TList<string>.Create;
  MovedTo   := TList<string>.Create;
  Containers:= TList<string>.Create;
  Struct    := TDictionary<string, TMenuNodeKind>.Create;
  try
    for L in pTree.Leaves do
    begin
      if L.External then Continue;
      if L.Kind = mnkDynamic then
      begin
        DynParents.Add(MenuFormPathKey(L.Form, L.ParentPath));
        Continue;
      end;
      Live.Add(L);
      LiveKeys.AddOrSetValue(MenuFormPathKey(L.Form, L.Path), Live.Count - 1);
    end;
    for I:= 0 to pRegistry.Surfaces.Count - 1 do RegKeys.AddOrSetValue(pRegistry.Surfaces[I].Key, I);
    for N in pTree.Roots do CollectContainers(N, '', N.Form, Containers);

    { missing / moved }
    for R in pRegistry.Surfaces do
    begin
      { a path naming a live submenu is that submenu's own surface (drag-lint > Reports) }
      if (R.Key = '') or LiveKeys.ContainsKey(R.Key) or Containers.Contains(R.Key) then Continue;
      PK:= ParentKey(R.Key);
      LK:= LeafKey(R.Key);
      if DynParents.Contains(PK) then Continue;  { the dynamic item may be it; its note says so }
      Best:= -1;
      for I:= 0 to Live.Count - 1 do
        if (MenuCaptionKey(Live[I].Caption) = LK) and SameText(Live[I].Form, R.Form) then
        begin
          Best:= I;
          Break;
        end;
      if Best >= 0 then
      begin
        Mov.Path := R.Path;
        Mov.Entry:= R.EntryId;
        Mov.NowAt:= Live[Best].Path;
        Result.Moved.Add(Mov);
        MovedTo.Add(MenuFormPathKey(Live[Best].Form, Live[Best].Path));
        Continue;
      end;
      Miss.Path := R.Path;
      Miss.Entry:= R.EntryId;
      Miss.Hint := '';
      Best:= -1;
      P:= MIN_CAPTION_PREFIX - 1;
      for I:= 0 to Live.Count - 1 do
      begin
        K:= MenuFormPathKey(Live[I].Form, Live[I].Path);
        if (ParentKey(K) <> PK) or RegKeys.ContainsKey(K) then Continue;
        if CommonPrefix(LeafKey(K), LK) > P then
        begin
          P:= CommonPrefix(LeafKey(K), LK);
          Best:= I;
        end;
      end;
      if Best >= 0 then Miss.Hint:= 'renamed? -> ' + QuotedStr(Live[Best].Caption.Replace('&&', '&'));
      Result.Missing.Add(Miss);
    end;

    { unregistered }
    for L in Live do
    begin
      K:= MenuFormPathKey(L.Form, L.Path);
      if RegKeys.ContainsKey(K) or MovedTo.Contains(K) then Continue;
      Covered:= False;
      for R in pRegistry.Surfaces do
        if (ParentKey(R.Key) = ParentKey(K)) and CaptionMatch(LeafKey(R.Key), LeafKey(K)) then
        begin
          Covered:= True;
          Break;
        end;
      if Covered then Continue;
      Exempt:= False;
      for E in pRegistry.Exempt do
        if MenuCaptionKey(E) = MenuCaptionKey(L.Caption) then
        begin
          Exempt:= True;
          Break;
        end;
      if Exempt then Continue;
      Unr.Path    := L.Path;
      Unr.Handler := L.Handler;
      Unr.Source  := L.Source;
      Unr.Skeleton:= if L.Form = '' then '{ "type": "ide-menu", "path": ' + JsonText(L.Path) + ' }'
        else '{ "type": "app-menu", "form": ' + JsonText(L.Form) + ', "path": ' + JsonText(L.Path) + ' }';
      Result.Unregistered.Add(Unr);
    end;

    { notes: the tree's own (dynamic captions, unparented items), then stale-looking exemptions }
    for E in pTree.Notes do Result.Notes.Add(E);
    for N in pTree.Roots do CollectStructural(N, Struct);
    for E in pRegistry.Exempt do
      if Struct.TryGetValue(MenuCaptionKey(E), Kind) then
        Result.Notes.Add(Format('exemption %s is a %s in the live tree -- the kind model no longer needs it exempted',
          [QuotedStr(E), MenuKindName(Kind)]));
  finally
    Struct.Free;
    Containers.Free;
    MovedTo.Free;
    DynParents.Free;
    RegKeys.Free;
    LiveKeys.Free;
    Live.Free;
  end;
end;

end.
