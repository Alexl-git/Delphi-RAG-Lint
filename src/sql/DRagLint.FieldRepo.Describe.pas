unit DRagLint.FieldRepo.Describe;

{ drag-lint 1.62 lane FR3-CLI -- `repo describe`: the per-field attributes of ONE repository table as JSON (or text), the
  single reader contract that FR3-SDK and FR3-FDGP.1 consume. Frozen contract:
  C:\TEMP\claude\lanes\v162\FR3-CLI\work\CONTRACT-describe.md; wiki page docs\wiki\repo-describe.md. The repository is
  only READ. DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE line. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_DESCRIBE_SUBS = ', describe';

/// <summary>True for the sub-verb this unit runs: describe.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoDescribeVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.IsGridLaneSub (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsV162LaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, VERB_NAME)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoDescribeSub(const pSub: string): Boolean;

/// <summary>Runs `repo describe --table T [--form F --view V] [--kinds LIST] [--json]`.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: ONE compact JSON line (verb, repo, schema, table, form, view, fields, remarks; the
/// frozen contract) on stdout, LF-terminated, 7-bit ASCII; otherwise a text listing.</param>
/// <returns>0 = ok; 1 = the repository is missing, unreadable or not a repository; 2 = a usage error (no --table,
/// --form without --view or the reverse, an unknown --kinds word) or an unknown table (the message lists the nearest
/// table names). Errors go to stderr as `drag-lint repo describe: MESSAGE`; with --json stdout also carries
/// {"verb":"describe","error":MESSAGE,"exit":N}.</returns>
/// <exception cref="EDescribeError"><!-- drag-lint:auto exc -->give the table: --table &lt;T&gt;; --form and --view go together</exception>
/// <remarks>
/// Read-only. Table, form, view and field names match case-insensitively (ASCII); the output carries the
/// stored spelling of table and field and the argument as given for form and view. The overlay (--form and --view)
/// reads DL_GRID_COLUMNS. Not thread-safe; reads ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Describe.CommandLineValue, DRagLint.FieldRepo.Describe.Describe, DRagLint.FieldRepo.Describe.EDescribeError.CreateExit, DRagLint.FieldRepo.Describe.Fail, DRagLint.FieldRepo.Describe.ParseKinds, DRagLint.FieldRepo.Describe.WriteOut, DRagLint.FieldRepo.Schema.OpenRepository, System.SysUtils.ExpandFileName</para>
/// <para>Returns: Fail(E.ExitCode, E.Message, pJson); Fail(EXIT_FAIL, E.Message, pJson); EXIT_OK</para>
/// <para>Catches: EDescribeError (swallowed); Exception (swallowed)</para>
/// <seealso cref="DRagLint.FieldRepo.Describe.CommandLineValue"/>
/// <seealso cref="DRagLint.FieldRepo.Describe.Describe"/>
/// <seealso cref="DRagLint.FieldRepo.Describe.EDescribeError.CreateExit"/>
/// <seealso cref="DRagLint.FieldRepo.Describe.Fail"/>
/// <seealso cref="DRagLint.FieldRepo.Describe.ParseKinds"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoDescribeVerb(const pPath: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Sql.WideBind,
  Winapi.Windows,
  Data.DB,
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.EventSide, // dl:unit DRagLint.FieldRepo.EventSide accepted -- the sides belong to the event sides
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- Schema owns the repository table names; describe reads two of its tables

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  VERB_NAME = 'describe';
  DEFAULT_KINDS = 'data,calc,lookup,unbound';
  ALL_KINDS = 'data,calc,lookup,internal-calc,aggregate,unbound';
  PIXELS_PER_CHAR = 7;
  NEAREST_MAX = 5;
  FK_DATA = 1;
  FK_CALC = 2;
  FK_LOOKUP = 3;
  FK_INTERNAL_CALC = 4;
  FK_AGGREGATE = 5;
  FK_UNBOUND = 10;
  ALIGN_MAX = 2;
  TYPE_SMALLINT = 7;
  TYPE_INTEGER = 8;
  TYPE_LARGEINT = 16;
  TYPE_SINGLE = 10;
  TYPE_FLOAT = 27;
  TYPE_DATE = 12;
  TYPE_TIME = 13;
  TYPE_TIME2 = 28;
  TYPE_DATETIME = 35;
  TYPE_TSOFFSET = 29;
  TYPE_CHAR = 14;
  TYPE_VARCHAR = 37;
  TYPE_BLOB = 261;
  TYPE_BOOLEAN = 23;
  TYPE_DEC1 = 24;
  TYPE_DEC3 = 26;
  SUBTYPE_TEXT = 1;
  ASCII_MAX = 126;
  HEX_DIGITS = 4;
  ASCII_FIRST_PRINTABLE = 32;
  EVENT_COLUMNS: array[0..5, 0..1] of string = (
    ('OnGetText', 'ONGETTEXT_BODY'), ('OnSetText', 'ONSETTEXT_BODY'), ('OnValidate', 'ONVALIDATE_BODY'),
    ('OnChange', 'ONCHANGE_BODY'), ('OnGetDisplayText', 'GRID_DISPLAYTEXT_BODY'),
    ('OnCustomDrawCell', 'GRID_DRAWCELL_BODY'));

type
  TRow = TDictionary<string, string>;

  TAttr = record
    Key: string;
    Value: string;
    Src: string;
  end;

  TDescField = record
    Name: string;
    Order: Integer;
    Kind: string;
    Offer: string;
    TypeName: string;
    Size: Integer;
    Precision: Integer;
    Scale: Integer;
    Attrs: TArray<TAttr>;
    procedure Add(const pKey, pValue, pSrc: string);
  end;

  EDescribeError = class(Exception)
  private
    FExitCode: Integer;
  public
    constructor CreateExit(pExit: Integer; const pMsg: string);
    property ExitCode: Integer read FExitCode;
  end;

procedure TDescField.Add(const pKey, pValue, pSrc: string);
var
  VAttr: TAttr;
begin
  VAttr.Key := pKey;
  VAttr.Value := pValue;
  VAttr.Src := pSrc;
  Attrs := Attrs + [VAttr];
end;

constructor EDescribeError.CreateExit(pExit: Integer; const pMsg: string);
begin
  inherited Create(pMsg);
  FExitCode := pExit;
end;

function IsRepoDescribeSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, VERB_NAME);
end;

