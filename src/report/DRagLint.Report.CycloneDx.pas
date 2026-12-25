unit DRagLint.Report.CycloneDx;

{ drag-lint 1.56 -- lane SBOM-1: the CycloneDX 1.6 JSON document of the `sbom` verb.
  Pure: no database, no clock, no file but the catalogue. DRagLint.CLI.Sbom reads the indexes into a
  TSbomModel (units + uses edges); this unit groups the units into components and renders the document.

  GROUPING (one component per unit group), in this order for each unit:
    1. a unit WITH a path: the first catalogue row one of whose `paths` masks matches the path;
    2. a unit WITHOUT a path (no source in any index): the first row one of whose `units` patterns matches
       the name -- name-only evidence, said so on the component (drag-lint:attribution = unit-name);
    3. a first-party unit (the caller's ruling, or a row with "firstParty": true): the application itself;
    4. any other unit with a path: one component per DIRECTORY, supplier "unknown supplier";
    5. any other unit without a path: one component per unit, supplier "unknown supplier".
  Nothing is dropped: every unit of the model lands in exactly one group.

  v1 slice (owner ruling Q2, 2026-11-27): source closure only. The document says so itself: lifecycle
  pre-build, a compositions entry "incomplete", and the drag-lint:sbom:* metadata properties.

  SBOM-2 adds two optional inputs, both off by default (the plain document is byte-for-byte the v1 shape):
    MAP (TSbomModel.MapFile / LinkedUnits): every component and the application gain drag-lint:linked =
    yes | partial | no and one drag-lint:linkedUnit / drag-lint:notLinkedUnit property per unit. A unit the MAP
    does not name is reported as not linked, never dropped. Units the MAP names that no indexed source reaches
    are listed in the metadata (drag-lint:sbom:mapUnitNotInClosure).
    BSI (TSbomModel.Bsi): the fields of BSI TR-03183-2 beyond plain CycloneDX (SBOM creator, bsi:component:*
    file properties). A field that cannot be filled is NOT invented: it is left out and named as
    drag-lint:bsi:unfilled = "field: reason" on its component, counted in the metadata, and the
    "unknown supplier" placeholder is not written.

  SBOMVEX (1.61) adds a third optional input, VEX (TSbomModel.VexFile / Vulnerabilities): the caller analyses
  each known vulnerability against the index and this unit renders the CycloneDX `vulnerabilities` array --
  affects = the components of the vulnerable routines' units (the application when none is in the closure),
  analysis = the caller's state / justification / detail, one drag-lint:vex:routine property per routine. }

interface

uses
  System.Classes, System.JSON, System.Generics.Collections;

const
  /// <summary>The supplier name of a component no catalogue row describes.</summary>
  SBOM_UNKNOWN_SUPPLIER = 'unknown supplier';
  /// <summary>The CycloneDX specification version this unit writes.</summary>
  SBOM_SPEC_VERSION = '1.6';
  /// <summary>The CycloneDX version written when the document lists fonts: component.isExternal exists from it on.</summary>
  SBOM_SPEC_VERSION_FONTS = '1.7';

type
  /// <summary>One row of the library catalogue (rules\sbom-libraries.json).</summary>
  /// <remarks>
  /// Paths are file masks matched anywhere in a unit's full path (case-insensitive, `*` and `?`).
  /// Units are unit-name patterns (a trailing `*` = prefix, else the whole name) and are consulted ONLY
  /// for a unit that has no path.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CycloneDx.pas) ?, DRagLint.Report.CycloneDx.ReadRow (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomBuilder.ComponentJson (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomBuilder.GroupVersion (DRagLint.Report.CycloneDx.pas) ?, DRagLint.Report.CycloneDx.TSbomCatalogue.LoadFromFile (DRagLint.Report.CycloneDx.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Report.CycloneDx</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSbomLibrary = record
    Key              : string;
    Name             : string;
    Supplier         : string;
    Version          : string;
    VersionFromPath  : string;
    LicenseId        : string;
    LicenseName      : string;
    LicenseExpression: string;
    Purl             : string;
    Cpe              : string;
    Paths            : TArray<string>;
    Units            : TArray<string>;
    FirstParty       : Boolean;
  end;

  /// <summary>The library catalogue: which supplier / name / version / licence a unit group carries.</summary>
  /// <remarks>
  /// Not thread-safe. Immutable after LoadFromFile.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CycloneDx.pas) ?, DRagLint.CLI.Sbom.Execute (DRagLint.CLI.Sbom.pas), DRagLint.Report.CycloneDx.BuildCycloneDx (DRagLint.Report.CycloneDx.pas) ?, DRagLint.Report.CycloneDx.TSbomBuilder.Create (DRagLint.Report.CycloneDx.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.Sbom, DRagLint.Report.CycloneDx</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSbomCatalogue = class
  private
    FRows: TArray<TSbomLibrary>;
  public
    /// <summary>Reads and validates a catalogue file.</summary>
    /// <param name="pPath">The JSON file: an object with a "libraries" array.</param>
    /// <param name="pError">Receives the reason on False; '' on True.</param>
    /// <returns>False when the file is missing, is not JSON, has no "libraries" array, or a row has no
    /// "key" / "name", a duplicate key, an unknown member, or neither "paths" nor "units".</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Sbom.Execute (DRagLint.CLI.Sbom.pas)</para>
    /// <para>Calls: Default, DRagLint.Report.CycloneDx.ReadRow, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3 (+6 more)</para>
    /// <para>Returns: False; True</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 54 lines (full implementation)</para>
    /// <para>Reads: FRows   Writes: FRows</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Mutates: pError (out)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Report.CycloneDx.ReadRow"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LoadFromFile(const pPath: string; out pError: string): Boolean;
    /// <summary>The first row whose `paths` match a full file path.</summary>
    /// <param name="pPath">A unit's full path.</param>
    /// <returns>The row index, or -1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Report.CycloneDx.TSbomBuilder.Classify (DRagLint.Report.CycloneDx.pas)</para>
    /// <para>Calls: MatchesMask</para>
    /// <para>Returns: I; CNoRow</para>
    /// <para>Reads: FRows</para>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomCatalogue.LoadFromFile"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomCatalogue.MatchUnit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MatchPath(const pPath: string): Integer;
    /// <summary>The first row whose `units` match a unit name.</summary>
    /// <param name="pUnit">The unit name as written in a uses clause.</param>
    /// <returns>The row index, or -1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Report.CycloneDx.TSbomBuilder.Classify (DRagLint.Report.CycloneDx.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.GetLength, System.SysUtils.TStringHelper.StartsWith/2, System.SysUtils.TStringHelper.Substring/2</para>
    /// <para>Returns: I; CNoRow</para>
    /// <para>Reads: FRows</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
    /// <seealso cref="System.SysUtils.TStringHelper.GetLength"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MatchUnit(const pUnit: string): Integer;
    /// <summary>The rows in file order.</summary>
    property Rows: TArray<TSbomLibrary> read FRows;
  end;

  /// <summary>Where a unit of the closure was found.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomModel.AddUnit (DRagLint.Report.CycloneDx.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSbomUnitOrigin = (
    /// <summary>A source file of the project index.</summary>
    suoProject,
    /// <summary>A source file of a library index.</summary>
    suoLibrary,
    /// <summary>Named in a uses clause, with no source in any index given.</summary>
    suoSourceless);

  /// <summary>One unit of the compile closure.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CycloneDx.pas), DRagLint.CLI.Sbom.NoteMap (DRagLint.CLI.Sbom.pas), DRagLint.Report.CycloneDx.TSbomBuilder.Classify (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomModel.AddUnit (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomModel.Create (DRagLint.Report.CycloneDx.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.Sbom, DRagLint.Report.CycloneDx</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSbomUnit = record
    Name      : string;
    Path      : string;
    Origin    : TSbomUnitOrigin;
    FirstParty: Boolean;
  end;

  /// <summary>One uses edge between two units of the model, by unit index.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomBuilder.LinkDependencies (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomModel.AddEdge (DRagLint.Report.CycloneDx.pas), DRagLint.Report.CycloneDx.TSbomModel.Create (DRagLint.Report.CycloneDx.pas)</para>
  /// <para>Used in units: DRagLint.Report.CycloneDx</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSbomEdge = record
    FromUnit: Integer;
    ToUnit  : Integer;
  end;

  /// <summary>One known vulnerability with the verdict the caller read from the index (a VEX statement).</summary>
  /// <remarks>
  /// State is a CycloneDX impactAnalysisState ("not_affected" or "in_triage" from the sbom verb);
  /// Justification is an impactAnalysisJustification ("code_not_reachable", "code_not_present") or '' = none,
  /// and is written only with State "not_affected".
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.CycloneDx.pas) ?, DRagLint.CLI.Sbom.NoteVex (DRagLint.CLI.Sbom.pas) ?, DRagLint.CLI.Sbom.TSbomRun.AnalyseVex (DRagLint.CLI.Sbom.pas), DRagLint.Report.CycloneDx.TSbomBuilder.VulnerabilityJson (DRagLint.Report.CycloneDx.pas) ?, DRagLint.Report.CycloneDx.TSbomModel.Create (DRagLint.Report.CycloneDx.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.Sbom, DRagLint.Report.CycloneDx</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSbomVulnerability = record
    /// <summary>The vulnerability id as given (CVE-..., GHSA-..., a vendor id).</summary>
    Id: string;
    /// <summary>The source's name, or '' = no source member.</summary>
    SourceName: string;
    /// <summary>The source's URL, or ''.</summary>
    SourceUrl: string;
    /// <summary>The description as given, or ''.</summary>
    Description: string;
    /// <summary>Indexes (from TSbomModel.AddUnit) of the units that declare the vulnerable routines; empty =
    /// none is in the closure, the vulnerability is then stated against the application.</summary>
    AffectedUnits: TArray<Integer>;
    /// <summary>One line per routine: "Unit.Routine: verdict".</summary>
    Routines: TArray<string>;
    /// <summary>analysis.state.</summary>
    State: string;
    /// <summary>analysis.justification, or ''.</summary>
    Justification: string;
    /// <summary>analysis.detail: why, per routine, and what the method cannot see.</summary>
    Detail: string;
  end;

  /// <summary>One font the application asks Windows for (2.7 --fonts).</summary>
  TSbomFont = record
    /// <summary>The font name.</summary>
    Name: string;
    /// <summary>Number of places in the project that set it.</summary>
    Places: Integer;
  end;

  /// <summary>What the `sbom` verb read: the application, its units and their uses edges.</summary>
  /// <remarks>
  /// Owns its lists. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Sbom.pas) ?, DRagLint.CLI.Sbom.LoadMap (DRagLint.CLI.Sbom.pas) ?, DRagLint.CLI.Sbom.NoteMap (DRagLint.CLI.Sbom.pas) ?, DRagLint.CLI.Sbom.NoteVex (DRagLint.CLI.Sbom.pas) ?, DRagLint.CLI.Sbom.TSbomRun.Create (DRagLint.CLI.Sbom.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI.Sbom, DRagLint.Report.CycloneDx</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSbomModel = class
  private
    FUnits: TList<TSbomUnit>;
    FEdges: TList<TSbomEdge>;
    FAppName: string;
    FAppVersion: string;
    FExeName: string;
    FExeSha512: string;
    FToolVersion: string;
    FTimestamp: string;
    FSerialNumber: string;
    FLibraryIndexUsed: Boolean;
    FMapFile: string;
    FLinkedUnits: TStringList;
    FBsi: Boolean;
    FCreatorName: string;
    FCreatorEmail: string;
    FExeIsPe: Boolean;
    FVexFile: string;
    FVulnerabilities: TList<TSbomVulnerability>;
    FWithFonts: Boolean;
    FFonts: TArray<TSbomFont>;
    FUnknownFonts: Integer;
  public
    /// <summary>True when the fonts were read: the document is then CycloneDX 1.7.</summary>
    property WithFonts: Boolean read FWithFonts write FWithFonts;
    /// <summary>The fonts, one per name; needed by the application and not delivered with it.</summary>
    property Fonts: TArray<TSbomFont> read FFonts write FFonts;
    /// <summary>Number of places whose font the source does not tell.</summary>
    property UnknownFonts: Integer read FUnknownFonts write FUnknownFonts;
    /// <summary>The application name (metadata.component.name).</summary>
    property AppName: string read FAppName write FAppName;
    /// <summary>The application version, or '' = not stated (the member is then left out).</summary>
    property AppVersion: string read FAppVersion write FAppVersion;
    /// <summary>File name of the delivered executable, or ''.</summary>
    property ExeName: string read FExeName write FExeName;
    /// <summary>Lower-case hex SHA-512 of the delivered executable, or ''.</summary>
    property ExeSha512: string read FExeSha512 write FExeSha512;
    /// <summary>The drag-lint version (metadata.tools).</summary>
    property ToolVersion: string read FToolVersion write FToolVersion;
    /// <summary>UTC time stamp, ISO 8601 (metadata.timestamp).</summary>
    property Timestamp: string read FTimestamp write FTimestamp;
    /// <summary>The document serial number, `urn:uuid:...`.</summary>
    property SerialNumber: string read FSerialNumber write FSerialNumber;
    /// <summary>True when a library index was read, so library units were walked transitively.</summary>
    property LibraryIndexUsed: Boolean read FLibraryIndexUsed write FLibraryIndexUsed;
    /// <summary>File name of the linker MAP that was read, or '' = no MAP input (no linked properties are written).</summary>
    property MapFile: string read FMapFile write FMapFile;
    /// <summary>The units the MAP links, compared without case. Owned by the model; filled by the caller.</summary>
    property LinkedUnits: TStringList read FLinkedUnits;
    /// <summary>True = write the BSI TR-03183-2 fields and name what cannot be filled.</summary>
    property Bsi: Boolean read FBsi write FBsi;
    /// <summary>The SBOM creator's name (metadata.authors), or '' = not given.</summary>
    property CreatorName: string read FCreatorName write FCreatorName;
    /// <summary>The SBOM creator's e-mail address (metadata.authors), or '' = not given.</summary>
    property CreatorEmail: string read FCreatorEmail write FCreatorEmail;
    /// <summary>True when the file named by ExeName starts with the PE "MZ" header (the caller checked).</summary>
    property ExeIsPe: Boolean read FExeIsPe write FExeIsPe;
    /// <summary>File name of the VEX input that was read, or '' = no VEX input (no vulnerabilities member is written).</summary>
    property VexFile: string read FVexFile write FVexFile;
    /// <summary>The analysed vulnerabilities, in input order. Owned by the model; filled by the caller.</summary>
    property Vulnerabilities: TList<TSbomVulnerability> read FVulnerabilities;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Sbom.TSbomRun.Create (DRagLint.CLI.Sbom.pas)</para>
    /// <para>Calls: System.Classes.TStringList.Create/0, System.Classes.TStringList.SetCaseSensitive, System.Classes.TStringList.SetSorted, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Reads: FLinkedUnits   Writes: FUnits, FEdges, FLinkedUnits, FVulnerabilities</para>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <seealso cref="System.Classes.TStringList.SetCaseSensitive"/>
    /// <seealso cref="System.Classes.TStringList.SetSorted"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.AddEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FVulnerabilities, FLinkedUnits, FEdges, FUnits</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.AddEdge"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.AddUnit"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Adds one unit.</summary>
    /// <param name="pName">The unit name.</param>
    /// <param name="pPath">The source file path, or '' when the unit has none.</param>
    /// <param name="pOrigin">Where the unit came from (project index, library index, or named in a uses clause only).</param>
    /// <param name="pFirstParty">True for a unit of the project itself.</param>
    /// <returns>Its index, for AddEdge.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Sbom.TSbomRun.FileUnit (DRagLint.CLI.Sbom.pas), DRagLint.CLI.Sbom.TSbomRun.SourcelessUnit (DRagLint.CLI.Sbom.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add</para>
    /// <para>Returns: FUnits.Add(LUnit)</para>
    /// <para>Reads: FUnits</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.AddEdge"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.Create"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AddUnit(const pName, pPath: string; pOrigin: TSbomUnitOrigin; pFirstParty: Boolean): Integer;
    /// <summary>Adds one uses edge between two units added before.</summary>
    /// <param name="pFromUnit">Index (from AddUnit) of the unit that names the other in its uses clause.</param>
    /// <param name="pToUnit">Index (from AddUnit) of the used unit.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Sbom.TSbomRun.Follow (DRagLint.CLI.Sbom.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add</para>
    /// <para>Reads: FEdges</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.AddUnit"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.Create"/>
    /// <seealso cref="DRagLint.Report.CycloneDx.TSbomModel.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddEdge(pFromUnit, pToUnit: Integer);
    /// <summary>The units, in the order added.</summary>
    property Units: TList<TSbomUnit> read FUnits;
    /// <summary>The uses edges.</summary>
    property Edges: TList<TSbomEdge> read FEdges;
  end;

/// <summary>Renders the CycloneDX 1.6 document of a model.</summary>
/// <param name="pModel">The closure. Not modified.</param>
/// <param name="pCatalogue">The loaded library catalogue.</param>
/// <param name="pUnknown">Receives one line per component that no catalogue row describes: the
/// component's bom-ref, a tab, and the directory (or, for a unit without source, the unit name).</param>
/// <param name="pUnfilled">Receives, in BSI mode only, one line per BSI field that could not be filled: the
/// component's bom-ref (or "metadata"), a tab, and "field: reason". Empty otherwise.</param>
/// <returns>The document; the caller frees it. One component per unit group, every component with
/// a dependencies entry.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Sbom.Execute (DRagLint.CLI.Sbom.pas)</para>
/// <para>Calls: DRagLint.Report.CycloneDx.TSbomBuilder.Build, DRagLint.Report.CycloneDx.TSbomBuilder.Create</para>
/// <para>Returns: LBuilder.Build(pUnknown, pUnfilled)</para>
/// <seealso cref="DRagLint.Report.CycloneDx.TSbomBuilder.Build"/>
/// <seealso cref="DRagLint.Report.CycloneDx.TSbomBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildCycloneDx(const pModel: TSbomModel; const pCatalogue: TSbomCatalogue;
  out pUnknown, pUnfilled: TArray<string>): TJSONObject;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.IOUtils, System.Masks, System.RegularExpressions,
  System.Generics.Defaults;

