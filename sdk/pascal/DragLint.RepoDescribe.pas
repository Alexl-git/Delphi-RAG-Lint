unit DragLint.RepoDescribe;

{ FR3-SDK (drag-lint 1.62; schema 10 since 1.69): read-only reader of a drag-lint field repository (.dlrepo, schema 2..10) that returns the
  contract of `drag-lint repo describe --json` as Delphi records. Standalone: RTL + FireDAC only, no DRagLint.* unit,
  so a third party (FDGridProvider, ORM3 tools) can compile it from the sdk folder alone.
  Contract: FR3-CLI CONTRACT-describe.md (frozen) -- the parity runner holds both sides to the same bytes. }

interface

uses
  System.SysUtils, System.Classes, FireDAC.Comp.Client;

const
  /// <summary>Highest repository schema this reader knows; a newer file is read by its known columns only.</summary>
  DL_REPO_DESCRIBE_MAX_SCHEMA = 10;
  /// <summary>Lowest schema the reader accepts; an older file must go through `drag-lint repo migrate` first.</summary>
  DL_REPO_DESCRIBE_MIN_SCHEMA = 2;
  /// <summary>Kinds offered when the caller names none (internal-calc and aggregate are never offered by default).</summary>
  DL_REPO_DEFAULT_KINDS = 'data,calc,lookup,unbound';

type
  /// <summary>Any failure of the reader.</summary>
  /// <remarks>The message is one line, "&lt;path&gt;: &lt;cause&gt;". The CLI maps it to exit 1.</remarks>
  EDLRepoDescribe = class(Exception);

  /// <summary>The table is not in DL_FIELDS_INFO.</summary>
  /// <remarks>The message names the nearest table names (CLI exit 2).</remarks>
  EDLRepoUnknownTable = class(EDLRepoDescribe);

  /// <summary>One stated attribute of a field; an attribute that is not stated is not in the list.</summary>
  /// <remarks>Name vocabulary, in this fixed order: CAPTION WIDTH VISIBLE ALIGNMENT DISPLAY_FORMAT EDIT_FORMAT
  /// READONLY PROPERTIES_CLASS PROPERTIES COLUMN_NAME COLUMN_INDEX UNBOUND_KIND EVENTS.
  /// Source is one of field, grid, default, kind, field+grid.</remarks>
  TDLRepoAttr = record
    Name: string;
    /// <summary>The value as text; PROPERTIES lines are separated by LF.</summary>
    Value: string;
    Source: string;
  end;

  /// <summary>One field of the table: identity, Firebird type facts and the stated attributes.</summary>
  TDLRepoFieldDesc = record
    Field: string;
    /// <summary>1-based position in the returned (kind-filtered) list; fields are sorted by name (ordinal).</summary>
    Order: Integer;
    /// <summary>data, calc, lookup, internal-calc, aggregate or unbound.</summary>
    Kind: string;
    /// <summary>checked, or unchecked for kind unbound (OQ4: unbound entries are offered unchecked).</summary>
    Offer: string;
    /// <summary>TFieldType-like name: Integer SmallInt LargeInt WideString Bytes Memo Blob Boolean Date Time DateTime
    /// TimeStampOffset Single Float FMTBcd; '' = no type (unbound without VAR_TYPE).</summary>
    DataType: string;
    Size, Precision, Scale: Integer;
    Attrs: TArray<TDLRepoAttr>;
    /// <summary>The value of attribute pName, '' when it is not stated.</summary>
    function AttrValue(const pName: string): string;
    /// <summary>True when attribute pName is stated.</summary>
    function HasAttr(const pName: string): Boolean;
    /// <summary>The Source of attribute pName, '' when it is not stated.</summary>
    function AttrSource(const pName: string): string;
  end;

  /// <summary>The whole contract of `repo describe --json`.</summary>
  TDLRepoTableDesc = record
    /// <summary>Full path of the repository file.</summary>
    Repo: string;
    Schema: Integer;
    /// <summary>The table as stored.</summary>
    Table: string;
    /// <summary>The overlay form / view as given by the caller, '' when no overlay was asked for.</summary>
    Form, View: string;
    Fields: TArray<TDLRepoFieldDesc>;
    Remarks: TArray<string>;
  end;

  /// <summary>Read-only reader of a .dlrepo.</summary>
  /// <remarks>Opens the file read-only (OpenMode=ReadOnly, BusyTimeout=2000), never writes, never migrates. Not
  /// thread-safe: one instance per thread. Owns its FireDAC connection; Close or Destroy releases it. A column that
  /// the file does not have is read as NULL (presence of the column, never version arithmetic).</remarks>
  TDLRepoDescribe = class
  strict private
    FConn: TFDConnection;
    FPath: string;
    FSchemaVersion: Integer;
    function HasTable(const pName: string): Boolean;
    function SchemaOfFile: Integer;
    function NearestTables(const pTable: string): string;
  public
    /// <summary>Creates a closed reader.</summary>
    constructor Create;
    /// <summary>Closes the repository and frees the reader.</summary>
    destructor Destroy; override;
    /// <summary>Opens the repository read-only and checks its schema.</summary>
    /// <param name="pRepoPath">Path of the .dlrepo file.</param>
    /// <exception cref="EDLRepoDescribe">The file is missing, not a repository, or older than schema 2.</exception>
    /// <remarks>A schema above DL_REPO_DESCRIBE_MAX_SCHEMA opens normally; Describe then adds one remark.</remarks>
    procedure Open(const pRepoPath: string);
    /// <summary>Closes the repository; safe to call twice.</summary>
    procedure Close;
    /// <summary>Describes one table of the open repository.</summary>
    /// <param name="pTable">Table name, case-insensitive (ASCII).</param>
    /// <param name="pForm">Overlay form name, '' for none; needs pView as well.</param>
    /// <param name="pView">Overlay view name, '' for none.</param>
    /// <param name="pKinds">Comma list of data, calc, lookup, internal-calc, aggregate, unbound; '' = DL_REPO_DEFAULT_KINDS.</param>
    /// <returns>The table record; fields sorted by name, attributes in vocabulary order.</returns>
    /// <exception cref="EDLRepoUnknownTable">The table is not in DL_FIELDS_INFO.</exception>
    /// <exception cref="EDLRepoDescribe">The repository is not open, pForm without pView (or the reverse), or an
    /// unknown word in pKinds.</exception>
    function Describe(const pTable: string; const pForm: string = ''; const pView: string = '';
      const pKinds: string = ''): TDLRepoTableDesc;
    /// <summary>Builds a NEW empty, active TFDMemTable from the typed fields of pDesc.</summary>
    /// <param name="pDesc">A record from Describe.</param>
    /// <param name="pOwner">Owner component; nil = the caller frees the result.</param>
    /// <returns>Fields in the order of pDesc; unbound and untyped entries get no field; DisplayLabel = the CAPTION
    /// attribute when one is stated. Bytes map to ftVarBytes, Memo to ftMemo.</returns>
    function FieldsAsDataSet(const pDesc: TDLRepoTableDesc; pOwner: TComponent = nil): TFDMemTable;
    /// <summary>Finds the repository of a project, as the engine does for rules 2 and 4.</summary>
    /// <param name="pProjectFile">Project file (.dproj / .dpr).</param>
    /// <returns>"fieldRepository" of the project's _D-RAG\drag-lint-project.json (relative to the project folder; the
    /// file need not exist), else &lt;project folder&gt;\_DL-REPO\&lt;base&gt;.dlrepo when it exists, else ''.</returns>
    /// <remarks>The manifest step (rule 3) is not ported; pass an explicit path to Open instead.</remarks>
    class function LocateRepo(const pProjectFile: string): string;
    /// <summary>The schema version of the open repository (PRAGMA user_version), 0 when closed.</summary>
    property SchemaVersion: Integer read FSchemaVersion;
  end;