function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

{ ---- row helpers: a NULL column is an absent key ---- }

{ --event-sides: the JSON document gets the list event_sides. Without it the document keeps the frozen shape that the SDK
  reader answers byte for byte; the text listing always has the sides. }
function WantsEventSides: Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    Result := Result or SameText(ParamStr(VI), '--event-sides');
end;

{ ',"event_sides":[...]' }
function EventSidesMember(const pSides: TArray<TFrEventSide>): string;
var
  VList: TJSONArray;
begin
  VList := EventSidesJson(pSides);
  try
    Result := ',"event_sides":' + VList.ToJSON;
  finally
    VList.Free;
  end;
end;

{ One text line per stored event of a field; pField '' = the events of the dataset. }
procedure AppendEventLines(pText: TStringBuilder; const pSides: TArray<TFrEventSide>; const pField: string);
var
  VSide: TFrEventSide;
begin
  for VSide in pSides do
    if SameText(VSide.Item, pField) and not SameText(VSide.Scope, EVENT_SCOPE_VIEW) then
    begin
      pText.Append('EVENT ').Append(if VSide.IsOfDataset then '' else VSide.Item + '.').Append(VSide.Event).Append(' side=')
        .Append(VSide.Side).Append(' source=').Append(VSide.Source)
        .Append(' reason="').Append(VSide.Reason).Append('"');
      if VSide.Warning <> '' then
        pText.Append(' warning="').Append(VSide.Warning).Append('"');
      if VSide.Fields <> '' then
        pText.Append(' fields="').Append(VSide.Fields).Append('"');
      pText.Append(#10);
    end;
end;

function RowStr(pRow: TRow; const pKey: string): string;
begin
  if not pRow.TryGetValue(pKey, Result) then
    Result := '';
end;

function RowInt(pRow: TRow; const pKey: string; pDefault: Integer): Integer;
begin
  Result := StrToIntDef(RowStr(pRow, pKey), pDefault);
end;

function RowHas(pRow: TRow; const pKey: string): Boolean;
begin
  Result := RowStr(pRow, pKey) <> '';
end;

function LoadRows(pConn: TFDConnection; const pSql, pTable: string): TObjectList<TRow>;
var
  VQuery: TFDQuery;
  VRow: TRow;
  VI: Integer;
begin
  Result := TObjectList<TRow>.Create(True);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.FormatOptions.StrsTrim := False;
    VQuery.SQL.Text := pSql;
    if pTable <> '' then
      BindText(VQuery.ParamByName('t'), pTable);
    VQuery.Open;
    while not VQuery.Eof do
    begin
      VRow := TRow.Create(TStringComparer.Ordinal);
      for VI := 0 to VQuery.FieldCount - 1 do
        if not VQuery.Fields[VI].IsNull then
        begin
          if VQuery.Fields[VI].DataType = ftBoolean then
            VRow.AddOrSetValue(VQuery.Fields[VI].FieldName, if VQuery.Fields[VI].AsBoolean then '1' else '0')
          else
            VRow.AddOrSetValue(VQuery.Fields[VI].FieldName, VQuery.Fields[VI].AsString);
        end;
      Result.Add(VRow);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function TableExists(pConn: TFDConnection; const pName: string): Boolean;
var
  VRows: TObjectList<TRow>;
begin
  VRows := LoadRows(pConn, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name = :t', pName);
  try
    Result := VRows.Count > 0;
  finally
    VRows.Free;
  end;
end;

{ ---- mapping ---- }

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

function VarTypeName(const pVarType: string): string;
begin
  if pVarType = 'integer' then Result := 'Integer'
  else if pVarType = 'double' then Result := 'Float'
  else if pVarType = 'string' then Result := 'WideString'
  else if pVarType = 'TDateTime' then Result := 'DateTime'
  else if pVarType = 'Boolean' then Result := 'Boolean'
  else if pVarType = 'Int64' then Result := 'LargeInt'
  else Result := '';
end;

function MapType(pRow: TRow): string;
var
  VType, VSub, VScale: Integer;
begin
  if not RowHas(pRow, 'FIELD_TYPE') then
    Exit(VarTypeName(RowStr(pRow, 'VAR_TYPE')));
  VType := RowInt(pRow, 'FIELD_TYPE', -1);
  VSub := RowInt(pRow, 'FIELD_SUBTYPE', 0);
  VScale := RowInt(pRow, 'FIELD_SCALE', 0);
  case VType of
    TYPE_SMALLINT: Result := if VScale = 0 then 'SmallInt' else 'FMTBcd';
    TYPE_INTEGER: Result := if VScale = 0 then 'Integer' else 'FMTBcd';
    TYPE_LARGEINT: Result := if VScale = 0 then 'LargeInt' else 'FMTBcd';
    TYPE_SINGLE: Result := 'Single';
    TYPE_FLOAT: Result := 'Float';
    TYPE_DATE: Result := 'Date';
    TYPE_TIME, TYPE_TIME2: Result := 'Time';
    TYPE_DATETIME: Result := 'DateTime';
    TYPE_TSOFFSET: Result := 'TimeStampOffset';
    TYPE_CHAR, TYPE_VARCHAR: Result := if VSub = SUBTYPE_TEXT then 'Bytes' else 'WideString';
    TYPE_BLOB: Result := if VSub = SUBTYPE_TEXT then 'Memo' else 'Blob';
    TYPE_BOOLEAN: Result := 'Boolean';
    TYPE_DEC1..TYPE_DEC3: Result := 'FMTBcd';
  else
    Result := '';
  end;
end;

{ ---- JSON writer: compact, 7-bit ASCII ---- }

function JStr(const pText: string): string;
var
  VSb: TStringBuilder;
  VCh: Char;
begin
  VSb := TStringBuilder.Create;
  try
    VSb.Append('"');
    for VCh in pText do
      case VCh of
        '"': VSb.Append('\"');
        '\': VSb.Append('\\');
        #10: VSb.Append('\n');
        #13: VSb.Append('\r');
        #9: VSb.Append('\t');
      else
        if (Ord(VCh) < ASCII_FIRST_PRINTABLE) or (Ord(VCh) > ASCII_MAX) then
          VSb.Append('\u').Append(LowerCase(IntToHex(Ord(VCh), HEX_DIGITS)))
        else
          VSb.Append(VCh);
      end;
    VSb.Append('"');
    Result := VSb.ToString;
  finally
    VSb.Free;
  end;
end;

function JStrOrNull(const pText: string): string;
begin
  Result := if pText = '' then 'null' else JStr(pText);
end;

function FieldJson(const pField: TDescField): string;
var
  VSb: TStringBuilder;
  VI: Integer;
begin
  VSb := TStringBuilder.Create;
  try
    VSb.Append('{"field":').Append(JStr(pField.Name)).Append(',"order":').Append(pField.Order);
    VSb.Append(',"kind":').Append(JStr(pField.Kind)).Append(',"offer":').Append(JStr(pField.Offer));
    VSb.Append(',"type":').Append(JStr(pField.TypeName)).Append(',"size":').Append(pField.Size);
    VSb.Append(',"precision":').Append(pField.Precision).Append(',"scale":').Append(pField.Scale);
    VSb.Append(',"attrs":{');
    for VI := 0 to High(pField.Attrs) do
    begin
      if VI > 0 then VSb.Append(',');
      VSb.Append(JStr(pField.Attrs[VI].Key)).Append(':').Append(JStr(pField.Attrs[VI].Value));
    end;
    VSb.Append('},"source":{');
    for VI := 0 to High(pField.Attrs) do
    begin
      if VI > 0 then VSb.Append(',');
      VSb.Append(JStr(pField.Attrs[VI].Key)).Append(':').Append(JStr(pField.Attrs[VI].Src));
    end;
    VSb.Append('}}');
    Result := VSb.ToString;
  finally
    VSb.Free;
  end;
end;

{ ---- arguments ---- }

function ParseKinds(const pText: string): TArray<string>;
var
  VWord: string;
  VList: TStringList;
begin
  VList := TStringList.Create;
  try
    VList.StrictDelimiter := True;
    VList.Delimiter := ',';
    VList.DelimitedText := if pText = '' then DEFAULT_KINDS else pText;
    Result := nil;
    for VWord in VList do
    begin
      if not (',' + ALL_KINDS + ',').Contains(',' + LowerCase(Trim(VWord)) + ',') then
        raise EDescribeError.CreateExit(EXIT_USAGE, 'unknown kind "' + Trim(VWord) + '"; use: ' + ALL_KINDS);
      Result := Result + [LowerCase(Trim(VWord))];
    end;
  finally
    VList.Free;
  end;
end;

function KindWanted(const pKinds: TArray<string>; const pKind: string): Boolean;
var
  VKind: string;
begin
  Result := False;
  for VKind in pKinds do
    if VKind = pKind then
      Exit(True);
end;

function NearestTables(pNames: TStrings; const pWanted: string): string;
var
  VName: string;
  VCount: Integer;
begin
  Result := '';
  VCount := 0;
  for VName in pNames do
    if ContainsText(VName, pWanted) or ContainsText(pWanted, VName) then
    begin
      Result := Result + (if Result = '' then '' else ', ') + VName;
      Inc(VCount);
    end;
  if Result = '' then
    for VName in pNames do
    begin
      if VCount >= NEAREST_MAX then Break;
      Result := Result + (if Result = '' then '' else ', ') + VName;
      Inc(VCount);
    end;
end;

function ResolveTable(pConn: TFDConnection; const pWanted: string): string;
var
  VRows: TObjectList<TRow>;
  VNames: TStringList;
  VRow: TRow;
begin
  Result := '';
  VRows := LoadRows(pConn, 'SELECT DISTINCT TABLE_NAME FROM DL_FIELDS_INFO ORDER BY TABLE_NAME', '');
  VNames := TStringList.Create;
  try
    for VRow in VRows do
    begin
      VNames.Add(RowStr(VRow, 'TABLE_NAME'));
      if (Result = '') and SameText(RowStr(VRow, 'TABLE_NAME'), pWanted) then
        Result := RowStr(VRow, 'TABLE_NAME');
    end;
    if Result = '' then
      raise EDescribeError.CreateExit(EXIT_USAGE, 'unknown table "' + pWanted + '"; nearest: ' + NearestTables(VNames, pWanted));
  finally
    VNames.Free;
    VRows.Free;
  end;
end;

{ ---- the overlay ---- }

{ The overlay row of one field: lowest COLUMN_INDEX, then COLUMN_NAME. }
function PickOverlay(pGrid: TObjectList<TRow>; const pForm, pView, pField: string): TRow;
var
  VRow: TRow;
begin
  Result := nil;
  for VRow in pGrid do
  begin
    if not (SameText(RowStr(VRow, 'FORM_NAME'), pForm) and SameText(RowStr(VRow, 'VIEW_NAME'), pView)
      and SameText(RowStr(VRow, 'FIELD_NAME'), pField)) then
      Continue;
    if (Result = nil) or (RowInt(VRow, 'COLUMN_INDEX', 0) < RowInt(Result, 'COLUMN_INDEX', 0))
      or ((RowInt(VRow, 'COLUMN_INDEX', 0) = RowInt(Result, 'COLUMN_INDEX', 0))
        and (CompareStr(RowStr(VRow, 'COLUMN_NAME'), RowStr(Result, 'COLUMN_NAME')) < 0)) then
      Result := VRow;
  end;
end;

function GridOrderKey(pRow: TRow): string;
begin
  Result := RowStr(pRow, 'FORM_NAME') + #0 + RowStr(pRow, 'VIEW_NAME') + #0 + RowStr(pRow, 'COLUMN_NAME');
end;

{ The first grid row of the field with a properties class: FORM_NAME, VIEW_NAME, COLUMN_NAME ordinal. }
function PickFirstClass(pGrid: TObjectList<TRow>; const pField: string): TRow;
var
  VRow: TRow;
begin
  Result := nil;
  for VRow in pGrid do
  begin
    if not (SameText(RowStr(VRow, 'FIELD_NAME'), pField) and RowHas(VRow, 'PROPERTIES_CLASS_NAME')) then
      Continue;
    if (Result = nil) or (CompareStr(GridOrderKey(VRow), GridOrderKey(Result)) < 0) then
      Result := VRow;
  end;
end;
procedure AddEvents(var pField: TDescField; pRow, pOverlay: TRow);
var
  VEvents: TStringList;
  VI: Integer;
  VName: string;
  VPart: string;
  VFromField, VFromGrid: Boolean;
  VParts: TArray<string>;
begin
  VEvents := TStringList.Create;
  try
    for VI := Low(EVENT_COLUMNS) to High(EVENT_COLUMNS) do
      if RowHas(pRow, EVENT_COLUMNS[VI, 1]) then
        VEvents.Add(EVENT_COLUMNS[VI, 0]);
    VFromField := VEvents.Count > 0;
    VFromGrid := False;
    if (pOverlay <> nil) and RowHas(pOverlay, 'EVENT_NAMES') then
    begin
      VParts := RowStr(pOverlay, 'EVENT_NAMES').Replace(#13, ',').Replace(#10, ',').Split([',']);
      for VPart in VParts do
      begin
        VName := Trim(VPart.Split(['='])[0]);
        if (VName <> '') and (VEvents.IndexOf(VName) < 0) then
        begin
          VEvents.Add(VName);
          VFromGrid := True;
        end;
      end;
    end;
    if VEvents.Count > 0 then
    begin
      VEvents.Delimiter := ',';
      VEvents.StrictDelimiter := True;
      VEvents.QuoteChar := #0;
      pField.Add('EVENTS', VEvents.DelimitedText,
        if VFromField and VFromGrid then 'field+grid' else if VFromGrid then 'grid' else 'field');
    end;
  finally
    VEvents.Free;
  end;
end;

procedure AddCaptionAndWidth(var pField: TDescField; pRow, pOverlay: TRow);
var
  VCaption, VSrc: string;
  VWidth: Integer;
begin
  VCaption := '';
  VSrc := 'field';
  if (pOverlay <> nil) and RowHas(pOverlay, 'CAPTION') then
  begin
    VCaption := RowStr(pOverlay, 'CAPTION');
    VSrc := 'grid';
  end
  else if RowHas(pRow, 'DISPLAY_LABEL') then
    VCaption := RowStr(pRow, 'DISPLAY_LABEL');
  if VCaption <> '' then
  begin
    { OQ3 (controller ruling 2026-11-30): a caption that equals the field name, TRIMMED and CASE-INSENSITIVE, is no
      better than the default }
    if SameText(Trim(VCaption), Trim(pField.Name)) then
      VSrc := 'default';
    pField.Add('CAPTION', VCaption, VSrc);
  end;
  if (pOverlay <> nil) and (RowInt(pOverlay, 'WIDTH', 0) > 0) then
    pField.Add('WIDTH', RowStr(pOverlay, 'WIDTH'), 'grid')
  else
  begin
    VWidth := RowInt(pRow, 'DISPLAY_WIDTH', 0);
    if VWidth > 0 then
      pField.Add('WIDTH', IntToStr(VWidth * PIXELS_PER_CHAR), 'field');
  end;
end;

procedure AddGridAttrs(var pField: TDescField; pGrid: TObjectList<TRow>; pOverlay: TRow);
var
  VProps: TRow;
begin
  VProps := PickFirstClass(pGrid, pField.Name);
  if (pOverlay <> nil) and RowHas(pOverlay, 'PROPERTIES_CLASS_NAME') then
    VProps := pOverlay;
  if VProps <> nil then
  begin
    pField.Add('PROPERTIES_CLASS', RowStr(VProps, 'PROPERTIES_CLASS_NAME'), 'grid');
    if RowHas(VProps, 'PROPERTIES') then
      pField.Add('PROPERTIES', RowStr(VProps, 'PROPERTIES').Replace(#13#10, #10).Replace(#13, #10), 'grid'); { FR-BUGS B1: LF, as the SDK reader and the frozen contract }
  end;
  if pOverlay <> nil then
  begin
    if RowHas(pOverlay, 'COLUMN_NAME') then
      pField.Add('COLUMN_NAME', RowStr(pOverlay, 'COLUMN_NAME'), 'grid');
    pField.Add('COLUMN_INDEX', IntToStr(RowInt(pOverlay, 'COLUMN_INDEX', 0)), 'grid');
  end;
end;

{ 2.15: --field-marks adds LONG_LABEL and SENSITIVE of a schema 15 repository. Without it the attributes stay the frozen list that
  the SDK reader and FDGridProvider know. }
function WantsFieldMarks: Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    Result := Result or SameText(ParamStr(VI), '--field-marks');
end;

procedure AddFieldMarks(var pField: TDescField; pRow: TRow);
var
  VKey: string;
begin
  for VKey in [REPO_COL_LONG_LABEL, REPO_COL_SENSITIVE] do
    if RowHas(pRow, VKey) then
      pField.Add(VKey, RowStr(pRow, VKey), 'field');
end;

function BuildField(pRow: TRow; const pKind: string; pOrder: Integer; pGrid: TObjectList<TRow>;
  pOverlay: TRow; pDomains: TRow): TDescField;
var
  VAlign: Integer;
  VKey: string;
  VUnboundKind: string;
begin
  Result := Default(TDescField);
    Result.Name := RowStr(pRow, 'FIELD_NAME');
    Result.Order := pOrder;
    Result.Kind := pKind;
    Result.Offer := if pKind = 'unbound' then 'unchecked' else 'checked';
    Result.TypeName := MapType(pRow);
    if Result.TypeName = 'WideString' then
      Result.Size := if RowInt(pRow, 'CHAR_LENGTH', 0) > 0 then RowInt(pRow, 'CHAR_LENGTH', 0)
        else Max(RowInt(pRow, 'FIELD_LENGTH', 0), 0)
    else if Result.TypeName = 'Bytes' then
      Result.Size := RowInt(pRow, 'FIELD_LENGTH', 0);
    if RowHas(pRow, 'DOMAIN_NAME') then
      Result.Precision := Max(StrToIntDef(RowStr(pDomains, UpperCase(RowStr(pRow, 'DOMAIN_NAME'))), 0), 0);
    Result.Scale := Abs(RowInt(pRow, 'FIELD_SCALE', 0));
    AddCaptionAndWidth(Result, pRow, pOverlay);
    Result.Add('VISIBLE', if RowStr(pRow, 'VISIBLE') = '1' then '1' else '0', 'field');
    VAlign := RowInt(pRow, 'ALIGNMENT', -1);
    if InRange(VAlign, 0, ALIGN_MAX) then
      Result.Add('ALIGNMENT', IntToStr(VAlign), 'field');
    for VKey in ['DISPLAY_FORMAT', 'EDIT_FORMAT'] do
      if RowHas(pRow, VKey) then
        Result.Add(VKey, RowStr(pRow, VKey), 'field');
    Result.Add('READONLY', if (pKind = 'calc') or (pKind = 'lookup') or (pKind = 'internal-calc')
      or (pKind = 'aggregate') then '1' else '0', 'kind');
    AddGridAttrs(Result, pGrid, pOverlay);
    if pKind = 'unbound' then
    begin
      VUnboundKind := RowStr(pRow, 'UNBOUND_KIND');
      Result.Add('UNBOUND_KIND', if VUnboundKind = '' then 'graphic' else VUnboundKind, 'field');
    end;
  AddEvents(Result, pRow, pOverlay);
  if WantsFieldMarks then
    AddFieldMarks(Result, pRow);
end;

{ The description of one table: the JSON object text, or the text listing. }
function Describe(pConn: TFDConnection; const pPath, pTableArg, pForm, pView: string;
  const pKinds: TArray<string>; pJson: Boolean): string;
var
  VTable: string;
  VVersion, VI: Integer;
  VRows, VGrid, VDomains: TObjectList<TRow>;
  VDomainMap: TRow;
  VRow, VOverlay: TRow;
  VFields: TList<TDescField>;
  VField: TDescField;
  VRemarks: TStringList;
  VKnown: Boolean;
  VKind: string;
  VCode, VOrder: Integer;
  VSb: TStringBuilder;
  VAnyOverlay: Boolean;
  VSides: TArray<TFrEventSide>;
begin
  VSides := nil;
  VVersion := RepoSchemaVersion(pConn);
  VTable := ResolveTable(pConn, pTableArg);
  VRows := LoadRows(pConn, 'SELECT * FROM DL_FIELDS_INFO WHERE TABLE_NAME = :t', VTable);
  VGrid := nil;
  VDomains := nil;
  VDomainMap := TRow.Create(TStringComparer.Ordinal);
  VFields := TList<TDescField>.Create;
  VRemarks := TStringList.Create;
  VSb := TStringBuilder.Create;
  try
    VGrid := if TableExists(pConn, REPO_TABLE_GRID_COLUMNS)
      then LoadRows(pConn, 'SELECT * FROM DL_GRID_COLUMNS WHERE UPPER(TABLE_NAME) = UPPER(:t)', VTable)
      else TObjectList<TRow>.Create(True);
    if (VVersion >= 2) and TableExists(pConn, REPO_TABLE_DOMAINS) then
    begin
      VDomains := LoadRows(pConn, 'SELECT * FROM DL_DOMAINS', '');
      for VRow in VDomains do
        VDomainMap.AddOrSetValue(UpperCase(RowStr(VRow, 'DOMAIN_NAME')), RowStr(VRow, 'FIELD_PRECISION'));
    end;
    VRows.Sort(TComparer<TRow>.Construct(
      function(const pL, pR: TRow): Integer
      begin
        Result := CompareStr(RowStr(pL, 'FIELD_NAME'), RowStr(pR, 'FIELD_NAME'));
      end));
    VAnyOverlay := False;
    if pForm <> '' then
    begin
      for VRow in VGrid do
        if SameText(RowStr(VRow, 'FORM_NAME'), pForm) and SameText(RowStr(VRow, 'VIEW_NAME'), pView) then
          VAnyOverlay := True;
      if not VAnyOverlay then
        VRemarks.Add('no grid rows for form ' + pForm + ' view ' + pView + ' on table ' + VTable + '; field defaults used');
    end;
    if WantsEventSides or not pJson then
      VSides := LoadEventSides(pConn, VTable);
    VOrder := 0;
    for VRow in VRows do
    begin
      VCode := RowInt(VRow, 'FIELD_KIND', FK_DATA);
      VKind := KindName(VCode, VKnown);
      if not VKnown then
        VRemarks.Add('unknown FIELD_KIND ' + IntToStr(VCode) + ' for ' + VTable + '.' + RowStr(VRow, 'FIELD_NAME'));
      if not KindWanted(pKinds, VKind) then
        Continue;
      Inc(VOrder);
      VOverlay := nil;
      if pForm <> '' then
        VOverlay := PickOverlay(VGrid, pForm, pView, RowStr(VRow, 'FIELD_NAME'));
      VFields.Add(BuildField(VRow, VKind, VOrder, VGrid, VOverlay, VDomainMap));
    end;
    if pJson then
    begin
      VSb.Append('{"verb":"describe","repo":').Append(JStr(pPath)).Append(',"schema":').Append(VVersion);
      VSb.Append(',"table":').Append(JStr(VTable)).Append(',"form":').Append(JStrOrNull(pForm));
      VSb.Append(',"view":').Append(JStrOrNull(pView)).Append(',"fields":[');
      for VI := 0 to VFields.Count - 1 do
      begin
        if VI > 0 then VSb.Append(',');
        VSb.Append(FieldJson(VFields[VI]));
      end;
      VSb.Append('],"remarks":[');
      for VI := 0 to VRemarks.Count - 1 do
      begin
        if VI > 0 then VSb.Append(',');
        VSb.Append(JStr(VRemarks[VI]));
      end;
      VSb.Append(']');
      if WantsEventSides then
        VSb.Append(EventSidesMember(VSides));
      VSb.Append('}').Append(#10);
    end
    else
    begin
      VSb.Append('TABLE ').Append(VTable).Append(' schema ').Append(VVersion).Append(' repo ').Append(pPath).Append(#10);
      for VField in VFields do
      begin
        VSb.Append('FIELD ').Append(VField.Name).Append(' kind=').Append(VField.Kind).Append(' type=').Append(VField.TypeName);
        VSb.Append(' size=').Append(VField.Size).Append(' caption="');
        for VI := 0 to High(VField.Attrs) do
          if VField.Attrs[VI].Key = 'CAPTION' then VSb.Append(VField.Attrs[VI].Value);
        VSb.Append('" width=');
        for var Item in VField.Attrs do
          if Item.Key = 'WIDTH' then VSb.Append(Item.Value);
        VSb.Append(' offer=').Append(VField.Offer);
        if WantsFieldMarks then
          for var Mark in VField.Attrs do
            if MatchStr(Mark.Key, [REPO_COL_LONG_LABEL, REPO_COL_SENSITIVE]) then
              VSb.Append(' ').Append(Mark.Key.ToLower).Append('="').Append(Mark.Value).Append('"');
        VSb.Append(#10);
        AppendEventLines(VSb, VSides, VField.Name);
      end;
      AppendEventLines(VSb, VSides, '');
      for var LItem in VRemarks do
        VSb.Append('REMARK ').Append(LItem).Append(#10);
    end;
    Result := VSb.ToString;
  finally
    VSb.Free;
    VRemarks.Free;
    VFields.Free;
    VDomainMap.Free;
    VDomains.Free;
    VGrid.Free;
    VRows.Free;
  end;
end;

procedure WriteOut(const pText: string);
var
  VBytes: TBytes;
  VOut: THandle;
  VWritten: Cardinal;
begin
  VBytes := TEncoding.UTF8.GetBytes(pText);
  VOut := GetStdHandle(STD_OUTPUT_HANDLE);
  if (Length(VBytes) > 0) and not WriteFile(VOut, VBytes[0], Length(VBytes), VWritten, nil) then
    RaiseLastOSError;
end;

function Fail(pExit: Integer; const pMsg: string; pJson: Boolean): Integer;
begin
  Writeln(ErrOutput, 'drag-lint repo describe: ', pMsg);
  if pJson then
    WriteOut('{"verb":"describe","error":' + JStr(pMsg) + ',"exit":' + IntToStr(pExit) + '}' + #10);
  Result := pExit;
end;

function RunRepoDescribeVerb(const pPath: string; pJson: Boolean): Integer;
var
  VTable, VForm, VView: string;
  VKinds: TArray<string>;
  VConn: TFDConnection;
  VText: string;
begin
  VTable := CommandLineValue('--table');
  VForm := CommandLineValue('--form');
  VView := CommandLineValue('--view');
  try
    if VTable = '' then
      raise EDescribeError.CreateExit(EXIT_USAGE, 'give the table: --table <T>');
    if (VForm = '') <> (VView = '') then
      raise EDescribeError.CreateExit(EXIT_USAGE, '--form and --view go together');
    VKinds := ParseKinds(CommandLineValue('--kinds'));
  except
    on E: EDescribeError do
      Exit(Fail(E.ExitCode, E.Message, pJson));
  end;
  try
    VConn := OpenRepository(pPath, True);
  except
    on E: Exception do
      Exit(Fail(EXIT_FAIL, E.Message, pJson));
  end;
  try
    try
      VText := Describe(VConn, ExpandFileName(pPath), VTable, VForm, VView, VKinds, pJson);
      WriteOut(VText);
      Result := EXIT_OK;
    except
      on E: EDescribeError do
        Result := Fail(E.ExitCode, E.Message, pJson);
      on E: Exception do
        Result := Fail(EXIT_FAIL, E.Message, pJson);
    end;
  finally
    VConn.Free;
  end;
end;

end.