const
  CNoRow = -1;
  CKeyApp = 'app';
  CRefApp = 'app:';
  CRefLib = 'lib:';
  CRefUnknownDir = 'unknown-dir:';
  CRefUnknownUnit = 'unknown-unit:';
  CTypeLibrary = 'library';
  CTypeApplication = 'application';
  CPropPrefix = 'drag-lint:';
  CJName = 'name';
  CJValue = 'value';
  CJVersion = 'version';
  CJType = 'type';
  CJBomRef = 'bom-ref';
  CJLicense = 'license';
  CJProperties = 'properties';
  CEvidenceSource = 'source';
  CEvidenceSourceless = 'sourceless';
  CEvidenceMixed = 'mixed';
  CAttributionPath = 'path';
  CAttributionUnitName = 'unit-name';
  CAttributionNone = 'none';
  CAttributionFirstParty = 'first-party';
  CScopeMapText = 'source closure of the project index, marked with the linker MAP (drag-lint:linked): units ' +
    'linked from DCUs that no indexed source names are listed only as sbom:mapUnitNotInClosure; runtime ' +
    'packages and DLLs are not listed';
  CBsiProfile = 'BSI TR-03183-2 fields written; what could not be filled is named per component as ' +
    'drag-lint:bsi:unfilled';
  CBsiPrefix = 'bsi:component:';
  CLinkedYes = 'yes';
  CLinkedPartial = 'partial';
  CLinkedNo = 'no';
  CMetadataRef = 'metadata';
  CReasonStatic = 'statically linked into the application: the component has no file of its own in the delivery';
  CReasonFont = 'a font is provided by the machine the application runs on, not by the delivery';
  CReasonNoExe = 'no delivered file given; pass --exe <file>';
  CScopeText = 'source closure of the project index; no MAP input: units linked from DCUs that no ' +
    'indexed source names, runtime packages and DLLs are not listed';
  CLibIndexYes = 'read: library units walked transitively';
  CLibIndexNo = 'none: direct uses only, library units attributed by name, their own uses not walked';
  CRowMembers: array[0..12] of string = ('key', 'name', 'supplier', 'version', 'versionFromPath',
    'licenseId', 'licenseName', 'licenseExpression', 'purl', 'cpe', 'paths', 'units', 'firstParty');