/// <summary>Opens pRepo, describes pTable and closes again.</summary>
/// <param name="pRepo">Path of the .dlrepo file.</param>
/// <param name="pTable">Table name.</param>
/// <param name="pForm">Overlay form, '' for none.</param>
/// <param name="pView">Overlay view, '' for none.</param>
/// <returns>The table record with the default kinds.</returns>
/// <exception cref="EDLRepoDescribe">See TDLRepoDescribe.Open and Describe.</exception>
function DLRepoDescribe(const pRepo, pTable, pForm, pView: string): TDLRepoTableDesc;

implementation

uses
  System.Generics.Collections, System.Generics.Defaults, System.IOUtils, System.JSON, System.StrUtils, System.Math, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Def, FireDAC.Stan.Param, FireDAC.Stan.Error,
  FireDAC.Stan.Async, FireDAC.Phys.Intf, FireDAC.Phys, FireDAC.Phys.SQLite, FireDAC.Phys.SQLiteWrapper.Stat,
  FireDAC.DApt, FireDAC.Comp.DataSet, FireDAC.Stan.Pool;

const
  BUSY_TIMEOUT_MS = '2000';
  PIXELS_PER_CHAR = 7;
  DEFAULT_SIZE_MEMO_FIELD = 0;
  DEFAULT_BCD_PRECISION = 18;
  NEAREST_MAX = 5;
  CFG_KEY = 'fieldRepository';
  KIND_WORDS = ',data,calc,lookup,internal-calc,aggregate,unbound,';
  // FIELD_KIND codes
  FK_DATA = 1;
  FK_CALC = 2;
  FK_LOOKUP = 3;
  FK_INTERNAL_CALC = 4;
  FK_AGGREGATE = 5;
  FK_UNBOUND = 10;
  // Firebird FIELD_TYPE codes
  FB_SHORT = 7;
  FB_LONG = 8;
  FB_FLOAT = 10;
  FB_DATE = 12;
  FB_TIME = 13;
  FB_CHAR = 14;
  FB_INT64 = 16;
  FB_BOOLEAN = 23;
  FB_DEC16 = 24;
  FB_DEC34 = 25;
  FB_INT128 = 26;
  FB_DOUBLE = 27;
  FB_TIME_TZ = 28;
  FB_TIMESTAMP_TZ = 29;
  FB_TIMESTAMP = 35;
  FB_VARCHAR = 37;
  FB_BLOB = 261;
  SUBTYPE_TEXT = 1;
  ALIGN_MAX = 2;

