unit DRagLint.FieldRepo.OrmGen;  // dl:ok unit-too-large@1be3 -- REVIEWED 2026-11-17 v152 TTGEN: holds the whole TableTools generator set ported line for line; output must stay byte-identical

{ drag-lint 1.52 -- lane TTGEN: ORM source generation from a field repository.

  Port of TableTools FieldsInfo.Model.pas (GenerateNewTableObject, GenerateNewServerObject,
  GenerateNewClientObject, GenerateSection1..15 / 1A / 2I / 2P / 8A / 9A, GenerateCLSection*,
  IsRegionStart / IsRegionEnd / UpdateFileRegions). The section generators are carried over
  line for line so their output stays byte-identical; what changed is only where the
  field list comes from: DL_FIELDS_INFO in the repository instead of FIB$FIELDS_INFO plus
  the live RDB$ index and generator queries (decisions in the lane report):
  * key fields = rows with PRIMARY_KEY set (TableTools: RDB$ PRIMARY KEY segments);
  * a key has a generator when its SEQUENCE_NAME is filled; the generator name is still
    'GEN_' + table + '_' + field, as TableTools built it;
  * tables = the distinct TABLE_NAME values of DL_FIELDS_INFO.
  Region update (repo update-orm) rewrites ONLY the lines between a DB-RAD n (or DLFR n) region start
  and its end; every other byte of the file, line ends included, is kept as it was. A unit whose markers
  cannot be trusted is refused as a whole (1.54; TableTools read line by line to the next DB-RAD end,
  whatever its id, and emptied a region with an unknown id). A region with an id update-orm does not
  generate (DB-RAD 99) is hand code: kept byte for byte, the known regions are still updated (1.55,
  owner 2026-11-26; ReadOrmRegions lists what still refuses).

  1.54 TT-GENFIX, deliberate differences from TableTools (owner rulings 2026-11-23):
  * regions 4 / 6 (Assign / AssignTo) copy from / to the other object. TableTools wrote
    'fX:= X' inside 'with Source as T do' (and 'X:= fX' inside 'with Dest as T do'), which copies
    the OTHER object onto itself: nothing reached Self / Dest. The region text names both objects,
    so it is right inside the old 'with' header of an existing unit too;
  * region 11 declares the local it needs itself, so the unit header carries none;
  * region 2: a placeholder DOC_SUMMARY / DOC_REMARKS ('Summary here') becomes a summary built
    from the row (ColumnSummary);
  * the accessors of a column NAME are GetNAME / SetNAME; 'reintroduce' takes the place of the
    old Z prefix (W1010 against TComponent.SetName);
  * the uses lists of a new unit hold exactly the units its text needs. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.DomainBind,
  DRagLint.FieldRepo.OrmHeaders,
  DRagLint.FieldRepo.OrmStreamForm,
  DRagLint.FieldRepo.OrmUnitSet,
  DRagLint.FieldRepo.OrmUses;

const
  /// <summary>File-name prefix of a generated implementation unit (TableTools ORM_PAS_PREFIX).</summary>
  ORM_PAS_PREFIX = 'u';
  /// <summary>File-name prefix of a generated interface unit (TableTools ORM_INTF_PREFIX).</summary>
  ORM_INTF_PREFIX = 'i';
  /// <summary>Extension of every generated unit (TableTools writes upper case).</summary>
  ORM_FILE_EXT = '.PAS';
  /// <summary>2.5 ORMBINDSETTING25: the --timestamp-bind value that overrides the stored repository setting for one run (and, with --save, clears it): region 9 binds a TSQLTimeStamp with the save-form line.</summary>
  ORM_TS_BIND_NONE = 'none';
  /// <summary>2.5 ORMBINDSETTING25: the DL_META key holding the stored --timestamp-bind value.</summary>
  ORM_TS_BIND_META_KEY = 'timestamp_bind';
  /// <summary>The id in TOrmGenerator.OverwriteEdited (--overwrite-edited all) that overwrites every hand-edited region.</summary>
  OVERWRITE_ALL = 'ALL';

type
  /// <summary>Raised when a table has no rows in the repository or a file cannot be planned.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.LookupLayer.CheckOptions (DRagLint.FieldRepo.LookupLayer.pas), DRagLint.FieldRepo.LookupLayerOrm3Server.CheckPlainIdentifiers.CheckOne (DRagLint.FieldRepo.LookupLayerOrm3Server.pas), DRagLint.FieldRepo.OrmAdopt.CheckedTables (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.CheckedTables (DRagLint.FieldRepo.OrmGen.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookupLayer, DRagLint.FieldRepo.DataServiceGen, DRagLint.FieldRepo.LookupLayer, DRagLint.FieldRepo.LookupLayerOrm3Server, DRagLint.FieldRepo.OrmAdopt, DRagLint.FieldRepo.OrmGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EOrmGenError = class(Exception);

  /// <summary>Raised when the region markers of a unit cannot be trusted: the unit must stay as it is.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoHandlers.ReadsTheSame (DRagLint.CLI.RepoHandlers.pas) ?, DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions.One (DRagLint.FieldRepo.OrmAdopt.pas) ?, DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.One (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.TrustedRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoHandlers, DRagLint.FieldRepo.OrmAdopt, DRagLint.FieldRepo.OrmGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EOrmRegionError = class(EOrmGenError);

  /// <summary>Asked by update-orm before it overwrites a hand-edited region (1.55 UPDORM Q2).</summary>
  /// <param name="pFile">The unit.</param>
  /// <param name="pRegionId">The upper-case region id, e.g. 4 or CL-KEY.</param>
  /// <returns>True overwrites the region; False keeps it (the unit's line in the skipped list says REFUSED region).</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DataServiceGen.pas), declaration (DRagLint.FieldRepo.FieldEvents.pas), declaration (DRagLint.FieldRepo.OrmGen.pas), DRagLint.CLI.Repo.ConsoleAsk (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm (DRagLint.FieldRepo.OrmGen.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmAskOverwrite = reference to function(const pFile, pRegionId: string): Boolean;

  /// <summary>One column of a table as the generators see it (a DL_FIELDS_INFO row,
  /// FIELD_KIND = 1, not calculated, not lookup).</summary>
  /// <remarks>
  /// Read-only after construction; owns its two documentation lists.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.AddTypeUnits (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.HasEnum (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.HasVarType (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable (DRagLint.FieldRepo.OrmGen.pas) (+78 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmField = class
  private
    FFieldName: string;
    FIdent: string;
    FVarType: string;
    FFieldAsType: string;
    FEnumType: string;
    FDefaultVal: string;
    FIsEnum: Boolean;
    FFieldSize: Integer;
    FDocSummary: TStringList;
    FDocRemarks: TStringList;
    FNotNull: Boolean;
    FShortLabel: string;
    FLongLabel: string;
    FFbType: Integer;
    FOctets: Boolean;
    FRawBlob: Boolean;
    FScale: Integer;
    FReadOnly: Boolean;
    FIdentityAlways: Boolean;
    FIdentity: Boolean;
    FDomainName: string;
    FBind: TOrmDomainBind;
    FBindKnown: Boolean;
    /// <summary>2.6 ORMSAVE26: whether the column holds text in OCTETS: Octets, VAR_TYPE string and an accessor for text.</summary>
    /// <returns>True when Save and Load convert between the string and bytes, one byte per character of the ANSI code page.</returns>
    function IsOctetsText: Boolean;
  public
    /// <summary>Builds a field from repository values.</summary>
    /// <param name="pFieldName">FIELD_NAME, any name the database takes.</param>
    /// <param name="pVarType">VAR_TYPE (Delphi type of the property).</param>
    /// <param name="pFieldAsType">FIELD_AS_TYPE (TField accessor, e.g. AsInteger).</param>
    /// <param name="pEnumType">ENUMTYPE; used when pIsEnum is True.</param>
    /// <param name="pDefaultVal">DEFAULTVAL text.</param>
    /// <param name="pIsEnum">ISENUM.</param>
    /// <param name="pFieldSize">FIELD_SIZE; 0 when NULL.</param>
    /// <param name="pDocSummary">DOC_SUMMARY text; split into lines like TStringList.Text.</param>
    /// <param name="pDocRemarks">DOC_REMARKS text; split into lines like TStringList.Text.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmNames.OrmIdentifier, System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr</para>
    /// <para>constructor</para>
    /// <para>Reads: FDocSummary, FDocRemarks   Writes: FFieldName, FIdent, FVarType, FFieldAsType, FEnumType, FDefaultVal, FIsEnum, FFieldSize (+2 more)</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.Destroy"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pFieldName, pVarType, pFieldAsType, pEnumType, pDefaultVal: string;
      pIsEnum: Boolean; pFieldSize: Integer; const pDocSummary, pDocRemarks: string);
    /// <summary>Frees the documentation lists.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FDocSummary, FDocRemarks</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.IsDecFloatBcd"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.IsOctetsText"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The column as a Delphi name: OrmColumnIdentifiers over the table (LoadTable), OrmIdentifier before that.</summary>
    /// <returns>The identifier form of the field name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.AddConvertedAccessors (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.AddStoredProperty (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.EnumHandlerIdent (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.OldDateDefaultLines (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmField.StoredName (DRagLint.FieldRepo.OrmGen.pas) (+35 more)</para>
    /// <para>Returns: FIdent</para>
    /// <para>Reads: FIdent</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.Destroy"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.IsDecFloatBcd"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.IsOctetsText"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetCurrentFieldName: string;
    /// <summary>FIELD_NAME as stored.</summary>
    property FIELD_NAME: string read FFieldName;  // dl:ok property-accessor-name@bdba -- REVIEWED 2026-11-17 v152 TTGEN: properties carry the DL_FIELDS_INFO column names so the ported generator code reads unchanged
    /// <summary>VAR_TYPE as stored.</summary>
    property VAR_TYPE: string read FVarType;  // dl:ok property-accessor-name@a78e -- REVIEWED 2026-11-17 v152 TTGEN: properties carry the DL_FIELDS_INFO column names so the ported generator code reads unchanged
    /// <summary>FIELD_AS_TYPE as stored.</summary>
    property FIELD_AS_TYPE: string read FFieldAsType;  // dl:ok property-accessor-name@9cea -- REVIEWED 2026-11-17 v152 TTGEN: properties carry the DL_FIELDS_INFO column names so the ported generator code reads unchanged
    /// <summary>ENUMTYPE as stored.</summary>
    property ENUMTYPE: string read FEnumType;
    /// <summary>DEFAULTVAL as stored.</summary>
    property DEFAULTVAL: string read FDefaultVal;
    /// <summary>ISENUM as stored.</summary>
    property ISENUM: Boolean read FIsEnum;
    /// <summary>FIELD_SIZE; 0 when NULL.</summary>
    property FIELD_SIZE: Integer read FFieldSize;  // dl:ok property-accessor-name@3101 -- REVIEWED 2026-11-17 v152 TTGEN: properties carry the DL_FIELDS_INFO column names so the ported generator code reads unchanged
    /// <summary>DOC_SUMMARY lines; owned by the field.</summary>
    property DOC_SUMMARY: TStringList read FDocSummary;  // dl:ok property-accessor-name@7fcf -- REVIEWED 2026-11-17 v152 TTGEN: properties carry the DL_FIELDS_INFO column names so the ported generator code reads unchanged
    /// <summary>DOC_REMARKS lines; owned by the field.</summary>
    property DOC_REMARKS: TStringList read FDocRemarks;  // dl:ok property-accessor-name@a9a7 -- REVIEWED 2026-11-17 v152 TTGEN: properties carry the DL_FIELDS_INFO column names so the ported generator code reads unchanged
    /// <summary>1.67 ORM167: NULL_FLAG = 1 (NOT NULL); LoadTable sets it after Create.</summary>
    property NotNull: Boolean read FNotNull write FNotNull;
    /// <summary>2.16: DISPLAY_LABEL; '' = none. LoadTable sets it after Create.</summary>
    property ShortLabel: string read FShortLabel write FShortLabel;
    /// <summary>2.16: LONG_LABEL; '' = none, and below schema 15.</summary>
    property LongLabel: string read FLongLabel write FLongLabel;
    /// <summary>2.5 ORMDATESAVE25: FIELD_TYPE (RDB$FIELD_TYPE); LoadTable sets it after Create. 0 when the repository has none for
    /// the column.</summary>
    property FbType: Integer read FFbType write FFbType;
    /// <summary>2.6 ORMSAVE26: the column is a CHAR / VARCHAR CHARACTER SET OCTETS, BINARY or VARBINARY (FbIsOctets); LoadTable sets it
    /// after Create. False when the repository knows neither the sub type nor the character set.</summary>
    property Octets: Boolean read FOctets write FOctets;
    /// <summary>2.20: whether the column is a BLOB of sub type 0, whose parameter takes no memo.</summary>
    property RawBlob: Boolean read FRawBlob write FRawBlob;
    /// <summary>2.11: the digits behind the point (FIELD_SCALE without its sign); LoadTable sets it after Create. -1 when the repository
    /// does not know them.</summary>
    property Scale: Integer read FScale write FScale;
    /// <summary>2.11: a COMPUTED BY column (COMPUTED_SOURCE); Load reads it and Save leaves it out. LoadTable sets it after Create.</summary>
    property ReadOnly: Boolean read FReadOnly write FReadOnly;
    /// <summary>2.11: a GENERATED ALWAYS AS IDENTITY column (IDENTITY_TYPE 0): an INSERT that names it needs OVERRIDING SYSTEM VALUE.
    /// LoadTable sets it after Create. False when the repository does not know it.</summary>
    property IdentityAlways: Boolean read FIdentityAlways write FIdentityAlways;
    /// <summary>2.12: an identity column of either kind whose number the generated Save draws: a whole number, and the repository names no
    /// sequence for it. LoadTable sets it after Create.</summary>
    property Identity: Boolean read FIdentity write FIdentity;
    /// <summary>2.11: whether the row holds a DECFLOAT column as TBcd.</summary>
    /// <returns>True for FIELD_TYPE 24 or 25 with VAR_TYPE TBcd.</returns>
    function IsDecFloatBcd: Boolean;
    /// <summary>2.6 ORMBIND26: takes the domain of the column and its binding from the bindings in force.</summary>
    /// <param name="pDomainName">DOMAIN_NAME; '' = none.</param>
    /// <param name="pBinds">The bindings in force.</param>
    /// <remarks>An enumeration column ignores a binding: Bind stays empty, BindKnown is set all the same.</remarks>
    procedure SetDomain(const pDomainName: string; const pBinds: TArray<TOrmDomainBind>);
    /// <summary>The identifier that holds the stored value: X_Stored for a converted column (Bind.Converted), else X.</summary>
    /// <returns>The property name load, save, streams of a test and copies use.</returns>
    function StoredName: string;
    /// <summary>The type of the property X.</summary>
    /// <returns>ENUMTYPE for an enumeration, the bound type of a converted column, else VAR_TYPE.</returns>
    function PropertyType: string;
    /// <summary>2.6: DOMAIN_NAME of the column; '' = none (or a repository of schema 1).</summary>
    property DomainName: string read FDomainName;
    /// <summary>2.6: the binding of the domain; empty without one, for DOMAIN:none and for an enumeration column.</summary>
    property Bind: TOrmDomainBind read FBind;
    /// <summary>2.6: True when the domain has a binding in force, DOMAIN:none included; False = nobody decided.</summary>
    property BindKnown: Boolean read FBindKnown;
  end;

  /// <summary>Generates ORM units (i/u/_SERVER/_CLIENT) for repository tables and
  /// regenerates the DB-RAD regions of existing ones.</summary>
  /// <remarks>Holds the field list of ONE table at a time (LoadTable); not thread-safe.
  /// Does not own the repository connection.</remarks>
  /// <summary>How region 9 (Save, _SERVER unit) binds its query parameters.</summary>
  /// <remarks>
  /// osfLegacy (the default, B33) = TableTools before 2026-05-19, the form the ORM3
  /// units carry: the FIELD_AS_TYPE accessor (.Value for a DATE / TIME / SMALLINT / text BLOB column since 2.5),
  /// a timestamp without a NULL guard (an enum of a byte column was .AsByte before 2.5; it is Set1Byte in both forms now:
  /// .AsByte raises on a BINARY(1) parameter). osfCurrent = TableTools 2026-05-19: .Value, .AsWideMemo
  /// (FB-338), Set1Byte for an enum, Clear when the timestamp Year = 0.
  /// osfKept (2.12) = update-orm without --save-form: each unit keeps the form its region 9 has; osfLegacy where nothing shows it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DataServiceGen.pas), declaration (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.SaveFormOf (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.SetSaveForm (DRagLint.FieldRepo.OrmGen.pas) (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmSaveForm = (osfLegacy, osfCurrent, osfKept);

  /// <summary>1.66 ORMT2-A (ORM redo T2): how one column travels on the ORM3 Binary object format, the
  /// TMicBinaryWriter call BinWrite makes for it and the TMicBinaryReader call BinRead mirrors it with.</summary>
  /// <remarks>
  /// obkEnumByte = an enumeration as ONE byte (owner ruling 2026-12-03: ToByte, not the Int32 WriteEnum); BinRead reads it
  /// with ReadEnumByte&lt;T&gt;('X') (1.67 ORMT3-ENUMREAD: ORM3 COMMON rev 53 raises EMicStreamError above High(T)).
  /// obkDateTime = TDate / TTime / TDateTime as a Double. obkStream = the MStreams picture column (TABZMemoryStream),
  /// obkPicture = a TPicture column. obkUnknown = a VAR_TYPE the Writer of region 10 does not stream either: the line
  /// generated for it does not compile, on purpose.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmGen.pas), declaration (DRagLint.FieldRepo.OrmTestGen.pas), DRagLint.FieldRepo.OrmGen.BinWriteLine (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.OrmBinKind (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmTestGen.HasKind (DRagLint.FieldRepo.OrmTestGen.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmBinKind = (obkInt32, obkInt64, obkSmallInt, obkByte, obkBoolean, obkDouble, obkDateTime, obkUStr, obkStrings,
    obkTimeStamp, obkTimeStampOffset, obkBcd, obkBytes, obkStream, obkPicture, obkEnumByte, obkUnknown);

  /// <summary>1.66 ORMT2-A: one column of the generated BinWrite / BinRead (regions 18 / 19), in wire order.</summary>
  /// <remarks>
  /// The seam of ORMT2-C (per-table DUnitX round-trip generator): TOrmGenerator.BinFields lists these for the
  /// loaded table in the order BinWrite writes them, so a generated test can fill each column by its Kind.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EventRow.pas), declaration (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.EventRow.RowFieldOf (DRagLint.FieldRepo.EventRow.pas), DRagLint.FieldRepo.OrmCalc.LoadEventTable (DRagLint.FieldRepo.OrmCalc.pas), DRagLint.FieldRepo.OrmCalc.LoadEventTable.AddColumn (DRagLint.FieldRepo.OrmCalc.pas) (+24 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EventRow, DRagLint.FieldRepo.OrmCalc, DRagLint.FieldRepo.OrmGen, DRagLint.FieldRepo.OrmTestGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmBinField = record
    /// <summary>Column identifier as the unit spells it ('$' -> '_'); the field is 'f' + Name, the property Name.</summary>
    Name: string;
    /// <summary>VAR_TYPE of the repository row (for an enumeration: the enumeration type).</summary>
    VarType: string;
    /// <summary>ENUMTYPE of the row; '' unless Kind = obkEnumByte.</summary>
    EnumType: string;
    /// <summary>The wire form.</summary>
    Kind: TOrmBinKind;
    /// <summary>1.67 ORM167 (T11 SERVER tests): FIELD_NAME as stored -- the column name in SQL ('$' kept).</summary>
    Column: string;
    /// <summary>1.67 ORM167: True for a PRIMARY_KEY row (the key Load and Save bind).</summary>
    Key: Boolean;
    /// <summary>1.67 ORM167: True when NULL_FLAG = 1 (the column is NOT NULL); False when it is 0 or NULL.</summary>
    NotNull: Boolean;
    /// <summary>2.5 ORMENUMTYPED25: for an enumeration with explicit ordinals (no RTTI, TOrmGenerator.EnumSource) its member
    /// bytes in ascending order, comma separated ('0, 1, 65, 255' for None = -1, OK, Bad, Letter = 65); '' for any other
    /// column. Set: BinRead checks the byte against them and calls FromByte, never ReadEnumByte&lt;T&gt;.</summary>
    MemberBytes: string;
    /// <summary>2.6 ORMBIND26: the property that holds the stored value: Name_Stored for a column whose domain binding
    /// converts, else Name.</summary>
    StoredName: string;
    /// <summary>2.6 ORMBIND26: the compare routine of the domain binding, Unit.Function, taking two values of property
    /// Name; '' = none.</summary>
    SameRef: string;
  end;

  /// <summary>1.66 ORMT2-E: a region without a hash that update-orm keeps because it holds hand code.</summary>
  /// <remarks>
  /// Lines = the body lines (trimmed) no generator form writes, in order; never empty.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.RefusedRegionLine (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions.KeepsForeign (DRagLint.FieldRepo.OrmGen.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmForeignRegion = record
    /// <summary>The region id (8, CL-LOAD, ...).</summary>
    Id: string;
    /// <summary>The lines no generator form writes.</summary>
    Lines: TArray<string>;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.FieldEvents.PlanFieldEvents (DRagLint.FieldRepo.FieldEvents.pas), DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.PlanGenOrm (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm (DRagLint.FieldRepo.OrmGen.pas) (+15 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DataServiceGen, DRagLint.FieldRepo.FieldEvents, DRagLint.FieldRepo.OrmAdopt, DRagLint.FieldRepo.OrmCalc, DRagLint.FieldRepo.OrmGen, DRagLint.FieldRepo.OrmReadBack, DRagLint.FieldRepo.OrmTestGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmGenerator = class  // dl:ok high-response@ce3d -- REVIEWED 2026-11-17 v152 TTGEN: one method per TableTools section generator, kept 1:1 with the source it ports
  private
    FRepo: TFDConnection;
    FFieldList: TObjectList<TOrmField>;
    FKeyFields: TList<string>;
    FKeyTypes: TList<string>;
    FKeyGens: TList<string>;
    FHasGenerator: Boolean;
    FGenName: string;
    { 2.9: the names came from a database, with its letters (DL_META schema_facts_version) }
    FExactNames: Boolean;
    { 2.11: the database has a primary key of other columns than the repository, or none }
    FOwnKey: Boolean;
    { 2.12: the column whose number NextID gives when the table has no sequence; nil = none. A field of FFieldList }
    FIdentityField: TOrmField;
    FLoadedTable: string;
    FGuidProvider: TFunc<TGUID>;
    { never osfKept: the form of the unit at hand }
    FSaveForm: TOrmSaveForm;
    FKeepSaveForm: Boolean;
    FTimeStampBind: string;
    { 2.6 ORMBIND26: the bindings in force; read from the repository by the first LoadTable unless given }
    FDomainBinds: TArray<TOrmDomainBind>;
    FDomainBindsSet: Boolean;
    { 2.5 ORMENUMTYPED25: the enumeration source (MSCTYPES.PAS) and the explicit-ordinal enumerations read from it
      (type name -> member bytes); loaded on the first question, nil until then }
    FEnumSource: string;
    FExplicitEnums: TDictionary<string, string>;
    FHandHelpers: TDictionary<string, Boolean>;
    { 2.18: the number types of EnumSource and their start values (ReadNumberTypes); nil until the first question }
    FNumberTypes: TDictionary<string, string>;
    FOverwriteEdited: TArray<string>;
    FKeptEdited: TArray<string>;
    FKeptForeign: TArray<TOrmForeignRegion>;
    FChangedRegions: TArray<string>;
    FDrafts: TArray<TOrmRegionDraft>;
    { 1.65 ORMT-A3: True only inside an UpdateRegions pass that could not place the missing regions 16 / 17; region 2
      then writes no stored False, so the enumerations keep their published streaming }
    FNoByteStream: Boolean;
    FStreamNotes: TArray<string>;
    { v158 ORMGEN S1: the names the text gets for the template parameters Obj / Source / Dest
      and the _SERVER fields QRYLoad / QRYSave / CmdNextID; see UseParamNamesOf and ApplyParamNames }
    FParamNames: array [0 .. 5] of string;
    { v159 ORMGEN2 S4: True while the text is a thin service unit (derives from TMicServerDataService /
      TMicClientDataService); the regions 8 / 9 / CL-* then carry the per-table parts only }
    FThin: Boolean;
    FFatServices: Boolean;
    { v159 ORMGEN2 S6: the index the uses clauses are computed from; nil = the generator's table only }
    FUnitResolver: TOrmUnitResolver;
    FUsesChanges: TArray<string>;
    { 2.7 ORMBIN27: the stream form of the run and what the last UpdateRegions did for it }
    FForm: TOrmFormOptions;
    FFormChanges: TArray<string>;
    { 2.12: --new-key-reply; pText has region CL-NEWKEY; why no client unit may take a key of 0 }
    FNewKeyWanted: Boolean;
    { 2.16: the labels as attributes: what the run asks for (neither = as the unit has it), and what the unit in work gets }
    FLabelForm: TOrmFormOptions;
    FWithLabels: Boolean;
    FNewKey: Boolean;
    FNewKeyRefusal: string;
    { 2.14: List and Delete in the _SERVER unit; the unit that declares IThreadStorage, '' = the one of the table of names }
    FListService: Boolean;
    FStorageUnit: string;
    procedure SetForm(pValue: TOrmFormOptions);
    function NewKeyField: TOrmField;
    function InsertNewKey(const pText: string): string;
    procedure GenerateCLSectionNEWKEY(pCode: TStrings);
    procedure SetSaveForm(pValue: TOrmSaveForm);
    function SaveFormOf(const pSaveBody: string): TOrmSaveForm;
    function WriteThinUnit(const pText, pTable: string; pOut: TStringList): Boolean;
    procedure ApplyForm(var pText: string);
    { 2.5 ORMENUMTYPED25: EnumSource writer -- forgets what an earlier source said }
    procedure SetEnumSource(const pValue: string);
    { 2.5 ORMENUMTYPED25: the member bytes of pEnumType when EnumSource declares it with explicit ordinals (no RTTI),
      ascending and comma separated; '' for an enumeration with RTTI, an unknown one or no source }
    function ExplicitEnumBytes(const pEnumType: string): string;
    { 2.18: the start value of an enumeration column whose type EnumSource declares as a number; '' for any other type }
    function NumberStart(const pType: string): string;
    { 2.5 ORMENUMTYPED25: True when a column of the loaded table has an explicit-ordinal enumeration whose helper is the
      generated one (uMicEnumHelpers), i.e. the source has no record helper for it }
    function UsesGeneratedEnumHelper: Boolean;
    { 2.5 ORMENUMTYPED25: True when a column of the loaded table has an explicit-ordinal enumeration }
    function HasExplicitEnum: Boolean;
    { 2.5 ORMENUMTYPED25: ENUMTYPE of every enumeration column of the repository (all tables), distinct }
    function RepositoryEnumTypes: TArray<string>;
    { 2.5 ORMENUMTYPED25: the checked read of an explicit-ordinal enumeration column: pSource (an expression giving the
      byte) into a local, the member check raising EMicStreamError '<TABLE>.<pColumn>: enum byte n is not a member of T',
      then pTarget:= T.FromByte(local); each line starts with pIndent }
    procedure AddCheckedEnumRead(pCode: TStrings; const pIndent, pColumn, pSource, pTarget, pEnumType: string);
    { 2.6 ORMBIND26: DomainBinds writer: from now on LoadTable does not read the saved ones }
    procedure SetDomainBinds(const pValue: TArray<TOrmDomainBind>);
    { 2.6 ORMBIND26: the Unit.Name references of the bindings of the loaded table's columns }
    function BoundRefs: TArray<string>;
    { 2.6 ORMBIND26: UnitResolver, but a name of BoundRefs is always in the unit the binding names; nil without a resolver }
    function BoundResolver: TOrmUnitResolver;
    { 2.10: the names the property of a column has had: the present one, then the plain one of 2.8 when no other column has it now
      (MODIFIED is MODIFIED_2 since 2.9) }
    function NamesOverTime(pField: TOrmField): TArray<string>;
    { 2.6 ORMBIND26: what a rewrite from pOld to pNew would drop of a domain binding or timestamp routine nobody declares
      any more, as the text of a REFUSED line; '' = nothing }
    function LostBinding(const pOld, pNew, pTimeStampBind: string): string;
    { 2.6 INTORM26: how a run keeps the binding routine region 9 of pOld calls while nothing declares it, for the line of a
      region that is kept (RefusedRegionLine); '' = region 9 calls none, or it is declared, or none says the revert is meant }
    function UndeclaredSaveBinding(const pOld, pTimeStampBind: string): string;
    { the generator's symbol -> unit table plus the loaded table's own names }
    /// <summary><!-- drag-lint:auto sum -->the generator's symbol -&gt; unit table plus
    /// the loaded table's own names</summary>
    /// <returns><!-- drag-lint:auto -->TOrmUnitMap -- Observed: OrmDefaultUnitMap.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.WithNeededUnits (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.BindRefName, DRagLint.FieldRepo.DomainBind.BindRefUnit, DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundRefs, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UsesGeneratedEnumHelper, DRagLint.FieldRepo.OrmNames.OrmIdentifier, DRagLint.FieldRepo.OrmUses.OrmDefaultUnitMap, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Reads: FLoadedTable, FFieldList, FTimeStampBind, FForm</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.BindRefName"/>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.BindRefUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundRefs"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.UsesGeneratedEnumHelper"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitMap: TOrmUnitMap;
    { replaces the uses clauses of a unit just generated by the units its text needs }
    /// <summary><!-- drag-lint:auto sum -->replaces the uses clauses of a unit just
    /// generated by the units its text needs</summary>
    /// <param name="pUnit"><!-- drag-lint:auto type -->TStrings</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateBaseUnit (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject (DRagLint.FieldRepo.OrmGen.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.OwnStreamText, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm, DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundResolver, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UnitMap, DRagLint.FieldRepo.OrmStreamForm.OrmPublicText, DRagLint.FieldRepo.OrmUses.OrmComputeUses, System.Classes.TStrings.GetTextStr, System.Classes.TStrings.SetTextStr, System.SysUtils.Exception.CreateFmt</para>
    /// <para>Reads: FForm, FStreamNotes, FLoadedTable   Writes: FStreamNotes, FKeptEdited</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.OwnStreamText"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundResolver"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.UnitMap"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmStreamForm.OrmPublicText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure FinishUses(pUnit: TStrings);
    { the key strings of a _CLIENT unit: parameter list, arguments from the object / the parameters, log format }
    /// <summary><!-- drag-lint:auto sum -->the key strings of a _CLIENT unit: parameter
    /// list, arguments from the object / the parameters, log format</summary>
    /// <param name="pSig"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pArgObj"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pArgDir"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pLogFmt"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pLogObj"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pLogDir"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pTimestamp"><!-- drag-lint:auto type -->out Boolean</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField: Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.KeyArgument, DRagLint.FieldRepo.OrmGen.KeyFormat, DRagLint.FieldRepo.OrmGen.KeyParamType, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField, System.Generics.Collections.TList.GetItem, System.SysUtils.SameText/2</para>
    /// <para>Reads: FKeyFields</para>
    /// <para>Mutates: pSig (out), pArgObj (out), pArgDir (out), pLogFmt (out), pLogObj (out), pLogDir (out), pTimestamp (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.KeyArgument"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.KeyFormat"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.KeyParamType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClientKeyStrings(out pSig, pArgObj, pArgDir, pLogFmt, pLogObj, pLogDir: string; out pTimestamp: Boolean);
    /// <summary><!-- drag-lint:auto sum -->v159 ORMGEN2 S4: a thin _SERVER unit -- the
    /// per-table overrides of TMicServerDataService, each body a region</summary>
    /// <param name="pTable"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pOut"><!-- drag-lint:auto type -->TStringList</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable: Table &lt;%s&gt; has no field rows in the repository</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.WriteThinUnit (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames, DRagLint.FieldRepo.OrmGen.TOrmGenerator.DrawIdentity, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinServerObject.Method, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UseFreshFieldNames, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UseFreshParamNames, DRagLint.FieldRepo.OrmNames.OrmIdentifier, GenerateRegion, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.SysUtils.Format/2</para>
    /// <para>Reads: FHasGenerator, FIdentityField, FGenName   Writes: FThin</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.DrawIdentity"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinServerObject.Method"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateThinServerObject(const pTable: string; pOut: TStringList);
    { a review marker on a data class whose response set the high-response rule would report }
    /// <summary><!-- drag-lint:auto sum -->a review marker on a data class whose response
    /// set the high-response rule would report</summary>
    /// <param name="pUnit"><!-- drag-lint:auto type -->TStrings</param>
    /// <param name="pClass"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStringList.SetCaseSensitive, System.Classes.TStringList.SetSorted, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Classes.TStrings.Put, System.Classes.TStrings.ToStringArray, System.StrUtils.MatchText, System.SysUtils.Format/2, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Trim/0, System.SysUtils.TStringHelper.TrimRight/0</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 60 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Classes.TStringList.Create"/>
    /// <seealso cref="System.Classes.TStringList.SetCaseSensitive"/>
    /// <seealso cref="System.Classes.TStringList.SetSorted"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure MarkWideDataClass(pUnit: TStrings; const pClass: string); static;
    /// <summary><!-- drag-lint:auto sum -->v159 ORMGEN2 S4: a thin _CLIENT unit -- key
    /// check, key payload and key text over TMicClientDataService</summary>
    /// <param name="pTable"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pOut"><!-- drag-lint:auto type -->TStringList</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable: Table &lt;%s&gt; has no field rows in the repository</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.WriteThinUnit (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.InBrackets, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ClientKeyStrings, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject.AddKeyParamDocs, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject.Body, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UseFreshParamNames, DRagLint.FieldRepo.OrmNames.OrmIdentifier, FieldIdent, GenerateRegion, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.SysUtils.Format/2</para>
    /// <para>Writes: FThin</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.InBrackets"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ClientKeyStrings"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject.AddKeyParamDocs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateThinClientObject(const pTable: string; pOut: TStringList);
    { thin region bodies: 8K / 9K, and the column lists of 8 / 9 }
    /// <summary><!-- drag-lint:auto sum -->thin region bodies: 8K / 9K, and the column
    /// lists of 8 / 9</summary>
    /// <param name="pCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField: Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.AddRangeCheck, DRagLint.FieldRepo.OrmGen.BindKeyByType, DRagLint.FieldRepo.OrmGen.BindOneByte, DRagLint.FieldRepo.OrmGen.CheckKeysLine, DRagLint.FieldRepo.OrmGen.EnumToStored, DRagLint.FieldRepo.OrmGen.KeySetTest, DRagLint.FieldRepo.OrmGen.ParamAccessor, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField, System.Classes.TStringList.Add (+6 more)</para>
    /// <para>Reads: FKeyFields</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddRangeCheck"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BindKeyByType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BindOneByte"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.CheckKeysLine"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.EnumToStored"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection8K(pCode: TStringList);
    /// <summary><!-- drag-lint:auto sum -->v159 ORMGEN2 S4: region 9K of a thin _SERVER
    /// unit (SaveKeys): generator keys drawn, the other keys checked</summary>
    /// <param name="pCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField: Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.CheckKeysLine, DRagLint.FieldRepo.OrmGen.DrawSequence, DRagLint.FieldRepo.OrmGen.ForProperty, DRagLint.FieldRepo.OrmGen.KeySetTest, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitIdentityDraws, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField, System.Classes.TStringList.Add, System.Classes.TStrings.GetCount, System.Generics.Collections.TList.GetItem, System.SysUtils.Format/2, System.SysUtils.QuotedStr</para>
    /// <para>Reads: FKeyFields, FKeyGens</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.CheckKeysLine"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.DrawSequence"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.ForProperty"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.KeySetTest"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection9K(pCode: TStringList);
    /// <summary><!-- drag-lint:auto sum -->v159 ORMGEN2 S4: the column reads of region 8
    /// (fat: inside try .. finally; thin: ReadRow)</summary>
    /// <param name="pCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection8 (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.FbTypes.FbIsVarying, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.IsDecFloatBcd, DRagLint.FieldRepo.OrmGen.TOrmField.IsOctetsText, DRagLint.FieldRepo.OrmGen.TOrmField.StoredName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ExplicitEnumBytes, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringHelper.ToLower/0, System.SysUtils.TStringHelper.ToUpper/0</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 45 lines (full implementation)</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.FbTypes.FbIsVarying"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.IsDecFloatBcd"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.IsOctetsText"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.StoredName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure EmitRowReads(pCode: TStringList);
    /// <param name="pCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection9 (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.BindRefName, DRagLint.FieldRepo.FbTypes.FbAccessorRetypes, DRagLint.FieldRepo.FbTypes.FbIsSingle, DRagLint.FieldRepo.OrmGen.AddRangeCheck, DRagLint.FieldRepo.OrmGen.BindBcd, DRagLint.FieldRepo.OrmGen.BindByteArray, DRagLint.FieldRepo.OrmGen.BindOneByte, DRagLint.FieldRepo.OrmGen.EnumToStored, DRagLint.FieldRepo.OrmGen.ParamAccessor, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName (+8 more)</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 72 lines (full implementation)</para>
    /// <para>Reads: FFieldList, FTimeStampBind, FSaveForm</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.BindRefName"/>
    /// <seealso cref="DRagLint.FieldRepo.FbTypes.FbAccessorRetypes"/>
    /// <seealso cref="DRagLint.FieldRepo.FbTypes.FbIsSingle"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddRangeCheck"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BindBcd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure EmitSaveParams(pCode: TStringList);
    function EmitInstantSave(pCode: TStringList; const pTable: string): Boolean;
    { the v2 names for a fresh unit; the legacy name where a column of the v2 name would be hidden }
    /// <summary><!-- drag-lint:auto sum -->the v2 names for a fresh unit; the legacy name
    /// where a column of the v2 name would be hidden</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinServerObject (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.HasColumn</para>
    /// <para>Reads: FParamNames   Writes: FParamNames</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.HasColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UseFreshParamNames;
    { the v2 _SERVER field names (FQryLoad / FQrySave / FCmdNextID); a fresh _SERVER unit only }
    /// <summary><!-- drag-lint:auto sum -->the v2 _SERVER field names (FQryLoad /
    /// FQrySave / FCmdNextID); a fresh _SERVER unit only</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinServerObject (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Reads: FParamNames   Writes: FParamNames</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundRefs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UseFreshFieldNames;
    { the names the unit's own method headers declare, the legacy name where the text has none }
    /// <summary><!-- drag-lint:auto sum -->the names the unit's own method headers
    /// declare, the legacy name where the text has none</summary>
    /// <param name="pText"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Reads: FParamNames, FThin   Writes: FThin, FParamNames</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundRefs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UseParamNamesOf(const pText: string);
    { renames the legacy template parameter names in pCode to FParamNames, whole words only }
    /// <summary><!-- drag-lint:auto sum -->renames the legacy template parameter names in
    /// pCode to FParamNames, whole words only</summary>
    /// <param name="pCode"><!-- drag-lint:auto type -->TStrings</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinServerObject (DRagLint.FieldRepo.OrmGen.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.EscapeKeywords, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Classes.TStrings.Put, System.SysUtils.SameText/2</para>
    /// <para>Reads: FParamNames</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EscapeKeywords"/>
    /// <seealso cref="System.Classes.TStrings.Get"/>
    /// <seealso cref="System.Classes.TStrings.GetCount"/>
    /// <seealso cref="System.Classes.TStrings.Put"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyParamNames(pCode: TStrings);
    /// <returns><!-- drag-lint:auto -->TGUID -- Observed: FGuidProvider().</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: FGuidProvider, System.SysUtils.CreateGUID</para>
    /// <para>Reads: FGuidProvider</para>
    /// <seealso cref="System.SysUtils.CreateGUID"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NewGuid: TGUID;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns>OrmIdentifier(AName).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection17 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection19 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection4 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection5 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection6 (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmNames.OrmIdentifier</para>
    /// <para>Returns: OrmIdentifier(AName)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function GetFieldName(const AName: string): string; static;
    /// <summary>The Delphi name of a column of the loaded table.</summary>
    /// <param name="pColumn">FIELD_NAME.</param>
    /// <returns>TOrmField.GetCurrentFieldName of that column; OrmIdentifier for a name the table does not have.</returns>
    function FieldIdent(const pColumn: string): string;
    /// <summary>Gives the loaded columns their Delphi names, all different.</summary>
    procedure NameColumns;
    { 2.11: whether the schema facts name no primary key made of the key columns of the repository; False without such facts }
    function KeyIsNotOfDatabase: Boolean;
    { 2.11: whether a stored column of the table is GENERATED ALWAYS AS IDENTITY }
    function NeedsOverriding: Boolean;
    { 2.12: the sequence of a key column: pStored as the repository has it, without quotes when it is GEN_<table>_<column> }
    function SequenceOf(const pStored, pTable: string; pField: TOrmField): string;
    { 2.12: the call that draws the next number of an identity column }
    function DrawIdentity(pField: TOrmField): string;
    { 2.12: the lines that give the object the numbers of its identity columns before a save }
    procedure EmitIdentityDraws(pCode: TStringList; const pIndent: string);
    { 2.12: what a client names in a number request: the sequence, or <table>.<column> of an identity column; '' = the table has neither }
    function NumberSource: string;
    /// <param name="pKeyField"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TOrmField -- Observed: F.</returns>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.ClientKeyStrings (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitClientKeyChecks (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionKEY (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection8 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection8K (DRagLint.FieldRepo.OrmGen.pas) (+4 more)</para>
    /// <para>Calls: System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Exception.CreateFmt, System.SysUtils.TStringHelper.ToLower/0</para>
    /// <para>Reads: FFieldList, FLoadedTable</para>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="System.SysUtils.TStringHelper.ToLower"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocateField(const pKeyField: string): TOrmField;
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection14 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection15 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection4 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection5 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection6 (DRagLint.FieldRepo.OrmGen.pas) (+2 more)</para>
    /// <para>Calls: System.SysUtils.TStringHelper.ToUpper/0</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.TStringHelper.ToUpper"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsVarTypeCreatable(const AType: string): Boolean; static;
    /// <summary>Region 4 / 6 text for a column the generator creates and frees itself (regions 14 / 15, IsVarTypeCreatable): the object keeps its own list or stream and takes the other one's content.</summary>
    /// <param name="pCode">Receives the lines.</param>
    /// <param name="pField">The column; a stream (STPicture) is copied with CopyFrom, a list with Assign / Clear, a TPicture with Assign / Graphic:= nil.</param>
    /// <param name="pIndent">Indent of the emitted lines (6 blanks in regions 4 / 6, 4 in region 5).</param>
    /// <param name="pDest">Full expression of the object that takes the content (nil: nothing is copied).</param>
    /// <param name="pSource">Full expression of the object copied from (nil: the destination is emptied).</param>
    /// <param name="pGuard">Condition that must hold besides pDest being assigned: not self-assignment (regions 4 / 6) or not the same list instance (region 5).</param>
    /// <remarks>
    /// A stream source keeps its Position (saved and restored); the copy ends at Position 0.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection4 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection5 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection6 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection7 (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: System.Classes.TStringList.Add, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure EmitOwnedCopy(pCode: TStringList; const pField: TOrmField; const pIndent, pDest, pSource, pGuard: string); static;
    /// <summary>Region 4 / 5 copy line of a column that is not an owned object (2.3 ORMN15): one emitter for both Assign
    /// overloads, so they copy alike.</summary>
    /// <param name="pCode">Receives the line.</param>
    /// <param name="pField">The column; a TBytes column is copied with Copy(), any other type assigned.</param>
    /// <param name="pDest">Indent and prefix of the field written ('      Self.f' in region 4, '    f' in region 5).</param>
    /// <param name="pSource">Prefix of the property read ('LSource.' in region 4, 'Value.' in region 5).</param>
    class procedure EmitAssignColumn(pCode: TStringList; const pField: TOrmField; const pDest, pSource: string); static;
    /// <summary>The Initialize (DB-RAD 3) statement that resets a column without a default (1.65 ORMT-A2, A13).</summary>
    /// <param name="pField">The column; must not be nil.</param>
    /// <returns>One statement without indent ('fX:= 0;', 'fX.Clear;', ...), or '' for a type it has no reset for.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection3 (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable, System.StrUtils.MatchText, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.PadRight/1</para>
    /// <para>Returns: Format('f%s:= 0;', [Name.PadRight(PAD_NAME)]); Format('f%s:= '''';', [Name.PadRight(PAD_NAME)]); Format('f%s:= False;', [Name.PadRight(PAD_NAME)]); Format('f%s:= NullSQLTimeStamp;', [Name.PadRight(PAD_NAME)]); Format('f%s:= NullSQLTimeStampOffset;', [Name.PadRight(PAD_NAME)]); Format('f%s:= NullBcd;', [Name.PadRight(PAD_NAME)])</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 28 lines (full implementation)</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResetStatement(pField: TOrmField): string;
    /// <param name="InterfaceObject"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: System.Classes.TStringList.Add</para>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateInterfaceFooter(InterfaceObject: TStringList);  // dl:ok param-name-prefix@a196 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringHelper.PadRight/1</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection1(SectionCode: TStringList);  // dl:ok param-name-prefix@2039 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted, DRagLint.FieldRepo.OrmGen.AccessorDirective, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType, DRagLint.FieldRepo.OrmGen.TOrmField.StoredName, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringHelper.PadRight/1</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AccessorDirective"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.StoredName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection1A(SectionCode: TStringList);  // dl:ok param-name-prefix@6beb -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted, DRagLint.FieldRepo.OrmGen.AddStoredProperty, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ExplicitEnumBytes, System.Classes.TStringList.Add, System.Classes.TStringList.AddStrings, System.Classes.TStringList.Create/0, System.Classes.TStrings.Add, System.Classes.TStrings.GetCount (+8 more)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 54 lines (full implementation)</para>
    /// <para>Reads: FFieldList, FNoByteStream</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddStoredProperty"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ExplicitEnumBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection2P(SectionCode: TStringList);  // dl:ok param-name-prefix@0cbf -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted, DRagLint.FieldRepo.OrmGen.AddStoredProperty, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType, System.Classes.TStringList.Add, System.Classes.TStrings.GetCount, System.Classes.TStrings.GetEnumerator, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringHelper.PadRight/1</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddStoredProperty"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection2I(SectionCode: TStringList);  // dl:ok param-name-prefix@5a0c -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.BindRefName, DRagLint.FieldRepo.OrmGen.DefaultLiteral, DRagLint.FieldRepo.OrmGen.IsoDefaultExpression, DRagLint.FieldRepo.OrmGen.IsSetTypeName, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ResetStatement, DRagLint.FieldRepo.OrmGen.ZeroTime, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent (+8 more)</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 69 lines (full implementation)</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.BindRefName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.DefaultLiteral"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.IsoDefaultExpression"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.IsSetTypeName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection3(SectionCode: TStringList);  // dl:ok param-name-prefix@3b3d -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitAssignColumn, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Reads: FFieldList, FLoadedTable</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitAssignColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection4(SectionCode: TStringList);  // dl:ok param-name-prefix@86fe -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitAssignColumn, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Reads: FFieldList, FLoadedTable</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitAssignColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection5(SectionCode: TStringList);  // dl:ok param-name-prefix@e4af -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.StoredName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringHelper.PadRight/1</para>
    /// <para>Reads: FFieldList, FLoadedTable</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.StoredName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection6(SectionCode: TStringList);  // dl:ok param-name-prefix@028b -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableId"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted, DRagLint.FieldRepo.OrmGen.AddConvertedAccessors, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy, DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.TOrmDomainBind.Converted"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddConvertedAccessors"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.PropertyType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitOwnedCopy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection7(SectionCode: TStringList; const TableId: string);  // dl:ok param-name-prefix@e5c6 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField: Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.AddRangeCheck, DRagLint.FieldRepo.OrmGen.BindKeyByType, DRagLint.FieldRepo.OrmGen.BindOneByte, DRagLint.FieldRepo.OrmGen.EnumToStored, DRagLint.FieldRepo.OrmGen.ParamAccessor, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitRowReads, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField, System.Classes.TStringList.Add, System.Classes.TStringList.Insert (+7 more)</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 77 lines (full implementation)</para>
    /// <para>Reads: FThin, FKeyFields</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddRangeCheck"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BindKeyByType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BindOneByte"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.EnumToStored"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.ParamAccessor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection8(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@2025 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.ToLiteral, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.IsDecFloatBcd, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent, DRagLint.FieldRepo.OrmGen.TOrmGenerator.SqlName, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.GetLength, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Reads: FKeyFields, FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.ToLiteral"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.IsDecFloatBcd"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.SqlName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection8A(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@01da -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField: Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.DrawSequence, DRagLint.FieldRepo.OrmGen.ForProperty, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitIdentityDraws, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitSaveParams, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetItem, System.SysUtils.Format/2, System.SysUtils.TStringHelper.ToLower/0</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 54 lines (full implementation)</para>
    /// <para>Reads: FThin, FKeyFields, FKeyGens</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.DrawSequence"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.ForProperty"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitIdentityDraws"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitSaveParams"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection9(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@8e09 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.ToLiteral, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitInstantSave, DRagLint.FieldRepo.OrmGen.TOrmGenerator.NeedsOverriding, DRagLint.FieldRepo.OrmGen.TOrmGenerator.SqlName, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.GetLength, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 71 lines (full implementation)</para>
    /// <para>Reads: FKeyFields, FFieldList, FOwnKey</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.ToLiteral"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitInstantSave"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.NeedsOverriding"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.SqlName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection9A(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@6d14 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.TStringHelper.ToLower/0</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 59 lines (full implementation)</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection10(SectionCode: TStringList);  // dl:ok param-name-prefix@1123 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.HasEnum, DRagLint.FieldRepo.OrmGen.HasVarType, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.ToLower/0</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 81 lines (full implementation)</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.HasEnum"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.HasVarType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection11(SectionCode: TStringList);  // dl:ok param-name-prefix@28d1 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection14(SectionCode: TStringList);  // dl:ok param-name-prefix@aaa0 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.IsVarTypeCreatable"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection15(SectionCode: TStringList);  // dl:ok param-name-prefix@c2c6 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <summary>1.65 ORMT-A1 (E2b): region 16 of a u unit, in the protected section of the class: the DefineProperties
    /// override and one ReadXByte / WriteXByte pair per enumeration column.</summary>
    /// <param name="pCode">Receives the lines; nothing is added when the table has no enumeration column.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.EnumHandlerIdent, DRagLint.FieldRepo.OrmGen.HasHandStreamed, DRagLint.FieldRepo.OrmGen.IsDataColumn, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.EnumHandlerIdent"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.HasHandStreamed"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.IsDataColumn"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection16(pCode: TStringList);
    /// <summary>1.65 ORMT-A1 (E2b): region 17 of a u unit, in the implementation: DefineProperties streams each
    /// enumeration as its BYTE (ToByte / FromByte), so a renamed identifier cannot break a TComponent stream.</summary>
    /// <param name="pCode">Receives the lines; nothing is added when the table has no enumeration column.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.EnumHandlerIdent, DRagLint.FieldRepo.OrmGen.HasHandStreamed, DRagLint.FieldRepo.OrmGen.IsDataColumn, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 69 lines (full implementation)</para>
    /// <para>Reads: FFieldList, FLoadedTable</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.EnumHandlerIdent"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.HasHandStreamed"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.IsDataColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection17(pCode: TStringList);
    /// <summary>1.66 ORMT2-A (ORM redo T2): region 18 of a u unit, in the protected section of the class: the
    /// BinWrite / BinRead overrides of TMicObjectBase (ORM3 COMMON\uMicObjectBase.pas).</summary>
    /// <param name="pCode">Receives the two declaration lines.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: System.Classes.TStringList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure GenerateSection18(pCode: TStringList); static;
    /// <summary>1.66 ORMT2-A (ORM redo T2): region 19 of a u unit, in the implementation: BinWrite writes every column
    /// in BinFields order, one TMicBinaryWriter call each; BinRead is its exact mirror (strings and lists pass the
    /// column name, lists are filled in place, an enumeration is one byte: ToByte, read back with
    /// <c>fX:= AReader.ReadEnumByte&lt;TEnumType&gt;('X');</c>, which raises EMicStreamError above High(T)). No locals, no
    /// RTTI, no MStreams, no logging (the ORM3 briefing of 2026-12-03).</summary>
    /// <param name="pCode">Receives the two routines.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.BinReadAssigns, DRagLint.FieldRepo.OrmGen.BinReadLine, DRagLint.FieldRepo.OrmGen.BinWriteLine, DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead, DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GetFieldName, System.Classes.TStringList.Add, System.SysUtils.Format/2, System.SysUtils.TStringHelper.PadRight/1</para>
    /// <para>Reads: FLoadedTable</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BinReadAssigns"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BinReadLine"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.BinWriteLine"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateSection19(pCode: TStringList);
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField: Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.KeyFormat, DRagLint.FieldRepo.OrmGen.KeyParamType, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField, DRagLint.FieldRepo.OrmNames.OrmIdentifier, System.Classes.TStringList.Add, System.Generics.Collections.TList.GetItem, System.SysUtils.Format/2</para>
    /// <para>Reads: FKeyFields</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.KeyFormat"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.KeyParamType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateCLSectionKEY(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@4588 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <summary>v158 ORMGEN S3: emits the key checks of a _CLIENT Load / Save / Delete as one chain with ONE Exit,
    /// whatever the number of key columns; the log line names the first key that is not set.</summary>
    /// <param name="pCode">Receives the generated lines.</param>
    /// <param name="pTableId">Table identifier written into the log message.</param>
    /// <param name="pMethod">'Load', 'Save' or 'Delete'; 'Delete' fills Missing instead of Result in a thin unit.</param>
    /// <param name="pRef">Column prefix: 'Obj.' or 'A'.</param>
    /// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField: Table &lt;%s&gt; key field &lt;%s&gt; is missing</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionDEL (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionLOAD (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionSAVE (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField, DRagLint.FieldRepo.OrmGen.TOrmGenerator.NewKeyField, System.Classes.TStringList.Add, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Classes.TStrings.Put, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.StrUtils.MatchText, System.SysUtils.Format/2, System.SysUtils.TStringHelper.ToLower/0</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 54 lines (full implementation)</para>
    /// <para>Reads: FThin, FKeyFields, FNewKey</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldIdent"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.LocateField"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.NewKeyField"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.Classes.TStrings.Get"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure EmitClientKeyChecks(pCode: TStringList; const pTableId, pMethod, pRef: string);
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitClientKeyChecks, DRagLint.FieldRepo.OrmNames.OrmIdentifier</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitClientKeyChecks"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateCLSectionLOAD(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@1c6b -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitClientKeyChecks, DRagLint.FieldRepo.OrmNames.OrmIdentifier</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitClientKeyChecks"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateCLSectionSAVE(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@159a -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitClientKeyChecks, DRagLint.FieldRepo.OrmNames.OrmIdentifier</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.EmitClientKeyChecks"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateCLSectionDEL(SectionCode: TStringList; const TableName0: string);  // dl:ok param-name-prefix@939b -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <param name="SectionCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <param name="TableName0"><!-- drag-lint:auto type -->const string</param>
    /// <param name="HasGenerator"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="GenName"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateRegion (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmNames.OrmIdentifier, System.Classes.TStringList.Add, System.SysUtils.Format/2</para>
    /// <para>Reads: FThin</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmIdentifier"/>
    /// <seealso cref="System.Classes.TStringList.Add"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateCLSectionNEXTID(SectionCode: TStringList; const TableName0: string; HasGenerator: Boolean; const GenName: string);  // dl:ok param-name-prefix@bf58 -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <summary><!-- drag-lint:auto sum -->TableTools UpdateFileRegions: the per-id
    /// dispatch. Ids 12 and 13 fall through to "nothing" on purpose: TableTools'
    /// GenerateSection12 / 13 only build a string they never add (the lines that used it
    /// are commented out there), so both regions come out empty.</summary>
    /// <param name="pRegionId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pIsInterface"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="pCode"><!-- drag-lint:auto type -->TStringList</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject.Body (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinServerObject.Method (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionDEL, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionKEY, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionLOAD, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionNEWKEY, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionNEXTID, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionSAVE, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection1, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection10, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection11, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection14 (+21 more)</para>
    /// <para>Complexity: 30 (cyclomatic, outer body), 66 lines (full implementation)</para>
    /// <para>Reads: FLoadedTable</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionDEL"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionKEY"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionLOAD"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionNEWKEY"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionNEXTID"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateRegion(const pRegionId: string; pIsInterface: Boolean; pCode: TStringList);
  public
    /// <summary>Creates a generator over an open repository.</summary>
    /// <param name="pRepo">Open repository connection (OpenRepository); not owned; must outlive the generator.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.FieldEvents.PlanFieldEvents (DRagLint.FieldRepo.FieldEvents.pas), DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.PlanGenOrm (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm (DRagLint.FieldRepo.OrmGen.pas) (+3 more)</para>
    /// <para>Calls: System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FRepo, FFieldList, FKeyFields, FKeyTypes, FKeyGens</para>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(pRepo: TFDConnection);
    /// <summary>Frees the field and key lists.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FHandHelpers, FExplicitEnums, FKeyGens, FKeyTypes, FKeyFields, FFieldList</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundRefs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The tables the repository describes: distinct DL_FIELDS_INFO.TABLE_NAME, ordered.</summary>
    /// <returns>Table names as stored (may contain '$').</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.FieldEvents.TablesOfPlan (DRagLint.FieldRepo.FieldEvents.pas), DRagLint.FieldRepo.OrmAdopt.CheckedTables (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.CheckedTables (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm (DRagLint.FieldRepo.OrmGen.pas) (+1 more)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: L.ToArray</para>
    /// <para>Reads: FRepo</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TableNames: TArray<string>;
    /// <summary>Loads the generator field list of one table (TableTools BuildFieldList):
    /// rows with FIELD_KIND = 1 ordered by FIELD_NAME, calculated and lookup rows left out;
    /// key fields = PRIMARY_KEY rows; a key with a SEQUENCE_NAME has generator
    /// 'GEN_' + table + '_' + field, or SEQUENCE_NAME itself when a name needs quotes (2.9).</summary>
    /// <param name="pTableName">Table name as stored in the repository.</param>
    /// <exception cref="EOrmGenError">The repository has no DL_FIELDS_INFO row at all for the table.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.FieldEvents.AddTo (DRagLint.FieldRepo.FieldEvents.pas), DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmCalc.LoadEventTable (DRagLint.FieldRepo.OrmCalc.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject (DRagLint.FieldRepo.OrmGen.pas) (+6 more)</para>
    /// <para>Calls: ColumnSummary, DRagLint.FieldRepo.DomainBind.LoadDomainBinds, DRagLint.FieldRepo.FbTypes.FbIsOctets, DRagLint.FieldRepo.OrmGen.TOrmField.Create, DRagLint.FieldRepo.OrmGen.TOrmField.SetDomain, DRagLint.FieldRepo.OrmGen.TOrmGenerator.KeyIsNotOfDatabase, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable.RemarksOfRow, DRagLint.FieldRepo.OrmGen.TOrmGenerator.LoadTable.SummaryOfRow, DRagLint.FieldRepo.OrmGen.TOrmGenerator.NameColumns, DRagLint.FieldRepo.OrmGen.TOrmGenerator.SequenceOf (+13 more)</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 132 lines (full implementation)</para>
    /// <para>Reads: FFieldList, FKeyFields, FKeyTypes, FKeyGens, FRepo, FDomainBindsSet, FIdentityField, FDomainBinds   Writes: FHasGenerator, FGenName, FIdentityField, FNewKey, FLoadedTable, FExactNames, FOwnKey</para>
    /// <para>SQL: reads DL_FIELDS_INFO</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.LoadDomainBinds"/>
    /// <seealso cref="DRagLint.FieldRepo.FbTypes.FbIsOctets"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.SetDomain"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.KeyIsNotOfDatabase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadTable(const pTableName: string);
    /// <summary>A name of the loaded table as it stands in SQL (2.9).</summary>
    /// <param name="pName">The table or a column.</param>
    /// <returns>OrmSqlName; small letters are kept with quotes only when the repository has captured the schema.</returns>
    function SqlName(const pName: string): string;
    /// <summary>EscapeKeywordColumns with the columns of the loaded table.</summary>
    /// <param name="pCode">Generated lines, changed in place.</param>
    procedure EscapeKeywords(pCode: TStrings);
    /// <summary>Writes a new interface unit (i&lt;T&gt;) and implementation unit (u&lt;T&gt;)
    /// for a table (TableTools GenerateNewTableObject).</summary>
    /// <param name="TableName0">Table name as stored.</param>
    /// <param name="InterfaceObject">Receives the interface unit lines; not cleared.</param>
    /// <param name="PasObject">Receives the implementation unit lines; not cleared.</param>
    /// <exception cref="EOrmGenError">Unknown table.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.PlanGenOrm (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmReadBack.TOrmReader.ReadTable (DRagLint.FieldRepo.OrmReadBack.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.AddTypeUnits, DRagLint.FieldRepo.OrmGen.AddUnit, DRagLint.FieldRepo.OrmGen.AddUsesClause, DRagLint.FieldRepo.OrmGen.CommentRegionOnlySections, DRagLint.FieldRepo.OrmGen.DefaultsNeedSysUtils, DRagLint.FieldRepo.OrmGen.HasHandStreamed, DRagLint.FieldRepo.OrmGen.HasVarType, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames, DRagLint.FieldRepo.OrmGen.TOrmGenerator.EscapeKeywords, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses (+30 more)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 318 lines (full implementation)</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddTypeUnits"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddUsesClause"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.CommentRegionOnlySections"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.DefaultsNeedSysUtils"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateNewTableObject(const TableName0: string; InterfaceObject, PasObject: TStringList);  // dl:ok param-name-prefix@87cb -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <summary>Writes a new server data-service unit (u&lt;T&gt;_SERVER) for a table.</summary>
    /// <param name="TableName0">Table name as stored.</param>
    /// <param name="PasObject">Receives the unit lines; not cleared.</param>
    /// <exception cref="EOrmGenError">Unknown table.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DomainBind.BindRefUnit, DRagLint.FieldRepo.OrmGen.AddUsesClause, DRagLint.FieldRepo.OrmGen.HasEnum, DRagLint.FieldRepo.OrmGen.HasVarType, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection8, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection8A, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection9, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection9A (+10 more)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 375 lines (full implementation)</para>
    /// <para>Reads: FFatServices, FGenName, FFieldList, FTimeStampBind, FKeyFields   Writes: FThin</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.BindRefUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddUsesClause"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.HasEnum"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.HasVarType"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateNewServerObject(const TableName0: string; PasObject: TStringList);  // dl:ok param-name-prefix@79eb -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <summary>Writes a new client data-service unit (u&lt;T&gt;_CLIENT) for a table.</summary>
    /// <param name="TableName0">Table name as stored.</param>
    /// <param name="PasObject">Receives the unit lines; not cleared.</param>
    /// <exception cref="EOrmGenError">Unknown table.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.AddUsesClause, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ClientKeyStrings, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionDEL, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionKEY, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionLOAD, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionNEXTID, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionSAVE, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateThinClientObject (+9 more)</para>
    /// <para>Reads: FFatServices   Writes: FThin</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.AddUsesClause"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ClientKeyStrings"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateCLSectionDEL"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateNewClientObject(const TableName0: string; PasObject: TStringList);  // dl:ok param-name-prefix@a4cc -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
    /// <summary>Regenerates every DB-RAD region of a unit's text for one table (TableTools
    /// UpdateFileRegions). Region ids 1, 1A, 2 (2I in an interface unit, 2P otherwise),
    /// 3..15, 8A, 9A, CL-KEY, CL-LOAD, CL-SAVE, CL-DEL, CL-NEXTID; DLFR n is DB-RAD n. Markers are read
    /// by a Pascal scanner: a copy in a comment or a string is not a region.</summary>
    /// <param name="pText">The unit text; any line-end style.</param>
    /// <param name="pTableName">Table name as stored.</param>
    /// <param name="pIsInterface">True for an i&lt;T&gt; unit (region 2 = interface form).</param>
    /// <param name="pRegionCount">Receives the number of DB-RAD regions found.</param>
    /// <returns>The new text: every byte outside the regions and the end lines are unchanged; generated lines end with
    /// CRLF. The start marker of each regenerated region carries the hash of its new body (1.55: a legacy marker without
    /// a hash gets one). A region whose body no longer matches the hash of its marker (hand-edited) is kept byte for byte
    /// and named in KeptEdited, unless its id or ALL is in OverwriteEdited. 1.66 ORMT2-E: so is a region without a hash
    /// whose body holds a line no generator form writes (OrmLegacyForeignLines), also named in KeptForeign with those
    /// lines; one that holds generator output only is regenerated. 2.18: regions 10 and 11 (Writer / Reader) stay
    /// together: when one is kept and the other would change, both are kept and StreamNotes names the second, unless it is
    /// empty or its id is in OverwriteEdited. A region of an id it does not generate is
    /// hand code and kept. 1.65 ORMT-A3: a u unit (region 2, not pIsInterface) of a table with an enumeration column that
    /// lacks region 16 or 17 gets them -- two marker lines each, region 16 after the AssignTo declaration, region 17 after
    /// the end of Initialize (the line ending region 3), spelled like its region 2 -- and they are filled like any other.
    /// When an anchor is missing or ambiguous, or the class declares its own DefineProperties, nothing is inserted,
    /// region 2 writes no stored False and StreamNotes says why. 1.66 ORMT2-A: a u unit of ANY table that lacks region
    /// 18 or 19 (BinWrite / BinRead) gets them -- region 18 behind region 16 (else the AssignTo declaration), region 19
    /// behind region 17 (else the end of Initialize) -- and uMicBinaryStream is added behind the last unit of its
    /// interface uses clause (comments there do not count); when the class declares its own BinWrite / BinRead (the ORM3
    /// hand prototype), an anchor is missing or that clause holds a directive or a path, nothing is inserted and
    /// StreamNotes says why.</returns>
    /// <exception cref="EOrmGenError">Unknown table.</exception>
    /// <exception cref="EOrmRegionError">A start without its end (missing, unnamed, another known id), a known marker
    /// that shares its line, a known region holding another region or across a conditional, a text that cannot be scanned.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.One (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.SharedBase (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: Copy, DRagLint.FieldRepo.DomainBind.BindRefUnit, DRagLint.FieldRepo.HandlersRegions.OrmContentHash, DRagLint.FieldRepo.HandlersRegions.OrmRegionEdited, DRagLint.FieldRepo.HandlersRegions.OrmStartMarker, DRagLint.FieldRepo.HandlersRegions.TPasDirective.Finish, DRagLint.FieldRepo.HandlersRegions.TPasDirective.RegionName, DRagLint.FieldRepo.OrmBlocks.OrmWithBlocks, DRagLint.FieldRepo.OrmGen.AddTypeUnits, DRagLint.FieldRepo.OrmGen.DefaultsNeedSysUtils (+44 more)</para>
    /// <para>Complexity: 33 (cyclomatic, outer body), 231 lines (full implementation)</para>
    /// <para>Reads: FLoadedTable, FFieldList, FStreamNotes, FNewKey, FKeepSaveForm, FForm, FOverwriteEdited, FKeptEdited (+4 more)   Writes: FKeptEdited, FKeptForeign, FChangedRegions, FDrafts, FStreamNotes, FNoByteStream, FNewKey, FSaveForm (+3 more)</para>
    /// <para>Recursive</para>
    /// <para>Mutates: pRegionCount (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.DomainBind.BindRefUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmContentHash"/>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmRegionEdited"/>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmStartMarker"/>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.Finish"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UpdateRegions(const pText, pTableName: string; pIsInterface: Boolean;
      out pRegionCount: Integer): string;
    /// <summary>Writes one of the two ORM3 runtime units the thin services derive from (v159 ORMGEN2 S4):
    /// uMicServerDataService or uMicClientDataService, its uses clauses computed like every unit the
    /// generator writes.</summary>
    /// <param name="pServer">True = the server base (FireDAC), False = the client base (named pipe).</param>
    /// <param name="pOut">Receives the unit's lines; not cleared.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmBase.GenerateClientBaseUnit, DRagLint.FieldRepo.OrmBase.GenerateServerBaseUnit, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmBase.GenerateClientBaseUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmBase.GenerateServerBaseUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GenerateBaseUnit(pServer: Boolean; pOut: TStringList);
    /// <summary>Supplies the GUID of a new interface; nil = CreateGUID. Tests pin it.</summary>
    property GuidProvider: TFunc<TGUID> read FGuidProvider write FGuidProvider;
    /// <summary>2.7 ORMBIN27: the stream form of the run (--stream-form, --base-units). [] writes both forms; the command line
    /// sets the binary form when nothing is named (2.10).</summary>
    property Form: TOrmFormOptions read FForm write SetForm;
    /// <summary>2.12: why UpdateRegions gives no _CLIENT unit the key of the reply although Form has ofoNewKey; '' = it may.</summary>
    property NewKeyRefusal: string read FNewKeyRefusal write FNewKeyRefusal;
    /// <summary>2.14: GenerateNewServerObject derives the service from TMicServerListService, which adds List and Delete.</summary>
    property ListService: Boolean read FListService write FListService;
    /// <summary>2.14: the unit the generated text takes IThreadStorage from (OrmStorageUnit); '' = IuMicObject.</summary>
    property StorageUnit: string read FStorageUnit write FStorageUnit;
    /// <summary>2.14: writes the unit uMicServerListService, its uses clauses computed like those of every unit.</summary>
    /// <param name="pOut">Receives the lines; not cleared.</param>
    procedure GenerateListUnit(pOut: TStringList);
    /// <summary>2.12: the routines of a data service that stand outside the regions and are not those the generator writes now: the key
    /// text and the key parameters of a _CLIENT unit, NextID and the sequence of a _SERVER unit.</summary>
    /// <param name="pFile">Full path of the unit, for the message.</param>
    /// <param name="pText">The unit as it is after the run.</param>
    /// <param name="pTable">Its table; it is loaded again.</param>
    /// <returns>One ORM_HAND_CODE_PREFIX line that names the routines and one line of the new text; '' when there is no such routine.</returns>
    /// <remarks>Of a unit without the shared base classes only the key parameters of a _CLIENT unit are looked at.</remarks>
    function OldRoutinesNote(const pFile, pText, pTable: string): string;
    /// <summary>2.7: what the last UpdateRegions removed or rewrote for Form, one line each.</summary>
    property FormChanges: TArray<string> read FFormChanges;
    /// <summary>Parameter binding form of region 9; osfLegacy unless set. 2.12: with osfKept UpdateRegions sets the form of the unit.</summary>
    property SaveForm: TOrmSaveForm read FSaveForm write SetSaveForm;
    /// <summary>2.5 (opt-in, --timestamp-bind): the routine region 9 binds a TSQLTimeStamp parameter with, as
    /// '&lt;Unit&gt;.&lt;Routine&gt;' (e.g. 'uMyDates.BindTimeStamp') or a bare '&lt;Routine&gt;'. '' (the default) keeps the
    /// SaveForm line ('QRYSave.Params[n].AsSQLTimeStamp:= Obj.X;').</summary>
    /// <remarks>Set: region 9 writes '&lt;Routine&gt;(QRYSave.Params[n], Obj.X);' in either SaveForm, and the unit part (the
    /// text before the last dot) is the unit of the routine for the uses clauses -- a new _SERVER unit lists it, update-orm
    /// adds it to the uses clause of a unit whose regions call the routine (also without --db). The routine takes
    /// (TFDParam; const TSQLTimeStamp); what it stores for an empty timestamp is the routine's business.</remarks>
    property TimeStampBind: string read FTimeStampBind write FTimeStampBind;
    /// <summary>2.6 ORMBIND26: the domain bindings in force. Not set: the saved ones, read by the first LoadTable.</summary>
    /// <remarks>Set it before LoadTable. A column whose domain has a converted binding keeps the stored type in its field; the
    /// property has the bound type and converts, and the public property X_Stored gives load, save and copies the stored
    /// value.</remarks>
    property DomainBinds: TArray<TOrmDomainBind> read FDomainBinds write SetDomainBinds;
    /// <summary>2.5 ORMENUMTYPED25: the enumeration source file (ORM3: COMMON\MSCTYPES.PAS, found by OrmEnumSourceFile);
    /// '' (the default) = none, every enumeration column is generated as one with RTTI.</summary>
    /// <remarks>Read only, on the first enumeration question after it is set. An enumeration it declares with explicit
    /// ordinals that are not exactly 0..n (None = -1, Letter = 65, gaps: no RTTI) keeps its type in the row interface and
    /// the row class (the class lists it under public: a published property needs RTTI), BinRead (region 19) and the
    /// _SERVER Load of a byte column (region 8) check the byte against its members -- EMicStreamError
    /// '&lt;TABLE&gt;.&lt;COLUMN&gt;: enum byte n is not a member of T' -- and call T.FromByte; never ReadEnumByte&lt;T&gt;,
    /// GetEnumName or TypeInfo. The helper (ToInteger / ToByte / FromInteger / FromByte) is the source's own when it
    /// declares a record helper for T, else the generated unit uMicEnumHelpers (GenerateEnumHelperUnit).
    /// 2.18: a type it declares as a number (T = type SmallInt, or a subrange with 0 inside) starts in Initialize (region 3) at
    /// the constant T_None when the file declares one, else at 0; not at Low(T).</remarks>
    property EnumSource: string read FEnumSource write SetEnumSource;
    /// <summary>Ids of hand-edited regions UpdateRegions overwrites (case-insensitive); ALL (OVERWRITE_ALL) = every one.
    /// Empty (the default) keeps every hand-edited region.</summary>
    property OverwriteEdited: TArray<string> read FOverwriteEdited write FOverwriteEdited;
    /// <summary>Ids of the regions the last UpdateRegions call kept because they were hand-edited (their body no longer
    /// matches the hash of the start marker); empty when it kept none.</summary>
    property KeptEdited: TArray<string> read FKeptEdited;
    /// <summary>1.66 ORMT2-E: the regions without a hash the last UpdateRegions call kept because their body holds lines
    /// no generator form writes (OrmLegacyForeignLines: hand code in a legacy region), each with those lines. Their ids
    /// are in KeptEdited too, so OverwriteEdited and the ask callback decide them like a hand-edited region.</summary>
    property KeptForeign: TArray<TOrmForeignRegion> read FKeptForeign;
    /// <summary>2.6 ORMWHOLE26: every region the last UpdateRegions call looked at, with its old and its generated body, kept or not;
    /// FileName is left to the caller.</summary>
    property Drafts: TArray<TOrmRegionDraft> read FDrafts;
    /// <summary>Per region the last UpdateRegions call regenerated with another body: `&lt;id&gt;: &lt;n&gt;`, n = the
    /// lines removed plus the lines added (a longest-common-subsequence line diff of the two bodies).</summary>
    property ChangedRegions: TArray<string> read FChangedRegions;
    /// <summary>2.12: the property of the one number key column the server draws; '' = the table has none, or two.</summary>
    /// <returns>The name.</returns>
    function NewKeyColumn: string;
    /// <summary>1.65 ORMT-A3: why the last UpdateRegions call did not insert the regions 16 / 17 a u unit with an
    /// enumeration column lacks (its region 2 then has no stored False); 1.66 ORMT2-A: also why it did not insert the
    /// regions 18 / 19 (BinWrite / BinRead) a u unit lacks. Empty when they were present or inserted.</summary>
    property StreamNotes: TArray<string> read FStreamNotes;
    /// <summary>True writes the pre-1.59 _SERVER / _CLIENT units (every service carries its own Load / Save
    /// scaffolding); False (the default) writes thin units on TMicServerDataService / TMicClientDataService
    /// (v159 ORMGEN2 S4). Tests use the old form to exercise update-orm on the units ORM3 has.</summary>
    property FatServices: Boolean read FFatServices write FFatServices;
    /// <summary>The drag-lint index the uses clauses are computed from (symbol -> declaring unit);
    /// nil = the generator's own table only (v159 ORMGEN2 S6). With a resolver, UpdateRegions also
    /// refreshes the uses clauses of an existing unit (DRagLint.FieldRepo.OrmUses.OrmRefreshUses).</summary>
    property UnitResolver: TOrmUnitResolver read FUnitResolver write FUnitResolver;
    /// <summary>The 'uses -X' / 'uses +X' changes the last UpdateRegions call made; empty without a
    /// resolver or when the clauses were already right.</summary>
    property UsesChanges: TArray<string> read FUsesChanges;
    /// <summary>Number of generator fields of the loaded table (0 when every row of the table
    /// has a FIELD_KIND other than 1).</summary>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: FFieldList.Count.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Reads: FFieldList</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.AddCheckedEnumRead"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyForm"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ApplyParamNames"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.BoundRefs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldCount: Integer;
    /// <summary>True when the loaded table has a generated column of that name.</summary>
    /// <param name="pIdent">Identifier form of the column name; letter case does not matter.</param>
    /// <returns>True for a column of the current field list.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.EarlyRefusal (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.LostBinding (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UseFreshParamNames (DRagLint.FieldRepo.OrmGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Reads: FFieldList</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasColumn(const pIdent: string): Boolean;
    /// <summary>1.66 ORMT2-A: the columns of the loaded table in the order the generated BinWrite writes them
    /// (regions 18 / 19), each with its wire form.</summary>
    /// <returns>One entry per generator field (FIELD_KIND = 1), ordered by FIELD_NAME as LoadTable reads them; empty
    /// before LoadTable.</returns>
    /// <remarks>
    /// The seam ORMT2-C builds its per-table round-trip test on: region 19 is generated from this list, so a
    /// test generated from it covers exactly the fields BinWrite / BinRead stream.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmCalc.LoadEventTable (DRagLint.FieldRepo.OrmCalc.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateSection19 (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmTestGen.PlanGenOrmTests (DRagLint.FieldRepo.OrmTestGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.OrmGen.OrmBinKind, DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName, DRagLint.FieldRepo.OrmGen.TOrmField.StoredName, DRagLint.FieldRepo.OrmGen.TOrmGenerator.ExplicitEnumBytes, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.IndexOf, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Reads: FFieldList, FKeyFields</para>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmBinKind"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.GetCurrentFieldName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmField.StoredName"/>
    /// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.ExplicitEnumBytes"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BinFields: TArray<TOrmBinField>;
    /// <summary>Adds the units that code put into a finished unit needs (2.9: the regions with stored event code).</summary>
    /// <param name="pText">The unit with that code.</param>
    /// <param name="pDeclared">The part of the code that stands in the interface section.</param>
    /// <param name="pCode">The part that stands in the implementation section.</param>
    /// <param name="pMore">Names and their units beside the generator's table; an index wins over both.</param>
    /// <param name="pMust">Units that are added in any case.</param>
    /// <returns>The unit; nothing is removed from its uses clauses.</returns>
    /// <remarks>Needs LoadTable. A name no table and no index knows adds nothing.</remarks>
    function WithNeededUnits(const pText, pDeclared, pCode: string; const pMore: TArray<TPair<string, string>>; const pMust: TArray<string>): string;
  end;

  /// <summary>Kind of a planned file write.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookupLayer.pas), declaration (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.CLI.RepoLookupLayer.RunRepoLookupLayerVerb (DRagLint.CLI.RepoLookupLayer.pas), DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmChangeKind = (ockNew, ockChanged, ockUnchanged);

  /// <summary>One file a generator verb would write.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoLookupLayer.JsonOf (DRagLint.CLI.RepoLookupLayer.pas) ?, DRagLint.CLI.RepoLookupLayer.PrintText (DRagLint.CLI.RepoLookupLayer.pas) ?, DRagLint.FieldRepo.LookupLayer.PlanFile (DRagLint.FieldRepo.LookupLayer.pas), DRagLint.FieldRepo.LookupLocal.FileChange (DRagLint.FieldRepo.LookupLocal.pas), DRagLint.FieldRepo.OrmGen.ChangeOf (DRagLint.FieldRepo.OrmGen.pas) (+60 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookupLayer, DRagLint.FieldRepo.DataServiceGen, DRagLint.FieldRepo.FieldEvents, DRagLint.FieldRepo.LookupLayer, DRagLint.FieldRepo.LookupLocal, DRagLint.FieldRepo.LookupSource, DRagLint.FieldRepo.OrmAdopt, DRagLint.FieldRepo.OrmGen, DRagLint.FieldRepo.OrmPlanJson, DRagLint.FieldRepo.OrmRun, DRagLint.FieldRepo.OrmTestGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmFileChange = record
    /// <summary>Full path of the file.</summary>
    FileName: string;
    /// <summary>New, changed or unchanged.</summary>
    Kind: TOrmChangeKind;
    /// <summary>Current file text ('' for a new file).</summary>
    OldText: string;
    /// <summary>Text the verb writes.</summary>
    NewText: string;
    /// <summary>update-orm: one `&lt;id&gt;: &lt;n&gt;` per regenerated region whose body differs from the
    /// generated one (n = lines removed + lines added); a region whose marker only gets its hash is not listed.</summary>
    Regions: TArray<string>;
    /// <summary>update-orm with an index (v159 ORMGEN2 S6): one 'uses -X' / 'uses +X' per unit it removes from / adds to the uses clauses.</summary>
    UsesChanges: TArray<string>;
    /// <summary>upgrade-orm-headers --fix-callers (1.66 ORMT2-D): one 'L:C AssignI -&gt; Assign (receiver)' per call it rewrites in this file.</summary>
    CallerFixes: TArray<string>;
    /// <summary>update-orm --stream-form (2.7): one line per thing removed or rewritten for the binary form.</summary>
    FormChanges: TArray<string>;
    /// <summary>update-orm (2.16): one line per property whose label in the unit is not the one of the repository (OrmFieldLabelChanges).</summary>
    LabelChanges: TArray<string>;
    /// <summary>update-orm (2.12): one line per NextID that read its number without fetching it and now draws it.</summary>
    NumberFixes: TArray<string>;
    /// <summary>update-orm (2.10): the unit holds the older stream form and keeps it, because nothing names a form.</summary>
    FormKept: Boolean;
  end;

/// <summary>True when a line opens a numbered region: a '{$REGION' named DB-RAD or DLFR and an ORM id, nothing else
/// (TableTools IsRegionStart accepted any name containing DB-RAD).</summary>
/// <param name="pLine">One source line without its line end.</param>
/// <param name="pRegionId">Receives the upper-case id ('2', '1A', 'CL-KEY'); '' when False.</param>
/// <returns>True for a '{$REGION 'DB-RAD &lt;id&gt;'}' or '{$REGION 'DLFR &lt;id&gt;'}' line, known id or not.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.HandDeclsNamedByNew (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmPreserve.GeneratedIds (DRagLint.FieldRepo.OrmPreserve.pas), DRagLint.FieldRepo.OrmPreserve.OutsideLines (DRagLint.FieldRepo.OrmPreserve.pas), DRagLint.FieldRepo.OrmPreserve.OutsideLines.TakeSectionHead (DRagLint.FieldRepo.OrmPreserve.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.OrmRegionId, DRagLint.FieldRepo.OrmGen.RegionName</para>
/// <para>Returns: pRegionId &lt;&gt; ''</para>
/// <para>Mutates: pRegionId (out)</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmRegionId"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.RegionName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsOrmRegionStart(const pLine: string; out pRegionId: string): Boolean;

/// <summary>True when a line closes a numbered region: a '{$ENDREGION' named DB-RAD or DLFR and an ORM id.</summary>
/// <param name="pLine">One source line without its line end.</param>
/// <returns>True for a '{$ENDREGION 'DB-RAD &lt;id&gt;'}' or '{$ENDREGION 'DLFR &lt;id&gt;'}' line.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.HandDeclsNamedByNew (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.OrmChangeDiff (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmPreserve.OutsideLines (DRagLint.FieldRepo.OrmPreserve.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.OrmRegionId, DRagLint.FieldRepo.OrmGen.RegionName</para>
/// <para>Returns: OrmRegionId(RegionName(pLine, '{$ENDREGION')) &lt;&gt; ''</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmRegionId"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.RegionName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsOrmRegionEnd(const pLine: string): Boolean;

/// <summary>True when a region id is one the generator writes (GenerateRegion knows it): 1, 1A, 2 .. 15, 8A, 9A, 8K,
/// 9K, 16, 17, 18, 19 (1.66 ORMT2-A: BinWrite / BinRead) and CL-KEY / CL-LOAD / CL-SAVE / CL-DEL / CL-NEXTID.
/// Any other id (DB-RAD 99) is hand code.</summary>
/// <param name="pRegionId">An id as IsOrmRegionStart returns it.</param>
/// <returns>True for a generator-owned id (any case).</returns>
/// <remarks>
/// 1.66 ORMT2-B: repo verify-preserve cuts only the bodies of these regions.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmPreserve.GeneratedIds (DRagLint.FieldRepo.OrmPreserve.pas), DRagLint.FieldRepo.OrmPreserve.OutsideLines (DRagLint.FieldRepo.OrmPreserve.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: True; False</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsOrmGeneratedRegionId(const pRegionId: string): Boolean;
/// <summary>1.66 ORMT2-A: the wire form of a column on the ORM3 Binary object format.</summary>
/// <param name="pVarType">VAR_TYPE of the repository row; letter case does not matter.</param>
/// <param name="pIsEnum">ISENUM of the row: an enumeration is one byte whatever its VAR_TYPE.</param>
/// <returns>The kind; obkUnknown for a type the Writer of region 10 does not stream either.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.BinFields (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: System.StrUtils.IndexText</para>
/// <para>Returns: obkEnumByte; if I &lt; 0 then obkUnknown</para>
/// <seealso cref="System.StrUtils.IndexText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmBinKind(const pVarType: string; pIsEnum: Boolean): TOrmBinKind;

/// <summary>Plans repo update-orm: regenerates the DB-RAD regions of i&lt;T&gt;.PAS and
/// u&lt;T&gt;.PAS in pCodeDir, u&lt;T&gt;_SERVER.PAS in pServerDir and u&lt;T&gt;_CLIENT.PAS in
/// pClientDir for each table. A missing file is skipped and named in pSkipped; so is a table
/// without a FIELD_KIND = 1 row (TableTools would have emptied its regions), and a u&lt;T&gt; unit
/// whose old 'with Source' / 'with Dest' header would hide the parameter behind a column named
/// SOURCE / DEST (repo upgrade-orm-headers first), and every unit UpdateRegions refuses (its line in pSkipped
/// starts with REFUSED behind the file name).</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pCodeDir">Folder of the i/u units (COMMON\OBJECTS).</param>
/// <param name="pServerDir">Folder of the _SERVER units; '' = skip them.</param>
/// <param name="pClientDir">Folder of the _CLIENT units; '' = skip them.</param>
/// <param name="pTables">Tables to update; empty = every repository table.</param>
/// <param name="pSkipped">Receives one line per file that does not exist; not cleared.</param>
/// <param name="pSaveForm">Region 9 parameter binding form (TOrmSaveForm).</param>
/// <param name="pOverwrite">Ids of hand-edited regions to overwrite in every unit (OVERWRITE_ALL = all); nil = none.</param>
/// <param name="pAsk">Asked once per hand-edited region not in pOverwrite; nil (non-interactive) = keep it.</param>
/// <param name="pResolver">The drag-lint index; given, each unit's uses clauses are refreshed too (OrmRefreshUses); nil = left alone.</param>
/// <param name="pTimeStampBind">TOrmGenerator.TimeStampBind of the run (2.5, --timestamp-bind); '' = the pSaveForm line; ORM_TS_BIND_NONE = the pSaveForm line on purpose (2.5 ORMBINDSETTING25: with '' a unit whose region 9 calls a bind routine is REFUSED instead of reverted).</param>
/// <param name="pDomainBinds">2.6 ORMBIND26: domain bindings of this run; each replaces the saved one of its domain; nil = the
/// saved ones. A unit that carries a binding nobody declares any more is left unchanged ('REFUSED').</param>
/// <param name="pForm">Switches for the form of the generated code (TOrmFormOptions); [] = the form used before the switches.</param>
/// <returns>One entry per existing file, in table order (i, u, _SERVER, _CLIENT). A unit with a kept hand-edited
/// region is still planned (its other regions updated) and gets one pSkipped line per kept region:
/// '&lt;file&gt;: REFUSED region &lt;id&gt;, hand-edited ...'.</returns>
/// <exception cref="EOrmGenError">A named table is not in the repository.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: ChangeOf, ContainsText, DRagLint.FieldRepo.DomainBind.LoadDomainBinds, DRagLint.FieldRepo.DomainBind.MergeDomainBinds, DRagLint.FieldRepo.OrmGen.CheckedTables, DRagLint.FieldRepo.OrmGen.GenerateStreamFieldsUnit, DRagLint.FieldRepo.OrmGen.KnownRegionIds, DRagLint.FieldRepo.OrmGen.LostZoneProblem, DRagLint.FieldRepo.OrmGen.OrmEnumSourceFile, DRagLint.FieldRepo.OrmGen.OrmPlanFile (+65 more)</para>
/// <para>Returns: L.ToArray</para>
/// <para>Complexity: 19 (cyclomatic, outer body), 411 lines (full implementation)</para>
/// <para>Catches: EOrmRegionError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.DomainBind.LoadDomainBinds"/>
/// <seealso cref="DRagLint.FieldRepo.DomainBind.MergeDomainBinds"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.CheckedTables"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.GenerateStreamFieldsUnit"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.KnownRegionIds"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanUpdateOrm(pRepo: TFDConnection; const pCodeDir, pServerDir, pClientDir: string;
  const pTables: TArray<string>; pSkipped: TStrings; pSaveForm: TOrmSaveForm = osfLegacy;
  const pOverwrite: TArray<string> = nil; const pAsk: TOrmAskOverwrite = nil;
  const pResolver: TOrmUnitResolver = nil; const pTimeStampBind: string = '';  // dl:ok default-parameter@7779 -- REVIEWED 2026-12-24 SELFLZ26: trailing defaults keep the callers written before the option unchanged, as on the parameters beside it
  const pDomainBinds: TArray<TOrmDomainBind> = nil; pForm: TOrmFormOptions = []): TArray<TOrmFileChange>;  // dl:ok default-parameter@1434 -- REVIEWED 2026-12-23 v250 ORMBINDTS25: trailing defaults keep every existing caller (tests, the schema hook) unchanged; '' = the output before the option

/// <summary>The numbered regions update-orm would regenerate in a unit.</summary>
/// <param name="pText">The unit text.</param>
/// <returns>The ids in the order of the text.</returns>
/// <exception cref="EOrmRegionError">update-orm refuses the unit.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoHandlers.ReadsTheSame (DRagLint.CLI.RepoHandlers.pas), DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmGen.TrustedRegions</para>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TrustedRegions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmRegionIds(const pText: string): TArray<string>;

/// <summary>Plans repo upgrade-orm-headers: the u&lt;T&gt;.PAS units of pCodeDir with the generated
/// Assign / AssignTo / Reader headers of TableTools replaced by their 1.54 form
/// (UpgradeOrmHeaderText), and the generated AssignI of each i&lt;T&gt;.PAS / u&lt;T&gt;.PAS pair replaced by the
/// overloaded Assign (UpgradeOrmAssignPair: both units or neither). Regions and everything else stay byte for byte.
/// Every remaining call of AssignI in a unit under pCodeDir is listed in pSkipped as file(line). With pCallerSites (--fix-callers,
/// 1.66 ORMT2-D) the calls of AssignI whose receiver is the class or interface of a pair that ends converted are rewritten to Assign
/// (FixAssignICallSites), wherever the file is; a file in which any such site no longer reads AssignI( is left alone and its
/// sites are listed in pSkipped as stale. REVFIX-166: ApplyOrmChanges writes 7-bit ASCII, so a unit holding a character
/// above 127 is REFUSED, never planned (pSkipped: '&lt;file&gt;: REFUSED, ... above 127 ...'): an i or u unit refuses
/// both units of its pair (and the pair's calls are then not rewritten), a hand unit keeps its calls of AssignI.</summary>
/// <param name="pRepo">Open repository (the table list).</param>
/// <param name="pCodeDir">Folder of the u units (COMMON\OBJECTS).</param>
/// <param name="pTables">Tables; empty = every repository table.</param>
/// <param name="pSkipped">Receives one line per missing unit and per header left alone because it
/// is not in the generated form; not cleared.</param>
/// <param name="pCallerSites">The resolved call sites of AssignI from the index of the calling project; nil (the default) =
/// no call is edited.</param>
/// <returns>One entry per existing u unit and per existing i unit, in table order, then one per other file with a
/// rewritten call.</returns>
/// <exception cref="EOrmGenError">A named table is not in the repository.</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: ChangeOf, DRagLint.FieldRepo.HandlersRegions.IsAsciiText, DRagLint.FieldRepo.OrmGen.CheckedTables, DRagLint.FieldRepo.OrmGen.ConvertedAssignTables, DRagLint.FieldRepo.OrmGen.NonAsciiRefusal, DRagLint.FieldRepo.OrmGen.PlanCallerFixes, DRagLint.FieldRepo.OrmGen.PlanUpgradeOrmHeaders.Planned1, DRagLint.FieldRepo.OrmGen.PlanUpgradeOrmHeaders.TextOf, DRagLint.FieldRepo.OrmGen.ReadUnitText, DRagLint.FieldRepo.OrmGen.TOrmGenerator.Create (+24 more)</para>
/// <para>Returns: L.ToArray</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.IsAsciiText"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.CheckedTables"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.ConvertedAssignTables"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.NonAsciiRefusal"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.PlanCallerFixes"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanUpgradeOrmHeaders(pRepo: TFDConnection; const pCodeDir: string; const pTables: TArray<string>;
  pSkipped: TStrings; const pCallerSites: TArray<TOrmCallerSite> = nil): TArray<TOrmFileChange>;

/// <summary>Plans writing one generated unit: compares the lines (joined with CRLF) with the
/// current file.</summary>
/// <param name="pFileName">Target file.</param>
/// <param name="pLines">The generated lines.</param>
/// <returns>ockNew when the file does not exist, else ockChanged / ockUnchanged.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.FieldEvents.PlanRowUnit (DRagLint.FieldRepo.FieldEvents.pas), DRagLint.FieldRepo.OrmGen.PlanDesignTimePair (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanEnumHelperUnit (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanGenOrm (DRagLint.FieldRepo.OrmGen.pas) (+3 more)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmGen.ChangeOf, DRagLint.FieldRepo.OrmGen.OrmJoinLines, DRagLint.FieldRepo.OrmGen.ReadUnitText, DRagLint.FieldRepo.OrmGen.StampOrmRegions, DRagLint.FieldRepo.OrmGen.TrimLineEnds</para>
/// <para>Returns: ChangeOf(pFileName, OldL, StampOrmRegions(OrmJoinLines(pLines)), Exists)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.ChangeOf"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmJoinLines"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.ReadUnitText"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.StampOrmRegions"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TrimLineEnds"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmPlanFile(const pFileName: string; pLines: TStrings): TOrmFileChange;

/// <summary>--begin-end on: one statement behind then, else and do stands between begin and end (2.11).</summary>
/// <param name="pPlan">The planned units.</param>
/// <param name="pOnlyNew">True for update-orm: a unit that exists has hand code, there the regions are bracketed alone.</param>
/// <returns>The plan with the new text and the hashes of its regions.</returns>
function OrmBeginEndPlan(const pPlan: TArray<TOrmFileChange>; pOnlyNew: Boolean): TArray<TOrmFileChange>;

/// <summary>2.5 ORMENUMTYPED25: the enumeration source of the ORM units -- MSCTYPES.PAS in the first of pDirs that holds
/// it, else in the parent folder of that dir (ORM3: --code-dir COMMON\OBJECTS finds COMMON\MSCTYPES.PAS).</summary>
/// <param name="pDirs">The folders to look in, in order; '' entries are skipped.</param>
/// <returns>The full file name, or '' when no folder (nor its parent) has the file.</returns>
/// <remarks>Touches the file system (existence checks only).</remarks>
function OrmEnumSourceFile(const pDirs: array of string): string;

/// <summary>2.5 ORMENUMTYPED25: the unit uMicEnumHelpers -- one record helper (ToInteger, ToByte, FromInteger, FromByte)
/// per enumeration of pEnumSource that has explicit ordinals (no RTTI), is named by pUsedTypes and has no record helper in
/// pEnumSource.</summary>
/// <param name="pEnumSource">The enumeration source file (OrmEnumSourceFile); read only, never changed.</param>
/// <param name="pUsedTypes">The enumeration types of the repository's enumeration columns (case-insensitive).</param>
/// <param name="pOut">Receives the unit's lines; cleared first.</param>
/// <returns>True when at least one helper was written; False (pOut empty) when none is needed.</returns>
/// <remarks>The members keep their declared ordinals: no filler, no renumbering. ToInteger gives the ordinal (-1 stays -1),
/// ToByte its byte (-1 = 255); FromInteger / FromByte raise EConvertError naming the type and the value for a value that is
/// no member. An enumeration whose ordinals do not fit one byte (below -128, above 255, or two members on one byte) gets no
/// helper. The unit uses the source's own unit (its file name).</remarks>
function GenerateEnumHelperUnit(const pEnumSource: string; const pUsedTypes: TArray<string>; pOut: TStrings): Boolean;

/// <summary>1.66 ORMT2-C: the tables a generator verb works on (public since gen-orm-tests plans outside this unit).</summary>
/// <param name="pGen">A generator on the open repository.</param>
/// <param name="pTables">The --table names; empty = every table of the repository.</param>
/// <returns>pTables as given, or pGen.TableNames when pTables is empty.</returns>
/// <exception cref="EOrmGenError">A name in pTables is not a table of the repository (letter case does not matter).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.ConvertedAssignTables (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanGenOrm (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpdateOrm (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpgradeOrmHeaders (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmTestGen.PlanGenOrmTests (DRagLint.FieldRepo.OrmTestGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmGen.TOrmGenerator.TableNames, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
/// <para>Returns: All; pTables</para>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.TableNames"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckedTables(pGen: TOrmGenerator; const pTables: TArray<string>): TArray<string>;

/// <summary>The columns of a table that gen-orm / gen-dataservice cannot type: FIELD_KIND = 1 rows that are neither
/// calculated nor lookup and whose VAR_TYPE or FIELD_AS_TYPE is NULL or blank (v162 ORMGEN5.2 D1).</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pTable">TABLE_NAME to check.</param>
/// <returns>The FIELD_NAMEs, ordered by name; empty when every column is typed.</returns>
/// <remarks>
/// An untyped column makes the generated unit not compile (a field with no type), so PlanGenOrm and
/// PlanGenDataService REFUSE such a table and name the first column. Reads only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.RefuseTypeless (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmGen.ColumnsWhere</para>
/// <para>Returns: ColumnsWhere(pRepo, pTable, 'TRIM(COALESCE(VAR_TYPE, '''')) = '''' OR TRIM(COALESCE(FIELD_AS_TYPE, '''')) = ''''')</para>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.ColumnsWhere"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TypelessColumns(pRepo: TFDConnection; const pTable: string): TArray<string>;
/// <summary>Refuses a table with an untyped column (v162 ORMGEN5.2 D1): the line
/// '&lt;pUnitFile&gt;: REFUSED, both units of &lt;table&gt; are left unchanged: column &lt;C&gt; has no VAR_TYPE / FIELD_AS_TYPE ...'.</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pTable">TABLE_NAME to check.</param>
/// <param name="pUnitFile">File name the line starts with.</param>
/// <param name="pSkipped">Receives the line; nil = raise EOrmGenError with it.</param>
/// <returns>True when the table is refused (the caller leaves it out of every plan and list).</returns>
/// <exception cref="EOrmGenError">The table is refused and pSkipped is nil.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.RefuseTable (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmReadBack.TOrmReader.ReadTable (DRagLint.FieldRepo.OrmReadBack.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmGen.ColumnsWhere, DRagLint.FieldRepo.OrmGen.SameIdentifier, DRagLint.FieldRepo.OrmGen.TypelessColumns, DRagLint.FieldRepo.OrmNames.OrmNameProblem, System.Classes.TStrings.Add, System.SysUtils.Exception.Create/1, System.SysUtils.Format/2</para>
/// <para>Returns: False; Cols &lt;&gt; nil</para>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.ColumnsWhere"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.SameIdentifier"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TypelessColumns"/>
/// <seealso cref="DRagLint.FieldRepo.OrmNames.OrmNameProblem"/>
/// <seealso cref="System.Classes.TStrings.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RefuseTypeless(pRepo: TFDConnection; const pTable, pUnitFile: string; pSkipped: TStrings): Boolean;
/// <summary>2.11: RefuseTypeless, and the same for a table with a TIME WITH TIME ZONE column: FireDAC reads and stores it without the
/// zone.</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pTable">TABLE_NAME to check.</param>
/// <param name="pUnitFile">File name the line starts with.</param>
/// <param name="pSkipped">Receives the line; nil = raise EOrmGenError with it.</param>
/// <returns>True when the table is refused.</returns>
/// <exception cref="EOrmGenError">The table is refused and pSkipped is nil.</exception>
function RefuseTable(pRepo: TFDConnection; const pTable, pUnitFile: string; pSkipped: TStrings): Boolean;
/// <summary>Plans repo gen-orm: new i&lt;T&gt;.PAS and u&lt;T&gt;.PAS in pCodeDir per table.</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pCodeDir">Target folder.</param>
/// <param name="pTables">Tables to generate; empty = every repository table.</param>
/// <param name="pGuidProvider">GUID source for the interfaces; nil = CreateGUID.</param>
/// <param name="pResolver">The drag-lint index the uses clauses are computed from; nil = the generator's table.</param>
/// <param name="pSkipped">Receives one '&lt;file&gt;: WARNING, &lt;names&gt; declared outside the DB-RAD regions ...' line per existing
/// unit that holds such a type (a warning, not a refusal: the pair is still planned); nil = the warning is dropped. Also receives
/// the REFUSED line of a table with an untyped column.</param>
/// <param name="pDomainBinds">Domain bindings of this run; each replaces the saved one of its domain; nil = the saved ones.</param>
/// <param name="pForm">Switches for the form of the generated code (TOrmFormOptions); [] = the form used before the switches.</param>
/// <returns>Two entries per table (interface, implementation); none for a table with an untyped column. Then uMicStreamFields
/// when needed, and -- when any table was planned -- the design-time pair uMicOrmRegister.PAS and dclMicOrm.dpk (v170
/// REGSPLIT, see remarks).</returns>
/// <exception cref="EOrmGenError">A named table is not in the repository; or pSkipped is nil and a table has an untyped column.</exception>
/// <remarks>
/// <para>Hand-written types outside the regions (v161 ORMGEN4.2, ORM3 iFOLDERS TLotStatusCode): gen-orm writes a
/// FRESH unit, so a type an existing i&lt;T&gt;.PAS / u&lt;T&gt;.PAS declares outside the DB-RAD regions (interface
/// section, '&lt;name&gt; =' at the start of a line) and the generated code names (a VAR_TYPE) would be dropped and
/// the unit would not compile. v169 ORM168 (owner design OQ14: warn, never refuse): the table is still PLANNED and a
/// WARNING line names the type and update-orm, which regenerates only the regions; with --backup the hand-written unit is
/// kept as .BCKn. An --apply run exits 0 (the line is not a REFUSED line). It counts in the 'skipped' tally of the verb
/// summary. Not carried over: copying hand-written text into a fresh unit would make gen-orm a second, partial update-orm
/// (which text, which section, which order) for the one case update-orm already handles byte for byte. A hand-written type the generated code does not name is no reason
/// to refuse (the fresh unit compiles without it); a name the generated code declares itself is not hand-written.</para>
/// <para>Design time (v170 REGSPLIT, owner ruling 2026-12-06, ORMGEN8): the ORM units are runtime units, linked statically into
/// CLIENT and SERVER, and declare no Register. uMicOrmRegister.PAS holds the one Register: RegisterComponents('Micronite', ...)
/// over every Tmc&lt;T&gt; of pCodeDir once the plan is applied (the folder's units and this run's), as few lines as
/// line-too-long allows, each carrying the generator's component-palette-icon review. A unit that still declares its own
/// Register (generated before 1.70) is not registered again. dclMicOrm.dpk is design-only, requires the RTL / VCL / FireDAC packages the IDE loads, and contains
/// uMicOrmRegister and every i / u pair (no runtime ORM package exists to require). Both are rewritten on every run.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.PlanVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DomainBind.LoadDomainBinds, DRagLint.FieldRepo.DomainBind.MergeDomainBinds, DRagLint.FieldRepo.OrmGen.CheckedTables, DRagLint.FieldRepo.OrmGen.GenerateStreamFieldsUnit, DRagLint.FieldRepo.OrmGen.HandDeclsNamedByNew, DRagLint.FieldRepo.OrmGen.OrmEnumSourceFile, DRagLint.FieldRepo.OrmGen.OrmPlanFile, DRagLint.FieldRepo.OrmGen.PlanDesignTimePair, DRagLint.FieldRepo.OrmGen.PlanEnumHelperUnit, DRagLint.FieldRepo.OrmGen.PlanPublicUnits (+18 more)</para>
/// <para>Returns: L.ToArray</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 72 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.DomainBind.LoadDomainBinds"/>
/// <seealso cref="DRagLint.FieldRepo.DomainBind.MergeDomainBinds"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.CheckedTables"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.GenerateStreamFieldsUnit"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.HandDeclsNamedByNew"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanGenOrm(pRepo: TFDConnection; const pCodeDir: string; const pTables: TArray<string>;
  const pGuidProvider: TFunc<TGUID>; const pResolver: TOrmUnitResolver = nil; pSkipped: TStrings = nil;  // dl:ok default-parameter@e48b -- REVIEWED 2026-12-24 SELFLZ26: trailing defaults keep the callers written before the option unchanged, as on the parameters beside it
  const pDomainBinds: TArray<TOrmDomainBind> = nil; pForm: TOrmFormOptions = []): TArray<TOrmFileChange>;  // dl:ok default-parameter@1434 -- REVIEWED 2026-12-24 SELFLZ26: trailing defaults keep the callers written before the option unchanged, as on the parameters beside it

/// <summary>2.7 ORMBIN27: plans the public base units (OrmPublicUnit) that are absent.</summary>
/// <param name="pUnits">The unit names.</param>
/// <param name="pDirs">The first one receives the units; a unit in any of them, or in the folder above one, is present.</param>
/// <param name="pResolver">2.11: the index; a unit it has a file for is present too. nil = none.</param>
/// <param name="pPlan">Receives the new files.</param>
/// <param name="pSkipped">Receives one line per unit that is present; nil = none.</param>
/// <param name="pStorageUnit">The unit that declares IThreadStorage (OrmStorageUnit).</param>
procedure PlanPublicUnits(const pUnits: array of string; const pDirs: TArray<string>; const pResolver: TOrmUnitResolver;
  pPlan: TList<TOrmFileChange>; pSkipped: TStrings; const pStorageUnit: string);

/// <summary>2.7 ORMBIN27: plans uMicFieldHelpers when a unit of the plan uses it and it is absent.</summary>
/// <param name="pDirs">As PlanPublicUnits.</param>
/// <param name="pResolver">The index; a uMicFieldHelpers it holds counts as present. nil = none.</param>
/// <param name="pPlan">The plan so far; receives the unit.</param>
procedure PlanFieldHelperUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPlan: TList<TOrmFileChange>);

/// <summary>2.11: plans uMicColumnValues when a unit of the plan uses it and it is absent.</summary>
/// <param name="pDirs">As PlanPublicUnits.</param>
/// <param name="pResolver">The index; a uMicColumnValues it holds counts as present. nil = none.</param>
/// <param name="pPlan">The plan so far; receives the unit.</param>
procedure PlanColumnValuesUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPlan: TList<TOrmFileChange>);

/// <summary>2.12: plans uMicNextNumber when a unit of the plan uses it and it is absent.</summary>
/// <param name="pDirs">As PlanPublicUnits.</param>
/// <param name="pResolver">The index; a uMicNextNumber it holds counts as present. nil = none.</param>
/// <param name="pPlan">The plan so far; receives the unit.</param>
/// <param name="pStorageUnit">The unit that declares IThreadStorage (OrmStorageUnit).</param>
procedure PlanNextNumberUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPlan: TList<TOrmFileChange>; const pStorageUnit: string);

/// <summary>Writes every planned file whose Kind is not ockUnchanged as 7-bit ASCII
/// (TableTools TEncoding.ASCII); an existing file is first copied to &lt;file&gt;.BCK&lt;n&gt;
/// with the first free n (TableTools CreateBackupFile). Each file is written to a temporary file beside it and renamed
/// over it; an existing file keeps the name the disk spells (uOrders.pas stays uOrders.pas when the plan says
/// uORDERS.PAS, REVFIX-166).</summary>
/// <exception cref="EOrmFileError">A path has more than 259 characters; nothing was written.</exception>
/// <param name="pChanges">The plan.</param>
/// <param name="pBackup">False skips the .BCKn copy.</param>
/// <returns>Number of files written.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookupLayer.RunRepoLookupLayerVerb (DRagLint.CLI.RepoLookupLayer.pas), DRagLint.FieldRepo.OrmRun.ApplyOrmChangesRun (DRagLint.FieldRepo.OrmRun.pas)</para>
/// <para>Calls: DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.FieldRepo.OrmGen.BackupFile, DRagLint.FieldRepo.OrmGen.WriteFileThroughTemp, System.SysUtils.ExtractFilePath, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetBytes/1</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.BackupFile"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.WriteFileThroughTemp"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyOrmChanges(const pChanges: TArray<TOrmFileChange>; pBackup: Boolean): Integer;

/// <summary>Dry-run diff of one planned file: a '--- / +++' header and, for each changed
/// DB-RAD region (or the whole file when it is new), an '@@ line N @@' hunk with the old
/// lines prefixed '-' and the new ones '+'; lines a region keeps at its start or end are
/// left out of the hunk. Lines outside the regions that differ get a hunk of their own; a file
/// whose lines are equal but whose line ends differ gets '@@ line ends only @@'.</summary>
/// <param name="pChange">One planned file.</param>
/// <returns>'' for an unchanged file; else the diff text with CRLF line ends.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookupLayer.PrintText (DRagLint.CLI.RepoLookupLayer.pas), DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmPlanJson.OrmUnitJson (DRagLint.FieldRepo.OrmPlanJson.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmGen.IsOrmRegionEnd, DRagLint.FieldRepo.OrmGen.OrmChangeDiff.EmitHunk, DRagLint.FieldRepo.OrmGen.OrmSplitLines, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: ''; SB.ToString</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 81 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.IsOrmRegionEnd"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmChangeDiff.EmitHunk"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmSplitLines"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmChangeDiff(const pChange: TOrmFileChange): string;

/// <summary>Splits text into lines like TStringList.Text (CR, LF and CRLF all end a line;
/// a final line end does not add an empty line).</summary>
/// <param name="pText">Any text.</param>
/// <returns>The lines without line ends.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookupLayer.PrintText (DRagLint.CLI.RepoLookupLayer.pas), DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.DifferingLines (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.HandDeclsNamedByNew (DRagLint.FieldRepo.OrmGen.pas) (+2 more)</para>
/// <para>Calls: System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr, System.Classes.TStrings.ToStringArray</para>
/// <para>Returns: SL.ToStringArray</para>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <seealso cref="System.Classes.TStrings.ToStringArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmSplitLines(const pText: string): TArray<string>;

/// <summary>Joins lines the way TStringList.SaveToFile does: every line followed by CRLF.</summary>
/// <param name="pLines">The lines.</param>
/// <returns>The text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.OrmPlanFile (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: System.Classes.TStrings.GetEnumerator, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="System.Classes.TStrings.GetEnumerator"/>
/// <seealso cref="System.Classes.TStringsEnumerator.GetCurrent"/>
/// <seealso cref="System.Classes.TStringsEnumerator.MoveNext"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmJoinLines(const pLines: TStrings): string;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Core.Encoding,
  DRagLint.Core.OutputEncoding,
  DRagLint.FieldRepo.FbTypes,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- DOMAIN_NAME exists above the first schema version, which that unit owns
  DRagLint.FieldRepo.OrmNames,
  DRagLint.FieldRepo.OrmFile,
  DRagLint.FieldRepo.OrmListService,
  DRagLint.FieldRepo.OrmBlocks,
  DRagLint.FieldRepo.OrmNewKey,  // dl:unit DRagLint.FieldRepo.OrmNewKey accepted -- the id of the region belongs to the unit that inserts it; the generator fills it
  DRagLint.FieldRepo.OrmPublicBase,
  DRagLint.FieldRepo.OrmFieldLabels,
  DRagLint.FieldRepo.OrmStorage,
  DRagLint.FieldRepo.OrmBase, // dl:unit DRagLint.FieldRepo.OrmBase accepted -- the generated base-class names (ORM_SERVER/CLIENT_BASE_CLASS) are one source the generator and DataServiceGen share
  DRagLint.Lint.ReviewMarker,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Charts.Diff,
  DRagLint.Refactor.TextEdit,
  DRagLint.FieldRepo.HandlersRegions,
  DRagLint.FieldRepo.OrmLegacyForm,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Param;

const
  STPicture = 'TABZMemoryStream';
  { 1.65 ORMT-A2 (A9 = H4): TPicture is owned too -- created in 14, freed in 15, copied by content }
  CreatableTypes: array [0 .. 2] of string = (STPicture, 'TStringList', 'TPicture');
  { v240 ORMGEN24: the unit only the generated regions call (StreamIn / StreamOut of regions 10 / 11): what update-orm adds to
    a unit's uses clauses without an index (uMicBinaryStream has its own insertion with regions 18 / 19) }
  ORM_REGION_UNITS: TArray<string> = [ORM_STREAM_UNIT];
  { TableTools ToLiteral: longest literal kept on one line. }
  MAX_LITERAL_CHUNK = 254;
  { TableTools column widths: PadRight of a field name / of a type name }
  PAD_NAME = 25;
  PAD_TYPE = 10;
  { the ids GenerateRegion knows }
  REGION_IDS: array [0 .. 29] of string = ('1', '1A', '2', '3', '4', '5', '6', '7', '8', '8A', '9', '9A', '10', '11', '12', '13', '14', '15',
    'CL-KEY', 'CL-LOAD', 'CL-SAVE', 'CL-DEL', 'CL-NEXTID', ORM_NEW_KEY_REGION, '8K', '9K', '16', '17', '18', '19');
  { 1.66 ORMT2-A: the ORM3 unit of TMicBinaryWriter / TMicBinaryReader, which regions 18 / 19 name }
  BIN_STREAM_UNIT = 'uMicBinaryStream';
  { 2.7 ORMBIN27: the units of the names a data service uses in the binary form }
  STREAM_TYPES_UNIT = 'uMicStreamTypes';
  FORM_UNITS: array [0 .. 11] of array [0 .. 1] of string = (('NewName', ORM_FIELD_HELPER_UNIT), ('Get1Byte', ORM_FIELD_HELPER_UNIT),
    ('Set1Byte', ORM_FIELD_HELPER_UNIT), ('GetBytes', ORM_FIELD_HELPER_UNIT), ('SetBytes', ORM_FIELD_HELPER_UNIT),
    ('LoadImageField', ORM_FIELD_HELPER_UNIT), ('SaveImageField', ORM_FIELD_HELPER_UNIT),
    ('TMicStreamResult', STREAM_TYPES_UNIT), ('msfBinary', STREAM_TYPES_UNIT),
    ('TMemoryStream', 'System.Classes'), ('TFiler', 'System.Classes'),
    ('NullBcd', 'Data.FmtBcd'));
  { 2.11: the routines of uMicColumnValues }
  COLUMN_VALUE_ROUTINES: array [0 .. 6] of string = ('FitBcd', 'FitSingle', 'FitDec16', 'FitDec34', 'CheckAnsi', 'DecFloatToBcd', 'ClearClientError');
  { 2.12: the routines of uMicNextNumber }
  IDENTITY_ROUTINE = 'NextIdentity';
  SEQUENCE_ROUTINE = 'NextSequence';
  INTEGER_ROUTINE = 'NumberAsInteger';
  { unit that declares the registry enumerations (TableTools named it in its _SERVER template) }
  ENUM_UNIT = 'MSCTYPES';
  { opening of the VALUES list of section 9A (TableTools tested Length > 9; after the first
    ':FIELD' the length is at least 10, so '> Length(VALUES_OPEN)' decides the same) }
  VALUES_OPEN = 'VALUES (';
  { 2.11: without it Firebird refuses an INSERT that names a GENERATED ALWAYS column }
  OVERRIDING = 'OVERRIDING SYSTEM VALUE';
  { IDENTITY_TYPE of such a column }
  IDENTITY_ALWAYS = 0;
  { 2.5 ORMENUMTYPED25: the generated unit of the record helpers of explicit-ordinal enumerations without one }
  ORM_ENUM_HELPER_UNIT = 'uMicEnumHelpers';
  { 2.5 ORMENUMTYPED25: the file OrmEnumSourceFile looks for }
  ENUM_SOURCE_FILE = ENUM_UNIT + '.PAS';
  { 2.5 ORMENUMTYPED25: the ORM3 stream error a byte that is no member raises (uMicBinaryStream) }
  ENUM_CHECK_RAISE = 'raise EMicStreamError.CreateFmt(''%%s: enum byte %%d is not a member of %%s'', [''%s.%s'', %s, ''%s'']);';
  { the lowest / highest ordinal one byte can hold (a negative ordinal is its two's complement byte) }
  ENUM_ORD_MIN = -128;
  ENUM_ORD_MAX = 255;
  BYTE_VALUES = 256;
  { 2.6 ORMBIND26: suffix of the property that gives the stored value of a converted column }
  STORED_SUFFIX = '_Stored';

type
  { 2.5 ORMENUMTYPED25: one member of an enumeration declared in the enumeration source }
  TOrmEnumMember = record
    Name: string;
    Ordinal: Integer;
  end;

  { 2.5 ORMENUMTYPED25: an enumeration of the enumeration source. Explicit = its ordinals are not exactly 0..n (then it has
    no RTTI: E2134 in a published property, ReadEnumByte raises); Fits = every ordinal has its own byte (-128..255) }
  TOrmEnumDecl = record
    Name: string;
    Members: TArray<TOrmEnumMember>;
    Explicit: Boolean;
    Fits: Boolean;
  end;

{ text without comments, so a commented-out declaration is no declaration (string literals are kept: Ord('A')) }
function WithoutPascalComments(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*', ' ', [roSingleLine]);
end;

{ the ordinal an explicit value spells: 65, -1, $41, Ord('A'), #65; False for anything else }
function EnumValueOf(const pText: string; out pValue: Integer): Boolean;
var
  S: string;
  M: TMatch;
begin
  { a group that did not take part is missing from TMatch.Groups (Index out of bounds), so one pattern per form }
  pValue:= 0;
  S:= pText.Trim;
  if TRegEx.IsMatch(S, '\A-?\d+\z') then
    Exit(TryStrToInt(S, pValue));
  if TRegEx.IsMatch(S, '\A\$[0-9A-Fa-f]+\z') then
    Exit(TryStrToInt(S, pValue));
  if TRegEx.IsMatch(S, '\A#\d+\z') then
    Exit(TryStrToInt(S.Substring(1), pValue));
  M:= TRegEx.Match(S, '\AOrd\s*\(\s*''(.)''\s*\)\z', [roIgnoreCase]);
  Result:= M.Success;
  if Result then
    pValue:= Ord(M.Groups[1].Value[1]);
end;

{ the members of one '(a = 1, b, c = 65)' list; False when a member is not 'Ident' or 'Ident = <value EnumValueOf reads>' }
function ParseEnumMembers(const pList: string; out pMembers: TArray<TOrmEnumMember>; out pExplicitValue: Boolean): Boolean;
var
  Item: string;
  M: TMatch;
  Member: TOrmEnumMember;
  Next: Integer;
  ItemPattern: TRegEx;
begin
  ItemPattern:= TRegEx.Create('\A([A-Za-z_]\w*)\s*(?:=\s*(.+))?\z', [roSingleLine]);
  pMembers:= nil;
  pExplicitValue:= False;
  Next:= 0;
  for Item in pList.Split([',']) do
  begin
    M:= ItemPattern.Match(Item.Trim);
    if not M.Success then
      Exit(False);
    Member.Name:= M.Groups[1].Value;
    Member.Ordinal:= Next;
    if (M.Groups.Count > 2) and (M.Groups[2].Value <> '') then
    begin
      if not EnumValueOf(M.Groups[2].Value, Member.Ordinal) then
        Exit(False);
      pExplicitValue:= True;
    end;
    pMembers:= pMembers + [Member];
    Next:= Member.Ordinal + 1;
  end;
  Result:= Length(pMembers) > 0;
end;

{ Explicit / Fits of a parsed enumeration: RTTI exists exactly when the ordinals are 0..n, each once (dcc64 37.0: (A = 1, B)
  and (A = 0, C = 2) are E2134, (A = 0, B, C) is not) }
procedure ClassifyEnum(var pDecl: TOrmEnumDecl; pExplicitValue: Boolean);
var
  Seen: array [0 .. BYTE_VALUES - 1] of Boolean;
  Member: TOrmEnumMember;
  MinOrd: Integer;
  MaxOrd: Integer;
begin
  FillChar(Seen, SizeOf(Seen), 0);
  pDecl.Fits:= True;
  MinOrd:= MaxInt;
  MaxOrd:= -MaxInt;
  for Member in pDecl.Members do
  begin
    MinOrd:= Min(MinOrd, Member.Ordinal);
    MaxOrd:= Max(MaxOrd, Member.Ordinal);
    if (Member.Ordinal < ENUM_ORD_MIN) or (Member.Ordinal > ENUM_ORD_MAX) or Seen[Byte(Member.Ordinal and $FF)] then
      pDecl.Fits:= False
    else
      Seen[Byte(Member.Ordinal and $FF)]:= True;
  end;
  pDecl.Explicit:= pExplicitValue and not ((MinOrd = 0) and (MaxOrd = High(pDecl.Members)) and pDecl.Fits);
end;

{ every enumeration type declaration of pText ('TName = (...);' after ';' or 'type'; not a typed constant '...: T = (...)' or
  'array of T = (...)'), and the names that have a 'record helper for' }
procedure ParseEnumSource(const pText: string; pDecls: TList<TOrmEnumDecl>; pHelpers: TDictionary<string, Boolean>);
var
  Code: string;
  M: TMatch;
  Decl: TOrmEnumDecl;
  ExplicitValue: Boolean;
begin
  Code:= WithoutPascalComments(pText);
  for M in TRegEx.Matches(Code, '(?:(?<=;)|(?<=\btype))\s*([A-Za-z_]\w*)\s*=\s*\(([^()]*(?:\([^()]*\)[^()]*)*)\)\s*(?=;)', [roIgnoreCase]) do
  begin
    Decl:= Default(TOrmEnumDecl);
    Decl.Name:= M.Groups[1].Value;
    if not ParseEnumMembers(M.Groups[2].Value, Decl.Members, ExplicitValue) then
      Continue;
    ClassifyEnum(Decl, ExplicitValue);
    pDecls.Add(Decl);
  end;
  for M in TRegEx.Matches(Code, '\brecord\s+helper\s+for\s+([A-Za-z_]\w*)', [roIgnoreCase]) do
    pHelpers.AddOrSetValue(M.Groups[1].Value, True);
end;

{ the byte of an ordinal (-1 = 255) }
function OrdinalByte(pOrdinal: Integer): Integer;
begin
  Result:= pOrdinal and $FF;
end;

{ the member bytes of an enumeration, ascending, comma separated }
function MemberBytesOf(const pDecl: TOrmEnumDecl): string;
var
  Bytes: TList<Integer>;
  Member: TOrmEnumMember;
  Parts: TArray<string>;
  B: Integer;
begin
  Bytes:= TList<Integer>.Create;
  try
    for Member in pDecl.Members do
      Bytes.Add(OrdinalByte(Member.Ordinal));
    Bytes.Sort;
    Parts:= nil;
    for B in Bytes do
      Parts:= Parts + [IntToStr(B)];
    Result:= string.Join(', ', Parts);
  finally
    Bytes.Free;
  end;
end;

{ the enumerations of an enumeration source file and the names with a record helper there; pDecls / pHelpers stay empty
  when the file does not exist }
procedure LoadEnumSourceFile(const pFile: string; pDecls: TList<TOrmEnumDecl>; pHelpers: TDictionary<string, Boolean>);
begin
  if (pFile <> '') and TFile.Exists(pFile) then
    ParseEnumSource(TSourceFile.ReadAllText(pFile, TSourcePage.Machine), pDecls, pHelpers);
end;

{ 2.18: the types of an enumeration source file that are numbers ('T = [type] SmallInt;', a subrange with 0 inside) and the value
  a column of each starts with: the constant T_None when the file declares it (0 can be a real value: TInspLevel_S3), else 0.
  Low(T) is the least number there (-32768), no start value. Nothing is added when the file does not exist }
procedure ReadNumberTypes(const pFile: string; pStarts: TDictionary<string, string>);
const
  DECLARED = '(?:(?<=;)|(?<=\btype))\s*([A-Za-z_]\w*)\s*=\s*';
  NUMBERS  = '(?:type\s+)?(?:System\s*\.\s*)?(?:ShortInt|SmallInt|Integer|LongInt|Int64|NativeInt|Byte|Word|Cardinal|LongWord|UInt64|NativeUInt|U?Int(?:8|16|32))\s*(?=;)';
  SUBRANGE = '(-?\d+)\s*\.\.\s*(-?\d+)\s*(?=;)';
  GROUP_LOW  = 2;
  GROUP_HIGH = 3;
var
  Code: string;

  procedure Add(const pType: string);
  begin
    var NoneName: string:= pType + '_None';
    pStarts.AddOrSetValue(pType, if TRegEx.IsMatch(Code, '(?<![\w.])' + NoneName + '\s*(?::\s*[\w.]+\s*)?=', [roIgnoreCase]) then NoneName else '0');
  end;

begin
  if (pFile = '') or not TFile.Exists(pFile) then
    Exit;
  Code:= WithoutPascalComments(TSourceFile.ReadAllText(pFile, TSourcePage.Machine));
  for var M: TMatch in TRegEx.Matches(Code, DECLARED + NUMBERS, [roIgnoreCase]) do
    Add(M.Groups[1].Value);
  for var M: TMatch in TRegEx.Matches(Code, DECLARED + SUBRANGE, [roIgnoreCase]) do
    if (StrToInt64(M.Groups[GROUP_LOW].Value) <= 0) and (StrToInt64(M.Groups[GROUP_HIGH].Value) >= 0) then
      Add(M.Groups[1].Value);
end;

function OrmEnumSourceFile(const pDirs: array of string): string;
var
  Dir: string;
begin
  for Dir in pDirs do
  begin
    if Dir = '' then
      Continue;
    Result:= TPath.Combine(Dir, ENUM_SOURCE_FILE);
    if TFile.Exists(Result) then
      Exit;
    Result:= TPath.Combine(TPath.GetDirectoryName(ExcludeTrailingPathDelimiter(TPath.GetFullPath(Dir))), ENUM_SOURCE_FILE);
    if TFile.Exists(Result) then
      Exit;
  end;
  Result:= '';
end;

{ the four helper bodies of one enumeration }
procedure AddEnumHelperBodies(const pDecl: TOrmEnumDecl; pOut: TStrings);
var
  Helper: string;
  Member: TOrmEnumMember;
begin
  Helper:= pDecl.Name + 'Helper';
  pOut.Add('');
  pOut.Add(Format('function %s.ToInteger: Integer;', [Helper]));
  pOut.Add('begin');
  pOut.Add('  Result:= Ord(Self);');
  pOut.Add('end;');
  pOut.Add('');
  pOut.Add(Format('function %s.ToByte: Byte;', [Helper]));
  pOut.Add('begin');
  pOut.Add('  Result:= Byte(Ord(Self) and $FF);');
  pOut.Add('end;');
  pOut.Add('');
  pOut.Add(Format('class function %s.FromInteger(const pValue: Integer): %s;', [Helper, pDecl.Name]));
  pOut.Add('begin');
  pOut.Add('  case pValue of');
  for Member in pDecl.Members do
    pOut.Add(Format('    %d: Result:= %s;', [Member.Ordinal, Member.Name]));
  pOut.Add('  else');
  pOut.Add(Format('    raise EConvertError.CreateFmt(''%s: %%d is not a member'', [pValue]);', [pDecl.Name]));
  pOut.Add('  end;');
  pOut.Add('end;');
  pOut.Add('');
  pOut.Add(Format('class function %s.FromByte(const pValue: Byte): %s;', [Helper, pDecl.Name]));
  pOut.Add('begin');
  pOut.Add('  case pValue of');
  for Member in pDecl.Members do
    pOut.Add(Format('    %d: Result:= %s;', [OrdinalByte(Member.Ordinal), Member.Name]));
  pOut.Add('  else');
  pOut.Add(Format('    raise EConvertError.CreateFmt(''%s: byte %%d is not a member'', [pValue]);', [pDecl.Name]));
  pOut.Add('  end;');
  pOut.Add('end;');
end;

function GenerateEnumHelperUnit(const pEnumSource: string; const pUsedTypes: TArray<string>; pOut: TStrings): Boolean;
var
  Decls: TList<TOrmEnumDecl>;
  Chosen: TList<TOrmEnumDecl>;
  Helpers: TDictionary<string, Boolean>;
  Decl: TOrmEnumDecl;
  NoneMember: string;
begin
  pOut.Clear;
  Decls:= TList<TOrmEnumDecl>.Create;
  Chosen:= TList<TOrmEnumDecl>.Create;
  Helpers:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    LoadEnumSourceFile(pEnumSource, Decls, Helpers);
    for Decl in Decls do
      if Decl.Explicit and Decl.Fits and MatchText(Decl.Name, pUsedTypes) and not Helpers.ContainsKey(Decl.Name) then
        Chosen.Add(Decl);
    Result:= Chosen.Count > 0;
    if not Result then
      Exit;
    pOut.Add(Format('unit %s;', [ORM_ENUM_HELPER_UNIT]));
    pOut.Add('');
    pOut.Add(Format('{ Generated by drag-lint (repo gen-orm / update-orm) from %s: one record helper per enumeration with explicit',
      [TPath.GetFileName(pEnumSource)]));
    pOut.Add('  ordinals (no RTTI) that an enumeration column names and that has no helper there. Do not edit: the next run writes');
    pOut.Add('  the file again; a helper written in the enumeration source replaces the one here. }');
    pOut.Add('');
    pOut.Add('interface');
    pOut.Add('');
    pOut.Add('uses');
    pOut.Add(Format('  %s;', [TPath.GetFileNameWithoutExtension(pEnumSource)]));
    pOut.Add('');
    pOut.Add('type');
    for Decl in Chosen do
    begin
      NoneMember:= Decl.Members[0].Name;
      pOut.Add(Format('  /// <summary>ToInteger / ToByte / FromInteger / FromByte of %s (explicit ordinals, no RTTI).</summary>', [Decl.Name]));
      pOut.Add(Format('  %sHelper = record helper for %s', [Decl.Name, Decl.Name]));
      pOut.Add(Format('    /// <summary>The declared ordinal (%s = %d).</summary>', [NoneMember, Decl.Members[0].Ordinal]));
      pOut.Add('    /// <returns>The ordinal, negative for a negative member.</returns>');
      pOut.Add('    function ToInteger: Integer;');
      pOut.Add(Format('    /// <summary>The stored byte: the ordinal, a negative one as its two''s complement (%s = %d).</summary>',
        [NoneMember, OrdinalByte(Decl.Members[0].Ordinal)]));
      pOut.Add('    /// <returns>The byte.</returns>');
      pOut.Add('    function ToByte: Byte;');
      pOut.Add('    /// <summary>The member with the declared ordinal pValue.</summary>');
      pOut.Add('    /// <param name="pValue">The ordinal (ToInteger).</param>');
      pOut.Add('    /// <returns>The member.</returns>');
      pOut.Add('    /// <exception cref="EConvertError">pValue is no member.</exception>');
      pOut.Add(Format('    class function FromInteger(const pValue: Integer): %s; static;', [Decl.Name]));
      pOut.Add('    /// <summary>The member stored as the byte pValue.</summary>');
      pOut.Add('    /// <param name="pValue">The byte (ToByte).</param>');
      pOut.Add('    /// <returns>The member.</returns>');
      pOut.Add('    /// <exception cref="EConvertError">pValue is no member.</exception>');
      pOut.Add(Format('    class function FromByte(const pValue: Byte): %s; static;', [Decl.Name]));
      pOut.Add('  end;');
      pOut.Add('');
    end;
    pOut.Add('implementation');
    pOut.Add('');
    pOut.Add('uses');
    pOut.Add('  System.SysUtils;');
    for Decl in Chosen do
      AddEnumHelperBodies(Decl, pOut);
    pOut.Add('');
    pOut.Add('end.');
  finally
    Helpers.Free;
    Chosen.Free;
    Decls.Free;
  end;
end;

{ 2.5 ORMBINDSETTING25: the routine a unit's save region binds column pColumn with (<query>.Params[n], <obj>.X as the
  arguments), '' when none; Set1Byte / SetBytes are the generator's own byte bindings. 2.6 ORMBIND26: per column, so the
  save routine of a domain is never taken for the timestamp routine of another column }
function SaveRegionBindRoutine(const pText, pColumn: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?mi)^\s*(?!Set1Byte\(|SetBytes\()([A-Za-z_]\w*)\(\w+\.Params\[\d+\],\s*\w+\.&?' +
    TRegEx.Escape(pColumn) + '(?:_Stored)?\);');
  Result:= if M.Success then M.Groups[1].Value else '';
end;

{ 2.6 ORMBIND26: the function region 3 gives column pColumn its first value with, '' for a literal or a constant the
  generator writes itself (X_DEFAULT too), and for fX:= X, the copy of region 4 inside the with block of an older unit }
function ResetRegionRoutine(const pText, pColumn: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?mi)^\s*&?f' + TRegEx.Escape(pColumn) +
    '\s*:=\s*(?!(?:nil|True|False|Value|NullSQLTimeStamp|NullSQLTimeStampOffset|NullBcd|' + TRegEx.Escape(pColumn) + '(?:_DEFAULT)?)\s*;)([A-Za-z_]\w*)\s*;');
  Result:= if M.Success then M.Groups[1].Value else '';
end;

{ SetNAME hides the virtual TComponent.SetName, GetOWNER the virtual TComponent.GetOwner (W1010): the class declaration says so.
  TableTools renamed both accessors to GetZNAME / SetZNAME instead. pAccessor = 'SetNAME'. }
function AccessorDirective(const pAccessor: string): string;
const
  { the virtual methods of TPersistent and TComponent with the name of an accessor }
  HIDDEN: array [0 .. 9] of string = ('GetChildOwner', 'GetChildParent', 'GetChildren', 'GetDeltaStreams', 'GetNamePath',
    'GetOwner', 'GetParentComponent', 'SetChildOrder', 'SetName', 'SetParentComponent');
begin
  Result:= if MatchText(pAccessor, HIDDEN) then ' reintroduce;' else '';
end;

{ TableTools ToolsAPIHelper.ToLiteral: a Pascal string literal, split into '+'-joined
  chunks of at most 254 characters on separate lines. }
function ToLiteral(const ASB: TStringBuilder): string;
var
  I: Integer;
  L: Integer;
begin
  if ASB.Length <= MAX_LITERAL_CHUNK then
    Exit('''' + ASB.ToString + '''');
  Result:= '''''';
  I:= 0;
  while I < ASB.Length do
  begin
    L:= if I + MAX_LITERAL_CHUNK > ASB.Length then ASB.Length - I else MAX_LITERAL_CHUNK;
    Result:= Result + sLineBreak + '+''' + ASB.ToString(I, L) + '''';
    Inc(I, L);
  end;
end;

{ TableTools ToolsAPIHelper.ZeroTime: True when every character is a quote, '0', ':' or blank. }
function ZeroTime(const Astr: string): Boolean;  // dl:ok param-name-prefix@33fe -- REVIEWED SLZ-S11 2026-11-22: generator-unit naming predates the pName rule (85 in OrmGen, 9 in DataServiceGen); rename -kind param computes no edits at these class-method declarations, a hand rename is a dedicated lane
var
  C: Char;
begin
  Result:= True;
  for C in Astr do
    Result:= Result and string('''0: ').Contains(C);
end;

function OrmSplitLines(const pText: string): TArray<string>;
var
  SL: TStringList;
begin
  SL:= TStringList.Create;
  try
    SL.Text:= pText;
    Result:= SL.ToStringArray;
  finally
    SL.Free;
  end;
end;

function OrmJoinLines(const pLines: TStrings): string;
var
  SB: TStringBuilder;
  S: string;
begin
  SB:= TStringBuilder.Create;
  try
    for S in pLines do
      SB.Append(S).Append(#13#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ DOC_SUMMARY / DOC_REMARKS the author never filled: blank, or the column default of the registry
  ('Summary here' / 'Remarks here'; the doc-placeholder rule tests the same words). }
function IsDocPlaceholder(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '^\s*((summary|remarks)\s+here\b|$)', [roIgnoreCase]);
end;

{ 2.10: the units are 7-bit ASCII; each character above 127 of pText as pForm writes its code }
function AsciiText(const pText, pForm: string): string;
begin
  if not HasWideCharacter(pText) then
    Exit(pText);
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var C: Char in pText do
      if HasWideCharacter(C) then
        Text.AppendFormat(pForm, [Ord(C)])
      else
        Text.Append(C);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function XmlText(const pText: string): string;
begin
  Result:= AsciiText(pText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;'), '&#x%.4x;');
  Result:= TRegEx.Replace(Result, '[\r\n]+', ' ').Trim;
end;

{ The summary of a column whose DOC_SUMMARY is a placeholder: its DOCUMENTATION text, or what the
  row says about it, e.g.  Column CAUSLIST.NAME ("Cause"), part of the primary key. }
function ColumnSummary(const pTable, pField, pLabel, pDocumentation: string; pIsKey: Boolean): string;
begin
  if pDocumentation.Trim <> '' then
    Exit(XmlText(pDocumentation));
  Result:= 'Column ' + pTable + '.' + pField;
  if (pLabel.Trim <> '') and not SameText(pLabel.Trim, pField) then
    Result:= Result + ' ("' + XmlText(pLabel) + '")';
  Result:= Result + (if pIsKey then ', part of the primary key.' else '.');
end;

procedure AddUnit(pUnits: TStrings; const pUnit: string);
begin
  if pUnits.IndexOf(pUnit) < 0 then
    pUnits.Add(pUnit);
end;

{ the units that declare the column types the generated i / u unit names }
procedure AddTypeUnits(pUnits: TStrings; pFields: TObjectList<TOrmField>);
const
  TYPE_UNITS: array [0 .. 6] of array [0 .. 1] of string = (
    ('TStringList', 'System.Classes'),
    ('TBytes', 'System.SysUtils'),
    ('TPicture', 'Vcl.Graphics'),
    ('TSQLTimeStamp', 'Data.SqlTimSt'),
    ('TSQLTimeStampOffset', 'Data.SqlTimSt'),
    ('TBcd', 'Data.FmtBcd'),
    (STPicture, 'MStreams'));
var
  T: Integer;
  F: TOrmField;
begin
  for T:= Low(TYPE_UNITS) to High(TYPE_UNITS) do
    for F in pFields do
      if SameText(F.VAR_TYPE, TYPE_UNITS[T][0]) then
        AddUnit(pUnits, TYPE_UNITS[T][1]);
  for F in pFields do
    if F.ISENUM then
      AddUnit(pUnits, ENUM_UNIT);
end;

function HasVarType(pFields: TObjectList<TOrmField>; const pType: string): Boolean;
var
  F: TOrmField;
begin
  Result:= False;
  for F in pFields do
    if SameText(F.VAR_TYPE, pType) then
      Exit(True);
end;

function HasEnum(pFields: TObjectList<TOrmField>): Boolean;
var
  F: TOrmField;
begin
  Result:= False;
  for F in pFields do
    if F.ISENUM then
      Exit(True);
end;

{ 1.67 L2C T-12: a column whose Delphi type is a record (TBcd, TSQLTimeStamp[Offset]) -- published, it has no RTTI
  stream form (rtti-unavailable), so regions 16 / 17 stream it by hand. 2.6 ORMBIND26: so is a converted column, by the
  bytes of its field (the stored value) }
function IsRecordColumn(pField: TOrmField): Boolean;
begin
  Result:= not pField.ISENUM and (pField.Bind.Converted or MatchText(pField.VAR_TYPE, ['TBcd', 'TSQLTimeStamp', 'TSQLTimeStampOffset']));
end;

{ 2.7: a column whose value TWriter.WriteComponent leaves out without a word: a record, a dynamic array (TBytes) and a stream
  object, which is no TPersistent. Regions 16 / 17 write its content as binary data }
function IsDataColumn(pField: TOrmField): Boolean;
begin
  Result:= IsRecordColumn(pField) or not pField.ISENUM and MatchText(pField.VAR_TYPE, ['TBytes', STPicture]);
end;

{ v170 ORMGENLINT: pLine with a generator review marker for pRule appended. The hash is the lint checker's own
  (TReviewMarkers.HashLine of the line without the comment), so the marker verifies on the line as emitted and goes
  stale when the line is edited by hand; regenerate to re-check. Used only where the unit's shape cannot avoid the
  finding: component-palette-icon (the icon is the registering package's asset, never a generated unit's). v240
  ORMGEN24: the stamp is ORM_REVIEW_DATE (a constant, so the output is the same on every run) }
function GenReviewed(const pLine, pRule, pWhy: string): string;
begin
  Result:= pLine.TrimRight + '  // dl:ok ' + pRule + '@' + TReviewMarkers.HashLine(pLine) +
    ' -- REVIEWED ' + ORM_REVIEW_DATE + ' by the drag-lint ORM generator (a machine rule, v170 ORMGENLINT; regenerate ' +
    'to re-check): ' + pWhy;
end;

{ 1.67 L2C T-12: True when regions 16 / 17 have something to stream (an enumeration, a record, bytes or a stream object) }
function HasHandStreamed(pFields: TObjectList<TOrmField>): Boolean;
var
  F: TOrmField;
begin
  Result:= False;
  for F in pFields do
    if F.ISENUM or IsDataColumn(F) then
      Exit(True);
end;

{ 1.67 L2C T-12 (empty-declaration-section): a visibility section of the Tmc<T> class that holds nothing but empty
  DB-RAD region pairs (a table without a stored column: regions 1 / 1A / 2) is the place update-orm fills when the table
  gains one -- deleting the section loses that place. Such a section gets a comment line behind its keyword saying so
  (the rule's own exemption, like the IDE's Private declarations comment); a section with any declaration gets none. The
  keyword line itself stays as it is: upgrade-orm-headers matches it. }
procedure CommentRegionOnlySections(pUnit: TStrings);
const
  PAT_VISIBILITY = '(?i)^\s*(strict\s+)?(private|protected|public|published)\s*$';
  PAT_REGION_LINE = '(?i)^\s*\{\$(END)?REGION\b[^}]*\}\s*$';
  REGION_ONLY_NOTE = '    { DB-RAD regions only: update-orm fills them when the table has stored columns }';
var
  I, J, ImplAt: Integer;
  OnlyRegions: Boolean;
begin
  ImplAt:= pUnit.Count;
  for I:= 0 to pUnit.Count - 1 do
    if TRegEx.IsMatch(pUnit[I], '(?i)^\s*implementation\b') then
    begin
      ImplAt:= I;
      Break;
    end;
  { bottom up: an inserted line does not move a section still to be looked at }
  for I:= ImplAt - 1 downto 0 do
  begin
    if not TRegEx.IsMatch(pUnit[I], PAT_VISIBILITY) then
      Continue;
    OnlyRegions:= True;
    J:= I + 1;
    while (J < ImplAt) and not TRegEx.IsMatch(pUnit[J], PAT_VISIBILITY) and not TRegEx.IsMatch(pUnit[J], '(?i)^\s*end\s*;') do
    begin
      if (pUnit[J].Trim <> '') and not TRegEx.IsMatch(pUnit[J], PAT_REGION_LINE) then
      begin
        OnlyRegions:= False;
        Break;
      end;
      Inc(J);
    end;
    if OnlyRegions then
      pUnit.Insert(I + 1, REGION_ONLY_NOTE);
  end;
end;

function OrmBinKind(const pVarType: string; pIsEnum: Boolean): TOrmBinKind;
const
  { the VAR_TYPEs the Writer of region 10 streams, and their Binary form }
  BIN_TYPE_NAMES: array [0 .. 16] of string = ('Integer', 'Int64', 'SmallInt', 'Byte', 'Boolean', 'Double', 'TDate', 'TTime',
    'TDateTime', 'string', 'TStringList', 'TSQLTimeStamp', 'TSQLTimeStampOffset', 'TBcd', 'TBytes', STPicture, 'TPicture');
  BIN_TYPE_KINDS: array [0 .. 16] of TOrmBinKind = (obkInt32, obkInt64, obkSmallInt, obkByte, obkBoolean, obkDouble,
    obkDateTime, obkDateTime, obkDateTime, obkUStr, obkStrings, obkTimeStamp, obkTimeStampOffset, obkBcd, obkBytes,
    obkStream, obkPicture);
var
  I: Integer;
begin
  if pIsEnum then
    Exit(obkEnumByte);
  I:= IndexText(pVarType, BIN_TYPE_NAMES);
  Result:= if I < 0 then obkUnknown else BIN_TYPE_KINDS[I];
end;

{ 1.66 ORMT2-A: the line region 10 writes for a type it does not know -- it does not compile, on purpose }
function UnknownTypeLine(const pField: TOrmBinField): string;
begin
  Result:= Format('  UNKNOWN TYPE ''%s'', f%s : TYPE:<%s>);', [pField.Name, pField.Name, pField.VarType.ToLower]);
end;

{ 1.66 ORMT2-A: the BinWrite line of one column (region 19) }
function BinWriteLine(const pField: TOrmBinField): string;
const
  CALLS: array [TOrmBinKind] of string = ('Write(f%s)', 'Write(f%s)', 'Write(f%s)', 'Write(f%s)', 'Write(f%s)',
    'Write(f%s)', 'Write(Double(f%s))', 'WriteUStr(f%s)', 'WriteStrings(f%s)', 'WriteTimeStamp(f%s)',
    'WriteTimeStampOffset(f%s)', 'WriteBcd(f%s)', 'WriteBytes(f%s)', 'WriteStreamData(f%s)', 'WritePicture(f%s)',
    'Write(f%s.ToByte)', '');
begin
  if pField.Kind = obkUnknown then
    Exit(UnknownTypeLine(pField));
  Result:= '  AWriter.' + Format(CALLS[pField.Kind], [pField.Name]) + ';';
end;

const
  { 1.66 ORMT2-A: what BinRead assigns to a column ('' = filled in place, see BIN_FILLS); %0:s = the column name,
    %1:s = the enumeration type (1.67 ORMT3-ENUMREAD: the range-checked ORM3 reader, never TEnum.FromByte) }
  BIN_READS: array [TOrmBinKind] of string = ('ReadInt32', 'ReadInt64', 'ReadInt16', 'ReadByte', 'ReadBoolean', 'ReadDouble',
    'ReadDouble', 'ReadUStr(''%0:s'')', '', 'ReadTimeStamp', 'ReadTimeStampOffset', 'ReadBcd', 'ReadBytes(''%0:s'')', '', '',
    'ReadEnumByte<%1:s>(''%0:s'')', '');
  { the reader call that fills an owned object in place (the list, stream or picture the constructor created) }
  BIN_FILLS: array [TOrmBinKind] of string = ('', '', '', '', '', '', '', '', 'ReadStrings', '', '', '', '', 'ReadStreamData',
    'ReadPicture', '', '');

{ 1.66 ORMT2-A: True when BinRead assigns the column (fX:= ...), False when a call fills it or its type is unknown }
function BinReadAssigns(const pField: TOrmBinField): Boolean;
begin
  Result:= (pField.Kind <> obkUnknown) and (BIN_FILLS[pField.Kind] = '');
end;

{ 1.71 UPDATEORM: True when the enumeration type of a column is a SET by its name (T...Set). The repository does not say which
  types are sets; what the generator writes for such a name (T.FromByte) is right for an enumeration too. }
function IsSetTypeName(const pTypeName: string): Boolean;
begin
  Result:= pTypeName.EndsWith('Set', True);
end;

{ 1.66 ORMT2-A: the BinRead line of one column (region 19); pPad = the width the assigned names are padded to }
function BinReadLine(const pField: TOrmBinField; pPad: Integer): string;
var
  Value: string;
begin
  if pField.Kind = obkUnknown then
    Exit(UnknownTypeLine(pField));
  if not BinReadAssigns(pField) then
    Exit(Format('  AReader.%s(f%s, ''%s'');', [BIN_FILLS[pField.Kind], pField.Name, pField.Name]));
  { 1.71 UPDATEORM: ReadEnumByte raises for a set type (no ordinal range), so a set is read by its own FromByte }
  Value:= if (pField.Kind = obkEnumByte) and IsSetTypeName(pField.EnumType) then pField.EnumType + '.FromByte(AReader.ReadByte)'
    else 'AReader.' + Format(BIN_READS[pField.Kind], [pField.Name, pField.EnumType]);
  Result:= Format('  f%s:= %s;', [pField.Name.PadRight(pPad), Value]);
end;

{ 2.6 ORMINST26: 'hours, minutes' of a time zone literal as TSQLTimeStampOffset holds them; '' = no zone, a zone Firebird
  does not take, or -00:mm, whose sign the record cannot hold }
function ZoneArguments(const pZone: string): string;
const
  MAX_ZONE_HOUR = 14;
begin
  if MatchText(pZone, ['UTC', 'GMT']) then
    Exit('0, 0');
  var M: TMatch:= TRegEx.Match(pZone, '^([+-])(\d{1,2}):(\d{2})$');
  if not M.Success then
    Exit('');
  var Hours: Integer:= StrToInt(M.Groups[2].Value);
  var Minutes: Integer:= StrToInt(M.Groups[3].Value);
  var West: Boolean:= M.Groups[1].Value = '-';
  if (Hours > MAX_ZONE_HOUR) or (Minutes >= MinsPerHour) or (West and (Hours = 0) and (Minutes > 0)) then
    Exit('');
  Result:= Format('%d, %d', [if West then -Hours else Hours, Minutes]);
end;

{ 2.6 ORMRESID26: a date literal in one of Firebird's other numeric notations with the date part rewritten to yyyy-mm-dd, as
  the server reads it whatever the client's format: the year first with any separator, d.m.yyyy, m/d/yyyy and m-d-yyyy.
  Anything else comes back unchanged, a two-digit year too: its century depends on the server's current date. }
function IsoDateLiteral(const pLiteral: string): string;
const
  NUMERIC_DATE = '^((?:TIMESTAMP|DATE)?\s*''\s*)(\d{1,4})([-/.])(\d{1,2})\3(\d{1,4})(?!\d)';
  G_PREFIX = 1;
  G_FIRST = 2;
  G_SEPARATOR = 3;
  G_SECOND_PART = 4;
  G_THIRD = 5;
  YEAR_DIGITS = 4;
begin
  var M: TMatch:= TRegEx.Match(pLiteral, NUMERIC_DATE, [roIgnoreCase]);
  if not M.Success then
    Exit(pLiteral);
  var First: string:= M.Groups[G_FIRST].Value;
  var Second: string:= M.Groups[G_SECOND_PART].Value;
  var Third: string:= M.Groups[G_THIRD].Value;
  var Date: string:= if (First.Length = YEAR_DIGITS) and (Third.Length < YEAR_DIGITS - 1) then First + '-' + Second + '-' + Third
    else if (First.Length > 2) or (Third.Length <> YEAR_DIGITS) then ''
    else if M.Groups[G_SEPARATOR].Value = '.' then Third + '-' + Second + '-' + First
    else Third + '-' + First + '-' + Second;
  Result:= if Date = '' then pLiteral else M.Groups[G_PREFIX].Value + Date + pLiteral.Substring(M.Length);
end;

{ 2.5 ORMDEFTS25: the default of a date / time / timestamp column as a Pascal expression that does not depend on the
  Windows date format; '' = pDefault is not an ISO literal ('2026-01-02', '2026-01-02 03:04:05.1230', '08:30:15', with
  or without the keyword TIMESTAMP / DATE / TIME; IsoDateLiteral adds the other numeric dates) that fits the column type. StrToDateTime / StrToSQLTimeStamp of
  '1899-12-30' raises in Create under every date format but yyyy-mm-dd. TDateTime 0 is 1899-12-30, so that date is 0
  and needs no System.SysUtils; the time part of an earlier date is subtracted, as TDateTime counts it. Firebird keeps
  1/10000 s, TDateTime and TSQLTimeStamp 1 ms: the 4th digit is cut.
  2.6 ORMINST26: the default of a TIMESTAMP WITH TIME ZONE column needs a fixed zone (UTC, GMT, +hh:mm, -hh:mm); without one,
  or with a region name, the moment depends on the session or on time zone data: ''. }
function IsoDefaultExpression(const pDefault, pVarType: string): string;
const
  { groups: 1..3 the date, 4..6 the time, 7 the fraction, 8 the zone }
  ISO_LITERAL = '^(?:(?:TIMESTAMP|DATE|TIME)\s*)?''\s*(?:(\d{4})-(\d{1,2})-(\d{1,2}))?\s*(?:(\d{1,2}):(\d{1,2})(?::(\d{1,2})(?:\.(\d{1,4}))?)?)?\s*(UTC|GMT|[+-]\d{1,2}:\d{2})?\s*''\s*(?:/\*.*)?$';
  G_YEAR = 1;
  G_MONTH = 2;
  G_DAY = 3;
  G_HOUR = 4;
  G_MINUTE = 5;
  G_SECOND = 6;
  G_FRACTION = 7;
  G_ZONE = 8;
  MSEC_DIGITS = 3;
var
  M: TMatch;
  DateValue: TDateTime;
  TimeValue: TDateTime;

  function Num(pGroup: Integer): Integer;
  begin
    Result:= if pGroup < M.Groups.Count then StrToIntDef(M.Groups[pGroup].Value, 0) else 0;
  end;

begin
  Result:= '';
  M:= TRegEx.Match(IsoDateLiteral(pDefault.Trim), ISO_LITERAL, [roIgnoreCase, roSingleLine]);
  if not M.Success then
    Exit;
  var HasDate: Boolean:= Num(G_YEAR) > 0;
  var HasTime: Boolean:= (M.Groups.Count > G_HOUR) and (M.Groups[G_HOUR].Value <> '');
  var IsOffset: Boolean:= SameText(pVarType, 'TSQLTimeStampOffset');
  var ZoneText: string:= if M.Groups.Count > G_ZONE then M.Groups[G_ZONE].Value else '';
  var Zone: string:= ZoneArguments(ZoneText);
  if (IsOffset and (Zone = '')) or (not IsOffset and (ZoneText <> '')) then
    Exit;
  var Fits: Boolean:= if SameText(pVarType, 'TTime') then HasTime and not HasDate
    else if SameText(pVarType, 'TDate') then HasDate and not HasTime
    else if IsOffset or SameText(pVarType, 'TSQLTimeStamp') then HasDate
    else SameText(pVarType, 'TDateTime') and (HasDate or HasTime);
  if not Fits then
    Exit;
  var MSec: Integer:= 0;
  if M.Groups.Count > G_FRACTION then
    MSec:= StrToInt(Copy(M.Groups[G_FRACTION].Value.PadRight(MSEC_DIGITS, '0'), 1, MSEC_DIGITS));
  DateValue:= 0;
  if HasDate and not TryEncodeDate(Num(G_YEAR), Num(G_MONTH), Num(G_DAY), DateValue) then
    Exit;
  if not TryEncodeTime(Num(G_HOUR), Num(G_MINUTE), Num(G_SECOND), MSec, TimeValue) then
    Exit;
  var DateText: string:= if DateValue = 0 then '' else Format('EncodeDate(%d, %d, %d)', [Num(G_YEAR), Num(G_MONTH), Num(G_DAY)]);
  var TimeText: string:= if TimeValue = 0 then '' else
    Format('EncodeTime(%d, %d, %d, %d)', [Num(G_HOUR), Num(G_MINUTE), Num(G_SECOND), MSec]);
  Result:= DateText + (if (DateText = '') or (TimeText = '') then '' else if DateValue < 0 then ' - ' else ' + ') + TimeText;
  if Result = '' then
    Result:= '0';
  if SameText(pVarType, 'TSQLTimeStamp') then
    Result:= 'DateTimeToSQLTimeStamp(' + Result + ')'
  else if IsOffset then
    Result:= Format('DateTimeToSQLTimeStampOffset(%s, %s)', [Result, Zone]);
end;

{ True when the line region 3 writes for the default calls System.SysUtils: EncodeDate / EncodeTime, StrToTime /
  StrToDate / StrToDateTime, or an expression such as Now (a word outside quotes). The default of an enumeration
  or a Boolean is a constant, not a call of that unit. }
function DefaultNeedsSysUtils(pField: TOrmField): Boolean;
begin
  var Iso: string:= if pField.ISENUM then '' else IsoDefaultExpression(pField.DEFAULTVAL, pField.VAR_TYPE);
  if Iso <> '' then
    Exit(Iso.Contains('Encode'));
  if MatchText(pField.VAR_TYPE, ['TTime', 'TDate', 'TDateTime']) then
    Exit((pField.DEFAULTVAL.Trim <> '') and not ZeroTime(pField.DEFAULTVAL.Trim)); { A14: a zero time is 0 }
  if pField.ISENUM or MatchText(pField.VAR_TYPE, ['TSQLTimeStamp', 'TSQLTimeStampOffset', 'Boolean']) then
    Exit(False);
  Result:= TRegEx.IsMatch(TRegEx.Replace(pField.DEFAULTVAL, '''[^'']*''', ''), '[A-Za-z_]');
end;

function DefaultsNeedSysUtils(pFields: TObjectList<TOrmField>): Boolean;
var
  F: TOrmField;
begin
  Result:= False;
  for F in pFields do
    if DefaultNeedsSysUtils(F) then
      Exit(True);
end;

{ 'uses' and one unit per line; nothing for an empty list }
procedure AddUsesClause(pOut: TStringList; pUnits: TStrings);
var
  I: Integer;
begin
  if pUnits.Count = 0 then
    Exit;
  pOut.Add('uses');
  for I:= 0 to pUnits.Count - 1 do
    pOut.Add('  ' + pUnits[I] + (if I = pUnits.Count - 1 then ';' else if pUnits[I].Contains(',') then '' else ','));
  pOut.Add('');
end;

(* The region name of a {$REGION ...} / {$ENDREGION ...} line, upper case, quotes and
   braces removed; '' when the line is not that directive. *)
function RegionName(const pLine, pDirective: string): string;
var
  S: string;
begin
  S:= pLine.Trim.ToUpper;
  if not S.StartsWith(pDirective) then
    Exit('');
  Result:= S.Substring(Length(pDirective)).Replace('''', '').Replace('}', '').Trim;
end;

function IsOrmRegionStart(const pLine: string; out pRegionId: string): Boolean;
begin
  { TableTools accepted any region whose name CONTAINS DB-RAD, which emptied hand-written
    regions such as 'MicStream prototype -- hand-written, not DB-RAD' (ORM3 uFOLDERS.PAS) }
  pRegionId:= OrmRegionId(RegionName(pLine, '{$REGION'));
  Result:= pRegionId <> '';
end;

function IsOrmRegionEnd(const pLine: string): Boolean;
begin
  Result:= OrmRegionId(RegionName(pLine, '{$ENDREGION')) <> '';
end;

function IsOrmGeneratedRegionId(const pRegionId: string): Boolean;
var
  S: string;
begin
  for S in REGION_IDS do
    if SameText(S, pRegionId) then
      Exit(True);
  Result:= False;
end;

{ TOrmField }

constructor TOrmField.Create(const pFieldName, pVarType, pFieldAsType, pEnumType, pDefaultVal: string;  // dl:ok too-many-parameters@40ab -- REVIEWED 2026-11-17 v152 TTGEN: one value per DL_FIELDS_INFO column the generators read
  pIsEnum: Boolean; pFieldSize: Integer; const pDocSummary, pDocRemarks: string);
begin
  inherited Create;
  FFieldName:= pFieldName;
  FIdent:= OrmIdentifier(pFieldName);
  FVarType:= pVarType;
  FFieldAsType:= pFieldAsType;
  FEnumType:= pEnumType;
  FDefaultVal:= pDefaultVal;
  FIsEnum:= pIsEnum;
  FFieldSize:= pFieldSize;
  FDocSummary:= TStringList.Create;
  FDocSummary.Text:= pDocSummary;
  FDocRemarks:= TStringList.Create;
  FDocRemarks.Text:= pDocRemarks;
end;

destructor TOrmField.Destroy;
begin
  FDocSummary.Free;
  FDocRemarks.Free;
  inherited;
end;

function TOrmField.GetCurrentFieldName: string;
begin
  Result:= FIdent;
end;

function TOrmField.IsOctetsText: Boolean;  // dl:ok method-order@aa72 -- REVIEWED 2026-12-24 SELFLZ26: beside the routines it works with
begin
  Result:= FOctets and not FIsEnum and SameText(FVarType, 'string') and MatchText(FFieldAsType, ['AsString', 'AsWideString']);
end;

function TOrmField.IsDecFloatBcd: Boolean;
begin
  Result:= FbIsDecFloat(FFbType) and SameText(FVarType, 'TBcd');
end;

procedure TOrmField.SetDomain(const pDomainName: string; const pBinds: TArray<TOrmDomainBind>);
begin
  FDomainName:= pDomainName;
  FBindKnown:= FindDomainBind(pBinds, pDomainName, FBind);
  if FIsEnum then
    FBind:= Default(TOrmDomainBind);
end;

function TOrmField.StoredName: string;
begin
  Result:= GetCurrentFieldName + (if FBind.Converted then STORED_SUFFIX else '');
end;

function TOrmField.PropertyType: string;
begin
  if FIsEnum then
    Exit(FEnumType);
  Result:= if FBind.Converted then BindRefName(FBind.TypeRef) else FVarType;
end;

{ TOrmGenerator }

constructor TOrmGenerator.Create(pRepo: TFDConnection);
begin
  inherited Create;
  FRepo:= pRepo;
  FFieldList:= TObjectList<TOrmField>.Create(True);
  FKeyFields:= TList<string>.Create;
  FKeyTypes:= TList<string>.Create;
  FKeyGens:= TList<string>.Create;
end;

destructor TOrmGenerator.Destroy;
begin
  FNumberTypes.Free;
  FHandHelpers.Free;
  FExplicitEnums.Free;
  FKeyGens.Free;
  FKeyTypes.Free;
  FKeyFields.Free;
  FFieldList.Free;
  inherited;
end;

procedure TOrmGenerator.SetDomainBinds(const pValue: TArray<TOrmDomainBind>);  // dl:ok method-order@108f -- REVIEWED 2026-12-24 SELFLZ26: beside the routines it works with
begin
  FDomainBinds:= pValue;
  FDomainBindsSet:= True;
end;

function TOrmGenerator.BoundRefs: TArray<string>;
begin
  Result:= nil;
  for var Field: TOrmField in FFieldList do
    Result:= Result + Field.Bind.Refs;
end;

function TOrmGenerator.BoundResolver: TOrmUnitResolver;
begin
  var Refs: TArray<string>:= BoundRefs;
  var Inner: TOrmUnitResolver:= FUnitResolver;
  var Services: Boolean:= ofoBinaryServices in FForm;
  if not Assigned(Inner) or ((Refs = nil) and not Services) then
    Exit(Inner);
  Result:= function(const pSymbol: string): string
    begin
      { 2.7 ORMBIN27: an index may still place the helpers in MStreams }
      if Services then
        for var I: Integer:= 0 to High(FORM_UNITS) do
          if SameText(FORM_UNITS[I, 0], pSymbol) then
            Exit(FORM_UNITS[I, 1]);
      for var Ref: string in Refs do
        if SameText(BindRefName(Ref), pSymbol) then
          Exit(BindRefUnit(Ref));
      Result:= Inner(pSymbol);
    end;
end;

function TOrmGenerator.NamesOverTime(pField: TOrmField): TArray<string>;
begin
  Result:= [pField.GetCurrentFieldName];
  var Plain: string:= OrmIdentifier(pField.FFieldName);
  for var Other: TOrmField in FFieldList do
    if SameText(Other.GetCurrentFieldName, Plain) then
      Exit;
  Result:= Result + [Plain];
end;

type
  { SaveRegionBindRoutine or ResetRegionRoutine }
  TRoutineFinder = function(const pText, pColumn: string): string;

{ the first routine pFind finds in pText under one of the names, '' = none }
function RoutineUnder(const pNames: TArray<string>; const pText: string; pFind: TRoutineFinder): string;
begin
  Result:= '';
  for var Name: string in pNames do
    if Result = '' then
      Result:= pFind(pText, Name);
end;

function TOrmGenerator.LostBinding(const pOld, pNew, pTimeStampBind: string): string;
const
  LEFT_ALONE = 'REFUSED, the unit is left unchanged: ';
  { the way out of a refusal; %0:s = the domain, %1:s = the key }
  DOMAIN_WAY = 'pass --domain-bind "%0:s:%1:s" (add --save to keep it), or --domain-bind "%0:s:none" to revert on purpose';

  function DomainOf(pField: TOrmField): string;
  begin
    Result:= if pField.DomainName = '' then '<DOMAIN>' else pField.DomainName;
  end;

  function LostSave(pField: TOrmField): string;
  begin
    Result:= '';
    var Dropped: string:= RoutineUnder(NamesOverTime(pField), pOld, SaveRegionBindRoutine);
    if (Dropped = '') or (SaveRegionBindRoutine(pNew, pField.GetCurrentFieldName) <> '') then
      Exit;
    if not SameText(pField.VAR_TYPE, 'TSQLTimeStamp') then
    begin
      if not pField.BindKnown then
        Result:= Format('%sregion 9 binds column %s with %s and no binding of its domain is known; %s', [LEFT_ALONE,
          pField.GetCurrentFieldName, Dropped, Format(DOMAIN_WAY, [DomainOf(pField), 'save=<Unit>.' + Dropped])]);
      Exit;
    end;
    { DOMAIN:none and --timestamp-bind none both say the revert is meant }
    if SameText(pTimeStampBind, ORM_TS_BIND_NONE) or (pField.BindKnown and (pField.Bind.Refs = nil)) then
      Exit;
    Result:= LEFT_ALONE + 'region 9 binds a timestamp with ' + Dropped + ' and no ' +
      '--timestamp-bind <Unit>.' + Dropped + ' / repository setting timestamp_bind names it, so the rewrite would put .AsSQLTimeStamp back; ' +
      'pass --timestamp-bind <Unit>.' + Dropped + ' (add --save to keep it), or --timestamp-bind ' + ORM_TS_BIND_NONE + ' to revert on purpose';
    if pField.DomainName <> '' then
      Result:= Result + Format('; for its domain only: --domain-bind "%s:save=<Unit>.%s"', [pField.DomainName, Dropped]);
  end;

begin
  { once for all columns: a wide table has hundreds of them, its unit a megabyte }
  var Code: string:= CodeOnly(pOld);
  for var Field: TOrmField in FFieldList do
  begin
    if Field.ISENUM then
      Continue;
    var Names: TArray<string>:= NamesOverTime(Field);
    var Name: string:= Names[0];
    if not Field.BindKnown then
      for var Used: string in Names do
        if not HasColumn(Used + STORED_SUFFIX) and TRegEx.IsMatch(Code, '(?i)\b' + TRegEx.Escape(Used + STORED_SUFFIX) + '\b') then
        begin
          var M: TMatch:= TRegEx.Match(Code, '(?i)\bproperty\s+' + TRegEx.Escape(Used) + '\s*:\s*([\w.]+)');
          Exit(Format('%scolumn %s is %s through a binding of its domain that is not known, so the rewrite would make it %s again; %s',
            [LEFT_ALONE, Used, if M.Success then M.Groups[1].Value else 'converted', Field.VAR_TYPE,
            Format(DOMAIN_WAY, [DomainOf(Field), 'type=...;read=...;write=...;same=...'])]));
        end;
    Result:= LostSave(Field);
    if Result <> '' then
      Exit;
    var Reset: string:= RoutineUnder(Names, pOld, ResetRegionRoutine);
    if (Reset <> '') and not Field.BindKnown and (Field.DomainName <> '') and (ResetRegionRoutine(pNew, Name) = '') then
      Exit(Format('%sregion 3 resets column %s with %s and no binding of its domain is known; %s', [LEFT_ALONE, Name, Reset,
        Format(DOMAIN_WAY, [Field.DomainName, 'reset=<Unit>.' + Reset])]));
  end;
  Result:= '';
end;

function TOrmGenerator.UndeclaredSaveBinding(const pOld, pTimeStampBind: string): string;
begin
  Result:= '';
  for var Field: TOrmField in FFieldList do
  begin
    if Field.ISENUM or Field.BindKnown then
      Continue;
    var IsTimeStamp: Boolean:= SameText(Field.VAR_TYPE, 'TSQLTimeStamp');
    if IsTimeStamp and (pTimeStampBind <> '') then
      Continue;
    var Routine: string:= RoutineUnder(NamesOverTime(Field), pOld, SaveRegionBindRoutine);
    if Routine = '' then
      Continue;
    if IsTimeStamp then
      Exit(Format('the region binds a timestamp with %s: pass --timestamp-bind <Unit>.%s (add --save to keep it)', [Routine, Routine]));
    Exit(Format('the region binds column %s with %s: pass --domain-bind "%s:save=<Unit>.%s" (add --save to keep it)',
      [Field.GetCurrentFieldName, Routine, if Field.DomainName = '' then '<DOMAIN>' else Field.DomainName, Routine]));
  end;
end;

procedure TOrmGenerator.SetEnumSource(const pValue: string);
begin
  FEnumSource:= pValue;
  FreeAndNil(FExplicitEnums);
  FreeAndNil(FHandHelpers);
  FreeAndNil(FNumberTypes);
end;

function TOrmGenerator.NumberStart(const pType: string): string;
begin
  if not Assigned(FNumberTypes) then
  begin
    FNumberTypes:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
    ReadNumberTypes(FEnumSource, FNumberTypes);
  end;
  if not FNumberTypes.TryGetValue(pType, Result) then
    Result:= '';
end;

function TOrmGenerator.ExplicitEnumBytes(const pEnumType: string): string;
var
  Decls: TList<TOrmEnumDecl>;
  Decl: TOrmEnumDecl;
begin
  if FEnumSource = '' then
    Exit('');
  if not Assigned(FExplicitEnums) then
  begin
    FExplicitEnums:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
    FHandHelpers:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
    Decls:= TList<TOrmEnumDecl>.Create;
    try
      LoadEnumSourceFile(FEnumSource, Decls, FHandHelpers);
      for Decl in Decls do
        if Decl.Explicit and Decl.Fits then
          FExplicitEnums.AddOrSetValue(Decl.Name, MemberBytesOf(Decl));
    finally
      Decls.Free;
    end;
  end;
  if not FExplicitEnums.TryGetValue(pEnumType, Result) then
    Result:= '';
end;

function TOrmGenerator.HasExplicitEnum: Boolean;
var
  F: TOrmField;
begin
  for F in FFieldList do
    if F.ISENUM and (ExplicitEnumBytes(F.ENUMTYPE) <> '') then
      Exit(True);
  Result:= False;
end;

function TOrmGenerator.UsesGeneratedEnumHelper: Boolean;
var
  F: TOrmField;
begin
  for F in FFieldList do
    if F.ISENUM and (ExplicitEnumBytes(F.ENUMTYPE) <> '') and not FHandHelpers.ContainsKey(F.ENUMTYPE) then
      Exit(True);
  Result:= False;
end;

function TOrmGenerator.RepositoryEnumTypes: TArray<string>;
var
  Q: TFDQuery;
  Seen: TDictionary<string, Boolean>;
begin
  Result:= nil;
  Seen:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FRepo;
    Q.Open('SELECT DISTINCT ENUMTYPE, ISENUM FROM DL_FIELDS_INFO WHERE FIELD_KIND = 1');
    while not Q.Eof do
    begin
      var Name: string:= Q.Fields[0].AsString.Trim;
      if Q.Fields[1].AsBoolean and (Name <> '') and not Seen.ContainsKey(Name) then
      begin
        Seen.Add(Name, True);
        Result:= Result + [Name];
      end;
      Q.Next;
    end;
  finally
    Q.Free;
    Seen.Free;
  end;
end;

procedure TOrmGenerator.AddCheckedEnumRead(pCode: TStrings; const pIndent, pColumn, pSource, pTarget, pEnumType: string);
var
  Local: string;
begin
  Local:= 'Byte' + FieldIdent(pColumn);
  pCode.Add(Format('%svar %s: Byte:= %s;', [pIndent, Local, pSource]));
  pCode.Add(Format('%sif not (%s in [%s]) then', [pIndent, Local, ExplicitEnumBytes(pEnumType)]));
  pCode.Add(pIndent + '  ' + Format(ENUM_CHECK_RAISE, [FLoadedTable, pColumn, Local, pEnumType]));
  pCode.Add(Format('%s%s:= %s.FromByte(%s);', [pIndent, pTarget, pEnumType, Local]));
end;

function TOrmGenerator.NewGuid: TGUID;
begin
  if Assigned(FGuidProvider) then
    Exit(FGuidProvider());
  CreateGUID(Result);
end;

function TOrmGenerator.FieldCount: Integer;
begin
  Result:= FFieldList.Count;
end;

function TOrmGenerator.HasColumn(const pIdent: string): Boolean;
var
  F: TOrmField;
begin
  Result:= False;
  for F in FFieldList do
    if SameText(F.GetCurrentFieldName, pIdent) then
      Exit(True);
end;

class function TOrmGenerator.GetFieldName(const AName: string): string;
begin
  Result:= OrmIdentifier(AName);
end;

function TOrmGenerator.FieldIdent(const pColumn: string): string;
begin
  for var Field: TOrmField in FFieldList do
    if Field.FIELD_NAME = pColumn then
      Exit(Field.GetCurrentFieldName);
  Result:= OrmIdentifier(pColumn);
end;

procedure TOrmGenerator.NameColumns;
var
  Names: TArray<string>;
begin
  Names:= nil;
  for var Field: TOrmField in FFieldList do
    Names:= Names + [Field.FIELD_NAME];
  Names:= OrmColumnIdentifiers(Names);
  for var I: Integer:= 0 to High(Names) do
    FFieldList[I].FIdent:= Names[I];
end;

function TOrmGenerator.LocateField(const pKeyField: string): TOrmField;
var
  F: TOrmField;
begin
  for F in FFieldList do
    if F.FIELD_NAME = pKeyField then
      Exit(F);
  for F in FFieldList do
    if F.FIELD_NAME.ToLower = pKeyField.ToLower then
      Exit(F);
  raise EOrmGenError.CreateFmt('Table <%s> key field <%s> is missing', [FLoadedTable, pKeyField]);
end;

class function TOrmGenerator.IsVarTypeCreatable(const AType: string): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in CreatableTypes do
    if S.ToUpper = AType.ToUpper then
      Result:= True;
end;

const
  { 1.67 TT-1: the real tables only; a dataset home (@Form.Dataset, schema 9) is no Firebird table. }
  SQL_TABLE_NAMES = 'SELECT DISTINCT TABLE_NAME FROM DL_FIELDS_INFO WHERE ' + FR_SQL_NOT_DATASET_HOME + ' ORDER BY TABLE_NAME';

function TOrmGenerator.TableNames: TArray<string>;
var
  Q: TFDQuery;
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FRepo;
      Q.Open(SQL_TABLE_NAMES);
      while not Q.Eof do
      begin
        L.Add(Q.Fields[0].AsString);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TOrmGenerator.SqlName(const pName: string): string;
begin
  Result:= OrmSqlName(pName, FExactNames);
end;

procedure TOrmGenerator.LoadTable(const pTableName: string);
const
  { column positions of SQL_FIELDS, in its SELECT order }
  FC_NAME = 0;
  FC_VARTYPE = 1;
  FC_ASTYPE = 2;
  FC_ENUMTYPE = 3;
  FC_DEFAULT = 4;
  FC_ISENUM = 5;
  FC_SIZE = 6;
  FC_SUMMARY = 7;
  FC_REMARKS = 8;
  FC_CALC = 9;
  FC_LOOKUP = 10;
  FC_PK = 11;
  FC_SEQ = 12;
  FC_LABEL = 13;
  FC_DOCUMENTATION = 14;
  FC_NULL = 15;
  FC_TYPE = 16;
  FC_DOMAIN = 17;
  FC_SUBTYPE = 18;
  FC_CHARSET = 19;
  FC_SCALE = 20;
  FC_COMPUTED = 21;
  FC_IDENTITY = 22;
  FC_LONG_LABEL = 23;

  SQL_CHARSET =
    'COALESCE(NULLIF(TRIM(CHARSET), ''''), (SELECT D.CHARSET FROM DL_DOMAINS D WHERE D.DOMAIN_NAME = DL_FIELDS_INFO.DOMAIN_NAME))';

  SQL_FIELDS =
    'SELECT FIELD_NAME, VAR_TYPE, FIELD_AS_TYPE, ENUMTYPE, DEFAULTVAL, ISENUM, FIELD_SIZE, ' +
    'DOC_SUMMARY, DOC_REMARKS, ISCALCULATED, ISLOOKUP, PRIMARY_KEY, SEQUENCE_NAME, DISPLAY_LABEL, DOCUMENTATION, NULL_FLAG, FIELD_TYPE, %s, FIELD_SUBTYPE, %s, FIELD_SCALE, %s, %s, %s ' +
    'FROM DL_FIELDS_INFO WHERE TABLE_NAME = :T AND FIELD_KIND = 1 ORDER BY FIELD_NAME';
var
  Q: TFDQuery;
  Field: TOrmField;
  S: string;
  Rows: Integer;
  SchemaVersion: Integer;

  function SummaryOfRow: string;
  begin
    Result:= Q.Fields[FC_SUMMARY].AsString;
    if IsDocPlaceholder(Result) then
      Result:= ColumnSummary(pTableName, Q.Fields[FC_NAME].AsString.TrimRight, Q.Fields[FC_LABEL].AsString,
        Q.Fields[FC_DOCUMENTATION].AsString, Q.Fields[FC_PK].AsBoolean);
  end;

  function RemarksOfRow: string;
  begin
    Result:= Q.Fields[FC_REMARKS].AsString;
    if IsDocPlaceholder(Result) then
      Result:= '';
  end;

begin
  FFieldList.Clear;
  FKeyFields.Clear;
  FKeyTypes.Clear;
  FKeyGens.Clear;
  FHasGenerator:= False;
  FGenName:= '';
  FIdentityField:= nil;
  FNewKey:= False;
  FLoadedTable:= pTableName;
  FExactNames:= GetRepoMeta(FRepo, REPO_META_SCHEMA_FACTS_VERSION) <> '';
  if not FDomainBindsSet then
    DomainBinds:= LoadDomainBinds(FRepo);
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FRepo;
    Rows:= ScalarWide(FRepo, 'SELECT COUNT(*) FROM DL_FIELDS_INFO WHERE TABLE_NAME = :T', [pTableName]);
    { 2.6 ORMBIND26: DOMAIN_NAME came with schema 2 }
    SchemaVersion:= RepoSchemaVersion(FRepo);
    { 2.6 ORMSAVE26: CHARSET came with schema 8; a column of a domain may have it in DL_DOMAINS only }
    OpenWide(Q, Format(SQL_FIELDS, [if SchemaVersion > REPO_SCHEMA_MIN_VERSION then 'DOMAIN_NAME' else 'NULL',
      if SchemaVersion >= REPO_SCHEMA_VERSION_REGEN then SQL_CHARSET else 'NULL',
      if SchemaVersion >= REPO_SCHEMA_VERSION_REGEN then REPO_COL_COMPUTED_SOURCE else 'NULL',
      if SchemaVersion >= REPO_SCHEMA_VERSION_REGEN then REPO_COL_IDENTITY_TYPE else 'NULL',
      if SchemaVersion >= REPO_SCHEMA_VERSION_MARKS then REPO_COL_LONG_LABEL else 'NULL']), [pTableName]);
    while not Q.Eof do
    begin
      { calculated / lookup fields have no real column: they never enter the list (TableTools 2026-05-19) }
      if not (Q.Fields[FC_CALC].AsBoolean or Q.Fields[FC_LOOKUP].AsBoolean) then
      begin
        Field:= TOrmField.Create(
          Q.Fields[FC_NAME].AsString.TrimRight,
          Q.Fields[FC_VARTYPE].AsString.TrimRight,
          Q.Fields[FC_ASTYPE].AsString.TrimRight,
          Q.Fields[FC_ENUMTYPE].AsString.TrimRight,
          Q.Fields[FC_DEFAULT].AsString.TrimRight,
          Q.Fields[FC_ISENUM].AsBoolean,
          Q.Fields[FC_SIZE].AsInteger,
          SummaryOfRow,
          RemarksOfRow);
        Field.ShortLabel:= Q.Fields[FC_LABEL].AsString.Trim;
        Field.LongLabel:= Q.Fields[FC_LONG_LABEL].AsString.Trim;
        Field.NotNull:= Q.Fields[FC_NULL].AsInteger = 1;
        Field.FbType:= Q.Fields[FC_TYPE].AsInteger;
        Field.RawBlob:= FbIsBlob(Field.FbType) and not Q.Fields[FC_SUBTYPE].IsNull and (Q.Fields[FC_SUBTYPE].AsInteger = 0);
        Field.ReadOnly:= Q.Fields[FC_COMPUTED].AsString.Trim <> '';
        Field.IdentityAlways:= not Q.Fields[FC_IDENTITY].IsNull and (Q.Fields[FC_IDENTITY].AsInteger = IDENTITY_ALWAYS);
        Field.Identity:= not Q.Fields[FC_IDENTITY].IsNull and (Q.Fields[FC_SEQ].AsString.Trim = '') and not Field.ISENUM and
          MatchText(Field.FIELD_AS_TYPE, ['AsInteger', 'AsLargeInt', 'AsSmallInt']);
        { the key first: a table can have an identity column beside it }
        if Field.Identity and ((FIdentityField = nil) or Q.Fields[FC_PK].AsBoolean) then
          FIdentityField:= Field;
        Field.Scale:= if Q.Fields[FC_SCALE].IsNull then -1 else Abs(Q.Fields[FC_SCALE].AsInteger);
        Field.Octets:= FbIsOctets(Field.FbType, Q.Fields[FC_SUBTYPE].AsInteger, Q.Fields[FC_CHARSET].AsString.Trim);
        Field.SetDomain(Q.Fields[FC_DOMAIN].AsString.TrimRight, FDomainBinds);
        FFieldList.Add(Field);
        if Q.Fields[FC_PK].AsBoolean then
        begin
          FKeyFields.Add(Field.FIELD_NAME);
          FKeyTypes.Add(Field.VAR_TYPE);
          S:= SequenceOf(Q.Fields[FC_SEQ].AsString.Trim, pTableName, Field);
          if S <> '' then
          begin
            FKeyGens.Add(S);
            FGenName:= S;
            FHasGenerator:= True;
          end
          else
            FKeyGens.Add('');
        end;
      end;
      Q.Next;
    end;
    NameColumns;
    FOwnKey:= KeyIsNotOfDatabase;
  finally
    Q.Free;
  end;
  if Rows = 0 then
    raise EOrmGenError.CreateFmt('Table <%s> has no field rows in the repository', [pTableName]);
end;

function TOrmGenerator.KeyIsNotOfDatabase: Boolean;
const
  SQL_KEY = 'SELECT K.COLUMN_NAME FROM DL_CONSTRAINTS C JOIN DL_CONSTRAINT_COLUMNS K ON K.CONSTRAINT_NAME = C.CONSTRAINT_NAME ' +
    'WHERE C.TABLE_NAME = :T AND C.KIND = ''PK''';
var
  Q: TFDQuery;
begin
  if (FKeyFields.Count = 0) or not FExactNames then
    Exit(False);
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FRepo;
    OpenWide(Q, SQL_KEY, [FLoadedTable]);
    var Found: Integer:= 0;
    while not Q.Eof do
    begin
      if not FKeyFields.Contains(Q.Fields[0].AsString.TrimRight) then
        Exit(True);
      Inc(Found);
      Q.Next;
    end;
    Result:= Found <> FKeyFields.Count;
  finally
    Q.Free;
  end;
end;

function TOrmGenerator.SequenceOf(const pStored, pTable: string; pField: TOrmField): string;
begin
  { up to 2.11 any other name was replaced with this one, and every Load and Save failed: the sequence does not exist }
  Result:= 'GEN_' + pTable + '_' + pField.GetCurrentFieldName;
  if not SameText(pStored, Result) or not IsPlainSqlName(Result, FExactNames) then
    Result:= if pStored = '' then '' else SqlName(pStored);
end;

{ 2.12: not NextID, which ends in an access violation in every server unit and base unit written up to 2.11 }
function DrawSequence(const pSequence: string): string;
begin
  Result:= Format('%s(ThreadStorage, %s)', [SEQUENCE_ROUTINE, QuotedStr(pSequence)]);
end;

{ a drawn number as the property takes it }
function ForProperty(pField: TOrmField; const pNumber: string): string;
begin
  Result:= if SameText(pField.VAR_TYPE, 'integer') then Format('%s(%s)', [INTEGER_ROUTINE, pNumber]) else pNumber;
end;

function TOrmGenerator.DrawIdentity(pField: TOrmField): string;
begin
  Result:= Format('%s(ThreadStorage, %s, %s)', [IDENTITY_ROUTINE, QuotedStr(FLoadedTable), QuotedStr(pField.FIELD_NAME)]);
end;

procedure TOrmGenerator.EmitIdentityDraws(pCode: TStringList; const pIndent: string);
begin
  for var Field: TOrmField in FFieldList do
    if Field.Identity then
    begin
      pCode.Add(Format('%sif Obj.%s <= 0 then', [pIndent, Field.GetCurrentFieldName]));
      pCode.Add(Format('%s  Obj.%s:= %s;', [pIndent, Field.GetCurrentFieldName, ForProperty(Field, DrawIdentity(Field))]));
    end;
end;

function TOrmGenerator.NumberSource: string;
begin
  Result:= if FHasGenerator then FGenName else if Assigned(FIdentityField) then FLoadedTable + '.' + FIdentityField.FIELD_NAME else '';
end;

function TOrmGenerator.NeedsOverriding: Boolean;
begin
  for var Field: TOrmField in FFieldList do
    if Field.IdentityAlways then
      Exit(True);
  Result:= False;
end;

procedure TOrmGenerator.GenerateInterfaceFooter(InterfaceObject: TStringList);
begin
  InterfaceObject.Add('end;'          );
  InterfaceObject.Add('  '            );
  InterfaceObject.Add('implementation');
  InterfaceObject.Add('  '            );
  InterfaceObject.Add('end.'          );
end;

procedure TOrmGenerator.GenerateNewServerObject(const TableName0: string; PasObject: TStringList);  // dl:ok method-too-long@505d -- REVIEWED 2026-12-07 (370 lines since 2026-12-28, 2.12 NextID; re-hashed L2E: 369 lines after L2C T-12 body reorder; was 2026-11-17) v152 TTGEN: verbatim TableTools generator (one Add per emitted line); splitting it risks the byte-identical output
var
  SectionCode : TStringList;
  TableId   : string;
  GenName     : string;
  Units       : TStringList;
begin
  if not FFatServices then
  begin
    GenerateThinServerObject(TableName0, PasObject);
    Exit;
  end;
  FThin:= False;
  TableId:= OrmIdentifier(TableName0);
  LoadTable(TableName0);
  UseFreshParamNames;
  UseFreshFieldNames;
  GenName:= FGenName;

  SectionCode:= TStringList.Create;
  Units:= TStringList.Create;
  try
    PasObject.Add(Format('unit u%s_SERVER; // 1', [TableId]));
    PasObject.Add('                           ');
    PasObject.Add('interface                  ');
    PasObject.Add('                           ');
    Units.Add('Spring.Container.Common');
    Units.Add('FireDAC.Comp.Client');
    Units.Add('iLoggingServiceP');
    Units.Add('IuMicObject');
    Units.Add(ORM_INTF_PREFIX + TableId);
    AddUsesClause(PasObject, Units);
    PasObject.Add('{$M+}                      ');
    PasObject.Add('                           ');
    PasObject.Add('type                       ');
    PasObject.Add(Format('  TDataService_%s_SERVER = class(TInterfacedObject, IDataService, IDataService<Imc%s>) // 2', [TableId, TableId]));
    PasObject.Add('	 private                           '                                                  );
    PasObject.Add('		FThreadStorage: IThreadStorage;  '                                                   );
    PasObject.Add('		FLog          : IABZLoggingSys; '                                                    );
    PasObject.Add('		FContext      : TLogContext;     '                                                   );
    PasObject.Add('		QRYLoad       : TFDQuery;        '                                                   );
    PasObject.Add('		QRYSave       : TFDCommand;      '                                                   );
    PasObject.Add('		CmdNextID     : TFDCommand;      '                                                   );
    PasObject.Add('		fTableName    : string;          '                                                   );
    PasObject.Add('		fGenName      : string;          '                                                   );
    PasObject.Add('    FQueriesPrepared: Boolean;       '                                                 );
    PasObject.Add('                                     '                                                 );
    PasObject.Add('		procedure PrepareLoadQuery;      '                                                   );
    PasObject.Add('		procedure PrepareSaveQuery;      '                                                   );
    PasObject.Add('    procedure EnsureQueriesPrepared; '                                                 );
    PasObject.Add('	 public                            '                                                  );
    PasObject.Add('		destructor Destroy; override;    '                                                   );
    PasObject.Add('		[InjectAttribute]                                  '                  );
    PasObject.Add('		constructor Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys);');
    PasObject.Add('    // IDataService (Base / Threading)                                '                );
    PasObject.Add('		function GetThreadStorage: IThreadStorage;                        '                  );
    PasObject.Add('		procedure SetThreadStorage(const Value: IThreadStorage);          '                  );
    PasObject.Add('	 published                                                          '                 );
    PasObject.Add('		function NextID: Int64;                                           '                  );
    PasObject.Add(Format('    // IDataService<Imc%s> - Specific Methods // 1', [TableId]));
    PasObject.Add('    // This is the one where you actually do the work                 ');
    PasObject.Add(Format('		function Load(const Obj: Imc%s): boolean; overload; // 1', [TableId]));
    PasObject.Add(Format('		function Save(const Obj: Imc%s): boolean; overload; // 1', [TableId]));
    PasObject.Add('		// [Inject]                                                       '                  );
    PasObject.Add('		property ThreadStorage: IThreadStorage read GetThreadStorage write SetThreadStorage;');
    PasObject.Add('  end;                   '                                                             );
    PasObject.Add('                         '                                                             );
    PasObject.Add('implementation           '                                                             );
    PasObject.Add('                         '                                                             );
    Units.Clear;
    { v158 ORMGEN S1: System.Classes (TStrings.Text, the inline TFDParams.GetItem), Data.SqlTimSt and
      Data.FmtBcd (inline TFDParam setters) without a review marker: with the library the
      unused-unit-in-uses rule counts an inline-only use, so a marker was reported unused }
    Units.Add('System.Classes');
    Units.Add('System.SysUtils');
    if HasVarType(FFieldList, STPicture) then { TBlobField }
      Units.Add('Data.DB');
    if HasVarType(FFieldList, 'TSQLTimeStamp') or HasVarType(FFieldList, 'TSQLTimeStampOffset') then
      Units.Add('Data.SqlTimSt');
    if HasVarType(FFieldList, 'TSQLTimeStamp') and (BindRefUnit(FTimeStampBind) <> '') then
      Units.Add(BindRefUnit(FTimeStampBind)); { 2.5 ORMBINDTS25: the opt-in region 9 binding routine }
    if HasVarType(FFieldList, 'TBcd') then
      Units.Add('Data.FmtBcd');
    Units.Add('FireDAC.DatS');
    Units.Add('FireDAC.Stan.Error');
    Units.Add('FireDAC.Stan.Param');
    if FKeyFields.Count > 0 then { EUndefinedKeyValue }
      Units.Add('CommonExceptions');
    if HasEnum(FFieldList) then
      Units.Add(ENUM_UNIT);
    Units.Add('MStreams');
    AddUsesClause(PasObject, Units);
    PasObject  .Add('                         '    );
    PasObject.Add(Format('constructor TDataService_%s_SERVER.Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys); // 1', [TableId]));
    PasObject.Add('begin                             ');
    PasObject.Add('  inherited Create;               ');
    PasObject.Add('  FThreadStorage:= pThreadStorage;');
    PasObject.Add('  FLog          := ALog;          ');
    PasObject.Add('  FQueriesPrepared:= False;       ');
    PasObject.Add(Format('  fTableName    := ''%s''; //// ', [TableName0]));
    PasObject.Add(Format('  fGenName      := ''%s''; ////' , [GenName   ]));
    PasObject.Add('     // DON''T prepare queries here - do it on first use');
    PasObject.Add('end;                                                                ');
    PasObject.Add('                                                                    ');
    PasObject.Add(Format('destructor TDataService_%s_SERVER.Destroy; // 1', [TableId]));
    PasObject.Add('begin            ');
    PasObject.Add('  QRYLoad.Free;  ');
    PasObject.Add('  QRYSave.Free;  ');
    PasObject.Add('  CmdNextID.Free;');
    PasObject.Add('  inherited;     ');
    PasObject.Add('end;             ');
    PasObject.Add('                 ');
    PasObject.Add(Format('procedure TDataService_%s_SERVER.EnsureQueriesPrepared; // 1', [TableId]));
    PasObject.Add('begin                            '                         );
    PasObject.Add('  if FQueriesPrepared then Exit; '                         );
    PasObject.Add('                                 '                         );
    PasObject.Add('  PrepareLoadQuery;              '                         );
    PasObject.Add('  PrepareSaveQuery;              '                         );
    PasObject.Add('                                 '                         );
    PasObject.Add('  CmdNextID := TFDCommand.Create(FThreadStorage.DataBase);');
    PasObject.Add(Format('  CmdNextID.Name := NewName(FThreadStorage.DataBase, ''CmdNextID_%s_SERVER''); // 1', [TableId]));
    PasObject.Add('  CmdNextID.Connection := FThreadStorage.DataBase;        '                                           );
    PasObject.Add('  CmdNextID.CommandText.Clear; '                                                                      );
    PasObject.Add('  if fGenName.Trim <> '''' then'                                                                      );
    PasObject.Add('  begin                        '                                                                      );
    PasObject.Add('    CmdNextID.CommandText.Text := Format(''SELECT NEXT VALUE FOR %s FROM RDB$DATABASE'', [fGenName]);');
    PasObject.Add('    CmdNextID.Prepare;                                     '                                          );
    PasObject.Add('  end;                                                     '                                          );
    PasObject.Add('                                                           '                                          );
    PasObject.Add('  FQueriesPrepared := True;                                '                                          );
    PasObject.Add('end;                                                       '                                          );
    PasObject.Add('                                                           '                                          );
    PasObject.Add(Format('procedure TDataService_%s_SERVER.PrepareLoadQuery; // 1', [TableId]));
    PasObject.Add('begin                                                               ');
    PasObject.Add('  QRYLoad           := TFDQuery.Create(FThreadStorage.DataBase);    ');
    PasObject.Add('  QRYLoad.Connection:= FThreadStorage.DataBase;                     ');
    PasObject.Add(Format('  QRYLoad.Name      := NewName(FThreadStorage.DataBase, ''QRYLoad_%s_SERVER''); // 1', [TableId]));
    PasObject.Add('  if not FThreadStorage.DataBase.Connected then                     ');
    PasObject.Add('	 FThreadStorage.DataBase.Open;                                    ' );
    PasObject.Add('  QRYLoad.SQL.Clear;                                                ');
    PasObject.Add('	 {$REGION ''DB-RAD 8A''}                                          ' );
    SectionCode.Clear;
    GenerateSection8A(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode                   );
    PasObject.Add       ('  {$ENDREGION ''DB-RAD 8A''}');
    PasObject.Add       ('end;                        ');
    PasObject.Add       ('                            ');
    PasObject.Add(Format('procedure TDataService_%s_SERVER.PrepareSaveQuery; // 1', [TableId]));
    PasObject.Add('begin                       '                                      );
    PasObject.Add('  QRYSave           := TFDCommand.Create(FThreadStorage.DataBase);');
    PasObject.Add(Format('  QRYSave.Name      := NewName(FThreadStorage.DataBase, ''QrySave_%s_SERVER''); // 1', [TableId]));
    PasObject.Add('  QRYSave.Connection:= FThreadStorage.DataBase;');
    PasObject.Add('  QRYSave.Transaction:= FThreadStorage.UpdateTransaction;');
    PasObject.Add('  QRYSave.CommandText.Clear;                   '          );
    PasObject.Add('  {$REGION ''DB-RAD 9A''}                      '          );
    SectionCode.Clear;
    GenerateSection9A(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode                                                              );
    PasObject.Add       ('	 {$ENDREGION ''DB-RAD 9A''}                                           ');
    PasObject.Add       ('end;'                                                                   );
    PasObject.Add       ('    '                                                                   );
    PasObject.Add(Format('function TDataService_%s_SERVER.Load(const Obj: Imc%s): boolean;// 2', [TableId, TableId]));
    PasObject.Add('begin               '     );
    PasObject.Add('  Result  := False; '     );
    PasObject.Add('   EnsureQueriesPrepared;');
    PasObject.Add(Format('  FContext:= TLogContext.ForDB(''%s'', QRYLoad.SQL.Text); // 1', [TableId]));
    PasObject.Add('                                               '                           );
    PasObject.Add('  if not ThreadStorage.DataBase.Connected then '                           );
    PasObject.Add('  begin                                        '                           );
    PasObject.Add('	 FLog.Warning(''Database not connected, attempting to open'', FContext);' );
    PasObject.Add('	 try                                                                    ' );
    PasObject.Add('		ThreadStorage.DataBase.Open;                                          '  );
    PasObject.Add('	 except                                                                 ' );
    PasObject.Add('		on E: Exception do                                                    '  );
    PasObject.Add('		begin                                                                 '  );
    PasObject.Add('		  FLog.LogFireDACError(E, FContext);                                  '  );
    PasObject.Add('		  Exit;                                                               '  );
    PasObject.Add('		end;                                                                  '  );
    PasObject.Add('	 end;                                                                   ' );
    PasObject.Add('  end;                                                                    ');
    PasObject.Add('                                                                          ');
    PasObject.Add('  if QRYLoad.Active then                                                  ');
    PasObject.Add('	 QRYLoad.Close;                                                         ' );
    PasObject.Add('  FLog.Trace(''Load Start'', FContext);                                   ');
    PasObject.Add('  FThreadStorage.Transaction.StartTransaction;                            ');
    PasObject.Add('  try                                                                     ');
    PasObject.Add('	 {$REGION ''DB-RAD 8''}                                                 ' );
    SectionCode.Clear;
    GenerateSection8(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode);
    PasObject.Add('	 {$ENDREGION ''DB-RAD 8''}                                           ');
    PasObject.Add('                                          ');
    PasObject.Add('	 if Result then                         ');
    PasObject.Add('	 begin                                  ');
    PasObject.Add('		FLog.Trace(''Load Commit'', FContext);');
    PasObject.Add('		FThreadStorage.Transaction.Commit;    ');
    PasObject.Add('		FLog.LogTransactionCommit(FContext);  ');
    PasObject.Add('		Obj.Modified:= False;                 ');
    PasObject.Add('		FLog.Trace(''Load OK - RecordCount >= 1'', FContext);');
    PasObject.Add('	 end                                    ');
    PasObject.Add('	 else                                   ');
    PasObject.Add('	 begin                                  ');
    PasObject.Add('		FThreadStorage.Transaction.Rollback;  ');
    PasObject.Add('		FLog.LogTransactionRollback(Format(''RecordCount=%d, expected 1'', [QRYLoad.RecordCount]), FContext);');
    PasObject.Add('		FLog.Warning(''Load returned unexpected RecordCount count'', FContext);                              ');
    PasObject.Add('	 end;                                   ');
    PasObject.Add('                                          ');
    PasObject.Add('  except                                  ');
    PasObject.Add('	 on E: EFDException do                  ');
    PasObject.Add('	 begin                                  ');
    PasObject.Add('		try                                   ');
    PasObject.Add('  		FContext.ErrorCode:= E.FDCode;      ');
    PasObject.Add('		  FThreadStorage.Transaction.Rollback;');
    PasObject.Add('		  FLog.LogTransactionRollback(E.Message, FContext);');
    PasObject.Add('		except                                             ');
    PasObject.Add('		  on ERollback: Exception do                       ');
    PasObject.Add(Format('			 FLog.LogFireDACError(ERollback, TLogContext.ForDB(''%s'', ''ROLLBACK: '' + ERollback.Message)); // 1', [TableId]));
    PasObject.Add('		end;                                               '                             );
    PasObject.Add('		FLog.LogFireDACError(E, FContext);                 '                             );
    PasObject.Add('		Result:= False;                                    '                             );
    PasObject.Add('	 end;                                                '                            );
    PasObject.Add('	 on E: Exception do                                  '                            );
    PasObject.Add('	 begin                                               '                            );
    PasObject.Add('		try                                                '                             );
    PasObject.Add('		  FThreadStorage.Transaction.Rollback;             '                             );
    PasObject.Add('		  FLog.LogTransactionRollback(E.Message, FContext);'                             );
    PasObject.Add('		except                                             '                             );
    PasObject.Add('		  on ERollback: Exception do                       '                             );
    PasObject.Add('			 FLog.LogException(ERollback, ''Rollback failed after Load error'', FContext);' );
    PasObject.Add('		end;                                                                            ');
    PasObject.Add(Format('		FLog.LogException(E, ''Unexpected error in %s Load'', FContext); // 1', [TableId]));
    PasObject.Add('		Result:= False;                                                                 '  );
    PasObject.Add('	 end;                                                                             ' );
    PasObject.Add('  end;                                                                              ');
    PasObject.Add('end;                                                                                ');
    PasObject.Add('                                                                                    ');
    PasObject.Add(Format('function TDataService_%s_SERVER.Save(const Obj: Imc%s): boolean; // 2', [TableId, TableId]));
    PasObject.Add('begin                                                                               ');
    PasObject.Add('  Result  := False;                                                                 ');
    PasObject.Add('   EnsureQueriesPrepared;'                                                           );
    PasObject.Add(Format('  FContext:= TLogContext.ForDB(''%s'', QRYSave.CommandText.Text); // 1', [TableId]));
    PasObject.Add('                                                                                    ');
    PasObject.Add('  if not ThreadStorage.DataBase.Connected then                                      ');
    PasObject.Add('  begin                                                                             ');
    PasObject.Add('	 FLog.Warning(''Database not connected, attempting to open'', FContext);          ' );
    PasObject.Add('	 try                                                                              ' );
    PasObject.Add('		ThreadStorage.DataBase.Open;                                                    '  );
    PasObject.Add('	 except                                                                           ' );
    PasObject.Add('		on E: Exception do                                                              '  );
    PasObject.Add('		begin                                                                           '  );
    PasObject.Add('		  FLog.LogFireDACError(E, FContext);                                            '  );
    PasObject.Add('		  Exit;                                                                         '  );
    PasObject.Add('		end;                                                                            '  );
    PasObject.Add('	 end;                                                                             ' );
    PasObject.Add('  end;                                                                              ');
    PasObject.Add('                                                                                    ');
    PasObject.Add('  FLog.Trace(''Save START'', FContext);                                             ');
    PasObject.Add('  FThreadStorage.UpdateTransaction.StartTransaction;                                ');
    PasObject.Add('  try                                                                               ');
    PasObject.Add('	 {$REGION ''DB-RAD 9''}                                                           ' );
    SectionCode.Clear;
    GenerateSection9(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode                                                                                                  );
    PasObject.Add       ('	 {$ENDREGION ''DB-RAD 9''}                                           '                                     );
    PasObject.Add       ('	 QRYSave.Execute;                                   '                                                      );
    PasObject.Add       ('	 // UPDATE OR INSERT: RowsAffected=1 on INSERT, 2 when it'                                                 );
    PasObject.Add       ('	 // UPDATEs an existing row. A real failure raises'                                                        );
    PasObject.Add       ('	 // EFDException (handled below); any positive count = OK.'                                                );
    PasObject.Add       ('	 Result:= QRYSave.RowsAffected >= 1;                '                                                      );
    PasObject.Add       ('                                                      '                                                     );
    PasObject.Add       ('	 if Result then                                     '                                                      );
    PasObject.Add       ('	 begin                                              '                                                      );
    PasObject.Add       ('		FThreadStorage.UpdateTransaction.Commit;          '                                                       );
    PasObject.Add       ('		FLog.LogTransactionCommit(FContext);              '                                                       );
    PasObject.Add       ('		Obj.Modified:= False;                             '                                                       );
    PasObject.Add       ('		FLog.Trace(''Save OK'', FContext);                  '                                                     );
    PasObject.Add       ('	 end                                                '                                                      );
    PasObject.Add       ('	 else                                               '                                                      );
    PasObject.Add       ('	 begin                                              '                                                      );
    PasObject.Add       ('		FThreadStorage.UpdateTransaction.Rollback;        '                                                       );
    PasObject.Add       ('		FLog.LogTransactionRollback(Format(''RowsAffected=%d, expected >=1'', [QRYSave.RowsAffected]), FContext);');
    PasObject.Add       ('		FLog.Warning(''Save returned unexpected RowsAffected count'', FContext);                               '  );
    PasObject.Add       ('	 end;                                                                                                  '   );
    PasObject.Add       ('                                                                                                         '  );
    PasObject.Add       ('  except                                                                                                 '  );
    PasObject.Add       ('	 on E: EFDException do                                                                                 '   );
    PasObject.Add       ('	 begin                                                                                                 '   );
    PasObject.Add       ('		try                                                                                                  '    );
    PasObject.Add       ('  		FContext.ErrorCode:= E.FDCode;                                                                     '    );
    PasObject.Add       ('		  FThreadStorage.UpdateTransaction.Rollback;                                                         '    );
    PasObject.Add       ('		  FLog.LogTransactionRollback(E.Message, FContext);                                                  '    );
    PasObject.Add       ('		except                                                                                               '    );
    PasObject.Add       ('		  on ERollback: Exception do                                                                         '    );
    PasObject.Add(Format('			 FLog.LogFireDACError(ERollback, TLogContext.ForDB(''%s'', ''ROLLBACK: '' + ERollback.Message)); // 1', [TableId]));
    PasObject.Add('		end;                                               '                            );
    PasObject.Add('		FLog.LogFireDACError(E, FContext);                 '                            );
    PasObject.Add('		Result:= False;                                    '                            );
    PasObject.Add('	 end;                                                '                           );
    PasObject.Add('	 on E: Exception do                                  '                           );
    PasObject.Add('	 begin                                               '                           );
    PasObject.Add('		try                                                '                            );
    PasObject.Add('		  FThreadStorage.UpdateTransaction.Rollback;       '                            );
    PasObject.Add('		  FLog.LogTransactionRollback(E.Message, FContext);'                            );
    PasObject.Add('		except                                             '                            );
    PasObject.Add('		  on ERollback: Exception do                       '                            );
    PasObject.Add('			 FLog.LogException(ERollback, ''Rollback failed after Save error'', FContext);');
    PasObject.Add('		end;                                                                          ' );
    PasObject.Add(Format('		FLog.LogException(E, ''Unexpected error in %s Save'', FContext); // 1', [TableId]));
    PasObject.Add('		Result:= False; '  );
    PasObject.Add('	 end;             ' );
    PasObject.Add('  end;              ');
    PasObject.Add('end;                ');
    PasObject.Add('                    ');
    PasObject.Add(Format('function TDataService_%s_SERVER.GetThreadStorage: IThreadStorage; // 1', [TableId]));
    PasObject.Add('begin                     ');
    PasObject.Add('  Result:= FThreadStorage;');
    PasObject.Add('end;                      ');
    PasObject.Add('                          ');
    PasObject.Add(Format('function TDataService_%s_SERVER.NextID: Int64; // 1', [TableId]));
    PasObject.Add('var                              '               );
    PasObject.Add('  WasTransactionActive: boolean; '               );
    PasObject.Add('begin                            '               );
    PasObject.Add('  Result  := 0;                '                 );
    PasObject.Add('   EnsureQueriesPrepared;'                       );
    PasObject.Add('  if CmdNextID.CommandText.Text.Trim = '''' then');
    PasObject.Add('	 Exit;                                      '   );
    PasObject.Add(Format('  FContext:= TLogContext.ForDB(''%s'', CmdNextID.CommandText.Text); // 1', [TableId]));
    PasObject.Add('  // 1. Ensure we have a transaction context '                                                                      );
    PasObject.Add('  // Note: Generators increment even if you Rollback, but FireDAC needs the ''Active'' state to talk to the engine.');
    PasObject.Add('  WasTransactionActive:= FThreadStorage.Transaction.Active;                                                      '  );
    PasObject.Add('  if not WasTransactionActive then                                                                               '  );
    PasObject.Add('	 FThreadStorage.Transaction.StartTransaction;                                                                  '   );
    PasObject.Add('  try                                                                                                            '  );
    PasObject.Add('	 try                                                                                                           '   );
    PasObject.Add('		Result:= ' + ORM_DRAW_NUMBER + ' ' + ORM_DRAW_COMMENT);
    PasObject.Add('	 finally                                                                                                       '   );
    PasObject.Add('		CmdNextID.Close; // 4. Always close the result set cursor to allow reuse of the command                      '    );
    PasObject.Add('	 end;                                                                                                          '   );
    PasObject.Add('	 if not WasTransactionActive then // 5. If we started the transaction just for this, we should close it.       '   );
    PasObject.Add('		FThreadStorage.Transaction.Commit; // Use Commit to be clean, though Rollback would keep the ID too!         '    );
    PasObject.Add('  except                                                                                                         '  );
    PasObject.Add('	 on E: EFDException do                                                                                         '   );
    PasObject.Add('	 begin                                                                                                         '   );
    PasObject.Add('		FContext.ErrorCode:= E.FDCode;                                                                               '    );
    PasObject.Add('		if not WasTransactionActive and FThreadStorage.Transaction.Active then                                       '    );
    PasObject.Add('		  FThreadStorage.Transaction.Rollback;                                                                       '    );
    PasObject.Add('                                                                                                                 '  );
    PasObject.Add('      // Log using your EurekaLog/CodeSite wrapper                                                               '  );
    PasObject.Add('		FLog.LogException(E, ''NextID Error: '' + E.FDObjName + '' : '', FContext);                                  '    );
    PasObject.Add('		raise;                                                                                                       '    );
    PasObject.Add('	 end;                                                                                                          '   );
    PasObject.Add('	 on E: Exception do                                                                                            '   );
    PasObject.Add('	 begin                                                                                                         '   );
    PasObject.Add('		if not WasTransactionActive and FThreadStorage.Transaction.Active then                                       '    );
    PasObject.Add('		  FThreadStorage.Transaction.Rollback;                                                                       '    );
    PasObject.Add('                                                                                                                 '  );
    PasObject.Add('      // Log using your EurekaLog/CodeSite wrapper                                                               '  );
    PasObject.Add('		FLog.LogException(E, ''NextID Error:'', FContext);                                                             '  );
    PasObject.Add('		raise;                                                                                                       '    );
    PasObject.Add('	 end;                                                                                                          '   );
    PasObject.Add('  end;                                                                                                           '  );
    PasObject.Add('end;                                                                                                             '  );
    PasObject.Add('                                                                                                                 '  );
    PasObject.Add(Format('procedure TDataService_%s_SERVER.SetThreadStorage(const Value: IThreadStorage); // 1', [TableId]));
    PasObject.Add('begin                                                                                                            ');
    PasObject.Add('  FThreadStorage:= Value;                                                                                        ');
    PasObject.Add('end;                                                                                                             ');
    PasObject.Add('                                                                                                                 ');
    PasObject.Add('end.                                                                                                             ');
    ApplyParamNames(PasObject);
    FinishUses(PasObject);
  finally
    Units.Free;
    SectionCode.Free;
  end; // try
end; // procedure

const
  { the summaries GenerateNewTableObject writes over the declarations outside the DB-RAD regions (1.71: a generated unit
    has no undocumented public declaration); one line per tag, as doc-drift wants the parameters and the result described too }
  DOC_ASSIGN_INTF       = '    /// <summary>Copies every column of the given row into this one; an owned list or stream is copied by content.</summary>';
  DOC_ASSIGN_PERSISTENT = '    /// <summary>Copies every column when the argument is a row of the same class; any other argument goes to the inherited Assign.</summary>';
  DOC_CLASS_NAME        = '    /// <summary>Class name of this row object.</summary>';
  DOC_CURRENT_FIELD     = '    /// <summary>FIELD_NAME as a Pascal identifier: every $ becomes an underscore.</summary>';
  DOC_SETUP             = '    /// <summary>Sets the table and the field name this row describes and returns the row itself.</summary>';
  DOC_PARAM_INTF        = '    /// <param name="pValue">The row to copy from; must not be nil.</param>';
  DOC_PARAM_CLASS       = '    /// <param name="Value">The row to copy from; must not be nil.</param>';
  DOC_PARAM_PERSISTENT  = '    /// <param name="pSource">The object to copy from.</param>';
  DOC_PARAM_TABLE       = '    /// <param name="ATable">Table name.</param>';
  DOC_PARAM_FIELD       = '    /// <param name="AField">Field name.</param>';
  DOC_RETURNS_NAME      = '    /// <returns>The name.</returns>';
  DOC_RETURNS_SELF      = '    /// <returns>This row.</returns>';

procedure TOrmGenerator.GenerateNewTableObject(const TableName0: string; InterfaceObject, PasObject: TStringList);  // dl:ok method-too-long@d5e6 -- REVIEWED 2026-12-26: 313 lines, one Add per emitted line; splitting it risks the byte-identical output; the parameter names predate the pName rule
var
  IntfGUID    : TGUID;
  TableId   : string;
  SectionCode : TStringList;
  Units       : TStringList;
begin
  TableId:= OrmIdentifier(TableName0);
  LoadTable(TableName0);
  UseFreshParamNames;

  SectionCode:= TStringList.Create;
  Units:= TStringList.Create;
  try
    InterfaceObject.Add(Format('unit %s%s;', [ORM_INTF_PREFIX, TableId]));
    InterfaceObject.Add('                     '    );
    InterfaceObject.Add('interface            '    );
    InterfaceObject.Add('                     '    );
    AddTypeUnits(Units, FFieldList);
    AddUnit(Units, 'IUMicObject');
    AddUsesClause(InterfaceObject, Units);
    InterfaceObject.Add('type                 '    );
    InterfaceObject.Add('                     '    );

    InterfaceObject.Add(Format('  /// <summary>One row of table %s.</summary>', [TableName0]));
    InterfaceObject.Add(Format('  Imc%s = interface(IMicObject)', [TableId]));
    IntfGUID:= NewGuid;
    InterfaceObject.Add(Format('    [''%s'']', [GUIDToString(IntfGUID)]));
    if TableId = 'FIB_FIELDS_INFO' then
    begin
      InterfaceObject.AddStrings([DOC_CURRENT_FIELD, DOC_RETURNS_NAME]);
      InterfaceObject.Add('    function GetCurrentFieldName: string;');
      InterfaceObject.AddStrings([DOC_SETUP, DOC_PARAM_TABLE, DOC_PARAM_FIELD, DOC_RETURNS_SELF]);
      InterfaceObject.Add(Format('    function Setup(const ATable, AField: string): Imc%s;', [TableId]));
    end;
    InterfaceObject.AddStrings([DOC_ASSIGN_INTF, DOC_PARAM_INTF]);
    InterfaceObject.Add(Format('    procedure Assign(const pValue: Imc%s);', [TableId]));

    PasObject.Add(Format('unit %s%s;', [ORM_PAS_PREFIX, TableId]));
    PasObject.Add('                      '    );
    PasObject.Add('interface             '    );
    PasObject.Add('                      '    );
    { System.Classes: TComponent / TPersistent; MStreams: TABZMemoryStream of Reader / Writer }
    Units.Clear;
    Units.Add('System.Classes');
    AddTypeUnits(Units, FFieldList);
    AddUnit(Units, 'MStreams');
    Units.Add(ORM_INTF_PREFIX + TableId);
    Units.Add('uMicObjectBase');
    AddUsesClause(PasObject, Units);
    PasObject.Add('{$M+}'                                                );
    PasObject.Add('                      '                               );
    PasObject.Add('type                  '                               );
    PasObject.Add(Format('  /// <summary>One row of table %s: the stored columns and their stream form.</summary>', [TableName0]));
    PasObject.Add(' [ComponentPlatformsAttribute(pidWin32 or pidWin64)] ');
    PasObject.Add(Format('  Tmc%s = class(TMicObjectBase<Imc%s>, Imc%s) ', [TableId, TableId, TableId]));
    PasObject.Add('  private                      ');
    PasObject.Add('{$REGION ''DB-RAD 1''}');
    SectionCode.Clear;
    GenerateSection1(SectionCode);
    PasObject.AddStrings(SectionCode                );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 1''}');

    PasObject.Add('{$REGION ''DB-RAD 1A''}');
    SectionCode.Clear;
    GenerateSection1A(SectionCode);
    PasObject.AddStrings(SectionCode                 );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 1A''}');

    PasObject.Add('  protected                     ');
    PasObject.Add('    '                                                 );
    PasObject.Add('     procedure AssignTo(Dest: TPersistent); override;');
    { 1.65 ORMT-A1 (E2b): the enumeration columns stream as their byte (owner RTTI rule 4); only a table that has one }
    if HasHandStreamed(FFieldList) then
    begin
      PasObject.Add('{$REGION ''DB-RAD 16''}');
      SectionCode.Clear;
      GenerateSection16(SectionCode);
      PasObject.AddStrings(SectionCode);
      PasObject.Add('{$ENDREGION ''DB-RAD 16''}');
    end;
    { 1.66 ORMT2-A (ORM redo T2): the Binary object format of TMicObjectBase, every table }
    PasObject.Add('{$REGION ''DB-RAD 18''}');
    SectionCode.Clear;
    GenerateSection18(SectionCode);
    PasObject.AddStrings(SectionCode);
    PasObject.Add('{$ENDREGION ''DB-RAD 18''}');
    PasObject.Add('  public                     ');
    PasObject.Add('     constructor Create(Owner: TComponent); override;');
    PasObject.Add('  published'                                          );
    PasObject.Add('{$REGION ''DB-RAD 12''}'                              );
    { region 12 is empty (see GenerateRegion) }
    PasObject.Add       ('{$ENDREGION ''DB-RAD 12''}');

    PasObject.Add('     destructor Destroy; override;'                   );
    PasObject.AddStrings([DOC_ASSIGN_PERSISTENT, DOC_PARAM_PERSISTENT]);
    PasObject.Add('     procedure Assign(Source: TPersistent); overload; override;');
    PasObject.Add('     procedure Initialize; override;'                                        );
    PasObject.AddStrings([DOC_CLASS_NAME, DOC_RETURNS_NAME]);
    PasObject.Add('     function __GetClassName:string;                                        ');
    PasObject.Add('     function Writer(AStream: TABZMemoryStream): boolean; override;');
    PasObject.Add('     function Reader(AStream: TABZMemoryStream): boolean; override;');
    { only one of a set of overloaded methods can be published (E2266): Assign(Source) stays published, Assign(Imc) is public }
    PasObject.Add('  public');
    PasObject.AddStrings([DOC_ASSIGN_INTF, DOC_PARAM_CLASS]);
    PasObject.Add(Format('     procedure Assign(const Value: Imc%s); reintroduce; overload;', [TableId]));
    PasObject.Add('  published');
    if TableId = 'FIB_FIELDS_INFO' then
    begin
      PasObject.AddStrings([DOC_CURRENT_FIELD, DOC_RETURNS_NAME]);
      PasObject.Add('   function GetCurrentFieldName: string;'                            );
      PasObject.AddStrings([DOC_SETUP, DOC_PARAM_TABLE, DOC_PARAM_FIELD, DOC_RETURNS_SELF]);
      PasObject.Add('   function Setup(const ATable, AField: string): ImcFIB_FIELDS_INFO;');
    end;
    PasObject.Add('    ');
    PasObject.Add('{$REGION ''DB-RAD 2''}');
    SectionCode.Clear;
    GenerateSection2P(SectionCode);
    PasObject.AddStrings(SectionCode                );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 2''}');

    InterfaceObject.Add('{$REGION ''DB-RAD 2''}');
    SectionCode.Clear;
    GenerateSection2I(SectionCode);
    InterfaceObject.AddStrings(SectionCode                );
    InterfaceObject.Add       ('{$ENDREGION ''DB-RAD 2''}');

    GenerateInterfaceFooter(InterfaceObject);
    PasObject.Add('  end;                 ');
    PasObject.Add('                '       );
    { v170 REGSPLIT (owner 2026-12-06, ORMGEN8): a runtime unit carries no Register; uMicOrmRegister (PlanGenOrm) registers it }
    PasObject.Add('implementation         ' );
    PasObject.Add('                '        );
    Units.Clear;
    if DefaultsNeedSysUtils(FFieldList) or (TableId = 'FIB_FIELDS_INFO') then
      Units.Add('System.SysUtils');
    if not HasVarType(FFieldList, 'TBytes') then { TBytes put it into the interface list }
      AddUsesClause(PasObject, Units);
    PasObject.Add('                '  );

    PasObject.Add('                                                                                                                  ');
    PasObject.Add('                                                                                                                  ');
    { 1.67 L2C T-12 (method-order): the bodies follow the class declaration -- the accessors of region 1A (region 7),
      AssignTo, the stream regions 17 / 19 (declared in 16 / 18), then Create .. Assign(Imc) as declared, the
      FIB_FIELDS_INFO extras last. Regions are found by name, so an existing unit keeps its own order. }
    PasObject.Add('{$REGION ''DB-RAD 7''}');
    SectionCode.Clear;
    GenerateSection7(SectionCode, TableId);
    PasObject.AddStrings(SectionCode                );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 7''}');

    PasObject.Add(' ');

    PasObject.Add(Format('procedure Tmc%s.AssignTo(Dest: TPersistent);', [TableId]));
    PasObject.Add('begin');
    PasObject.Add(Format('  if Dest is not Tmc%s then', [TableId]));
    PasObject.Add('    inherited');
    PasObject.Add('  else'       );
    PasObject.Add('  begin'      );

    PasObject.Add('{$REGION ''DB-RAD 6''}');
    SectionCode.Clear;
    GenerateSection6(SectionCode);
    PasObject.AddStrings(SectionCode                );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 6''}');
    PasObject.Add       ('    end;'                 );

    PasObject.Add(' '   );
    PasObject.Add('end;');
    PasObject.Add(' '   );


    if HasHandStreamed(FFieldList) then
    begin
      PasObject.Add('{$REGION ''DB-RAD 17''}');
      SectionCode.Clear;
      GenerateSection17(SectionCode);
      PasObject.AddStrings(SectionCode);
      PasObject.Add('{$ENDREGION ''DB-RAD 17''}');
      PasObject.Add(' ');
    end;
    PasObject.Add('{$REGION ''DB-RAD 19''}');
    SectionCode.Clear;
    GenerateSection19(SectionCode);
    PasObject.AddStrings(SectionCode);
    PasObject.Add('{$ENDREGION ''DB-RAD 19''}');
    PasObject.Add(' ');

    PasObject.Add(Format('constructor Tmc%s.Create(Owner: TComponent);', [TableId]));
    PasObject.Add('begin'                     );
    PasObject.Add('  inherited Create(Owner);');
    PasObject.Add('{$REGION ''DB-RAD 14''}');
    SectionCode.Clear;
    GenerateSection14(SectionCode);
    PasObject.AddStrings(SectionCode                 );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 14''}');
    PasObject.Add       ('end;'                      );
    PasObject.Add       (' '                         );
    PasObject.Add(Format('destructor Tmc%s.Destroy;', [TableId]));
    PasObject.Add('begin'                  );
    PasObject.Add('{$REGION ''DB-RAD 15''}');
    SectionCode.Clear;
    GenerateSection15(SectionCode);
    PasObject.AddStrings(SectionCode                 );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 15''}');
    PasObject.Add       ('  inherited Destroy;'      );

    PasObject.Add('end;');
    PasObject.Add(' '   );
    { Assign(Source: TPersistent) copies only when 'Source is Tmc<T>'. It must NOT reach the Assign(Imc<T>) overload
      through Supports(Source, Imc<T>, I): TMicObjectBase (ORM3 COMMON/uMicObjectBase.pas) counts references from 0, so the
      temporary interface of an object held only by an object reference goes 0 -> 1 -> 0 and frees it. }
    PasObject.Add(Format('procedure Tmc%s.Assign(Source: TPersistent);', [TableId]));
    PasObject.Add('begin');
    PasObject.Add(Format('  if Source is not Tmc%s then', [TableId]));
    PasObject.Add('    inherited');
    PasObject.Add('  else'       );
    PasObject.Add('  begin'      );

    PasObject.Add('{$REGION ''DB-RAD 4''}');
    SectionCode.Clear;
    GenerateSection4(SectionCode);
    PasObject.AddStrings(SectionCode                );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 4''}');

    PasObject.Add('    end;');

    PasObject.Add(' '   );
    PasObject.Add('end;');
    PasObject.Add(' '   );

    PasObject.Add(Format('procedure Tmc%s.Initialize;', [TableId]));
    PasObject.Add('begin');

    PasObject.Add('{$REGION ''DB-RAD 3''}');
    SectionCode.Clear;
    GenerateSection3(SectionCode);
    PasObject.AddStrings(SectionCode                );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 3''}');

    PasObject.Add(' '   );
    PasObject.Add('end;');
    PasObject.Add(' '   );
    PasObject.Add(Format('function Tmc%s.__GetClassName: string;', [TableId]));
    PasObject.Add('begin');
    PasObject.Add(Format('  result:= ''Tmc%s'';', [TableId]));
    PasObject.Add('end;');
    PasObject.Add(' '   );

    PasObject.Add(' ');
    PasObject.Add(' ');

    PasObject.Add(' ');

    PasObject.Add(Format('function Tmc%s.Writer(AStream:TABZMemoryStream): boolean;', [TableId]));
    PasObject.Add('begin'                  );
    PasObject.Add('  Result:= True;'       );
    PasObject.Add('{$REGION ''DB-RAD 10''}');
    SectionCode.Clear;
    GenerateSection10(SectionCode);
    PasObject.AddStrings(SectionCode                 );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 10''}');
    PasObject.Add       (' '                         );
    PasObject.Add       ('end;'                      );
    PasObject.Add       (' '                         );

    PasObject.Add(Format('function Tmc%s.Reader(AStream:TABZMemoryStream): boolean;', [TableId]));
    PasObject.Add('begin'                  );
    PasObject.Add('  Result:= True;'       );
    PasObject.Add('{$REGION ''DB-RAD 11''}');
    SectionCode.Clear;
    GenerateSection11(SectionCode);
    PasObject.AddStrings(SectionCode                 );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 11''}');
    PasObject.Add       (' '                         );
    PasObject.Add       ('end;'                      );
    PasObject.Add       (' '                         );
    PasObject.Add(Format('procedure Tmc%s.Assign(const Value: Imc%s);', [TableId, TableId]));
    PasObject.Add('begin');

    PasObject.Add('{$REGION ''DB-RAD 5''}');
    SectionCode.Clear;
    GenerateSection5(SectionCode);
    PasObject.AddStrings(SectionCode                );
    PasObject.Add       ('{$ENDREGION ''DB-RAD 5''}');

    PasObject.Add(' '   );
    PasObject.Add('end;');
    PasObject.Add(' '   );

    if TableId = 'FIB_FIELDS_INFO' then
    begin
      PasObject.Add(Format('function Tmc%s.GetCurrentFieldName: string;', [TableId]));
      PasObject.Add('begin                                                                                                             ');
      PasObject.Add('  Result:= fFIELD_NAME.Replace(''$'', ''_'');                                                                     ');
      PasObject.Add('end;                                                                                                              ');
    end;
    if TableId = 'FIB_FIELDS_INFO' then
    begin
      PasObject.Add(Format('function Tmc%s.Setup(const ATable, AField: string): Imc%s;            ', [TableId, TableId]));
      PasObject.Add('begin                                                                                           ');
      PasObject.Add('  Self.TABLE_NAME:= ATable;                                                                     ');
      PasObject.Add('  Self.FIELD_NAME:= AField;                                                                     ');
      PasObject.Add('  Result         := Self;                                                                       ');
      PasObject.Add('end;                                                                                            ');
      PasObject.Add('                                                                                                ');
    end;
    PasObject.Add('end.                     ');
    ApplyParamNames(PasObject);
    MarkWideDataClass(PasObject, 'Tmc' + TableId);
    CommentRegionOnlySections(PasObject);
    FinishUses(PasObject);
    EscapeKeywords(InterfaceObject);
    FinishUses(InterfaceObject);
  finally
    Units.Free;
    SectionCode.Free;
  end; // try
end; // procedure

procedure TOrmGenerator.GenerateSection1(SectionCode: TStringList);
var
  CurField: TOrmField;
begin
  for CurField in FFieldList do
  begin
    if CurField.ISENUM then
      SectionCode.Add(Format('    f%s: %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), CurField.ENUMTYPE.PadRight(PAD_TYPE)]))
    else
      SectionCode.Add(Format('    f%s: %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), CurField.VAR_TYPE.PadRight(PAD_TYPE)]));
  end;
end;

{ 1.67 ORM167 (ORMGEN7): the identifier part of the DefineProperties handlers Read<X>Byte / Write<X>Byte of an
  enumeration column -- the column name without '_' (method-pascalcase), unless another column of the list drops to
  the same name; the stream property keeps the column name ('<column>Byte', the Component wire form) }
function EnumHandlerIdent(pFields: TObjectList<TOrmField>; pField: TOrmField): string;
var
  F: TOrmField;
begin
  Result:= pField.GetCurrentFieldName.Replace('_', '');
  for F in pFields do
    if (F <> pField) and SameText(F.GetCurrentFieldName.Replace('_', ''), Result) then
      Exit(pField.GetCurrentFieldName);
end;

procedure TOrmGenerator.GenerateSection16(pCode: TStringList);var
  CurField: TOrmField;
begin
  if not HasHandStreamed(FFieldList) then
    Exit;
  pCode.Add('     procedure DefineProperties(pFiler: TFiler); override;');
  for CurField in FFieldList do
    if CurField.ISENUM then
    begin
      pCode.Add(Format('     procedure Read%sByte(pReader: TReader);', [EnumHandlerIdent(FFieldList, CurField)]));
      pCode.Add(Format('     procedure Write%sByte(pWriter: TWriter);', [EnumHandlerIdent(FFieldList, CurField)]));
    end
    else if IsDataColumn(CurField) then
    begin
      pCode.Add(Format('     procedure Read%sData(pStream: TStream);', [EnumHandlerIdent(FFieldList, CurField)]));
      pCode.Add(Format('     procedure Write%sData(pStream: TStream);', [EnumHandlerIdent(FFieldList, CurField)]));
    end;
end;

procedure TOrmGenerator.GenerateSection17(pCode: TStringList);
var
  CurField: TOrmField;
  ClassName0, Name: string;
begin
  if not HasHandStreamed(FFieldList) then
    Exit;
  ClassName0:= 'Tmc' + GetFieldName(FLoadedTable);
  pCode.Add(Format('procedure %s.DefineProperties(pFiler: TFiler);', [ClassName0]));
  pCode.Add('begin');
  pCode.Add('  inherited DefineProperties(pFiler);');
  for CurField in FFieldList do
    if CurField.ISENUM then
    begin
      Name:= CurField.GetCurrentFieldName;
      pCode.Add(Format('  pFiler.DefineProperty(''%sByte'', Read%1:sByte, Write%1:sByte, True);', [Name, EnumHandlerIdent(FFieldList, CurField)]));
    end
    else if IsDataColumn(CurField) then
    begin
      { 1.67 L2C T-12 (rtti-unavailable): TWriter.WriteComponent skips a published record property, so its value is
        lost from a component stream; it travels as the record's bytes (fixed size, no locale). 2.7: so do the bytes of a
        TBytes and the content of a stream object }
      Name:= CurField.GetCurrentFieldName;
      pCode.Add(Format('  pFiler.DefineBinaryProperty(''%sData'', Read%1:sData, Write%1:sData, True);', [Name, EnumHandlerIdent(FFieldList, CurField)]));
    end;
  pCode.Add('end;');
  for CurField in FFieldList do
    if IsDataColumn(CurField) then
    begin
      Name:= CurField.GetCurrentFieldName;
      pCode.Add(' ');
      pCode.Add(Format('procedure %s.Read%sData(pStream: TStream);', [ClassName0, EnumHandlerIdent(FFieldList, CurField)]));
      pCode.Add('begin');
      { the reader hands over a stream that holds the data of this column alone }
      if SameText(CurField.VAR_TYPE, 'TBytes') then
      begin
        pCode.Add(Format('  SetLength(f%s, pStream.Size);', [Name]));
        pCode.Add(Format('  pStream.ReadBuffer(f%0:s, Length(f%0:s));', [Name]));
      end
      else if SameText(CurField.VAR_TYPE, STPicture) then
        pCode.Add(Format('  f%s.LoadFromStream(pStream);', [Name]))
      else
        pCode.Add(Format('  pStream.ReadBuffer(f%0:s, SizeOf(f%0:s));', [Name]));
      pCode.Add('end;');
      pCode.Add(' ');
      pCode.Add(Format('procedure %s.Write%sData(pStream: TStream);', [ClassName0, EnumHandlerIdent(FFieldList, CurField)]));
      pCode.Add('begin');
      if SameText(CurField.VAR_TYPE, 'TBytes') then
        pCode.Add(Format('  pStream.WriteBuffer(f%0:s, Length(f%0:s));', [Name]))
      else if SameText(CurField.VAR_TYPE, STPicture) then
        pCode.Add(Format('  f%s.SaveToStream(pStream);', [Name]))
      else
        pCode.Add(Format('  pStream.WriteBuffer(f%0:s, SizeOf(f%0:s));', [Name]));
      pCode.Add('end;');
    end
    else if CurField.ISENUM then
    begin
      Name:= CurField.GetCurrentFieldName;
      pCode.Add(' ');
      pCode.Add(Format('procedure %s.Read%sByte(pReader: TReader);', [ClassName0, EnumHandlerIdent(FFieldList, CurField)]));
      pCode.Add('begin');
      pCode.Add(Format('  f%s:= %s.FromByte(Byte(pReader.ReadInteger));', [Name, CurField.ENUMTYPE]));
      pCode.Add('end;');
      pCode.Add(' ');
      pCode.Add(Format('procedure %s.Write%sByte(pWriter: TWriter);', [ClassName0, EnumHandlerIdent(FFieldList, CurField)]));
      pCode.Add('begin');
      pCode.Add(Format('  pWriter.WriteInteger(f%s.ToByte);', [Name]));
      pCode.Add('end;');
    end;
end;

function TOrmGenerator.BinFields: TArray<TOrmBinField>;
var
  CurField: TOrmField;
  Bin: TOrmBinField;
begin
  Result:= nil;
  for CurField in FFieldList do
  begin
    Bin.Name:= CurField.GetCurrentFieldName;
    Bin.VarType:= CurField.VAR_TYPE;
    Bin.Kind:= OrmBinKind(CurField.VAR_TYPE, CurField.ISENUM);
    Bin.EnumType:= if Bin.Kind = obkEnumByte then CurField.ENUMTYPE else '';
    Bin.Column:= CurField.FIELD_NAME;
    Bin.Key:= FKeyFields.IndexOf(CurField.FIELD_NAME) >= 0;
    Bin.NotNull:= CurField.NotNull;
    Bin.MemberBytes:= if Bin.Kind = obkEnumByte then ExplicitEnumBytes(CurField.ENUMTYPE) else '';
    Bin.StoredName:= CurField.StoredName;
    Bin.SameRef:= CurField.Bind.SameRef;
    Result:= Result + [Bin];
  end;
end;

class procedure TOrmGenerator.GenerateSection18(pCode: TStringList);
begin
  pCode.Add('     procedure BinWrite(AWriter: TMicBinaryWriter); override;');
  pCode.Add('     procedure BinRead(AReader: TMicBinaryReader); override;');
end;

procedure TOrmGenerator.GenerateSection19(pCode: TStringList);
var
  Fields: TArray<TOrmBinField>;
  Bin: TOrmBinField;
  ClassName0: string;
  Pad: Integer;
begin
  Fields:= BinFields;
  ClassName0:= 'Tmc' + GetFieldName(FLoadedTable);
  pCode.Add(Format('procedure %s.BinWrite(AWriter: TMicBinaryWriter);', [ClassName0]));
  pCode.Add('begin');
  { a table without a stored column (only calculated ones) streams nothing -- said, so the body is not an empty stub }
  if Fields = nil then
    pCode.Add('  { no stored column: nothing to write }');
  for Bin in Fields do
    pCode.Add(BinWriteLine(Bin));
  pCode.Add('end;');
  pCode.Add(' ');
  pCode.Add(Format('procedure %s.BinRead(AReader: TMicBinaryReader);', [ClassName0]));
  pCode.Add('begin');
  if Fields = nil then
    pCode.Add('  { no stored column: nothing to read }');
  { the assigned names line up on ':=', as in the hand prototype of ORM3 uFOLDERS }
  Pad:= 0;
  for Bin in Fields do
    if BinReadAssigns(Bin) and (Length(Bin.Name) > Pad) then
      Pad:= Length(Bin.Name);
  for Bin in Fields do
    if Bin.MemberBytes <> '' then
      { 2.5 ORMENUMTYPED25: an explicit-ordinal enumeration has no RTTI (ReadEnumByte raises): its byte is checked against
        the members, then FromByte }
      AddCheckedEnumRead(pCode, '  ', Bin.Column, 'AReader.ReadByte', 'f' + Bin.Name.PadRight(Pad), Bin.EnumType)
    else
      pCode.Add(BinReadLine(Bin, Pad));
  pCode.Add('end;');
end;

procedure TOrmGenerator.GenerateSection10(SectionCode: TStringList);
var
  CurField: TOrmField;
  S       : string;
begin
  for CurField in FFieldList do
  begin
    S:= CurField.VAR_TYPE.ToLower;
    if CurField.VAR_TYPE = STPicture then
    begin
      SectionCode.Add(Format('  Result:= Result and AStream.WriteStream(''%s'', f%s, f%s.Size);',
          [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName, CurField.GetCurrentFieldName]));
    end
    else if CurField.ISENUM then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s.ToByte);', [CurField.GetCurrentFieldName]))
    else if S = 'boolean' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'int64' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'integer' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'smallint' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'string' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tdate' then
    begin
      { 1.66 ORMT2-C: TDate / TTime are types of their own; StreamOut(.., fX) is ambiguous between the Double and TDateTime
        overloads (E2251, as WriteB of MStreams was) -- the cast picks TDateTime, the 8 bytes stay the same }
      SectionCode.Add(Format('  StreamOut(Result, AStream, TDateTime(f%s));', [CurField.GetCurrentFieldName]));
    end
    else if S = 'tdatetime' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tpicture' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'ttime' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, TDateTime(f%s));', [CurField.GetCurrentFieldName]))
    else if S = 'tsqltimestampoffset' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tsqltimestamp' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'double' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tstringlist' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'byte' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tbytes' then
    begin
      { 1.65 ORMT-A2 (A7 = H7): the count first, then the bytes (MStreams writes none and fails for an empty array) }
      SectionCode.Add(Format('  StreamOut(Result, AStream, Integer(Length(f%s)));', [CurField.GetCurrentFieldName]));
      SectionCode.Add(Format('  if Length(f%s) > 0 then', [CurField.GetCurrentFieldName]));
      SectionCode.Add(Format('    StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]));
    end
    else if S = 'tbcd' then
      SectionCode.Add(Format('  StreamOut(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else
      SectionCode.Add(Format('  UNKNOWN TYPE ''%s'', f%s : TYPE:<%s>);', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName, S]));
  end; // for
end; // procedure

procedure TOrmGenerator.GenerateSection11(SectionCode: TStringList);
var
  CurField: TOrmField;
  S       : string;
begin
  { locals of this region only; names an existing unit's old 'StreamSize' / 'ByteTemp' block does not use }
  if HasVarType(FFieldList, STPicture) then
    SectionCode.Add('  var StreamLen: Integer;');
  if HasEnum(FFieldList) then
    SectionCode.Add('  var EnumByte: Byte;');
  for CurField in FFieldList do
    if SameText(CurField.VAR_TYPE, 'TBytes') then
      SectionCode.Add(Format('  var %sLen: Integer;', [CurField.GetCurrentFieldName]));
  for CurField in FFieldList do
  begin
    S:= CurField.VAR_TYPE.ToLower;
    if CurField.VAR_TYPE = STPicture then
      SectionCode.Add(Format('  Result:= Result and AStream.ReadStream(''%s'', f%s, StreamLen);', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName]))
    else if CurField.ISENUM then
    begin
      { 1.65 ORMT-A2 (A11 = M3): into the FIELD (no Modified), and only a byte that was read }
      SectionCode.Add('  StreamIn(Result, AStream, EnumByte);');
      SectionCode.Add('  if Result then');
      SectionCode.Add(Format('    f%s:= %s.FromByte(EnumByte);', [CurField.GetCurrentFieldName, CurField.ENUMTYPE]));
    end
    else if S = 'boolean' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'int64' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'integer' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'smallint' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'string' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tdate' then
    begin
      { 1.66 ORMT2-C: a var TDate / TTime matches no StreamIn overload (E2250, as Read of MStreams did): read through a TDateTime cast }
      SectionCode.Add(Format('  StreamIn(Result, AStream, TDateTime(f%s));', [CurField.GetCurrentFieldName]));
    end
    else if S = 'tdatetime' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tpicture' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'ttime' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, TDateTime(f%s));', [CurField.GetCurrentFieldName]))
    else if S = 'tsqltimestampoffset' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tsqltimestamp' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'double' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tstringlist' then
    begin
      { 1.65 ORMT-A2 (A10 = H3): MStreams creates a new list into its var parameter -- read into a temporary, keep
        the own list }
      SectionCode.Add(Format('  var L%s: TStringList:= nil;', [CurField.GetCurrentFieldName]));
      SectionCode.Add('  try');
      SectionCode.Add(Format('    StreamIn(Result, AStream, L%s);', [CurField.GetCurrentFieldName]));
      SectionCode.Add('    if Result then');
      SectionCode.Add(Format('      f%s.Assign(L%s);', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName]));
      SectionCode.Add('  finally');
      SectionCode.Add(Format('    L%s.Free;', [CurField.GetCurrentFieldName]));
      SectionCode.Add('  end;');
    end
    else if S = 'byte' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else if S = 'tbytes' then
    begin
      { 1.65 ORMT-A2 (A7 = H7): the count region 10 wrote, then that many bytes }
      SectionCode.Add(Format('  StreamIn(Result, AStream, %sLen);', [CurField.GetCurrentFieldName]));
      SectionCode.Add(Format('  if Result and (%sLen > 0) then', [CurField.GetCurrentFieldName]));
      SectionCode.Add(Format('    Result:= AStream.Read(f%s, %sLen)', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName]));
      SectionCode.Add('  else if Result then');
      SectionCode.Add(Format('    f%s:= nil;', [CurField.GetCurrentFieldName]));
    end
    else if S = 'tbcd' then
      SectionCode.Add(Format('  StreamIn(Result, AStream, f%s);', [CurField.GetCurrentFieldName]))
    else
      SectionCode.Add(Format('  UNKNOWN TYPE ''%s'', f%s : TYPE:<%s>);', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName, S]));
  end; // for
end; // procedure

procedure TOrmGenerator.GenerateSection14(SectionCode: TStringList);
var
  CurField: TOrmField;
begin
  for CurField in FFieldList do
  begin
    if IsVarTypeCreatable(CurField.VAR_TYPE) then
      SectionCode.Add(Format('  f%s:= %s.Create;', [CurField.GetCurrentFieldName, CurField.VAR_TYPE]));
  end;
end;

procedure TOrmGenerator.GenerateSection15(SectionCode: TStringList);
var
  CurField: TOrmField;
begin
  for CurField in FFieldList do
  begin
    if IsVarTypeCreatable(CurField.VAR_TYPE) then
      SectionCode.Add(Format('  f%s.Free;', [CurField.GetCurrentFieldName]));
  end;
end;

const
  KEY_TEXT = 'string';

{ 2.12: the type a key column has as a parameter of BuildKeyPayload and Delete; KEY_TEXT = the value goes there as a text (KeyArgument).
  One place, so the format of the key text always fits the parameter }
function KeyParamType(pField: TOrmField): string;
begin
  if MatchText(pField.FIELD_AS_TYPE, ['AsInteger', 'AsSmallInt']) then
    Exit('Integer');
  if SameText(pField.FIELD_AS_TYPE, 'AsLargeInt') then
    Exit('Int64');
  Result:= if pField.ISENUM or SameText(pField.VAR_TYPE, 'Byte') then 'Byte' else KEY_TEXT;
end;

function KeyFormat(const pParamType: string): string;
begin
  Result:= if pParamType = KEY_TEXT then '%s' else '%d';
end;

procedure TOrmGenerator.GenerateCLSectionKEY(SectionCode: TStringList; const TableName0: string);
var
  I         : Integer;
  CurField  : TOrmField;
  TableId : string;
  FmtParts  : string;
  ArgParts  : string;
  FmtSpec   : string;
  ArgExpr   : string;
  FieldN    : string;
begin
  TableId:= OrmIdentifier(TableName0);
  FmtParts:= '';
  ArgParts:= '';
  for I:= 0 to FKeyFields.Count - 1 do
  begin
    CurField:= LocateField (FKeyFields[I]);
    FieldN  := FieldIdent(FKeyFields[I]);
    if I > 0 then
    begin
      FmtParts:= FmtParts + '|';  // dl:ok concat-in-loop@15c6 -- REVIEWED 2026-11-17 v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
      ArgParts:= ArgParts + ', ';  // dl:ok concat-in-loop@78b6 -- REVIEWED 2026-11-17 v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
    end;
    FmtSpec:= KeyFormat(KeyParamType(CurField));
    ArgExpr:= 'A' + FieldN;
    FmtParts:= FmtParts + FieldN + '=' + FmtSpec;
    ArgParts:= ArgParts + ArgExpr;  // dl:ok concat-in-loop@9a23 -- REVIEWED 2026-11-17 v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
  end; // for
  SectionCode.Add('  Result := TEncoding.UTF8.GetBytes(');
  { 1.67 ORM167 (ORMGEN7): a table without a key formats nothing (format-string-not-formatted) }
  if ArgParts = '' then
    SectionCode.Add(Format('    ''TABLE=%s|'');', [TableId]))
  else
    SectionCode.Add(Format('    Format(''TABLE=%s|%s'', [%s]));', [TableId, FmtParts, ArgParts]));
end; // procedure

{ v158 ORMGEN S3 (too-many-exit-points): the key checks of a _CLIENT Load / Save / Delete in one
  chain and ONE Exit, whatever the number of key columns; the log line names the first key that is
  not set, as the TableTools form (one Exit per key) did. pRef prefixes the column: 'Obj.' or 'A'. }
procedure TOrmGenerator.EmitClientKeyChecks(pCode: TStringList; const pTableId, pMethod, pRef: string);
var
  CurField: TOrmField;
  FieldN, AsType, Cond, Msg: string;
  First: Boolean;
  Target: string;
begin
  { v159 ORMGEN2 S4: in a thin _CLIENT unit CL-LOAD is the body of KeyError (Result = the message) and CL-DEL
    fills Missing for DeleteByKey; the base class logs and leaves }
  Target:= if pMethod = 'Delete' then 'Missing' else 'Result';
  if FThin then
    pCode.Add(if Target = 'Result' then '  Result := '''';' else '  var Missing: string := '''';');
  First:= True;
  for var LItem in FKeyFields do
  begin
    CurField:= LocateField(LItem);
    FieldN:= FieldIdent(LItem);
    AsType:= CurField.FIELD_AS_TYPE.ToLower;
    if MatchText(AsType, ['asinteger', 'assmallint', 'aslargeint']) then
    begin
      Cond:= Format('%s%s <= 0', [pRef, FieldN]);
      Msg:= FieldN + ' must be > 0';
      { 2.12: the server draws the key of a new row }
      if FNewKey and (pMethod = 'Save') and (CurField = NewKeyField) then
      begin
        Cond:= Format('%s%s < 0', [pRef, FieldN]);
        Msg:= Msg + ', or 0 for a new row';
      end;
    end
    else if MatchText(AsType, ['asstring', 'aswidestring']) then
    begin
      Cond:= Format('Trim(%s%s) = ''''', [pRef, FieldN]);
      Msg:= FieldN + ' must not be empty';
    end
    else
      Continue;
    if First and not FThin then
      pCode.Add('  var KeyError: string := '''';');
    pCode.Add(Format('  %sif %s then %s := ''%s''', [if First then '' else 'else ', Cond, if FThin then Target else 'KeyError', Msg]));
    First:= False;
    { 2.11: the server ends a value of the key text at the separator, so such a key would name another row }
    if MatchText(AsType, ['asstring', 'aswidestring']) and (pMethod <> 'Save') then
      pCode.Add(Format('  else if %s%s.Contains(''|'') then %s := ''%s must not contain |''', [pRef, FieldN, if FThin then Target else 'KeyError', FieldN]));
  end;
  if First then
    Exit;
  pCode[pCode.Count - 1]:= pCode[pCode.Count - 1] + ';';
  if FThin then
    Exit;
  pCode.Add('  if KeyError <> '''' then');
  pCode.Add('  begin');
  pCode.Add(Format('    Log(mtError, ''%s.%s: '' + KeyError);', [pTableId, pMethod]));
  pCode.Add('    Exit;');
  pCode.Add('  end;');
end;

procedure TOrmGenerator.GenerateCLSectionLOAD(SectionCode: TStringList; const TableName0: string);
begin
  EmitClientKeyChecks(SectionCode, OrmIdentifier(TableName0), 'Load', 'Obj.');
end; // procedure

procedure TOrmGenerator.GenerateCLSectionSAVE(SectionCode: TStringList; const TableName0: string);
begin
  EmitClientKeyChecks(SectionCode, OrmIdentifier(TableName0), 'Save', 'Obj.');
end; // procedure

function TOrmGenerator.NewKeyField: TOrmField;
begin
  Result:= nil;
  for var I: Integer:= 0 to FKeyFields.Count - 1 do
  begin
    var Field: TOrmField:= LocateField(FKeyFields[I]);
    if (FKeyGens[I] = '') and not Field.Identity then
      Continue;
    { two drawn keys: the reply has room for one }
    if Assigned(Result) or not MatchText(Field.VAR_TYPE, ['Integer', 'SmallInt', 'Int64']) then
      Exit(nil);
    Result:= Field;
  end;
end;

{ 2.12: a unit whose table has no drawn key any more keeps the region, empty }
procedure TOrmGenerator.GenerateCLSectionNEWKEY(pCode: TStrings);
begin
  var Field: TOrmField:= NewKeyField;
  if Field = nil then
    Exit;
  var Name: string:= Field.GetCurrentFieldName;
  var Value: string:= if FThin then 'pKey' else 'NewKey';
  if not SameText(Field.VAR_TYPE, 'Int64') then
    Value:= Format('%s(%s)', [Field.VAR_TYPE, Value]);
  if FThin then
  begin
    pCode.Add(Format('  Obj.%s:= %s;', [Name, Value]));
    Exit;
  end;
  pCode.Add('  { a new row: the answer is its key, an Int64 like that of cmdNextID }');
  pCode.Add(Format('  if Obj.%s = 0 then', [Name]));
  pCode.Add('  begin');
  pCode.Add('    var NewKey: Int64:= 0;');
  pCode.Add('    if Length(RspPayload) = SizeOf(NewKey) then');
  pCode.Add('      Move(RspPayload[0], NewKey, SizeOf(NewKey));');
  pCode.Add('    if NewKey <= 0 then');
  pCode.Add('    begin');
  pCode.Add(Format('      Log(mtError, ''%s.Save: the row is stored, but the server did not send its key (it is older than this client); do not save it again'');',
    [OrmIdentifier(FLoadedTable)]));
  pCode.Add('      Exit;');
  pCode.Add('    end;');
  pCode.Add(Format('    Obj.%s:= %s;', [Name, Value]));
  pCode.Add('  end;');
end;

{ 2.12: pText with the places for the key of the reply when the run wants them, the unit is a _CLIENT unit and the server draws its key.
  A unit that cannot take them stays as it is and FStreamNotes says why }
function TOrmGenerator.InsertNewKey(const pText: string): string;
begin
  Result:= pText;
  if not FNewKeyWanted or (NewKeyField = nil) or not TRegEx.IsMatch(CodeOnly(pText), '(?i)\bTDataService_\w+_CLIENT\s*=\s*class\b') or
    TRegEx.IsMatch(pText, '(?i)\{\$REGION\s+''(?:DB-RAD|DLFR)\s+' + ORM_NEW_KEY_REGION + '\b') then
    Exit;
  var Problem: string:= FNewKeyRefusal;
  if Problem = '' then
    Problem:= if FThin then OrmAddNewKeyMethods(pText, Result) else OrmAddNewKeyRegion(pText, Result);
  if Problem <> '' then
    FStreamNotes:= FStreamNotes + ['REFUSED --new-key-reply, Save still needs a key: ' + Problem];
end;

procedure TOrmGenerator.GenerateCLSectionDEL(SectionCode: TStringList; const TableName0: string);
begin
  EmitClientKeyChecks(SectionCode, OrmIdentifier(TableName0), 'Delete', 'A');
end; // procedure

procedure TOrmGenerator.GenerateCLSectionNEXTID(SectionCode: TStringList; const TableName0: string; HasGenerator: Boolean; const GenName: string);
var
  TableId: string;
begin
  TableId:= OrmIdentifier(TableName0);
  if HasGenerator and FThin then
    { v159 ORMGEN2 S4: the base class owns the pipe round trip }
    SectionCode.Add(Format('  Result := RequestNextID(''%s'');', [GenName]))
  else if HasGenerator then
  begin
    SectionCode.Add('  var Payload, RspPayload: TBytes;' );
    SectionCode.Add('  var RspHdr: TPipeMessageHeader;'  );
    SectionCode.Add('  var GLE: DWORD;'                  );
    SectionCode.Add('  Result := 0;'                     );
    SectionCode.Add('  if not FConnection.Connected then');
    SectionCode.Add('  begin'                            );
    SectionCode.Add(Format('    Log(mtError, ''%s.NextID: pipe not connected'');', [TableId]));
    SectionCode.Add('    Exit;');
    SectionCode.Add('  end;'   );
    SectionCode.Add(Format('  Payload := TEncoding.UTF8.GetBytes(''GEN=%s'');', [GenName]));
    SectionCode.Add('  GLE     := FConnection.ExecuteCommand(cmdNextID, Payload, RspHdr, RspPayload);');
    SectionCode.Add('  if GLE <> ERROR_SUCCESS then'                                                  );
    SectionCode.Add('  begin'                                                                         );
    SectionCode.Add(Format('    Log(mtError, Format(''%s.NextID: pipe error %%d - %%s'', [GLE, SysErrorMessage(GLE)]));', [TableId]));
    SectionCode.Add('    Exit;'                                                                      );
    SectionCode.Add('  end;'                                                                         );
    SectionCode.Add('  if (TCommandID(RspHdr.CommandID) = rspData) and (Length(RspPayload) = SizeOf(Result)) then');
    SectionCode.Add('    Move(RspPayload[0], Result, SizeOf(Result))'                                );
    SectionCode.Add('  else'                                                                         );
    SectionCode.Add(Format('    Log(mtError, ''%s.NextID: unexpected server response'');', [TableId]));
  end // if
  else
  begin
    SectionCode.Add(Format('  // %s uses a composite key without a Firebird generator.', [TableId]));
    SectionCode.Add('  // Assign key fields manually before calling Save.');
    SectionCode.Add('  Result := 0;'                                      );
    SectionCode.Add(Format('  Log(mtWarning, ''%s.NextID: no generator - returning 0. Assign key fields manually.'');', [TableId]));
  end;
end; // procedure

{ v159 ORMGEN2 S4: the column reads of region 8 (fat: inside try .. finally; thin: ReadRow) }
procedure TOrmGenerator.EmitRowReads(pCode: TStringList);
var
  CurField: TOrmField;
  I: Integer;
begin
  I:= 0;
  for CurField in FFieldList do
  begin
    if CurField.VAR_TYPE = STPicture then
    begin
      { SaveToStream writes over the start of the stream: the rest of a longer old value would stay }
      pCode.Add(Format('      Obj.%s.Size:= 0;', [CurField.GetCurrentFieldName]));
      pCode.Add(Format('      TBlobField(QRYLoad.Fields[%d]).SaveToStream(Obj.%s);', [I, CurField.GetCurrentFieldName]));
      pCode.Add(Format('      Obj.%s.Position:= 0;', [CurField.GetCurrentFieldName]));
    end
    else if CurField.ISENUM then
    begin
      if (CurField.FIELD_AS_TYPE.ToLower = 'asbyte') and (ExplicitEnumBytes(CurField.ENUMTYPE) <> '') then
        { 2.5 ORMENUMTYPED25: a byte that is no member of an explicit-ordinal enumeration is an error naming the column }
        AddCheckedEnumRead(pCode, '     ', CurField.FIELD_NAME, Format('Get1Byte(QRYLoad.Fields[%d])', [I]),
          'Obj.' + CurField.GetCurrentFieldName, CurField.ENUMTYPE)
      else if CurField.FIELD_AS_TYPE.ToLower = 'asbyte' then
        pCode.Add(Format('     Obj.%s:= %s.FromByte(Get1Byte(QRYLoad.Fields[%d]));', [CurField.GetCurrentFieldName, CurField.ENUMTYPE, I]))
      else
        pCode.Add(Format('     Obj.%s:= %s.FromInteger(QRYLoad.Fields[%d].AsInteger);', [CurField.GetCurrentFieldName, CurField.ENUMTYPE, I]))
    end
    else if CurField.VAR_TYPE.ToUpper = 'BYTE' then
      pCode.Add(Format('      Obj.%s:= Get1Byte(QRYLoad.Fields[%d]);', [CurField.StoredName, I]))
    else if CurField.VAR_TYPE.ToUpper = 'TBYTES' then
      pCode.Add(Format('      Obj.%s:= GetBytes(QRYLoad.Fields[%d]);', [CurField.GetCurrentFieldName, I]))
    else if CurField.VAR_TYPE.ToUpper = 'TSTRINGLIST' then
      pCode.Add(Format('      Obj.%s.Text:= QRYLoad.Fields[%d].AsString;', [CurField.GetCurrentFieldName, I]))
    else if CurField.VAR_TYPE.ToUpper = 'TPICTURE' then
      pCode.Add(Format('     LoadImageField(QRYLoad, QRYLoad.Fields[%d], Obj.%s);', [I, CurField.GetCurrentFieldName]))
    else if CurField.IsOctetsText then
      { 2.6 ORMSAVE26: .AsString of a bytes field reads two bytes as one character. FireDAC cuts the zero bytes Firebird fills
        a CHAR with, except in a CHAR(8) (it could be RDB$DB_KEY) }
      pCode.Add(Format('      Obj.%s:= string(QRYLoad.Fields[%d].AsAnsiString)%s ;', [CurField.StoredName, I,
        if FbIsVarying(CurField.FbType) then '' else '.TrimRight([#0])']))
    else if CurField.IsDecFloatBcd then
      pCode.Add(Format('      Obj.%s:= DecFloatToBcd(QRYLoad.Fields[%d]) ;', [CurField.StoredName, I]))
    else
      pCode.Add(Format('      Obj.%s:= QRYLoad.Fields[%d].%s ;', [CurField.StoredName, I, CurField.FIELD_AS_TYPE]));
    Inc(I);
  end; // for
end;

{ 1.65 ORMT-A1 (E2b): the helper call that turns an enumeration into its stored value. A byte column (FIELD_AS_TYPE
  AsByte, D_BYTETAG) takes ToByte; any other (SMALLINT / INTEGER) takes ToInteger -- the mirror of the FromByte /
  FromInteger the row read (EmitRowReads) uses, so a legacy negative code (two's complement in ToByte) round-trips. }
function EnumToStored(pField: TOrmField): string;
begin
  Result:= if SameText(pField.FIELD_AS_TYPE, 'AsByte') then '.ToByte' else '.ToInteger';
end;

{ 2.5 ORMDATESAVE25 / ORMBLOBSAVE25: the TFDParam property that takes the value of a column. The query is prepared before it is
  bound, so FireDAC has typed the parameter (ftDate, ftSmallInt, ftWideMemo ..); a setter that gives it another type makes
  FireDAC refuse the Save (-338). .Value keeps the prepared type. 2.20: a double set by hand for an INTEGER does not compile as .AsInteger. }
function ParamAccessor(pField: TOrmField): string;
begin
  Result:= if FbAccessorRetypes(pField.FbType, pField.FIELD_AS_TYPE) or pField.IsOctetsText
    or SameText(pField.VAR_TYPE, 'double') and MatchText(pField.FIELD_AS_TYPE, ['AsInteger', 'AsLargeInt']) then 'Value' else pField.FIELD_AS_TYPE;
end;

{ The line before a SMALLINT parameter is set: FireDAC cuts a number .Value gives it to 16 bits without an error, so Save would
  store another number and Load read another row. System.Error raises ERangeError and needs no uses entry (a thin unit does
  not use System.SysUtils). 2.6 ORMSAVE26: the same for text in OCTETS, where FireDAC stores '?' or a similar letter for a
  character the ANSI code page does not have (since 2.11 CheckAnsi, which names the column). No line for a column of another type.
  2.20: an Int64 set by hand for a SMALLINT or INTEGER, an integer for a BIGINT needs none; a double is no ordinal to cast. }
procedure AddRangeCheck(pCode: TStringList; pField: TOrmField; const pIndent, pName: string);
const
  FB_SMALLINT = 7;
  FB_INTEGER = 8;
begin
  if (pField.FbType = FB_SMALLINT) and MatchText(pField.FIELD_AS_TYPE, ['AsInteger', 'AsLargeInt']) and not SameText(pField.VAR_TYPE, 'double') then
    pCode.Add(Format('%0:sif SmallInt(Obj.%1:s) <> Obj.%1:s then System.Error(reRangeError);', [pIndent, pName]))
  else if (pField.FbType = FB_INTEGER) and SameText(pField.VAR_TYPE, 'Int64') then
    pCode.Add(Format('%0:sif Integer(Obj.%1:s) <> Obj.%1:s then System.Error(reRangeError);', [pIndent, pName]))
  else if pField.IsOctetsText then
    pCode.Add(Format('%0:sCheckAnsi(Obj.%1:s, ''%1:s'');', [pIndent, pName]));
end;

{ 2.6 ORMSAVE26: the statement that binds a TBytes column. The project's SetBytes makes the parameter ftBytes and fills it up to
  the column size, right for BINARY(n); FireDAC typed the one of a VARBINARY(n) ftVarBytes (-338) and .Value keeps that. 2.20: the
  parameter of a BLOB has no size, SetBytes refused every value; .Value keeps its type too. }
function BindByteArray(pField: TOrmField; const pParam, pName: string): string;
begin
  Result:= if pField.Octets and FbIsVarying(pField.FbType) or FbIsBlob(pField.FbType) then Format('%s.Value:= Obj.%s ;', [pParam, pName])
    else Format('SetBytes(%s, Obj.%s);', [pParam, pName]);
end;

{ the statement that binds one byte. The project's Set1Byte makes the parameter ftBytes, right for BINARY(1); 2.9: FireDAC typed the
  one of a VARBINARY / VARCHAR in OCTETS ftVarBytes (-338) and .Value keeps that. }
function BindOneByte(pField: TOrmField; const pParam, pName: string): string;
begin
  Result:= if pField.Octets and FbIsVarying(pField.FbType) then Format('%s.Value:= TArray<Byte>.Create(Obj.%s);', [pParam, pName])
    else Format('Set1Byte(%s, Obj.%s);', [pParam, pName]);
end;

{ 2.11: the TBcd a column gets. FireDAC stores a NUMERIC that is too large with its upper bits cut off, so with another sign, and
  writes a DECFLOAT of more than 61 digits behind the end of its buffer. No check when the repository does not know the scale. }
function FittedBcd(pField: TOrmField; const pName: string): string;
begin
  Result:= 'Obj.' + pName;
  if FbIsDecFloat(pField.FbType) then
    Exit(Format('FitDec%d(%s, ''%s'')', [FbDecFloatDigits(pField.FbType), Result, pName]));
  var Largest: string:= if pField.Scale >= 0 then FbLargestNumber(pField.FbType, pField.Scale) else '';
  if Largest <> '' then
    Result:= Format('FitBcd(%s, ''%s'', ''%s'')', [Result, pName, Largest]);
end;

{ 2.6 INTORM26: the statement that binds a TBcd column. FireDAC types the parameter of a NUMERIC / DECIMAL of up to 9 digits
  ftCurrency, which .AsFMTBCD would change (-338). 2.12: one of 10 to 18 digits with 4 decimals ftBCD, the same. }
function BindBcd(pField: TOrmField; const pParam, pName: string): string;  // dl:ok data-clump@2e46 -- REVIEWED 2026-12-24 SELFLZ26: field, name and parameter of one emitted line, shared by the small emitters of this method
const
  FB_BIGINT = 16;
  BCD_SCALE = 4;
begin
  Result:= if FbAccessorRetypes(pField.FbType, 'AsFMTBCD') or ((pField.FbType = FB_BIGINT) and (pField.Scale = BCD_SCALE)) then Format('%s.Value:= VarFMTBcdCreate(%s) ;', [pParam, FittedBcd(pField, pName)])
    else Format('%s.AsFMTBCD:= %s ;', [pParam, FittedBcd(pField, pName)]);
end;

{ 2.6 INTORM26: the statement that binds a key column whose FIELD_AS_TYPE is no setter of its Delphi type: .AsBCD takes a
  Currency, .AsByte one Byte and raises on a BINARY(1) parameter. '' = the plain accessor line. }
function BindKeyByType(pField: TOrmField; const pParam, pName: string): string;
begin
  Result:= '';
  if pField.ISENUM then
    Exit;
  if SameText(pField.VAR_TYPE, 'TBcd') then
    Result:= BindBcd(pField, pParam, pName)
  else if SameText(pField.VAR_TYPE, 'Byte') then
    Result:= BindOneByte(pField, pParam, pName)
  else if SameText(pField.VAR_TYPE, 'TBytes') then
    Result:= BindByteArray(pField, pParam, pName);
end;

{ The "key column is set" test of a thin unit's CheckKeys call; '' = the column is not checked. Load (8K) checks
  Byte keys too, Save (9K) the integer and string keys only -- as the fat regions 8 / 9 do. An enumeration key is
  never checked (1.65 ORMT-A2, A16). }
function KeySetTest(pField: TOrmField; const pName: string; pForLoad: Boolean): string;
var
  AsType: string;
begin
  AsType:= pField.FIELD_AS_TYPE.ToLower;
  { 1.65 ORMT-A2 (A16 = M4): an enumeration key is never tested -- its first ordinal is a valid key }
  if pField.ISENUM then
    Result:= ''
  else if SameText(pField.VAR_TYPE, 'TBytes') then
    Result:= if pForLoad then Format('Length(Obj.%s) > 0', [pName]) else ''
  else if MatchText(AsType, ['asinteger', 'aslargeint', 'assmallint']) or (pForLoad and (AsType = 'asbyte')) then
    Result:= Format('Obj.%s > 0', [pName])
  else if MatchText(AsType, ['asstring', 'aswidestring']) then
    Result:= Format('Length(Trim(Obj.%s)) > 0', [pName])
  else
    Result:= '';
end;

function CheckKeysLine(const pNames, pTests: TArray<string>; const pWhat: string): string;
begin
  Result:= Format('  CheckKeys([%s], [%s], ''%s'');', [string.Join(', ', pNames), string.Join(', ', pTests), pWhat]);
end;

{ v159 ORMGEN2 S4: region 8K of a thin _SERVER unit (LoadKeys): the key check, then the key parameters }
procedure TOrmGenerator.GenerateSection8K(pCode: TStringList);
var
  CurField: TOrmField;
  Names, Tests: TArray<string>;
  Name, Test: string;
begin
  Names:= nil;
  Tests:= nil;
  for var Item in FKeyFields do
  begin
    Name:= FieldIdent(Item);
    Test:= KeySetTest(LocateField(Item), Name, True);
    if Test <> '' then
    begin
      Names:= Names + [QuotedStr(Name)];
      Tests:= Tests + [Test];
    end;
  end;
  pCode.Add(CheckKeysLine(Names, Tests, 'Load'));
  for var LItem in FKeyFields do
  begin
    CurField:= LocateField(LItem);
    Name:= FieldIdent(LItem);
    if CurField.ISENUM and SameText(EnumToStored(CurField), '.ToByte') then { 2.5 ORMBINDTS25: .AsByte raises on BINARY(1) }
      pCode.Add('  ' + BindOneByte(CurField, 'QRYLoad.ParamByName(''' + Name + ''')', Name + '.ToByte'))
    else if BindKeyByType(CurField, 'QRYLoad.ParamByName(''' + Name + ''')', Name) <> '' then
      pCode.Add('  ' + BindKeyByType(CurField, 'QRYLoad.ParamByName(''' + Name + ''')', Name))
    else
    begin
      if not CurField.ISENUM then
        AddRangeCheck(pCode, CurField, '  ', Name);
      pCode.Add(Format('  QRYLoad.ParamByName(''%s'').%s:= Obj.%s%s;', [Name, ParamAccessor(CurField), Name,
        if CurField.ISENUM then EnumToStored(CurField) else '']));
    end;
  end;
end;

{ v159 ORMGEN2 S4: region 9K of a thin _SERVER unit (SaveKeys): generator keys drawn, the other keys checked }
procedure TOrmGenerator.GenerateSection9K(pCode: TStringList);
var
  I: Integer;
  CurField: TOrmField;
  Names, Tests: TArray<string>;
  Test: string;
begin
  Names:= nil;
  Tests:= nil;
  for I:= 0 to FKeyFields.Count - 1 do
  begin
    CurField:= LocateField(FKeyFields[I]);
    if FKeyGens[I] <> '' then
    begin
      pCode.Add(Format('  if Obj.%s <= 0 then', [CurField.GetCurrentFieldName]));
      pCode.Add(Format('    Obj.%s:= %s;', [CurField.GetCurrentFieldName, ForProperty(CurField, DrawSequence(FKeyGens[I]))]));
      Continue;
    end;
    if CurField.Identity then
      Continue;
    Test:= KeySetTest(CurField, CurField.GetCurrentFieldName, False);
    if Test <> '' then
    begin
      Names:= Names + [QuotedStr(CurField.GetCurrentFieldName)];
      Tests:= Tests + [Test];
    end;
  end;
  { the checks first: a save that is refused draws no number }
  if Length(Names) > 0 then
    pCode.Add(CheckKeysLine(Names, Tests, 'Save'));
  EmitIdentityDraws(pCode, '  ');
  if pCode.Count = 0 then
    pCode.Add(CheckKeysLine(Names, Tests, 'Save'));
end;

function TOrmGenerator.UnitMap: TOrmUnitMap;
var
  F: TOrmField;
  TableId: string;
begin
  Result:= OrmDefaultUnitMap;
  TableId:= OrmIdentifier(FLoadedTable);
  if TableId <> '' then
  begin
    Result.AddOrSetValue('Imc' + TableId, ORM_INTF_PREFIX + TableId);
    Result.AddOrSetValue('Tmc' + TableId, ORM_PAS_PREFIX + TableId);
  end;
  for F in FFieldList do
    if F.ISENUM then
    begin
      Result.AddOrSetValue(F.ENUMTYPE, ENUM_UNIT);
      Result.AddOrSetValue(F.VAR_TYPE, ENUM_UNIT);
      Result.AddOrSetValue('@enum-helper', ENUM_UNIT);
    end;
  { 2.5 ORMENUMTYPED25: the helper of an explicit-ordinal enumeration the source has none for is the generated unit's }
  if UsesGeneratedEnumHelper then
    Result.AddOrSetValue('@enum-helper', ORM_ENUM_HELPER_UNIT);
  { 2.5 ORMBINDTS25: the opt-in timestamp binding routine lives in the unit TimeStampBind names }
  if BindRefUnit(FTimeStampBind) <> '' then
    Result.AddOrSetValue(BindRefName(FTimeStampBind), BindRefUnit(FTimeStampBind));
  { 2.6 ORMBIND26: so do the type and the routines of a domain binding }
  for var Ref: string in BoundRefs do
    Result.AddOrSetValue(BindRefName(Ref), BindRefUnit(Ref));
  for var Name: string in COLUMN_VALUE_ROUTINES do
    Result.AddOrSetValue(Name, ORM_COLUMN_VALUES_UNIT);
  if FStorageUnit <> '' then
    Result.AddOrSetValue('IThreadStorage', FStorageUnit);
  Result.AddOrSetValue(ORM_FIELD_LABEL_NAME, ORM_FIELD_LABELS_UNIT);
  Result.AddOrSetValue(ORM_FIELD_LABEL_ROUTINE, ORM_FIELD_LABELS_UNIT);
  Result.AddOrSetValue(IDENTITY_ROUTINE, ORM_NEXT_NUMBER_UNIT);
  Result.AddOrSetValue(SEQUENCE_ROUTINE, ORM_NEXT_NUMBER_UNIT);
  Result.AddOrSetValue(INTEGER_ROUTINE, ORM_NEXT_NUMBER_UNIT);
  if ofoBinaryServices in FForm then
    for var I: Integer:= 0 to High(FORM_UNITS) do
      Result.AddOrSetValue(FORM_UNITS[I, 0], FORM_UNITS[I, 1]);
end;

{ 2.7 ORMBIN27: pText in the stream form of the run. A row class loses Writer / Reader, a data service sends the binary form; what
  hand code keeps in the old form goes to FStreamNotes, the rest to FFormChanges }
procedure TOrmGenerator.ApplyForm(var pText: string);
const
  REMOVED_REGIONS: array [0 .. 1] of string = ('10', '11');
var
  Notes: TOrmFormNotes;
  ClassName0: string;
  Changed: TArray<string>;
  Drafts: TArray<TOrmRegionDraft>;
begin
  FFormChanges:= nil;
  ClassName0:= 'Tmc' + OrmIdentifier(FLoadedTable);
  { the interface unit has no stream code; the type of a stream column there is a part of its regions }
  if TRegEx.IsMatch(pText, '(?i)\bImc' + OrmIdentifier(FLoadedTable) + '\s*=\s*interface\b') then
    Exit;
  if not TRegEx.IsMatch(pText, '(?i)\b' + ClassName0 + '\s*=\s*class\b') then
  begin
    if ofoBinaryServices in FForm then
    begin
      pText:= OrmBinaryServiceText(pText, FForm, Notes);
      FFormChanges:= Notes.Done;
      FStreamNotes:= FStreamNotes + Notes.Refused;
    end;
    Exit;
  end;
  if ofoBinaryObjects not in FForm then
    Exit;
  pText:= OrmBinaryObjectText(pText, ClassName0, FKeptEdited, Notes);
  FFormChanges:= Notes.Done;
  FStreamNotes:= FStreamNotes + Notes.Refused;
  if Notes.Done = nil then
    Exit;
  { the two regions are gone: no body of theirs differs and nothing of theirs is shared with another unit }
  Changed:= nil;
  for var Entry: string in FChangedRegions do
    if not MatchText(Entry.Split([':'])[0], REMOVED_REGIONS) then
      Changed:= Changed + [Entry];
  FChangedRegions:= Changed;
  Drafts:= nil;
  for var Draft: TOrmRegionDraft in FDrafts do
    if not MatchText(Draft.Id, REMOVED_REGIONS) then
      Drafts:= Drafts + [Draft];
  FDrafts:= Drafts;
end;

{ a stream column in the binary form: the class of the RTL, whose CopyFrom takes everything when it gets no count }
function OwnStreamText(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText.Replace(STPicture, 'TMemoryStream'), '(\.CopyFrom\([\w.&]+), 0\);', '$1);');
end;

procedure TOrmGenerator.FinishUses(pUnit: TStrings);
var
  Map: TOrmUnitMap;
  Text: string;
begin
  if FForm <> [] then
  begin
    Text:= pUnit.Text;
    FStreamNotes:= nil;
    FKeptEdited:= nil;
    ApplyForm(Text);
    if FStreamNotes <> nil then
      raise EOrmGenError.CreateFmt('%s: the new unit has no binary form: %s', [FLoadedTable, FStreamNotes[0]]);
    if ofoBinaryObjects in FForm then
      Text:= OwnStreamText(Text);
    pUnit.Text:= if ofoPublicBase in FForm then OrmPublicText(Text) else Text;
  end;
  Map:= UnitMap;
  try
    pUnit.Text:= OrmComputeUses(pUnit.Text, BoundResolver(), Map);
  finally
    Map.Free;
  end;
end;

procedure TOrmGenerator.GenerateBaseUnit(pServer: Boolean; pOut: TStringList);
begin
  if pServer then
    GenerateServerBaseUnit(pOut)
  else
    GenerateClientBaseUnit(pOut, FStorageUnit <> ORM_STORAGE_UNIT);
  FinishUses(pOut);
end;

procedure TOrmGenerator.GenerateListUnit(pOut: TStringList);
begin
  GenerateListServiceUnit(pOut);
  FinishUses(pOut);
end;

{ v159 ORMGEN2 S4: a thin _SERVER unit -- the per-table overrides of TMicServerDataService, each body a region }
procedure TOrmGenerator.GenerateThinServerObject(const pTable: string; pOut: TStringList);
var
  TableId: string;
  Code: TStringList;

  procedure Method(const pHeader, pRegion: string);
  begin
    pOut.Add(Format('procedure TDataService_%s_SERVER.%s;', [TableId, pHeader]));
    pOut.Add('begin');
    pOut.Add(Format('{$REGION ''DB-RAD %s''}', [pRegion]));
    Code.Clear;
    GenerateRegion(pRegion, False, Code);
    pOut.AddStrings(Code);
    pOut.Add(Format('{$ENDREGION ''DB-RAD %s''}', [pRegion]));
    pOut.Add('end;');
    pOut.Add('');
  end;

begin
  TableId:= OrmIdentifier(pTable);
  LoadTable(pTable);
  UseFreshParamNames;
  UseFreshFieldNames;
  FThin:= True;
  Code:= TStringList.Create;
  try
    pOut.Add(Format('unit u%s_SERVER;', [TableId]));
    pOut.Add('');
    pOut.Add(Format('// %s SERVER-side data service: IDataService<Imc%s> through FireDAC on TMicServerDataService', [TableId, TableId]));
    pOut.Add('// (uMicServerDataService), which owns the connection, the transactions, the logging and the');
    pOut.Add('// Load / Save / NextID flow. This unit holds the per-table parts only.');
    if FListService then
      pOut.Add('// List and Delete come from ' + ORM_LIST_CLASS + ' (' + ORM_LIST_UNIT + ').');
    pOut.Add('');
    pOut.Add('interface');
    pOut.Add('');
    pOut.Add('type');
    pOut.Add(Format('  /// <summary>Server-side data service of table %s.</summary>', [pTable]));
    { 2.12: NextID of the base class knows a sequence by its name only and is not virtual, so the class names its interface again }
    var OwnNextId: Boolean:= not FHasGenerator and Assigned(FIdentityField);
    { 2.14: IListDataService has NextID too }
    var Again: string:= if not OwnNextId then '' else Format(if FListService then ', IDataService<Imc%s>, ' + ORM_LIST_INTERFACE + '<Imc%0:s>' else ', IDataService<Imc%s>', [TableId]);
    pOut.Add(Format('  TDataService_%s_SERVER = class(%s<Imc%s>%s)', [TableId, if FListService then ORM_LIST_CLASS else ORM_SERVER_BASE_CLASS, TableId, Again]));
    pOut.Add('  protected');
    pOut.Add('    procedure PrepareLoadSql; override;');
    pOut.Add('    procedure PrepareSaveSql; override;');
    pOut.Add(Format('    procedure LoadKeys(const Obj: Imc%s); override;', [TableId]));
    pOut.Add(Format('    procedure ReadRow(const Obj: Imc%s); override;', [TableId]));
    pOut.Add(Format('    procedure SaveKeys(const Obj: Imc%s); override;', [TableId]));
    pOut.Add(Format('    procedure WriteParams(const Obj: Imc%s); override;', [TableId]));
    if FListService then
      pOut.Add(Format('    function NewRow: Imc%s; override;', [TableId]));
    pOut.Add('  public');
    pOut.Add('    /// <summary>The service on a thread storage; Spring4D injects both.</summary>');
    pOut.Add('    /// <param name="pThreadStorage">Connection and transactions of the calling thread.</param>');
    pOut.Add('    /// <param name="ALog">The log.</param>');
    pOut.Add('    [InjectAttribute]');
    pOut.Add('    constructor Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys);');
    if OwnNextId then
    begin
      pOut.Add(Format('    /// <summary>The next number of the identity column %s.</summary>', [FIdentityField.FIELD_NAME]));
      pOut.Add('    /// <returns>The number; Firebird does not give it out again.</returns>');
      pOut.Add('    function NextID: Int64;');
    end;
    pOut.Add('  end;');
    pOut.Add('');
    pOut.Add('implementation');
    pOut.Add('');
    Method('PrepareLoadSql', '8A');
    Method('PrepareSaveSql', '9A');
    Method(Format('LoadKeys(const Obj: Imc%s)', [TableId]), '8K');
    Method(Format('ReadRow(const Obj: Imc%s)', [TableId]), '8');
    Method(Format('SaveKeys(const Obj: Imc%s)', [TableId]), '9K');
    Method(Format('WriteParams(const Obj: Imc%s)', [TableId]), '9');
    if FListService then
    begin
      pOut.Add(Format('function TDataService_%s_SERVER.NewRow: Imc%s;', [TableId, TableId]));
      pOut.Add('begin');
      pOut.Add(Format('  Result:= Tmc%s.Create(nil);', [TableId]));
      pOut.Add('end;');
      pOut.Add('');
    end;
    { the constructor is declared last (public, behind the protected overrides): its body comes last too (method-order) }
    pOut.Add(Format('constructor TDataService_%s_SERVER.Create(const pThreadStorage: IThreadStorage; const ALog: IABZLoggingSys);', [TableId]));
    pOut.Add('begin');
    pOut.Add(Format('  inherited Create(pThreadStorage, ALog, ''%s'', ''%s'', ''%s'');', [pTable, TableId, FGenName]));
    pOut.Add('end;');
    pOut.Add('');
    if OwnNextId then
    begin
      pOut.Add(Format('function TDataService_%s_SERVER.NextID: Int64;', [TableId]));
      pOut.Add('begin');
      pOut.Add(Format('  Result:= %s;', [DrawIdentity(FIdentityField)]));
      pOut.Add('end;');
      pOut.Add('');
    end;
    pOut.Add('end.');
    ApplyParamNames(pOut);
    FinishUses(pOut);
  finally
    Code.Free;
  end;
end;

{ '' for a table without a key: Pascal writes a routine without parameters without brackets }
function InBrackets(const pList: string): string;
begin
  Result:= if pList = '' then '' else '(' + pList + ')';
end;

{ v159 ORMGEN2 S4: a thin _CLIENT unit -- key check, key payload and key text over TMicClientDataService }
procedure TOrmGenerator.GenerateThinClientObject(const pTable: string; pOut: TStringList);
var
  TableId, Sig, ArgObj, ArgDir, LogFmt, LogObj, LogDir: string;
  Stamp: Boolean;
  Code: TStringList;

  procedure AddKeyParamDocs;
  begin
    for var LItem in FKeyFields do
      pOut.Add(Format('    /// <param name="A%s">Key column %s.</param>', [FieldIdent(LItem), FieldIdent(LItem)]));
  end;

  procedure Body(const pHeader, pRegion: string; const pAfter: string = '');
  begin
    pOut.Add(Format('function TDataService_%s_CLIENT.%s;', [TableId, pHeader]));
    pOut.Add('begin');
    pOut.Add(Format('{$REGION ''DB-RAD %s''}', [pRegion]));
    Code.Clear;
    GenerateRegion(pRegion, False, Code);
    pOut.AddStrings(Code);
    pOut.Add(Format('{$ENDREGION ''DB-RAD %s''}', [pRegion]));
    if pAfter <> '' then
      pOut.Add(pAfter);
    pOut.Add('end;');
    pOut.Add('');
  end;

begin
  TableId:= OrmIdentifier(pTable);
  LoadTable(pTable);
  UseFreshParamNames;
  FThin:= True;
  ClientKeyStrings(Sig, ArgObj, ArgDir, LogFmt, LogObj, LogDir, Stamp);
  Code:= TStringList.Create;
  try
    pOut.Add(Format('unit u%s_CLIENT;', [TableId]));
    pOut.Add('');
    pOut.Add(Format('// %s CLIENT-side data service: IDataService<Imc%s> over the Micronite named pipe on', [TableId, TableId]));
    pOut.Add('// TMicClientDataService (uMicClientDataService), which owns the transport and the payload format.');
    pOut.Add('// This unit holds the per-table parts only: the key check, the key payload and the key text.');
    pOut.Add('');
    pOut.Add('interface');
    pOut.Add('');
    pOut.Add('type');
    pOut.Add(Format('  /// <summary>Client-side data service of table %s.</summary>', [pTable]));
    pOut.Add(Format('  TDataService_%s_CLIENT = class(%s<Imc%s>)', [TableId, ORM_CLIENT_BASE_CLASS, TableId]));
    pOut.Add('  protected');
    pOut.Add(Format('    function KeyError(const Obj: Imc%s): string; override;', [TableId]));
    pOut.Add(Format('    function KeyPayload(const Obj: Imc%s): TBytes; override;', [TableId]));
    pOut.Add(Format('    function KeyText(const Obj: Imc%s): string; override;', [TableId]));
    pOut.Add('  public');
    pOut.Add('    /// <summary>The service over a shared pipe connection.</summary>');
    pOut.Add('    /// <param name="AConnection">The pipe; not owned.</param>');
    pOut.Add('    /// <param name="ALogger">The log; pass nil for a silent service.</param>');
    pOut.Add('    constructor Create(AConnection: TPipeClientConnection; const ALogger: IABZLoggingSys);');
    pOut.Add(Format('    /// <summary>The next key value of %s.</summary>', [pTable]));
    pOut.Add('    /// <returns>The value; 0 without a generator.</returns>');
    pOut.Add('    function NextID: Int64; override;');
    pOut.Add('    /// <summary>The cmdLoad / cmdDelete payload of a key.</summary>');
    AddKeyParamDocs;
    pOut.Add('    /// <returns>TABLE=...|KEY=v|... as UTF-8.</returns>');
    pOut.Add(Format('    function BuildKeyPayload%s: TBytes;', [InBrackets(Sig)]));
    pOut.Add('    /// <summary>Deletes the row of a key.</summary>');
    AddKeyParamDocs;
    pOut.Add('    /// <returns>True when the server deleted it.</returns>');
    pOut.Add(Format('    function Delete%s: Boolean;', [InBrackets(Sig)]));
    pOut.Add('  end;');
    pOut.Add('');
    pOut.Add('implementation');
    pOut.Add('');
    Body(Format('KeyError(const Obj: Imc%s): string', [TableId]), 'CL-LOAD');
    pOut.Add(Format('function TDataService_%s_CLIENT.KeyPayload(const Obj: Imc%s): TBytes;', [TableId, TableId]));
    pOut.Add('begin');
    pOut.Add(Format('  Result := BuildKeyPayload%s;', [InBrackets(ArgObj)]));
    pOut.Add('end;');
    pOut.Add('');
    pOut.Add(Format('function TDataService_%s_CLIENT.KeyText(const Obj: Imc%s): string;', [TableId, TableId]));
    pOut.Add('begin');
    pOut.Add(if LogObj = '' then Format('  Result := ''%s'';', [LogFmt]) else Format('  Result := Format(''%s'', [%s]);', [LogFmt, LogObj]));
    pOut.Add('end;');
    pOut.Add('');
    { bodies in declaration order (method-order): Create, NextID, BuildKeyPayload follow the protected key methods }
    pOut.Add(Format('constructor TDataService_%s_CLIENT.Create(AConnection: TPipeClientConnection; const ALogger: IABZLoggingSys);', [TableId]));
    pOut.Add('begin');
    pOut.Add(Format('  inherited Create(AConnection, ''%s'', ALogger);', [TableId]));
    pOut.Add('end;');
    pOut.Add('');
    Body('NextID: Int64', 'CL-NEXTID');
    Body(Format('BuildKeyPayload%s: TBytes', [InBrackets(Sig)]), 'CL-KEY');
    Body(Format('Delete%s: Boolean', [InBrackets(Sig)]), 'CL-DEL',
      if LogDir = '' then Format('  Result := DeleteByKey(Missing, BuildKeyPayload%s, ''%s'');', [InBrackets(ArgDir), LogFmt])
      else Format('  Result := DeleteByKey(Missing, BuildKeyPayload(%s), Format(''%s'', [%s]));', [ArgDir, LogFmt, LogDir]));
    pOut.Add('end.');
    ApplyParamNames(pOut);
    FinishUses(pOut);
  finally
    Code.Free;
  end;
end;

{ v159 ORMGEN2 (owner Q158-ORM-2 / high-response): the response set of a Tmc<T> data class is two accessors per
  stored column behind the Imc<T> interface properties (an interface property needs methods) plus the stream /
  copy calls -- it grows with the table, not with logic, and no base class can take the accessors. The
  generator estimates it as the rule counts it (declared methods + distinct callee names in the class's
  method bodies) and writes a review marker on the class line when it passes the rule's own default. }
const
  { the methods of a Tmc<T> data class that are not column accessors; only the marker's wording uses it }
  NON_ACCESSOR_METHODS = 9;
  CALL_KEYWORDS: array [0 .. 9] of string = ('if', 'while', 'until', 'and', 'or', 'not', 'xor', 'then', 'else', 'case');

class procedure TOrmGenerator.MarkWideDataClass(pUnit: TStrings; const pClass: string);
var
  Header, I, Methods: Integer;
  InBody: Boolean;
  Callees: TStringList;
  M: TMatch;
  Line: string;
begin
  Header:= -1;
  for I:= 0 to pUnit.Count - 1 do
    if TRegEx.IsMatch(pUnit[I], '^\s*' + pClass + '\s*=\s*class\b') then
    begin
      Header:= I;
      Break;
    end;
  if Header < 0 then
    Exit;
  Methods:= 0;
  I:= Header + 1;
  while (I < pUnit.Count) and not TRegEx.IsMatch(pUnit[I], '^\s*end;') do
  begin
    if TRegEx.IsMatch(pUnit[I], '(?i)^\s*(procedure|function|constructor|destructor)\s') then
      Inc(Methods);
    Inc(I);
  end;
  Callees:= TStringList.Create;
  try
    Callees.Sorted:= True;
    Callees.Duplicates:= dupIgnore;
    Callees.CaseSensitive:= False;
    InBody:= False;
    var BodyFrom: Integer:= I;  { the class's end; line: the method bodies follow it }
    for I:= BodyFrom to pUnit.Count - 1 do
    begin
      Line:= TRegEx.Replace(TRegEx.Replace(pUnit[I], '''[^'']*''', ''''''), '//.*$|\{[^}]*\}', '');
      if TRegEx.IsMatch(Line, '(?i)^\s*(procedure|function|constructor|destructor)\s') then
      begin
        InBody:= TRegEx.IsMatch(Line, '(?i)^\s*\w+\s+' + pClass + '\.');
        Continue;
      end;
      if not InBody then
        Continue;
      for M in TRegEx.Matches(Line, '(?<![\w.])([A-Za-z_]\w*)\s*\(|\.([A-Za-z_]\w*)\s*\(|\binherited\s+([A-Za-z_]\w*)|^\s*[\w.]+\.([A-Za-z_]\w*)\s*;\s*$|\.(Create)\b') do
        for var G: Integer:= 1 to M.Groups.Count - 1 do
          if (M.Groups[G].Value <> '') and not MatchText(M.Groups[G].Value, CALL_KEYWORDS) then
            Callees.Add(M.Groups[G].Value);
    end;
    { the finding sits on the first line of the declaration: the attribute line above the class header }
    if (Header > 0) and pUnit[Header - 1].Trim.StartsWith('[') then
      Dec(Header);
    if Methods + Callees.Count > DEFAULT_HIGH_RESPONSE then
    begin
      pUnit[Header]:= pUnit[Header].TrimRight + Format('  // dl:ok high-response@%s -- REVIEWED ' + ORM_REVIEW_DATE + ' by the drag-lint ORM generator (a machine rule the owner approved, ' +
        'Q158-ORM; the hash covers the attribute line only, so it does not go stale when the class is edited: regenerate to re-check): ' +
        'a data class, %d of its %d methods are the column accessors of the Imc interface properties',
        [TReviewMarkers.HashWindow(pUnit.ToStringArray, Header), Methods - NON_ACCESSOR_METHODS, Methods]);
    end;
  finally
    Callees.Free;
  end;
end;

{ 2.11: a key column as the argument of BuildKeyPayload: a number and a text as they are, every other type as a text that no
  setting of the computer changes }
function KeyArgument(pField: TOrmField; const pValue: string): string;
const
  FORMATS: array [0 .. 5] of array [0 .. 1] of string = (
    ('tsqltimestamp', 'SQLTimeStampToStr(''YYYY-MM-DD HH:NN:SS.ZZZ'', %s, TFormatSettings.Invariant)'),
    { the function writes a sign and the offset behind the text, the offset with the time separator of the computer }
    ('tsqltimestampoffset', 'SQLTimeStampOffsetToStr(''YYYY-MM-DD HH:NN:SS.ZZZ'', %0:s, TFormatSettings.Invariant).Substring(0, 25) + ' +
      'Format(''%%.2d:%%.2d'', [Abs(%0:s.TimeZoneHour), %0:s.TimeZoneMinute])'),
    { 17 digits give the same value back }
    ('tbcd', 'BcdToStr(%s, TFormatSettings.Invariant)'), ('double', 'FloatToStrF(%s, ffGeneral, 17, 0, TFormatSettings.Invariant)'),
    ('boolean', 'BoolToStr(%s, True)'), ('tbytes', 'THash.DigestAsString(%s)'));
begin
  if pField.ISENUM then
    Exit(Format('Byte(%s)', [pValue]));
  if SameText(pField.VAR_TYPE, 'TDateTime') then
    Exit(Format('FormatDateTime(''%s'', %s, TFormatSettings.Invariant)',
      [if FbIsDate(pField.FbType) then 'yyyy-mm-dd' else 'hh:nn:ss.zzz', pValue]));
  for var I: Integer:= Low(FORMATS) to High(FORMATS) do
    if SameText(pField.VAR_TYPE, FORMATS[I, 0]) then
      Exit(Format(FORMATS[I, 1], [pValue]));
  Result:= pValue;
end;

{ v159 ORMGEN2 S4: the key strings of a _CLIENT unit (fat and thin); moved out of GenerateNewClientObject }
procedure TOrmGenerator.ClientKeyStrings(out pSig, pArgObj, pArgDir, pLogFmt, pLogObj, pLogDir: string; out pTimestamp: Boolean);
var
  I: Integer;
  CurField: TOrmField;
  ParamType, FmtSpec, FieldN: string;
begin
  pSig  := '';
  pArgObj:= '';
  pArgDir := '';
  pLogFmt    := '';
  pLogObj := '';
  pLogDir := '';
  pTimestamp := False;
  for I:= 0 to FKeyFields.Count - 1 do
  begin
    CurField:= LocateField (FKeyFields[I]);
    FieldN  := FieldIdent(FKeyFields[I]);
    ParamType:= KeyParamType(CurField);
    FmtSpec  := KeyFormat(ParamType);
    if I > 0 then
    begin
      pSig  := pSig   + '; ';  // dl:ok concat-in-loop@904e -- REVIEWED 2026-11-29 (re-hashed after v159 ORMGEN2; was 2026-11-17) v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
      pArgObj:= pArgObj + ', ';  // dl:ok concat-in-loop@1fbc -- REVIEWED 2026-11-29 (re-hashed after v159 ORMGEN2; was 2026-11-17) v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
      pArgDir := pArgDir  + ', ';  // dl:ok concat-in-loop@5fdc -- REVIEWED 2026-11-29 (re-hashed after v159 ORMGEN2; was 2026-11-17) v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
      pLogFmt    := pLogFmt     + ' ';  // dl:ok concat-in-loop@31c3 -- REVIEWED 2026-11-29 (re-hashed after v159 ORMGEN2; was 2026-11-17) v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
      pLogObj := pLogObj  + ', ';  // dl:ok concat-in-loop@4f21 -- REVIEWED 2026-11-29 (re-hashed after v159 ORMGEN2; was 2026-11-17) v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
      pLogDir := pLogDir  + ', ';  // dl:ok concat-in-loop@59b6 -- REVIEWED 2026-11-29 (re-hashed after v159 ORMGEN2; was 2026-11-17) v152 TTGEN: ported TableTools string building over a handful of key fields; kept 1:1
    end;
    pSig:= pSig + 'const A' + FieldN + ': ' + ParamType;
    pTimestamp:= pTimestamp or SameText(CurField.VAR_TYPE, 'TSQLTimeStamp');
    var Value: string:= KeyArgument(CurField, 'Obj.' + FieldN);
    pArgObj:= pArgObj + Value;  // dl:ok concat-in-loop@ae4b -- REVIEWED 2026-12-27 v311 ORM311: a handful of key fields, as the other strings of this loop
    pLogObj:= pLogObj + Value;  // dl:ok concat-in-loop@eb06 -- REVIEWED 2026-12-27 v311 ORM311: a handful of key fields, as the other strings of this loop
    pArgDir:= pArgDir + 'A' + FieldN;
    pLogFmt:= pLogFmt + FieldN + '=' + FmtSpec;
    pLogDir:= pLogDir + 'A' + FieldN;
  end; // for
end;

procedure TOrmGenerator.GenerateNewClientObject(const TableName0: string; PasObject: TStringList);  // dl:ok method-too-long@1e76 -- REVIEWED 2026-11-29 (re-hashed after v159 ORMGEN2 grew it to 351 lines; was 2026-11-17) v152 TTGEN: verbatim TableTools generator (one Add per emitted line); splitting it risks the byte-identical output
var
  SectionCode  : TStringList;
  TableId    : string;
  HasGenerator : Boolean;
  GenName      : string;
  KeyParamSig  : string; // 'const AChannel: Integer; const AComputer: string'
  KeyArgFromObj: string; // 'Obj.CHANNEL, Obj.COMPUTER'
  KeyArgDirect : string; // 'AChannel, AComputer'
  KeyLogFmt    : string; // 'CHANNEL=%d COMPUTER=%s'
  KeyLogArgObj : string; // 'Obj.CHANNEL, Obj.COMPUTER' (log Format args in Load/Save)
  KeyLogArgDir : string; // 'AChannel, AComputer'       (log Format args in Delete)
  KeyTimestamp : Boolean;
  Units        : TStringList;
begin
  if not FFatServices then
  begin
    GenerateThinClientObject(TableName0, PasObject);
    Exit;
  end;
  FThin:= False;
  TableId:= OrmIdentifier(TableName0);
  LoadTable(TableName0);
  UseFreshParamNames;
  GenName:= NumberSource;
  HasGenerator:= GenName <> '';

  ClientKeyStrings(KeyParamSig, KeyArgFromObj, KeyArgDirect, KeyLogFmt, KeyLogArgObj, KeyLogArgDir, KeyTimestamp);

  SectionCode:= TStringList.Create;
  Units:= TStringList.Create;
  try
    PasObject.Add(Format('unit u%s_CLIENT;', [TableId]));
    PasObject.Add('');
    PasObject.Add(Format('// %s CLIENT-side data service.', [TableId]));
    PasObject.Add('//');
    PasObject.Add(Format('// Implements IDataService<Imc%s> using the Micronite named pipe.', [TableId]));
    PasObject.Add('// Replaces FireDAC with pipe transport + TABZMemoryStream serialization.');
    PasObject.Add('//'                                                                       );
    PasObject.Add('// Pipe payload format:'                                                  );
    PasObject.Add(Format('//   Load   cmdLoad  (100): TABLE=%s|KEY1=v|...'                , [TableId]));
    PasObject.Add(Format('//   Save   cmdSave  (101): TABLE=%s| + serialized object bytes', [TableId]));
    PasObject.Add(Format('//   Delete cmdDelete(102): TABLE=%s|KEY1=v|...'                , [TableId]));
    if HasGenerator then
      PasObject.Add(Format('//   NextID cmdNextID: GEN=%s - server returns 8-byte Int64', [GenName]))
    else
      PasObject.Add(Format('//   NextID: %s uses composite key i?? no generator, always returns 0', [TableId]));
    PasObject.Add('//'                                                                  );
    PasObject.Add('// TPipeClientConnection is SHARED i?? this service does not own it.');
    PasObject.Add(''                                                                    );
    PasObject.Add('interface'                                                           );
    PasObject.Add(''                                                                    );
    Units.Add('System.SysUtils');
    Units.Add(ORM_INTF_PREFIX + TableId);
    Units.Add('IuMicObject');
    Units.Add('uPipeClientConnection');
    Units.Add('iLoggingServiceP');
    Units.Add('Pipes.Protocol');
    AddUsesClause(PasObject, Units);
    PasObject  .Add('type'             );
    PasObject.Add(Format('  TDataService_%s_CLIENT = class(TInterfacedObject,', [TableId]));
    PasObject.Add('    IDataService,');
    PasObject.Add(Format('    IDataService<Imc%s>)', [TableId]));
    PasObject.Add('  private'                                                                    );
    PasObject.Add('    FConnection   : TPipeClientConnection;  // shared reference i?? not owned');
    PasObject.Add('    FLogger       : IABZLoggingSys;'                                          );
    PasObject.Add('    FThreadStorage: IThreadStorage;'                                          );
    PasObject.Add(''                                                                             );
    PasObject.Add('    procedure Log(AType: TMessageType; const AMsg: string);'                  );
    PasObject.Add('    procedure HandleErrorResponse(const ARspHdr    : TPipeMessageHeader;'     );
    PasObject.Add('                                  const ARspPayload: TBytes;'                 );
    PasObject.Add('                                  const AContext   : string);'                );
    PasObject.Add(Format('    function  BuildKeyPayload(%s): TBytes;', [KeyParamSig]));
    PasObject.Add('  public'                                                  );
    PasObject.Add('    constructor Create(AConnection: TPipeClientConnection;');
    PasObject.Add('                       ALogger    : IABZLoggingSys = nil);');
    PasObject.Add('    destructor Destroy; override;'                         );
    PasObject.Add(''                                                          );
    PasObject.Add(Format('    // ---- IDataService<Imc%s> ----', [TableId]));
    PasObject.Add('    function  GetThreadStorage: IThreadStorage;'             );
    PasObject.Add('    procedure SetThreadStorage(const Value: IThreadStorage);');
    PasObject.Add('    property  ThreadStorage: IThreadStorage'                 );
    PasObject.Add('                read  GetThreadStorage'                      );
    PasObject.Add('                write SetThreadStorage;'                     );
    PasObject.Add(''                                                            );
    PasObject.Add(Format('    function Load(const Obj: Imc%s): Boolean; overload;', [TableId]));
    PasObject.Add(Format('    function Save(const Obj: Imc%s): Boolean; overload;', [TableId]));
    PasObject.Add('    function NextID: Int64;');
    PasObject.Add(Format('    function Delete(%s): Boolean;', [KeyParamSig]));
    PasObject.Add('  end;'        );
    PasObject.Add(''              );
    PasObject.Add('implementation');
    PasObject.Add(''              );
    Units.Clear;
    Units.Add('Winapi.Windows');
    if KeyTimestamp then { SQLTimeStampToStr }
      Units.Add('Data.SqlTimSt');
    Units.Add('MStreams');
    AddUsesClause(PasObject, Units);
    PasObject.Add('const'         );
    PasObject.Add(Format('  TABLE_PREFIX = ''TABLE=%s'';', [TableId]));
    PasObject.Add('');
    PasObject.Add(Format('{ TDataService_%s_CLIENT }', [TableId]));
    PasObject.Add('');
    PasObject.Add(Format('constructor TDataService_%s_CLIENT.Create(AConnection: TPipeClientConnection;', [TableId]));
    PasObject.Add('  ALogger: IABZLoggingSys);'     );
    PasObject.Add('begin'                           );
    PasObject.Add('  inherited Create;'             );
    PasObject.Add('  FConnection    := AConnection;');
    PasObject.Add('  FLogger        := ALogger;'    );
    PasObject.Add('  FThreadStorage := nil;'        );
    PasObject.Add('end;'                            );
    PasObject.Add(''                                );
    PasObject.Add(Format('destructor TDataService_%s_CLIENT.Destroy;', [TableId]));
    PasObject.Add('begin'                                                                     );
    PasObject.Add('  // FConnection is NOT freed here i?? it is owned by the caller'          );
    PasObject.Add('  inherited;'                                                              );
    PasObject.Add('end;'                                                                      );
    PasObject.Add(''                                                                          );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add('// Helpers'                                                                );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add(''                                                                          );
    PasObject.Add(Format('procedure TDataService_%s_CLIENT.Log(AType: TMessageType; const AMsg: string);', [TableId]));
    PasObject.Add('begin'                                  );
    PasObject.Add('  if Assigned(FLogger) then'            );
    PasObject.Add('    FLogger.LogMessage(AType, AMsg, 1);');
    PasObject.Add('end;'                                   );
    PasObject.Add(''                                       );
    PasObject.Add(Format('procedure TDataService_%s_CLIENT.HandleErrorResponse(', [TableId]));
    PasObject.Add('  const ARspHdr    : TPipeMessageHeader;'                                       );
    PasObject.Add('  const ARspPayload: TBytes;'                                                   );
    PasObject.Add('  const AContext   : string);'                                                  );
    PasObject.Add('var'                                                                            );
    PasObject.Add('  ErrMsg: string;'                                                              );
    PasObject.Add('begin'                                                                          );
    PasObject.Add('  ErrMsg := '''';'                                                              );
    PasObject.Add('  if Length(ARspPayload) > 0 then'                                              );
    PasObject.Add('    ErrMsg := TEncoding.UTF8.GetString(ARspPayload);'                           );
    PasObject.Add('  Log(mtError,'                                                                 );
    PasObject.Add('    Format(''%s: server returned %s i?? %s'','                                  );
    PasObject.Add('           [AContext, CommandIDToStr(TCommandID(ARspHdr.CommandID)), ErrMsg]));');
    PasObject.Add('end;'                                                                           );
    PasObject.Add(''                                                                               );
    PasObject.Add(Format('function TDataService_%s_CLIENT.BuildKeyPayload(%s): TBytes;', [TableId, KeyParamSig]));
    PasObject.Add('begin'                      );
    PasObject.Add('{$REGION ''DB-RAD CL-KEY''}');
    SectionCode.Clear;
    GenerateCLSectionKEY(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode                                                                 );
    PasObject.Add       ('{$ENDREGION ''DB-RAD CL-KEY''}'                                            );
    PasObject.Add       ('end;'                                                                      );
    PasObject.Add       (''                                                                          );
    PasObject.Add       ('// -----------------------------------------------------------------------');
    PasObject.Add       ('// IDataService<...> i?? ThreadStorage (satisfies interface; unused here)' );
    PasObject.Add       ('// -----------------------------------------------------------------------');
    PasObject.Add       (''                                                                          );
    PasObject.Add(Format('function TDataService_%s_CLIENT.GetThreadStorage: IThreadStorage;', [TableId]));
    PasObject.Add('begin'                      );
    PasObject.Add('  Result := FThreadStorage;');
    PasObject.Add('end;'                       );
    PasObject.Add(''                           );
    PasObject.Add(Format('procedure TDataService_%s_CLIENT.SetThreadStorage(const Value: IThreadStorage);', [TableId]));
    PasObject.Add('begin'                                                                     );
    PasObject.Add('  FThreadStorage := Value;'                                                );
    PasObject.Add('end;'                                                                      );
    PasObject.Add(''                                                                          );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add('// Load'                                                                   );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add(''                                                                          );
    PasObject.Add(Format('function TDataService_%s_CLIENT.Load(const Obj: Imc%s): Boolean;', [TableId, TableId]));
    PasObject.Add('var'                              );
    PasObject.Add('  Payload   : TBytes;'            );
    PasObject.Add('  RspHdr    : TPipeMessageHeader;');
    PasObject.Add('  RspPayload: TBytes;'            );
    PasObject.Add('  GLE       : DWORD;'             );
    PasObject.Add('  MS        : TABZMemoryStream;'  );
    PasObject.Add('begin'                            );
    PasObject.Add('  Result := False;'               );
    PasObject.Add(''                                 );
    PasObject.Add('{$REGION ''DB-RAD CL-LOAD''}'     );
    SectionCode.Clear;
    GenerateCLSectionLOAD(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode                          );
    PasObject.Add       ('{$ENDREGION ''DB-RAD CL-LOAD''}'    );
    PasObject.Add       (''                                   );
    PasObject.Add       ('  if not FConnection.Connected then');
    PasObject.Add       ('  begin'                            );
    PasObject.Add(Format('    Log(mtError, ''%s.Load: pipe not connected'');', [TableId]));
    PasObject.Add('    Exit;');
    PasObject.Add('  end;'   );
    PasObject.Add(''         );
    PasObject.Add(Format('  Payload := BuildKeyPayload(%s);', [KeyArgFromObj]));
    PasObject.Add('  GLE     := FConnection.ExecuteCommand(cmdLoad, Payload, RspHdr, RspPayload);');
    PasObject.Add('  if GLE <> ERROR_SUCCESS then'                                                );
    PasObject.Add('  begin'                                                                       );
    PasObject.Add(Format('    Log(mtError, Format(''%s.Load: pipe error %%d - %%s'', [GLE, SysErrorMessage(GLE)]));', [TableId]));
    PasObject.Add('    Exit;'                                           );
    PasObject.Add('  end;'                                              );
    PasObject.Add(''                                                    );
    PasObject.Add('  if TCommandID(RspHdr.CommandID) = rspNotFound then');
    PasObject.Add('  begin'                                             );
    PasObject.Add(Format('    Log(mtInfo, Format(''%s.Load: not found - %s'', [%s]));', [TableId, KeyLogFmt, KeyLogArgObj]));
    PasObject.Add('    Exit;'                                        );
    PasObject.Add('  end;'                                           );
    PasObject.Add(''                                                 );
    PasObject.Add('  if TCommandID(RspHdr.CommandID) <> rspData then');
    PasObject.Add('  begin'                                          );
    PasObject.Add(Format('    HandleErrorResponse(RspHdr, RspPayload, ''%s.Load'');', [TableId]));
    PasObject.Add('    Exit;'                                               );
    PasObject.Add('  end;'                                                  );
    PasObject.Add(''                                                        );
    PasObject.Add('  MS := TABZMemoryStream.Create;'                        );
    PasObject.Add('  try'                                                   );
    PasObject.Add('    if Length(RspPayload) > 0 then'                      );
    PasObject.Add('      MS.WriteBuffer(RspPayload[0], Length(RspPayload));');
    PasObject.Add('    MS.Position := 0;'                                   );
    PasObject.Add('    Result      := Obj.Reader(MS);'                      );
    PasObject.Add('  finally'                                               );
    PasObject.Add('    MS.Free;'                                            );
    PasObject.Add('  end;'                                                  );
    PasObject.Add(''                                                        );
    PasObject.Add('  if Result then'                                        );
    PasObject.Add('  begin'                                                 );
    PasObject.Add('    Obj.Modified := False;'                              );
    PasObject.Add(Format('    Log(mtInfo, Format(''%s.Load OK - %s'', [%s]));', [TableId, KeyLogFmt, KeyLogArgObj]));
    PasObject.Add('  end' );
    PasObject.Add('  else');
    PasObject.Add(Format('    Log(mtError, ''%s.Load: Reader returned False'');', [TableId]));
    PasObject.Add('end;'                                                                      );
    PasObject.Add(''                                                                          );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add('// Save'                                                                   );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add(''                                                                          );
    PasObject.Add(Format('function TDataService_%s_CLIENT.Save(const Obj: Imc%s): Boolean;', [TableId, TableId]));
    PasObject.Add('var'                              );
    PasObject.Add('  MS        : TABZMemoryStream;'  );
    PasObject.Add('  Prefix    : TBytes;'            );
    PasObject.Add('  Payload   : TBytes;'            );
    PasObject.Add('  RspHdr    : TPipeMessageHeader;');
    PasObject.Add('  RspPayload: TBytes;'            );
    PasObject.Add('  GLE       : DWORD;'             );
    PasObject.Add('  ObjSize   : Integer;'           );
    PasObject.Add('begin'                            );
    PasObject.Add('  Result := False;'               );
    PasObject.Add(''                                 );
    PasObject.Add('{$REGION ''DB-RAD CL-SAVE''}'     );
    SectionCode.Clear;
    GenerateCLSectionSAVE(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode                          );
    PasObject.Add       ('{$ENDREGION ''DB-RAD CL-SAVE''}'    );
    PasObject.Add       (''                                   );
    PasObject.Add       ('  if not FConnection.Connected then');
    PasObject.Add       ('  begin'                            );
    PasObject.Add(Format('    Log(mtError, ''%s.Save: pipe not connected'');', [TableId]));
    PasObject.Add('    Exit;'                       );
    PasObject.Add('  end;'                          );
    PasObject.Add(''                                );
    PasObject.Add('  MS := TABZMemoryStream.Create;');
    PasObject.Add('  try'                           );
    PasObject.Add('    if not Obj.Writer(MS) then'  );
    PasObject.Add('    begin'                       );
    PasObject.Add(Format('      Log(mtError, ''%s.Save: Writer returned False'');', [TableId]));
    PasObject.Add('      Exit;'                                                               );
    PasObject.Add('    end;'                                                                  );
    PasObject.Add('    ObjSize := Integer(MS.Size);'                                          );
    PasObject.Add('    Prefix  := TEncoding.UTF8.GetBytes(TABLE_PREFIX + ''|'');'             );
    PasObject.Add('    SetLength(Payload, Length(Prefix) + ObjSize);'                         );
    PasObject.Add('    Move(Prefix[0], Payload[0], Length(Prefix));'                          );
    PasObject.Add('    MS.Position := 0;'                                                     );
    PasObject.Add('    MS.ReadBuffer(Payload[Length(Prefix)], ObjSize);'                      );
    PasObject.Add('  finally'                                                                 );
    PasObject.Add('    MS.Free;'                                                              );
    PasObject.Add('  end;'                                                                    );
    PasObject.Add(''                                                                          );
    PasObject.Add('  GLE := FConnection.ExecuteCommand(cmdSave, Payload, RspHdr, RspPayload);');
    PasObject.Add('  if GLE <> ERROR_SUCCESS then'                                            );
    PasObject.Add('  begin'                                                                   );
    PasObject.Add(Format('    Log(mtError, Format(''%s.Save: pipe error %%d - %%s'', [GLE, SysErrorMessage(GLE)]));', [TableId]));
    PasObject.Add('    Exit;'                                      );
    PasObject.Add('  end;'                                         );
    PasObject.Add(''                                               );
    PasObject.Add('  if TCommandID(RspHdr.CommandID) <> rspOK then');
    PasObject.Add('  begin'                                        );
    PasObject.Add(Format('    HandleErrorResponse(RspHdr, RspPayload, ''%s.Save'');', [TableId]));
    PasObject.Add('    Exit;'               );
    PasObject.Add('  end;'                  );
    PasObject.Add(''                        );
    PasObject.Add('  Obj.Modified := False;');
    PasObject.Add('  Result       := True;' );
    PasObject.Add(Format('  Log(mtInfo, Format(''%s.Save OK - %s'', [%s]));', [TableId, KeyLogFmt, KeyLogArgObj]));
    PasObject.Add('end;'                                                                      );
    PasObject.Add(''                                                                          );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add('// NextID'                                                                 );
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add(''                                                                          );
    PasObject.Add(Format('function TDataService_%s_CLIENT.NextID: Int64;', [TableId]));
    PasObject.Add('begin'                         );
    PasObject.Add('{$REGION ''DB-RAD CL-NEXTID''}');
    SectionCode.Clear;
    GenerateCLSectionNEXTID(SectionCode, TableName0, HasGenerator, GenName);
    PasObject.AddStrings(SectionCode                                                                 );
    PasObject.Add       ('{$ENDREGION ''DB-RAD CL-NEXTID''}'                                         );
    PasObject.Add       ('end;'                                                                      );
    PasObject.Add       (''                                                                          );
    PasObject.Add       ('// -----------------------------------------------------------------------');
    PasObject.Add(Format('// Delete  (convenience i?? not part of IDataService<Imc%s> interface)', [TableId]));
    PasObject.Add('// -----------------------------------------------------------------------');
    PasObject.Add(''                                                                          );
    PasObject.Add(Format('function TDataService_%s_CLIENT.Delete(%s): Boolean;', [TableId, KeyParamSig]));
    PasObject.Add('var'                              );
    PasObject.Add('  Payload   : TBytes;'            );
    PasObject.Add('  RspHdr    : TPipeMessageHeader;');
    PasObject.Add('  RspPayload: TBytes;'            );
    PasObject.Add('  GLE       : DWORD;'             );
    PasObject.Add('begin'                            );
    PasObject.Add('  Result := False;'               );
    PasObject.Add(''                                 );
    PasObject.Add('{$REGION ''DB-RAD CL-DEL''}'      );
    SectionCode.Clear;
    GenerateCLSectionDEL(SectionCode, TableName0);
    PasObject.AddStrings(SectionCode                          );
    PasObject.Add       ('{$ENDREGION ''DB-RAD CL-DEL''}'     );
    PasObject.Add       (''                                   );
    PasObject.Add       ('  if not FConnection.Connected then');
    PasObject.Add       ('  begin'                            );
    PasObject.Add(Format('    Log(mtError, ''%s.Delete: pipe not connected'');', [TableId]));
    PasObject.Add('    Exit;');
    PasObject.Add('  end;'   );
    PasObject.Add(''         );
    PasObject.Add(Format('  Payload := BuildKeyPayload(%s);', [KeyArgDirect]));
    PasObject.Add('  GLE     := FConnection.ExecuteCommand(cmdDelete, Payload, RspHdr, RspPayload);');
    PasObject.Add('  if GLE <> ERROR_SUCCESS then'                                                  );
    PasObject.Add('  begin'                                                                         );
    PasObject.Add(Format('    Log(mtError, Format(''%s.Delete: pipe error %%d - %%s'', [GLE, SysErrorMessage(GLE)]));', [TableId]));
    PasObject.Add('    Exit;'                                           );
    PasObject.Add('  end;'                                              );
    PasObject.Add(''                                                    );
    PasObject.Add('  if TCommandID(RspHdr.CommandID) = rspNotFound then');
    PasObject.Add('  begin'                                             );
    PasObject.Add(Format('    Log(mtInfo, Format(''%s.Delete: not found - %s'', [%s]));', [TableId, KeyLogFmt, KeyLogArgDir]));
    PasObject.Add('    Exit;'                                      );
    PasObject.Add('  end;'                                         );
    PasObject.Add(''                                               );
    PasObject.Add('  if TCommandID(RspHdr.CommandID) <> rspOK then');
    PasObject.Add('  begin'                                        );
    PasObject.Add(Format('    HandleErrorResponse(RspHdr, RspPayload, ''%s.Delete'');', [TableId]));
    PasObject.Add('    Exit;'        );
    PasObject.Add('  end;'           );
    PasObject.Add(''                 );
    PasObject.Add('  Result := True;');
    PasObject.Add(Format('  Log(mtInfo, Format(''%s.Delete OK - %s'', [%s]));', [TableId, KeyLogFmt, KeyLogArgDir]));
    PasObject.Add('end;');
    PasObject.Add(''    );
    PasObject.Add('end.');
    ApplyParamNames(PasObject);
    FinishUses(PasObject);
  finally
    Units.Free;
    SectionCode.Free;
  end; // try
end; // procedure

{ 2.6 ORMBIND26: the property X_Stored of a converted column; an interface declares its accessors beside it (a class does so
  in region 1A) }
procedure AddStoredProperty(pCode: TStrings; pField: TOrmField; pInterface: Boolean);  // dl:ok boolean-flag-parameter@ae1c -- REVIEWED 2026-12-24 SELFLZ26: the interface and the implementation text of one property; two routines would repeat its name rules
begin
  if pInterface then
  begin
    pCode.Add(Format('    function Get%s: %s;', [pField.StoredName.PadRight(PAD_NAME), pField.VAR_TYPE]));
    pCode.Add(Format('    procedure Set%s(const Value: %s);', [pField.StoredName, pField.VAR_TYPE]));
  end;
  pCode.Add(Format('    /// <summary>The stored value of %s: what the database and the streams hold.</summary>', [pField.GetCurrentFieldName]));
  pCode.Add(Format('    property %s: %s read Get%s write Set%2:s;', [pField.StoredName.PadRight(PAD_NAME), pField.VAR_TYPE, pField.StoredName]));
end;

procedure TOrmGenerator.GenerateSection2I(SectionCode: TStringList);
var
  CurField: TOrmField;
  RealType: string;
  SS      : string;
begin
  for CurField in FFieldList do
  begin
    RealType:= CurField.PropertyType;
    SectionCode.Add(Format('    function Get%s: %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), RealType]));
    SectionCode.Add(Format('    procedure Set%s(const Value: %s);', [CurField.GetCurrentFieldName, RealType]));
    SectionCode.Add('{$REGION ''Documentation''}');

    if CurField.DOC_SUMMARY.Count > 0 then
    begin
      SectionCode.Add('/// <summary>              ');
      for SS in CurField.DOC_SUMMARY do SectionCode.Add(Format('/// %s', [SS]));
      SectionCode.Add('/// </summary>             ');
    end;
    if CurField.DOC_REMARKS.Count > 0 then
    begin
      SectionCode.Add('/// <remarks>              ');
      for SS in CurField.DOC_REMARKS do SectionCode.Add(Format('    /// %s', [SS]));
      SectionCode.Add('/// </remarks>             ');
    end;
    SectionCode.Add('{$ENDREGION}               ');
    SectionCode.Add(Format('    property %s: %s read Get%s write Set%s; ', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), RealType.PadRight(PAD_NAME),
          CurField.GetCurrentFieldName.PadRight(PAD_NAME), CurField.GetCurrentFieldName.PadRight(PAD_NAME)]));
    if CurField.Bind.Converted then
      AddStoredProperty(SectionCode, CurField, {pInterface=}True);
  end; // for
end; // procedure

procedure TOrmGenerator.GenerateSection2P(SectionCode: TStringList);
var
  CurField: TOrmField;
  RealType: string;
  SS      : string;
  Target  : TStrings;
  NoRtti  : TStringList;
  Explicit: Boolean;
begin
  NoRtti:= TStringList.Create;
  try
    for CurField in FFieldList do
    begin
      { 2.5 ORMENUMTYPED25: a property of an explicit-ordinal enumeration (no RTTI) cannot be published (E2134); it keeps its
        type in a public section behind the published ones -- region 2 closes the class (every ORM3 unit: `end;` follows it, so
        no published keyword is restored) -- and streams by regions 16 / 17 all the same }
      Explicit:= CurField.ISENUM and (ExplicitEnumBytes(CurField.ENUMTYPE) <> '');
      Target:= if Explicit then NoRtti else SectionCode;
      RealType:= CurField.PropertyType;
      Target.Add('{$REGION ''Documentation''}  ');
      if CurField.DOC_SUMMARY.Count > 0 then
      begin
        Target.Add('/// <summary>                ');
        for SS in CurField.DOC_SUMMARY do Target.Add(Format('/// %s', [SS]));
        Target.Add('/// </summary>               ');
      end;
      if CurField.DOC_REMARKS.Count > 0 then
      begin
        Target.Add('/// <remarks>                ');
        for SS in CurField.DOC_REMARKS do Target.Add(Format('/// %s', [SS]));
        Target.Add('/// </remarks>               ');
      end;
      Target.Add('{$ENDREGION}                 ');
      { 1.65 ORMT-A1 (E2b): an enumeration streams as its byte (region 17), never by identifier; ORMT-A3: unless update-orm
        could not give the unit its regions 16 / 17 -- then the identifier stream stays }
      SS:= Format('    property %s: %s read Get%s write Set%s%s; ',
          [CurField.GetCurrentFieldName.PadRight(PAD_NAME), RealType, CurField.GetCurrentFieldName, CurField.GetCurrentFieldName,
          if CurField.ISENUM and not FNoByteStream and not Explicit then ' stored False' else '']);
      { v240 ORMGEN24: a record column regions 16 / 17 stream by hand (DefineProperties) stays published and needs no
        marker: rtti-unavailable is silent when DefineProperties names the property. Without regions 16 / 17
        (FNoByteStream) the rule warns (value lost from the stream), as it should }
      if FWithLabels and (OrmFieldLabelLine(CurField.ShortLabel, CurField.LongLabel) <> '') then
        Target.Add('    ' + OrmFieldLabelLine(CurField.ShortLabel, CurField.LongLabel));
      Target.Add(SS);
      { 2.6 ORMBIND26: the stored value of a converted column is public, not published: the component stream has it already }
      if CurField.Bind.Converted then
        AddStoredProperty(NoRtti, CurField, {pInterface=}False);
    end; // for
    if NoRtti.Count > 0 then
    begin
      SectionCode.Add('  public');
      SectionCode.AddStrings(NoRtti);
    end;
  finally
    NoRtti.Free;
  end;
end; // procedure

procedure TOrmGenerator.GenerateSection1A(SectionCode: TStringList);
var
  CurField: TOrmField;
  RealType: string;
begin
  for CurField in FFieldList do
  begin
    RealType:= CurField.PropertyType;
    SectionCode.Add(Format('    function Get%s: %s;%s',
      [CurField.GetCurrentFieldName.PadRight(PAD_NAME), RealType, AccessorDirective('Get' + CurField.GetCurrentFieldName)]));
    SectionCode.Add(Format('    procedure Set%s(const Value: %s);%s',
      [CurField.GetCurrentFieldName, RealType, AccessorDirective('Set' + CurField.GetCurrentFieldName)]));
    if CurField.Bind.Converted then
    begin
      SectionCode.Add(Format('    function Get%s: %s;', [CurField.StoredName.PadRight(PAD_NAME), CurField.VAR_TYPE]));
      SectionCode.Add(Format('    procedure Set%s(const Value: %s);', [CurField.StoredName, CurField.VAR_TYPE]));
    end;
  end;
end;

{ v160 ORMGEN3 S8: a Firebird context variable as a column default ('NOW', CURRENT_TIMESTAMP, ...) is evaluated by
  the server on INSERT; it has no client-side initial value (ORM3 uCOMPHIST: NullSQLTimeStamp) }
function ServerSideDefault(const pDefault: string): Boolean;
const
  CONTEXT_VARIABLES: array [0 .. 9] of string = ('NOW', 'TODAY', 'TOMORROW', 'YESTERDAY', 'CURRENT_TIMESTAMP',
    'CURRENT_DATE', 'CURRENT_TIME', 'LOCALTIMESTAMP', 'LOCALTIME', 'CURRENT_USER');
begin
  Result:= MatchText(pDefault.Trim.DeQuotedString.Trim, CONTEXT_VARIABLES);
end;

{ v160 ORMGEN3 S8: the repository default as a Pascal literal for a column of type pVarType, '' = write none. An
  imported default may carry the domain's comment ('0 /* D_INTEGER = INTEGER */', cut off unterminated): dropped. A
  server-side default has no client value. A hex literal x'00' is $00. A quoted value on a numeric column is its number, a quoted single char
  its ordinal (BINARY(1) -> Byte), anything else none. A class column (TStringList, TPicture, ...) takes no literal. }
function DefaultLiteral(const pDefault, pVarType: string): string;
const
  NUMERIC_TYPES: array [0 .. 13] of string = ('Byte', 'ShortInt', 'SmallInt', 'Word', 'Integer', 'Cardinal', 'Int64',
    'UInt64', 'LongInt', 'LongWord', 'Double', 'Single', 'Extended', 'Currency');
  VALUE_T_TYPES: array [0 .. 3] of string = ('TDate', 'TTime', 'TDateTime', 'TSQLTimeStamp');
var
  Number: Double;
begin
  Result:= pDefault;
  var CommentAt: Integer:= Pos('/*', Result);
  if CommentAt > 0 then
    Result:= Copy(Result, 1, CommentAt - 1);
  Result:= Result.Trim;
  if (Result = '') or ServerSideDefault(Result) then
    Exit('');
  { a Firebird hex literal x'00' (BINARY columns): the Pascal hex number on a numeric column, else none }
  var Hex: TMatch:= TRegEx.Match(Result, '^[xX]''([0-9A-Fa-f]+)''$');
  if Hex.Success then
    Exit(if MatchText(pVarType, NUMERIC_TYPES) then '$' + Hex.Groups[1].Value.ToUpper else '');
  if MatchText(pVarType, NUMERIC_TYPES) and Result.StartsWith('''') then
  begin
    var Text: string:= Result.DeQuotedString;
    if TryStrToFloat(Text, Number, TFormatSettings.Invariant) then
      Exit(Text);
    Exit(if Length(Text) = 1 then 'Ord(' + QuotedStr(Text) + ')' else '');
  end;
  if pVarType.StartsWith('T', True) and not MatchText(pVarType, VALUE_T_TYPES) then
    Result:= '';
  { a text default: 'Stra'#$00DF'e' }
  if Result.StartsWith('''') then
    Result:= AsciiText(Result, '''#$%.4x''');
end;

{ 2.6 ORMRESID26: the lines region 3 held up to 2.5 for the date / time defaults of pFields (the column's own default text
  handed to StrToDateTime and its siblings), for the hand-code test of a region without a hash: a line with another literal
  was changed by hand and stays hand code. A zero time also as TableTools wrote it. }
function OldDateDefaultLines(pFields: TObjectList<TOrmField>): string;
const
  OLD_LINE = '    f%0:s:= StrToDate(%1:s);' + #13#10 + '    f%0:s:= StrToTime(%1:s);' + #13#10 + '    f%0:s:= StrToDateTime(%1:s);' + #13#10 +
    '    f%0:s:= StrToSQLTimeStamp(%1:s);' + #13#10;
var
  Lines: TStringBuilder;
begin
  Lines:= TStringBuilder.Create;
  try
    for var Field: TOrmField in pFields do
      if not Field.ISENUM and MatchText(Field.VAR_TYPE, ['TDate', 'TTime', 'TDateTime', 'TSQLTimeStamp']) then
      begin
        var Def: string:= DefaultLiteral(Field.DEFAULTVAL, Field.VAR_TYPE);
        if Def <> '' then
          Lines.Append(Format(OLD_LINE, [Field.GetCurrentFieldName, Def]));
        if (Def <> '') and ZeroTime(Def) then
          Lines.Append(Format(OLD_LINE, [Field.GetCurrentFieldName, '''0:0:0''']));
      end;
    Result:= Lines.ToString;
  finally
    Lines.Free;
  end;
end;

{ the lines of pNew as the templates up to 2.8 wrote them, for the hand-code test of a region without a hash }
function OldNilForm(const pNew: string): string;
begin
  Result:= TRegEx.Replace(pNew, '\b(?:System\.)?Assigned\(([\w.&]+)\) and\b', '($1 <> nil) and');
  Result:= TRegEx.Replace(Result, '\bnot (?:System\.)?Assigned\(([\w.&]+)\)', '$1 = nil');
  Result:= TRegEx.Replace(Result, '\b(?:System\.)?Assigned\(([\w.&]+)\)', '$1 <> nil');
  Result:= TRegEx.Replace(Result, '(?m)^(\s*var L\w+): [\w.]+:=', '$1:=');
end;

procedure TOrmGenerator.GenerateSection3(SectionCode: TStringList);
var
  CurField: TOrmField;
  Def: string;
begin
  for CurField in FFieldList do
  begin
    { 1.65 ORMT-A1 (E2b, Template spec 1.3 item 3): an enumeration starts at Low(T), whatever its column default }
    if CurField.ISENUM then
    begin
      { 2.18: Low of a number type is its least number, no start value }
      var Start: string:= NumberStart(CurField.ENUMTYPE);
      { 1.71 UPDATEORM: a SET type has no Low (E2008) }
      if Start = '' then
        Start:= Format(if IsSetTypeName(CurField.ENUMTYPE) then '%s.FromByte(0)' else 'Low(%s)', [CurField.ENUMTYPE]);
      SectionCode.Add(Format('    f%s:= %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), Start]));
      Continue;
    end;
    { 2.6 ORMBIND26: the empty value of the column's domain, whatever its default }
    if CurField.Bind.ResetRef <> '' then
    begin
      SectionCode.Add(Format('    f%s:= %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), BindRefName(CurField.Bind.ResetRef)]));
      Continue;
    end;
    { 2.5 ORMDEFTS25: an ISO date / time default is a constant that no Windows date format changes; a zero time without
      a date stays with ZeroTime below (0, NullSQLTimeStamp) }
    Def:= IsoDefaultExpression(CurField.DEFAULTVAL, CurField.VAR_TYPE);
    if Def <> '' then
    begin
      { 2.6 ORMRESID26: a real date / time value gets a name (magic-literal) }
      if Def.Contains('Encode') then
      begin
        SectionCode.Add(Format('    const %s_DEFAULT: %s = %s;', [CurField.GetCurrentFieldName, CurField.VAR_TYPE, Def]));
        Def:= CurField.GetCurrentFieldName + '_DEFAULT';
      end;
      SectionCode.Add(Format('    f%s:= %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), Def]));
      Continue;
    end;
    Def:= DefaultLiteral(CurField.DEFAULTVAL, CurField.VAR_TYPE);
    { 1.65 ORMT-A2 (A14): a zero-time default is 0, not a locale-dependent StrToDateTime('0:0:0') }
    if (Def <> '') and MatchText(CurField.VAR_TYPE, ['TTime', 'TDate', 'TDateTime']) and ZeroTime(Def) then
      SectionCode.Add(Format('    f%s:= 0;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME)]))
    else if Def <> '' then
    begin
      if CurField.VAR_TYPE.ToUpper = 'TTIME' then
        SectionCode.Add(Format('    f%s:= StrToTime(%s, FormatSettings);', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), Def]))
      else if CurField.VAR_TYPE.ToUpper = 'TDATE' then
        SectionCode.Add(Format('    f%s:= StrToDate(%s, FormatSettings);', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), Def]))
      else if CurField.VAR_TYPE.ToUpper = 'TDATETIME' then
        SectionCode.Add(Format('    f%s:= StrToDateTime(%s, FormatSettings);', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), Def]))
      else if CurField.VAR_TYPE.ToUpper = 'TSQLTIMESTAMP' then
      if ZeroTime(Def) then
        SectionCode.Add(Format('    f%s:= NullSQLTimeStamp;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME)]))
      else
        SectionCode.Add(Format('    f%s:= StrToSQLTimeStamp(%s);', [CurField.GetCurrentFieldName.PadRight(PAD_NAME),
          if Def.StartsWith('''') then Def else QuotedStr(Def)]))
      else if CurField.VAR_TYPE.ToUpper = 'DOUBLE' then
      if ZeroTime(Def) then
        SectionCode.Add(Format('    f%s:= 0;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME)]))
      else
        SectionCode.Add(Format('    f%s:= %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), Def]))
      else
        SectionCode.Add(Format('    f%s:= %s;', [CurField.GetCurrentFieldName.PadRight(PAD_NAME), Def]));
    end // if
    else
    begin
      { 1.65 ORMT-A2 (A13, Template spec 1.3 item 3): every column gets its line, not only the ones with a default }
      Def:= ResetStatement(CurField);
      if Def <> '' then
        SectionCode.Add('    ' + Def);
    end;
  end; // for
end; // procedure

function TOrmGenerator.ResetStatement(pField: TOrmField): string;
const
  ZERO_TYPES: array [0 .. 12] of string = ('Byte', 'ShortInt', 'SmallInt', 'Word', 'Integer', 'Cardinal', 'Int64', 'UInt64',
    'Double', 'Currency', 'TDate', 'TTime', 'TDateTime');
var
  Name: string;
begin
  Name:= pField.GetCurrentFieldName;
  if MatchText(pField.VAR_TYPE, ZERO_TYPES) then
    Result:= Format('f%s:= 0;', [Name.PadRight(PAD_NAME)])
  else if SameText(pField.VAR_TYPE, 'string') then
    Result:= Format('f%s:= '''';', [Name.PadRight(PAD_NAME)])
  else if SameText(pField.VAR_TYPE, 'Boolean') then
    Result:= Format('f%s:= False;', [Name.PadRight(PAD_NAME)])
  else if SameText(pField.VAR_TYPE, 'TSQLTimeStamp') then
    Result:= Format('f%s:= NullSQLTimeStamp;', [Name.PadRight(PAD_NAME)])
  else if SameText(pField.VAR_TYPE, 'TSQLTimeStampOffset') then
    Result:= Format('f%s:= NullSQLTimeStampOffset;', [Name.PadRight(PAD_NAME)])
  else if SameText(pField.VAR_TYPE, 'TBcd') then
    Result:= Format('f%s:= NullBcd;', [Name.PadRight(PAD_NAME)])
  else if SameText(pField.VAR_TYPE, 'TBytes') then
    Result:= Format('f%s:= nil;', [Name.PadRight(PAD_NAME)])
  else if SameText(pField.VAR_TYPE, 'TPicture') then
    Result:= Format('f%s.Graphic:= nil;', [Name])
  else if IsVarTypeCreatable(pField.VAR_TYPE) then
    Result:= Format('f%s.Clear;', [Name])
  else
    Result:= '';
end;

procedure TOrmGenerator.GenerateSection4(SectionCode: TStringList);
var
  CurField: TOrmField;
begin
  { 'Self.' and the typed local name both objects: right with and without a 'with' around the region }
  if FFieldList.Count > 0 then
    SectionCode.Add(Format('      var LSource: Tmc%0:s:= Tmc%0:s(Source);', [GetFieldName(FLoadedTable)]));
  for CurField in FFieldList do
    if IsVarTypeCreatable(CurField.VAR_TYPE) then
      EmitOwnedCopy(SectionCode, CurField, '      ', 'Self.f' + CurField.GetCurrentFieldName, 'LSource.' + CurField.GetCurrentFieldName, 'LSource <> Self')
    else
      EmitAssignColumn(SectionCode, CurField, '      Self.f', 'LSource.');
end;

{ 2.3 ORMN15 (v155 ORMASSIGN): the one copy line of a column that is not an owned object, shared by regions 4 and 5:
  pDest + column := pSource + column; a TBytes column is copied (Copy), never shared -- the array is reference counted,
  so a plain assignment lets an index write through one object change the other }
class procedure TOrmGenerator.EmitAssignColumn(pCode: TStringList; const pField: TOrmField; const pDest, pSource: string);
begin
  if SameText(pField.VAR_TYPE, 'TBytes') then
    pCode.Add(Format('%s%s:= Copy(%s%s);', [pDest, pField.GetCurrentFieldName.PadRight(PAD_NAME), pSource, pField.GetCurrentFieldName]))
  else
    pCode.Add(Format('%s%s:= %s%s;', [pDest, pField.GetCurrentFieldName.PadRight(PAD_NAME), pSource, pField.StoredName.PadRight(PAD_NAME)]));
end;

class procedure TOrmGenerator.EmitOwnedCopy(pCode: TStringList; const pField: TOrmField; const pIndent, pDest, pSource, pGuard: string);
begin
  pCode.Add(Format('%sif Assigned(%s) and (%s) then', [pIndent, pDest, pGuard]));
  if SameText(pField.VAR_TYPE, STPicture) then
  begin
    pCode.Add(pIndent + 'begin');
    pCode.Add(Format('%s  %s.Size:= 0;', [pIndent, pDest]));
    pCode.Add(Format('%s  if Assigned(%s) then', [pIndent, pSource]));
    pCode.Add(pIndent + '  begin');
    pCode.Add(Format('%s    var LPos: Int64:= %s.Position;', [pIndent, pSource]));
    pCode.Add(Format('%s    %s.CopyFrom(%s, 0);', [pIndent, pDest, pSource]));
    pCode.Add(Format('%s    %s.Position:= LPos;', [pIndent, pSource]));
    pCode.Add(Format('%s    %s.Position:= 0;', [pIndent, pDest]));
    pCode.Add(pIndent + '  end;');
    pCode.Add(pIndent + 'end;');
  end
  else
  begin
    pCode.Add(Format('%s  if Assigned(%s) then', [pIndent, pSource]));
    pCode.Add(Format('%s    %s.Assign(%s)', [pIndent, pDest, pSource]));
    pCode.Add(pIndent + '  else');
    { a TPicture has no Clear: it is emptied by dropping its graphic }
    if SameText(pField.VAR_TYPE, 'TPicture') then
      pCode.Add(Format('%s    %s.Graphic:= nil;', [pIndent, pDest]))
    else
      pCode.Add(Format('%s    %s.Clear;', [pIndent, pDest]));
  end;
end;

procedure TOrmGenerator.GenerateSection5(SectionCode: TStringList);
var
  CurField: TOrmField;
begin
  { 2.3 ORMN15 (v155 ORMASSIGN): a nil interface is refused with EConvertError (TPersistent.Assign's answer to a source it
    cannot take), not an access violation on the first column }
  if FFieldList.Count > 0 then
  begin
    SectionCode.Add('    if not Assigned(Value) then');
    SectionCode.Add(Format('      raise EConvertError.Create(''Tmc%s.Assign: the source row is nil'');', [GetFieldName(FLoadedTable)]));
  end;
  { an owned column: the content, not the other object's list; Value is an interface, so the alias test is by instance }
  for CurField in FFieldList do
    if IsVarTypeCreatable(CurField.VAR_TYPE) then
    begin
      SectionCode.Add(Format('    var L%0:s: %1:s:= Value.%0:s;', [CurField.GetCurrentFieldName, CurField.VAR_TYPE]));
      EmitOwnedCopy(SectionCode, CurField, '    ', 'Self.f' + CurField.GetCurrentFieldName, 'L' + CurField.GetCurrentFieldName, Format('Self.f%s <> L%s', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName]));
    end
    else
      EmitAssignColumn(SectionCode, CurField, '    f', 'Value.');
end;

procedure TOrmGenerator.GenerateSection6(SectionCode: TStringList);
var
  CurField: TOrmField;
  HasOwned: Boolean;
begin
  { see GenerateSection4 }
  HasOwned:= False;
  if FFieldList.Count > 0 then
    SectionCode.Add(Format('      var LDest: Tmc%0:s:= Tmc%0:s(Dest);', [GetFieldName(FLoadedTable)]));
  for CurField in FFieldList do
    if IsVarTypeCreatable(CurField.VAR_TYPE) then
    begin
      HasOwned:= True;
      EmitOwnedCopy(SectionCode, CurField, '      ', 'LDest.' + CurField.GetCurrentFieldName, 'Self.f' + CurField.GetCurrentFieldName, 'LDest <> Self');
    end
    else
      SectionCode.Add(Format('      LDest.%s:= Self.f%s;', [CurField.StoredName.PadRight(PAD_NAME), CurField.GetCurrentFieldName.PadRight(PAD_NAME)]));
  { the property setters of the other columns set Modified; an owned column has none }
  if HasOwned then
    SectionCode.Add('      LDest.Modified:= True;');
end;

{ 2.6 ORMBIND26: the four accessors of a converted column. The property converts; setting the value it just showed changes
  nothing (stored -> T -> stored may differ in the last bits). X_Stored gives and takes the stored value as it is }
procedure AddConvertedAccessors(pCode: TStrings; pField: TOrmField; const pClass: string);
begin
  var Name: string:= pField.GetCurrentFieldName;
  var ReadName: string:= BindRefName(pField.Bind.ReadRef);
  pCode.Add(Format('function %s.Get%s: %s;', [pClass, Name, pField.PropertyType]));
  pCode.Add('begin');
  pCode.Add(Format('  result:= %s(f%s);', [ReadName, Name]));
  pCode.Add('end;');
  pCode.Add(' ');
  pCode.Add(Format('procedure %s.Set%s(const Value: %s);', [pClass, Name, pField.PropertyType]));
  pCode.Add('begin');
  pCode.Add(Format('  if %s(Value, %s(f%s)) then', [BindRefName(pField.Bind.SameRef), ReadName, Name]));
  pCode.Add('    Exit;');
  pCode.Add(Format('  f%s:= %s(Value);', [Name, BindRefName(pField.Bind.WriteRef)]));
  pCode.Add('  FModified:= True;');
  pCode.Add('end;');
  pCode.Add(' ');
  pCode.Add(Format('function %s.Get%s: %s;', [pClass, pField.StoredName, pField.VAR_TYPE]));
  pCode.Add('begin');
  pCode.Add(Format('  result:= f%s;', [Name]));
  pCode.Add('end;');
  pCode.Add(' ');
  pCode.Add(Format('procedure %s.Set%s(const Value: %s);', [pClass, pField.StoredName, pField.VAR_TYPE]));
  pCode.Add('begin');
  pCode.Add(Format('  f%s:= Value;', [Name]));
  pCode.Add('  FModified:= True;');
  pCode.Add('end;');
  pCode.Add(' ');
end;

procedure TOrmGenerator.GenerateSection7(SectionCode: TStringList; const TableId: string);
var
  CurField: TOrmField;
  RealType: string;
begin
  for CurField in FFieldList do
  begin
    if CurField.Bind.Converted then
    begin
      AddConvertedAccessors(SectionCode, CurField, 'Tmc' + TableId);
      Continue;
    end;
    RealType:= CurField.PropertyType;
    SectionCode.Add(Format('function Tmc%s.Get%s: %s;', [TableId, CurField.GetCurrentFieldName, RealType]));
    SectionCode.Add('begin');
    SectionCode.Add(Format('  result:= f%s;', [CurField.GetCurrentFieldName]));
    SectionCode.Add('end;');
    SectionCode.Add(' '   );
    SectionCode.Add(Format('procedure Tmc%s.Set%s(const Value: %s);', [TableId, CurField.GetCurrentFieldName, RealType]));
    SectionCode.Add('begin');
    { 1.65 ORMT-A2 (A5 / A9 / A7, Template spec 1.3 item 7): an owned object takes the content, an array a copy }
    if IsVarTypeCreatable(CurField.VAR_TYPE) then
      EmitOwnedCopy(SectionCode, CurField, '  ', 'f' + CurField.GetCurrentFieldName, 'Value', Format('f%s <> Value', [CurField.GetCurrentFieldName]))
    else if SameText(CurField.VAR_TYPE, 'TBytes') then
      SectionCode.Add(Format('  f%s:= Copy(Value);', [CurField.GetCurrentFieldName]))
    else
      SectionCode.Add(Format('  f%s:= Value;', [CurField.GetCurrentFieldName]));
    SectionCode.Add('  FModified:= True;');
    SectionCode.Add('end;'               );
    SectionCode.Add(' '                  );
  end; // for
end; // procedure

procedure TOrmGenerator.GenerateSection8A(SectionCode: TStringList; const TableName0: string);
var
  CurField: TOrmField;
  I       : Integer;
  S       : string;
  SBFields: TStringBuilder;
  SBKeys  : TStringBuilder;
begin
  SBFields:= TStringBuilder.Create(' ');
  SBKeys  := TStringBuilder.Create(' ');
  try
    if FKeyFields.Count > 0 then
    begin
      SBKeys.Append(' WHERE (');
      for I:= 0 to FKeyFields.Count - 1 do
      begin
        if I > 0 then
          SBKeys.Append(' AND ');
        SBKeys.Append(Format(' (%s = :%s) ', [SqlName(FKeyFields[I]), FieldIdent(FKeyFields[I])]));
      end;
      SBKeys.Append(' )');
    end;
    SectionCode.Add('     QRYLoad.SQL.Clear;');
    SectionCode.Add('     QRYLoad.SQL.Add(''SELECT '');');

    for CurField in FFieldList do
    begin
      if SBFields.Length > 1 then
        SBFields.Append(', ');
      { 2.11: FireDAC reads the exponent of a DECFLOAT as a part of nothing, so 1E-7 came back as another number }
      SBFields.Append(Format(if CurField.IsDecFloatBcd then ' CAST(%s AS VARCHAR(42)) AS %s' else ' %s AS %s',
        [SqlName(CurField.FIELD_NAME), SqlName(CurField.GetCurrentFieldName)]));
    end;
    if SBFields.Length <= MAX_LITERAL_CHUNK then
      SectionCode.Add(Format('     QRYLoad.SQL.Add(''%s'');', [SBFields.ToString]))
    else
    begin
      S:= ToLiteral(SBFields);
      SectionCode.Add(Format('     var sTmp: string := %s;', [S]));
      SectionCode.Add('     QRYLoad.SQL.Add(sTmp);')
    end;
    SectionCode.Add(Format('     QRYLoad.SQL.Add(''FROM %s'');', [SqlName(TableName0)]));
    SectionCode.Add(Format('     QRYLoad.SQL.Add(''%s'');', [SBKeys.ToString]));
    SectionCode.Add('      QRYLoad.Prepare;');
  finally
    SBKeys.Free;
    SBFields.Free;
  end; // try
end; // procedure

procedure TOrmGenerator.GenerateSection8(SectionCode: TStringList; const TableName0: string);
var
  CurField: TOrmField;
  I       : Integer;
  ReadFrom: Integer;
begin
  { v159 ORMGEN2 S4: in a thin unit region 8 is ReadRow -- the base class checks, opens and closes }
  if FThin then
  begin
    EmitRowReads(SectionCode);
    Exit;
  end;
  { 1.65 ORMT-A2 (A16 = M4): an enumeration key has no "not set" value -- its first ordinal is a valid key, so it is
    not tested (ordinals are wire and DB values: the test changes, never the enumeration) }
  if FKeyFields.Count > 0 then
  begin
    SectionCode.Add('      var STmp: string := '''';');
    for I:= 0 to FKeyFields.Count - 1 do
    begin
      CurField:= LocateField(FKeyFields[I]);
      if CurField.ISENUM then
        Continue;
      if SameText(CurField.VAR_TYPE, 'TBytes') then
      begin
        SectionCode.Add(Format('      if Length(Obj.%s) = 0 then', [FieldIdent(FKeyFields[I])]));
        SectionCode.Add(Format('        STmp := if STmp <> '''' then STmp + '', %s'' else ''%s'';', [FieldIdent(FKeyFields[I]), FieldIdent(FKeyFields[I])]));
      end
      else if (CurField.FIELD_AS_TYPE.ToLower = 'asinteger') or (CurField.FIELD_AS_TYPE.ToLower = 'aslargeint') or
      (CurField.FIELD_AS_TYPE.ToLower = 'assmallint') or (CurField.FIELD_AS_TYPE.ToLower = 'asbyte') then
      begin
        SectionCode.Add(Format('      if Obj.%s <= 0 then', [FieldIdent(FKeyFields[I])]));
        SectionCode.Add(Format('        STmp := if STmp <> '''' then STmp + '', %s'' else ''%s'';', [FieldIdent(FKeyFields[I]), FieldIdent(FKeyFields[I])]));
      end
      else if (CurField.FIELD_AS_TYPE.ToLower = 'asstring') or (CurField.FIELD_AS_TYPE.ToLower = 'aswidestring') then
      begin
        SectionCode.Add(Format('      if Length(Trim(Obj.%s)) = 0 then', [FieldIdent(FKeyFields[I])]));
        SectionCode.Add(Format('        STmp := if STmp <> '''' then STmp + '', %s'' else ''%s'';', [FieldIdent(FKeyFields[I]), FieldIdent(FKeyFields[I])]));
      end;
    end; // for
    SectionCode.Add('      if STmp <> '''' then');
    SectionCode.Add(Format('        raise EUndefinedKeyValue.CreateFmt(''Key field(s) <%%s> are not set. Cannot Load from %s'', [STmp]);', [TableName0]));
    for I:= 0 to FKeyFields.Count - 1 do
    begin
      CurField:= LocateField(FKeyFields[I]);
      if CurField.ISENUM and SameText(EnumToStored(CurField), '.ToByte') then { 2.5 ORMBINDTS25: .AsByte raises on BINARY(1) }
        SectionCode.Add('      ' + BindOneByte(CurField, 'QRYLoad.ParamByName(''' + FieldIdent(FKeyFields[I]) + ''')', FieldIdent(FKeyFields[I]) + '.ToByte'))
      else if CurField.ISENUM then
        SectionCode.Add(Format('      QRYLoad.ParamByName(''%s'').%s:= Obj.%s%s ;', [FieldIdent(FKeyFields[I]), ParamAccessor(CurField),
          FieldIdent(FKeyFields[I]), EnumToStored(CurField)]))
      else if BindKeyByType(CurField, 'QRYLoad.ParamByName(''' + FieldIdent(FKeyFields[I]) + ''')', FieldIdent(FKeyFields[I])) <> '' then
        SectionCode.Add('      ' + BindKeyByType(CurField, 'QRYLoad.ParamByName(''' + FieldIdent(FKeyFields[I]) + ''')', FieldIdent(FKeyFields[I])))
      else
      begin
        AddRangeCheck(SectionCode, CurField, '      ', FieldIdent(FKeyFields[I]));
        SectionCode.Add(Format('      QRYLoad.ParamByName(''%s'').%s:= Obj.%s ;', [FieldIdent(FKeyFields[I]), ParamAccessor(CurField), FieldIdent(FKeyFields[I])]))
      end
    end;
  end; // if
  { v158 ORMGEN S3 (dataset-open-without-close): the query is closed in a finally once the row is read }
  SectionCode.Add('      QRYLoad.Open;');
  SectionCode.Add('      try');
  { 1.65 ORMT-A2 (A15 = H5): a miss leaves the object as it was -- the row is read only when there is one }
  SectionCode.Add('        result:= not qryLoad.IsEmpty;');
  SectionCode.Add('        if result then');
  ReadFrom:= SectionCode.Count;
  EmitRowReads(SectionCode);
  for I:= ReadFrom to SectionCode.Count - 1 do
    SectionCode[I]:= '    ' + SectionCode[I];
  { 2.6 ORMRESID26: a table of one column has one statement here, no block (redundant-begin-end) }
  if SectionCode.Count - ReadFrom <> 1 then
  begin
    SectionCode.Insert(ReadFrom, '        begin');
    SectionCode.Add('        end;');
  end;
  SectionCode.Add('      finally');
  SectionCode.Add('        QRYLoad.Close;');
  SectionCode.Add('      end;');
end; // procedure

{ 2.6 ORMINST26: region 9A of a table with a TIMESTAMP WITH TIME ZONE column; False = no such column (or no key): the
  UPDATE OR INSERT stays. FireDAC gives such a value cut to 1 ms and without its region name, and UPDATE OR INSERT cannot name
  the stored value: a MERGE keeps the stored one while it reads as the parameter (same millisecond, same offset).
  Every parameter stands once, in the order of the column list: region 9 binds them by index, and update-orm may keep a
  hand-edited region 9 or 9A beside a new other one. }
function TOrmGenerator.EmitInstantSave(pCode: TStringList; const pTable: string): Boolean;
const
  STORED = 'T.%0:s = CASE WHEN DATEDIFF(MILLISECOND FROM N.%0:s TO T.%0:s) BETWEEN 0 AND 0.9 ' +
    'AND EXTRACT(TIMEZONE_HOUR FROM T.%0:s) = EXTRACT(TIMEZONE_HOUR FROM N.%0:s) ' +
    'AND EXTRACT(TIMEZONE_MINUTE FROM T.%0:s) = EXTRACT(TIMEZONE_MINUTE FROM N.%0:s) THEN T.%0:s ELSE N.%0:s END';

  function IsKey(pField: TOrmField): Boolean;
  begin
    Result:= IndexStr(pField.FIELD_NAME, FKeyFields.ToArray) >= 0;
  end;

  function IsInstant(pField: TOrmField): Boolean;
  begin
    Result:= not pField.ISENUM and SameText(pField.VAR_TYPE, 'TSQLTimeStampOffset');
  end;

  { one line per item, joined by pSeparator }
  procedure AddList(const pItems: TArray<string>; const pSeparator: string);
  begin
    for var I: Integer:= 0 to High(pItems) do
      pCode.Add(Format('    QRYSave.CommandText.Add(''  %s%s'');', [pItems[I], if I < High(pItems) then pSeparator else '']));
  end;

begin
  var Sources, Matches, Changes, Names, Values: TArray<string>;
  Result:= False;
  for var Field: TOrmField in FFieldList do
  begin
    if Field.ReadOnly then
      Continue;
    var Name: string:= SqlName(Field.FIELD_NAME);
    Result:= Result or (IsInstant(Field) and not IsKey(Field));
    Sources:= Sources + [Format('CAST(:%s AS TYPE OF COLUMN %s.%s) AS %2:s', [Field.GetCurrentFieldName, SqlName(pTable), Name])];
    if IsKey(Field) then
      Matches:= Matches + [Format('T.%0:s = N.%0:s', [Name])]
    else
      Changes:= Changes + [Format(if IsInstant(Field) then STORED else 'T.%0:s = N.%0:s', [Name])];
    Names:= Names + [Name];
    Values:= Values + ['N.' + Name];
  end;
  Result:= Result and (Matches <> nil);
  if not Result then
    Exit;
  pCode.Add(Format('    QRYSave.CommandText.Add(''MERGE INTO %s T USING (SELECT'');', [SqlName(pTable)]));
  AddList(Sources, ',');
  pCode.Add('    QRYSave.CommandText.Add(''FROM RDB$DATABASE) N ON'');');
  AddList(Matches, ' AND');
  pCode.Add('    QRYSave.CommandText.Add(''WHEN MATCHED THEN UPDATE SET'');');
  AddList(Changes, ',');
  pCode.Add('    QRYSave.CommandText.Add(''WHEN NOT MATCHED THEN INSERT ('');');
  AddList(Names, ',');
  pCode.Add(Format('    QRYSave.CommandText.Add('')%s VALUES ('');', [if NeedsOverriding then ' ' + OVERRIDING else '']));
  AddList(Values, ',');
  pCode.Add('    QRYSave.CommandText.Add('')'');');
  pCode.Add('      QRYSave.Prepare;');
end;

procedure TOrmGenerator.GenerateSection9A(SectionCode: TStringList; const TableName0: string);
var
  CurField: TOrmField;
  I       : Integer;
  S       : string;
  SBFields: TStringBuilder;
  SBKeys  : TStringBuilder;
  SBValues: TStringBuilder;
begin
  if EmitInstantSave(SectionCode, TableName0) then
    Exit;

  { 2.11: Firebird looks for the row by the primary key of the table; a key only the repository knows has to be named }
  SBKeys  := TStringBuilder.Create('MATCHING (');
  SBFields:= TStringBuilder.Create('('         );
  SBValues:= TStringBuilder.Create(VALUES_OPEN);
  try
    if FKeyFields.Count > 0 then
    begin
      for I:= 0 to FKeyFields.Count - 1 do
      begin
        if I > 0 then
          SBKeys.Append(', ');
        SBKeys.Append(SqlName(FKeyFields[I]));
      end;
      SBKeys.Append(')');
    end;

    for CurField in FFieldList do
    begin
      if CurField.ReadOnly then
        Continue;
      if SBFields.Length > 1 then
        SBFields.Append(', ');
      if SBValues.Length > Length(VALUES_OPEN) then
        SBValues.Append(', ');
      SBFields.Append(SqlName(CurField.FIELD_NAME));
      SBValues.Append(':' + CurField.GetCurrentFieldName);
    end;
    SBFields.Append(')');
    SBValues.Append(')');

    { 2.11: Firebird refuses UPDATE OR INSERT for a table without a key, so each Save of such a row adds one }
    SectionCode.Add(Format('    QRYSave.CommandText.Add(''%sINSERT INTO %s'');',
      [if FKeyFields.Count > 0 then 'UPDATE OR ' else '', SqlName(TableName0)]));
    if SBFields.Length < MAX_LITERAL_CHUNK then
      SectionCode.Add(Format('    QRYSave.CommandText.Add(''  %s'');', [SBFields.ToString]))
    else
    begin
      S:= ToLiteral(SBFields);
      SectionCode.Add(Format('     var sTmp: string := %s;', [S]));
      SectionCode.Add('     QRYSave.CommandText.Add(sTmp);')
    end;
    if NeedsOverriding then
      SectionCode.Add(Format('    QRYSave.CommandText.Add(''  %s'');', [OVERRIDING]));
    if SBValues.Length < MAX_LITERAL_CHUNK then
      SectionCode.Add(Format('    QRYSave.CommandText.Add(''  %s'');', [SBValues.ToString]))
    else
    begin
      S:= ToLiteral(SBValues);
      SectionCode.Add(Format('     var sTmp2: string := %s;', [S]));
      SectionCode.Add('     QRYSave.CommandText.Add(sTmp2);')
    end;
    if FOwnKey then
      SectionCode.Add(Format('    QRYSave.CommandText.Add(%s);', [ToLiteral(SBKeys)]));
    SectionCode.Add('      QRYSave.Prepare;');
  finally
    SBKeys.Free;
    SBFields.Free;
    SBValues.Free;
  end; // try
end; // procedure

procedure TOrmGenerator.GenerateSection9(SectionCode: TStringList; const TableName0: string);
var
  CurField    : TOrmField;
  I           : Integer;
  HasNonGenKey: Boolean;
begin
  { v159 ORMGEN2 S4: in a thin unit region 9 is WriteParams -- the keys are region 9K }
  if FThin then
  begin
    EmitSaveParams(SectionCode);
    Exit;
  end;
  if FKeyFields.Count > 0 then
  begin
    HasNonGenKey:= False;
    for I:= 0 to FKeyFields.Count - 1 do
    begin
      CurField:= LocateField(FKeyFields[I]);
      if FKeyGens[I] <> '' then
      begin
        SectionCode.Add(Format('      if Obj.%s <= 0 then', [CurField.GetCurrentFieldName]));
        SectionCode.Add(Format('        Obj.%s:= %s;' , [CurField.GetCurrentFieldName, ForProperty(CurField, DrawSequence(FKeyGens[I]))]));
      end
      else
        HasNonGenKey:= HasNonGenKey or not CurField.Identity;
    end;
    if HasNonGenKey then
    begin
      SectionCode.Add('      var STmp: string := '''';');
      for I:= 0 to FKeyFields.Count - 1 do
      begin
        if FKeyGens[I] = '' then
        begin
          CurField:= LocateField(FKeyFields[I]);
          if CurField.ISENUM or CurField.Identity then
            Continue { A16: see GenerateSection8 }
          else if (CurField.FIELD_AS_TYPE.ToLower = 'asinteger') or (CurField.FIELD_AS_TYPE.ToLower = 'aslargeint') or (CurField.FIELD_AS_TYPE.ToLower = 'assmallint') then
          begin
            SectionCode.Add(Format('      if Obj.%s <= 0 then', [CurField.GetCurrentFieldName]));
            SectionCode.Add(Format('        STmp := if STmp <> '''' then STmp + '', %s'' else ''%s'';', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName]));
          end
          else if (CurField.FIELD_AS_TYPE.ToLower = 'asstring') or (CurField.FIELD_AS_TYPE.ToLower = 'aswidestring') then
          begin
            SectionCode.Add(Format('      if Length(Trim(Obj.%s)) = 0 then', [CurField.GetCurrentFieldName]));
            SectionCode.Add(Format('        STmp := if STmp <> '''' then STmp + '', %s'' else ''%s'';', [CurField.GetCurrentFieldName, CurField.GetCurrentFieldName]));
          end;
        end;
      end; // for
      SectionCode.Add('      if STmp <> '''' then');
      SectionCode.Add(Format('        raise EUndefinedKeyValue.CreateFmt(''Key field(s) <%%s> are not set. Cannot Save to %s'', [STmp]);', [TableName0]));
    end; // if
  end; // if
  EmitIdentityDraws(SectionCode, '      ');
  EmitSaveParams(SectionCode);
end; // procedure

procedure TOrmGenerator.EmitSaveParams(pCode: TStringList);
var
  CurField: TOrmField;
  I: Integer;
  SectionCode: TStringList;
begin
  SectionCode:= pCode;
  I:= 0;
  for CurField in FFieldList do
  begin
    if CurField.ReadOnly then
      Continue;
    if CurField.VAR_TYPE = STPicture then
    begin
      { 2.7: a parameter is no TField -- the cast to TBlobField of 2.6 made Save fail with an access violation. An empty stream is
        what Load makes of NULL }
      if not CurField.NotNull then
        SectionCode.Add(Format('      if Obj.%s.Size = 0 then QRYSave.Params[%d].Clear else', [CurField.GetCurrentFieldName, I]));
      SectionCode.Add(Format('      QRYSave.Params[%0:d].LoadFromStream(Obj.%1:s, QRYSave.Params[%0:d].DataType);', [I, CurField.GetCurrentFieldName]));
    end
    else if CurField.ISENUM and (EnumToStored(CurField) = '.ToInteger') then
      { 1.65 ORMT-A1 (E2b): a SMALLINT / INTEGER enumeration column takes its integer, as its row read does }
      SectionCode.Add(Format('      QRYSave.Params[%d].%s:= Obj.%s.ToInteger ;', [I, ParamAccessor(CurField), CurField.GetCurrentFieldName]))
    else if CurField.ISENUM then
      { 2.5 ORMBINDTS25: a one-byte (BINARY(1)) enumeration takes Set1Byte in either save form -- the legacy
        '.AsByte:= Obj.X.ToByte' raises FireDAC [Stan]-19 on such a parameter; update-orm reads that old line as
        generator output (OrmLegacyForm 'enum-asbyte') and replaces it }
      SectionCode.Add('      ' + BindOneByte(CurField, Format('QRYSave.Params[%d]', [I]), CurField.GetCurrentFieldName + '.ToByte'))
    else if CurField.Bind.SaveRef <> '' then
      { 2.6 ORMBIND26: the save routine of the column's domain, in either save form }
      SectionCode.Add(Format('      %s(QRYSave.Params[%d], Obj.%s);', [BindRefName(CurField.Bind.SaveRef), I, CurField.StoredName]))
    else if (CurField.VAR_TYPE.ToUpper = 'TSQLTIMESTAMP') and (FTimeStampBind <> '') then
      { 2.5 ORMBINDTS25 (opt-in): the project's own binding routine, in either save form }
      SectionCode.Add(Format('      %s(QRYSave.Params[%d], Obj.%s);', [BindRefName(FTimeStampBind), I, CurField.StoredName]))
    else if (CurField.VAR_TYPE.ToUpper = 'TSQLTIMESTAMP') and (FSaveForm = osfLegacy) then
      SectionCode.Add(Format('      QRYSave.Params[%d].AsSQLTimeStamp:= Obj.%s;', [I, CurField.StoredName]))
    else if CurField.VAR_TYPE.ToUpper = 'TSQLTIMESTAMP' then
    begin
      SectionCode.Add(Format('      if Obj.%s.Year = 0 then QRYSave.Params[%d].Clear', [CurField.StoredName, I]));
      SectionCode.Add(Format('      else QRYSave.Params[%d].AsSQLTimeStamp:= Obj.%s;', [I, CurField.StoredName]));
    end
    else if SameText(CurField.VAR_TYPE, 'TSQLTimeStampOffset') then
    begin
      { 2.6 ORMINST26: '.Value:=' takes no TSQLTimeStampOffset (E2010); a zero record is no moment, as for a TSQLTimeStamp.
        2.11: in the legacy form too, for --timestamp-bind takes no such column }
      SectionCode.Add(Format('      if Obj.%s.Year = 0 then QRYSave.Params[%d].Clear', [CurField.StoredName, I]));
      SectionCode.Add(Format('      else QRYSave.Params[%d].AsSQLTimeStampOffset:= Obj.%s;', [I, CurField.StoredName]));
    end
    else if CurField.VAR_TYPE.ToUpper = 'BYTE' then
      SectionCode.Add('      ' + BindOneByte(CurField, Format('QRYSave.Params[%d]', [I]), CurField.StoredName))
    else if CurField.VAR_TYPE.ToUpper = 'TBYTES' then
      SectionCode.Add('      ' + BindByteArray(CurField, Format('QRYSave.Params[%d]', [I]), CurField.StoredName))
    else if CurField.VAR_TYPE.ToUpper = 'TSTRINGLIST' then
      { 2.20: a list set by hand for a CHAR / VARCHAR or a BLOB of sub type 0: its parameter is no memo }
      SectionCode.Add(Format('      QRYSave.Params[%d].%s:= Obj.%s.Text;',
        [I, if (CurField.FbType > 0) and (CurField.RawBlob or not FbIsBlob(CurField.FbType)) then 'Value' else if FSaveForm <> osfLegacy then 'AsWideMemo' else if FbAccessorRetypes(CurField.FbType, 'AsString') then 'Value' else 'AsString',
        CurField.StoredName]))
    else if CurField.VAR_TYPE.ToUpper = 'TPICTURE' then
      SectionCode.Add(Format('     SaveImageField(qrySave, QRYSave.Params[%d], Obj.%s);', [I, CurField.StoredName]))
    else if CurField.VAR_TYPE.ToUpper = 'TBCD' then
      SectionCode.Add('      ' + BindBcd(CurField, Format('QRYSave.Params[%d]', [I]), CurField.StoredName))
    else
    begin
      { B33 (1.52): the FIELD_AS_TYPE accessor (TableTools before 2026-05-19), the form every
        ORM3 _SERVER unit carries, so update-orm leaves them unchanged -- except a DATE / TIME / SMALLINT column (ParamAccessor) }
      AddRangeCheck(SectionCode, CurField, '      ', CurField.StoredName);
      SectionCode.Add(Format('      QRYSave.Params[%d].%s:= %s ;',
        [I, if FSaveForm = osfLegacy then ParamAccessor(CurField) else 'Value',
        if FbIsSingle(CurField.FbType) and SameText(CurField.VAR_TYPE, 'double') then Format('FitSingle(Obj.%0:s, ''%0:s'')', [CurField.StoredName])
        else 'Obj.' + CurField.StoredName]));
    end;
    Inc(I);
  end; // for
end; // procedure

{ TableTools UpdateFileRegions: the per-id dispatch. Ids 12 and 13 fall through to "nothing"
  on purpose: TableTools' GenerateSection12 / 13 only build a string they never add (the lines
  that used it are commented out there), so both regions come out empty. }
procedure TOrmGenerator.GenerateRegion(const pRegionId: string; pIsInterface: Boolean; pCode: TStringList);
var
  TableId: string;
begin
  TableId:= OrmIdentifier(FLoadedTable);
  if pRegionId = '2' then  // dl:ok string-if-chain@6f9a -- the order and form of the original dispatch are kept so both can be compared line by line; one call per region, no loop
  begin
    if pIsInterface then
      GenerateSection2I(pCode)
    else
      GenerateSection2P(pCode);
  end
  else if pRegionId = '1' then
    GenerateSection1(pCode)
  else if pRegionId = '1A' then
    GenerateSection1A(pCode)
  else if pRegionId = '3' then
    GenerateSection3(pCode)
  else if pRegionId = '4' then
    GenerateSection4(pCode)
  else if pRegionId = '5' then
    GenerateSection5(pCode)
  else if pRegionId = '6' then
    GenerateSection6(pCode)
  else if pRegionId = '7' then
    GenerateSection7(pCode, TableId)
  else if pRegionId = '8' then
    GenerateSection8(pCode, FLoadedTable)
  else if pRegionId = '9' then
    GenerateSection9(pCode, FLoadedTable)
  else if pRegionId = '8A' then
    GenerateSection8A(pCode, FLoadedTable)
  else if pRegionId = '9A' then
    GenerateSection9A(pCode, FLoadedTable)
  else if pRegionId = '10' then
    GenerateSection10(pCode)
  else if pRegionId = '11' then
    GenerateSection11(pCode)
  else if pRegionId = '14' then
    GenerateSection14(pCode)
  else if pRegionId = '15' then
    GenerateSection15(pCode)
  else if pRegionId = 'CL-KEY' then
    GenerateCLSectionKEY(pCode, FLoadedTable)
  else if pRegionId = 'CL-LOAD' then
    GenerateCLSectionLOAD(pCode, FLoadedTable)
  else if pRegionId = 'CL-SAVE' then
    GenerateCLSectionSAVE(pCode, FLoadedTable)
  else if pRegionId = 'CL-DEL' then
    GenerateCLSectionDEL(pCode, FLoadedTable)
  else if pRegionId = 'CL-NEXTID' then
    GenerateCLSectionNEXTID(pCode, FLoadedTable, NumberSource <> '', NumberSource)
  else if pRegionId = ORM_NEW_KEY_REGION then
    GenerateCLSectionNEWKEY(pCode)
  else if pRegionId = '8K' then
    GenerateSection8K(pCode)
  else if pRegionId = '9K' then
    GenerateSection9K(pCode)
  else if pRegionId = '16' then
    GenerateSection16(pCode)
  else if pRegionId = '17' then
    GenerateSection17(pCode)
  else if pRegionId = '18' then
    GenerateSection18(pCode)
  else if pRegionId = '19' then
    GenerateSection19(pCode);
end;

{ The ids GenerateRegion knows, as an array of the size a caller wants. }
function KnownRegionIds: TArray<string>;
begin
  Result:= nil;
  for var Id: string in REGION_IDS do
    Result:= Result + [Id];
end;

{ The regions of a unit, or EOrmRegionError. }
function TrustedRegions(const pText: string): TArray<TDlfrRegion>;
var
  Reason: string;
begin
  Reason:= ReadOrmRegions(pText, KnownRegionIds, Result);
  if Reason <> '' then
    raise EOrmRegionError.Create(Reason);
end;

{ 1.55 UPDORM Q2: a generated unit with the hash of each numbered region's body in its start marker, so update-orm
  over a fresh gen-orm unit changes nothing and can tell a later hand edit. }
function StampOrmRegions(const pText: string): string;
var
  Region: TDlfrRegion;
  SB: TStringBuilder;
  Kept: Integer;
begin
  SB:= TStringBuilder.Create;
  try
    Kept:= 1;
    for Region in TrustedRegions(pText) do
    begin
      SB.Append(Copy(pText, Kept, Region.Start.Start - Kept)).Append(OrmStartMarker(Region.Start.RegionName, Region.Content(pText)));
      Kept:= Region.Start.Finish;
    end;
    Result:= SB.Append(Copy(pText, Kept, MaxInt)).ToString;
  finally
    SB.Free;
  end;
end;

function OrmRegionIds(const pText: string): TArray<string>;
var
  Region: TDlfrRegion;
begin
  Result:= nil;
  for Region in TrustedRegions(pText) do
    Result:= Result + [Region.Id];
end;

{ Lines removed plus lines added between two texts: a longest-common-subsequence line diff. }
function DifferingLines(const pOld, pNew: string): Integer;
var
  OldL, NewL: TArray<string>;
  Prev, Cur: TArray<Integer>;
  I, J: Integer;
begin
  OldL:= OrmSplitLines(pOld);
  NewL:= OrmSplitLines(pNew);
  SetLength(Prev, Length(NewL) + 1);
  SetLength(Cur, Length(NewL) + 1);
  for I:= 1 to Length(OldL) do
  begin
    for J:= 1 to Length(NewL) do
      Cur[J]:= if OldL[I - 1] = NewL[J - 1] then Prev[J - 1] + 1 else (if Prev[J] > Cur[J - 1] then Prev[J] else Cur[J - 1]);
    Prev:= Copy(Cur);
  end;
  Result:= Length(OldL) + Length(NewL) - 2 * Prev[Length(NewL)];
end;

const
  { v158 ORMGEN S1 / S2: the template parameter names (0..2) and _SERVER field names (3..5) the region
    generators write (TableTools), the v2 names of a fresh unit, and the declarations update-orm reads
    the unit's own name from. A field is renamed case-insensitively (the templates spell it qryLoad
    once); a parameter case-sensitively (an upper-case column such as SOURCE is not the parameter). }
  LEGACY_PARAM_NAMES: array [0 .. 5] of string = ('Obj', 'Source', 'Dest', 'QRYLoad', 'QRYSave', 'CmdNextID');
  FRESH_PARAM_NAMES: array [0 .. 5] of string = ('pObj', 'pSource', 'pDest', 'FQryLoad', 'FQrySave', 'FCmdNextID');
  PARAM_HEADER_PATTERNS: array [0 .. 5] of string = (
    '(?i)\bTDataService_\w+\.\w+\(\s*const\s+(\w+)\s*:\s*Imc\w+\s*\)',
    '(?i)\bTmc\w+\.Assign\(\s*(\w+)\s*:\s*(?:System\.Classes\.)?TPersistent\s*\)',
    '(?i)\bTmc\w+\.AssignTo\(\s*(\w+)\s*:\s*(?:System\.Classes\.)?TPersistent\s*\)',
    '(?im)^\s*(F?QRYLoad)\s*:\s*TFDQuery\b',
    '(?im)^\s*(F?QRYSave)\s*:\s*TFDCommand\b',
    '(?im)^\s*(F?CmdNextID)\s*:\s*TFDCommand\b');
  FIRST_FIELD_NAME = 3;

procedure TOrmGenerator.UseFreshParamNames;
var
  I: Integer;
begin
  for I:= Low(FParamNames) to High(FParamNames) do
    FParamNames[I]:= if (I >= FIRST_FIELD_NAME) or HasColumn(FRESH_PARAM_NAMES[I]) then LEGACY_PARAM_NAMES[I]
      else FRESH_PARAM_NAMES[I];
end;

procedure TOrmGenerator.UseFreshFieldNames;
var
  I: Integer;
begin
  for I:= FIRST_FIELD_NAME to High(FParamNames) do
    FParamNames[I]:= FRESH_PARAM_NAMES[I];
end;

procedure TOrmGenerator.UseParamNamesOf(const pText: string);
var
  I: Integer;
  M: TMatch;
begin
  { v159 ORMGEN2 S4: a thin service unit declares no field; its base class has the v2 names }
  FThin:= TRegEx.IsMatch(pText, '(?i)\bclass\s*\(\s*(' + ORM_SERVER_BASE_CLASS + '|' + ORM_LIST_CLASS + '|' + ORM_CLIENT_BASE_CLASS + ')\s*<');
  for I:= Low(FParamNames) to High(FParamNames) do
  begin
    M:= TRegEx.Match(pText, PARAM_HEADER_PATTERNS[I]);
    FParamNames[I]:= if M.Success then M.Groups[1].Value else if FThin and (I >= FIRST_FIELD_NAME) then FRESH_PARAM_NAMES[I]
      else LEGACY_PARAM_NAMES[I];
  end;
end;

procedure TOrmGenerator.ApplyParamNames(pCode: TStrings);
var
  I, L: Integer;
  Options: TRegExOptions;
begin
  for I:= Low(FParamNames) to High(FParamNames) do
    if (FParamNames[I] <> '') and not SameText(FParamNames[I], LEGACY_PARAM_NAMES[I]) then
    begin
      Options:= if I >= FIRST_FIELD_NAME then [roIgnoreCase] else [];
      for L:= 0 to pCode.Count - 1 do
        pCode[L]:= TRegEx.Replace(pCode[L], '(?<![.\w])' + LEGACY_PARAM_NAMES[I] + '\b', FParamNames[I], Options);
    end;
  EscapeKeywords(pCode);
end;

procedure TOrmGenerator.EscapeKeywords(pCode: TStrings);
var
  Names: TArray<string>;
begin
  Names:= nil;
  for var Field: TOrmField in FFieldList do
    Names:= Names + [Field.GetCurrentFieldName];
  EscapeKeywordColumns(pCode, Names);
end;

{ 1.65 ORMT-A3: the offset of the line 'implementation'; behind the text when there is none. }
function InterfacePartEnd(const pText: string): Integer;
const
  PAT_IMPLEMENTATION = '(?im)^[ \t]*implementation\b';
var
  Impl: TMatch;
begin
  Impl:= TRegEx.Match(pText, PAT_IMPLEMENTATION);
  Result:= if Impl.Success then Impl.Index else Length(pText) + 1;
end;

{ 1.65 ORMT-A3: True when the interface part declares a DefineProperties of its own (ORM3 uFOLDERS / uINSPRSLT stream
  their time stamps that way); a region 16 would declare a second one. }
function DeclaresDefineProperties(const pText: string): Boolean;
const
  PAT_DEFINE_PROPERTIES = '(?im)^[ \t]*procedure[ \t]+DefineProperties\b';
var
  M: TMatch;
begin
  M:= TRegEx.Match(pText, PAT_DEFINE_PROPERTIES);
  Result:= M.Success and (M.Index < InterfacePartEnd(pText));
end;

{ 1.65 ORMT-A3: the offset (1-based, the insertion goes before it) behind the one AssignTo declaration of the interface
  part, outside every region; 0 when there is none or more than one. }
function AssignToAnchor(const pText: string; const pRegions: TArray<TDlfrRegion>): Integer;
const
  PAT_ASSIGN_TO = '(?im)^[ \t]*procedure[ \t]+AssignTo[ \t]*\([^)\r\n]*\)[ \t]*;[ \t]*override[ \t]*;[^\r\n]*\r?\n';
var
  M: TMatch;
  Limit: Integer;
  Region: TDlfrRegion;
begin
  Result:= 0;
  Limit:= InterfacePartEnd(pText);
  for M in TRegEx.Matches(pText, PAT_ASSIGN_TO) do
    if M.Index < Limit then
    begin
      if Result <> 0 then
        Exit(0);
      Result:= M.Index + M.Length;
    end;
  for Region in pRegions do
    if (Result > Region.Start.Start) and (Result <= Region.Finish.Start) then
      Exit(0);
end;

{ 1.65 ORMT-A3: the offset behind the line 'end;' that closes Initialize -- the first non-blank line after the end
  marker of region 3, a tail comment allowed (ORM3 writes 'end; // procedure'); 0 when it is not there. }
function InitializeEndAnchor(const pText: string; const pRegion3: TDlfrRegion): Integer;
const
  PAT_END_LINE = '\A[^\r\n]*\r?\n(?:[ \t]*\r?\n)*[ \t]*end[ \t]*;[ \t]*(?://[^\r\n]*)?\r?\n';
var
  M: TMatch;
begin
  M:= TRegEx.Match(Copy(pText, pRegion3.Finish.Finish, MaxInt), PAT_END_LINE, [roIgnoreCase]);
  Result:= if M.Success then pRegion3.Finish.Finish + M.Length else 0;
end;

{ 1.67 L2E: the offset behind the end of the AssignTo body that follows region 6 (the line that ends region 6, the inner
  'end;' and the closing 'end;'), where gen-orm writes regions 17 / 19 (method-order: the bodies follow the class
  declaration); 0 when the text after region 6 has another shape. }
function AssignToEndAnchor(const pText: string; const pRegion6: TDlfrRegion): Integer;
const
  PAT_END_LINES = '\A[^\r\n]*\r?\n(?:[ \t]*\r?\n)*[ \t]*end[ \t]*;[^\r\n]*\r?\n(?:[ \t]*\r?\n)*[ \t]*end[ \t]*;[ \t]*(?://[^\r\n]*)?\r?\n';
var
  M: TMatch;
begin
  M:= TRegEx.Match(Copy(pText, pRegion6.Finish.Finish, MaxInt), PAT_END_LINES, [roIgnoreCase]);
  Result:= if M.Success then pRegion6.Finish.Finish + M.Length else 0;
end;

{ 1.65 ORMT-A3 / 1.66 ORMT2-A: what both region inserters share. pDecl = a region of the class declaration, wanted at
  pAtDecl unless pHasDecl; pImpl = a region of the implementation, wanted at pAtImpl unless pHasImpl; an offset 0 = no
  anchor. pReason = why the unit cannot take them, found by the caller ('' = nothing). Inserts the missing ones as empty
  marker pairs spelled pKind (DB-RAD / DLFR); removing the inserted lines gives pText back. All or nothing: when there
  is a reason or an anchor is missing, pText comes back and pNote says why. }
function InsertRegionPair(const pText, pKind, pReason, pDecl, pImpl: string; pHasDecl, pHasImpl: Boolean;  // dl:ok too-many-parameters@2f89 -- REVIEWED 2026-12-04 v166 ORMT2-A: the two inserters differ in exactly these values (ids, anchors, the reason found first); a record would only rename the list
  pAtDecl, pAtImpl: Integer; out pNote: string): string;
var
  Eol: string;

  function Pair(const pId: string): string;
  begin
    Result:= Format('{$REGION ''%s %s''}%s{$ENDREGION ''%s %s''}%s', [pKind, pId, Eol, pKind, pId, Eol]);
  end;

begin
  Result:= pText;
  pNote:= pReason;
  if pNote <> '' then
    Exit;
  if not pHasDecl and (pAtDecl = 0) then
    pNote:= Format('no single AssignTo declaration outside the regions to place region %s after', [pDecl])
  else if not pHasImpl and (pAtImpl = 0) then
    pNote:= Format('no line end; after region 3 (Initialize) to place region %s after', [pImpl])
  else if not pHasDecl and not pHasImpl and (pAtDecl >= pAtImpl) then
    pNote:= 'the AssignTo declaration does not come before Initialize';
  if pNote <> '' then
    Exit;
  Eol:= if pText.Contains(#13#10) then #13#10 else #10;
  { the later offset first, so the earlier one still holds }
  if not pHasImpl then
    Result:= Copy(Result, 1, pAtImpl - 1) + Pair(pImpl) + Copy(Result, pAtImpl, MaxInt);
  if not pHasDecl then
    Result:= Copy(Result, 1, pAtDecl - 1) + Pair(pDecl) + Copy(Result, pAtDecl, MaxInt);
end;

{ 1.67 L2E: where the stream regions 17 / 19 go in a unit that has none: behind the AssignTo body (after region 6), as
  gen-orm writes them; behind Initialize (the 1.65 place) when that shape is not there; 0 when neither anchor is found }
function ImplAnchor(const pText: string; pHas6: Boolean; const pRegion6: TDlfrRegion; pHas3: Boolean;  // dl:ok boolean-flag-parameter@bc01 -- REVIEWED 2026-12-07 INT-MERGE2: pHas6 / pHas3 say whether the region record beside them is valid (optional-record pair), not a behaviour switch; splitting would duplicate the anchor fallback
  const pRegion3: TDlfrRegion): Integer;
begin
  Result:= if pHas6 then AssignToEndAnchor(pText, pRegion6) else 0;
  if (Result = 0) and pHas3 then
    Result:= InitializeEndAnchor(pText, pRegion3);
end;

{ 1.65 ORMT-A3: a u unit that predates ORMT-A1 has region 2 but no region 16 / 17. Inserts the missing ones as empty
  marker pairs at the places gen-orm writes them (region 16 after the AssignTo declaration, region 17 behind the AssignTo body, else
  after the end of Initialize), spelled like region 2 (DB-RAD / DLFR); the region pass then fills them. Nothing else changes: removing the
  inserted lines gives pText back. All or nothing: when an anchor is missing, pText comes back and pNote says why. }
function InsertByteStreamRegions(const pText: string; out pNote: string): string;
var
  Regions: TArray<TDlfrRegion>;
  Region, Region3, Region6: TDlfrRegion;
  Kind, Reason: string;
  Has16, Has17, Has3, Has6: Boolean;
  At16, At17: Integer;
begin
  Result:= pText;
  pNote:= '';
  Regions:= TrustedRegions(pText);
  Kind:= '';
  Has16:= False;
  Has17:= False;
  Has3:= False;
  Has6:= False;
  Region6:= Default(TDlfrRegion);
  Region3:= Default(TDlfrRegion);
  for Region in Regions do
    if Region.Id = '2' then
      Kind:= Trim(Region.Start.RegionName).Split([' '])[0]
    else if Region.Id = '6' then
    begin
      Has6:= True;
      Region6:= Region;
    end
    else if Region.Id = '16' then
      Has16:= True
    else if Region.Id = '17' then
      Has17:= True
    else if Region.Id = '3' then
    begin
      Has3:= True;
      Region3:= Region;
    end;
  if (Kind = '') or (Has16 and Has17) then
    Exit;
  At16:= if Has16 then 0 else AssignToAnchor(pText, Regions);
  At17:= if Has17 then 0 else ImplAnchor(pText, Has6, Region6, Has3, Region3);
  Reason:= if not Has16 and DeclaresDefineProperties(pText) then 'the class declares its own DefineProperties' else '';
  Result:= InsertRegionPair(pText, Kind, Reason, '16', '17', Has16, Has17, At16, At17, pNote);
  if pNote <> '' then
    pNote:= 'regions 16 / 17 not inserted: ' + pNote + '; the enumerations keep their identifier stream (no stored False)';
end;
{ 1.66 ORMT2-A: True when the interface part declares a BinWrite or BinRead of its own (ORM3 uFOLDERS / uINSPRSLT carry a
  hand-written prototype until pilot 2); a region 18 would declare a second one. Asked only when region 18 is missing. }
function DeclaresBinStream(const pText: string): Boolean;
const
  PAT_BIN_STREAM = '(?im)^[ \t]*procedure[ \t]+Bin(?:Write|Read)\b';
var
  M: TMatch;
begin
  M:= TRegEx.Match(pText, PAT_BIN_STREAM);
  Result:= M.Success and (M.Index < InterfacePartEnd(pText));
end;

{ 1.66 ORMT2-A: the offset behind the line that holds offset pAt, its line end included }
function BehindLine(const pText: string; pAt: Integer): Integer;
var
  P: Integer;
begin
  P:= PosEx(#10, pText, pAt);
  Result:= if P = 0 then Length(pText) + 1 else P + 1;
end;

{ 1.66 ORMT2-A: pText with ', ' + pUnit added behind the last unit of the uses clause that follows the line 'interface';
  pText itself when the clause names pUnit already; '' when there is no such clause, or it holds a compiler directive
  (the unit could land inside a conditional) or a path (a project file's 'in'). Comments do not count: ORM3 writes a
  commented-out unit there (', //MscTypes,'), so the clause is read with them blanked (CodeOnly keeps the offsets). }
function WithInterfaceUnit(const pText, pUnit: string): string;
const
  PAT_INTERFACE_USES = '(?im)^[ \t]*interface[ \t]*\r?\n\s*uses\b([^;]*);';
var
  Clause, Last: TMatch;
  Body, Raw: string;
  At: Integer;
begin
  Clause:= TRegEx.Match(CodeOnly(pText), PAT_INTERFACE_USES);
  if not Clause.Success then
    Exit('');
  Body:= Clause.Groups[1].Value;
  if TRegEx.IsMatch(Body, '(?i)(?<![\w.])' + TRegEx.Escape(pUnit) + '(?![\w.])') then
    Exit(pText);
  Raw:= Copy(pText, Clause.Groups[1].Index, Clause.Groups[1].Length);
  if Raw.Contains('{$') or Raw.Contains('(*$') or Raw.Contains('''') then
    Exit('');
  Last:= TRegEx.Match(Body, '[\w.]+(?=[^\w.]*\z)');
  if not Last.Success then
    Exit('');
  At:= Clause.Groups[1].Index + Last.Index + Last.Length - 1;
  Result:= Copy(pText, 1, At - 1) + ', ' + pUnit + Copy(pText, At, MaxInt);
end;

function TOrmGenerator.WithNeededUnits(const pText, pDeclared, pCode: string; const pMore: TArray<TPair<string, string>>; const pMust: TArray<string>): string;
const
  { the shape OrmComputeUses reads }
  PROBE = 'unit EventCode;'#13#10#13#10'interface'#13#10#13#10'%s'#13#10'implementation'#13#10#13#10'%s'#13#10'end.'#13#10;
  PAT_USES = '(?is)\buses\b([^;]*);';
var
  Map: TOrmUnitMap;
  Resolver: TOrmUnitResolver;
  Changes, Needed: TArray<string>;

  function ListedIn(const pUnitText: string): TArray<string>;
  begin
    Result:= nil;
    for var Clause: TMatch in TRegEx.Matches(CodeOnly(pUnitText), PAT_USES) do
      for var Name: string in Clause.Groups[1].Value.Split([',']) do
        Result:= Result + [Name.Trim.Split([' ', #9, #13, #10])[0]];
  end;

begin
  Map:= UnitMap;
  try
    for var More: TPair<string, string> in pMore do
      Map.AddOrSetValue(More.Key, More.Value);
    Resolver:= BoundResolver();
    Needed:= pMust;
    for var Name: string in ListedIn(OrmComputeUses(Format(PROBE, [pDeclared, pCode]), Resolver, Map)) do
      if not MatchText(Name, Needed) then
        Needed:= Needed + [Name];
    { a unit named in front of the symbol: uShared.GCount, System.DateUtils.IncDay }
    if Assigned(Resolver) then
      for var Path: TMatch in TRegEx.Matches(CodeOnly(pDeclared + pCode), '(?<![\w.&])[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)+') do
      begin
        var UnitPart: string:= Path.Value;
        while UnitPart.Contains('.') do
        begin
          UnitPart:= UnitPart.Substring(0, UnitPart.LastIndexOf('.'));
          var Known: string:= Resolver(ORM_UNIT_QUERY + UnitPart);
          if Known = '' then
            Continue;
          if not MatchText(Known, Needed) then
            Needed:= Needed + [Known];
          Break;
        end;
      end;
    if not Assigned(Resolver) then
      Resolver:= function(const pSymbol: string): string
        begin
          Result:= '';
        end;
    Result:= OrmRefreshUses(pText, Resolver, Map, Changes, Needed);
    { a name the unit declares too (a column Date) does not count as a need there }
    for var Name: string in Needed do
      if not MatchText(Name, ListedIn(Result)) then
      begin
        var Added: string:= WithInterfaceUnit(Result, Name);
        if Added <> '' then
          Result:= Added;
      end;
  finally
    Map.Free;
  end;
end;

{ 1.66 ORMT2-A: a u unit that predates T2 has region 2 but no region 18 / 19. Inserts the missing ones as empty marker
  pairs (region 18 behind region 16, else behind the AssignTo declaration; region 19 behind region 17, else behind the
  end of Initialize), spelled like region 2, and names uMicBinaryStream in the interface uses clause; the region pass
  then fills them. Removing the inserted lines and ', uMicBinaryStream' gives pText back. All or nothing: when the
  class declares its own BinWrite / BinRead, an anchor is missing or the uses clause cannot take the unit, pText comes
  back and pNote says why. }
function InsertBinaryRegions(const pText: string; out pNote: string): string;
var
  Regions: TArray<TDlfrRegion>;
  Region, Region3, Region6, Region16, Region17: TDlfrRegion;
  Kind, Reason: string;
  Has3, Has6, Has16, Has17, Has18, Has19: Boolean;
  At18, At19: Integer;
begin
  Result:= pText;
  pNote:= '';
  Regions:= TrustedRegions(pText);
  Kind:= '';
  Region3:= Default(TDlfrRegion);
  Region6:= Default(TDlfrRegion);
  Has6:= False;
  Region16:= Default(TDlfrRegion);
  Region17:= Default(TDlfrRegion);
  Has3:= False;
  Has16:= False;
  Has17:= False;
  Has18:= False;
  Has19:= False;
  for Region in Regions do
    if Region.Id = '2' then
      Kind:= Trim(Region.Start.RegionName).Split([' '])[0]
    else if Region.Id = '3' then
    begin
      Has3:= True;
      Region3:= Region;
    end
    else if Region.Id = '6' then
    begin
      Has6:= True;
      Region6:= Region;
    end
    else if Region.Id = '16' then
    begin
      Has16:= True;
      Region16:= Region;
    end
    else if Region.Id = '17' then
    begin
      Has17:= True;
      Region17:= Region;
    end
    else if Region.Id = '18' then
      Has18:= True
    else if Region.Id = '19' then
      Has19:= True;
  if (Kind = '') or (Has18 and Has19) then
    Exit;
  At18:= if Has18 then 0 else if Has16 then BehindLine(pText, Region16.Finish.Finish) else AssignToAnchor(pText, Regions);
  At19:= if Has19 then 0 else if Has17 then BehindLine(pText, Region17.Finish.Finish)
    else ImplAnchor(pText, Has6, Region6, Has3, Region3);
  Reason:= if not Has18 and DeclaresBinStream(pText) then 'the class declares its own BinWrite / BinRead' else '';
  Result:= InsertRegionPair(pText, Kind, Reason, '18', '19', Has18, Has19, At18, At19, pNote);
  { the uses clause lies before both regions: its offsets still hold }
  if (pNote = '') and (WithInterfaceUnit(Result, BIN_STREAM_UNIT) = '') then
  begin
    Result:= pText;
    pNote:= 'no uses clause without a directive or a path right after the line interface to add ' + BIN_STREAM_UNIT + ' to';
  end;
  if pNote <> '' then
    pNote:= 'regions 18 / 19 not inserted: ' + pNote + '; the class keeps the BinWrite / BinRead of TMicObjectBase (they raise)'
  else
    Result:= WithInterfaceUnit(Result, BIN_STREAM_UNIT);
end;

{ 1.67 ORM167 (ORMGEN7): drops the spaces / tabs at the end of every line of generated text (trailing-whitespace) }
procedure TrimLineEnds(pLines: TStrings);
var
  I: Integer;
begin
  for I:= 0 to pLines.Count - 1 do
    pLines[I]:= pLines[I].TrimRight;
end;

{ Without an index some names of the shared base units (the pipe calls) are unknown, and one unknown name keeps every unit of the
  uses clause. The generated text of the unit tells that they are not from MStreams; what else the unit names stays unknown. }
procedure KnowBaseUnit(const pText: string; pMap: TOrmUnitMap);
const
  OTHER_UNIT = '?'; { some listed unit: no name of a unit, so nothing is added }
begin
  var Server: Boolean:= TRegEx.IsMatch(CodeOnly(pText), '(?i)\bunit\s+' + ORM_SERVER_BASE_UNIT + '\s*;');
  if not Server and not TRegEx.IsMatch(CodeOnly(pText), '(?i)\bunit\s+' + ORM_CLIENT_BASE_UNIT + '\s*;') then
    Exit;
  var Lines: TStringList:= TStringList.Create;
  try
    if Server then
      GenerateServerBaseUnit(Lines)
    else
      GenerateClientBaseUnit(Lines, {pThreadStorage=}True);
    for var M: TMatch in TRegEx.Matches(CodeOnly(Lines.Text), '(?i)\b[a-z_]\w*') do
      pMap.TryAdd(M.Value, OTHER_UNIT);
  finally
    Lines.Free;
  end;
end;

{ the _SERVER or _CLIENT unit the generator would write for pText. A _CLIENT unit without the shared base class (before 1.59) gets the
  new form too; False then: only the routines with the key as parameters are the same in both }
function TOrmGenerator.WriteThinUnit(const pText, pTable: string; pOut: TStringList): Boolean;
begin
  Result:= True;
  var Code: string:= CodeOnly(pText);
  FListService:= OrmHasListService(pText);
  if FListService or TRegEx.IsMatch(Code, '(?i)\bclass\s*\(\s*' + ORM_SERVER_BASE_CLASS + '\s*<') then
    GenerateThinServerObject(pTable, pOut)
  else if TRegEx.IsMatch(Code, '(?i)\bTDataService_\w+_CLIENT\s*=\s*class\b') then
  begin
    GenerateThinClientObject(pTable, pOut);
    Result:= TRegEx.IsMatch(Code, '(?i)\bclass\s*\(\s*' + ORM_CLIENT_BASE_CLASS + '\s*<');
  end;
end;

function TOrmGenerator.OldRoutinesNote(const pFile, pText, pTable: string): string;
const
  PAT_HEADER = '(?i)^\s*(?:function|procedure|constructor)\s+\w+\.(\w+)';
  { the lines of a routine that depend on the table: its parameters, the key, the number }
  PAT_CHECKED = '(?i)^\s*(?:function\s+\w+\.(?:NextID|BuildKeyPayload|Delete)\b|inherited\s+Create\s*\(|Result\s*:=\s*(?:Format\s*\(|BuildKeyPayload|DeleteByKey|NextIdentity))';
  PAT_KEY_ROUTINE = '(?i)^\s*function\s+\w+\.(?:BuildKeyPayload|Delete)\b';
  SHOWN = 160;

  { a parameter may be called AID, pID or ID }
  function Norm(const pLine: string): string;
  begin
    Result:= TRegEx.Replace(TRegEx.Replace(pLine, '\b[Ap](?=[A-Z])', ''), '\s+', '').ToLower;
  end;

var
  Region: TDlfrRegion;
  Regions: TArray<TDlfrRegion>;
begin
  Result:= '';
  var Fresh: TStringList:= TStringList.Create;
  var Existing: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Checked: string:= if WriteThinUnit(pText, pTable, Fresh) then PAT_CHECKED else PAT_KEY_ROUTINE;
    if Fresh.Count = 0 then
      Exit;
    for var Line: string in OrmSplitLines(pText) do
      Existing.TryAdd(Norm(Line), True);
    var FreshText: string:= Fresh.Text;
    if ReadOrmRegions(FreshText, KnownRegionIds, Regions) <> '' then
      Exit;
    { the regions are written by update-orm itself }
    for Region in Regions do
      for var I: Integer:= Region.Body.First to Region.Body.Last - 1 do
        if not CharInSet(FreshText[I], [#13, #10]) then
          FreshText[I]:= ' ';
    var Routine: string:= '';
    var Names: TArray<string>:= nil;
    var Example: string:= '';
    var HeaderLine: TRegEx:= TRegEx.Create(PAT_HEADER);
    var CheckedLine: TRegEx:= TRegEx.Create(Checked);
    for var Line: string in OrmSplitLines(FreshText) do
    begin
      var Header: TMatch:= HeaderLine.Match(Line);
      if Header.Success then
        Routine:= Header.Groups[1].Value;
      if not CheckedLine.IsMatch(Line) or Existing.ContainsKey(Norm(Line)) or MatchText(Routine, Names) then
        Continue;
      Names:= Names + [Routine];
      if Example = '' then
        Example:= Line.Trim;
    end;
    if Names = nil then
      Exit;
    var At: TMatch:= TRegEx.Match(pText, '(?im)^\s*(?:function|constructor)\s+\w+\.' + Names[0] + '\b');
    Result:= Format('%s%s(%d): %s: not what the generator writes now, and outside the regions, so update-orm leaves it: repo gen-dataservice ' +
      '--table %s writes the whole unit again, or take over by hand: %s', [ORM_HAND_CODE_PREFIX, pFile,
      if At.Success then Copy(pText, 1, At.Index + At.Length).CountChar(#10) + 1 else 1, string.Join(', ', Names),
      if IsValidIdent(pTable) then pTable else '"' + pTable + '"', Copy(Example, 1, SHOWN)]);
  finally
    Existing.Free;
    Fresh.Free;
  end;
end;

{ ofoNewKey, ofoListDelete and the labels are no stream form: the rest of the generator asks whether FForm is empty }
procedure TOrmGenerator.SetForm(pValue: TOrmFormOptions);
begin
  FNewKeyWanted:= ofoNewKey in pValue;
  FLabelForm:= pValue * [ofoFieldLabels, ofoNoFieldLabels];
  FWithLabels:= ofoFieldLabels in pValue;
  FForm:= pValue - [ofoNewKey, ofoListDelete, ofoFieldLabels, ofoNoFieldLabels];
end;

function TOrmGenerator.NewKeyColumn: string;
begin
  var Field: TOrmField:= NewKeyField;
  Result:= if Assigned(Field) then Field.GetCurrentFieldName else '';
end;

procedure TOrmGenerator.SetSaveForm(pValue: TOrmSaveForm);
begin
  FKeepSaveForm:= pValue = osfKept;
  FSaveForm:= if FKeepSaveForm then osfLegacy else pValue;
end;

{ 2.12: the form a region 9 was written in: which setter most of its columns have. A column that takes .Value in both forms and a time
  stamp say nothing }
function TOrmGenerator.SaveFormOf(const pSaveBody: string): TOrmSaveForm;
const
  PAT_SETTER = '(?i)\bParams\[\d+\]\.(\w+)\s*:=\s*\w+\.&?(\w+)';
  VALUE_SETTER = 'Value';
begin
  var Current: Integer:= 0;
  var Legacy: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(pSaveBody, PAT_SETTER) do
  begin
    var Setter: string:= M.Groups[1].Value;
    if SameText(Setter, VALUE_SETTER) then
    begin
      for var Field: TOrmField in FFieldList do
        if SameText(Field.StoredName, M.Groups[2].Value) and not SameText(ParamAccessor(Field), VALUE_SETTER) then
          Inc(Current);
    end
    else if SameText(Setter, 'AsWideMemo') then
      Inc(Current)
    else if not Setter.StartsWith('AsSQLTimeStamp', True) then
      Inc(Legacy);
  end;
  Result:= if Current > Legacy then osfCurrent else osfLegacy;
end;

function TOrmGenerator.UpdateRegions(const pText, pTableName: string; pIsInterface: Boolean;
  out pRegionCount: Integer): string;
type
  { one region before anything is written: 2.18 decides over all of them first, a writer and its reader stay together }
  TRegionPlan = record
    OldBody, Body: string;
    Kept, Changed: Boolean;
  end;
var
  Regions: TArray<TDlfrRegion>;
  Plans: TArray<TRegionPlan>;
  Region: TDlfrRegion;
  SB: TStringBuilder;
  Code: TStringList;
  Kept: Integer;
  Text, Note: string;

  { 2.7: the columns only regions 16 / 17 would write and no DefineProperty call of the unit names, for the note that the unit
    cannot take those regions; '' = none. The binary reader (region 19) names every column too, that is no component stream }
  function LostColumns: string;
  begin
    Result:= '';
    for var Field: TOrmField in FFieldList do
      if IsDataColumn(Field) and not TRegEx.IsMatch(pText, '(?i)\bDefine(?:Binary)?Property\s*\(\s*''' +
        TRegEx.Escape(Field.GetCurrentFieldName) + '(?:Data|Byte)?''') then
        Result:= Result + (if Result = '' then '; NOT in the component stream (write them in your DefineProperties): ' else ', ') +
          pTableName + '.' + Field.FIELD_NAME;
  end;

  { the generated region CL-KEY with '%s' for every key that is a Byte }
  function OldKeyText(const pBody: string): string;
  begin
    Result:= pBody;
    for var Key: string in FKeyFields do
      if KeyParamType(LocateField(Key)) = 'Byte' then
        Result:= Result.Replace(FieldIdent(Key) + '=%d', FieldIdent(Key) + '=%s');
  end;

  { 1.66 ORMT2-E (ORM redo T3, owner rule 1.55): an unhashed region whose body holds lines no generator form writes is
    hand code in a legacy region -- kept and listed like a hand-edited one; legacy-form differences are no hand code }
  function KeepsForeign(const pId, pOld, pShort: string): Boolean;
  var
    Foreign: TOrmForeignRegion;
    Columns: TArray<string>;
  begin
    Columns:= nil;
    for var Field in FFieldList do
      { 2.11: the units write FIB_VERSION for the column FIB$VERSION }
      Columns:= Columns + [Field.FIELD_NAME, OrmIdentifier(Field.FIELD_NAME)];
    Foreign.Id:= pId;
    var Generated: TArray<string>:= nil;
    { 2.11: with and without begin .. end around one statement; up to 2.10 no number was checked for its column.
      2.7: an older generator wrote a reserved word as it is, without '&' and quotes (they stand nowhere else in a region).
      2.9: up to 2.8 regions 4 .. 7 compared with nil and left the type of a local variable out }
    for var Older: string in [pShort, OrmTextOf210(pShort), OrmWithBlocks(pShort)] do
      Generated:= Generated + [Older, Older.Replace('&', '').Replace('"', ''), OldNilForm(Older)];
    { 2.12: the check in front of --new-key-reply }
    if (pId = 'CL-SAVE') and FNewKey then
      Generated:= Generated + [pShort.Replace(' < 0 then', ' <= 0 then').Replace(', or 0 for a new row', '')];
    { 2.12: up to 2.10 the key text of a Byte or an enumeration was '%s', which fails for a number }
    if pId = 'CL-KEY' then
      Generated:= Generated + [OldKeyText(pShort)];
    if pId = '3' then
      Generated:= Generated + [OldDateDefaultLines(FFieldList)];
    { the current save form writes .Value for every column of region 9, so there an old accessor line is no proof of generator output }
    Foreign.Lines:= OrmLegacyForeignLines(pId, pOld, Generated, OrmIdentifier(pTableName), Columns, (FSaveForm = osfLegacy) or (pId <> '9'));
    Result:= Foreign.Lines <> nil;
    if not Result then
      Exit;
    FKeptForeign:= FKeptForeign + [Foreign];
    FKeptEdited:= FKeptEdited + [pId];
  end;

  { 2.6 ORMWHOLE26: PlanUpdateOrm decides over the regions of a table's units together }
  procedure AddDraft(const pId, pOld, pNew: string; pKept: Boolean);  // dl:ok primitive-obsession@9258 -- REVIEWED 2026-12-24 SELFLZ26: fills one TOrmRegionDraft, the record is built here
  var
    Draft: TOrmRegionDraft;
  begin
    Draft.FileName:= '';
    Draft.Id:= pId;
    Draft.OldBody:= pOld;
    Draft.NewBody:= pNew;
    Draft.Kept:= pKept;
    FDrafts:= FDrafts + [Draft];
  end;

  { the new body of one region, and whether the old one stays because it holds hand code }
  function PlanOf(const pRegion: TDlfrRegion): TRegionPlan;
  begin
    Code.Clear;
    GenerateRegion(pRegion.Id, pIsInterface, Code);
    ApplyParamNames(Code);
    { 1.67 ORM167 (ORMGEN7): a regenerated body carries no trailing whitespace; a body that differs from the unit's
      only in whitespace is still kept byte for byte below }
    TrimLineEnds(Code);
    Result.Body:= OrmJoinLines(Code);
    if ofoBinaryObjects in FForm then
      Result.Body:= OwnStreamText(Result.Body);
    var Short: string:= Result.Body;
    if ofoBeginEnd in FForm then
      Result.Body:= OrmWithBlocks(Short);
    Result.OldBody:= Copy(Text, pRegion.Body.First, pRegion.Body.Last - pRegion.Body.First);
    Result.Kept:= False;
    Result.Changed:= False;
    var Overwrite: Boolean:= MatchText(pRegion.Id, FOverwriteEdited) or MatchText(OVERWRITE_ALL, FOverwriteEdited);
    { 1.55 UPDORM Q2: a hand-edited body is kept unless its id (or ALL) is in OverwriteEdited }
    if not Overwrite and OrmRegionEdited(Text, pRegion) then
    begin
      FKeptEdited:= FKeptEdited + [pRegion.Id];
      Result.Kept:= True;
    end
    { 1.55 R-155-ORMWS: a body that differs only in whitespace is the generated one: kept byte for byte, not listed }
    else if OrmContentHash(Result.OldBody) = OrmContentHash(Result.Body) then
      Result.Body:= Result.OldBody
    else
    begin
      Result.Kept:= (pRegion.Hash = '') and not Overwrite and KeepsForeign(pRegion.Id, Result.OldBody, Short);
      Result.Changed:= not Result.Kept;
    end;
  end;

  { 2.18: what one region of a pair writes the other one reads, column by column. When one stays as hand code and the other
    would change, both stay: a new Writer beside an old Reader shifts every column behind the first difference. An empty
    region is filled (nothing to lose), one named in OverwriteEdited is written }
  procedure KeepPair(const pFirst, pSecond: string);
  var
    Holder: string;
  begin
    Holder:= '';
    for var I: Integer:= 0 to High(Regions) do
      if Plans[I].Kept and MatchText(Regions[I].Id, [pFirst, pSecond]) then
        Holder:= Regions[I].Id;
    if Holder = '' then
      Exit;
    for var I: Integer:= 0 to High(Regions) do
    begin
      var Id: string:= Regions[I].Id;
      if not Plans[I].Changed or not MatchText(Id, [pFirst, pSecond]) or (Plans[I].OldBody.Trim = '') or MatchText(Id, FOverwriteEdited) then
        Continue;
      Plans[I].Kept:= True;
      Plans[I].Changed:= False;
      { the holder has its own line already }
      if not SameText(Id, Holder) then
        FStreamNotes:= FStreamNotes + [Format('REFUSED region %s, it has to fit region %s, which is kept (one writes what the other reads); ' +
          'kept -- --overwrite-edited %s,%s overwrites both', [Id, Holder, pFirst, pSecond])];
    end;
  end;

begin
  pRegionCount:= 0;
  if FLoadedTable <> pTableName then
    LoadTable(pTableName);
  UseParamNamesOf(pText);
  FKeptEdited:= nil;
  FKeptForeign:= nil;
  FChangedRegions:= nil;
  FDrafts:= nil;
  FStreamNotes:= nil;
  Text:= pText;
  if not pIsInterface and HasHandStreamed(FFieldList) then
  begin
    Text:= InsertByteStreamRegions(pText, Note);
    if Note <> '' then
      FStreamNotes:= [Note + LostColumns];
  end;
  FNoByteStream:= FStreamNotes <> nil;
  { 1.66 ORMT2-A: regions 18 / 19 (BinWrite / BinRead) for every table; their note never turns the byte stream off }
  if not pIsInterface then
  begin
    Text:= InsertBinaryRegions(Text, Note);
    if Note <> '' then
      FStreamNotes:= FStreamNotes + [Note];
  end;
  var WithNewKey: string:= InsertNewKey(Text);
  var NewKeyAdded: Boolean:= WithNewKey <> Text;
  Text:= WithNewKey;
  Regions:= TrustedRegions(Text);
  FNewKey:= False;
  FWithLabels:= (ofoFieldLabels in FLabelForm) or ((FLabelForm = []) and OrmHasFieldLabels(Text));
  for Region in Regions do
    FNewKey:= FNewKey or (Region.Id = ORM_NEW_KEY_REGION);
  if FKeepSaveForm then
    for Region in Regions do
      if Region.Id = '9' then
        FSaveForm:= SaveFormOf(Copy(Text, Region.Body.First, Region.Body.Last - Region.Body.First));
  SB:= TStringBuilder.Create;
  Code:= TStringList.Create;
  try
    Kept:= 1;
    SetLength(Plans, Length(Regions));
    for var I: Integer:= 0 to High(Regions) do
      Plans[I]:= PlanOf(Regions[I]);
    KeepPair('10', '11'); { Writer / Reader; BinWrite and BinRead stand in one region, 19 }
    for var I: Integer:= 0 to High(Regions) do
    begin
      Region:= Regions[I];
      AddDraft(Region.Id, Plans[I].OldBody, Plans[I].Body, Plans[I].Kept);
      if Plans[I].Kept then
        Continue;
      if Plans[I].Changed then
        FChangedRegions:= FChangedRegions + [Format('%s: %d', [Region.Id, DifferingLines(Plans[I].OldBody, Plans[I].Body)])];
      SB.Append(Copy(Text, Kept, Region.Start.Start - Kept)).Append(OrmStartMarker(Region.Start.RegionName, Plans[I].Body))
        .Append(Copy(Text, Region.Start.Finish, Region.Body.First - Region.Start.Finish)).Append(Plans[I].Body);
      Kept:= Region.Body.Last;
    end;
    pRegionCount:= Length(Regions);
    Result:= SB.Append(Copy(Text, Kept, MaxInt)).ToString;
    FFormChanges:= nil;
    { hand code in the check of the key: the reply alone would be of no use }
    if NewKeyAdded and MatchText('CL-SAVE', FKeptEdited) then
    begin
      FNewKeyWanted:= False;
      try
        Result:= UpdateRegions(pText, pTableName, pIsInterface, pRegionCount);
      finally
        FNewKeyWanted:= True;
      end;
      FStreamNotes:= FStreamNotes + ['REFUSED --new-key-reply, Save still needs a key: region CL-SAVE is kept'];
      Exit;
    end;
    if FForm <> [] then
      ApplyForm(Result);
    if NewKeyAdded then
      FFormChanges:= FFormChanges + ['Save takes the key 0 of a new row and puts the key of the reply into the object'];
    { v159 ORMGEN2 S6: with the index, the uses clauses follow what the unit names }
    FUsesChanges:= nil;
    var Map: TOrmUnitMap:= UnitMap;
    try
      { v240 ORMGEN24: without an index nothing is removed, but the units the regenerated regions call are added --
        a region 10 / 11 calling StreamIn without uMicStreamFields does not compile }
      var Resolver: TOrmUnitResolver:= BoundResolver();
      var AddOnly: TArray<string>:= nil;
      if not Assigned(Resolver) then
      begin
        Resolver:= function(const pSymbol: string): string
          begin
            Result:= '';
          end;
        AddOnly:= ORM_REGION_UNITS + [ORM_COLUMN_VALUES_UNIT, ORM_NEXT_NUMBER_UNIT, ORM_FIELD_LABELS_UNIT];
        { 2.10: the units of the column types; a unit whose first bytes column is new did not compile }
        var TypeUnits: TStringList:= TStringList.Create;
        try
          AddTypeUnits(TypeUnits, FFieldList);
          AddOnly:= AddOnly + TypeUnits.ToStringArray;
        finally
          TypeUnits.Free;
        end;
        if FForm <> [] then
          AddOnly:= AddOnly + [ORM_FIELD_HELPER_UNIT, STREAM_TYPES_UNIT, 'System.Classes']
        else
          AddOnly:= AddOnly + ['MStreams']; { SetBytes / GetBytes of a first bytes column }
        if BindRefUnit(FTimeStampBind) <> '' then
          AddOnly:= AddOnly + [BindRefUnit(FTimeStampBind)];
        for var Ref: string in BoundRefs do
          AddOnly:= AddOnly + [BindRefUnit(Ref)];
        { 2.5 ORMENUMTYPED25: the member check names EMicStreamError; the helper may be the generated unit's }
        if HasExplicitEnum then
          AddOnly:= AddOnly + [BIN_STREAM_UNIT];
        if UsesGeneratedEnumHelper then
          AddOnly:= AddOnly + [ORM_ENUM_HELPER_UNIT];

        { 2.5 ORMDEFTS25: region 3 calls EncodeDate / EncodeTime for a date default }
        if DefaultsNeedSysUtils(FFieldList) then
          AddOnly:= AddOnly + ['System.SysUtils'];
      end;
      { 2.7 ORMBIN27: the units of the old form go without an index too, on the evidence of the generator's table }
      var Drop: TArray<string>:= if FForm <> [] then ['MStreams', ORM_STREAM_UNIT] else nil;
      if ofoNoFieldLabels in FLabelForm then
        Drop:= Drop + [ORM_FIELD_LABELS_UNIT];
      if (Drop <> nil) and (AddOnly <> nil) then
        KnowBaseUnit(Result, Map);
      Result:= OrmRefreshUses(Result, Resolver, Map, FUsesChanges, AddOnly, Drop);
    finally
      Map.Free;
    end;
  finally
    Code.Free;
    FNoByteStream:= False;
    SB.Free;
  end;
end;

{ plan / apply }

{ update-orm plans a unit with CRLF ends, like the generated text: a unit with LF or mixed ends gets the same result }
function OrmTextToPlan(const pText: string): string;
begin
  Result:= AdjustLineBreaks(pText, tlbsCRLF);
end;

{ each old line of the unit ends as before, a new one as the unit usually does (2.10; the regions had CRLF in any unit) }
function OrmWithOwnLineEnds(const pOld, pPlanned: string): string;

  function Items(pLines: TStrings): TArray<TDiffItem>;
  begin
    SetLength(Result, pLines.Count);
    for var I: Integer:= 0 to pLines.Count - 1 do
      Result[I]:= TDiffItem.Make('', pLines[I]);
  end;

begin
  if OrmTextToPlan(pOld) = pOld then
    Exit(pPlanned);
  { KeepLineBreaks looks for a line from the last hit on; with many rewritten regions one far hit costs all lines before it }
  var Old: TStringList:= TStringList.Create;
  var Planned: TStringList:= TStringList.Create;
  try
    SplitKeepingLineBreaks(pOld, Old);
    Planned.Text:= pPlanned;
    for var Edit: TDiffEdit in MyersDiff(Items(Old), Items(Planned)) do
      if Edit.Op = doEqual then
        Planned.Objects[Edit.NewIndex]:= Old.Objects[Edit.OldIndex];
    Result:= JoinKeepingLineBreaks(Planned, pOld);
  finally
    Planned.Free;
    Old.Free;
  end;
end;

function ChangeOf(const pFileName, pOldText, pNewText: string; pExists: Boolean): TOrmFileChange;
begin
  Result:= Default(TOrmFileChange); { FormKept: only the caller that updates an old form knows it }
  Result.FileName:= pFileName;
  Result.OldText:= pOldText;
  Result.NewText:= pNewText;
  if not pExists then
    Result.Kind:= ockNew
  else if pOldText = pNewText then
    Result.Kind:= ockUnchanged
  else
    Result.Kind:= ockChanged;
end;

function ReadUnitText(const pFileName: string): string;
begin
  { TableTools TStringList.LoadFromFile: no BOM = the ANSI code page }
  Result:= ReadSourceFileText(pFileName);
end;

function CheckedTables(pGen: TOrmGenerator; const pTables: TArray<string>): TArray<string>;
var
  All: TArray<string>;
  T, A: string;
  Found: Boolean;
begin
  All:= pGen.TableNames;
  if Length(pTables) = 0 then
    Exit(All);
  for T in pTables do
  begin
    Found:= False;
    var Meant: string:= '';
    for A in All do
      if SameText(A, T) then
        Found:= True
      else if SameText(OrmIdentifier(A), T) then
        Meant:= Format('; <%s> is, and its units have that name', [A]);
    if not Found then
      raise EOrmGenError.CreateFmt('Table <%s> is not in the repository%s', [T, Meant]);
  end;
  Result:= pTables;
end;

const
  SAVE_REGION_ID = '9'; // the save command's parameters

{ The pSkipped line of a region UpdateRegions kept: hand code in a region without a hash (pForeign names it) or a body
  that no longer matches the hash of its start marker. pWayOut: UndeclaredSaveBinding of the unit ('' = no such case); the line
  of region 9 then names the option that keeps its binding calls. }
function RefusedRegionLine(const pFile, pId: string; const pForeign: TArray<TOrmForeignRegion>; const pWayOut: string): string;
begin
  for var Foreign in pForeign do
    if SameText(Foreign.Id, pId) then
    begin
      if (pWayOut <> '') and SameText(pId, SAVE_REGION_ID) then
        Exit(Format('%s: REFUSED region %s, hand code in a region without a hash (%d line(s) no generator form writes, ' +
          'the first: %s); kept -- %s',
          [pFile, pId, Length(Foreign.Lines), Foreign.Lines[0], pWayOut]));
      Exit(Format('%s: REFUSED region %s, hand code in a region without a hash (%d line(s) no generator form writes, ' +
        'the first: %s); kept -- --overwrite-edited %s overwrites it', [pFile, pId, Length(Foreign.Lines), Foreign.Lines[0], pId]));
    end;
  Result:= Format('%s: REFUSED region %s, hand-edited (its body does not match the hash of its start marker); ' +
    'kept -- --overwrite-edited %s overwrites it', [pFile, pId, pId]);
end;

{ v166 ORMSF166: defined below beside PlanGenOrm; update-orm plans the same helper unit }
procedure GenerateStreamFieldsUnit(pOut: TStrings); forward;
{ 2.11: the sentence with the first TIME WITH TIME ZONE column of a table and the ways out; '' = it has none }
function LostZoneProblem(pRepo: TFDConnection; const pTable: string): string; forward;

{ 2.5 ORMENUMTYPED25: gen-orm / update-orm plan uMicEnumHelpers in the code folder when an enumeration column names an
  explicit-ordinal enumeration the source has no helper for (the whole repository decides, not the --table list, so a
  run for one table never drops another table's helper); nothing without an enumeration source }
procedure PlanPublicUnits(const pUnits: array of string; const pDirs: TArray<string>; const pResolver: TOrmUnitResolver;
  pPlan: TList<TOrmFileChange>; pSkipped: TStrings; const pStorageUnit: string);
var
  Text: TStringList;
  Present: string;
begin
  Text:= TStringList.Create;
  try
    for var BaseUnit: string in pUnits do
    begin
      Present:= OrmBaseUnitFile(BaseUnit, pDirs);
      if (Present = '') and Assigned(pResolver) then
        Present:= pResolver(ORM_UNIT_FILE_QUERY + BaseUnit);
      if Present <> '' then
      begin
        if pSkipped <> nil then
          pSkipped.Add(Format('%s: base unit already present (%s), not planned', [BaseUnit + ORM_FILE_EXT, Present]));
        Continue;
      end;
      Text.Clear;
      Text.AddStrings(OrmPublicUnit(BaseUnit, pStorageUnit));
      pPlan.Add(OrmPlanFile(TPath.Combine(pDirs[0], BaseUnit + ORM_FILE_EXT), Text));
    end;
  finally
    Text.Free;
  end;
end;

{ plans pUnit when a unit of the plan names it and it is neither in a folder nor in the index }
procedure PlanHelperUnit(const pUnit: string; const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPlan: TList<TOrmFileChange>;
  const pStorageUnit: string = ORM_OBJECT_UNIT);
var
  Needed: Boolean;
begin
  Needed:= False;
  for var Change: TOrmFileChange in pPlan do
    Needed:= Needed or ContainsText(Change.NewText, pUnit);
  for var Change: TOrmFileChange in pPlan do
    Needed:= Needed and not SameText(TPath.GetFileNameWithoutExtension(Change.FileName), pUnit);
  if not Needed or (Assigned(pResolver) and (pResolver(ORM_UNIT_QUERY + pUnit) <> '')) then
    Exit;
  PlanPublicUnits([pUnit], pDirs, nil, pPlan, nil, pStorageUnit);
end;

procedure PlanFieldHelperUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPlan: TList<TOrmFileChange>);
begin
  PlanHelperUnit(ORM_FIELD_HELPER_UNIT, pDirs, pResolver, pPlan);
end;

procedure PlanColumnValuesUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPlan: TList<TOrmFileChange>);
begin
  PlanHelperUnit(ORM_COLUMN_VALUES_UNIT, pDirs, pResolver, pPlan);
end;

procedure PlanNextNumberUnit(const pDirs: TArray<string>; const pResolver: TOrmUnitResolver; pPlan: TList<TOrmFileChange>; const pStorageUnit: string);
begin
  PlanHelperUnit(ORM_NEXT_NUMBER_UNIT, pDirs, pResolver, pPlan, pStorageUnit);
end;

procedure PlanEnumHelperUnit(pGen: TOrmGenerator; const pCodeDir: string; pPlan: TList<TOrmFileChange>);
var
  Text: TStringList;
begin
  if pGen.EnumSource = '' then
    Exit;
  Text:= TStringList.Create;
  try
    if GenerateEnumHelperUnit(pGen.EnumSource, pGen.RepositoryEnumTypes, Text) then
      pPlan.Add(OrmPlanFile(TPath.Combine(pCodeDir, ORM_ENUM_HELPER_UNIT + ORM_FILE_EXT), Text));
  finally
    Text.Free;
  end;
end;

function PlanUpdateOrm(pRepo: TFDConnection; const pCodeDir, pServerDir, pClientDir: string;  // dl:ok too-many-parameters@6069 -- REVIEWED 2026-12-26 SELFLZ29: grown to too-many-parameters 13, the reason stands; REVIEWED 2026-12-24 v260 ORMWHOLE26 (12 with 2.6 pDomainBinds; no new one here; was v250 ORMBINDTS25, v155 UPDORM): pOverwrite / pAsk are defaulted additions (Q2) beside pSaveForm; the plan's callers pass the verb options straight through, a record would only move the same list
  const pTables: TArray<string>; pSkipped: TStrings; pSaveForm: TOrmSaveForm;
  const pOverwrite: TArray<string>; const pAsk: TOrmAskOverwrite; const pResolver: TOrmUnitResolver;
  const pTimeStampBind: string; const pDomainBinds: TArray<TOrmDomainBind>; pForm: TOrmFormOptions): TArray<TOrmFileChange>;
var
  Gen: TOrmGenerator;
  L: TList<TOrmFileChange>;
  Helper: TStringList;
  T, Ident: string;
  { 2.6 ORMWHOLE26: the units of table T, planned together (CloseSet) }
  SetPlan: TArray<TOrmFileChange>;
  SetDrafts: TArray<TOrmRegionDraft>;
  SetFiles  : TArray<string>;
  Unreadable: TArray<string>;
  HandScan: TOrmHandCodeScan;
  { 2.7 ORMBIN27: every table and unit of the run }
  AllTables, AllFiles: TArray<string>;
  { 2.11: the tables of the run, the skipped ones too, and those of the repository }
  RunIdents, RepoIdents: TArray<string>;
  { 2.10: the row class unit of table T, which says in which stream form its units are }
  ClassText: string;
  { 2.12: uMicClientDataService, for --new-key-reply }
  KeyBase: TOrmNewKeyBase;

  function StreamHelperNeeded(pPlan: TList<TOrmFileChange>): Boolean;
  var
    C: TOrmFileChange;
  begin
    for C in pPlan do
      if ContainsText(C.NewText, ORM_STREAM_UNIT) then
        Exit(True);
    Result:= False;
  end;

  { why a unit is refused before its regions are read; '' = it is not }
  function EarlyRefusal(const pText: string): string;
  begin
    Result:= '';
    { REVFIX-165: the plan is written as 7-bit ASCII (ApplyOrmChanges); a character above 127 (an accented comment) would become '?' in a unit the verb merely meant to refresh, so the unit is refused like adopt-regions does }
    if not IsAsciiText(pText) then
      Exit('REFUSED, the unit is left unchanged: the unit holds a character above 127; update-orm writes 7-bit ASCII only');
    if (Gen.HasColumn('SOURCE') and HasOrmWithHeader(pText, Ident, 'Source')) or
      (Gen.HasColumn('DEST') and HasOrmWithHeader(pText, Ident, 'Dest')) then
      Result:= 'REFUSED, the unit is left unchanged: a column named SOURCE / DEST hides the parameter inside the old ''with'' header; ' +
        'run repo upgrade-orm-headers first';
  end;

  { 2.6 ORMWHOLE26: hands the regions of the last UpdateRegions call to the set; those of a refused unit are all kept }
  procedure TakeDrafts(const pFile: string; pUnitRefused: Boolean);
  begin
    for var Draft: TOrmRegionDraft in Gen.Drafts do
    begin
      SetDrafts:= SetDrafts + [Draft];
      SetDrafts[High(SetDrafts)].FileName:= pFile;
      SetDrafts[High(SetDrafts)].Kept:= Draft.Kept or pUnitRefused;
    end;
  end;

  function FinalText(const pFile: string): string; forward;

  { 2.12: why the client unit pText may not send a key of 0; '' = it may }
  function NewKeyProblem(const pText: string): string;
  begin
    Result:= '';
    var ServerUnit: string:= if pServerDir = '' then '' else TPath.Combine(pServerDir, ORM_PAS_PREFIX + Ident + '_SERVER' + ORM_FILE_EXT);
    if (ServerUnit <> '') and TFile.Exists(ServerUnit) and not OrmServerDrawsKey(FinalText(ServerUnit), Gen.NewKeyColumn) then
      Exit('Save of ' + ServerUnit + ' draws no number');
    if TRegEx.IsMatch(pText, '(?i)\bclass\s*\(\s*' + ORM_CLIENT_BASE_CLASS + '\s*<') then
      Result:= KeyBase.Problem;
  end;

  procedure One(const pFile: string; pIsInterface: Boolean);
  var
    Before : string; { the text of the file; OldL is the same with CRLF ends }
    OldL   : string;
    NewL   : string;
    Id     : string;
    Refusal: string;
    N: Integer;
    Yes: TArray<string>;
    Change: TOrmFileChange;
  begin
    if not TFile.Exists(pFile) then
    begin
      pSkipped.Add(pFile + ORM_NO_FILE);
      Exit;
    end;
    Before:= ReadUnitText(pFile);
    OldL:= OrmTextToPlan(Before);
    SetFiles:= SetFiles + [pFile];
    AllFiles:= AllFiles + [pFile];
    Gen.Form:= OrmKeptForm(ClassText, OldL, pForm);
    if (ofoNewKey in pForm) and (Gen.NewKeyColumn <> '') then
      Gen.NewKeyRefusal:= NewKeyProblem(OldL);
    Refusal:= EarlyRefusal(OldL);
    if Refusal <> '' then
      pSkipped.Add(pFile + ': ' + Refusal);
    try
      Gen.OverwriteEdited:= pOverwrite;
      NewL:= Gen.UpdateRegions(OldL, T, pIsInterface, N);
      if Refusal <> '' then
      begin
        TakeDrafts(pFile, {pUnitRefused=}True);
        Exit;
      end;
      { 1.55 UPDORM Q2: ask about each kept hand-edited region; the yes ones are overwritten in a second pass }
      Yes:= nil;
      if Assigned(pAsk) then
        for Id in Gen.KeptEdited do
          if pAsk(pFile, Id) then
            Yes:= Yes + [Id];
      if Yes <> nil then
      begin
        Gen.OverwriteEdited:= pOverwrite + Yes;
        NewL:= Gen.UpdateRegions(OldL, T, pIsInterface, N);
      end;
      var WayOut: string:= Gen.UndeclaredSaveBinding(OldL, pTimeStampBind);
      for Id in Gen.KeptEdited do
        pSkipped.Add(RefusedRegionLine(pFile, Id, Gen.KeptForeign, WayOut));
      for Id in Gen.StreamNotes do
        pSkipped.Add(pFile + ': ' + Id);
      { 2.5 ORMBINDSETTING25, 2.6 ORMBIND26: the unit uses a timestamp routine or a domain binding that neither the options nor
        the settings name: refuse it -- never a silent revert; none says the revert is meant }
      var Lost: string:= Gen.LostBinding(OldL, NewL, pTimeStampBind);
      TakeDrafts(pFile, Lost <> '');
      if Lost <> '' then
      begin
        pSkipped.Add(pFile + ': ' + Lost);
        Exit;
      end;
      Change:= ChangeOf(pFile, Before, OrmWithOwnLineEnds(Before, NewL), True);
      Change.Regions:= Gen.ChangedRegions;
      Change.UsesChanges:= Gen.UsesChanges;
      Change.FormChanges:= Gen.FormChanges;
      Change.LabelChanges:= OrmFieldLabelChanges(OldL, NewL);
      Change.FormKept:= (ofoKeepOld in pForm) and OrmHoldsOldForm(NewL);
      SetPlan:= SetPlan + [Change];
      var OldRoutines: string:= Gen.OldRoutinesNote(pFile, NewL, T);
      if OldRoutines <> '' then
        pSkipped.Add(OldRoutines);
    except
      on E: EOrmRegionError do
      begin
        Unreadable:= Unreadable + [pFile];
        if Refusal = '' then
          pSkipped.Add(pFile + ': REFUSED, the unit is left unchanged: ' + E.Message);
      end;
    end;
  end;

  { the text a unit of the set has after the run }
  function FinalText(const pFile: string): string;
  begin
    for var Change: TOrmFileChange in SetPlan do
      if Change.FileName = pFile then
        Exit(Change.NewText);
    Result:= ReadUnitText(pFile);
  end;

  { 2.6 ORMWHOLE26: the units of table T go into the plan together, or none does when a kept region shares a changed column with a
    region that would be written; what the set no longer declares is looked for in the hand code }
  procedure CloseSet;
  begin
    if SetFiles = nil then
      Exit;
    var Shared: TArray<TOrmSharedChange>:= OrmSharedChanges(SetDrafts, Unreadable);
    { 2.12: what happened to the columns, in words }
    var Retyped: TArray<TOrmTypeChange>:= OrmTypeChanges(SetDrafts);
    for var Change: TOrmTypeChange in Retyped do
      pSkipped.Add(OrmTypeChangeLine(T, Change, Shared = nil));
    if Shared = nil then
      HandScan.AddRetyped(Ident, Retyped);
    if Shared <> nil then
    begin
      pSkipped.Add(OrmSetRefusalLine(T, TPath.Combine(pCodeDir, ORM_PAS_PREFIX + Ident + ORM_FILE_EXT), SetFiles, Shared));
      SetPlan:= nil;
      SetDrafts:= nil;
    end;
    L.AddRange(SetPlan);
    var Texts: TArray<string>:= nil;
    for var FileName: string in SetFiles do
    begin
      Texts:= Texts + [FinalText(FileName)];
      HandScan.AddText(FileName, Texts[High(Texts)]);
    end;
    HandScan.AddTable(Ident, OrmGoneMembers(SetDrafts, Texts), Texts);
    { 2.7 ORMINIT27: a kept region 3, or a set left whole, may leave fields without a value }
    var ClassUnit: string:= TPath.Combine(pCodeDir, ORM_PAS_PREFIX + Ident + ORM_FILE_EXT);
    if MatchText(ClassUnit, SetFiles) then
    begin
      OrmListInitializeGaps(ClassUnit, FinalText(ClassUnit), Ident, KnownRegionIds, pSkipped);
      OrmListSelfCopies(ClassUnit, FinalText(ClassUnit), Ident, pSkipped);
    end;
  end;

  { 2.15 --list-delete: the server units of the tables of the run that have no List and Delete get them; the class with both is
    written once, when the folder has none }
  procedure AddListDelete;
  begin
    var Needed: Boolean:= False;
    for var Name: string in RunIdents do
    begin
      var FileName: string:= TPath.Combine(pServerDir, ORM_PAS_PREFIX + Name + '_SERVER' + ORM_FILE_EXT);
      if not TFile.Exists(FileName) then
        Continue;
      var At: Integer:= L.Count - 1;
      while (At >= 0) and not SameText(ExpandFileName(L[At].FileName), ExpandFileName(FileName)) do
        Dec(At);
      var Before: string:= ReadUnitText(FileName);
      var Text: string:= OrmTextToPlan(if At < 0 then Before else L[At].NewText);
      if OrmHasListService(Text) then
        Continue;
      var NewText: string;
      var Why: string:= if IsAsciiText(Text) then OrmAddListService(Text, Name, NewText) else 'the unit holds a character above 127';
      if Why <> '' then
      begin
        pSkipped.Add(FileName + ': REFUSED List and Delete, ' + Why);
        Continue;
      end;
      Needed:= True;
      var Change: TOrmFileChange:= ChangeOf(FileName, Before, OrmWithOwnLineEnds(Before, NewText), True);
      if At < 0 then
        L.Add(Change)
      else
      begin
        { the kind of the change (new / changed / unchanged) is that of the new text; what UpdateRegions said of it stays }
        Change.Regions:= L[At].Regions;
        Change.UsesChanges:= L[At].UsesChanges;
        Change.FormChanges:= L[At].FormChanges;
        Change.LabelChanges:= L[At].LabelChanges;
        Change.FormKept:= L[At].FormKept;
        L[At]:= Change;
      end;
    end;
    var ListUnit: string:= TPath.Combine(pServerDir, ORM_LIST_UNIT + ORM_FILE_EXT);
    if not Needed or TFile.Exists(ListUnit) or (Assigned(pResolver) and (pResolver(ORM_LIST_CLASS) <> '')) then
      Exit;
    var Lines: TStringList:= TStringList.Create;
    try
      Gen.StorageUnit:= OrmStorageUnit([pServerDir, pCodeDir], pResolver, ofoPublicBase in pForm);
      Gen.GenerateListUnit(Lines);
      L.Add(OrmPlanFile(ListUnit, Lines));
    finally
      Lines.Free;
    end;
  end;

  { 2.12: NextID of a server unit written up to 2.11 reads a row the command has not fetched. It stands outside the regions, so every unit
    in the folders gets the repair, also one whose regions stay as they are; with --table only the units of these tables }
  procedure RepairNumbers;
  begin
    var Other: TArray<string>:= nil;
    var Hand: TArray<string>:= nil;
    var Map: TOrmUnitMap:= TOrmUnitMap.Create;
    try
      Map.Add(SEQUENCE_ROUTINE, ORM_NEXT_NUMBER_UNIT);
      for var FileName: string in OrmUnfetchedNumberUnits([pCodeDir, pServerDir]) do
      begin
        var UnitName: string:= TPath.GetFileNameWithoutExtension(FileName);
        if (pTables <> nil) and not MatchText(UnitName.Replace('_SERVER', '', [rfIgnoreCase]).Substring(Length(ORM_PAS_PREFIX)), RunIdents) then
        begin
          Other:= Other + [FileName];
          Continue;
        end;
        var At: Integer:= L.Count - 1;
        while (At >= 0) and not SameText(ExpandFileName(L[At].FileName), FileName) do
          Dec(At);
        var Change: TOrmFileChange;
        if At >= 0 then
          Change:= L[At]
        else
        begin
          var Before: string:= ReadUnitText(FileName);
          Change:= ChangeOf(FileName, Before, Before, {pExists=}True);
        end;
        var NewText: string;
        if not IsValidIdent(UnitName) or not IsAsciiText(Change.OldText) or
          not OrmTryRepairNumber(OrmTextToPlan(Change.NewText), NewText, Change.NumberFixes) then
        begin
          Hand:= Hand + [FileName];
          Continue;
        end;
        var UsesChanges: TArray<string>;
        NewText:= OrmRefreshUses(NewText, function(const pSymbol: string): string
          begin
            Result:= '';
          end, Map, UsesChanges, [ORM_NEXT_NUMBER_UNIT], nil);
        Change.UsesChanges:= Change.UsesChanges + UsesChanges;
        Change.NewText:= OrmWithOwnLineEnds(Change.OldText, NewText);
        Change.Kind:= ockChanged;
        if At >= 0 then
          L[At]:= Change
        else
          L.Add(Change);
      end;
    finally
      Map.Free;
    end;
    OrmNameUnfetchedNumbers(Other, 'run update-orm without --table', pSkipped);
    OrmNameUnfetchedNumbers(Hand, 'update-orm does not change this form, so return NextSequence(ThreadStorage, ''<sequence>'') of uMicNextNumber there',
      pSkipped);
  end;

  { 2.12: the client units on uMicClientDataService override methods the base unit needs then }
  procedure NewKeyBase;
  const
    PAT_USES = '(?i)\bprocedure\s+TakeNewKey\b[^;]*;[^;]*;\s*override\b';
  begin
    if KeyBase.NewText = '' then
      Exit;
    var Overrides: TRegEx:= TRegEx.Create(PAT_USES);
    var Used: Boolean:= False;
    var At: Integer:= -1;
    for var I: Integer:= 0 to L.Count - 1 do
    begin
      Used:= Used or Overrides.IsMatch(L[I].NewText);
      if SameText(ExpandFileName(L[I].FileName), ExpandFileName(KeyBase.FileName)) then
        At:= I;
    end;
    if not Used then
      Exit;
    { the run may have a change of the stream form for it }
    var Change: TOrmFileChange;
    var Old: string:= ReadUnitText(KeyBase.FileName);
    if At >= 0 then
      Change:= L[At]
    else
      Change:= ChangeOf(KeyBase.FileName, Old, Old, {pExists=}True);
    var NewText: string;
    var Problem: string:= OrmAddNewKeyBase(OrmTextToPlan(Change.NewText), NewText);
    if Problem <> '' then
      raise EOrmGenError.CreateFmt('%s: %s; nothing was written', [KeyBase.FileName, Problem]);
    Change.NewText:= OrmWithOwnLineEnds(Old, NewText);
    Change.Kind:= ockChanged;
    Change.FormChanges:= Change.FormChanges + ['SaveKeyError and TakeNewKey, which the client units override'];
    if At >= 0 then
      L[At]:= Change
    else
      L.Add(Change);
  end;

  { 2.7 ORMBIN27: uMicClientDataService and uMicServerDataService have no region; only the stream code and MStreams change }
  procedure SharedBase(const pUnit, pDir: string);
  var
    Change: TOrmFileChange;
    Count: Integer;
    Old: string;
  begin
    var FileName: string:= OrmBaseUnitFile(pUnit, [pDir, pCodeDir]);
    if (FileName = '') or (AllTables = nil) then
      Exit;
    AllFiles:= AllFiles + [FileName];
    Old:= ReadUnitText(FileName);
    if not IsAsciiText(Old) then
    begin
      pSkipped.Add(FileName + ': REFUSED, the unit is left unchanged: the unit holds a character above 127; update-orm writes 7-bit ASCII only');
      Exit;
    end;
    Change:= ChangeOf(FileName, Old, OrmWithOwnLineEnds(Old, Gen.UpdateRegions(OrmTextToPlan(Old), AllTables[0], False, Count)), True);
    Change.UsesChanges:= Gen.UsesChanges;
    Change.FormChanges:= Gen.FormChanges;
    for var Note: string in Gen.StreamNotes do
      pSkipped.Add(FileName + ': ' + Note);
    if (Change.FormChanges <> nil) or MatchText('uses -MStreams', Change.UsesChanges) then
      L.Add(Change);
  end;

begin
  HandScan:= TOrmHandCodeScan.Create(KnownRegionIds);
  L:= TList<TOrmFileChange>.Create;
  Gen:= TOrmGenerator.Create(pRepo);
  Gen.SaveForm:= pSaveForm;
  Gen.Form:= pForm;
  Gen.TimeStampBind:= if SameText(pTimeStampBind, ORM_TS_BIND_NONE) then '' else pTimeStampBind;
  Gen.UnitResolver:= pResolver;
  Gen.EnumSource:= OrmEnumSourceFile([pCodeDir]);
  try
    Gen.StorageUnit:= OrmStorageUnit([pCodeDir, pServerDir], pResolver, ofoPublicBase in pForm);
    { with ofoKeepOld no unit changes its form, so the base units need not fit the other one }
    if ofoKeepOld not in pForm then
      CheckOrmFormBase([pCodeDir, pServerDir, pClientDir], pForm, pResolver);
    Gen.DomainBinds:= MergeDomainBinds(LoadDomainBinds(pRepo), pDomainBinds);
    if ofoNewKey in pForm then
    begin
      KeyBase:= OrmNewKeyBase(ORM_CLIENT_BASE_UNIT, [pClientDir, pCodeDir], pResolver);
      if not KeyBase.Found then
        KeyBase.Problem:= ORM_CLIENT_BASE_UNIT + ORM_FILE_EXT + ' is not in the folders of this run';
      if pServerDir = '' then
        pSkipped.Add('--new-key-reply: the server units were not checked, name their folder with --server-dir. Save there has to draw the key of a new row');
    end;
    for T in CheckedTables(Gen, pTables) do
    begin
      Gen.LoadTable(T);
      Ident:= OrmIdentifier(T);
      RunIdents:= RunIdents + [Ident];
      ClassText:= '';
      var ClassFile: string:= TPath.Combine(pCodeDir, ORM_PAS_PREFIX + Ident + ORM_FILE_EXT);
      if (ofoKeepOld in pForm) and TFile.Exists(ClassFile) then
        ClassText:= ReadUnitText(ClassFile);
      { TableTools would empty every region of such a table; update-orm leaves it alone }
      if Gen.FieldCount = 0 then
      begin
        pSkipped.Add(T + ': no field row with FIELD_KIND = 1; regions left unchanged');
        Continue;
      end;
      var Problem: string:= LostZoneProblem(pRepo, T);  // the units of an older version load and save such a column without its zone
      if Problem <> '' then
      begin
        pSkipped.Add(Format('%s: REFUSED, the units of %s are left unchanged: %s', [ClassFile, T, Problem]));
        Continue;
      end;
      AllTables:= AllTables + [Ident];
      SetPlan:= nil;
      SetDrafts:= nil;
      SetFiles:= nil;
      Unreadable:= nil;
      One(TPath.Combine(pCodeDir, ORM_INTF_PREFIX + Ident + ORM_FILE_EXT), True);
      One(TPath.Combine(pCodeDir, ORM_PAS_PREFIX + Ident + ORM_FILE_EXT), False);
      if pServerDir <> '' then
        One(TPath.Combine(pServerDir, ORM_PAS_PREFIX + Ident + '_SERVER' + ORM_FILE_EXT), False);
      if pClientDir <> '' then
        One(TPath.Combine(pClientDir, ORM_PAS_PREFIX + Ident + '_CLIENT' + ORM_FILE_EXT), False);
      CloseSet;
    end;
    { the lines of hand code that use what the units no longer declare }
    for var Dir: string in [pCodeDir, pServerDir, pClientDir] do
      HandScan.AddFolder(Dir);
    HandScan.Run(pSkipped);
    for var Name: string in Gen.TableNames do
      RepoIdents:= RepoIdents + [OrmIdentifier(Name)];
    RepairNumbers;
    if (ofoListDelete in pForm) and (pServerDir <> '') then
      AddListDelete;
    OrmListOtherSelfCopies([pCodeDir, pServerDir, pClientDir], AllFiles, RepoIdents, RunIdents, pSkipped);
    { 2.7 ORMBIN27: the shared base units follow the form too; whoever calls Writer / Reader is named }
    if [ofoBinaryServices, ofoKeepOld] * pForm = [ofoBinaryServices] then
    begin
      SharedBase(ORM_CLIENT_BASE_UNIT, pClientDir);
      SharedBase(ORM_SERVER_BASE_UNIT, pServerDir);
    end;
    NewKeyBase;
    if [ofoBinaryObjects, ofoKeepOld] * pForm = [ofoBinaryObjects] then
      for var Dir: string in [pCodeDir, pServerDir, pClientDir] do
        pSkipped.AddStrings(OrmStreamCallers(Dir, AllTables, AllFiles));
    { v166 ORMSF166: regions 10 / 11 put uMicStreamFields into a unit's uses clause; like gen-orm, plan the helper once when it is in neither the code folder nor the index (an existing one is never touched) }
    if StreamHelperNeeded(L) and not TFile.Exists(TPath.Combine(pCodeDir, ORM_STREAM_UNIT + ORM_FILE_EXT)) and
      not (Assigned(pResolver) and (pResolver('StreamOut') <> '')) then
    begin
      Helper:= TStringList.Create;
      try
        GenerateStreamFieldsUnit(Helper);
        L.Add(OrmPlanFile(TPath.Combine(pCodeDir, ORM_STREAM_UNIT + ORM_FILE_EXT), Helper));
      finally
        Helper.Free;
      end;
    end;
    if ofoBinaryServices in pForm then
      PlanFieldHelperUnit([pCodeDir, pServerDir], pResolver, L);
    PlanColumnValuesUnit([pCodeDir, pServerDir], pResolver, L);
    PlanNextNumberUnit([pCodeDir, pServerDir], pResolver, L, Gen.StorageUnit);
    PlanHelperUnit(ORM_FIELD_LABELS_UNIT, [pCodeDir], pResolver, L);
    PlanEnumHelperUnit(Gen, pCodeDir, L);
    Result:= L.ToArray;
  finally
    HandScan.Free;
    Gen.Free;
    L.Free;
  end;
end;

{ REVFIX-166 (REV-166 blocker): the skipped line of a unit a rewriting verb refuses because ApplyOrmChanges writes 7-bit
  ASCII and a character above 127 would come back as '?'. pKept says what stays as it is. }
function NonAsciiRefusal(const pFile, pKept: string): string;
begin
  Result:= pFile + ': REFUSED, ' + pKept + ': the unit holds a character above 127; the verb writes 7-bit ASCII only ' +
    '(save the unit without it, or change it by hand)';
end;

{ 1.66 ORMT2-D (T5): the tables whose i / u pair is in the overloaded-Assign form once the upgrade has run. REVFIX-166:
  a pair PlanUpgradeOrmHeaders refuses (a unit with a character above 127) is not converted, so it is not listed and
  --fix-callers rewrites none of its calls. }
function ConvertedAssignTables(pGen: TOrmGenerator; const pCodeDir: string; const pTables: TArray<string>): TArray<string>;
var
  Notes: TStringList;
  T, Ident, FileName, IntfName, NewI, NewL, OldI, OldL: string;
begin
  Result:= nil;
  Notes:= TStringList.Create;
  try
    for T in CheckedTables(pGen, pTables) do
    begin
      Ident:= OrmIdentifier(T);
      FileName:= TPath.Combine(pCodeDir, ORM_PAS_PREFIX + Ident + ORM_FILE_EXT);
      IntfName:= TPath.Combine(pCodeDir, ORM_INTF_PREFIX + Ident + ORM_FILE_EXT);
      if not (TFile.Exists(FileName) and TFile.Exists(IntfName)) then
        Continue;
      OldI:= ReadUnitText(IntfName);
      OldL:= ReadUnitText(FileName);
      if not (IsAsciiText(OldI) and IsAsciiText(OldL)) then
        Continue;
      UpgradeOrmAssignPair(OldI, UpgradeOrmHeaderText(OldL, Ident, Notes), Ident, True, Notes, NewI, NewL);
      if IsAssignOverloadPair(NewI, NewL, Ident) then
        Result:= Result + [Ident];
    end;
  finally
    Notes.Free;
  end;
end;

{ 1.66 ORMT2-D (T5): per file (full path, case-insensitive) the text with the calls of AssignI on a converted table's class
  or interface rewritten, and the 'L:C ...' line of each rewrite. A file with a stale site is listed and left out. }
procedure PlanCallerFixes(const pSites: TArray<TOrmCallerSite>; const pIdents: TArray<string>;
  pTexts: TDictionary<string, string>; pFixes: TDictionary<string, TArray<string>>; pSkipped: TStrings);
var
  ByFile: TDictionary<string, TArray<TOrmCallerSite>>;
  Known: TArray<TOrmCallerSite>;
  Site: TOrmCallerSite;
  Ident, FileName, Text, NewText, Line: string;
  Fixed, Stale: TStringList;
begin
  ByFile:= TDictionary<string, TArray<TOrmCallerSite>>.Create(TIStringComparer.Ordinal);
  Fixed:= TStringList.Create;
  Stale:= TStringList.Create;
  try
    for Site in pSites do
      for Ident in pIdents do
        if CallerSiteIsOfTable(Site, Ident) then
        begin
          FileName:= ExpandFileName(Site.FileName);
          if ByFile.TryGetValue(FileName, Known) then
            ByFile[FileName]:= Known + [Site]
          else
            ByFile.Add(FileName, [Site]);
          Break;
        end;
    for FileName in ByFile.Keys do
    begin
      if not TFile.Exists(FileName) then
      begin
        pSkipped.Add(FileName + ': in the index but not on disk (stale index? reindex): its calls of AssignI left unchanged');
        Continue;
      end;
      Fixed.Clear;
      Stale.Clear;
      Text:= ReadUnitText(FileName);
      if not IsAsciiText(Text) then
      begin
        pSkipped.Add(NonAsciiRefusal(FileName, 'its calls of AssignI are left unchanged'));
        Continue;
      end;
      NewText:= FixAssignICallSites(Text, ByFile[FileName], Fixed, Stale);
      for Line in Stale do
        pSkipped.Add(Format('%s(%s): the file no longer reads AssignI( where the index has the call (stale index? reindex): ' +
          'no call in this file rewritten', [FileName, Line]));
      if (Stale.Count = 0) and (NewText <> Text) then
      begin
        pTexts.Add(FileName, NewText);
        pFixes.Add(FileName, Fixed.ToStringArray);
      end;
    end;
  finally
    Stale.Free;
    Fixed.Free;
    ByFile.Free;
  end;
end;

function PlanUpgradeOrmHeaders(pRepo: TFDConnection; const pCodeDir: string; const pTables: TArray<string>;
  pSkipped: TStrings; const pCallerSites: TArray<TOrmCallerSite>): TArray<TOrmFileChange>;
var
  Gen: TOrmGenerator;
  L: TList<TOrmFileChange>;
  Notes: TStringList;
  Texts, Planned: TDictionary<string, string>;
  Fixes: TDictionary<string, TArray<string>>;
  T, Ident, FileName, IntfName, Note, OldL, HdrL, NewL, OldI, NewI, CallFile, Text: string;
  HasIntf: Boolean;
  Line: Integer;
  Change: TOrmFileChange;

  { the change of one file; a file --fix-callers rewrote starts from that text and carries its fix lines }
  function Planned1(const pFileName, pOldText, pNewText: string): TOrmFileChange;
  begin
    Result:= ChangeOf(pFileName, pOldText, pNewText, True);
    if not Fixes.TryGetValue(ExpandFileName(pFileName), Result.CallerFixes) then
      Result.CallerFixes:= nil;
    Texts.Remove(ExpandFileName(pFileName));
  end;

  { the text --fix-callers planned for a file, else pDiskText }
  function TextOf(const pFileName, pDiskText: string): string;
  begin
    if not Texts.TryGetValue(ExpandFileName(pFileName), Result) then
      Result:= pDiskText;
  end;

begin
  L:= TList<TOrmFileChange>.Create;
  Gen:= TOrmGenerator.Create(pRepo);
  Notes:= TStringList.Create;
  Texts:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  Planned:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  Fixes:= TDictionary<string, TArray<string>>.Create(TIStringComparer.Ordinal);
  try
    if pCallerSites <> nil then
      PlanCallerFixes(pCallerSites, ConvertedAssignTables(Gen, pCodeDir, pTables), Texts, Fixes, pSkipped);
    for T in CheckedTables(Gen, pTables) do
    begin
      Ident:= OrmIdentifier(T);
      FileName:= TPath.Combine(pCodeDir, ORM_PAS_PREFIX + Ident + ORM_FILE_EXT);
      if not TFile.Exists(FileName) then
      begin
        pSkipped.Add(FileName + ORM_NO_FILE);
        Continue;
      end;
      Notes.Clear;
      OldL:= ReadUnitText(FileName);
      IntfName:= TPath.Combine(pCodeDir, ORM_INTF_PREFIX + Ident + ORM_FILE_EXT);
      HasIntf:= TFile.Exists(IntfName);
      OldI:= if HasIntf then ReadUnitText(IntfName) else '';
      { REVFIX-166: the pair is written as 7-bit ASCII; a unit with a character above 127 refuses both (a half pair does not compile) }
      if not IsAsciiText(OldL) or not IsAsciiText(OldI) then
      begin
        pSkipped.Add(NonAsciiRefusal(if IsAsciiText(OldL) then IntfName else FileName,
          Format('both units of %s are left unchanged', [T])));
        Continue;
      end;
      HdrL:= UpgradeOrmHeaderText(TextOf(FileName, OldL), Ident, Notes);
      UpgradeOrmAssignPair(TextOf(IntfName, OldI), HdrL, Ident, HasIntf, Notes, NewI, NewL);
      L.Add(Planned1(FileName, OldL, NewL));
      if HasIntf then
        L.Add(Planned1(IntfName, OldI, NewI));
      for Note in Notes do
        pSkipped.Add(FileName + ': ' + Note);
    end;
    { 1.66 ORMT2-D: the other files --fix-callers rewrote (hand code, wherever the index found it) }
    for CallFile in Texts.Keys.ToArray do
      L.Add(Planned1(CallFile, ReadUnitText(CallFile), Texts[CallFile]));
    for Change in L do
      Planned.AddOrSetValue(ExpandFileName(Change.FileName), Change.NewText);
    { calls of AssignI in hand code are only listed: the verb never edits code it did not generate (--fix-callers aside) }
    for CallFile in TDirectory.GetFiles(pCodeDir, '*' + ORM_FILE_EXT, TSearchOption.soAllDirectories) do
    begin
      if not Planned.TryGetValue(ExpandFileName(CallFile), Text) then
        Text:= ReadUnitText(CallFile);
      for Line in FindAssignICalls(Text) do
        pSkipped.Add(Format('%s(%d): a call of AssignI stays (hand code); change it to Assign', [CallFile, Line]));
    end;
    Result:= L.ToArray;
  finally
    Fixes.Free;
    Planned.Free;
    Texts.Free;
    Notes.Free;
    Gen.Free;
    L.Free;
  end;
end;

function OrmPlanFile(const pFileName: string; pLines: TStrings): TOrmFileChange;
var
  Exists: Boolean;
  OldL: string;
begin
  { 1.67 ORM167 (ORMGEN7): every caller plans a wholly generated unit, so no line keeps the TableTools padding
    (trailing-whitespace); region hashes ignore whitespace, so no hash changes }
  TrimLineEnds(pLines);
  Exists:= TFile.Exists(pFileName);
  OldL:= if Exists then ReadUnitText(pFileName) else '';
  Result:= ChangeOf(pFileName, OldL, StampOrmRegions(OrmJoinLines(pLines)), Exists);
end;

function OrmBeginEndPlan(const pPlan: TArray<TOrmFileChange>; pOnlyNew: Boolean): TArray<TOrmFileChange>;
begin
  Result:= pPlan;
  for var I: Integer:= 0 to High(Result) do
    if (Result[I].Kind = ockNew) or not pOnlyNew then
    begin
      var Kept: Boolean:= Result[I].FormKept;
      Result[I]:= ChangeOf(Result[I].FileName, Result[I].OldText, StampOrmRegions(OrmWithBlocks(Result[I].NewText)), Result[I].Kind <> ockNew);
      Result[I].FormKept:= Kept;
    end;
end;

{ v161 ORMGEN4.2: the names pOld declares ('<name> =' at the start of a line) in its interface section outside the
  DB-RAD regions that pNew names as a whole word (case-insensitive) and does not declare itself. Only the interface
  section is read: a type the generated declarations name must be visible there, and the implementation section
  holds code lines ('  Count = 0) then') that would look like declarations. }
function HandDeclsNamedByNew(const pOld, pNew: string): TArray<string>;
const
  DECL_PATTERN = '^\s*([A-Za-z_]\w*)\s*=';
var
  Line, Id, Name: string;
  InRegion: Boolean;
  M: TMatch;
begin
  Result:= nil;
  InRegion:= False;
  for Line in OrmSplitLines(pOld) do
  begin
    if SameText(Line.Trim, 'implementation') then
      Break;
    if IsOrmRegionStart(Line, Id) then
      InRegion:= True
    else if IsOrmRegionEnd(Line) then
      InRegion:= False
    else if not InRegion then
    begin
      M:= TRegEx.Match(Line, DECL_PATTERN);
      if not M.Success then
        Continue;
      Name:= M.Groups[1].Value;
      if TRegEx.IsMatch(pNew, '\b' + Name + '\b', [roIgnoreCase]) and
        not TRegEx.IsMatch(pNew, '(?m)^\s*' + Name + '\s*=', [roIgnoreCase]) and not MatchText(Name, Result) then
        Result:= Result + [Name];
    end;
  end;
end;

{ the stored columns of a table that meet a condition in SQL }
function ColumnsWhere(pRepo: TFDConnection; const pTable, pCondition: string): TArray<string>;
const
  SQL_COLUMNS =
    'SELECT FIELD_NAME FROM DL_FIELDS_INFO WHERE TABLE_NAME = :T AND FIELD_KIND = 1 ' +
    'AND COALESCE(ISCALCULATED, 0) = 0 AND COALESCE(ISLOOKUP, 0) = 0 AND (%s) ORDER BY FIELD_NAME';
var
  Q: TFDQuery;
begin
  Result:= nil;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pRepo;
    Q.SQL.Text:= Format(SQL_COLUMNS, [pCondition]);
    BindText(Q.ParamByName('T'), pTable);
    Q.Open;
    while not Q.Eof do
    begin
      Result:= Result + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TypelessColumns(pRepo: TFDConnection; const pTable: string): TArray<string>;
begin
  Result:= ColumnsWhere(pRepo, pTable, 'TRIM(COALESCE(VAR_TYPE, '''')) = '''' OR TRIM(COALESCE(FIELD_AS_TYPE, '''')) = ''''');
end;

{ the sentence for a table whose name had to be changed for Delphi into the name of another table; '' = no such table }
function SameIdentifier(pRepo: TFDConnection; const pTable: string): string;
var
  Q: TFDQuery;
begin
  Result:= '';
  if OrmIdentifier(pTable) = pTable then
    Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pRepo;
    Q.Open(SQL_TABLE_NAMES);
    while not Q.Eof do
    begin
      var Other: string:= Q.Fields[0].AsString;
      if (Other <> pTable) and SameText(OrmIdentifier(Other), OrmIdentifier(pTable)) then
        Exit(Format('its class would have the name of the class of the table %s; give the table another name', [Other]));
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function RefuseTypeless(pRepo: TFDConnection; const pTable, pUnitFile: string; pSkipped: TStrings): Boolean;
var
  Cols: TArray<string>;
  Note: string;
begin
  Cols:= TypelessColumns(pRepo, pTable);
  if Cols <> nil then
    Note:= Format('%s: REFUSED, both units of %s are left unchanged: column %s has no VAR_TYPE / FIELD_AS_TYPE ' +
      '(table %s; fill the repository row first)', [pUnitFile, pTable, Cols[0], pTable])
  else
  begin
    { 2.7: a class cannot have a property and a constructor of one name (E2254), whatever is written before the name }
    { 2.9: nor can one be written for a name no Delphi name can be made of }
    Note:= OrmNameProblem(pTable, ColumnsWhere(pRepo, pTable, '1 = 1'));
    if Note = '' then
      Note:= SameIdentifier(pRepo, pTable);
    if Note = '' then
      Exit(False);
    Note:= Format('%s: REFUSED, no unit of %s is written: %s', [pUnitFile, pTable, Note]);
    Cols:= [Note];
  end;
  Result:= Cols <> nil;
  if not Result then
    Exit;
  if pSkipped = nil then
    raise EOrmGenError.Create(Note);
  pSkipped.Add(Note);
end;

function LostZoneProblem(pRepo: TFDConnection; const pTable: string): string;
const
  FB_TIME_TZ = 28;
begin
  var Cols: TArray<string>:= ColumnsWhere(pRepo, pTable, Format('FIELD_TYPE = %d', [FB_TIME_TZ]));
  Result:= if Cols = nil then '' else Format('column %s is a TIME WITH TIME ZONE, and FireDAC reads and stores such a value without its zone; ' +
    'make it a TIMESTAMP WITH TIME ZONE or a TIME, or leave it out of the units (FIELD_KIND of its repository row = NULL)', [Cols[0]]);
end;

function RefuseTable(pRepo: TFDConnection; const pTable, pUnitFile: string; pSkipped: TStrings): Boolean;
begin
  if RefuseTypeless(pRepo, pTable, pUnitFile, pSkipped) then
    Exit(True);
  var Problem: string:= LostZoneProblem(pRepo, pTable);
  Result:= Problem <> '';
  if not Result then
    Exit;
  Problem:= Format('%s: REFUSED, no unit of %s is written: %s', [pUnitFile, pTable, Problem]);
  if pSkipped = nil then
    raise EOrmGenError.Create(Problem);
  pSkipped.Add(Problem);
end;

{ v166 ORMGEN6 (owner Q2, approved 2026-12-03): Writer / Reader were one `Result:= Result and AStream.X(f);` per
  column, so their cyclomatic / cognitive score grew with the table (each `and` counts). StreamOut / StreamIn take
  the `and`: one overload per TABZMemoryStream.WriteB / Read overload ORM3's MStreams declares for a value type,
  so overload resolution, the default ALittleEndian and the short-circuit (no stream call once pOk is False) are
  those of the old line -- the bytes on the stream do not change. }
const
  STREAM_VALUE_TYPES: array [0 .. 16] of string = ('string', 'TStringList', 'TBytes', 'Boolean', 'Byte',
    'TSQLTimeStamp', 'TSQLTimeStampOffset', 'TBcd', 'Word', 'SmallInt', 'Integer', 'Cardinal', 'Int64', 'Single',
    'Double', 'TDateTime', 'TPicture');

procedure GenerateStreamFieldsUnit(pOut: TStrings);
begin
  pOut.Add('unit ' + ORM_STREAM_UNIT + ';');
  pOut.Add('');
  pOut.Add('{ Generated once by the drag-lint ORM generator (repo gen-orm) beside the ORM units, and kept when it exists.');
  pOut.Add('  The Writer / Reader of every Tmc<T> data class (regions DB-RAD 10 / 11) stream one column per call.');
  pOut.Add('  StreamOut / StreamIn run the TABZMemoryStream call only while pOk is True and fold its result into pOk:');
  pOut.Add('  exactly the former `pOk:= pOk and pStream.WriteB(pValue)` / `pOk:= pOk and pStream.Read(pValue)`, short-');
  pOut.Add('  circuit included, so the stream bytes do not change. One overload per WriteB / Read overload of MStreams. }');
  pOut.Add('');
  pOut.Add('interface');
  pOut.Add('');
  pOut.Add('uses');
  pOut.Add('  System.Classes,');
  pOut.Add('  System.SysUtils,');
  pOut.Add('  Data.SqlTimSt,');
  pOut.Add('  Data.FmtBcd,');
  pOut.Add('  Vcl.Graphics,');
  pOut.Add('  MStreams;');
  pOut.Add('');
  for var T: string in STREAM_VALUE_TYPES do
  begin
    pOut.Add(Format('/// <summary>Writes pValue (%s) to pStream while pOk holds; pOk becomes the write''s result.</summary>', [T]));
    pOut.Add('/// <param name="pOk">In: whether every earlier call succeeded; out: that and this write''s result.</param>');
    pOut.Add('/// <param name="pStream">The stream written; not called once pOk is False.</param>');
    pOut.Add('/// <param name="pValue">The column value written.</param>');
    pOut.Add(Format('procedure StreamOut(var pOk: Boolean; pStream: TABZMemoryStream; const pValue: %s); overload;', [T]));
    if T <> 'TBytes' then  { a byte array is read with its count: region 11 calls Read(f, Len) itself }
    begin
      pOut.Add(Format('/// <summary>Reads pValue (%s) from pStream while pOk holds; pOk becomes the read''s result.</summary>', [T]));
      pOut.Add('/// <param name="pOk">In: whether every earlier call succeeded; out: that and this read''s result.</param>');
      pOut.Add('/// <param name="pStream">The stream read; not called once pOk is False.</param>');
      pOut.Add('/// <param name="pValue">The column value read; unchanged once pOk is False.</param>');
      pOut.Add(Format('procedure StreamIn(var pOk: Boolean; pStream: TABZMemoryStream; var pValue: %s); overload;', [T]));
    end;
  end;
  pOut.Add('');
  pOut.Add('implementation');
  for var T: string in STREAM_VALUE_TYPES do
  begin
    pOut.Add('');
    pOut.Add(Format('procedure StreamOut(var pOk: Boolean; pStream: TABZMemoryStream; const pValue: %s);', [T]));
    pOut.Add('begin');
    pOut.Add('  if pOk then');
    pOut.Add('    pOk:= pStream.WriteB(pValue);');
    pOut.Add('end;');
    if T <> 'TBytes' then
    begin
      pOut.Add('');
      pOut.Add(Format('procedure StreamIn(var pOk: Boolean; pStream: TABZMemoryStream; var pValue: %s);', [T]));
      pOut.Add('begin');
      pOut.Add('  if pOk then');
      pOut.Add('    pOk:= pStream.Read(pValue);');
      pOut.Add('end;');
    end;
  end;
  pOut.Add('');
  pOut.Add('end.');
end;

const
  { v170 REGSPLIT (owner 2026-12-06, ORMGEN8): the one design-time registration unit, the design-only package that
    contains it, and the Tool Palette page TableTools registered on }
  ORM_REGISTER_UNIT = 'uMicOrmRegister';
  ORM_DESIGN_PACKAGE = 'dclMicOrm';
  ORM_PACKAGE_EXT = '.dpk';
  ORM_PALETTE_PAGE = 'Micronite';
  { line-too-long reports a line above 1020 characters: a RegisterComponents line with its marker stays below it }
  ORM_REGISTER_LINE_MAX = 1000;

type
  { v170 REGSPLIT: one ORM unit of the code folder as the design-time pair sees it }
  TOrmDesignUnit = record
    Ident: string;           { the spelling of Tmc<Ident> in the unit }
    UnitFile: string;        { u<Ident>.PAS as the folder / the plan spells it }
    IntfFile: string;        { i<Ident>.PAS, '' when the folder holds none }
    SelfRegisters: Boolean;  { the unit still declares its own Register (generated before 1.70) }
  end;

{ v170 REGSPLIT: the ORM units pCodeDir holds once pPlan is applied, sorted by file name: every u<X>.PAS that declares
  Tmc<X> as a class, read from the plan where the plan writes it, else from the disk }
function OrmDesignUnits(const pCodeDir: string; pPlan: TList<TOrmFileChange>): TArray<TOrmDesignUnit>;
var
  Names, Texts: TDictionary<string, string>;
  Keys: TArray<string>;
  M: TMatch;
  U: TOrmDesignUnit;
begin
  Result:= nil;
  Names:= TDictionary<string, string>.Create;
  Texts:= TDictionary<string, string>.Create;
  try
    if TDirectory.Exists(pCodeDir) then
      for var F: string in TDirectory.GetFiles(pCodeDir, '*' + ORM_FILE_EXT) do
      begin
        Names.AddOrSetValue(UpperCase(TPath.GetFileName(F)), TPath.GetFileName(F));
        Texts.AddOrSetValue(UpperCase(TPath.GetFileName(F)), ReadUnitText(F));
      end;
    for var C: TOrmFileChange in pPlan do
    begin
      if not Names.ContainsKey(UpperCase(TPath.GetFileName(C.FileName))) then
        Names.Add(UpperCase(TPath.GetFileName(C.FileName)), TPath.GetFileName(C.FileName));
      Texts.AddOrSetValue(UpperCase(TPath.GetFileName(C.FileName)), C.NewText);
    end;
    Keys:= Texts.Keys.ToArray;
    TArray.Sort<string>(Keys);
    for var K: string in Keys do
    begin
      if not K.StartsWith(UpperCase(ORM_PAS_PREFIX)) then
        Continue;
      U.Ident:= Copy(TPath.GetFileNameWithoutExtension(K), Length(ORM_PAS_PREFIX) + 1, MaxInt);
      M:= TRegEx.Match(Texts[K], '(?im)^\s*Tmc(' + TRegEx.Escape(U.Ident) + ')\s*=\s*class\b');
      if not M.Success then
        Continue;
      U.Ident:= M.Groups[1].Value;
      U.UnitFile:= Names[K];
      U.IntfFile:= if Names.ContainsKey(UpperCase(ORM_INTF_PREFIX) + U.Ident.ToUpper + ORM_FILE_EXT) then
        Names[UpperCase(ORM_INTF_PREFIX) + U.Ident.ToUpper + ORM_FILE_EXT] else '';
      U.SelfRegisters:= TRegEx.IsMatch(Texts[K], '(?im)^\s*procedure\s+Register\s*;');
      Result:= Result + [U];
    end;
  finally
    Texts.Free;
    Names.Free;
  end;
end;

{ v170 REGSPLIT: pLine with the generator's one component-palette-icon review }
function PaletteReviewed(const pLine: string): string;
begin
  Result:= GenReviewed(pLine, 'component-palette-icon', 'the palette icon (.dcr) belongs to the design-time package ' +
    ORM_DESIGN_PACKAGE + ', not to a generated unit');
end;

{ v170 REGSPLIT: the RegisterComponents calls of pClasses, as few lines as line-too-long allows, each reviewed once }
procedure AddRegisterLines(pOut: TStrings; const pClasses: TArray<string>);
const
  CALL_HEAD = '  RegisterComponents(''' + ORM_PALETTE_PAGE + ''', [';
  CALL_TAIL = ']);';
  SEP = ', ';
var
  Chunk: TList<string>;
  Budget, Used: Integer;
begin
  Budget:= ORM_REGISTER_LINE_MAX - (Length(PaletteReviewed('x')) - 1) - Length(CALL_HEAD) - Length(CALL_TAIL);
  Used:= 0;
  Chunk:= TList<string>.Create;
  try
    for var C: string in pClasses do
    begin
      if (Chunk.Count > 0) and (Used + Length(SEP) + Length(C) > Budget) then
      begin
        pOut.Add(PaletteReviewed(CALL_HEAD + string.Join(SEP, Chunk.ToArray) + CALL_TAIL));
        Chunk.Clear;
        Used:= 0;
      end;
      Used:= if Chunk.Count = 0 then Length(C) else Used + Length(SEP) + Length(C);
      Chunk.Add(C);
    end;
    if Chunk.Count > 0 then
      pOut.Add(PaletteReviewed(CALL_HEAD + string.Join(SEP, Chunk.ToArray) + CALL_TAIL));
  finally
    Chunk.Free;
  end;
end;

{ v170 REGSPLIT: uMicOrmRegister -- Register puts every Tmc<T> of pUnits on the palette, except a unit that still
  registers itself (the package contains it, so the IDE calls its own Register; a second registration would raise) }
procedure GenerateRegisterUnit(const pUnits: TArray<TOrmDesignUnit>; pOut: TStrings);
var
  RegClasses, Units: TArray<string>;
begin
  RegClasses:= nil;
  Units:= nil;
  for var U: TOrmDesignUnit in pUnits do
    if not U.SelfRegisters then
    begin
      RegClasses:= RegClasses + ['Tmc' + U.Ident];
      Units:= Units + [TPath.GetFileNameWithoutExtension(U.UnitFile)];
    end;
  pOut.Add('unit ' + ORM_REGISTER_UNIT + ';');
  pOut.Add('');
  pOut.Add('{ Generated by the drag-lint ORM generator (repo gen-orm) and rewritten on every run: do not edit.');
  pOut.Add('  The one design-time unit with a Register procedure (owner ruling 2026-12-06): the ORM units are runtime units,');
  pOut.Add('  linked statically into CLIENT and SERVER, and register nothing. Only the design-time package ' + ORM_DESIGN_PACKAGE +
    ORM_PACKAGE_EXT + ' lists it. }');
  pOut.Add('');
  pOut.Add('interface');
  pOut.Add('');
  pOut.Add('/// <summary>Puts every generated ORM component of the folder on the ' + ORM_PALETTE_PAGE + ' page of the Tool Palette.</summary>');
  pOut.Add('/// <remarks>Called by the IDE when it loads the design-time package ' + ORM_DESIGN_PACKAGE + '; CLIENT and SERVER never call it.</remarks>');
  pOut.Add('procedure Register;');
  pOut.Add('');
  pOut.Add('implementation');
  pOut.Add('');
  if Units <> nil then
  begin
    pOut.Add('uses');
    pOut.Add('  System.Classes,');
    for var I: Integer:= 0 to High(Units) do
      pOut.Add('  ' + Units[I] + (if I = High(Units) then ';' else ','));
    pOut.Add('');
  end;
  pOut.Add('procedure Register;');
  pOut.Add('begin');
  AddRegisterLines(pOut, RegClasses);
  pOut.Add('end;');
  pOut.Add('');
  pOut.Add('end.');
end;

{ v170 REGSPLIT: dclMicOrm.dpk -- design-only; contains the registration unit and every ORM unit pair. There is no
  runtime ORM package to require (CLIENT / SERVER link the units statically), so the package holds the units itself }
procedure GenerateDesignPackage(const pUnits: TArray<TOrmDesignUnit>; const pHelpers: TArray<string>; pOut: TStrings);
var
  Entries: TArray<string>;
begin
  Entries:= [ORM_REGISTER_UNIT + ' in ''' + ORM_REGISTER_UNIT + ORM_FILE_EXT + ''''];
  { v240 ORMGEN24: the helper units the ORM units use (uMicStreamFields): contained, never implicitly imported (W1033) }
  for var H: string in pHelpers do
    Entries:= Entries + [H + ' in ''' + H + ORM_FILE_EXT + ''''];
  for var U: TOrmDesignUnit in pUnits do
  begin
    if U.IntfFile <> '' then
      Entries:= Entries + [TPath.GetFileNameWithoutExtension(U.IntfFile) + ' in ''' + U.IntfFile + ''''];
    Entries:= Entries + [TPath.GetFileNameWithoutExtension(U.UnitFile) + ' in ''' + U.UnitFile + ''''];
  end;
  pOut.Add('package ' + ORM_DESIGN_PACKAGE + ';');
  pOut.Add('');
  pOut.Add('{ Generated by the drag-lint ORM generator (repo gen-orm) and rewritten on every run: do not edit.');
  pOut.Add('  Design time only (owner ruling 2026-12-06): the Tool Palette and a compile check of the ORM units. CLIENT and');
  pOut.Add('  SERVER link the units statically, so no runtime ORM package exists to require: the package contains them. }');
  pOut.Add('');
  pOut.Add('{$DESCRIPTION ''' + ORM_PALETTE_PAGE + ' ORM components (design time)''}');
  pOut.Add('{$DESIGNONLY}');
  pOut.Add('{$IMPLICITBUILD ON}');
  pOut.Add('');
  pOut.Add('requires');
  { the IDE loads these packages itself: a unit of theirs implicitly imported here would collide at load (W1033) }
  pOut.Add('  rtl,');
  pOut.Add('  vcl,');
  pOut.Add('  dbrtl,');
  pOut.Add('  FireDACCommon,');
  pOut.Add('  FireDACCommonDriver,');
  pOut.Add('  FireDAC;');
  pOut.Add('');
  pOut.Add('contains');
  for var I: Integer:= 0 to High(Entries) do
    pOut.Add('  ' + Entries[I] + (if I = High(Entries) then ';' else ','));
  pOut.Add('');
  pOut.Add('end.');
end;

{ v170 REGSPLIT: plans uMicOrmRegister.PAS and dclMicOrm.dpk into pCodeDir over the ORM units the folder holds once
  pPlan is applied (a gen-orm run over one table keeps the others registered) }
procedure PlanDesignTimePair(const pCodeDir: string; pPlan: TList<TOrmFileChange>);
var
  Units: TArray<TOrmDesignUnit>;
  Text: TStringList;
begin
  Units:= OrmDesignUnits(pCodeDir, pPlan);
  { v240 ORMGEN24: the stream helper the units use, when the folder holds it or this plan writes it }
  var HelperFile: string:= TPath.Combine(pCodeDir, ORM_STREAM_UNIT + ORM_FILE_EXT);
  var HelperThere: Boolean:= TFile.Exists(HelperFile);
  for var C: TOrmFileChange in pPlan do
    HelperThere:= HelperThere or SameText(C.FileName, HelperFile);
  var Helpers: TArray<string>:= nil;
  if HelperThere then
    Helpers:= [ORM_STREAM_UNIT];
  { 2.5 ORMENUMTYPED25: the generated enumeration helpers, the same way }
  var EnumHelperFile: string:= TPath.Combine(pCodeDir, ORM_ENUM_HELPER_UNIT + ORM_FILE_EXT);
  var EnumHelperThere: Boolean:= TFile.Exists(EnumHelperFile);
  for var C: TOrmFileChange in pPlan do
    EnumHelperThere:= EnumHelperThere or SameText(C.FileName, EnumHelperFile);
  if EnumHelperThere then
    Helpers:= Helpers + [ORM_ENUM_HELPER_UNIT];
  Text:= TStringList.Create;
  try
    GenerateRegisterUnit(Units, Text);
    pPlan.Add(OrmPlanFile(TPath.Combine(pCodeDir, ORM_REGISTER_UNIT + ORM_FILE_EXT), Text));
    Text.Clear;
    GenerateDesignPackage(Units, Helpers, Text);
    pPlan.Add(OrmPlanFile(TPath.Combine(pCodeDir, ORM_DESIGN_PACKAGE + ORM_PACKAGE_EXT), Text));
  finally
    Text.Free;
  end;
end;

function PlanGenOrm(pRepo: TFDConnection; const pCodeDir: string; const pTables: TArray<string>;
  const pGuidProvider: TFunc<TGUID>; const pResolver: TOrmUnitResolver; pSkipped: TStrings;
  const pDomainBinds: TArray<TOrmDomainBind>; pForm: TOrmFormOptions): TArray<TOrmFileChange>;
var
  Gen: TOrmGenerator;
  L: TList<TOrmFileChange>;
  Intf, Pas: TStringList;
  T, Ident: string;
  Pair: TArray<TOrmFileChange>;
  Change: TOrmFileChange;
  Hand: TArray<string>;
begin
  L:= TList<TOrmFileChange>.Create;
  Gen:= TOrmGenerator.Create(pRepo);
  Intf:= TStringList.Create;
  Pas:= TStringList.Create;
  try
    CheckOrmFormBase([pCodeDir], pForm, pResolver);
    Gen.Form:= pForm;
    Gen.GuidProvider:= pGuidProvider;
    Gen.UnitResolver:= pResolver;
    Gen.EnumSource:= OrmEnumSourceFile([pCodeDir]);
    Gen.DomainBinds:= MergeDomainBinds(LoadDomainBinds(pRepo), pDomainBinds);
    for T in CheckedTables(Gen, pTables) do
    begin
      { v162 ORMGEN5.2 D1: a column with no type cannot be generated: refuse the table, name the column }
      if RefuseTable(pRepo, T, ORM_INTF_PREFIX + OrmIdentifier(T) + ORM_FILE_EXT, pSkipped) then
        Continue;
      Intf.Clear;
      Pas.Clear;
      Gen.GenerateNewTableObject(T, Intf, Pas);
      Ident:= OrmIdentifier(T);
      Pair:= [OrmPlanFile(TPath.Combine(pCodeDir, ORM_INTF_PREFIX + Ident + ORM_FILE_EXT), Intf),
        OrmPlanFile(TPath.Combine(pCodeDir, ORM_PAS_PREFIX + Ident + ORM_FILE_EXT), Pas)];
      { v161 ORMGEN4.2 / v169 ORM168 (OQ14): a fresh unit would drop a hand-written type the generated code names: warn, still plan }
      for Change in Pair do
      begin
        Hand:= HandDeclsNamedByNew(Change.OldText, Pair[0].NewText + Pair[1].NewText);
        if Hand = nil then
          Continue;
        if pSkipped <> nil then
          pSkipped.Add(Format('%s: WARNING, %s declared outside the DB-RAD regions and named by the generated code; the fresh unit ' +
            'of %s drops it -- run repo update-orm instead (it keeps the text outside the regions)',
            [Change.FileName, string.Join(', ', Hand), T]));
      end;
      L.AddRange(Pair);
    end;
    { v166 ORMGEN6: the stream helpers regions 10 / 11 call -- once, when a unit was planned and the helper unit is
      in neither the code folder nor the index }
    if (L.Count > 0) and (ofoBinaryObjects not in pForm) and not TFile.Exists(TPath.Combine(pCodeDir, ORM_STREAM_UNIT + ORM_FILE_EXT)) and
      not (Assigned(pResolver) and (pResolver('StreamOut') <> '')) then
    begin
      Pas.Clear;
      GenerateStreamFieldsUnit(Pas);
      L.Add(OrmPlanFile(TPath.Combine(pCodeDir, ORM_STREAM_UNIT + ORM_FILE_EXT), Pas));
    end;
    if L.Count > 0 then
      PlanEnumHelperUnit(Gen, pCodeDir, L);
    PlanHelperUnit(ORM_FIELD_LABELS_UNIT, [pCodeDir], pResolver, L);
    { 2.7 ORMBIN27: the base units of the row classes, on request }
    if (L.Count > 0) and (ofoPublicBase in pForm) then
      PlanPublicUnits(ORM_PUBLIC_OBJECT_UNITS, [pCodeDir], pResolver, L, pSkipped, ORM_STORAGE_UNIT);
    { v170 REGSPLIT (owner 2026-12-06, ORMGEN8): the units register nothing; one design-time unit + package do. 2.7: not with the
      public base units, a new project has no Tool Palette page for its rows }
    if (L.Count > 0) and (ofoPublicBase not in pForm) then
      PlanDesignTimePair(pCodeDir, L);
    Result:= L.ToArray;
  finally
    Pas.Free;
    Intf.Free;
    Gen.Free;
    L.Free;
  end;
end;

function ApplyOrmChanges(const pChanges: TArray<TOrmFileChange>; pBackup: Boolean): Integer;
var
  C: TOrmFileChange;
begin
  Result:= 0;
  { all of them before the first one is written }
  for C in pChanges do
    if C.Kind <> ockUnchanged then
      CheckOrmFileName(C.FileName);
  for C in pChanges do
  begin
    if C.Kind = ockUnchanged then
      Continue;
    if pBackup and TFile.Exists(C.FileName) then
      BackupOrmFile(C.FileName);
    WriteOrmFile(C.FileName, TEncoding.ASCII.GetBytes(C.NewText));
    Inc(Result);
  end;
end;

function OrmChangeDiff(const pChange: TOrmFileChange): string;
var
  OldL, NewL: TArray<string>;
  SB: TStringBuilder;
  I, J, OS, NS: Integer;
  Hunks: Integer;

  procedure EmitHunk(pOS, pOE, pNS, pNE: Integer);
  begin
    { trim the lines both sides share at the end of the hunk }
    while (pOE > pOS) and (pNE > pNS) and (OldL[pOE - 1] = NewL[pNE - 1]) do
    begin
      Dec(pOE);
      Dec(pNE);
    end;
    if (pOE = pOS) and (pNE = pNS) then
      Exit;
    Inc(Hunks);
    SB.Append(Format('@@ line %d @@', [pOS + 1])).Append(#13#10);
    while pOS < pOE do
    begin
      SB.Append('-').Append(OldL[pOS]).Append(#13#10);
      Inc(pOS);
    end;
    while pNS < pNE do
    begin
      SB.Append('+').Append(NewL[pNS]).Append(#13#10);
      Inc(pNS);
    end;
  end;

begin
  if pChange.Kind = ockUnchanged then
    Exit('');
  OldL:= OrmSplitLines(pChange.OldText);
  NewL:= OrmSplitLines(pChange.NewText);
  Hunks:= 0;
  SB:= TStringBuilder.Create;
  try
    SB.Append('--- ').Append(pChange.FileName).Append(#13#10);
    SB.Append('+++ ').Append(pChange.FileName).Append(#13#10);
    if pChange.Kind = ockNew then
    begin
      SB.Append(Format('@@ new file, %d lines @@', [Length(NewL)])).Append(#13#10);
      for J:= 0 to High(NewL) do
        SB.Append('+').Append(NewL[J]).Append(#13#10);
      Exit(SB.ToString);
    end;
    { walk both texts; a hunk runs from the first differing line to the next region end
      on each side (update-orm changes only region bodies) }
    I:= 0;
    J:= 0;
    while (I < Length(OldL)) and (J < Length(NewL)) do
    begin
      if OldL[I] = NewL[J] then
      begin
        Inc(I);
        Inc(J);
        Continue;
      end;
      OS:= I;
      NS:= J;
      while (I < Length(OldL)) and not IsOrmRegionEnd(OldL[I]) do
        Inc(I);
      while (J < Length(NewL)) and not IsOrmRegionEnd(NewL[J]) do
        Inc(J);
      { two different lines that are both region ends: take them, so the walk always moves }
      if (I = OS) and (J = NS) then
      begin
        Inc(I);
        Inc(J);
      end;
      EmitHunk(OS, I, NS, J);
    end;
    EmitHunk(I, Length(OldL), J, Length(NewL));
    if Hunks = 0 then
      SB.Append('@@ line ends only @@').Append(#13#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;
end.