type
  TGroupKind = (gkApp, gkCatalogue, gkUnknownDir, gkUnknownUnit);

  { One component in the making. Owned by the builder's group list. }
  TSbomGroup = class
  private
    FKind         : TGroupKind;
    FRef          : string;
    FRow          : Integer;
    FDir          : string;
    FUnits        : TStringList;
    FPaths        : TStringList;
    FDeps         : TStringList;
    FHasSource    : Boolean;
    FHasSourceless: Boolean;
    FByUnitName   : Boolean;
  public
    constructor Create(pKind: TGroupKind; pRow: Integer);
    destructor Destroy; override;
    property Kind: TGroupKind read FKind;
    property Ref: string read FRef write FRef;
    property Row: Integer read FRow;
    property Dir: string read FDir write FDir;
    property Units: TStringList read FUnits;
    property Paths: TStringList read FPaths;
    property Deps: TStringList read FDeps;
    property HasSource: Boolean read FHasSource write FHasSource;
    property HasSourceless: Boolean read FHasSourceless write FHasSourceless;
    property ByUnitName: Boolean read FByUnitName write FByUnitName;
  end;

  { Groups the units of one model and renders the document. }
  TSbomBuilder = class  // dl:ok high-response@fa5f -- LINTFIX-A: one builder renders one document; its response set is the JSON-object calls of the component, dependency and metadata writers sharing the model and catalogue
  private
    FModel    : TSbomModel;
    FCatalogue: TSbomCatalogue;
    FGroups   : TObjectList<TSbomGroup>;
    FByKey    : TDictionary<string, TSbomGroup>;
    FUnitGroup: TArray<TSbomGroup>;
    FUsedRefs : TDictionary<string, Boolean>;
    FUnfilled : TList<string>;    function GroupFor(const pKey: string; pKind: TGroupKind; pRow: Integer): TSbomGroup;
    function Classify(const pUnit: TSbomUnit): TSbomGroup;
    function UniqueRef(const pRef: string): string;
    procedure AssignRefs;
    procedure LinkDependencies;
    function GroupVersion(const pGroup: TSbomGroup): string;
    function ComponentJson(const pGroup: TSbomGroup): TJSONObject;
    function AppJson(const pGroup: TSbomGroup): TJSONObject;
    function MetadataJson(const pApp: TSbomGroup): TJSONObject;
    procedure Unfilled(const pProps: TJSONArray; const pRef, pField, pReason: string);
    procedure LibraryBsiProps(const pProps: TJSONArray; const pRef: string; const pRow: TSbomLibrary;
      pHasVersion, pHasLicence: Boolean);
    procedure AppBsiProps(const pProps: TJSONArray; const pRef: string);
    function VulnerabilityJson(const pVuln: TSbomVulnerability; const pApp: TSbomGroup): TJSONObject;
    function FontJson(const pFont: TSbomFont; const pRef: string): TJSONObject;
  public
    constructor Create(const pModel: TSbomModel; const pCatalogue: TSbomCatalogue);
    destructor Destroy; override;
    function Build(out pUnknown, pUnfilled: TArray<string>): TJSONObject;
  end;

{ ---- model ---- }

constructor TSbomModel.Create;
begin
  inherited Create;
  FUnits:= TList<TSbomUnit>.Create;
  FEdges:= TList<TSbomEdge>.Create;
  FLinkedUnits:= TStringList.Create;
  FLinkedUnits.CaseSensitive:= False;
  FLinkedUnits.Sorted:= True;
  FLinkedUnits.Duplicates:= dupIgnore;
  FVulnerabilities:= TList<TSbomVulnerability>.Create;
end;

destructor TSbomModel.Destroy;
begin
  FVulnerabilities.Free;
  FLinkedUnits.Free;
  FEdges.Free;
  FUnits.Free;
  inherited;
end;

function TSbomModel.AddUnit(const pName, pPath: string; pOrigin: TSbomUnitOrigin; pFirstParty: Boolean): Integer;
var
  LUnit: TSbomUnit;
begin
  LUnit.Name:= pName;
  LUnit.Path:= pPath;
  LUnit.Origin:= pOrigin;
  LUnit.FirstParty:= pFirstParty;
  Result:= FUnits.Add(LUnit);
end;

procedure TSbomModel.AddEdge(pFromUnit, pToUnit: Integer);
var
  LEdge: TSbomEdge;
begin
  LEdge.FromUnit:= pFromUnit;
  LEdge.ToUnit:= pToUnit;
  FEdges.Add(LEdge);
end;

{ ---- catalogue ---- }

function StringMember(const pObj: TJSONObject; const pName: string): string;
var
  LValue: TJSONValue;
begin
  LValue:= pObj.GetValue(pName);
  Result:= if LValue is TJSONString then TJSONString(LValue).Value else '';
end;

{ The strings of an array member; False when the member exists and is not an array of strings. }
function StringArrayMember(const pObj: TJSONObject; const pName: string; out pItems: TArray<string>): Boolean;
var
  LValue, LItem: TJSONValue;
begin
  pItems:= nil;
  LValue:= pObj.GetValue(pName);
  if LValue = nil then
    Exit(True);
  if LValue is not TJSONArray then
    Exit(False);
  for LItem in TJSONArray(LValue) do
  begin
    if (LItem is not TJSONString) or (TJSONString(LItem).Value = '') then
      Exit(False);
    pItems:= pItems + [TJSONString(LItem).Value];
  end;
  Result:= True;
end;

function IsRowMember(const pName: string): Boolean;
var
  LKnown: string;
begin
  for LKnown in CRowMembers do
    if LKnown = pName then
      Exit(True);
  Result:= False;
end;

{ One catalogue row from its JSON object; False with pError set when the row is not usable. }
function ReadRow(const pObj: TJSONObject; out pRow: TSbomLibrary; out pError: string): Boolean;
var
  LPair: TJSONPair;
  LFirst: TJSONValue;
begin
  pRow:= Default(TSbomLibrary);
  pError:= '';
  for LPair in pObj do
    if not IsRowMember(LPair.JsonString.Value) then
    begin
      pError:= Format('row "%s" has an unknown member "%s"', [StringMember(pObj, 'key'), LPair.JsonString.Value]);
      Exit(False);
    end;
  pRow.Key:= StringMember(pObj, 'key');
  pRow.Name:= StringMember(pObj, CJName);
  if (pRow.Key = '') or (pRow.Name = '') then
  begin
    pError:= 'a row needs a "key" and a "name"';
    Exit(False);
  end;
  pRow.Supplier:= StringMember(pObj, 'supplier');
  pRow.Version:= StringMember(pObj, CJVersion);
  pRow.VersionFromPath:= StringMember(pObj, 'versionFromPath');
  pRow.LicenseId:= StringMember(pObj, 'licenseId');
  pRow.LicenseName:= StringMember(pObj, 'licenseName');
  pRow.LicenseExpression:= StringMember(pObj, 'licenseExpression');
  pRow.Purl:= StringMember(pObj, 'purl');
  pRow.Cpe:= StringMember(pObj, 'cpe');
  LFirst:= pObj.GetValue('firstParty');
  pRow.FirstParty:= LFirst is TJSONTrue;
  if not (StringArrayMember(pObj, 'paths', pRow.Paths) and StringArrayMember(pObj, 'units', pRow.Units)) then
  begin
    pError:= Format('row "%s": "paths" and "units" must be arrays of non-empty strings', [pRow.Key]);
    Exit(False);
  end;
  if (Length(pRow.Paths) = 0) and (Length(pRow.Units) = 0) then
  begin
    pError:= Format('row "%s" has neither "paths" nor "units": it can never match', [pRow.Key]);
    Exit(False);
  end;
  Result:= True;
end;

function TSbomCatalogue.LoadFromFile(const pPath: string; out pError: string): Boolean;
var
  LRoot, LLibs, LItem: TJSONValue;
  LRow: TSbomLibrary;
  LSeen: TDictionary<string, Boolean>;
begin
  FRows:= nil;
  pError:= '';
  if not FileExists(pPath) then
  begin
    pError:= 'library catalogue not found: ' + pPath;
    Exit(False);
  end;
  LRoot:= nil;
  try
    LRoot:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(pPath, TEncoding.UTF8));
  except
    on E: Exception do
      pError:= E.Message;
  end;
  if LRoot = nil then
  begin
    pError:= 'library catalogue is not valid JSON: ' + pPath + (if pError <> '' then ' (' + pError + ')' else '');
    Exit(False);
  end;
  LSeen:= TDictionary<string, Boolean>.Create;
  try
    LLibs:= if LRoot is TJSONObject then TJSONObject(LRoot).GetValue('libraries') else nil;
    if LLibs is not TJSONArray then
    begin
      pError:= 'library catalogue has no "libraries" array: ' + pPath;
      Exit(False);
    end;
    for LItem in TJSONArray(LLibs) do
    begin
      LRow:= Default(TSbomLibrary);
      if LItem is not TJSONObject then
        pError:= 'a "libraries" item is not an object'
      else if ReadRow(TJSONObject(LItem), LRow, pError) and LSeen.ContainsKey(LowerCase(LRow.Key)) then
        pError:= Format('duplicate row key "%s"', [LRow.Key]);
      if pError <> '' then
      begin
        pError:= 'library catalogue ' + pPath + ': ' + pError;
        FRows:= nil;
        Exit(False);
      end;
      LSeen.Add(LowerCase(LRow.Key), True);
      FRows:= FRows + [LRow];
    end;
    Result:= True;
  finally
    LSeen.Free;
    LRoot.Free;
  end;