type
  /// One row of DL_GRID_COLUMNS of the table asked for; absent columns are '' / -1.
  TGridRow = record
    Form, View, Column, Field, PropClass, Props, Caption, Events: string;
    ColIndex, Width: Integer;
  end;

  TEventCol = record
    Col, Name: string;
  end;

const
  EVENT_COLS: array[0..5] of TEventCol = (
    (Col: 'ONGETTEXT_BODY'; Name: 'OnGetText'), (Col: 'ONSETTEXT_BODY'; Name: 'OnSetText'),
    (Col: 'ONVALIDATE_BODY'; Name: 'OnValidate'), (Col: 'ONCHANGE_BODY'; Name: 'OnChange'),
    (Col: 'GRID_DISPLAYTEXT_BODY'; Name: 'OnGetDisplayText'), (Col: 'GRID_DRAWCELL_BODY'; Name: 'OnCustomDrawCell'));

function TDLRepoFieldDesc.AttrValue(const pName: string): string;
var
  VAttr: TDLRepoAttr;
begin
  Result := '';
  for VAttr in Attrs do
    if VAttr.Name = pName then
      Exit(VAttr.Value);
end;

function TDLRepoFieldDesc.HasAttr(const pName: string): Boolean;
var
  VAttr: TDLRepoAttr;
begin
  Result := False;
  for VAttr in Attrs do
    if VAttr.Name = pName then
      Exit(True);
end;

function TDLRepoFieldDesc.AttrSource(const pName: string): string;
var
  VAttr: TDLRepoAttr;
begin
  Result := '';
  for VAttr in Attrs do
    if VAttr.Name = pName then
      Exit(VAttr.Source);
end;

{ ---- small readers over a query row: a column the file does not have reads as NULL ---- }

function QStr(pQuery: TFDQuery; const pName: string): string;
var
  VField: TField;
begin
  VField := pQuery.FindField(pName);
  Result := if (VField = nil) or VField.IsNull then '' else VField.AsString;
end;

function QInt(pQuery: TFDQuery; const pName: string; pDefault: Integer): Integer;
var
  VField: TField;
begin
  VField := pQuery.FindField(pName);
  Result := if (VField = nil) or VField.IsNull then pDefault else VField.AsInteger;
end;

function QBool(pQuery: TFDQuery; const pName: string; pDefault: Boolean): Boolean;
var
  VText: string;
begin
  VText := QStr(pQuery, pName);
  Result := if VText = '' then pDefault else (VText = '1') or SameText(VText, 'true');
end;