end;

function TSbomCatalogue.MatchPath(const pPath: string): Integer;
var
  I: Integer;
  LMask: string;
begin
  for I:= 0 to High(FRows) do
    for LMask in FRows[I].Paths do
      if MatchesMask(pPath, '*' + LMask + '*') then
        Exit(I);
  Result:= CNoRow;
end;

function TSbomCatalogue.MatchUnit(const pUnit: string): Integer;
var
  I: Integer;
  LPattern: string;
begin
  for I:= 0 to High(FRows) do
    for LPattern in FRows[I].Units do
      if LPattern.EndsWith('*') then
      begin
        if pUnit.StartsWith(LPattern.Substring(0, LPattern.Length - 1), True) then
          Exit(I);
      end
      else if SameText(LPattern, pUnit) then
        Exit(I);
  Result:= CNoRow;
end;

{ ---- groups ---- }

constructor TSbomGroup.Create(pKind: TGroupKind; pRow: Integer);
begin
  inherited Create;
  FKind:= pKind;
  FRow:= pRow;
  FUnits:= TStringList.Create;
  FUnits.CaseSensitive:= False;
  FPaths:= TStringList.Create;
  FDeps:= TStringList.Create;
end;

destructor TSbomGroup.Destroy;
begin
  FDeps.Free;
  FPaths.Free;
  FUnits.Free;
  inherited;
end;

constructor TSbomBuilder.Create(const pModel: TSbomModel; const pCatalogue: TSbomCatalogue);
begin
  inherited Create;
  FModel:= pModel;
  FCatalogue:= pCatalogue;
  FGroups:= TObjectList<TSbomGroup>.Create(True);
  FByKey:= TDictionary<string, TSbomGroup>.Create;
  FUsedRefs:= TDictionary<string, Boolean>.Create;
  FUnfilled:= TList<string>.Create;
end;

destructor TSbomBuilder.Destroy;
begin
  FUnfilled.Free;
  FUsedRefs.Free;
  FByKey.Free;
  FGroups.Free;
  inherited;
end;

function TSbomBuilder.GroupFor(const pKey: string; pKind: TGroupKind; pRow: Integer): TSbomGroup;
begin
  if not FByKey.TryGetValue(pKey, Result) then
  begin
    Result:= TSbomGroup.Create(pKind, pRow);
    FGroups.Add(Result);
    FByKey.Add(pKey, Result);
  end;
end;

function TSbomBuilder.Classify(const pUnit: TSbomUnit): TSbomGroup;
var
  LRow: Integer;
  LByName: Boolean;
begin
  LByName:= pUnit.Path = '';
  LRow:= if LByName then FCatalogue.MatchUnit(pUnit.Name) else FCatalogue.MatchPath(pUnit.Path);
  if (LRow <> CNoRow) and not FCatalogue.Rows[LRow].FirstParty then
  begin
    Result:= GroupFor('row:' + IntToStr(LRow), gkCatalogue, LRow);
    Result.ByUnitName:= Result.ByUnitName or LByName;
  end
  else if (LRow <> CNoRow) or pUnit.FirstParty then
    Result:= GroupFor(CKeyApp, gkApp, CNoRow)
  else if LByName then
    Result:= GroupFor('unit:' + LowerCase(pUnit.Name), gkUnknownUnit, CNoRow)
  else
  begin
    Result:= GroupFor('dir:' + LowerCase(ExtractFileDir(pUnit.Path)), gkUnknownDir, CNoRow);
    Result.Dir:= ExtractFileDir(pUnit.Path);
  end;
  Result.Units.Add(pUnit.Name);
  if LByName then
    Result.HasSourceless:= True
  else
  begin
    Result.HasSource:= True;
    Result.Paths.Add(pUnit.Path);
  end;
end;

function TSbomBuilder.UniqueRef(const pRef: string): string;
var
  LNext: Integer;
begin
  Result:= pRef;
  LNext:= 1;
  while FUsedRefs.ContainsKey(LowerCase(Result)) do
  begin
    Inc(LNext);
    Result:= pRef + '#' + IntToStr(LNext);
  end;
  FUsedRefs.Add(LowerCase(Result), True);
end;

{ The last two segments of a directory, '/'-joined: "AcmeWidgets/Source". }
function DirLabel(const pDir: string): string;
var
  LLeaf, LParent: string;
begin
  LLeaf:= ExtractFileName(pDir);
  LParent:= ExtractFileName(ExtractFileDir(pDir));
  Result:= if LParent <> '' then LParent + '/' + LLeaf else LLeaf;
end;

procedure TSbomBuilder.AssignRefs;
var
  LGroup: TSbomGroup;
begin
  { Sorted first, so a '#2' suffix lands on the same directory in every run. }
  FGroups.Sort(TComparer<TSbomGroup>.Construct(
    function(const pLeft, pRight: TSbomGroup): Integer
    begin
      Result:= Ord(pLeft.Kind) - Ord(pRight.Kind);
      if Result = 0 then
        Result:= pLeft.Row - pRight.Row;
      if Result = 0 then
        Result:= CompareText(pLeft.Dir, pRight.Dir);
      if (Result = 0) and (pLeft.Units.Count > 0) and (pRight.Units.Count > 0) then
        Result:= CompareText(pLeft.Units[0], pRight.Units[0]);
    end));
  for LGroup in FGroups do
  begin
    LGroup.Units.Sort;
    case LGroup.Kind of
      gkApp        : LGroup.Ref:= UniqueRef(CRefApp + FModel.AppName);
      gkCatalogue  : LGroup.Ref:= UniqueRef(CRefLib + FCatalogue.Rows[LGroup.Row].Key);
      gkUnknownDir : LGroup.Ref:= UniqueRef(CRefUnknownDir + DirLabel(LGroup.Dir));
      gkUnknownUnit: LGroup.Ref:= UniqueRef(CRefUnknownUnit + LGroup.Units[0]);
    end;
  end;