function Lf(const pText: string): string;
begin
  Result := pText.Replace(#13#10, #10).Replace(#13, #10);
end;

function KindName(pCode: Integer; out pKnown: Boolean): string;
begin
  pKnown := True;
  case pCode of
    FK_DATA: Result := 'data';
    FK_CALC: Result := 'calc';
    FK_LOOKUP: Result := 'lookup';
    FK_INTERNAL_CALC: Result := 'internal-calc';
    FK_AGGREGATE: Result := 'aggregate';
    FK_UNBOUND: Result := 'unbound';
  else
    pKnown := False;
    Result := 'data';
  end;
end;

function MapDataType(pQuery: TFDQuery): string;
var
  VVar: string;
  VType, VSub: Integer;
  VScaled: Boolean;
begin
  if pQuery.FieldByName('FIELD_TYPE').IsNull then
  begin
    VVar := QStr(pQuery, 'VAR_TYPE');
    if SameText(VVar, 'integer') then
      Result := 'Integer'
    else if SameText(VVar, 'double') then
      Result := 'Float'
    else if SameText(VVar, 'string') then
      Result := 'WideString'
    else if SameText(VVar, 'TDateTime') then
      Result := 'DateTime'
    else if SameText(VVar, 'Boolean') then
      Result := 'Boolean'
    else if SameText(VVar, 'Int64') then
      Result := 'LargeInt'
    else
      Result := '';
    Exit;
  end;
  VType := QInt(pQuery, 'FIELD_TYPE', 0);
  VSub := QInt(pQuery, 'FIELD_SUBTYPE', 0);
  VScaled := QInt(pQuery, 'FIELD_SCALE', 0) <> 0;
  case VType of
    FB_SHORT: Result := if VScaled then 'FMTBcd' else 'SmallInt';
    FB_LONG: Result := if VScaled then 'FMTBcd' else 'Integer';
    FB_INT64: Result := if VScaled then 'FMTBcd' else 'LargeInt';
    FB_FLOAT: Result := 'Single';
    FB_DOUBLE: Result := 'Float';
    FB_DATE: Result := 'Date';
    FB_TIME, FB_TIME_TZ: Result := 'Time';
    FB_TIMESTAMP: Result := 'DateTime';
    FB_TIMESTAMP_TZ: Result := 'TimeStampOffset';
    FB_CHAR, FB_VARCHAR: Result := if VSub = SUBTYPE_TEXT then 'Bytes' else 'WideString';
    FB_BLOB: Result := if VSub = SUBTYPE_TEXT then 'Memo' else 'Blob';
    FB_BOOLEAN: Result := 'Boolean';
    FB_DEC16, FB_DEC34, FB_INT128: Result := 'FMTBcd';
  else
    Result := '';
  end;
end;

procedure AddAttr(pList: TList<TDLRepoAttr>; const pName, pValue, pSource: string);
var
  VAttr: TDLRepoAttr;
begin
  VAttr.Name := pName;
  VAttr.Value := pValue;
  VAttr.Source := pSource;
  pList.Add(VAttr);
end;

{ ---- TDLRepoDescribe ---- }

constructor TDLRepoDescribe.Create;
begin
  inherited Create;
  FConn := TFDConnection.Create(nil);
  FConn.LoginPrompt := False;
  FConn.ResourceOptions.SilentMode := True;
end;

destructor TDLRepoDescribe.Destroy;
begin
  Close;
  FConn.Free;
  inherited Destroy;
end;

function TDLRepoDescribe.HasTable(const pName: string): Boolean;
begin
  Result := FConn.ExecSQLScalar('SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = :n',
    [pName]) > 0;
end;

function TDLRepoDescribe.SchemaOfFile: Integer;
begin
  Result := FConn.ExecSQLScalar('PRAGMA user_version');
  if (Result = 0) and HasTable('DL_META') then
    Result := StrToIntDef(string(FConn.ExecSQLScalar(
      'SELECT META_VALUE FROM DL_META WHERE META_KEY = ''schema_version''', [])), 0);
end;

procedure TDLRepoDescribe.Open(const pRepoPath: string);
var
  VFull: string;
begin
  Close;
  VFull := ExpandFileName(pRepoPath);
  if not TFile.Exists(VFull) then
    raise EDLRepoDescribe.Create(VFull + ': repository file not found');
  FConn.Params.Clear;
  FConn.Params.Values['DriverID'] := 'SQLite';
  FConn.Params.Values['Database'] := VFull;
  FConn.Params.Values['OpenMode'] := 'ReadOnly';
  FConn.Params.Values['BusyTimeout'] := BUSY_TIMEOUT_MS;
  try
    FConn.Connected := True;
    FPath := VFull;
    if not HasTable('DL_FIELDS_INFO') then
      raise EDLRepoDescribe.Create(VFull + ': not a drag-lint field repository (no DL_FIELDS_INFO)');
    FSchemaVersion := SchemaOfFile;
    if FSchemaVersion < DL_REPO_DESCRIBE_MIN_SCHEMA then
      raise EDLRepoDescribe.CreateFmt('%s: schema %d is older than %d; run `drag-lint repo migrate` first',
        [VFull, FSchemaVersion, DL_REPO_DESCRIBE_MIN_SCHEMA]);
  except
    on E: EDLRepoDescribe do
    begin
      Close;
      raise;
    end;
    on E: Exception do
    begin
      Close;
      raise EDLRepoDescribe.Create(VFull + ': ' + E.Message.Replace(#13, ' ').Replace(#10, ' '));  // dl:ok taint-path-traversal -- REVIEWED 2026-12-01 INT-2A: the SDK opens the repository file the caller names (that is its contract); the path only reaches a read-only SQLite open and this error text, no file is written
    end;
  end;
end;

procedure TDLRepoDescribe.Close;
begin
  if FConn.Connected then
    FConn.Connected := False;
  FSchemaVersion := 0;
  FPath := '';
end;

function TDLRepoDescribe.NearestTables(const pTable: string): string;
var
  VQuery: TFDQuery;
  VNames: TStringList;
  VName, VUpper: string;
  I: Integer;
begin
  VNames := TStringList.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FConn;
    VQuery.Open('SELECT DISTINCT TABLE_NAME FROM DL_FIELDS_INFO ORDER BY TABLE_NAME');
    VUpper := UpperCase(pTable);
    while not VQuery.Eof do
    begin
      VName := VQuery.Fields[0].AsString;
      if ContainsText(VName, pTable) or ContainsText(pTable, VName) or (VUpper = '') then
        VNames.Add(VName);
      VQuery.Next;
    end;
    if VNames.Count = 0 then
    begin
      VQuery.First;
      while (not VQuery.Eof) and (VNames.Count < NEAREST_MAX) do
      begin
        VNames.Add(VQuery.Fields[0].AsString);
        VQuery.Next;
      end;
    end;
    while VNames.Count > NEAREST_MAX do
      VNames.Delete(VNames.Count - 1);
    Result := '';
    for I := 0 to VNames.Count - 1 do
      Result := Result + (if I > 0 then ', ' else '') + VNames[I];
  finally
    VQuery.Free;
    VNames.Free;
  end;
end;

function TDLRepoDescribe.Describe(const pTable, pForm, pView, pKinds: string): TDLRepoTableDesc;
var
  VQuery, VAux: TFDQuery;
  VGrid: TList<TGridRow>;
  VFields: TList<TDLRepoFieldDesc>;
  VRemarks: TList<string>;
  VKinds, VWord: string;
  VOverlay: Boolean;
  VPrecisions: TDictionary<string, Integer>;

  procedure LoadGrid;
  var
    VRow: TGridRow;
  begin
    if not HasTable('DL_GRID_COLUMNS') then
      Exit;
    try
      VAux.Open('SELECT * FROM DL_GRID_COLUMNS WHERE UPPER(TABLE_NAME) = UPPER(:t)', [pTable]);
      while not VAux.Eof do
      begin
        VRow.Form := QStr(VAux, 'FORM_NAME');
        VRow.View := QStr(VAux, 'VIEW_NAME');
        VRow.Column := QStr(VAux, 'COLUMN_NAME');
        VRow.Field := QStr(VAux, 'FIELD_NAME');
        VRow.PropClass := QStr(VAux, 'PROPERTIES_CLASS_NAME');
        VRow.Props := Lf(QStr(VAux, 'PROPERTIES'));
        VRow.Caption := QStr(VAux, 'CAPTION');
        VRow.Events := QStr(VAux, 'EVENT_NAMES');
        VRow.ColIndex := QInt(VAux, 'COLUMN_INDEX', 0);
        VRow.Width := QInt(VAux, 'WIDTH', 0);
        VGrid.Add(VRow);
        VAux.Next;
      end;
    finally
      VAux.Close;
    end;
  end;

  procedure LoadPrecisions;
  begin
    if not HasTable('DL_DOMAINS') then
      Exit;
    try
      VAux.Open('SELECT * FROM DL_DOMAINS');
      while not VAux.Eof do
      begin
        VPrecisions.AddOrSetValue(UpperCase(QStr(VAux, 'DOMAIN_NAME')), QInt(VAux, 'FIELD_PRECISION', 0));
        VAux.Next;
      end;
    finally
      VAux.Close;
    end;
  end;

  function AnyOverlayRow: Boolean;
  var
    VRow: TGridRow;
  begin
    Result := False;
    for VRow in VGrid do
      if SameText(VRow.Form, pForm) and SameText(VRow.View, pView) then
        Exit(True);
  end;

  // The overlay row of one field: lowest COLUMN_INDEX, then COLUMN_NAME (ordinal).
  function FindOverlay(const pField: string; out pRow: TGridRow): Boolean;
  var
    VRow: TGridRow;
  begin
    pRow := Default(TGridRow);
    Result := False;
    if not VOverlay then
      Exit;
    for VRow in VGrid do
      if SameText(VRow.Field, pField) and SameText(VRow.Form, pForm) and SameText(VRow.View, pView) and  // dl:ok boolean-expression-complexity@6b3f -- REVIEWED 2026-11-30 FR3-SDK: the overlay pick order (lowest COLUMN_INDEX then ordinal COLUMN_NAME) is the CLI contract; one predicate mirrors DRagLint.FieldRepo.Describe, byte-parity gated
        ((not Result) or (VRow.ColIndex < pRow.ColIndex) or
        ((VRow.ColIndex = pRow.ColIndex) and (CompareStr(VRow.Column, pRow.Column) < 0))) then
      begin
        pRow := VRow;
        Result := True;
      end;
  end;

  // The first row of the field with a non-empty properties class, ordered by FORM|VIEW|COLUMN (ordinal).
  function FindFirstClassRow(const pField: string; out pRow: TGridRow): Boolean;
  var
    VRow: TGridRow;
    VBest, VKey: string;
  begin
    pRow := Default(TGridRow);
    Result := False;
    for VRow in VGrid do
      if SameText(VRow.Field, pField) and (VRow.PropClass <> '') then
      begin
        VKey := VRow.Form + '|' + VRow.View + '|' + VRow.Column;
        if (not Result) or (CompareStr(VKey, VBest) < 0) then
        begin
          pRow := VRow;
          VBest := VKey;
          Result := True;
        end;
      end;
  end;

  procedure ReadOneField(const pQuery: TFDQuery);  // dl:ok cyclomatic-complexity@3242 -- REVIEWED 2026-11-30 FR3-SDK: one flat column-to-attribute mapping per repository field, mirrors the CLI builder; splitting would diverge from it, byte-parity gated
  var
    VField: TDLRepoFieldDesc;
    VAttrs: TList<TDLRepoAttr>;
    VOv, VPr: TGridRow;
    VHasOv, VHasPr, VKnown, VFromField, VFromGrid: Boolean;
    VCode, VWidth, VAlign: Integer;
    VCap, VCapSource, VEvents, VName, VDomain: string;
    VEvList: TStringList;
    VCol: TEventCol;
    VPart: string;
  begin
    VField := Default(TDLRepoFieldDesc);
    VField.Field := QStr(pQuery, 'FIELD_NAME');
    VCode := QInt(pQuery, 'FIELD_KIND', FK_DATA);
    VField.Kind := KindName(VCode, VKnown);
    if not VKnown then
      VRemarks.Add(Format('unknown FIELD_KIND %d for %s.%s', [VCode, Result.Table, VField.Field]));
    if not VKinds.Contains(',' + VField.Kind + ',') then
      Exit;
    VField.Order := VFields.Count + 1;
    VField.Offer := if VField.Kind = 'unbound' then 'unchecked' else 'checked';
    VField.DataType := MapDataType(pQuery);
    if VField.DataType = 'WideString' then
    begin
      VField.Size := QInt(pQuery, 'CHAR_LENGTH', 0);
      if VField.Size <= 0 then
        VField.Size := QInt(pQuery, 'FIELD_LENGTH', 0);
    end
    else if VField.DataType = 'Bytes' then
      VField.Size := QInt(pQuery, 'FIELD_LENGTH', 0);
    VDomain := UpperCase(QStr(pQuery, 'DOMAIN_NAME'));
    if (VDomain <> '') and not VPrecisions.TryGetValue(VDomain, VField.Precision) then
      VField.Precision := 0;
    VField.Scale := Abs(QInt(pQuery, 'FIELD_SCALE', 0));

    VHasOv := FindOverlay(VField.Field, VOv);
    VHasPr := VHasOv and (VOv.PropClass <> '');
    if VHasPr then
      VPr := VOv
    else
      VHasPr := FindFirstClassRow(VField.Field, VPr);

    VAttrs := TList<TDLRepoAttr>.Create;
    try
      // CAPTION: overlay caption, else DISPLAY_LABEL; equal to the field name (trimmed, case-insensitive) = default.
      VCapSource := 'field';
      if VHasOv and (VOv.Caption <> '') then
      begin
        VCap := VOv.Caption;
        VCapSource := 'grid';
      end
      else
        VCap := QStr(pQuery, 'DISPLAY_LABEL');
      if VCap <> '' then
      begin
        if SameText(Trim(VCap), Trim(VField.Field)) then
          VCapSource := 'default';
        AddAttr(VAttrs, 'CAPTION', VCap, VCapSource);
      end;
      // WIDTH
      VWidth := QInt(pQuery, 'DISPLAY_WIDTH', 0);
      if VHasOv and (VOv.Width > 0) then
        AddAttr(VAttrs, 'WIDTH', IntToStr(VOv.Width), 'grid')
      else if VWidth > 0 then
        AddAttr(VAttrs, 'WIDTH', IntToStr(VWidth * PIXELS_PER_CHAR), 'field');
      AddAttr(VAttrs, 'VISIBLE', (if QBool(pQuery, 'VISIBLE', True) then '1' else '0'), 'field');
      VAlign := QInt(pQuery, 'ALIGNMENT', -1);
      if InRange(VAlign, 0, ALIGN_MAX) then
        AddAttr(VAttrs, 'ALIGNMENT', IntToStr(VAlign), 'field');
      VName := QStr(pQuery, 'DISPLAY_FORMAT');
      if VName <> '' then
        AddAttr(VAttrs, 'DISPLAY_FORMAT', VName, 'field');
      VName := QStr(pQuery, 'EDIT_FORMAT');
      if VName <> '' then
        AddAttr(VAttrs, 'EDIT_FORMAT', VName, 'field');
      AddAttr(VAttrs, 'READONLY', (if MatchText(VField.Kind, ['calc', 'lookup', 'internal-calc', 'aggregate']) then
        '1' else '0'), 'kind');
      if VHasPr then
      begin
        AddAttr(VAttrs, 'PROPERTIES_CLASS', VPr.PropClass, 'grid');
        if VPr.Props <> '' then
          AddAttr(VAttrs, 'PROPERTIES', VPr.Props, 'grid');
      end;
      if VHasOv then
      begin
        if VOv.Column <> '' then
          AddAttr(VAttrs, 'COLUMN_NAME', VOv.Column, 'grid');
        AddAttr(VAttrs, 'COLUMN_INDEX', IntToStr(VOv.ColIndex), 'grid');
      end;
      if VField.Kind = 'unbound' then
      begin
        VName := QStr(pQuery, 'UNBOUND_KIND');
        AddAttr(VAttrs, 'UNBOUND_KIND', (if VName = '' then 'graphic' else VName), 'field');
      end;
      // EVENTS: bodies of the field in fixed order, then the overlay's EVENT_NAMES not already listed.
      VEvList := TStringList.Create;
      try
        for VCol in EVENT_COLS do
          if QStr(pQuery, VCol.Col) <> '' then
            VEvList.Add(VCol.Name);
        VFromField := VEvList.Count > 0;
        VFromGrid := False;
        if VHasOv and (VOv.Events <> '') then
          for VPart in VOv.Events.Replace(#13, ',').Replace(#10, ',').Split([',']) do
          begin
            VName := Trim(VPart.Split(['='])[0]);
            if (VName <> '') and (VEvList.IndexOf(VName) < 0) then
            begin
              VEvList.Add(VName);
              VFromGrid := True;
            end;
          end;
        if VEvList.Count > 0 then
        begin
          VEvents := '';
          for VName in VEvList do
            VEvents := VEvents + (if VEvents <> '' then ',' else '') + VName;
          AddAttr(VAttrs, 'EVENTS', VEvents, (if VFromField and VFromGrid then 'field+grid'
            else if VFromGrid then 'grid' else 'field'));
        end;
      finally
        VEvList.Free;
      end;
      VField.Attrs := VAttrs.ToArray;
    finally
      VAttrs.Free;
    end;
    VFields.Add(VField);
  end;

begin
  Result := Default(TDLRepoTableDesc);
  if not FConn.Connected then
    raise EDLRepoDescribe.Create('repository is not open');
  if (pForm = '') <> (pView = '') then
    raise EDLRepoDescribe.Create(FPath + ': form and view must be given together');
  VKinds := LowerCase(Trim((if pKinds = '' then DL_REPO_DEFAULT_KINDS else pKinds)));
  for VWord in VKinds.Split([',']) do
    if not KIND_WORDS.Contains(',' + Trim(VWord) + ',') then
      raise EDLRepoDescribe.CreateFmt('%s: unknown kind ''%s''', [FPath, VWord]);
  VKinds := ',' + StringReplace(VKinds, ' ', '', [rfReplaceAll]) + ',';
  VOverlay := pForm <> '';

  VQuery := TFDQuery.Create(nil);
  VAux := TFDQuery.Create(nil);
  VGrid := TList<TGridRow>.Create;
  VFields := TList<TDLRepoFieldDesc>.Create;
  VRemarks := TList<string>.Create;
  VPrecisions := TDictionary<string, Integer>.Create;
  try
    VQuery.Connection := FConn;
    VAux.Connection := FConn;
    Result.Repo := FPath;
    Result.Schema := FSchemaVersion;
    Result.Form := pForm;
    Result.View := pView;
    VQuery.Open('SELECT * FROM DL_FIELDS_INFO WHERE UPPER(TABLE_NAME) = UPPER(:t) ORDER BY FIELD_NAME', [pTable]);
    if VQuery.Eof then
    begin
      VQuery.Close;
      raise EDLRepoUnknownTable.CreateFmt('%s: unknown table ''%s''; nearest: %s',
        [FPath, pTable, NearestTables(pTable)]);
    end;
    Result.Table := QStr(VQuery, 'TABLE_NAME');
    if FSchemaVersion > DL_REPO_DESCRIBE_MAX_SCHEMA then
      VRemarks.Add(Format('schema %d is newer than this reader (%d): known columns only',
        [FSchemaVersion, DL_REPO_DESCRIBE_MAX_SCHEMA]));
    LoadGrid;
    LoadPrecisions;
    if VOverlay and (not AnyOverlayRow) then
      VRemarks.Add(Format('no grid rows for form %s view %s on table %s; field defaults used',
        [pForm, pView, Result.Table]));
    while not VQuery.Eof do
    begin
      ReadOneField(VQuery);
      VQuery.Next;
    end;
    VQuery.Close;
    Result.Fields := VFields.ToArray;
    Result.Remarks := VRemarks.ToArray;
  finally
    VPrecisions.Free;
    VRemarks.Free;
    VFields.Free;
    VGrid.Free;
    VAux.Close;
    VQuery.Close;
    VAux.Free;
    VQuery.Free;
  end;
end;

type
  TTypeMap = record
    Name: string;
    DataType: TFieldType;
  end;

const
  TYPE_MAP: array[0..14] of TTypeMap = (
    (Name: 'Integer'; DataType: ftInteger), (Name: 'SmallInt'; DataType: ftSmallint),
    (Name: 'LargeInt'; DataType: ftLargeint), (Name: 'WideString'; DataType: ftWideString),
    (Name: 'Bytes'; DataType: ftVarBytes), (Name: 'Memo'; DataType: ftMemo), (Name: 'Blob'; DataType: ftBlob),
    (Name: 'Boolean'; DataType: ftBoolean), (Name: 'Date'; DataType: ftDate), (Name: 'Time'; DataType: ftTime),
    (Name: 'DateTime'; DataType: ftDateTime), (Name: 'TimeStampOffset'; DataType: ftTimeStampOffset),
    (Name: 'Single'; DataType: ftSingle), (Name: 'Float'; DataType: ftFloat), (Name: 'FMTBcd'; DataType: ftFMTBcd));

function FieldTypeOf(const pName: string): TFieldType;
var
  VMap: TTypeMap;
begin
  Result := ftUnknown;
  for VMap in TYPE_MAP do
    if VMap.Name = pName then
      Exit(VMap.DataType);
end;
function TDLRepoDescribe.FieldsAsDataSet(const pDesc: TDLRepoTableDesc; pOwner: TComponent): TFDMemTable;
var
  VDesc: TDLRepoFieldDesc;
  VType: TFieldType;
  VDef: TFieldDef;
  VCaption: string;
begin
  Result := TFDMemTable.Create(pOwner);
  try
    for VDesc in pDesc.Fields do
    begin
      VType := FieldTypeOf(VDesc.DataType);
      if (VDesc.Kind = 'unbound') or (VType = ftUnknown) then
        Continue;
      VDef := Result.FieldDefs.AddFieldDef;
      VDef.Name := VDesc.Field;
      VDef.DataType := VType;
      case VType of
        ftWideString, ftVarBytes:
          VDef.Size := VDesc.Size;
        ftFMTBcd:
          begin
            VDef.Precision := if VDesc.Precision > 0 then VDesc.Precision else DEFAULT_BCD_PRECISION;
            VDef.Size := VDesc.Scale;
          end;
      end;
    end;
    Result.CreateDataSet;
    for VDesc in pDesc.Fields do
    begin
      VCaption := VDesc.AttrValue('CAPTION');
      if (VCaption <> '') and (Result.FindField(VDesc.Field) <> nil) then
        Result.FieldByName(VDesc.Field).DisplayLabel := VCaption;
    end;
  except
    Result.Free;
    raise;
  end;
end;

/// The "fieldRepository" of a project config; '' when the file is absent, unreadable or states none.
function ConfigRepository(const pConfig, pDir: string): string;
var
  VRoot, VNode: TJSONValue;
begin
  Result := '';
  if not TFile.Exists(pConfig) then
    Exit;
  try
    VRoot := TJSONObject.ParseJSONValue(TFile.ReadAllText(pConfig));
    try
      if VRoot is TJSONObject then
      begin
        VNode := TJSONObject(VRoot).GetValue(CFG_KEY);
        if (VNode is TJSONString) and (TJSONString(VNode).Value <> '') then
          Result := TPath.GetFullPath(TPath.Combine(pDir, TJSONString(VNode).Value));
      end;
    finally
      VRoot.Free;
    end;
  except
    on Exception do
      Result := '';  // an unreadable or malformed config is treated as absent, as the engine does (Locate.pas)
  end;
end;

class function TDLRepoDescribe.LocateRepo(const pProjectFile: string): string;
var
  VDir, VCandidate: string;
begin
  Result := '';
  if pProjectFile = '' then
    Exit;
  VDir := ExtractFilePath(ExpandFileName(pProjectFile));
  Result := ConfigRepository(TPath.Combine(VDir, '_D-RAG\drag-lint-project.json'), VDir);
  if Result <> '' then
    Exit;
  VCandidate := TPath.Combine(VDir, '_DL-REPO\' + TPath.GetFileNameWithoutExtension(pProjectFile) + '.dlrepo');
  if TFile.Exists(VCandidate) then
    Result := VCandidate;
end;
function DLRepoDescribe(const pRepo, pTable, pForm, pView: string): TDLRepoTableDesc;
var
  VReader: TDLRepoDescribe;
begin
  VReader := TDLRepoDescribe.Create;
  try
    VReader.Open(pRepo);
    Result := VReader.Describe(pTable, pForm, pView);
  finally
    VReader.Free;
  end;
end;

end.