end;

procedure TSbomBuilder.LinkDependencies;
var
  LEdge: TSbomEdge;
  LFrom, LTo: TSbomGroup;
  LGroup: TSbomGroup;
begin
  for LGroup in FGroups do
  begin
    LGroup.Deps.Sorted:= True;
    LGroup.Deps.Duplicates:= dupIgnore;
  end;
  for LEdge in FModel.Edges do
  begin
    LFrom:= FUnitGroup[LEdge.FromUnit];
    LTo:= FUnitGroup[LEdge.ToUnit];
    if LFrom <> LTo then
      LFrom.Deps.Add(LTo.Ref);
  end;
end;

function TSbomBuilder.GroupVersion(const pGroup: TSbomGroup): string;
var
  LRow: TSbomLibrary;
  LPath, LFound: string;
  LMatch: TMatch;
begin
  Result:= '';
  if pGroup.Kind <> gkCatalogue then
    Exit;
  LRow:= FCatalogue.Rows[pGroup.Row];
  if LRow.Version <> '' then
    Exit(LRow.Version);
  if LRow.VersionFromPath = '' then
    Exit;
  { One version only when every path that states one states the same; two installs = no claim. }
  for LPath in pGroup.Paths do
  begin
    LMatch:= TRegEx.Match(LPath, LRow.VersionFromPath, [roIgnoreCase]);
    if LMatch.Success and (LMatch.Groups.Count > 1) then
    begin
      LFound:= LMatch.Groups[1].Value;
      if (Result <> '') and (Result <> LFound) then
        Exit('');
      Result:= LFound;
    end;
  end;
end;

function RawProp(const pName, pValue: string): TJSONObject;
begin
  Result:= TJSONObject.Create.AddPair(CJName, pName).AddPair(CJValue, pValue);
end;

function Prop(const pName, pValue: string): TJSONObject;
begin
  Result:= RawProp(CPropPrefix + pName, pValue);
end;

procedure AddUnitProps(const pProps: TJSONArray; const pGroup: TSbomGroup);
var
  LUnit: string;
begin
  pProps.Add(Prop('unitCount', IntToStr(pGroup.Units.Count)));
  for LUnit in pGroup.Units do
    pProps.Add(Prop('unit', LUnit));
end;

{ drag-lint:linked and one property per unit, from the MAP's linked-unit list. }
procedure AddLinkProps(const pProps: TJSONArray; const pGroup: TSbomGroup; const pLinked: TStrings);
var
  LUnit: string;
  LYes, LNo: Integer;
begin
  LYes:= 0;
  LNo:= 0;
  for LUnit in pGroup.Units do
    if pLinked.IndexOf(LUnit) >= 0 then
      Inc(LYes)
    else
      Inc(LNo);
  pProps.Add(Prop('linked', if LNo = 0 then CLinkedYes else if LYes = 0 then CLinkedNo else CLinkedPartial));
  for LUnit in pGroup.Units do
    pProps.Add(Prop(if pLinked.IndexOf(LUnit) >= 0 then 'linkedUnit' else 'notLinkedUnit', LUnit));
end;

function EvidenceOf(const pGroup: TSbomGroup): string;
begin
  Result:= if pGroup.HasSource and pGroup.HasSourceless then CEvidenceMixed
    else if pGroup.HasSourceless then CEvidenceSourceless
    else CEvidenceSource;
end;

function LicensesJson(const pRow: TSbomLibrary): TJSONArray;
begin
  Result:= TJSONArray.Create;
  if pRow.LicenseExpression <> '' then
    Result.Add(TJSONObject.Create.AddPair('expression', pRow.LicenseExpression))
  else if pRow.LicenseId <> '' then
    Result.Add(TJSONObject.Create.AddPair(CJLicense, TJSONObject.Create.AddPair('id', pRow.LicenseId)))
  else
    Result.Add(TJSONObject.Create.AddPair(CJLicense, TJSONObject.Create.AddPair(CJName, pRow.LicenseName)));
end;

function TSbomBuilder.ComponentJson(const pGroup: TSbomGroup): TJSONObject;
var
  LRow: TSbomLibrary;
  LProps: TJSONArray;
  LVersion, LSupplier, LName, LAttribution: string;
  LHasLicence: Boolean;
begin
  LRow:= Default(TSbomLibrary);
  LAttribution:= CAttributionNone;
  case pGroup.Kind of
    gkCatalogue:
      begin
        LRow:= FCatalogue.Rows[pGroup.Row];
        LName:= LRow.Name;
        LAttribution:= if pGroup.ByUnitName and pGroup.HasSource then CAttributionPath + '+' + CAttributionUnitName
          else if pGroup.ByUnitName then CAttributionUnitName
          else CAttributionPath;
      end;
    gkUnknownDir: LName:= DirLabel(pGroup.Dir);
  else
    LName:= pGroup.Units[0];
  end;
  LSupplier:= if LRow.Supplier <> '' then LRow.Supplier else SBOM_UNKNOWN_SUPPLIER;
  Result:= TJSONObject.Create;
  Result.AddPair(CJType, CTypeLibrary).AddPair(CJBomRef, pGroup.Ref);
  if (not FModel.Bsi) or (LRow.Supplier <> '') then
    Result.AddPair('supplier', TJSONObject.Create.AddPair(CJName, LSupplier));
  Result.AddPair(CJName, LName);
  LVersion:= GroupVersion(pGroup);
  if LVersion <> '' then
    Result.AddPair(CJVersion, LVersion);
  LHasLicence:= (LRow.LicenseExpression <> '') or (LRow.LicenseId <> '') or (LRow.LicenseName <> '');
  if LHasLicence then
    Result.AddPair('licenses', LicensesJson(LRow));
  if LRow.Cpe <> '' then
    Result.AddPair('cpe', LRow.Cpe);
  if LRow.Purl <> '' then
    Result.AddPair('purl', LRow.Purl);
  LProps:= TJSONArray.Create;
  Result.AddPair(CJProperties, LProps);
  LProps.Add(Prop('attribution', LAttribution));
  LProps.Add(Prop('evidence', EvidenceOf(pGroup)));
  AddUnitProps(LProps, pGroup);
  if FModel.MapFile <> '' then
    AddLinkProps(LProps, pGroup, FModel.LinkedUnits);
  if FModel.Bsi then
    LibraryBsiProps(LProps, pGroup.Ref, LRow, LVersion <> '', LHasLicence);
end;

function TSbomBuilder.AppJson(const pGroup: TSbomGroup): TJSONObject;
var
  LProps: TJSONArray;
begin
  Result:= TJSONObject.Create;
  Result.AddPair(CJType, CTypeApplication).AddPair(CJBomRef, pGroup.Ref).AddPair(CJName, FModel.AppName);
  if FModel.AppVersion <> '' then
    Result.AddPair(CJVersion, FModel.AppVersion);
  if FModel.ExeSha512 <> '' then
    Result.AddPair('hashes', TJSONArray.Create.Add(
      TJSONObject.Create.AddPair('alg', 'SHA-512').AddPair('content', FModel.ExeSha512)));
  LProps:= TJSONArray.Create;
  Result.AddPair(CJProperties, LProps);
  LProps.Add(Prop('attribution', CAttributionFirstParty));
  if FModel.ExeName <> '' then
    LProps.Add(Prop('hashedFile', FModel.ExeName));
  AddUnitProps(LProps, pGroup);
  if FModel.MapFile <> '' then
    AddLinkProps(LProps, pGroup, FModel.LinkedUnits);
  if FModel.Bsi then
    AppBsiProps(LProps, pGroup.Ref);
end;

procedure TSbomBuilder.Unfilled(const pProps: TJSONArray; const pRef, pField, pReason: string);
begin
  pProps.Add(Prop('bsi:unfilled', pField + ': ' + pReason));
  FUnfilled.Add(pRef + #9 + pField + ': ' + pReason);
end;

{ The BSI file properties of a library component. It is linked into the application, so no field of a
  delivered file exists for it; supplier, version and licence come from the catalogue row or stay unfilled. }
procedure TSbomBuilder.LibraryBsiProps(const pProps: TJSONArray; const pRef: string; const pRow: TSbomLibrary;
  pHasVersion, pHasLicence: Boolean);
begin
  if pRow.Supplier = '' then
    Unfilled(pProps, pRef, 'supplier', 'no catalogue row names a supplier for this component');
  if not pHasVersion then
    Unfilled(pProps, pRef, 'version', 'no version known: the catalogue row states none, or no catalogue row matches');
  if not pHasLicence then
    Unfilled(pProps, pRef, 'licence', 'no licence known: the catalogue row states none, or no catalogue row matches');
  Unfilled(pProps, pRef, 'filename', CReasonStatic);
  Unfilled(pProps, pRef, 'hash', CReasonStatic);
  Unfilled(pProps, pRef, 'file-properties', 'executable / archive / structured: ' + CReasonStatic);
end;

{ The BSI fields of the application: what --exe / --app-version state, and what drag-lint cannot know. }
procedure TSbomBuilder.AppBsiProps(const pProps: TJSONArray; const pRef: string);
begin
  if FModel.AppVersion = '' then
    Unfilled(pProps, pRef, 'version', 'not given; pass --app-version <v>');
  Unfilled(pProps, pRef, 'supplier', 'the manufacturer of the application is not known to drag-lint');
  Unfilled(pProps, pRef, 'licence', 'the licence of the application is not known to drag-lint');
  if FModel.ExeName = '' then
  begin
    Unfilled(pProps, pRef, 'filename', CReasonNoExe);
    Unfilled(pProps, pRef, 'hash', CReasonNoExe);
    Unfilled(pProps, pRef, 'file-properties', 'executable / archive / structured: ' + CReasonNoExe);
    Exit;
  end;
  pProps.Add(RawProp(CBsiPrefix + 'filename', FModel.ExeName));
  if FModel.ExeIsPe then
  begin
    pProps.Add(RawProp(CBsiPrefix + 'executable', 'executable'));
    pProps.Add(RawProp(CBsiPrefix + 'archive', 'no archive'));
    pProps.Add(RawProp(CBsiPrefix + 'structured', 'unstructured'));
  end
  else
    Unfilled(pProps, pRef, 'file-properties', 'executable / archive / structured: ' + FModel.ExeName +
      ' has no MZ header, so drag-lint does not claim it is an executable');
end;

function TSbomBuilder.MetadataJson(const pApp: TSbomGroup): TJSONObject;
var
  LTool, LAuthor: TJSONObject;
  LProps: TJSONArray;
  LClosure: TStringList;
  LUnit: TSbomUnit;
  LName, LSlice: string;
  LApp: TJSONObject;
begin
  LTool:= TJSONObject.Create.AddPair(CJType, CTypeApplication).AddPair(CJName, 'drag-lint')
    .AddPair(CJVersion, FModel.ToolVersion);
  LApp:= AppJson(pApp);
  Result:= TJSONObject.Create;
  Result.AddPair('timestamp', FModel.Timestamp);
  Result.AddPair('lifecycles', TJSONArray.Create.Add(TJSONObject.Create.AddPair('phase', 'pre-build')));
  Result.AddPair('tools', TJSONObject.Create.AddPair('components', TJSONArray.Create.Add(LTool)));
  LProps:= TJSONArray.Create;
  if (FModel.CreatorName <> '') or (FModel.CreatorEmail <> '') then
  begin
    LAuthor:= TJSONObject.Create;
    if FModel.CreatorName <> '' then
      LAuthor.AddPair(CJName, FModel.CreatorName);
    if FModel.CreatorEmail <> '' then
      LAuthor.AddPair('email', FModel.CreatorEmail);
    Result.AddPair('authors', TJSONArray.Create.Add(LAuthor));
  end;
  Result.AddPair('component', LApp);
  Result.AddPair(CJProperties, LProps);
  LSlice:= 'v1';
  if FModel.MapFile <> '' then
    LSlice:= LSlice + '+map';
  if FModel.Bsi then
    LSlice:= LSlice + '+bsi';
  if FModel.VexFile <> '' then
    LSlice:= LSlice + '+vex';
  if FModel.WithFonts then
    LSlice:= LSlice + '+fonts';
  LProps.Add(Prop('sbom:slice', LSlice));
  LProps.Add(Prop('sbom:scope', if FModel.MapFile <> '' then CScopeMapText else CScopeText));
  LProps.Add(Prop('sbom:libraryIndex', if FModel.LibraryIndexUsed then CLibIndexYes else CLibIndexNo));
  if FModel.MapFile <> '' then
  begin
    LProps.Add(Prop('sbom:map', FModel.MapFile));
    LClosure:= TStringList.Create;
    try
      LClosure.CaseSensitive:= False;
      for LUnit in FModel.Units do
        LClosure.Add(LUnit.Name);
      for LName in FModel.LinkedUnits do
        if LClosure.IndexOf(LName) < 0 then
          LProps.Add(Prop('sbom:mapUnitNotInClosure', LName));
    finally
      LClosure.Free;
    end;
  end;
  if FModel.VexFile <> '' then
    LProps.Add(Prop('sbom:vex', FModel.VexFile));
  if FModel.WithFonts then
    LProps.Add(Prop('sbom:fonts', Format('fonts set in forms and code; %d place(s) whose font the source does not tell are not listed',
      [FModel.UnknownFonts])));
  if FModel.Bsi then
  begin
    LProps.Add(Prop('sbom:profile', CBsiProfile));
    if FModel.CreatorEmail = '' then
      Unfilled(LProps, CMetadataRef, 'creator',
        'the SBOM creator contact is not given; pass --creator <name> --creator-email <address>');
    LProps.Add(Prop('sbom:bsiUnfilledCount', IntToStr(FUnfilled.Count)));
  end;
end;

{ A font is no part of the delivery: Windows or the customer provides it. CycloneDX 1.7 says that with isExternal; it has no type of
  its own for a font and names fonts among the kinds of `file`. }
function TSbomBuilder.FontJson(const pFont: TSbomFont; const pRef: string): TJSONObject;
begin
  Result:= TJSONObject.Create.AddPair(CJType, 'file').AddPair(CJBomRef, pRef).AddPair(CJName, pFont.Name);
  Result.AddPair('scope', 'required').AddPair('isExternal', TJSONBool.Create(True));
  var Props:= TJSONArray.Create;
  Result.AddPair(CJProperties, Props);
  Props.Add(Prop('font', 'needed, not delivered; the licence is not known to drag-lint'));
  Props.Add(Prop('font:places', IntToStr(pFont.Places)));
  if FModel.Bsi then
  begin
    Unfilled(Props, pRef, 'supplier', CReasonFont);
    Unfilled(Props, pRef, 'version', CReasonFont);
    Unfilled(Props, pRef, 'licence', CReasonFont);
  end;
end;

{ One CycloneDX vulnerabilities entry: affects = the distinct components of the affected units, else the application. }
function TSbomBuilder.VulnerabilityJson(const pVuln: TSbomVulnerability; const pApp: TSbomGroup): TJSONObject;
var
  LAffects, LProps: TJSONArray;
  LAnalysis: TJSONObject;
  LRefs: TStringList;
  LUnitNo: Integer;
  LRef, LLine: string;
begin
  Result:= TJSONObject.Create;
  Result.AddPair(CJBomRef, UniqueRef('vex:' + pVuln.Id)).AddPair('id', pVuln.Id);
  if pVuln.SourceName <> '' then
    Result.AddPair('source', if pVuln.SourceUrl <> ''
      then TJSONObject.Create.AddPair(CJName, pVuln.SourceName).AddPair('url', pVuln.SourceUrl)
      else TJSONObject.Create.AddPair(CJName, pVuln.SourceName));
  if pVuln.Description <> '' then
    Result.AddPair('description', pVuln.Description);
  LAnalysis:= TJSONObject.Create.AddPair('state', pVuln.State);
  if pVuln.Justification <> '' then
    LAnalysis.AddPair('justification', pVuln.Justification);
  LAnalysis.AddPair('detail', pVuln.Detail);
  Result.AddPair('analysis', LAnalysis);
  LRefs:= TStringList.Create;
  try
    LRefs.CaseSensitive:= True;
    for LUnitNo in pVuln.AffectedUnits do  // dl:ok index-possibly-out-of-range@2d63 -- REVIEWED 2026-11-30 v161 SBOMVEX: AffectedUnits holds unit numbers of this same model, set by TSbomRun.JudgeRoutine from the unit list FUnitGroup is built over; an out-of-range number is a bug ERangeError should surface
      if LRefs.IndexOf(FUnitGroup[LUnitNo].Ref) < 0 then
        LRefs.Add(FUnitGroup[LUnitNo].Ref);
    if LRefs.Count = 0 then
      LRefs.Add(pApp.Ref);
    LAffects:= TJSONArray.Create;
    for LRef in LRefs do
      LAffects.Add(TJSONObject.Create.AddPair('ref', LRef));
  finally
    LRefs.Free;
  end;
  Result.AddPair('affects', LAffects);
  LProps:= TJSONArray.Create;
  for LLine in pVuln.Routines do
    LProps.Add(Prop('vex:routine', LLine));
  Result.AddPair(CJProperties, LProps);
end;

function TSbomBuilder.Build(out pUnknown, pUnfilled: TArray<string>): TJSONObject;
var
  I: Integer;
  LGroup, LApp: TSbomGroup;
  LComponents, LDependencies, LDependsOn, LVulns: TJSONArray;
  LDep: string;
  LVuln: TSbomVulnerability;
begin
  pUnknown:= nil;
  pUnfilled:= nil;
  { The application exists even when no unit is first-party. }
  LApp:= GroupFor(CKeyApp, gkApp, CNoRow);
  SetLength(FUnitGroup, FModel.Units.Count);
  for I:= 0 to FModel.Units.Count - 1 do
    FUnitGroup[I]:= Classify(FModel.Units[I]);
  AssignRefs;
  LinkDependencies;
  LComponents:= TJSONArray.Create;
  LDependencies:= TJSONArray.Create;
  Result:= TJSONObject.Create;
  Result.AddPair('bomFormat', 'CycloneDX').AddPair('specVersion', if FModel.WithFonts then SBOM_SPEC_VERSION_FONTS else SBOM_SPEC_VERSION);
  Result.AddPair('serialNumber', FModel.SerialNumber).AddPair(CJVersion, TJSONNumber.Create(1));
  Result.AddPair('components', LComponents);
  Result.AddPair('dependencies', LDependencies);
  Result.AddPair('compositions', TJSONArray.Create.Add(TJSONObject.Create
    .AddPair('aggregate', 'incomplete')
    .AddPair('assemblies', TJSONArray.Create.Add(LApp.Ref))));
  for LGroup in FGroups do
  begin
    if LGroup.Kind <> gkApp then
      LComponents.Add(ComponentJson(LGroup));
    if LGroup.Kind = gkUnknownDir then
      pUnknown:= pUnknown + [LGroup.Ref + #9 + LGroup.Dir]
    else if LGroup.Kind = gkUnknownUnit then
      pUnknown:= pUnknown + [LGroup.Ref + #9 + LGroup.Units[0]];
    LDependsOn:= TJSONArray.Create;
    for LDep in LGroup.Deps do
      LDependsOn.Add(LDep);
    if LGroup.Kind = gkApp then
      for var Font in FModel.Fonts do
      begin
        var FontRef:= UniqueRef('font:' + Font.Name);
        LComponents.Add(FontJson(Font, FontRef));
        LDependsOn.Add(FontRef);
      end;
    LDependencies.Add(TJSONObject.Create.AddPair('ref', LGroup.Ref).AddPair('dependsOn', LDependsOn));
  end;
  if FModel.VexFile <> '' then
  begin
    LVulns:= TJSONArray.Create;
    Result.AddPair('vulnerabilities', LVulns);
    for LVuln in FModel.Vulnerabilities do
      LVulns.Add(VulnerabilityJson(LVuln, LApp));
  end;
  { Last: the metadata counts the unfilled BSI fields of every component above. }
  Result.AddPair('metadata', MetadataJson(LApp));
  pUnfilled:= FUnfilled.ToArray;
end;

function BuildCycloneDx(const pModel: TSbomModel; const pCatalogue: TSbomCatalogue;
  out pUnknown, pUnfilled: TArray<string>): TJSONObject;
var
  LBuilder: TSbomBuilder;
begin
  LBuilder:= TSbomBuilder.Create(pModel, pCatalogue);
  try
    Result:= LBuilder.Build(pUnknown, pUnfilled);
  finally
    LBuilder.Free;
  end;
end;

end.
